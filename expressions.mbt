///|
fn binary_precedence(kind : SyntaxKind, allow_in : Bool) -> Int32 {
  match kind {
    BarBarToken | QuestionQuestionToken => 1
    AmpersandAmpersandToken => 2
    BarToken => 3
    CaretToken => 4
    AmpersandToken => 5
    EqualsEqualsToken
    | ExclamationEqualsToken
    | EqualsEqualsEqualsToken
    | ExclamationEqualsEqualsToken => 6
    LessThanToken
    | LessThanEqualsToken
    | GreaterThanToken
    | GreaterThanEqualsToken
    | InstanceOfKeyword
    | AsKeyword
    | SatisfiesKeyword => 7
    InKeyword if allow_in => 7
    LessThanLessThanToken
    | GreaterThanGreaterThanToken
    | GreaterThanGreaterThanGreaterThanToken => 8
    PlusToken | MinusToken => 9
    AsteriskToken | SlashToken | PercentToken => 10
    AsteriskAsteriskToken => 11
    _ => 0
  }
}

///|
fn is_assignment(kind : SyntaxKind) -> Bool {
  kind.id() >= EqualsToken.id() && kind.id() <= CaretEqualsToken.id()
}

///|
fn is_left_hand_side_expression(kind : SyntaxKind) -> Bool {
  match kind {
    PropertyAccessExpression
    | ElementAccessExpression
    | NewExpression
    | CallExpression
    | JsxElement
    | JsxSelfClosingElement
    | JsxFragment
    | TaggedTemplateExpression
    | ArrayLiteralExpression
    | ParenthesizedExpression
    | ObjectLiteralExpression
    | ClassExpression
    | FunctionExpression
    | Identifier
    | PrivateIdentifier
    | RegularExpressionLiteral
    | NumericLiteral
    | BigIntLiteral
    | StringLiteral
    | NoSubstitutionTemplateLiteral
    | TemplateExpression
    | FalseKeyword
    | NullKeyword
    | ThisKeyword
    | TrueKeyword
    | SuperKeyword
    | NonNullExpression
    | ExpressionWithTypeArguments
    | MetaProperty
    | ImportKeyword
    | MissingDeclaration => true
    _ => false
  }
}

///|
fn Parser::expression(self : Parser) -> Node {
  let context = self.context
  self.context = context & FlagDecorator.lnot()
  let expression = self.parse_expression_stack(ReadCommaExpression)
  self.context = context
  expression
}

///|
fn Parser::expression_allow_in(self : Parser) -> Node {
  let context = self.context
  self.context = context & FlagDisallowIn.lnot()
  let expression = self.expression()
  self.context = context
  expression
}

///|
fn Parser::assignment_allow_in(
  self : Parser,
  allow_arrow_return_type~ : Bool = true,
) -> Node {
  let context = self.context
  self.context = context & (FlagDisallowIn | FlagDecorator).lnot()
  let expression = self.assignment(allow_arrow_return_type~)
  self.context = context
  expression
}

///|
fn Parser::assignment(
  self : Parser,
  allow_arrow_return_type~ : Bool = true,
) -> Node {
  self.parse_expression_stack(ReadAssignment(allow_arrow_return_type))
}

///|
fn await_or_yield_operand(token : Token) -> Bool {
  !token.preceding_line_break &&
  (
    is_identifier_name(token.kind) ||
    token.kind == NumericLiteral ||
    token.kind == BigIntLiteral ||
    token.kind == StringLiteral
  )
}

///|
fn Parser::check_exponentiation_operand(
  self : Parser,
  prefix : Token,
  left : Node,
) -> Unit {
  if self.kind() != AsteriskAsteriskToken {
    return
  }
  match prefix.kind {
    LessThanToken if left.kind == TypeAssertionExpression =>
      self.scanner.report(17007, prefix.start, left.end - prefix.start)
    PlusToken
    | MinusToken
    | ExclamationToken
    | TildeToken
    | DeleteKeyword
    | TypeOfKeyword
    | VoidKeyword
    | AwaitKeyword => {
      let operator = prefix.value.unwrap_or(
        slice_text(self.scanner.text, prefix.start, prefix.end),
      )
      self.scanner.report(17006, prefix.start, left.end - prefix.start, arguments=[
        operator,
      ])
    }
    _ => ()
  }
}

///|
fn Parser::unary(self : Parser) -> Node {
  self.parse_expression_stack(ReadUnary(false))
}

///|
priv enum UnaryPrefix {
  UnaryOperator(Int32, SyntaxKind, SyntaxKind?)
  TypeAssertion(Int32, Node)
}

///|
fn Parser::unary_prefix(self : Parser) -> UnaryPrefix? {
  let pos = self.pos()
  let operator = self.kind()
  let kind : SyntaxKind? = match operator {
    PlusToken | MinusToken | TildeToken | ExclamationToken =>
      Some(PrefixUnaryExpression)
    DeleteKeyword => Some(DeleteExpression)
    TypeOfKeyword => Some(TypeOfExpression)
    VoidKeyword => Some(VoidExpression)
    AwaitKeyword if (self.context & FlagAwait) != 0 ||
      await_or_yield_operand(self.peek()) => Some(AwaitExpression)
    _ => None
  }
  if kind is Some(kind) {
    self.next()
    return Some(
      UnaryOperator(
        pos,
        kind,
        if kind == PrefixUnaryExpression {
          Some(operator)
        } else {
          None
        },
      ),
    )
  }
  None
}

///|
fn Parser::finish_unary_prefix(
  self : Parser,
  prefix : UnaryPrefix,
  operand : Node,
) -> Node {
  match prefix {
    UnaryOperator(pos, kind, operator) =>
      self.finish(kind, pos, children=[Single(operand)], operator?)
    TypeAssertion(pos, annotation) =>
      self.finish(TypeAssertionExpression, pos, children=[
        Single(annotation),
        Single(operand),
      ])
  }
}

///|
fn Parser::postfix_update(
  self : Parser,
  expression : Node,
  pos : Int32,
) -> Node {
  let operator = self.kind()
  if !self.token.preceding_line_break &&
    (operator == PlusPlusToken || operator == MinusMinusToken) {
    self.next()
    self.finish(
      PostfixUnaryExpression,
      pos,
      children=[Single(expression)],
      operator~,
    )
  } else {
    expression
  }
}

///|
fn Parser::starts_left_hand_side(self : Parser) -> Bool {
  match self.kind() {
    NumericLiteral
    | BigIntLiteral
    | StringLiteral
    | OpenParenToken
    | OpenBracketToken
    | OpenBraceToken
    | NoSubstitutionTemplateLiteral
    | TemplateHead
    | SlashToken
    | SlashEqualsToken
    | ThisKeyword
    | SuperKeyword
    | TrueKeyword
    | FalseKeyword
    | NullKeyword
    | NewKeyword
    | FunctionKeyword
    | ClassKeyword => true
    ImportKeyword => {
      let next = self.peek().kind
      next == OpenParenToken || next == LessThanToken || next == DotToken
    }
    _ => self.is_identifier()
  }
}

///|
fn Parser::starts_expression(self : Parser) -> Bool {
  if self.starts_left_hand_side() {
    return true
  }
  match self.kind() {
    DeleteKeyword
    | TypeOfKeyword
    | VoidKeyword
    | PlusToken
    | MinusToken
    | PlusPlusToken
    | MinusMinusToken
    | ExclamationToken
    | TildeToken
    | LessThanToken
    | PrivateIdentifier
    | AwaitKeyword
    | YieldKeyword
    | AtToken => true
    kind => binary_precedence(kind, (self.context & FlagDisallowIn) == 0) > 0
  }
}

///|
fn Parser::left_hand_side(self : Parser, calls : Bool) -> Node {
  self.parse_expression_stack(ReadLeftHandSide(calls))
}

///|
fn Parser::import_expression(self : Parser, next : SyntaxKind) -> Node {
  let pos = self.pos()
  match next {
    OpenParenToken | LessThanToken => {
      self.source_flags = self.source_flags | FlagPossiblyContainsDynamicImport
      self.consume_token()
    }
    DotToken => {
      self.next()
      self.next()
      let name = self.identifier(name=true)
      if name.value == Some("defer") {
        if self.kind() == OpenParenToken || self.kind() == LessThanToken {
          self.source_flags = self.source_flags |
            FlagPossiblyContainsDynamicImport
        }
      } else {
        self.source_flags = self.source_flags | FlagPossiblyContainsImportMeta
      }
      self.finish(
        MetaProperty,
        pos,
        children=[Single(name)],
        operator=ImportKeyword,
      )
    }
    _ => self.primary()
  }
}

///|
fn optional_chain_base(base : Node) -> Node {
  let mut inner = base
  while inner.kind == NonNullExpression &&
        (inner.flags & FlagOptionalChain) == 0 &&
        inner.children is [Single(child)] {
    inner = child
  }
  if (inner.flags & FlagOptionalChain) != 0 {
    let mut node = base
    while node.kind == NonNullExpression &&
          (node.flags & FlagOptionalChain) == 0 &&
          node.children is [Single(child)] {
      node.flags = node.flags | FlagOptionalChain
      node = child
    }
  }
  base
}

///|
fn split_instantiation(expression : Node) -> (Node, NodeList?) {
  if expression.kind == ExpressionWithTypeArguments &&
    expression.children is [Single(base), List(arguments)] {
    (base, Some(arguments))
  } else {
    (expression, None)
  }
}

///|
priv enum MemberAccessMode {
  NewTargetAccess
  InitialMemberAccess
  CallMemberAccess
}

///|
priv enum ExpressionTypeArgumentTarget {
  MemberTypeArguments(Int32, Node, MemberAccessMode)
  OptionalCallTypeArguments(Int32, Node, Node)
  SuperTypeArguments(Int32, Int32, Node)
}

///|
fn Parser::finish_expression_type_arguments(
  self : Parser,
  checkpoint : Checkpoint,
  target : ExpressionTypeArgumentTarget,
  nodes : NodeList,
  frames : ParserFrames,
) -> ParserStep {
  self.token = self.scanner.rescan_greater(self.token)
  let arguments = if self.eat(GreaterThanToken) &&
    self.can_follow_expression_type_arguments() {
    Some(nodes)
  } else {
    self.restore(checkpoint)
    None
  }
  match target {
    MemberTypeArguments(pos, expression, mode) =>
      match arguments {
        Some(arguments) => {
          let node = self.finish(ExpressionWithTypeArguments, pos, children=[
            Single(expression),
            List(arguments),
          ])
          ReadMemberAccess(pos, node, mode)
        }
        None => self.finish_member_access(pos, expression, mode, frames)
      }
    OptionalCallTypeArguments(pos, expression, optional) =>
      self.finish_call_arguments(
        pos,
        expression,
        Some(optional),
        arguments,
        frames,
      )
    SuperTypeArguments(pos, start, expression) => {
      let node = if arguments is Some(arguments) {
        self.scanner.report(2754, start, self.pos() - start)
        if self.kind() != TemplateHead &&
          self.kind() != NoSubstitutionTemplateLiteral {
          self.statistics.node_count += 1
          {
            ..expression,
            kind: ExpressionWithTypeArguments,
            pos: -1,
            end: -1,
            flags: 16,
            children: [Single(expression), List(arguments)],
          }
        } else {
          expression
        }
      } else {
        expression
      }
      ParsedNode(self.finish_super_expression(pos, node))
    }
  }
}

///|
fn Parser::property_access(
  self : Parser,
  pos : Int32,
  expression : Node,
  optional : Node?,
) -> Node {
  let name = self.after_dot()
  let base = if optional is None {
    optional_chain_base(expression)
  } else {
    expression
  }
  let chain = optional is Some(_) || (base.flags & FlagOptionalChain) != 0
  if chain && name.kind == PrivateIdentifier {
    self.scanner.report(18030, name.pos, name.end - name.pos)
  }
  if expression.kind == ExpressionWithTypeArguments &&
    expression.children is [Single(_), List(arguments)] {
    let start = arguments.pos - 1
    let end = self.skip_trivia_at(arguments.end) + 1
    self.scanner.report(1477, start, end - start)
  }
  let children = [Single(base)]
  child(children, optional)
  children.push(Single(name))
  self.finish(
    PropertyAccessExpression,
    pos,
    children~,
    flags=if chain { FlagOptionalChain } else { 0 },
  )
}

///|
fn Parser::finish_tagged_template(
  self : Parser,
  pos : Int32,
  tag : Node,
  optional : Node?,
  type_arguments : NodeList?,
  template : Node,
) -> Node {
  let children = [Single(tag)]
  child(children, optional)
  list_child(children, type_arguments)
  children.push(Single(template))
  let chain = optional is Some(_) || (tag.flags & FlagOptionalChain) != 0
  let child_slot_mask = child_slots([
    true,
    optional is Some(_),
    type_arguments is Some(_),
    true,
  ])
  self.finish(
    TaggedTemplateExpression,
    pos,
    children~,
    child_slot_mask~,
    flags=if chain { FlagOptionalChain } else { 0 },
  )
}

///|
fn Parser::read_member_access(
  self : Parser,
  pos : Int32,
  base : Node,
  mode : MemberAccessMode,
  frames : ParserFrames,
) -> ParserStep {
  let mut expression = base
  while true {
    let optional = if !(mode is NewTargetAccess) &&
      self.kind() == QuestionDotToken {
      let next = self.peek().kind
      if is_identifier_name(next) ||
        next == OpenBracketToken ||
        next == TemplateHead ||
        next == NoSubstitutionTemplateLiteral {
        Some(self.consume_token())
      } else {
        None
      }
    } else {
      None
    }
    let property = if optional is Some(_) {
      is_identifier_name(self.kind())
    } else {
      self.eat(DotToken)
    }
    if property {
      expression = self.property_access(pos, expression, optional)
      continue
    }
    if (optional is Some(_) || (self.context & FlagDecorator) == 0) &&
      self.eat(OpenBracketToken) {
      if self.kind() == CloseBracketToken {
        self.scanner.report(1011, self.pos(), 0)
        let missing = self.finish(Identifier, self.pos(), value="")
        expression = self.finish_element_access(
          pos, expression, optional, missing,
        )
        continue
      }
      frames.push_expression(
        FinishElementAccess(pos, expression, optional, mode, self.context),
      )
      self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
      return ReadCommaExpression
    }

    if self.kind() == TemplateHead ||
      self.kind() == NoSubstitutionTemplateLiteral {
      let (tag, arguments) = if optional is None {
        split_instantiation(expression)
      } else {
        (expression, None)
      }
      frames.push_expression(
        FinishTaggedTemplate(pos, tag, optional, arguments, mode),
      )
      return self.read_expression_template(true, frames)
    }
    if self.kind() == ExclamationToken && !self.token.preceding_line_break {
      self.next()
      expression = self.finish(NonNullExpression, pos, children=[
        Single(expression),
      ])
      continue
    }
    if self.starts_expression_type_arguments() {
      return self.read_expression_type_arguments(
        MemberTypeArguments(pos, expression, mode),
      )
    }
    break
  }
  self.finish_member_access(pos, expression, mode, frames)
}

///|
fn Parser::finish_member_access(
  self : Parser,
  pos : Int32,
  expression : Node,
  mode : MemberAccessMode,
  frames : ParserFrames,
) -> ParserStep {
  match mode {
    NewTargetAccess => ParsedNode(expression)
    // The call parser revisits the initial member expression. A failed type
    // argument parse can allocate nodes on both visits.
    InitialMemberAccess => ReadMemberAccess(pos, expression, CallMemberAccess)
    CallMemberAccess => self.read_call_arguments(pos, expression, frames)
  }
}

///|
fn Parser::finish_element_access(
  self : Parser,
  pos : Int32,
  target : Node,
  optional : Node?,
  argument : Node,
) -> Node {
  if argument.kind == StringLiteral ||
    argument.kind == NumericLiteral ||
    argument.kind == NoSubstitutionTemplateLiteral {
    ignore(self.statistics.intern(argument.value.unwrap_or("")))
  }
  ignore(self.expect(CloseBracketToken, "]"))
  let base = if optional is None { optional_chain_base(target) } else { target }
  let chain = optional is Some(_) || (base.flags & FlagOptionalChain) != 0
  let children = [Single(base)]
  child(children, optional)
  children.push(Single(argument))
  self.finish(
    ElementAccessExpression,
    pos,
    children~,
    flags=if chain { FlagOptionalChain } else { 0 },
  )
}

///|
fn Parser::call_access(self : Parser, pos : Int32, base : Node) -> Node {
  self.parse_expression_stack(ReadMemberAccess(pos, base, InitialMemberAccess))
}

///|
fn Parser::read_call_arguments(
  self : Parser,
  pos : Int32,
  expression : Node,
  frames : ParserFrames,
) -> ParserStep {
  let optional = self.optional_token(QuestionDotToken)
  if optional is Some(token) && self.starts_expression_type_arguments() {
    return self.read_expression_type_arguments(
      OptionalCallTypeArguments(pos, expression, token),
    )
  }
  self.finish_call_arguments(pos, expression, optional, None, frames)
}

///|
fn Parser::finish_call_arguments(
  self : Parser,
  pos : Int32,
  expression : Node,
  optional : Node?,
  type_arguments : NodeList?,
  frames : ParserFrames,
) -> ParserStep {
  if optional is Some(_) &&
    self.kind() is (TemplateHead | NoSubstitutionTemplateLiteral) {
    frames.push_expression(
      FinishTaggedTemplate(
        pos,
        expression,
        optional,
        type_arguments,
        CallMemberAccess,
      ),
    )
    return self.read_expression_template(true, frames)
  }
  if type_arguments is Some(_) || self.kind() == OpenParenToken {
    let (target, types) = if optional is Some(_) {
      (expression, type_arguments)
    } else {
      split_instantiation(expression)
    }
    let target = if optional is None {
      optional_chain_base(target)
    } else {
      target
    }
    return self.start_invocation({
      pos,
      target,
      types,
      optional,
      kind: CallExpression,
    })
  }
  if optional is Some(token) {
    let name = self.missing_identifier(1003)
    return ParsedNode(
      self.finish(
        PropertyAccessExpression,
        pos,
        children=[Single(expression), Single(token), Single(name)],
        flags=FlagOptionalChain,
      ),
    )
  }
  ParsedNode(expression)
}

///|
fn Parser::start_invocation(
  self : Parser,
  header : InvocationHeader,
) -> ParserStep {
  ignore(self.expect(OpenParenToken, "("))
  self.enter_expression_list(ArgumentExpressions, FinishInvocationList(header))
}

///|
fn Parser::finish_invocation(
  self : Parser,
  header : InvocationHeader,
  arguments : NodeList?,
) -> ParserStep {
  let children = [Single(header.target)]
  child(children, header.optional)
  list_child(children, header.types)
  list_child(children, arguments)
  let child_slot_mask = child_slots([
    true,
    header.optional is Some(_),
    header.types is Some(_),
    arguments is Some(_),
  ])
  let chain = header.kind == CallExpression &&
    (
      header.optional is Some(_) ||
      (header.target.flags & FlagOptionalChain) != 0
    )
  let node = self.finish(
    header.kind,
    header.pos,
    children~,
    child_slot_mask~,
    flags=if chain { FlagOptionalChain } else { 0 },
  )
  if header.kind == CallExpression {
    ReadMemberAccess(header.pos, node, CallMemberAccess)
  } else {
    ParsedNode(node)
  }
}

///|
fn Parser::array_element_start(self : Parser) -> ExpressionElement {
  let pos = self.pos()
  if self.kind() == CommaToken {
    ElementReady(self.finish(OmittedExpression, pos))
  } else if self.eat(DotDotDotToken) {
    ElementNeedsValue(
      Some({
        kind: SpreadElement,
        pos,
        children: [],
        mask: -1,
        allow_in: false,
      }),
    )
  } else {
    ElementNeedsValue(None)
  }
}

///|
fn Parser::primary(self : Parser) -> Node {
  match self.kind() {
    OpenParenToken
    | OpenBracketToken
    | OpenBraceToken
    | NewKeyword
    | FunctionKeyword
    | AsyncKeyword
    | ClassKeyword
    | AtToken
    | NoSubstitutionTemplateLiteral
    | TemplateHead => self.parse_expression_stack(ReadPrimary)
    _ => self.primary_atom()
  }
}

///|
fn Parser::primary_atom(self : Parser) -> Node {
  match self.kind() {
    NumericLiteral | BigIntLiteral | StringLiteral => self.literal()
    TrueKeyword | FalseKeyword | NullKeyword | ThisKeyword | SuperKeyword =>
      self.consume_token()
    SlashToken | SlashEqualsToken => {
      self.token = self.scanner.rescan_regex(self.token)
      self.literal()
    }
    _ if self.is_identifier() || self.kind() == PrivateIdentifier =>
      self.identifier(private_name=true)
    _ => self.missing_identifier(1109, parsed=true)
  }
}

///|
fn Parser::read_super_expression(self : Parser) -> ParserStep {
  let pos = self.pos()
  let expression = self.consume_token()
  if self.kind() == LessThanToken && self.starts_expression_type_arguments() {
    return self.read_expression_type_arguments(
      SuperTypeArguments(pos, self.pos(), expression),
    )
  }
  ParsedNode(self.finish_super_expression(pos, expression))
}

///|
fn Parser::finish_super_expression(
  self : Parser,
  pos : Int32,
  expression : Node,
) -> Node {
  match self.kind() {
    OpenParenToken | DotToken | OpenBracketToken => expression
    _ => {
      self.error(1034)
      ignore(self.finish(DotToken, self.pos()))
      let name = self.after_dot()
      self.finish(PropertyAccessExpression, pos, children=[
        Single(expression),
        Single(name),
      ])
    }
  }
}

///|
fn Parser::finish_new_target(
  self : Parser,
  pos : Int32,
  expression : Node,
) -> ParserStep {
  let (target, types) = split_instantiation(expression)
  if self.kind() == QuestionDotToken {
    let name = slice_text(
      self.scanner.text,
      self.node_start(target),
      target.end,
    )
    self.error(1209, arguments=[name])
  }
  let header = { pos, target, types, optional: None, kind: NewExpression, }
  if self.kind() == OpenParenToken {
    self.start_invocation(header)
  } else {
    self.finish_invocation(header, None)
  }
}

///|
fn Parser::property_name(self : Parser) -> Node {
  let pos = self.pos()
  match self.kind() {
    StringLiteral | NumericLiteral | BigIntLiteral => self.literal(intern=true)
    OpenBracketToken => {
      self.next()
      let name = self.expression_allow_in()
      ignore(self.expect(CloseBracketToken, "]"))
      self.finish(ComputedPropertyName, pos, children=[Single(name)])
    }
    _ => self.identifier(name=true, private_name=true)
  }
}

///|
fn Parser::object_property(self : Parser) -> Node {
  self.parse_expression_element(self.object_property_start())
}

///|
priv struct ObjectPropertyHeader {
  pos : Int32
  modifiers : NodeList?
  accessor : SyntaxKind?
  star : Node?
  is_shorthand : Bool
}

///|
fn Parser::object_property_start(self : Parser) -> ExpressionElement {
  let pos = self.pos()
  // The spread token consumes any pending parse error before the value.
  if self.optional_token(DotDotDotToken) is Some(_) {
    return ElementNeedsValue(
      Some({
        kind: SpreadAssignment,
        pos,
        children: [],
        mask: -1,
        allow_in: false,
      }),
    )
  }
  let modifiers = self.parse_modifiers()
  let accessor = self.accessor_kind()
  let star = if accessor is Some(_) {
    self.next()
    None
  } else {
    self.optional_token(AsteriskToken)
  }
  let header = {
    pos,
    modifiers,
    accessor,
    star,
    is_shorthand: self.is_identifier(),
  }
  if self.kind() == OpenBracketToken {
    ElementNeedsName(header)
  } else {
    self.object_property_after_name(header, self.property_name())
  }
}

///|
fn Parser::object_property_after_name(
  self : Parser,
  header : ObjectPropertyHeader,
  name : Node,
) -> ExpressionElement {
  let { pos, modifiers, accessor, star, is_shorthand, } = header
  let children = []
  list_child(children, modifiers)
  child(children, star)
  children.push(Single(name))
  if accessor is Some(kind) {
    return ElementNeedsMethod(
      method_header(
        kind,
        pos,
        children,
        prefix_slots=child_slots([modifiers is Some(_), true]),
      ),
    )
  }
  let question = self.optional_token(QuestionToken)
  child(children, question)
  let bang = self.optional_token(ExclamationToken)
  child(children, bang)
  if self.kind() == OpenParenToken ||
    self.kind() == LessThanToken ||
    star is Some(_) {
    let prefix_slots = child_slots([
      modifiers is Some(_),
      star is Some(_),
      true,
      question is Some(_),
      bang is Some(_),
    ])
    return ElementNeedsMethod(
      method_header(
        MethodDeclaration,
        pos,
        children,
        generator=star is Some(_),
        async_function=has_modifier(modifiers, AsyncKeyword),
        prefix_slots~,
      ),
    )
  }
  if is_shorthand && self.kind() != ColonToken {
    let assignment = self.kind() == EqualsToken
    let mask = child_slots([
      modifiers is Some(_),
      true,
      question is Some(_),
      bang is Some(_),
      assignment,
      assignment,
    ])
    if assignment {
      children.push(Single(self.consume_token()))
      return ElementNeedsValue(
        Some({
          kind: ShorthandPropertyAssignment,
          pos,
          children,
          mask,
          allow_in: true,
        }),
      )
    }
    return ElementReady(
      self.finish(
        ShorthandPropertyAssignment,
        pos,
        children~,
        child_slot_mask=mask,
      ),
    )
  }
  ignore(self.expect(ColonToken, ":"))
  let mask = child_slots([
    modifiers is Some(_),
    true,
    question is Some(_),
    bang is Some(_),
    true,
  ])
  ElementNeedsValue(
    Some({ kind: PropertyAssignment, pos, children, mask, allow_in: true, }),
  )
}

///|
fn Parser::template_head(self : Parser, tagged : Bool) -> Node {
  if (tagged && self.kind() == NoSubstitutionTemplateLiteral) ||
    (!tagged && self.token.invalid_escape) {
    self.token = self.scanner.rescan_template(self.token, tagged)
  }
  self.literal()
}

///|
fn Parser::template_span_end(self : Parser, tagged : Bool) -> Node {
  if self.kind() == CloseBraceToken {
    self.token = self.scanner.rescan_template(self.token, tagged)
    self.literal()
  } else {
    self.error(1005, arguments=["}"])
    self.finish(TemplateTail, self.pos(), value="", literal={
      flags: 0,
      raw_text: Some(""),
      unterminated: false,
      extended_unicode_escape: false,
      jsx_whitespace_only: false,
    })
  }
}

///|
priv enum ArrowHead {
  NotArrow
  PossibleArrow
  DefiniteArrow
}

///|
fn Parser::arrow_head(self : Parser) -> ArrowHead {
  let checkpoint = self.checkpoint()
  let result = if self.eat(AsyncKeyword) &&
    (
      self.token.preceding_line_break ||
      (self.kind() != OpenParenToken && self.kind() != LessThanToken)
    ) {
    NotArrow
  } else {
    self.arrow_head_worker()
  }
  self.restore(checkpoint)
  result
}

///|
fn valid_speculative_parameter(parameter : Node) -> Bool {
  for index, entry in parameter.children {
    if parameter.child_field(index) == Some("name") && entry is Single(name) {
      return name.pos < name.end && !name.value.unwrap_or("").has_prefix("#")
    }
  }
  false
}

///|
fn arrow_blocking_type_error(node : Node) -> Bool {
  match node.kind {
    TypeReference =>
      node.children.get(0) is Some(Single(name)) && name.pos == name.end
    ParenthesizedType =>
      node.children is [Single(inner)] && arrow_blocking_type_error(inner)
    FunctionType | ConstructorType =>
      node.children
      .iter()
      .any(entry => {
        match entry {
          Single(return_type) => arrow_blocking_type_error(return_type)
          List(list) => list.missing
        }
      })
    _ => false
  }
}

///|
fn is_parenthesized_js_doc_function_type(node : Node) -> Bool {
  let mut node = node
  while node.kind == ParenthesizedType && node.children is [Single(inner)] {
    node = inner
  }
  node.kind == JSDocFunctionType
}

///|
fn Parser::arrow_head_worker(self : Parser) -> ArrowHead {
  match self.kind() {
    EqualsGreaterThanToken => DefiniteArrow
    LessThanToken => {
      self.next()
      if !self.is_identifier() && self.kind() != ConstKeyword {
        return NotArrow
      }
      if !self.scanner.jsx {
        return PossibleArrow
      }
      ignore(self.eat(ConstKeyword))
      self.next()
      match self.kind() {
        CommaToken | EqualsToken => DefiniteArrow
        ExtendsKeyword => {
          self.next()
          match self.kind() {
            EqualsToken | GreaterThanToken | SlashToken => NotArrow
            _ => DefiniteArrow
          }
        }
        _ => NotArrow
      }
    }
    OpenParenToken => {
      self.next()
      match self.kind() {
        CloseParenToken => {
          self.next()
          match self.kind() {
            EqualsGreaterThanToken | ColonToken | OpenBraceToken =>
              DefiniteArrow
            _ => NotArrow
          }
        }
        OpenBracketToken | OpenBraceToken => PossibleArrow
        DotDotDotToken => DefiniteArrow
        second => {
          if is_modifier(second) && second != AsyncKeyword {
            let third = self.peek()
            if is_binding_word(third.kind) {
              return if third.kind == AsKeyword {
                NotArrow
              } else {
                DefiniteArrow
              }
            }
          }
          if !self.is_identifier() && second != ThisKeyword {
            return NotArrow
          }
          self.next()
          match self.kind() {
            ColonToken => DefiniteArrow
            QuestionToken => {
              self.next()
              match self.kind() {
                ColonToken | CommaToken | EqualsToken | CloseParenToken =>
                  DefiniteArrow
                _ => NotArrow
              }
            }
            CommaToken | EqualsToken | CloseParenToken => PossibleArrow
            _ => NotArrow
          }
        }
      }
    }
    _ => NotArrow
  }
}

///|
fn Parser::simple_arrow(
  self : Parser,
  pos : Int32,
  name : Node,
  modifier : NodeList?,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep {
  let param = self.finish(
    Parameter,
    name.pos,
    children=[Single(name)],
    child_slot_mask=child_slots([false, false, true]),
    attach_doc=false,
  )
  self.arrow_body(
    pos,
    modifier,
    None,
    node_list(param.pos, param.end, [param]),
    None,
    allow_arrow_return_type,
    frames,
  )
}

///|
fn Parser::read_async_arrow_or_assignment(
  self : Parser,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep {
  if self.kind() == AsyncKeyword {
    let checkpoint = self.checkpoint()
    self.next()
    if !self.token.preceding_line_break && self.kind() != EqualsGreaterThanToken {
      frames.push_expression(
        FinishAsyncArrowProbe(checkpoint, allow_arrow_return_type),
      )
      return ReadBinary(1)
    }
    self.restore(checkpoint)
  }
  read_assignment_binary(allow_arrow_return_type, frames)
}

///|
fn Parser::try_arrow(
  self : Parser,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep? {
  match self.kind() {
    OpenParenToken | LessThanToken | AsyncKeyword | EqualsGreaterThanToken => ()
    _ => return None
  }
  let head = self.arrow_head()
  if head is NotArrow {
    return None
  }
  let pos = self.pos()
  let token_start = self.token.start
  let unambiguous = head is DefiniteArrow
  if !unambiguous && self.failed_arrows.contains(token_start) {
    return None
  }
  let speculation = if unambiguous {
    None
  } else {
    Some({ checkpoint: self.checkpoint(), token_start, })
  }
  let modifier = if self.kind() == AsyncKeyword {
    let modifier = self.consume_token()
    Some(node_list(pos, modifier.end, [modifier]))
  } else {
    None
  }
  let type_parameters = self.type_parameters()
  let context = self.context
  self.context = (context & (FlagYield | FlagAwait).lnot()) |
    (if modifier is Some(_) { FlagAwait } else { 0 })
  let header = {
    pos,
    modifier,
    type_parameters,
    context,
    allow_arrow_return_type,
    speculation,
  }
  Some(
    self.start_parameters(
      (context & FlagAwait) != 0,
      ArrowParameters(header),
      frames,
    ),
  )
}

///|
fn Parser::finish_arrow_parameters(
  self : Parser,
  header : ArrowParametersFrame,
  params : NodeList,
  closed : Bool,
  frames : ParserFrames,
) -> ParserStep {
  self.context = header.context
  if header.speculation is Some(attempt) &&
    (!closed || !params.nodes.iter().all(valid_speculative_parameter)) {
    return self.reject_arrow(attempt, header.allow_arrow_return_type, frames)
  }
  if self.eat(ColonToken) {
    frames.push_expression(FinishArrowReturn(header, params))
    ReadType(ReadReturnAnnotation)
  } else {
    self.finish_arrow_return(header, params, None, frames)
  }
}

///|
fn Parser::finish_arrow_return(
  self : Parser,
  header : ArrowParametersFrame,
  params : NodeList,
  annotation : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let {
    pos,
    modifier,
    type_parameters,
    allow_arrow_return_type,
    speculation,
    ..
  } = header
  if speculation is Some(attempt) &&
    (
      (annotation is Some(node) && arrow_blocking_type_error(node)) ||
      (
        self.kind() != EqualsGreaterThanToken &&
        (
          self.kind() != OpenBraceToken ||
          (
            annotation is Some(node) &&
            is_parenthesized_js_doc_function_type(node)
          )
        )
      )
    ) {
    return self.reject_arrow(attempt, allow_arrow_return_type, frames)
  }
  let body_speculation = if !allow_arrow_return_type && annotation is Some(_) {
    speculation
  } else {
    None
  }
  self.arrow_body(
    pos,
    modifier,
    type_parameters,
    params,
    annotation,
    speculation is None || allow_arrow_return_type,
    frames,
    speculation?=body_speculation,
  )
}

///|
fn Parser::reject_arrow(
  self : Parser,
  speculation : ArrowSpeculation,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
) -> ParserStep {
  self.restore(speculation.checkpoint)
  self.failed_arrows[speculation.token_start] = true
  self.read_async_arrow_or_assignment(allow_arrow_return_type, frames)
}

///|
fn Parser::arrow_body(
  self : Parser,
  pos : Int32,
  modifier : NodeList?,
  type_parameters : NodeList?,
  parameters : NodeList,
  annotation : Node?,
  allow_arrow_return_type : Bool,
  frames : ParserFrames,
  speculation? : ArrowSpeculation,
) -> ParserStep {
  let children = []
  list_child(children, modifier)
  list_child(children, type_parameters)
  children.push(List(parameters))
  child(children, annotation)
  let child_slot_mask = child_slots([
    modifier is Some(_),
    type_parameters is Some(_),
    true,
    annotation is Some(_),
    true,
    true,
  ])
  let can_parse_body = self.kind() == EqualsGreaterThanToken ||
    self.kind() == OpenBraceToken
  children.push(Single(self.expect_token(EqualsGreaterThanToken, "=>")))
  if !can_parse_body {
    children.push(Single(self.identifier()))
    return ParsedNode(
      self.finish(ArrowFunction, pos, children~, child_slot_mask~),
    )
  }
  let context = self.context
  self.context = (context & (FlagYield | FlagAwait).lnot()) |
    (if modifier is Some(_) { FlagAwait } else { 0 })
  let kind = self.kind()
  let statement_body = kind != SemicolonToken &&
    kind != FunctionKeyword &&
    kind != ClassKeyword &&
    self.starts_list_element(BlockStatements, false) &&
    (!self.starts_expression() || self.is_variable_start())
  let top_level = self.top_level
  self.top_level = false
  let frame = {
    pos,
    children,
    child_slot_mask,
    context,
    top_level,
    speculation,
  }
  frames.push_expression(FinishArrowBody(frame))
  if kind == OpenBraceToken || statement_body {
    self.context = self.context & FlagDecorator.lnot()
    ReadBlock(Block, statement_body, None)
  } else {
    ReadAssignment(allow_arrow_return_type)
  }
}
