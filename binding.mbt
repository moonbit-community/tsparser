///|
priv struct BindingPattern {
  pos : Int32
  elements_pos : Int32
  context : Int32
  list_context : ListContext
  elements : Array[Node]
  mut trailing_comma : Bool
}

///|
fn Parser::binding_name(
  self : Parser,
  private_diagnostic~ : Int32 = 18016,
) -> Node {
  self.parse_statement_stack(ReadBindingName(private_diagnostic))
}

///|
fn Parser::read_binding_name(
  self : Parser,
  private_diagnostic : Int32,
) -> ParserStep {
  let pos = self.pos()
  let list_context = match self.kind() {
    OpenBraceToken => ObjectBindings
    OpenBracketToken => ArrayBindings
    PrivateIdentifier => {
      self.error(private_diagnostic)
      return ParsedNode(self.identifier(name=true))
    }
    _ => return ParsedNode(self.binding_identifier())
  }
  self.next()
  let context = self.context
  self.context = context & FlagDisallowIn.lnot()
  self.lists.push(list_context)
  ReadBindingElements({
    pos,
    elements_pos: self.pos(),
    context,
    list_context,
    elements: [],
    trailing_comma: false,
  })
}

///|
fn Parser::read_binding_elements(
  self : Parser,
  pattern : BindingPattern,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(pattern.list_context) {
    None => self.finish_binding_pattern(pattern)
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_binding_element(pattern, start, node)
    }
    Some(FreshElement) => {
      let start = self.token.start
      let pos = self.pos()
      let in_array = pattern.list_context is ArrayBindings
      if in_array && self.kind() == CommaToken {
        let node = self.finish(OmittedExpression, pos)
        return self.append_binding_element(pattern, start, node)
      }
      frames.push_statement(FinishBindingElement(pattern, start))
      let children = []
      let spread = self.optional_token(DotDotDotToken)
      child(children, spread)
      if !in_array {
        let binding = is_binding_word(self.kind())
        children.push(Single(self.property_name()))
        if binding && self.kind() != ColonToken {
          return self.finish_binding_element(
            pos,
            children,
            spread is Some(_),
            false,
            frames,
          )
        }
        ignore(self.expect(ColonToken, ":"))
      }
      frames.push_statement(
        FinishBindingName(pos, children, spread is Some(_), !in_array),
      )
      ReadBindingName(18016)
    }
  }
}

///|
fn Parser::finish_binding_element(
  self : Parser,
  pos : Int32,
  children : Array[Child],
  spread : Bool,
  property : Bool,
  frames : ParserFrames,
) -> ParserStep {
  let initializer = self.eat(EqualsToken)
  let child_slot_mask = child_slots([spread, property, true, initializer])
  if initializer {
    frames.push_statement(
      FinishStatementBody(
        statement_header(BindingElement, pos, children, child_slot_mask~),
      ),
    )
    ReadAssignment(true)
  } else {
    ParsedNode(self.finish(BindingElement, pos, children~, child_slot_mask~))
  }
}

///|
fn Parser::append_binding_element(
  self : Parser,
  pattern : BindingPattern,
  start : Int32,
  node : Node,
) -> ParserStep {
  pattern.elements.push(node)
  let separator = self.delimited_separator(pattern.list_context, start)
  pattern.trailing_comma = separator is CommaSeparator
  if separator is EndOfList {
    self.finish_binding_pattern(pattern)
  } else {
    ReadBindingElements(pattern)
  }
}

///|
fn Parser::finish_binding_pattern(
  self : Parser,
  pattern : BindingPattern,
) -> ParserStep {
  ignore(self.lists.pop())
  self.context = pattern.context
  let elements = node_list(
    pattern.elements_pos,
    self.pos(),
    pattern.elements,
    trailing_comma=pattern.trailing_comma,
  )
  let kind = if pattern.list_context is ArrayBindings {
    ignore(self.expect(CloseBracketToken, "]"))
    ArrayBindingPattern
  } else {
    ignore(self.expect(CloseBraceToken, "}"))
    ObjectBindingPattern
  }
  ParsedNode(self.finish(kind, pattern.pos, children=[List(elements)]))
}
