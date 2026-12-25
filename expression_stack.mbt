///|
priv struct ExpressionElementHeader {
  kind : SyntaxKind
  pos : Int32
  children : Array[Child]
  mask : Int32
  allow_in : Bool
}

///|
priv enum ExpressionElement {
  ElementReady(Node)
  ElementNeedsValue(ExpressionElementHeader?)
  ElementNeedsName(ObjectPropertyHeader)
  ElementNeedsMethod(MethodHeader)
}

///|
fn Parser::finish_expression_element(
  self : Parser,
  header : ExpressionElementHeader?,
  value : Node,
) -> Node {
  match header {
    None => value
    Some(header) => {
      header.children.push(Single(value))
      self.finish(
        header.kind,
        header.pos,
        children=header.children,
        child_slot_mask=header.mask,
      )
    }
  }
}

///|
fn Parser::parse_expression_element(
  self : Parser,
  element : ExpressionElement,
) -> Node {
  match element {
    ElementNeedsName(header) =>
      self.parse_expression_element(
        self.object_property_after_name(header, self.property_name()),
      )
    ElementNeedsMethod(header) => self.parse_statement_stack(ReadMethod(header))
    ElementReady(node) => node
    ElementNeedsValue(header) => {
      let value = if header is Some({ allow_in: true, .. }) {
        self.assignment_allow_in()
      } else {
        self.assignment()
      }
      self.finish_expression_element(header, value)
    }
  }
}

///|
priv struct ExpressionList {
  context : ListContext
  completion : ExpressionListCompletion
  list_pos : Int32
  elements : Array[Node]
  mut trailing_comma : Bool
}

///|
priv struct InvocationHeader {
  pos : Int32
  target : Node
  optional : Node?
  types : NodeList?
  kind : SyntaxKind
}

///|
priv enum ExpressionListCompletion {
  FinishLiteralList(Token, SyntaxKind, SyntaxKind, Bool)
  FinishInvocationList(InvocationHeader)
}

///|
priv struct TemplateFrame {
  pos : Int32
  head : Node
  spans_pos : Int32
  spans : Array[Node]
  tagged : Bool
}

///|
priv struct ArrowSpeculation {
  checkpoint : Checkpoint
  token_start : Int32
}

///|
priv struct ArrowParametersFrame {
  pos : Int32
  modifier : NodeList?
  type_parameters : NodeList?
  context : Int32
  allow_arrow_return_type : Bool
  speculation : ArrowSpeculation?
}

///|
priv struct ArrowBodyFrame {
  pos : Int32
  children : Array[Child]
  child_slot_mask : Int32
  context : Int32
  top_level : Bool
  speculation : ArrowSpeculation?
}

///|
priv enum ExpressionFrame {
  ContinueComma
  ContinueAssignment(Bool)
  FinishThenBranch(Node, Node, Int32, Bool)
  FinishConditional(Node, Node, Node, Node)
  FinishGroup(Int32, Int32)
  ContinueBinary(Int32)
  CheckExponentiation(Token)
  FinishBinary(Node, Node)
  FinishBinaryAssertion(Node, SyntaxKind, Int32)
  FinishUnary(UnaryPrefix)
  FinishUnaryAssertion(Int32)
  FinishPostfixUpdate(Int32)
  FinishPrefixUpdate(Int32, SyntaxKind)
  BeginMemberAccess(Int32, MemberAccessMode)
  FinishElementAccess(Int32, Node, Node?, MemberAccessMode, Int32)
  FinishNewTarget(Int32)
  FinishTemplateSpan(TemplateFrame, Int32, Int32)
  FinishTaggedTemplate(Int32, Node, Node?, NodeList?, MemberAccessMode)
  FinishComputedProperty(
    ExpressionList,
    Int32,
    ObjectPropertyHeader,
    Int32,
    Int32,
  )
  FinishListElement(
    ExpressionList,
    Int32,
    ExpressionElementHeader?,
    Int32,
    Int32,
  )
  FinishYield(Int32, Array[Child])
  FinishAsyncArrowProbe(Checkpoint, Bool)
  FinishAsyncArrowName(Int32, Node, Bool)
  FinishArrowBody(ArrowBodyFrame)
  FinishArrowReturn(ArrowParametersFrame, NodeList)
}

///|
fn Parser::parse_expression_stack(self : Parser, initial : ParserStep) -> Node {
  self.parse_syntax(initial, expression=true)
}

///|
fn Parser::read_assignment(
  self : Parser,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep {
  if self.kind() == YieldKeyword &&
    ((self.context & FlagYield) != 0 || await_or_yield_operand(self.peek())) {
    let pos = self.pos()
    self.next()
    let children = []
    if !self.token.preceding_line_break &&
      (self.kind() == AsteriskToken || self.starts_expression()) {
      child(children, self.optional_token(AsteriskToken))
      frames.push_expression(FinishYield(pos, children))
      return ReadAssignment(true)
    }
    return ParsedNode(self.finish(YieldExpression, pos, children~))
  }
  if self.try_arrow(allow_arrow_return_type, frames) is Some(arrow) {
    return arrow
  }
  self.read_async_arrow_or_assignment(allow_arrow_return_type, frames)
}

///|
fn read_assignment_binary(
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep {
  frames.push_expression(ContinueAssignment(allow_arrow_return_type))
  ReadBinary(1)
}

///|
fn Parser::continue_assignment(
  self : Parser,
  left : Node,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep {
  if self.kind() == EqualsGreaterThanToken && left.kind == Identifier {
    return self.simple_arrow(
      left.pos,
      left,
      None,
      allow_arrow_return_type,
      frames,
    )
  }
  if is_left_hand_side_expression(left.kind) && is_assignment(self.kind()) {
    frames.push_expression(FinishBinary(left, self.consume_token()))
    return ReadAssignment(allow_arrow_return_type)
  }
  if self.kind() == QuestionToken {
    let question = self.consume_token()
    frames.push_expression(
      FinishThenBranch(left, question, self.context, allow_arrow_return_type),
    )
    self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
    return ReadAssignment(false)
  }
  ParsedNode(left)
}

///|
fn Parser::continue_binary(
  self : Parser,
  first : Node,
  minimum : Int32,
  frames : ParserFrames,
) -> ParserStep {
  self.token = self.scanner.rescan_greater(self.token)
  let kind = self.kind()
  let priority = binary_precedence(kind, (self.context & FlagDisallowIn) == 0)
  let assertion = kind == AsKeyword || kind == SatisfiesKeyword
  if priority < minimum || (assertion && self.token.preceding_line_break) {
    return ParsedNode(first)
  }
  if assertion {
    self.next()
    let expression = if kind == AsKeyword {
      AsExpression
    } else {
      SatisfiesExpression
    }
    frames.push_expression(FinishBinaryAssertion(first, expression, minimum))
    ReadType(StartType)
  } else {
    let operator = self.consume_token()
    frames.push_expression(ContinueBinary(minimum))
    frames.push_expression(FinishBinary(first, operator))
    ReadBinary(
      if kind == AsteriskAsteriskToken {
        priority
      } else {
        priority + 1
      },
    )
  }
}

///|
fn Parser::read_unary(
  self : Parser,
  operand : Bool,
  frames : ParserFrames,
) -> ParserStep {
  if self.unary_prefix() is Some(prefix) {
    frames.push_expression(FinishUnary(prefix))
    return ReadUnary(true)
  }
  let pos = self.pos()
  let operator = self.kind()
  if operator == LessThanToken {
    if !self.scanner.jsx {
      self.next()
      frames.push_expression(FinishUnaryAssertion(pos))
      return ReadType(StartType)
    }
    let next = self.peek().kind
    if operand || is_identifier_name(next) || next == GreaterThanToken {
      return read_jsx_element(operand, frames)
    }
  }
  if operator == PlusPlusToken || operator == MinusMinusToken {
    self.next()
    frames.push_expression(FinishPrefixUpdate(pos, operator))
  } else {
    frames.push_expression(FinishPostfixUpdate(pos))
  }
  ReadLeftHandSide(true)
}

///|
fn Parser::read_left_hand_side(
  self : Parser,
  calls : Bool,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if calls {
    match self.kind() {
      ImportKeyword => {
        let next = self.peek().kind
        if next is (OpenParenToken | LessThanToken | DotToken) {
          return ReadMemberAccess(
            pos,
            self.import_expression(next),
            CallMemberAccess,
          )
        }
      }
      SuperKeyword => {
        frames.push_expression(BeginMemberAccess(pos, CallMemberAccess))
        return self.read_super_expression()
      }
      _ => ()
    }
  }
  frames.push_expression(
    BeginMemberAccess(
      pos,
      if calls {
        InitialMemberAccess
      } else {
        NewTargetAccess
      },
    ),
  )
  ReadPrimary
}

///|
fn Parser::read_primary(self : Parser, frames : ParserFrames) -> ParserStep {
  let pos = self.pos()
  match self.kind() {
    FunctionKeyword => ReadFunction(FunctionExpression, None)
    ClassKeyword => ReadClass(ClassExpression, None)
    AtToken => {
      let modifiers = self.parse_modifiers()
      if self.kind() == ClassKeyword {
        ReadClass(ClassExpression, modifiers)
      } else {
        self.scanner.report(1109, self.pos(), 0)
        let children = []
        list_child(children, modifiers)
        ParsedNode(self.finish(MissingDeclaration, pos, children~))
      }
    }
    AsyncKeyword if self.peek().kind == FunctionKeyword &&
      !self.peek().preceding_line_break => {
      let modifier = self.consume_token()
      ReadFunction(
        FunctionExpression,
        Some(node_list(modifier.pos, modifier.end, [modifier])),
      )
    }
    OpenParenToken => {
      self.next()
      frames.push_expression(FinishGroup(pos, self.context))
      self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
      ReadCommaExpression
    }
    OpenBracketToken =>
      self.start_expression_list(
        ArrayExpressions,
        ArrayLiteralExpression,
        CloseBracketToken,
      )
    OpenBraceToken =>
      self.start_expression_list(
        ObjectProperties,
        ObjectLiteralExpression,
        CloseBraceToken,
      )
    NoSubstitutionTemplateLiteral | TemplateHead =>
      self.read_expression_template(false, frames)
    NewKeyword => {
      self.next()
      if self.eat(DotToken) {
        let name = self.identifier(name=true)
        return ParsedNode(
          self.finish(
            MetaProperty,
            pos,
            children=[Single(name)],
            operator=NewKeyword,
          ),
        )
      }
      frames.push_expression(FinishNewTarget(pos))
      ReadLeftHandSide(false)
    }
    _ => ParsedNode(self.primary_atom())
  }
}

///|
fn Parser::start_expression_list(
  self : Parser,
  context : ListContext,
  kind : SyntaxKind,
  close : SyntaxKind,
) -> ParserStep {
  let open = self.token
  self.next()
  self.enter_expression_list(
    context,
    FinishLiteralList(open, kind, close, self.token.preceding_line_break),
  )
}

///|
fn Parser::enter_expression_list(
  self : Parser,
  context : ListContext,
  completion : ExpressionListCompletion,
) -> ParserStep {
  self.lists.push(context)
  ReadExpressionList({
    context,
    completion,
    list_pos: self.pos(),
    elements: [],
    trailing_comma: false,
  })
}

///|
fn Parser::read_expression_list(
  self : Parser,
  list : ExpressionList,
  frames : ParserFrames,
) -> ParserStep {
  guard self.next_list_element(list.context) is Some(next) else {
    return self.finish_expression_list(list)
  }
  let start = self.token.start
  let list_context = self.context
  if list.context is ArgumentExpressions && next is FreshElement {
    self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
  }
  let element = match next {
    ReusedElement(node) => ElementReady(self.consume_reused_node(node))
    FreshElement =>
      if list.context is ObjectProperties {
        self.object_property_start()
      } else {
        self.array_element_start()
      }
  }
  self.continue_expression_element(list, start, element, list_context, frames)
}

///|
fn Parser::continue_expression_element(
  self : Parser,
  list : ExpressionList,
  start : Int32,
  element : ExpressionElement,
  list_context : Int32,
  frames : ParserFrames,
) -> ParserStep {
  match element {
    ElementNeedsName(header) => {
      let pos = self.pos()
      self.next()
      frames.push_expression(
        FinishComputedProperty(list, start, header, pos, list_context),
      )
      self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
      ReadCommaExpression
    }
    ElementReady(node) => {
      self.context = list_context
      self.append_expression_element(list, start, node)
    }
    ElementNeedsMethod(header) => {
      frames.push_expression(
        FinishListElement(list, start, None, self.context, list_context),
      )
      ReadMethod(header)
    }
    ElementNeedsValue(header) => {
      frames.push_expression(
        FinishListElement(list, start, header, self.context, list_context),
      )
      if header is Some({ allow_in: true, .. }) {
        self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
      }
      ReadAssignment(true)
    }
  }
}

///|
fn Parser::append_expression_element(
  self : Parser,
  list : ExpressionList,
  start : Int32,
  node : Node,
) -> ParserStep {
  list.elements.push(node)
  let separator = self.delimited_separator(list.context, start)
  list.trailing_comma = separator is CommaSeparator
  if separator is EndOfList {
    self.finish_expression_list(list)
  } else {
    ReadExpressionList(list)
  }
}

///|
fn Parser::finish_expression_list(
  self : Parser,
  list : ExpressionList,
) -> ParserStep {
  ignore(self.lists.pop())
  let elements = node_list(
    list.list_pos,
    self.pos(),
    list.elements,
    trailing_comma=list.trailing_comma,
  )
  match list.completion {
    FinishLiteralList(open, kind, close, multi_line) => {
      self.expect_close(close, Some(open))
      ParsedNode(
        self.finish(kind, open.pos, children=[List(elements)], multi_line~),
      )
    }
    FinishInvocationList(header) => {
      ignore(self.expect(CloseParenToken, ")"))
      self.finish_invocation(header, Some(elements))
    }
  }
}

///|
fn Parser::read_expression_template(
  self : Parser,
  tagged : Bool,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let head = self.template_head(tagged)
  if head.kind == NoSubstitutionTemplateLiteral {
    return ParsedNode(head)
  }
  self.read_template_span(
    { pos, head, spans_pos: self.pos(), spans: [], tagged, },
    frames,
  )
}

///|
fn Parser::read_template_span(
  self : Parser,
  template : TemplateFrame,
  frames : ParserFrames,
) -> ParserStep {
  frames.push_expression(FinishTemplateSpan(template, self.pos(), self.context))
  self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
  ReadCommaExpression
}

///|
fn Parser::finish_template_span(
  self : Parser,
  template : TemplateFrame,
  pos : Int32,
  value : Node,
  frames : ParserFrames,
) -> ParserStep {
  let literal = self.template_span_end(template.tagged)
  template.spans.push(
    self.finish(TemplateSpan, pos, children=[Single(value), Single(literal)]),
  )
  if literal.kind == TemplateMiddle {
    self.read_template_span(template, frames)
  } else {
    let spans = node_list(template.spans_pos, self.pos(), template.spans)
    ParsedNode(
      self.finish(TemplateExpression, template.pos, children=[
        Single(template.head),
        List(spans),
      ]),
    )
  }
}

///|
fn Parser::resume_expression(
  self : Parser,
  frame : ExpressionFrame,
  value : Node,
  frames : ParserFrames,
) -> ParserStep {
  match frame {
    ContinueComma => {
      if self.kind() != CommaToken {
        return ParsedNode(value)
      }
      frames.push_expression(ContinueComma)
      frames.push_expression(FinishBinary(value, self.consume_token()))
      ReadAssignment(true)
    }
    ContinueAssignment(allow_arrow_return_type) =>
      self.continue_assignment(value, allow_arrow_return_type, frames)
    FinishAsyncArrowProbe(checkpoint, allow_arrow_return_type) => {
      let arrow = value.kind == Identifier &&
        self.kind() == EqualsGreaterThanToken &&
        !self.token.preceding_line_break
      self.restore(checkpoint)
      if arrow {
        let pos = self.pos()
        let modifier = self.consume_token()
        frames.push_expression(
          FinishAsyncArrowName(pos, modifier, allow_arrow_return_type),
        )
        ReadBinary(1)
      } else {
        read_assignment_binary(allow_arrow_return_type, frames)
      }
    }
    FinishAsyncArrowName(pos, modifier, allow_arrow_return_type) =>
      self.simple_arrow(
        pos,
        value,
        Some(node_list(pos, modifier.end, [modifier])),
        allow_arrow_return_type,
        frames,
      )
    FinishThenBranch(condition, question, context, allow_arrow_return_type) => {
      self.context = context
      let has_colon = self.kind() == ColonToken
      let colon = self.expect_token(ColonToken, ":")
      frames.push_expression(
        FinishConditional(condition, question, value, colon),
      )
      if has_colon {
        ReadAssignment(allow_arrow_return_type)
      } else {
        self.error(1005, arguments=[":"])
        ParsedNode(self.finish(Identifier, self.pos(), value=""))
      }
    }
    FinishConditional(condition, question, when_true, colon) =>
      ParsedNode(
        self.finish(ConditionalExpression, condition.pos, children=[
          Single(condition),
          Single(question),
          Single(when_true),
          Single(colon),
          Single(value),
        ]),
      )
    FinishGroup(pos, context) => {
      self.context = context
      ignore(self.expect(CloseParenToken, ")"))
      ParsedNode(
        self.finish(ParenthesizedExpression, pos, children=[Single(value)]),
      )
    }
    ContinueBinary(minimum) => self.continue_binary(value, minimum, frames)
    CheckExponentiation(prefix) => {
      self.check_exponentiation_operand(prefix, value)
      ParsedNode(value)
    }
    FinishBinary(left, operator) =>
      ParsedNode(
        self.finish(BinaryExpression, left.pos, children=[
          Single(left),
          Single(operator),
          Single(value),
        ]),
      )
    FinishBinaryAssertion(left, kind, minimum) => {
      let assertion = self.finish(kind, left.pos, children=[
        Single(left),
        Single(value),
      ])
      self.continue_binary(assertion, minimum, frames)
    }
    FinishUnaryAssertion(pos) => {
      ignore(self.expect(GreaterThanToken, ">"))
      frames.push_expression(FinishUnary(TypeAssertion(pos, value)))
      ReadUnary(true)
    }
    FinishUnary(prefix) => ParsedNode(self.finish_unary_prefix(prefix, value))
    FinishPostfixUpdate(pos) => ParsedNode(self.postfix_update(value, pos))
    FinishPrefixUpdate(pos, operator) =>
      ParsedNode(
        self.finish(
          PrefixUnaryExpression,
          pos,
          children=[Single(value)],
          operator~,
        ),
      )
    BeginMemberAccess(pos, mode) => ReadMemberAccess(pos, value, mode)
    FinishElementAccess(pos, target, optional, mode, context) => {
      self.context = context
      ReadMemberAccess(
        pos,
        self.finish_element_access(pos, target, optional, value),
        mode,
      )
    }
    FinishNewTarget(pos) => self.finish_new_target(pos, value)
    FinishTemplateSpan(template, pos, context) => {
      self.context = context
      self.finish_template_span(template, pos, value, frames)
    }
    FinishTaggedTemplate(pos, tag, optional, arguments, mode) =>
      ReadMemberAccess(
        pos,
        self.finish_tagged_template(pos, tag, optional, arguments, value),
        mode,
      )
    FinishComputedProperty(list, start, header, pos, context) => {
      self.context = context
      ignore(self.expect(CloseBracketToken, "]"))
      let name = self.finish(ComputedPropertyName, pos, children=[Single(value)])
      let element = self.object_property_after_name(header, name)
      self.continue_expression_element(list, start, element, context, frames)
    }
    FinishListElement(list, start, header, context, list_context) => {
      self.context = context
      let node = self.finish_expression_element(header, value)
      self.context = list_context
      self.append_expression_element(list, start, node)
    }
    FinishArrowReturn(header, params) =>
      self.finish_arrow_return(header, params, Some(value), frames)
    FinishArrowBody(arrow) => {
      self.context = arrow.context
      self.top_level = arrow.top_level
      if arrow.speculation is Some(speculation) && self.kind() != ColonToken {
        self.reject_arrow(speculation, false, frames)
      } else {
        arrow.children.push(Single(value))
        ParsedNode(
          self.finish(
            ArrowFunction,
            arrow.pos,
            children=arrow.children,
            child_slot_mask=arrow.child_slot_mask,
          ),
        )
      }
    }
    FinishYield(pos, children) => {
      children.push(Single(value))
      ParsedNode(self.finish(YieldExpression, pos, children~))
    }
  }
}
