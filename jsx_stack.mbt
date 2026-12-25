///|
priv struct JsxTagHeader {
  pos : Int32
  name : Node
  parent_name : Node?
  in_expression : Bool
  children : Array[Child]
}

///|
priv struct JsxAttributeList {
  header : JsxTagHeader
  pos : Int32
  attributes : Array[Node]
}

///|
priv struct JsxFrame {
  opening : Node
  opening_name : Node?
  parent_name : Node?
  in_expression : Bool
  children_pos : Int32
  children : Array[Node]
}

///|
priv enum JsxContinuation {
  BeginAdjacentJsx
  AppendAdjacentJsx(Array[Node])
  AppendJsxChild(JsxFrame, Int32)
  AppendJsxAttribute(JsxAttributeList, Int32)
  FinishJsxExpression(Int32, Array[Child], Bool, Int32)
  FinishJsxSpread(Int32, Int32)
}

///|
fn read_jsx_element(must_be_unary : Bool, frames : ParserFrames) -> ParserStep {
  if !must_be_unary {
    frames.push_jsx(BeginAdjacentJsx)
  }
  ReadJsxOpening(true, None)
}

///|
fn Parser::read_jsx_opening(
  self : Parser,
  in_expression : Bool,
  parent_name : Node?,
) -> ParserStep {
  let pos = self.pos()
  self.next()
  if self.kind() == GreaterThanToken {
    self.token = self.scanner.jsx_text()
    let opening = self.finish(JsxOpeningFragment, pos)
    return self.enter_jsx_children(opening, None, parent_name, in_expression)
  }
  let name = self.jsx_tag(false)
  let header = {
    pos,
    name,
    parent_name,
    in_expression,
    children: [Single(name)],
  }
  if (self.context & FlagJavaScript) == 0 && self.eat(LessThanToken) {
    self.enter_type_list(TypeArguments, CompleteJsxTypeArguments(header))
  } else {
    self.start_jsx_attributes(header)
  }
}

///|
fn Parser::start_jsx_attributes(
  self : Parser,
  header : JsxTagHeader,
) -> ParserStep {
  self.lists.push(JsxAttributesContext)
  ReadJsxAttributes({ header, pos: self.pos(), attributes: [], })
}

///|
fn Parser::read_jsx_attributes(
  self : Parser,
  list : JsxAttributeList,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(JsxAttributesContext) {
    Some(FreshElement) => {
      frames.push_jsx(AppendJsxAttribute(list, self.token.start))
      self.read_jsx_attribute(frames)
    }
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_jsx_attribute(list, start, node)
    }
    None => self.finish_jsx_attributes(list)
  }
}

///|
fn Parser::append_jsx_attribute(
  self : Parser,
  list : JsxAttributeList,
  start : Int32,
  node : Node,
) -> ParserStep {
  self.append_undelimited_element(
    JsxAttributesContext,
    start,
    node,
    list.attributes,
  )
  ReadJsxAttributes(list)
}

///|
fn Parser::finish_jsx_attributes(
  self : Parser,
  list : JsxAttributeList,
) -> ParserStep {
  ignore(self.lists.pop())
  let attributes = node_list(list.pos, self.pos(), list.attributes)
  let attributes = self.finish(JsxAttributes, list.pos, children=[
    List(attributes),
  ])
  let { pos, name, parent_name, in_expression, children, } = list.header
  children.push(Single(attributes))
  if self.kind() != GreaterThanToken {
    ignore(self.expect(SlashToken, "/"))
    self.jsx_delimiter(GreaterThanToken, ">", in_expression)
    ParsedNode(self.finish(JsxSelfClosingElement, pos, children~))
  } else {
    self.token = self.scanner.jsx_text()
    let opening = self.finish(JsxOpeningElement, pos, children~)
    self.enter_jsx_children(opening, Some(name), parent_name, in_expression)
  }
}

///|
fn Parser::read_jsx_attribute(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if self.eat(OpenBraceToken) {
    ignore(self.expect(DotDotDotToken, "..."))
    frames.push_jsx(FinishJsxSpread(pos, self.context))
    self.context = self.context & FlagDecorator.lnot()
    return ReadCommaExpression
  }
  let children = [Single(self.jsx_tag(true))]
  if self.kind() == EqualsToken {
    self.token = self.scanner.next(jsx_attribute=true)
    match self.kind() {
      StringLiteral => children.push(Single(self.literal()))
      OpenBraceToken => {
        frames.push_statement(
          FinishStatementBody(statement_header(JsxAttribute, pos, children)),
        )
        return self.read_jsx_expression(true, frames)
      }
      LessThanToken => {
        frames.push_statement(
          FinishStatementBody(statement_header(JsxAttribute, pos, children)),
        )
        return read_jsx_element(false, frames)
      }
      _ => self.error(1145)
    }
  }
  ParsedNode(self.finish(JsxAttribute, pos, children~))
}

///|
fn Parser::read_jsx_expression(
  self : Parser,
  attribute : Bool,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  self.next()
  if self.kind() == CloseBraceToken {
    self.jsx_delimiter(CloseBraceToken, "}", attribute)
    return ParsedNode(self.finish(JsxExpression, pos))
  }
  let children = []
  if !attribute {
    child(children, self.optional_token(DotDotDotToken))
  }
  frames.push_jsx(FinishJsxExpression(pos, children, attribute, self.context))
  self.context = self.context & FlagDecorator.lnot()
  ReadCommaExpression
}

///|
fn Parser::enter_jsx_children(
  self : Parser,
  opening : Node,
  opening_name : Node?,
  parent_name : Node?,
  in_expression : Bool,
) -> ParserStep {
  self.lists.push(JsxChildrenContext)
  ReadJsxChildren({
    opening,
    opening_name,
    parent_name,
    in_expression,
    children_pos: self.pos(),
    children: [],
  })
}

///|
fn Parser::read_jsx_children(
  self : Parser,
  frame : JsxFrame,
  frames : ParserFrames,
) -> ParserStep {
  self.scanner.offset = self.pos()
  self.token = self.scanner.jsx_text()
  let token = self.token
  match token.kind {
    EndOfFileToken => {
      if frame.opening_name is Some(open) {
        self.report_node(17008, open, arguments=[self.jsx_tag_text(open)])
      } else {
        self.scanner.report(
          17014,
          frame.opening.pos,
          frame.opening.end - frame.opening.pos,
        )
      }
      ParsedNode(self.finish_jsx_children(frame))
    }
    JsxText | JsxTextAllWhiteSpaces => {
      let node = self.read_jsx_text(token)
      self.append_jsx_child(frame, token.start, node)
    }
    OpenBraceToken => {
      frames.push_jsx(AppendJsxChild(frame, token.start))
      self.read_jsx_expression(false, frames)
    }
    LessThanToken => {
      frames.push_jsx(AppendJsxChild(frame, token.start))
      ReadJsxOpening(false, frame.opening_name)
    }
    _ => ParsedNode(self.finish_jsx_children(frame))
  }
}

///|
fn Parser::append_jsx_child(
  self : Parser,
  frame : JsxFrame,
  start : Int32,
  node : Node,
) -> ParserStep {
  frame.children.push(node)
  if self.token.start == start || misplaced_jsx_close(node, frame.opening_name) {
    ParsedNode(self.finish_jsx_children(frame))
  } else {
    ReadJsxChildren(frame)
  }
}

///|
fn Parser::resume_jsx(
  self : Parser,
  frame : JsxContinuation,
  node : Node,
  frames : ParserFrames,
) -> ParserStep {
  match frame {
    BeginAdjacentJsx =>
      if self.kind() == LessThanToken {
        frames.push_jsx(AppendAdjacentJsx([node]))
        ReadJsxOpening(true, None)
      } else {
        ParsedNode(node)
      }
    AppendAdjacentJsx(preceding) =>
      if self.kind() == LessThanToken {
        preceding.push(node)
        frames.push_jsx(AppendAdjacentJsx(preceding))
        ReadJsxOpening(true, None)
      } else {
        self.finish_adjacent_jsx(preceding, node)
      }
    AppendJsxChild(parent, start) => self.append_jsx_child(parent, start, node)
    AppendJsxAttribute(list, start) =>
      self.append_jsx_attribute(list, start, node)
    FinishJsxExpression(pos, children, attribute, context) => {
      self.context = context
      children.push(Single(node))
      self.jsx_delimiter(CloseBraceToken, "}", attribute)
      ParsedNode(self.finish(JsxExpression, pos, children~))
    }
    FinishJsxSpread(pos, context) => {
      self.context = context
      ignore(self.expect(CloseBraceToken, "}"))
      ParsedNode(self.finish(JsxSpreadAttribute, pos, children=[Single(node)]))
    }
  }
}

///|
fn Parser::finish_adjacent_jsx(
  self : Parser,
  preceding : Array[Node],
  last : Node,
) -> ParserStep {
  let top = preceding[0].pos
  let mut result = last
  while preceding.pop() is Some(left) {
    let comma = self.finish(CommaToken, result.pos, end=result.pos)
    let start = self.node_start({ ..left, pos: top, })
    self.scanner.report(2657, start, result.end - start)
    result = self.finish(BinaryExpression, left.pos, children=[
      Single(left),
      Single(comma),
      Single(result),
    ])
  }
  ParsedNode(result)
}
