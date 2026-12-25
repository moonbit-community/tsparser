///|
fn can_attach_js_doc(kind : SyntaxKind) -> Bool {
  match kind {
    ArrowFunction
    | Block
    | BreakStatement
    | CallSignature
    | CaseClause
    | ClassDeclaration
    | ClassExpression
    | ClassStaticBlockDeclaration
    | ConstructSignature
    | Constructor
    | ConstructorType
    | ContinueStatement
    | DebuggerStatement
    | DoStatement
    | EmptyStatement
    | EndOfFileToken
    | EnumDeclaration
    | EnumMember
    | ExportAssignment
    | ExportDeclaration
    | ExportSpecifier
    | ExpressionStatement
    | ForInStatement
    | ForOfStatement
    | ForStatement
    | FunctionDeclaration
    | FunctionExpression
    | FunctionType
    | GetAccessor
    | IfStatement
    | ImportDeclaration
    | ImportEqualsDeclaration
    | IndexSignature
    | InterfaceDeclaration
    | LabeledStatement
    | MethodDeclaration
    | MethodSignature
    | ModuleDeclaration
    | NamedTupleMember
    | NamespaceExportDeclaration
    | Parameter
    | ParenthesizedExpression
    | PropertyAssignment
    | PropertyDeclaration
    | PropertySignature
    | ReturnStatement
    | SemicolonClassElement
    | SetAccessor
    | ShorthandPropertyAssignment
    | SpreadAssignment
    | SwitchStatement
    | ThrowStatement
    | TryStatement
    | TypeAliasDeclaration
    | VariableDeclaration
    | VariableStatement
    | WhileStatement
    | WithStatement => true
    _ => false
  }
}

///|
fn js_doc_accepts_inline(kind : SyntaxKind) -> Bool {
  match kind {
    ArrowFunction
    | ExportSpecifier
    | FunctionExpression
    | Parameter
    | ParenthesizedExpression
    | VariableDeclaration => true
    _ => false
  }
}

///|
fn Parser::attach_js_doc(self : Parser, node : Node) -> Node {
  if (self.context & (FlagJSDoc | FlagJson)) != 0 ||
    !self.scanner.doc_eligible.contains(node.pos) ||
    !can_attach_js_doc(node.kind) {
    return node
  }
  guard self.scanner.doc_ranges.get(node.pos) is Some(ranges) else {
    return node
  }
  let docs = []
  let mut deprecated = false
  for (start, end, leading) in ranges {
    if end <= node.end && (leading || js_doc_accepts_inline(node.kind)) {
      let flags = self.context | FlagJSDoc
      let doc = self.js_doc(start, end, flags)
      if doc.children.last() is Some(List(tags)) &&
        tags.nodes.iter().any(tag => tag.kind == JSDocDeprecatedTag) {
        deprecated = true
      }
      docs.push(doc)
    }
  }
  if docs.is_empty() {
    node
  } else {
    {
      ..node,
      flags: node.flags | (if deprecated { FlagDeprecated } else { 0 }),
      js_doc: Some(docs),
    }
  }
}

///|
fn Parser::doc_node(
  self : Parser,
  kind : SyntaxKind,
  pos : Int32,
  end : Int32,
  flags : Int32,
  value? : String,
  children~ : Array[Child] = [],
) -> Node {
  self.statistics.node_count += 1
  {
    kind,
    pos,
    end,
    flags,
    transform_flags: 0,
    parent_slot: -1,
    value,
    children,
    child_slot_mask: -1,
    operator: None,
    is_type_only: None,
    literal: None,
    multi_line: None,
    js_doc: None,
    js_doc_details: None,
  }
}

///|
fn doc_tag_kind(name : String) -> SyntaxKind {
  match name {
    "arg" | "argument" | "param" => JSDocParameterTag
    "augments" | "extends" => JSDocAugmentsTag
    "author" => JSDocAuthorTag
    "callback" => JSDocCallbackTag
    "class" | "constructor" => JSDocClassTag
    "deprecated" => JSDocDeprecatedTag
    "enum" => JSDocEnumTag
    "implements" => JSDocImplementsTag
    "import" => JSDocImportTag
    "overload" => JSDocOverloadTag
    "override" => JSDocOverrideTag
    "private" => JSDocPrivateTag
    "protected" => JSDocProtectedTag
    "public" => JSDocPublicTag
    "readonly" => JSDocReadonlyTag
    "return" | "returns" => JSDocReturnTag
    "satisfies" => JSDocSatisfiesTag
    "see" => JSDocSeeTag
    "template" => JSDocTemplateTag
    "this" => JSDocThisTag
    "throws" | "exception" => JSDocThrowsTag
    "type" => JSDocTypeTag
    "typedef" => JSDocTypedefTag
    _ => JSDocTag
  }
}

///|
fn doc_whitespace(text : String, pos : Int32, end : Int32) -> Int32 {
  let mut cursor = pos
  while cursor < end {
    let code = code_unit(text, cursor)
    if !is_white_space(code) && !is_line_break(code) {
      break
    }
    cursor += 1
  }
  cursor
}

///|
fn doc_tag_whitespace(text : String, start : Int32, end : Int32) -> Int32 {
  let mut pos = doc_whitespace(text, start, end)
  while pos < end && code_unit(text, pos) == 42 && doc_line_prefix(text, pos) {
    pos = doc_whitespace(text, pos + 1, end)
  }
  pos
}

///|
fn doc_indent(text : String, pos : Int32, end : Int32) -> Int32 {
  let mut cursor = pos
  while cursor < end && is_white_space(code_unit(text, cursor)) {
    cursor += 1
  }
  cursor
}

///|
fn doc_comment_close(text : String, end : Int32) -> Bool {
  code_unit(text, end) == 42 && code_unit(text, end + 1) == 47
}

///|
fn doc_name_end(text : String, pos : Int32, end : Int32) -> Int32 {
  let mut cursor = pos
  while cursor < end {
    let point = code_point(text, cursor)
    if !is_identifier_part(point) && point != 45 {
      break
    }
    cursor += code_point_width(point)
  }
  cursor
}

///|
fn doc_tag_starts(text : String, pos : Int32, end : Int32) -> Array[Int32] {
  let tags = []
  let mut cursor = pos
  let mut line_start = true
  let mut leading_asterisk = true
  let mut backticks = false
  let mut inline_link = false
  let mut previous_tag_name_end = -1
  let mut see_boundary = -1
  while cursor < end {
    let code = code_unit(text, cursor)
    if code == 96 && !tags.is_empty() {
      backticks = !backticks
    } else if code == 123 && code_unit(text, cursor + 1) == 64 {
      inline_link = true
    } else if code == 125 && inline_link {
      inline_link = false
    } else if code == 64 &&
      !backticks &&
      (!inline_link || cursor == see_boundary) &&
      (
        line_start ||
        cursor == previous_tag_name_end ||
        cursor == see_boundary ||
        (
          is_white_space(code_unit(text, cursor - 1)) &&
          !(cursor + 1 < end &&
          (
            is_white_space(code_unit(text, cursor + 1)) ||
            is_line_break(code_unit(text, cursor + 1))
          ))
        )
      ) {
      tags.push(cursor)
      inline_link = false
      previous_tag_name_end = cursor + 1
      if is_identifier_start(code_point(text, cursor + 1)) {
        previous_tag_name_end = doc_name_end(text, cursor + 1, end)
        if slice_text(text, cursor + 1, previous_tag_name_end) == "see" {
          see_boundary = doc_see_boundary(text, previous_tag_name_end, end)
        }
      }
    }
    if is_line_break(code) {
      line_start = true
      leading_asterisk = false
      backticks = false
      inline_link = false
    } else if code == 42 && line_start && !leading_asterisk {
      leading_asterisk = true
    } else if !is_white_space(code) {
      line_start = false
    }
    cursor += 1
  }
  tags
}

///|
fn doc_see_boundary(text : String, start : Int32, end : Int32) -> Int32 {
  let mut cursor = doc_tag_whitespace(text, start, end)
  if code_unit(text, cursor) == 123 {
    if doc_link_prefix(text, cursor, end) is Some(_) {
      return -1
    }
    cursor = doc_whitespace(text, cursor + 1, end)
  }
  while is_identifier_start(code_point(text, cursor)) && cursor < end {
    cursor = doc_name_end(text, cursor, end)
    if code_unit(text, cursor) == 46 || code_unit(text, cursor) == 35 {
      cursor += 1
    } else {
      break
    }
  }
  if cursor < end && code_unit(text, cursor) == 64 {
    cursor
  } else {
    -1
  }
}

///|
fn doc_line_prefix(text : String, pos : Int32) -> Bool {
  let mut previous = pos - 1
  while previous >= 0 {
    let code = code_unit(text, previous)
    if is_line_break(code) {
      return true
    }
    if !is_white_space(code) {
      return false
    }
    previous -= 1
  }
  true
}

///|
fn doc_column(text : String, pos : Int32) -> Int32 {
  let mut line = pos
  while line > 0 && code_unit(text, line - 1) != 10 {
    line -= 1
  }
  pos - line
}

///|
fn doc_newline_end(text : String, pos : Int32, end : Int32) -> Int32 {
  if code_unit(text, pos) == 13 &&
    pos + 1 < end &&
    code_unit(text, pos + 1) == 10 {
    pos + 2
  } else {
    pos + 1
  }
}

///|
fn Parser::js_doc(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node {
  let diagnostic_start = self.js_doc_diagnostic_start
  self.js_doc_diagnostic_start = self.js_doc_diagnostics.length()
  let text = self.scanner.text
  let comment_end = end - 2
  let tags = doc_tag_starts(text, start + 3, comment_end)
  let lead_end = if tags.is_empty() { comment_end } else { tags[0] }
  let children = []
  let first = doc_indent(text, start + 3, lead_end)
  let (synopsis, parts) = if first < lead_end &&
    is_line_break(code_unit(text, first)) {
    let next = doc_newline_end(text, first, lead_end)
    self.doc_comment_parts(text, next, lead_end, start, flags, 0, LineStart)
  } else {
    self.doc_comment_parts(
      text,
      first,
      lead_end,
      start,
      flags,
      doc_column(text, start) + 4,
      AfterAsterisk,
    )
  }
  list_child(children, parts)
  if !tags.is_empty() {
    let nodes = []
    let first_tag = tags[0]
    let first_column = doc_column(text, first_tag)
    let tag_indent = if first_tag - first_column > start {
      first_column
    } else {
      doc_column(text, start) + 4 + first_tag - first
    }
    let mut saw_type = false
    let mut saw_return = false
    let mut index = 0
    while index < tags.length() {
      let tag_end = tags.get(index + 1).unwrap_or(comment_end)
      let tag_start = tags[index]
      let name = self.doc_identifier_at(text, tag_start + 1, tag_end, flags)
      let kind = doc_tag_kind(name.value.unwrap_or(""))
      let duplicate = (kind == JSDocTypeTag && saw_type) ||
        (kind == JSDocReturnTag && saw_return)
      saw_type = saw_type || kind == JSDocTypeTag
      saw_return = saw_return || kind == JSDocReturnTag
      let tag = self.js_doc_tag(
        tag_start,
        tag_end,
        flags,
        name~,
        tag_indent~,
        tag_kind=kind,
        duplicate~,
      )
      index += 1
      let (tag, next) = self.doc_grouped_tag(
        tag,
        tags,
        index,
        comment_end,
        tag_indent~,
      )
      nodes.push(tag)
      index = next
    }
    children.push(List(node_list(tags[0], nodes.last().unwrap().end, nodes)))
  }
  self.js_doc_diagnostic_start = diagnostic_start
  self.doc_node(JSDoc, start, end, flags, value?=synopsis, children~)
}

///|
fn doc_object_annotation(child : Child) -> Bool {
  if child is Single(annotation) &&
    annotation.kind == JSDocTypeExpression &&
    annotation.children is [Single(annotated)] {
    let mut node = annotated
    while node.kind == ArrayType && node.children is [Single(element)] {
      node = element
    }
    return node.kind == ObjectKeyword ||
      (
        node.kind == TypeReference &&
        node.children is [Single(name)] &&
        name.kind == Identifier &&
        name.value == Some("Object")
      )
  }
  false
}

///|
fn doc_array_annotation(annotation : Node?) -> Bool {
  annotation is Some(node) &&
  node.children is [Single(inner)] &&
  inner.kind == ArrayType
}

///|
fn doc_group_tag_kind(text : String, start : Int32, end : Int32) -> SyntaxKind {
  let name_end = doc_name_end(text, start + 1, end)
  match slice_text(text, start + 1, name_end) {
    "prop" | "property" => JSDocPropertyTag
    spelling => doc_tag_kind(spelling)
  }
}

///|
fn Parser::doc_nested_parameter(
  self : Parser,
  tag : Node,
  positions : Array[Int32],
  index : Int32,
  end : Int32,
  depth : Int32,
  tag_indent~ : Int32,
) -> (Node, Int32) {
  if (tag.kind != JSDocParameterTag && tag.kind != JSDocPropertyTag) ||
    depth >= 256 ||
    index >= positions.length() {
    return (tag, index)
  }
  guard tag.children.get(1) is Some(Single(first)) &&
    tag.children.get(2) is Some(Single(second)) else {
    return (tag, index)
  }
  let (annotation, name) = if first.kind == JSDocTypeExpression {
    (first, second)
  } else {
    (second, first)
  }
  if !doc_object_annotation(Single(annotation)) {
    return (tag, index)
  }
  let text = self.scanner.text
  let flags = tag.flags & FlagThisNodeHasError.lnot()
  let children = []
  let mut next = index
  let mut tail = tag.end
  let mut pending_error = false
  while next < positions.length() {
    let start = positions[next]
    let child_end = positions.get(next + 1).unwrap_or(end)
    let kind = doc_group_tag_kind(text, start, child_end)
    if kind != tag.kind && kind != JSDocThisTag && kind != JSDocTemplateTag {
      ignore(self.doc_identifier_at(text, start + 1, child_end, flags))
      break
    }
    let checkpoint = self.checkpoint()
    let child = self.js_doc_tag(
      start,
      child_end,
      flags,
      tag_kind=kind,
      pending_error~,
      tag_indent~,
    )
    if kind == JSDocTemplateTag {
      self.doc_template_order_error(child)
      pending_error = true
      next += 1
      tail = child.end
      continue
    }
    if kind == JSDocThisTag {
      pending_error = false
      next += 1
      tail = child.end
      continue
    }
    let (child, after) = self.doc_nested_parameter(
      child,
      positions,
      next + 1,
      end,
      depth + 1,
      tag_indent~,
    )
    let name_at = if child.js_doc_details
      is Some(PropertyLike(is_name_first=true, ..)) {
      1
    } else {
      2
    }
    if !(child.children.get(name_at) is Some(Single(qualified)) &&
      qualified.kind == QualifiedName &&
      qualified.children is [Single(left), Single(_)] &&
      same_doc_entity_name(left, name)) {
      self.restore(checkpoint)
      break
    }
    pending_error = false
    children.push(Single(child))
    next = after
    tail = child.end
  }
  if children.is_empty() {
    let flags = if pending_error {
      tag.flags | FlagThisNodeHasError
    } else {
      tag.flags
    }
    return ({ ..tag, end: tail, flags, }, next)
  }

  let start = positions[index]
  let literal = {
    ..self.doc_node(
      JSDocTypeLiteral,
      start,
      tail,
      flags | (if pending_error { FlagThisNodeHasError } else { 0 }),
      children~,
    ),
    js_doc_details: Some(
      ObjectType(is_array_type=doc_array_annotation(Some(annotation))),
    ),
  }
  let nested = self.doc_node(JSDocTypeExpression, start, tail, flags, children=[
    Single(literal),
  ])
  let members = [tag.children[0], Single(name), Single(nested)]
  if tag.children.last() is Some(List(comment)) {
    members.push(List(comment))
  }
  let bracketed = tag.js_doc_details
    is Some(PropertyLike(is_bracketed=true, ..))
  (
    {
      ..tag,
      end: tail,
      children: members,
      js_doc_details: Some(
        PropertyLike(is_name_first=true, is_bracketed=bracketed),
      ),
    },
    next,
  )
}

///|
fn same_doc_entity_name(left : Node, right : Node) -> Bool {
  let mut left = left
  let mut right = right
  while left.kind == QualifiedName &&
        right.kind == QualifiedName &&
        left.children is [Single(left_base), Single(left_name)] &&
        right.children is [Single(right_base), Single(right_name)] {
    if left_name.value != right_name.value {
      return false
    }
    left = left_base
    right = right_base
  }
  left.kind == Identifier &&
  right.kind == Identifier &&
  left.value == right.value
}

///|
fn Parser::doc_template_order_error(self : Parser, template : Node) -> Unit {
  if template.children.get(0) is Some(Single(name)) {
    self.record_doc_diagnostics(
      [
        {
          code: 8039,
          start: name.pos,
          length: name.end - name.pos,
          arguments: [],
          related: None,
        },
      ],
      0,
    )
  }
}

///|
fn Parser::doc_grouped_tag(
  self : Parser,
  tag : Node,
  positions : Array[Int32],
  index : Int32,
  end : Int32,
  tag_indent~ : Int32,
) -> (Node, Int32) {
  let signature = tag.kind == JSDocCallbackTag || tag.kind == JSDocOverloadTag
  if !signature && tag.kind != JSDocTypedefTag {
    return self.doc_nested_parameter(tag, positions, index, end, 0, tag_indent~)
  }
  let annotation = match tag.children.get(1) {
    Some(Single(node)) if node.kind == JSDocTypeExpression => Some(node)
    _ => None
  }
  if !signature &&
    annotation is Some(annotation) &&
    !doc_object_annotation(Single(annotation)) {
    return (tag, index)
  }

  let text = self.scanner.text
  let children = []
  let mut replacement = None
  let mut trailing_description = None
  let mut trailing_comment = None
  let mut saw_type_tag = false
  let mut signature_error = false
  let mut duplicate_type = false
  let mut next = index
  let mut tail = positions.get(index).unwrap_or(end)
  let flags = tag.flags & FlagThisNodeHasError.lnot()
  while next < positions.length() {
    let start = positions[next]
    let child_end = positions.get(next + 1).unwrap_or(end)
    let kind = doc_group_tag_kind(text, start, child_end)
    if kind != JSDocThisTag && kind != JSDocTemplateTag {
      let allowed = if signature {
        kind == JSDocParameterTag
      } else {
        kind == JSDocPropertyTag || kind == JSDocTypeTag
      }
      if !allowed {
        ignore(self.doc_identifier_at(text, start + 1, child_end, flags))
        break
      }
    }
    let node = self.js_doc_tag(
      start,
      child_end,
      flags,
      tag_kind=kind,
      tag_indent~,
    )
    if kind == JSDocTemplateTag {
      if signature {
        self.doc_template_order_error(node)
        signature_error = true
      }
      next += 1
      tail = node.end
      break
    }
    let (node, after) = self.doc_nested_parameter(
      node,
      positions,
      next + 1,
      end,
      0,
      tag_indent~,
    )
    next = after
    tail = node.end
    if kind == JSDocTypeTag {
      let type_end = match node.children.get(1) {
        Some(Single(annotation)) => annotation.end
        _ => node.end
      }
      if saw_type_tag {
        duplicate_type = true
        tail = type_end
        self.record_doc_diagnostics(
          [
            {
              code: 8033,
              start: tail,
              length: doc_trivia_token_end(text, tail, child_end) - tail,
              arguments: [],
              related: Some([
                {
                  code: 8034,
                  start: 0,
                  length: 0,
                  arguments: [],
                  related: None,
                },
              ]),
            },
          ],
          0,
        )
        break
      }
      saw_type_tag = true
      replacement = node.children.get(1)
      trailing_description = node.value
      if node.children.last() is Some(List(comment)) {
        trailing_comment = Some(comment)
      }
      tail = type_end
    } else {
      children.push(Single(node))
    }
  }
  if signature && next < positions.length() {
    let checkpoint = self.checkpoint()
    let start = positions[next]
    let child_end = positions.get(next + 1).unwrap_or(end)
    let node = self.js_doc_tag(start, child_end, flags, tag_indent~)
    if node.kind == JSDocReturnTag {
      children.push(Single(node))
      next += 1
      tail = node.end
    } else {
      self.restore(checkpoint)
    }
  }
  if !signature && children.is_empty() && !saw_type_tag {
    return (tag, next)
  }

  let nested = if replacement is Some(Single(node)) &&
    node.kind == JSDocTypeExpression &&
    !doc_object_annotation(Single(node)) {
    // A typedef's object type is allocated before a child type can replace it.
    self.statistics.node_count += 1
    node
  } else if signature {
    self.doc_node(
      JSDocSignature,
      tag.pos,
      tail,
      flags | (if signature_error { FlagThisNodeHasError } else { 0 }),
      children~,
    )
  } else {
    {
      ..self.doc_node(
        JSDocTypeLiteral,
        tag.pos,
        tail,
        flags | (if duplicate_type { FlagThisNodeHasError } else { 0 }),
        children~,
      ),
      js_doc_details: Some(
        ObjectType(is_array_type=doc_array_annotation(annotation)),
      ),
    }
  }
  let members = [tag.children[0]]
  if nested.kind == JSDocTypeExpression {
    members.push(Single(nested))
  }
  for index = 1; index < tag.children.length(); index = index + 1 {
    if tag.children[index] is Single(node) && node.kind != JSDocTypeExpression {
      members.push(Single(node))
    }
  }
  if nested.kind != JSDocTypeExpression {
    members.push(Single(nested))
  }
  if tag.children.last() is Some(List(comment)) {
    members.push(List(comment))
  } else if tag.value is None {
    list_child(members, trailing_comment)
  }
  let tag_end = tail
  let tag_flags = if duplicate_type && nested.kind == JSDocTypeExpression {
    tag.flags | FlagThisNodeHasError
  } else {
    tag.flags
  }
  (
    {
      ..tag,
      end: tag_end,
      flags: tag_flags,
      value: if tag.value is Some(_) {
        tag.value
      } else {
        trailing_description
      },
      children: members,
    },
    next,
  )
}

///|
fn doc_identifier_text(
  text : String,
  start : Int32,
  end : Int32,
) -> (String, Int32) {
  let stop = if is_identifier_start(code_point(text, start)) {
    doc_name_end(text, start, end)
  } else {
    start
  }
  if stop < end && code_unit(text, stop) == 92 {
    let scanner = Scanner::new(slice_text(text, stop, end), JS)
    let suffix = scanner.scan_identifier(false, initial=stop == start)
    return (slice_text(text, start, stop) + suffix, stop + scanner.offset)
  }
  (slice_text(text, start, stop), stop)
}

///|
fn Parser::intern_doc_identifier(self : Parser, value : String) -> String {
  self.statistics.identifier_count += 1
  self.statistics.intern(value)
}

///|
fn Parser::finish_doc_identifier(
  self : Parser,
  value : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node {
  let value = if start < end {
    self.intern_doc_identifier(value)
  } else {
    value
  }
  self.doc_node(Identifier, start, end, flags, value~)
}

///|
fn Parser::doc_identifier_at(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node {
  let (value, stop) = doc_identifier_text(text, start, end)
  self.finish_doc_identifier(value, start, stop, flags)
}

///|
fn Scanner::next_doc_token(self : Scanner) -> Token {
  let text = self.text
  let pos = self.offset
  let end = text.length()
  self.preceding_line_break = false
  self.unterminated = false
  self.unicode_escape = false
  self.extended_unicode_escape = false
  self.invalid_escape = false
  self.token_flags = 0
  if pos >= end {
    return self.token(EndOfFileToken, pos, pos)
  }
  let code = self.point()
  match code {
    9 | 11 | 12 | 32 => {
      self.offset = doc_indent(text, pos, end)
      return self.token(WhitespaceTrivia, pos, pos)
    }
    10 | 13 => {
      self.preceding_line_break = true
      self.offset = doc_newline_end(text, pos, end)
      return self.token(NewLineTrivia, pos, pos)
    }
    _ => ()
  }
  if self.identifier_start(code) || code == 92 {
    let (value, stop) = doc_identifier_text(text, pos, end)
    if pos < stop {
      self.offset = stop
      return self.token(keyword_kind(value), pos, pos, value~)
    }
  }
  self.offset += code_point_width(code)
  let kind = match code {
    64 => AtToken
    42 => AsteriskToken
    123 => OpenBraceToken
    125 => CloseBraceToken
    91 => OpenBracketToken
    93 => CloseBracketToken
    40 => OpenParenToken
    41 => CloseParenToken
    60 => LessThanToken
    62 => GreaterThanToken
    61 => EqualsToken
    44 => CommaToken
    46 => DotToken
    96 => BacktickToken
    35 => HashToken
    _ => Unknown
  }
  self.token(kind, pos, pos)
}

///|
// The first default binding in an @import tag is scanned as a JSDoc token.
// After that binding, the import clause uses ordinary TypeScript tokens.
fn Scanner::extend_doc_import_identifier(
  self : Scanner,
  token : Token,
) -> Token {
  if !is_identifier_name(token.kind) ||
    token.kind == PrivateIdentifier ||
    token.unicode_escape ||
    self.unit(0) != 45 {
    return token
  }
  while self.unit(0) == 45 || self.identifier_part(self.point()) {
    self.offset += code_point_width(self.point())
  }
  let head = slice_text(self.text, token.start, self.offset)
  let value = if self.unit(0) == 92 {
    head + self.scan_identifier(false, initial=false)
  } else {
    head
  }
  self.token(Identifier, token.pos, token.start, value~)
}

///|
fn Parser::next_doc_token(self : Parser) -> Unit {
  self.token = self.scanner.next_doc_token()
}

///|
fn Parser::skip_doc_trivia(self : Parser, stars~ : Bool = false) -> Unit {
  let text = self.scanner.text
  let end = text.length()
  if (self.kind() == WhitespaceTrivia || self.kind() == NewLineTrivia) &&
    doc_whitespace(text, self.pos(), end) == end {
    return
  }
  let mut preceding_break = self.token.preceding_line_break
  while self.kind() == WhitespaceTrivia ||
        self.kind() == NewLineTrivia ||
        (stars && preceding_break && self.kind() == AsteriskToken) {
    if self.kind() == NewLineTrivia {
      preceding_break = true
    } else if self.kind() == AsteriskToken {
      preceding_break = false
    }
    self.next_doc_token()
  }
}

///|
fn Parser::doc_entity_name(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
  kind~ : SyntaxKind = QualifiedName,
) -> Node {
  let mut node = self.doc_identifier_at(text, start, end, flags)
  while node.end < end &&
        code_unit(text, node.end) == 46 &&
        is_identifier_start(code_point(text, node.end + 1)) {
    let next = node.end + 1
    let name = self.doc_identifier_at(text, next, end, flags)
    node = self.doc_node(kind, start, name.end, flags, children=[
      Single(node),
      Single(name),
    ])
  }
  node
}

///|
fn Parser::doc_parameter_name(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> (Node?, Int32) {
  let (value, stop) = doc_identifier_text(text, start, end)
  let mut next = doc_entity_suffix(text, stop, end)
  let mut name = if start == stop {
    if next < end && code_unit(text, next) == 46 {
      self.doc_missing_identifier(start, flags)
    } else {
      return (None, next)
    }
  } else {
    self.finish_doc_identifier(value, start, stop, flags)
  }
  while next < end && code_unit(text, next) == 46 {
    let full_start = next + 1
    let pos = doc_whitespace(text, full_start, end)
    let (value, stop) = doc_identifier_text(text, pos, end)
    let property = if pos == stop {
      self.doc_missing_identifier(full_start, flags)
    } else {
      self.finish_doc_identifier(value, pos, stop, flags)
    }
    next = doc_entity_suffix(text, property.end, end)
    name = self.doc_node(QualifiedName, start, next, flags, children=[
      Single(name),
      Single(property),
    ])
  }
  (Some(name), next)
}

///|
fn Parser::doc_missing_identifier(
  self : Parser,
  pos : Int32,
  flags : Int32,
) -> Node {
  self.record_doc_diagnostics(
    [{ code: 1003, start: pos, length: 0, arguments: [], related: None, }],
    0,
  )
  self.doc_node(Identifier, pos, pos, flags | FlagThisNodeHasError, value="")
}

///|
fn doc_entity_suffix(text : String, pos : Int32, end : Int32) -> Int32 {
  if pos >= end || code_unit(text, pos) != 91 {
    return pos
  }
  let close = doc_whitespace(text, pos + 1, end)
  if close < end && code_unit(text, close) == 93 {
    let next = close + 1
    let dot = doc_whitespace(text, next, end)
    if dot < end && code_unit(text, dot) == 46 {
      dot
    } else {
      next
    }
  } else {
    pos
  }
}

///|
fn Parser::doc_type_namespace(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node? {
  let mut pos = start
  let names = []
  while pos < end {
    let (value, stop) = doc_identifier_text(text, pos, end)
    if pos == stop {
      break
    }
    names.push(self.finish_doc_identifier(value, pos, stop, flags))
    pos = stop
    if code_unit(text, pos) != 46 {
      break
    }
    pos = doc_whitespace(text, pos + 1, end)
  }
  guard names.last() is Some(last) else { return None }
  let trailing_dot = pos > last.end
  let mut node = if trailing_dot {
    let nested = if names.length() > 1 { FlagNestedNamespace } else { 0 }
    self.doc_node(ModuleDeclaration, last.pos, last.end + 1, flags | nested, children=[
      Single(last),
    ])
  } else if names.length() > 1 {
    // IdentifierIsInJSDocNamespace aliases the HasAsyncFunctions bit.
    { ..last, flags: flags | 4096, }
  } else {
    last
  }
  for index = names.length() - 2; index >= 0; index = index - 1 {
    let name = names[index]
    let node_flags = if index > 0 { flags | FlagNestedNamespace } else { flags }
    node = self.doc_node(ModuleDeclaration, name.pos, node.end, node_flags, children=[
      Single(name),
      Single(node),
    ])
  }
  Some(node)
}

///|
fn rebase_doc_diagnostic(diagnostic : Diagnostic, offset : Int32) -> Diagnostic {
  {
    ..diagnostic,
    start: diagnostic.start + offset,
    related: diagnostic.related.map(related => {
      related.map(item => rebase_doc_diagnostic(item, offset))
    }),
  }
}

///|
fn Parser::record_doc_diagnostics(
  self : Parser,
  diagnostics : Array[Diagnostic],
  offset : Int32,
) -> Unit {
  if (self.context & FlagJavaScript) != 0 && (self.context & FlagJson) == 0 {
    for diagnostic in diagnostics {
      let last = self.js_doc_diagnostics.length() - 1
      if last < self.js_doc_diagnostic_start ||
        self.js_doc_diagnostics[last].start != diagnostic.start + offset {
        self.js_doc_diagnostics.push(rebase_doc_diagnostic(diagnostic, offset))
      }
    }
  }
}

///|
fn rebase_doc_node(node : Node, offset : Int32) -> Node {
  {
    ..node,
    pos: node.pos + offset,
    end: node.end + offset,
    children: node.children.map(child => {
      match child {
        Single(node) => Single(rebase_doc_node(node, offset))
        List(list) => List(rebase_doc_list(list, offset))
      }
    }),
  }
}

///|
fn rebase_doc_list(list : NodeList, offset : Int32) -> NodeList {
  {
    ..list,
    pos: list.pos + offset,
    end: list.end + offset,
    nodes: list.nodes.map(node => rebase_doc_node(node, offset)),
  }
}

///|
fn Parser::doc_parser(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
  skip_asterisks~ : Bool = false,
  scan_initial~ : Bool = true,
) -> Parser {
  let scanner = Scanner::new(
    slice_text(self.scanner.text, start, end),
    self.script_kind,
    script_target=self.scanner.script_target,
  )
  new_doc_parser(
    scanner,
    self.script_kind,
    flags,
    self.depth,
    skip_asterisks,
    scan_initial~,
    in_comment=true,
    statistics=self.statistics,
  )
}

///|
fn new_doc_parser(
  scanner : Scanner,
  script_kind : ScriptKind,
  flags : Int32,
  depth : Int32,
  skip_asterisks : Bool,
  scan_initial~ : Bool = true,
  in_comment~ : Bool = false,
  statistics~ : ParseStatistics = ParseStatistics::new(),
) -> Parser {
  scanner.skip_doc_asterisks = skip_asterisks
  Parser::from_scanner(
    scanner,
    script_kind,
    flags,
    source_flags=0,
    depth~,
    scan_initial~,
    lists=if in_comment { [JSDocCommentContext] } else { [] },
    statistics~,
  )
}

///|
pub struct JSDocParseResult {
  root : Node
  diagnostics : Array[Diagnostic]
  parent_index : ParentIndex?
}

///|
fn check_doc_range(text : String, start : Int32, length : Int32) -> Unit {
  if start < 0 ||
    start > text.length() ||
    length < 0 ||
    length > text.length() - start {
    abort("invalid JSDoc range")
  }
}

///|
/// Parse the JSDoc comment in a UTF-16 range, including its delimiters.
pub fn parse_isolated_js_doc(
  text : String,
  start~ : Int32 = 0,
  length~ : Int32 = text.length() - start,
) -> JSDocParseResult? {
  check_doc_range(text, start, length)
  if code_unit(text, start + 1) != 42 ||
    code_unit(text, start + 2) != 42 ||
    code_unit(text, start + 3) == 47 {
    return None
  }
  let flags = FlagJavaScript | FlagJSDoc
  let parser = new_doc_parser(
    Scanner::new(text, JS),
    JS,
    flags,
    0,
    false,
    scan_initial=false,
  )
  let root = parser.js_doc(start, start + length, flags)
  set_transform_flags(root)
  Some({
    root,
    diagnostics: parser.js_doc_diagnostics,
    parent_index: bind_parse_parents(root, true),
  })
}

///|
/// Parse a braced JSDoc type in a UTF-16 range.
pub fn parse_js_doc_type_expression(
  text : String,
  start~ : Int32 = 0,
  length~ : Int32 = text.length() - start,
) -> JSDocParseResult {
  check_doc_range(text, start, length)
  let scanner = Scanner::new(slice_text(text, start, start + length), JS)
  let parser = new_doc_parser(scanner, JS, FlagJavaScript, 0, false)
  let pos = parser.pos()
  ignore(parser.expect(OpenBraceToken, "{"))
  parser.context = FlagJavaScript | FlagJSDoc
  let inner = parser.doc_type()
  parser.context = FlagJavaScript
  let end = if parser.kind() == CloseBraceToken {
    parser.token.end
  } else {
    parser.error(1005, arguments=["}"])
    parser.pos()
  }
  let node = parser.finish(
    JSDocTypeExpression,
    pos,
    children=[Single(inner)],
    end~,
  )
  let root = if start == 0 { node } else { rebase_doc_node(node, start) }
  set_transform_flags(root)
  {
    root,
    parent_index: bind_parse_parents(root, true),
    diagnostics: scanner.diagnostics.map(item => {
      rebase_doc_diagnostic(item, start)
    }),
  }
}

///|
priv struct DocTypeExpression {
  node : Node
  comment_start : Int32
  eof : Bool
}

///|
fn Parser::doc_type_expression(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
  braces_optional~ : Bool = false,
  braces_required~ : Bool = false,
  pending_error~ : Bool = false,
) -> DocTypeExpression? {
  if start >= end {
    return None
  }
  let source = self.scanner.text
  let braces = code_unit(source, start) == 123
  if !braces && !braces_optional && !braces_required {
    return None
  }
  let start_type = if braces { start + 1 } else { start }
  let parser = self.doc_parser(start_type, end, flags, skip_asterisks=true)
  if pending_error {
    parser.scanner.error_epoch += 1
  }
  if braces_required && !braces {
    parser.error(1005, arguments=["{"])
  }
  let inner = parser.doc_type()
  let closed = (braces || braces_required) && parser.kind() == CloseBraceToken
  if (braces || braces_required) && !closed {
    parser.error(1005, arguments=["}"])
  }
  self.source_flags = self.source_flags |
    (
      parser.source_flags &
      (FlagPossiblyContainsDynamicImport | FlagPossiblyContainsImportMeta)
    )
  self.record_doc_diagnostics(parser.scanner.diagnostics, start_type)
  let type_end = start_type +
    (if closed { parser.token.end } else { parser.pos() })
  let errors = if parser.scanner.error_epoch != parser.finished_error_epoch {
    FlagThisNodeHasError
  } else {
    0
  }
  Some({
    node: self.doc_node(JSDocTypeExpression, start, type_end, flags | errors, children=[
      Single(rebase_doc_node(inner, start_type)),
    ]),
    comment_start: if closed {
      type_end
    } else {
      start_type + parser.token.start
    },
    eof: !closed && parser.kind() == EndOfFileToken,
  })
}

///|
fn Parser::doc_heritage_name(
  self : Parser,
  name_end : Int32,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> (Node, Int32, Int32) {
  let text = self.scanner.text
  let braces = code_unit(text, start) == 123
  let expression_pos = if braces { start + 1 } else { start }
  let name_start = doc_whitespace(text, expression_pos, end)
  let (expression_pos, name) = if is_identifier_start(
      code_point(text, name_start),
    ) {
    let node = self.doc_entity_name(
      text,
      name_start,
      end,
      flags,
      kind=PropertyAccessExpression,
    )
    (expression_pos, node)
  } else {
    let missing = if expression_pos == end && !braces {
      name_end
    } else {
      expression_pos
    }
    self.record_doc_diagnostics(
      [{ code: 1003, start: missing, length: 0, arguments: [], related: None, }],
      0,
    )
    (
      missing,
      self.doc_node(
        Identifier,
        missing,
        missing,
        flags | FlagThisNodeHasError,
        value="",
      ),
    )
  }
  let children = [Single(name)]
  let mut expression_end = name.end
  let arguments_pos = doc_whitespace(text, name.end, end)
  if code_unit(text, arguments_pos) == 60 {
    let parser = self.doc_parser(name.end, end, flags, skip_asterisks=true)
    if parser.bracketed_type_arguments() is Some(arguments) {
      children.push(List(rebase_doc_list(arguments, name.end)))
      expression_end = name.end + parser.pos()
    }
    self.record_doc_diagnostics(parser.scanner.diagnostics, name.end)
  }
  let mut pos = expression_end
  let mut errors = 0
  if braces {
    pos = doc_whitespace(text, pos, end)
    if code_unit(text, pos) == 125 {
      pos += 1
    } else {
      let parser = self.doc_parser(pos, end, flags)
      ignore(parser.expect(CloseBraceToken, "}"))
      self.record_doc_diagnostics(parser.scanner.diagnostics, pos)
      errors = FlagThisNodeHasError
    }
  }
  let expression = self.doc_node(
    ExpressionWithTypeArguments,
    expression_pos,
    expression_end,
    flags,
    children~,
  )
  (expression, pos, errors)
}

///|
fn Parser::doc_type(self : Parser) -> Node {
  self.parse_syntax(ReadType(ReadDocType), expression=false)
}

///|
fn Parser::read_doc_type(self : Parser, frames : ParserFrames) -> ParserStep {
  let pos = self.pos()
  let skip_asterisks = self.scanner.skip_doc_asterisks
  self.scanner.skip_doc_asterisks = true
  if self.eat(ModuleKeyword) {
    while self.kind() != CloseBraceToken &&
          self.kind() != CommaToken &&
          self.kind() != EndOfFileToken &&
          self.kind() != WhitespaceTrivia {
      self.next_doc_token()
    }
    self.scanner.skip_doc_asterisks = skip_asterisks
    return ParsedNode(self.finish(JSDocNamepathType, pos))
  }
  let spread = self.eat(DotDotDotToken)
  frames.push_type(FinishDocType(pos, skip_asterisks, spread))
  ReadType(ReadTypeOrPredicate)
}

///|
fn Parser::finish_doc_type(
  self : Parser,
  pos : Int32,
  skip_asterisks : Bool,
  spread : Bool,
  inner : Node,
) -> Node {
  self.scanner.skip_doc_asterisks = skip_asterisks
  let inner = if spread {
    self.finish(JSDocVariadicType, pos, children=[Single(inner)])
  } else {
    inner
  }
  if self.eat(EqualsToken) {
    self.finish(JSDocOptionalType, pos, children=[Single(inner)])
  } else {
    inner
  }
}

///|
fn Parser::read_doc_function_type(self : Parser) -> ParserStep {
  let pos = self.pos()
  self.next()
  ignore(self.expect(OpenParenToken, "("))
  self.enter_type_list(JSDocParameters, CompleteDocFunctionType(pos))
}

///|
fn Parser::read_doc_function_parameter(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let children = []
  let named = self.kind() == ThisKeyword || self.kind() == NewKeyword
  if named {
    children.push(Single(self.identifier(name=true)))
    ignore(self.expect(ColonToken, ":"))
  }
  let child_slot_mask = child_slots([false, false, named, false, true])
  frames.push_type(
    FinishTypeNode(statement_header(Parameter, pos, children, child_slot_mask~)),
  )
  ReadType(ReadDocType)
}

///|
fn Parser::read_doc_function_return(
  self : Parser,
  pos : Int32,
  params : NodeList,
  frames : ParserFrames,
) -> ParserStep {
  let children = [List(params)]
  if self.eat(ColonToken) {
    frames.push_type(
      FinishTypeNode(statement_header(JSDocFunctionType, pos, children)),
    )
    ReadType(ReadReturnAnnotation)
  } else {
    ParsedNode(self.finish(JSDocFunctionType, pos, children~))
  }
}

///|
fn Parser::doc_link_name(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node {
  let mut name = self.doc_entity_name(text, start, end, flags)
  if name.end + 1 < end &&
    code_unit(text, name.end) == 46 &&
    code_unit(text, name.end + 1) == 35 {
    let pos = name.end + 1
    let missing = self.doc_node(Identifier, pos, pos, flags, value="")
    name = self.doc_node(QualifiedName, start, pos, flags, children=[
      Single(name),
      Single(missing),
    ])
  }
  while name.end < end &&
        code_unit(text, name.end) == 35 &&
        is_identifier_start(code_point(text, name.end + 1)) {
    let part_start = name.end + 1
    let part_end = doc_name_end(text, part_start, end)
    let part = self.finish_doc_identifier(
      slice_text(text, part_start, part_end),
      part_start,
      part_end,
      flags,
    )
    name = self.doc_node(JSDocMemberName, start, part_end, flags, children=[
      Single(name),
      Single(part),
    ])
  }
  name
}

///|
fn Parser::doc_link_at(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node? {
  guard doc_link_prefix(text, start, end) is Some((kind, keyword_end)) else {
    return None
  }
  let body = doc_whitespace(text, keyword_end, end)
  let name = if body < end && is_identifier_start(code_point(text, body)) {
    Some(self.doc_link_name(text, body, end, flags))
  } else {
    None
  }
  let label_start = if body == end {
    keyword_end
  } else {
    doc_whitespace(text, name.map(node => node.end).unwrap_or(body), end)
  }
  let mut close = label_start
  while close < end &&
        code_unit(text, close) != 125 &&
        !is_line_break(code_unit(text, close)) {
    close += 1
  }
  let label = slice_text(text, label_start, close)
  let children = []
  child(children, name)
  let end = if close < end { doc_newline_end(text, close, end) } else { close }
  Some(self.doc_node(kind, start, end, flags, value=label, children~))
}

///|
fn doc_link_prefix(
  text : String,
  start : Int32,
  end : Int32,
) -> (SyntaxKind, Int32)? {
  if start >= end ||
    code_unit(text, start) != 123 ||
    code_unit(text, start + 1) != 64 {
    return None
  }
  let stop = doc_name_end(text, start + 2, end)
  let kind = match slice_text(text, start + 2, stop) {
    "link" => JSDocLink
    "linkcode" => JSDocLinkCode
    "linkplain" => JSDocLinkPlain
    _ => return None
  }
  Some((kind, stop))
}

///|
fn Parser::doc_name_reference(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> (Node, Int32, Bool) {
  let text = self.scanner.text
  let braced = start < end && code_unit(text, start) == 123
  let base = if braced { start + 1 } else { start }
  let parser = self.doc_parser(base, end, flags, scan_initial=braced)
  if !braced {
    let (value, stop) = doc_identifier_text(text, start, end)
    if start == stop {
      let token_end = if !doc_comment_close(text, end) && start == end {
        end + 1
      } else {
        doc_trivia_token_end(text, start, end)
      }
      self.record_doc_diagnostics(
        [
          {
            code: 1003,
            start,
            length: token_end - start,
            arguments: [],
            related: None,
          },
        ],
        0,
      )
      self.statistics.identifier_count += 1
      let missing = self.doc_node(
        Identifier,
        start,
        start,
        flags | FlagThisNodeHasError,
        value="",
      )
      return (
        self.doc_node(JSDocNameReference, start, start, flags, children=[
          Single(missing),
        ]),
        start,
        false,
      )
    }
    parser.scanner.offset = stop - start
    parser.token = parser.scanner.token(keyword_kind(value), 0, 0, value~)
  }
  let mut name = parser.entity_name(allow_reserved=false)
  let entity_pos = name.pos
  while parser.kind() == PrivateIdentifier {
    let token = parser.token
    let value = token.value.unwrap_or("")
    parser.next_unchecked()
    let member_name = parser.finish(
      Identifier,
      token.start + 1,
      end=token.end,
      value=self.intern_doc_identifier(slice_text(value, 1, value.length())),
      flags=if token.extended_unicode_escape { 256 } else { 0 },
    )
    name = parser.finish(JSDocMemberName, entity_pos, children=[
      Single(name),
      Single(member_name),
    ])
  }
  let closed = braced && parser.kind() == CloseBraceToken
  if braced && !closed {
    parser.error(1005, arguments=["}"])
  }
  let end_pos = if closed { parser.token.end } else { parser.pos() }
  let compact = !braced && parser.kind() == EndOfFileToken
  let comment_start = if closed || compact {
    end_pos
  } else {
    parser.token.start
  }
  let reference = parser.finish(
    JSDocNameReference,
    start - base,
    children=[Single(name)],
    end=end_pos,
  )
  self.record_doc_diagnostics(parser.scanner.diagnostics, base)
  (rebase_doc_node(reference, base), base + comment_start, compact)
}

///|
priv enum DocTextState {
  LineStart
  AfterAsterisk
  Text
  Backticks
}

///|
fn trim_doc_newlines(text : String) -> String {
  let mut start = 0
  while code_unit(text, start) == 10 ||
        (code_unit(text, start) == 13 && code_unit(text, start + 1) != 10) {
    start += 1
  }
  if start == 0 {
    text
  } else {
    slice_text(text, start, text.length())
  }
}

///|
fn Parser::doc_comment_parts(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  list_start : Int32,
  flags : Int32,
  initial_indent : Int32,
  initial_state : DocTextState,
  initial_margin~ : String = "",
  first_token_full_start? : Int32,
  tag_comment~ : Bool = false,
  trim_leading_newlines~ : Bool = true,
) -> (String?, NodeList?) {
  let parts = []
  let mut cursor = start
  let mut part_pos = list_start
  let mut buffer = StringBuilder()
  buffer.write_string(initial_margin)
  let mut indent = initial_indent + initial_margin.length()
  let mut margin = if initial_margin.is_empty() {
    None
  } else {
    Some(initial_indent)
  }
  let mut state = initial_state
  while cursor < end {
    let code = code_unit(text, cursor)
    if is_line_break(code) {
      let next = doc_newline_end(text, cursor, end)
      buffer.write_substring(text, cursor, next - cursor)
      cursor = next
      indent = 0
      state = LineStart
      continue
    }
    if is_white_space(code) && (state is LineStart || state is AfterAsterisk) {
      let next = doc_indent(text, cursor, end)
      let width = next - cursor
      if margin is Some(column) && indent + width > column {
        let start = column - indent
        let prefix = if start < 0 { (width + start).max(0) } else { start }
        buffer.write_substring(text, cursor + prefix, width - prefix)
        if tag_comment {
          state = Text
        }
      }
      indent += width
      cursor = next
      continue
    }
    if code == 42 && state is LineStart {
      indent += 1
      cursor += 1
      state = AfterAsterisk
      continue
    }
    if code == 123 &&
      !(state is Backticks) &&
      self.doc_link_at(text, cursor, end, flags) is Some(link) {
      let mut value = buffer.to_string()
      if !tag_comment && parts.is_empty() {
        value = trim_doc_newlines(value)
      }
      let part_end = if cursor == start {
        first_token_full_start.unwrap_or(cursor)
      } else {
        cursor
      }
      parts.push(self.doc_node(JSDocText, part_pos, part_end, flags, value~))
      parts.push(link)
      buffer = StringBuilder()
      cursor = link.end
      part_pos = cursor
      state = Text
      continue
    }
    if margin is None || margin == Some(0) {
      margin = Some(indent)
    }
    state = if tag_comment && code == 96 {
      if state is Backticks {
        Text
      } else {
        Backticks
      }
    } else if state is Backticks {
      Backticks
    } else {
      Text
    }
    let width = code_point_width(code_point(text, cursor)).min(end - cursor)
    buffer.write_substring(text, cursor, width)
    cursor += width
    indent += width
  }
  let mut value = buffer.to_string()
  if tag_comment && trim_leading_newlines {
    value = trim_doc_newlines(value)
  }
  let value = value.trim_end().to_owned()
  if parts.is_empty() {
    (if value.is_empty() { None } else { Some(value) }, None)
  } else {
    if !value.is_empty() {
      parts.push(self.doc_node(JSDocText, part_pos, end, flags, value~))
    }
    (None, Some(node_list(list_start, end, parts)))
  }
}

///|
fn doc_trailing_indent(
  text : String,
  start : Int32,
  end : Int32,
  indent : Int32,
) -> String? {
  let mut pos = end
  while pos > start && !is_line_break(code_unit(text, pos - 1)) {
    pos -= 1
  }
  if pos > start && pos < end {
    Some(slice_text(text, (pos + indent).min(end), end))
  } else {
    None
  }
}

///|
fn Parser::doc_author_comment(
  self : Parser,
  text : String,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> (String?, NodeList?) {
  let mut stop = start
  let mut in_email = false
  let mut email_end = false
  while stop < end {
    let code = code_unit(text, stop)
    if is_line_break(code) || (code == 64 && !in_email) {
      break
    }
    if code == 60 {
      in_email = true
    }
    stop += 1
    if code == 62 && in_email {
      email_end = true
      break
    }
  }
  let author = slice_text(text, start, stop)
  let (description, parts) = self.doc_comment_parts(
    text,
    stop,
    end,
    stop,
    flags,
    doc_column(text, stop),
    if email_end {
      Text
    } else {
      AfterAsterisk
    },
    tag_comment=true,
    trim_leading_newlines=!email_end,
  )
  if description is Some(description) {
    (Some(author + description), None)
  } else {
    let author_end = if parts is Some(_) { stop } else { end }
    let nodes = [
      self.doc_node(JSDocText, start, author_end, flags, value=author),
    ]
    if parts is Some(parts) {
      nodes.append(parts.nodes[:])
    }
    (None, Some(node_list(start, end, nodes)))
  }
}

///|
fn Parser::missing_js_doc_type(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> Node {
  let text = self.scanner.text
  let code = code_unit(text, start)
  let length = if is_white_space(code) && start < end {
    doc_indent(text, start, end) - start
  } else if is_line_break(code) && start < end {
    doc_newline_end(text, start, end) - start
  } else if start < end || !doc_comment_close(text, end) {
    1
  } else {
    0
  }
  self.record_doc_diagnostics(
    [{ code: 1110, start, length, arguments: [], related: None, }],
    0,
  )
  self.statistics.identifier_count += 1
  let name = self.doc_node(
    Identifier,
    start,
    start,
    flags | FlagThisNodeHasError,
    value="",
  )
  let type_ = self.doc_node(TypeReference, start, start, flags, children=[
    Single(name),
  ])
  self.doc_node(JSDocTypeExpression, start, start, flags, children=[
    Single(type_),
  ])
}

///|
fn Parser::doc_import_tag(
  self : Parser,
  start : Int32,
  name_end : Int32,
  end : Int32,
  flags : Int32,
) -> (Array[Node], Int32, Int32) {
  let text = self.scanner.text
  if doc_comment_close(text, end) && doc_whitespace(text, name_end, end) == end {
    let token_end = doc_trivia_token_end(text, name_end, end)
    self.record_doc_diagnostics(
      [
        {
          code: 1109,
          start: name_end,
          length: token_end - name_end,
          arguments: [],
          related: None,
        },
      ],
      0,
    )
    self.statistics.identifier_count += 1
    let missing = self.doc_node(
      Identifier,
      name_end,
      name_end,
      flags | FlagThisNodeHasError,
      value="",
    )
    return ([missing], end, end)
  }
  let parser = self.doc_parser(start, end, flags, skip_asterisks=true)
  parser.next()
  let first = parser.scanner.extend_doc_import_identifier(parser.token)
  parser.token = { ..first, pos: first.start, }
  parser.scanner.skip_doc_asterisks = false
  let pos = parser.pos()
  let identifier = if parser.is_identifier() {
    Some(parser.identifier())
  } else {
    None
  }
  let clause = parser.import_clause(
    pos,
    identifier,
    Some(TypeKeyword),
    in_doc=true,
  )
  let specifier = parser.module_specifier()
  let attributes = parser.import_attributes()
  self.record_doc_diagnostics(parser.scanner.diagnostics, start)
  let nodes = []
  if clause is Some(clause) {
    nodes.push(rebase_doc_node(clause, start))
  }
  nodes.push(rebase_doc_node(specifier, start))
  if attributes is Some(attributes) {
    nodes.push(rebase_doc_node(attributes, start))
  }
  (nodes, start + parser.pos(), start + parser.token.start)
}

///|
fn doc_trivia_token_end(text : String, pos : Int32, end : Int32) -> Int32 {
  if pos >= end {
    pos
  } else if is_line_break(code_unit(text, pos)) {
    doc_newline_end(text, pos, end)
  } else {
    doc_indent(text, pos, end).max(pos + 1)
  }
}

///|
fn Parser::doc_template_parameters(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
) -> (NodeList, Int32, Int32?) {
  let boundary = if code_unit(self.scanner.text, end) == 64 {
    end + 1
  } else {
    end
  }
  let parser = self.doc_parser(start, boundary, flags, scan_initial=false)
  parser.next_doc_token()
  let parameters = []
  while true {
    parser.skip_doc_trivia()
    if parser.doc_template_parameter() is Some(parameter) {
      parameters.push(rebase_doc_node(parameter, start))
    }
    parser.skip_doc_trivia(stars=true)
    if parser.kind() != CommaToken {
      break
    }
    parser.next_doc_token()
  }
  self.record_doc_diagnostics(parser.scanner.diagnostics, start)
  let stop = (start + parser.pos()).min(end)
  if parser.kind() == EndOfFileToken {
    (node_list(start, stop, parameters), end, Some(stop))
  } else {
    (node_list(start, stop, parameters), stop, None)
  }
}

///|
fn Parser::doc_template_parameter(self : Parser) -> Node? {
  let pos = self.pos()
  let bracketed = self.kind() == OpenBracketToken
  if bracketed {
    self.next_doc_token()
    self.skip_doc_trivia()
  }
  let modifiers = self.parse_modifiers(
    permit_const=true,
    allow_decorators=false,
  )
  let token = self.token
  let name = if is_identifier_name(token.kind) {
    let name = self.finish(
      Identifier,
      token.start,
      end=token.end,
      value=self.intern_doc_identifier(token.value.unwrap_or("")),
    )
    self.next_doc_token()
    Some(name)
  } else {
    self.error(1069)
    ignore(self.finish(Identifier, self.pos(), value=""))
    None
  }
  let default_type = if bracketed {
    self.skip_doc_trivia()
    ignore(self.expect(EqualsToken, "="))
    let type_ = self.doc_type()
    ignore(self.expect(CloseBracketToken, "]"))
    Some(type_)
  } else {
    None
  }
  guard name is Some(name) else { return None }
  let children = []
  list_child(children, modifiers)
  children.push(Single(name))
  child(children, default_type)
  let child_slot_mask = child_slots([
    modifiers is Some(_),
    true,
    false,
    bracketed,
  ])
  Some(self.finish(TypeParameter, pos, children~, child_slot_mask~))
}

///|
fn Parser::js_doc_tag(
  self : Parser,
  start : Int32,
  end : Int32,
  flags : Int32,
  name~ : Node = self.doc_identifier_at(
    self.scanner.text,
    start + 1,
    end,
    flags,
  ),
  tag_indent~ : Int32,
  tag_kind? : SyntaxKind,
  duplicate~ : Bool = false,
  pending_error~ : Bool = false,
) -> Node {
  let text = self.scanner.text
  let name_end = name.end
  let name = if name.pos == name.end {
    self.record_doc_diagnostics(
      [
        {
          code: 1003,
          start: name.pos,
          length: 0,
          arguments: [],
          related: None,
        },
      ],
      0,
    )
    { ..name, flags: flags | FlagThisNodeHasError, }
  } else if pending_error {
    { ..name, flags: flags | FlagThisNodeHasError, }
  } else {
    name
  }
  let kind = tag_kind.unwrap_or(doc_tag_kind(name.value.unwrap_or("")))
  let children = [Single(name)]
  let mut comment_end = end
  let mut pos = doc_tag_whitespace(text, name_end, end)
  let mut initial_margin = if pos < end {
    doc_trailing_indent(text, name_end, pos, tag_indent)
  } else {
    None
  }
  let mut comment_full_start = None
  let mut compact_end = None
  let mut errors = 0
  let mut details = None
  if duplicate {
    self.record_doc_diagnostics(
      [
        {
          code: 1223,
          start: name.pos,
          length: pos - name.pos,
          arguments: [name.value.unwrap_or("")],
          related: None,
        },
      ],
      0,
    )
  }

  match kind {
    JSDocAugmentsTag | JSDocImplementsTag => {
      let has_braces = code_unit(text, pos) == 123
      let (expression, rest, error_flags) = self.doc_heritage_name(
        name_end, pos, end, flags,
      )
      if (has_braces || expression.children.length() > 1) &&
        doc_comment_close(text, end) {
        compact_end = Some(rest)
      }
      children.push(Single(expression))
      pos = if has_braces { doc_whitespace(text, rest, end) } else { rest }
      if has_braces &&
        pos + 1 == end &&
        code_unit(text, pos) == 42 &&
        doc_comment_close(text, end) {
        // After a braced name the ordinary scanner can finish a token at the comment delimiter.
        comment_end = end + 1
      }
      errors = error_flags
    }
    JSDocParameterTag | JSDocPropertyTag => {
      let before = self.doc_type_expression(pos, end, flags)
      let name_pos = before
        .map(annotation => annotation.node.end)
        .unwrap_or(name_end)
      if before is Some(annotation) {
        pos = if annotation.eof {
          annotation.node.end
        } else {
          doc_tag_whitespace(text, annotation.comment_start, end)
        }
      }
      let bracketed = code_unit(text, pos) == 91
      details = Some(
        PropertyLike(is_name_first=before is None, is_bracketed=bracketed),
      )
      if bracketed {
        pos = doc_whitespace(text, pos + 1, end)
      }
      let quoted = code_unit(text, pos) == 96
      if quoted {
        pos += 1
      }
      let (argument, after_name) = self.doc_parameter_name(
        text, pos, end, flags,
      )
      let argument = if argument is Some(argument) {
        argument
      } else {
        let unclosed_annotation = before is Some(annotation) &&
          (annotation.node.flags & FlagThisNodeHasError) != 0
        let position = if unclosed_annotation ||
          (pos == end && doc_comment_close(text, end)) {
          name_pos
        } else {
          pos
        }
        self.doc_missing_identifier(position, flags)
      }
      pos = if argument.pos == argument.end { argument.end } else { after_name }
      if quoted {
        self.statistics.node_count += 1
        if code_unit(text, pos) == 96 {
          pos += 1
        }
      }
      if bracketed {
        let mut cursor = doc_whitespace(text, pos, end)
        if code_unit(text, cursor) == 61 {
          let start = cursor
          let parser = self.doc_parser(start, end, flags)
          ignore(parser.consume_token())
          ignore(parser.expression_allow_in())
          cursor = start + parser.token.start
          self.record_doc_diagnostics(parser.scanner.diagnostics, start)
        }
        if code_unit(text, cursor) == 93 {
          pos = cursor + 1
          if doc_comment_close(text, end) &&
            doc_whitespace(text, pos, end) == end {
            compact_end = Some(pos)
          }
        }
      }
      let last_name = pos
      pos = doc_tag_whitespace(text, pos, end)
      initial_margin = if pos < end {
        doc_trailing_indent(text, last_name, pos, tag_indent)
      } else {
        None
      }
      if before is None {
        children.push(Single(argument))
        let after = if doc_link_prefix(text, pos, end) is Some(_) {
          None
        } else {
          self.doc_type_expression(pos, end, flags)
        }
        if after is Some(annotation) {
          children.push(Single(annotation.node))
          pos = annotation.comment_start
          if annotation.eof && doc_comment_close(text, end) {
            compact_end = Some(annotation.node.end)
          }
        }
      } else {
        child(children, before.map(annotation => annotation.node))
        children.push(Single(argument))
      }
    }
    JSDocTemplateTag => {
      let annotation = self.doc_type_expression(pos, end, flags)
      let list_pos = annotation
        .map(type_ => type_.node.end)
        .unwrap_or(if pos == end { name_end } else { pos })
      child(children, annotation.map(type_ => type_.node))
      let (parameters, rest, compact) = if annotation is Some(type_) &&
        type_.eof {
        // The template-name parse creates a missing identifier after the constraint.
        self.statistics.node_count += 1
        (node_list(list_pos, list_pos, []), end, Some(list_pos))
      } else {
        self.doc_template_parameters(list_pos, end, flags)
      }
      children.push(List(parameters))
      pos = rest
      compact_end = compact
    }
    JSDocTypeTag
    | JSDocThisTag
    | JSDocEnumTag
    | JSDocReturnTag
    | JSDocSatisfiesTag
    | JSDocThrowsTag
    | JSDocTypedefTag => {
      let annotation = self.doc_type_expression(
        pos,
        end,
        flags,
        braces_optional=kind == JSDocTypeTag ||
          kind == JSDocThisTag ||
          kind == JSDocEnumTag,
        braces_required=kind == JSDocSatisfiesTag,
        pending_error=duplicate,
      )
      if annotation is Some(annotation) {
        children.push(Single(annotation.node))
        pos = if kind == JSDocTypedefTag {
          doc_tag_whitespace(text, annotation.comment_start, end)
        } else if kind == JSDocThisTag {
          doc_whitespace(text, annotation.comment_start, end)
        } else {
          annotation.comment_start
        }
        let has_braces = code_unit(text, annotation.node.pos) == 123
        if (!has_braces || annotation.eof) && doc_comment_close(text, end) {
          compact_end = Some(annotation.node.end)
        }
      } else if kind == JSDocTypeTag ||
        kind == JSDocThisTag ||
        kind == JSDocEnumTag {
        let start = if doc_comment_close(text, end) { name_end } else { end }
        children.push(Single(self.missing_js_doc_type(start, end, flags)))
      }
      if duplicate && annotation is None {
        errors = FlagThisNodeHasError
      }
      if kind == JSDocTypedefTag {
        if self.doc_type_namespace(text, pos, end, flags) is Some(type_name) {
          children.push(Single(type_name))
          pos = doc_whitespace(text, type_name.end, end)
        }
        compact_end = Some(
          match children.last() {
            Some(Single(node)) => node.end
            _ => name_end
          },
        )
      }
    }
    JSDocCallbackTag =>
      if self.doc_type_namespace(text, pos, end, flags) is Some(name) {
        children.push(Single(name))
        pos = doc_whitespace(text, name.end, end)
      }
    JSDocSeeTag =>
      if code_unit(text, pos) != 91 && doc_link_prefix(text, pos, end) is None {
        let name_pos = if pos == end && doc_comment_close(text, end) {
          name_end
        } else {
          pos
        }
        let (reference, rest, compact) = self.doc_name_reference(
          name_pos, end, flags,
        )
        children.push(Single(reference))
        if compact {
          compact_end = Some(reference.end)
        }
        comment_full_start = Some(reference.end)
        pos = rest
      }
    JSDocImportTag => {
      let (imports, import_end, rest) = self.doc_import_tag(
        start + 1,
        name_end,
        end,
        flags,
      )
      for node in imports {
        children.push(Single(node))
      }
      pos = rest
      compact_end = Some(import_end)
    }
    _ => ()
  }
  let (synopsis, comment) = if kind == JSDocAuthorTag {
    self.doc_author_comment(
      text,
      if pos == end && doc_comment_close(text, end) {
        name_end
      } else {
        pos
      },
      comment_end,
      flags,
    )
  } else {
    let parses_signature = kind == JSDocTypedefTag ||
      kind == JSDocCallbackTag ||
      kind == JSDocOverloadTag
    let list_start = comment_full_start.unwrap_or(pos)
    let indent = if parses_signature || initial_margin is Some(_) {
      tag_indent
    } else {
      tag_indent + list_start - start
    }
    self.doc_comment_parts(
      text,
      pos,
      comment_end,
      list_start,
      flags,
      indent,
      if parses_signature {
        LineStart
      } else {
        AfterAsterisk
      },
      initial_margin=if parses_signature {
        ""
      } else {
        initial_margin.unwrap_or("")
      },
      first_token_full_start?=comment_full_start,
      tag_comment=true,
    )
  }
  list_child(children, comment)
  let tag_end = if synopsis is None &&
    compact_end is Some(compact_end) &&
    comment is None {
    compact_end
  } else {
    comment_end
  }
  {
    ..self.doc_node(
      kind,
      start,
      tag_end,
      flags | errors,
      value?=synopsis,
      children~,
    ),
    js_doc_details: details,
  }
}
