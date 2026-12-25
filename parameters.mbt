///|
priv struct ParameterHeader {
  pos : Int32
  children : Array[Child]
  has_modifiers : Bool
  spread : Bool
  top_level : Bool
}

///|
priv enum ParameterCompletion {
  MethodParameters(MethodParametersFrame)
  ArrowParameters(ArrowParametersFrame)
  IndexParameters(Int32, Array[Child], Bool, Bool)
  TypeSignatureParameters(StatementHeader)
}

///|
priv struct ParameterList {
  pos : Int32
  nodes : Array[Node]
  outer_await : Bool
  completion : ParameterCompletion
  mut trailing_comma : Bool
}

///|
fn Parser::start_parameters(
  self : Parser,
  outer_await : Bool,
  completion : ParameterCompletion,
  frames : ParserFrames,
) -> ParserStep {
  if self.expect(OpenParenToken, "(") {
    self.enter_parameter_list(outer_await, completion)
  } else {
    let missing = node_list(self.pos(), self.pos(), [], missing=true)
    self.continue_after_parameters(completion, missing, false, frames)
  }
}

///|
fn Parser::enter_parameter_list(
  self : Parser,
  outer_await : Bool,
  completion : ParameterCompletion,
) -> ParserStep {
  self.lists.push(Parameters)
  ReadParameterList({
    pos: self.pos(),
    nodes: [],
    outer_await,
    completion,
    trailing_comma: false,
  })
}

///|
fn Parser::read_parameter_list(
  self : Parser,
  list : ParameterList,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(Parameters) {
    Some(FreshElement) => self.read_parameter(list, frames)
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_parameter(list, start, node, frames)
    }
    None => self.finish_parameter_list(list, frames)
  }
}

///|
fn Parser::append_parameter(
  self : Parser,
  list : ParameterList,
  start : Int32,
  parameter : Node,
  frames : ParserFrames,
) -> ParserStep {
  list.nodes.push(parameter)
  let separator = self.delimited_separator(Parameters, start)
  list.trailing_comma = separator is CommaSeparator
  if separator is EndOfList {
    self.finish_parameter_list(list, frames)
  } else {
    ReadParameterList(list)
  }
}

///|
fn Parser::finish_parameter_list(
  self : Parser,
  list : ParameterList,
  frames : ParserFrames,
) -> ParserStep {
  ignore(self.lists.pop())
  let parameters = node_list(
    list.pos,
    self.pos(),
    list.nodes,
    trailing_comma=list.trailing_comma,
  )
  let closed = if list.completion is IndexParameters(_, _, _, _) {
    self.expect(CloseBracketToken, "]")
  } else {
    self.expect(CloseParenToken, ")")
  }
  self.continue_after_parameters(list.completion, parameters, closed, frames)
}

///|
fn Parser::continue_after_parameters(
  self : Parser,
  completion : ParameterCompletion,
  parameters : NodeList,
  closed : Bool,
  frames : ParserFrames,
) -> ParserStep {
  match completion {
    MethodParameters(header) =>
      self.finish_method_signature(header, parameters, frames)
    ArrowParameters(header) =>
      self.finish_arrow_parameters(header, parameters, closed, frames)
    IndexParameters(pos, children, in_class, has_modifiers) =>
      self.finish_index_signature(
        pos, children, in_class, has_modifiers, parameters, frames,
      )
    TypeSignatureParameters(header) => {
      header.children.push(List(parameters))
      ignore(self.expect(EqualsGreaterThanToken, "=>"))
      frames.push_type(FinishTypeNode(header))
      ReadType(ReadReturnAnnotation)
    }
  }
}

///|
fn Parser::read_parameter(
  self : Parser,
  list : ParameterList,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let start = self.token.start
  let children = []
  let context = self.context
  self.context = (context & FlagAwait.lnot()) |
    (if list.outer_await { FlagAwait } else { 0 })
  let modifiers = self.parse_modifiers()
  list_child(children, modifiers)
  self.context = context
  if self.kind() == ThisKeyword {
    frames.push_statement(FinishParameterListElement(list, start))
    children.push(Single(self.identifier(name=true)))
    if self.eat(ColonToken) {
      frames.push_statement(FinishThisParameter(pos, children, modifiers))
      return ReadType(StartType)
    }
    return self.finish_this_parameter(pos, children, modifiers, None)
  }
  let top_level = self.top_level
  self.top_level = false
  let spread = self.optional_token(DotDotDotToken)
  child(children, spread)
  if list.completion is ArrowParameters(header) &&
    header.speculation is Some(attempt) &&
    !is_binding_word(self.kind()) &&
    !(self.kind() is (OpenBraceToken | OpenBracketToken)) {
    ignore(self.lists.pop())
    self.top_level = top_level
    self.context = header.context
    return self.reject_arrow(attempt, header.allow_arrow_return_type, frames)
  }
  frames.push_statement(FinishParameterListElement(list, start))
  frames.push_statement(
    ContinueParameterName({
      pos,
      children,
      has_modifiers: modifiers is Some(_),
      spread: spread is Some(_),
      top_level,
    }),
  )
  ReadBindingName(18009)
}

///|
fn Parser::finish_this_parameter(
  self : Parser,
  pos : Int32,
  children : Array[Child],
  modifiers : NodeList?,
  annotation : Node?,
) -> ParserStep {
  child(children, annotation)
  if modifiers is Some(list) && list.nodes.get(0) is Some(modifier) {
    self.scanner.report(1433, modifier.pos, modifier.end - modifier.pos)
  }
  let child_slot_mask = child_slots([
    modifiers is Some(_),
    false,
    true,
    false,
    annotation is Some(_),
  ])
  ParsedNode(self.finish(Parameter, pos, children~, child_slot_mask~))
}

///|
fn Parser::finish_parameter_name(
  self : Parser,
  header : ParameterHeader,
  name : Node,
  frames : ParserFrames,
) -> ParserStep {
  if name.pos == name.end && !header.has_modifiers && is_modifier(self.kind()) {
    self.next()
  }
  header.children.push(Single(name))
  let question = self.optional_token(QuestionToken)
  child(header.children, question)
  let optional = question is Some(_)
  if self.eat(ColonToken) {
    frames.push_statement(FinishParameterAnnotation(header, optional))
    ReadType(StartType)
  } else {
    self.finish_parameter_annotation(header, optional, None, frames)
  }
}

///|
fn Parser::finish_parameter_annotation(
  self : Parser,
  header : ParameterHeader,
  optional : Bool,
  annotation : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let { pos, children, has_modifiers, spread, top_level, } = header
  child(children, annotation)
  let initializer = self.eat(EqualsToken)
  let child_slot_mask = child_slots([
    has_modifiers,
    spread,
    true,
    optional,
    annotation is Some(_),
    initializer,
  ])
  if initializer {
    frames.push_statement(
      FinishParameterInitializer(
        statement_header(Parameter, pos, children, child_slot_mask~),
        top_level,
      ),
    )
    ReadAssignment(true)
  } else {
    let parameter = self.finish(Parameter, pos, children~, child_slot_mask~)
    self.top_level = top_level
    ParsedNode(parameter)
  }
}
