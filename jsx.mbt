///|
fn Scanner::jsx_text(self : Scanner) -> Token {
  self.preceding_line_break = false
  self.unterminated = false
  self.unicode_escape = false
  self.extended_unicode_escape = false
  self.invalid_escape = false
  self.token_flags = 0
  let pos = self.offset
  match self.unit(0) {
    -1 => return self.token(EndOfFileToken, pos, pos)
    60 => {
      if self.unit(1) == 47 {
        self.offset += 2
        return self.token(LessThanSlashToken, pos, pos)
      }
      self.offset += 1
      return self.token(LessThanToken, pos, pos)
    }
    123 => {
      self.offset += 1
      return self.token(OpenBraceToken, pos, pos)
    }
    _ => ()
  }
  let mut first_non_whitespace = 0
  while self.offset < self.text.length() {
    let code = self.unit(0)
    if code == 123 || code == 60 {
      if code == 60 && self.is_conflict_marker() {
        self.skip_conflict_marker()
        return self.token(ConflictMarkerTrivia, pos, pos)
      }
      break
    }
    if code == 62 || code == 125 {
      self.report(if code == 62 { 1382 } else { 1381 }, self.offset, 1)
    }
    if is_line_break(code) && first_non_whitespace == 0 {
      first_non_whitespace = -1
    } else if !is_white_space(code) && !is_line_break(code) {
      first_non_whitespace = self.offset
    }
    self.offset += 1
  }
  let kind = if first_non_whitespace == -1 {
    JsxTextAllWhiteSpaces
  } else {
    JsxText
  }
  self.token(kind, pos, pos, value=slice_text(self.text, pos, self.offset))
}

///|
fn Scanner::jsx_name(self : Scanner, token : Token) -> Token {
  if !is_identifier_name(token.kind) || self.unit(0) != 45 {
    return token
  }
  let mut segment = self.offset
  let builder = StringBuilder()
  builder.write_string(token.value.unwrap_or(""))
  let mut escaped = token.unicode_escape
  let mut extended = token.extended_unicode_escape
  while true {
    let code = self.point()
    if code == 45 || is_identifier_part(code) {
      self.offset += code_point_width(code)
    } else if code == 92 {
      match self.identifier_escape() {
        Some((value, width)) if is_identifier_part(value) => {
          builder.write_substring(self.text, segment, self.offset - segment)
          builder.write_char(value.unsafe_to_char())
          extended = extended || self.unit(2) == 123
          self.offset += width
          segment = self.offset
          escaped = true
        }
        _ => break
      }
    } else {
      break
    }
  }
  builder.write_substring(self.text, segment, self.offset - segment)
  {
    ..token,
    kind: Identifier,
    end: self.offset,
    value: Some(builder.to_string()),
    unicode_escape: escaped,
    extended_unicode_escape: extended,
  }
}

///|
fn Parser::jsx_delimiter(
  self : Parser,
  kind : SyntaxKind,
  spelling : String,
  in_expression : Bool,
) -> Unit {
  if self.kind() != kind {
    self.error(1005, arguments=[spelling])
  } else if in_expression {
    self.next()
  } else {
    self.token = self.scanner.jsx_text()
  }
}

///|
fn Parser::jsx_identifier(self : Parser) -> Node {
  self.token = self.scanner.jsx_name(self.token)
  if self.token.unicode_escape {
    self.error(17021)
  }
  self.identifier(name=true)
}

///|
fn Parser::jsx_tag(self : Parser, attribute : Bool) -> Node {
  let pos = self.pos()
  let this_keyword = !attribute && self.kind() == ThisKeyword
  let mut result = self.jsx_identifier()
  if self.eat(ColonToken) {
    let name = self.jsx_identifier()
    return self.finish(JsxNamespacedName, pos, children=[
      Single(result),
      Single(name),
    ])
  }
  if this_keyword {
    self.statistics.node_count += 1
    result = { ..result, kind: ThisKeyword, value: None, }
  }
  if !attribute {
    while self.eat(DotToken) {
      let name = self.after_dot(private_name=false, escape=false)
      result = self.finish(PropertyAccessExpression, pos, children=[
        Single(result),
        Single(name),
      ])
    }
  }
  result
}

///|
fn same_jsx_name(left : Node, right : Node) -> Bool {
  let pending = [(left, right)]
  while pending.pop() is Some((left, right)) {
    if left.kind != right.kind {
      return false
    }
    match left.kind {
      Identifier => if left.value != right.value { return false }
      ThisKeyword => ()
      JsxNamespacedName | PropertyAccessExpression =>
        if left.children is [Single(left_outer), Single(left_inner)] &&
          right.children is [Single(right_outer), Single(right_inner)] {
          pending.push((left_inner, right_inner))
          pending.push((left_outer, right_outer))
        } else {
          return false
        }
      _ => return false
    }
  }
  true
}

///|
fn misplaced_jsx_close(child : Node, expected_parent_name : Node?) -> Bool {
  if child.kind == JsxElement &&
    expected_parent_name is Some(parent_name) &&
    child.children is [Single(opening), List(_), Single(closing)] &&
    opening.children is [Single(opening_name), ..] &&
    closing.children is [Single(closing_name)] {
    !same_jsx_name(opening_name, closing_name) &&
    same_jsx_name(parent_name, closing_name)
  } else {
    false
  }
}

///|
fn Parser::finish_jsx_children(self : Parser, frame : JsxFrame) -> Node {
  ignore(self.lists.pop())
  let mut children_end = self.pos()
  let closing = if frame.children.last() is Some(last) &&
    misplaced_jsx_close(last, frame.opening_name) &&
    last.children
    is [Single(opening), List(child_nodes), Single(parent_closing)] {
    let end = child_nodes.end
    let missing_name = self.finish(Identifier, end, end~, value="")
    let missing_close = self.finish(JsxClosingElement, end, end~, children=[
      Single(missing_name),
    ])
    let rewritten = self.finish(JsxElement, opening.pos, end~, children=[
      Single(opening),
      List(child_nodes),
      Single(missing_close),
    ])
    frame.children[frame.children.length() - 1] = rewritten
    children_end = end
    parent_closing
  } else {
    self.jsx_closing(frame.opening_name, frame.parent_name, frame.in_expression)
  }
  let children = node_list(frame.children_pos, children_end, frame.children)
  self.finish(
    if frame.opening_name is None {
      JsxFragment
    } else {
      JsxElement
    },
    frame.opening.pos,
    children=[Single(frame.opening), List(children), Single(closing)],
  )
}

///|
fn Parser::read_jsx_text(self : Parser, token : Token) -> Node {
  self.token = self.scanner.jsx_text()
  let literal = if token.kind == JsxTextAllWhiteSpaces {
    Some({
      flags: 0,
      raw_text: None,
      unterminated: false,
      extended_unicode_escape: false,
      jsx_whitespace_only: true,
    })
  } else {
    None
  }
  self.finish(JsxText, token.pos, value?=token.value, end=token.end, literal?)
}

///|
fn Parser::jsx_closing(
  self : Parser,
  opening_name : Node?,
  parent_name : Node?,
  in_expression : Bool,
) -> Node {
  let pos = self.pos()
  ignore(self.expect(LessThanSlashToken, "</"))
  guard opening_name is Some(open_name) else {
    if self.kind() == GreaterThanToken {
      self.jsx_delimiter(GreaterThanToken, ">", in_expression)
    } else {
      self.error(17015)
    }
    return self.finish(JsxClosingFragment, pos)
  }
  let tag = self.jsx_tag(false)
  let match_opening = same_jsx_name(open_name, tag)
  self.jsx_delimiter(GreaterThanToken, ">", in_expression || !match_opening)
  let closing = self.finish(JsxClosingElement, pos, children=[Single(tag)])
  if !match_opening {
    let (code, target) = if parent_name is Some(parent_name) &&
      same_jsx_name(parent_name, tag) {
      (17008, open_name)
    } else {
      (17002, tag)
    }
    self.scanner.report(code, target.pos, target.end - target.pos, arguments=[
      self.jsx_tag_text(open_name),
    ])
  }
  closing
}

///|
fn Parser::jsx_tag_text(self : Parser, node : Node) -> String {
  slice_text(self.scanner.text, self.node_start(node), node.end)
}
