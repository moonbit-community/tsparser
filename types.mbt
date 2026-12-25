///|
fn Parser::looks_like_function_type(self : Parser) -> Bool {
  if self.kind() != OpenParenToken {
    return false
  }
  let checkpoint = self.checkpoint()
  self.next()
  let result = match self.kind() {
    CloseParenToken | DotDotDotToken => true
    _ => {
      if is_modifier(self.kind()) {
        ignore(self.parse_modifiers(allow_decorators=false))
      }
      let starts_parameter = if self.is_identifier() ||
        self.kind() == ThisKeyword {
        self.next()
        true
      } else if self.kind() == OpenBraceToken || self.kind() == OpenBracketToken {
        let errors = self.scanner.diagnostics.length()
        ignore(self.binding_name())
        self.scanner.diagnostics.length() == errors
      } else {
        false
      }
      starts_parameter &&
      (match self.kind() {
        ColonToken | CommaToken | QuestionToken | EqualsToken => true
        CloseParenToken => self.peek().kind == EqualsGreaterThanToken
        _ => false
      })
    }
  }
  self.restore(checkpoint)
  result
}

///|
fn Parser::signature_type_head(self : Parser) -> (SyntaxKind, NodeList?)? {
  let pos = self.pos()
  let head = match self.kind() {
    NewKeyword => {
      self.next()
      (ConstructorType, None)
    }
    AbstractKeyword if self.peek().kind == NewKeyword => {
      let modifier = self.consume_token()
      self.next()
      (ConstructorType, Some(node_list(pos, modifier.end, [modifier])))
    }
    LessThanToken => (FunctionType, None)
    OpenParenToken if self.looks_like_function_type() => (FunctionType, None)
    _ => return None
  }
  Some(head)
}

///|
fn Parser::start_signature_type(
  self : Parser,
  pos : Int32,
  kind : SyntaxKind,
  modifiers : NodeList?,
) -> ParserStep {
  let children = []
  list_child(children, modifiers)
  let has_types = self.eat(LessThanToken)
  let child_slot_mask = child_slots([
    modifiers is Some(_),
    has_types,
    true,
    true,
  ])
  let header = statement_header(kind, pos, children, child_slot_mask~)
  if has_types {
    self.enter_type_list(
      TypeParameters,
      CompleteSignatureTypeParameters(header),
    )
  } else {
    ReadType(ReadSignatureTypeParameters(header))
  }
}

///|
fn starts_type(kind : SyntaxKind) -> Bool {
  match kind {
    OpenBraceToken
    | OpenBracketToken
    | OpenParenToken
    | LessThanToken
    | BarToken
    | AmpersandToken
    | NewKeyword
    | StringLiteral
    | NumericLiteral
    | BigIntLiteral
    | TrueKeyword
    | FalseKeyword
    | NullKeyword
    | ThisKeyword
    | TypeOfKeyword
    | VoidKeyword
    | AsteriskToken
    | AsteriskEqualsToken
    | QuestionToken
    | QuestionQuestionToken
    | ExclamationToken
    | DotDotDotToken
    | ImportKeyword
    | MinusToken
    | FunctionKeyword
    | NoSubstitutionTemplateLiteral
    | TemplateHead => true
    _ =>
      kind == Identifier ||
      (kind.id() > WithKeyword.id() && kind.id() <= DeferKeyword.id())
  }
}

///|
fn Parser::entity_name(
  self : Parser,
  diagnostic~ : Int32 = 1003,
  allow_reserved~ : Bool = true,
) -> Node {
  let mut name = if !allow_reserved {
    self.identifier()
  } else if is_identifier_name(self.kind()) {
    self.identifier(name=true)
  } else {
    self.missing_identifier(diagnostic, parsed=true)
  }
  while self.eat(DotToken) {
    if self.kind() == LessThanToken {
      break
    }
    let part = self.after_dot(private_name=false, allow_reserved~)
    name = self.finish(QualifiedName, name.pos, children=[
      Single(name),
      Single(part),
    ])
  }
  name
}

///|
fn is_simple_type(kind : SyntaxKind) -> Bool {
  match kind {
    AnyKeyword
    | UnknownKeyword
    | StringKeyword
    | NumberKeyword
    | BigIntKeyword
    | BooleanKeyword
    | SymbolKeyword
    | UndefinedKeyword
    | NeverKeyword
    | ObjectKeyword => true
    _ => false
  }
}

///|
fn Parser::read_import_type(
  self : Parser,
  pos : Int32,
  is_typeof : Bool,
  frames : ParserFrames,
) -> ParserStep {
  self.source_flags = self.source_flags | FlagPossiblyContainsDynamicImport
  self.next()
  ignore(self.expect(OpenParenToken, "("))
  frames.push_type(FinishImportArgument(pos, is_typeof))
  ReadType(StartType)
}

///|
fn Parser::finish_import_type_argument(
  self : Parser,
  pos : Int32,
  is_typeof : Bool,
  argument : Node,
) -> ParserStep {
  let children = [Single(argument)]
  let has_attributes = self.eat(CommaToken)
  if has_attributes {
    let opening = self.token
    ignore(self.expect(OpenBraceToken, "{"))
    let operator = self.kind()
    if operator == WithKeyword || operator == AssertKeyword {
      self.next()
    } else {
      self.error(1005, arguments=["with"])
    }
    ignore(self.expect(ColonToken, ":"))
    children.push(Single(self.import_attribute_object(operator)))
    ignore(self.eat(CommaToken))
    self.expect_close(CloseBraceToken, Some(opening), related_to_last=true)
  }
  ignore(self.expect(CloseParenToken, ")"))
  let has_qualifier = self.eat(DotToken)
  if has_qualifier {
    children.push(Single(self.entity_name(diagnostic=1110)))
  }
  let has_arguments = self.eat_type_argument_open()
  let child_slot_mask = child_slots([
    true, has_attributes, has_qualifier, has_arguments,
  ])
  let header = statement_header(ImportType, pos, children, child_slot_mask~)
  if has_arguments {
    self.enter_type_list(TypeArguments, CompleteImportType(header, is_typeof))
  } else {
    ParsedNode(self.finish_import_type(header, is_typeof))
  }
}

///|
fn Parser::finish_import_type(
  self : Parser,
  header : StatementHeader,
  is_typeof : Bool,
) -> Node {
  self.finish(
    ImportType,
    header.pos,
    children=header.children,
    child_slot_mask=header.child_slot_mask,
    operator?=if is_typeof { Some(TypeOfKeyword) } else { None },
  )
}

///|
fn Parser::eat_type_argument_open(self : Parser) -> Bool {
  if self.token.preceding_line_break {
    return false
  }
  self.token = self.scanner.rescan_less(self.token)
  self.eat(LessThanToken)
}

///|
fn Parser::bracketed_type_arguments(self : Parser) -> NodeList? {
  if !self.eat(LessThanToken) {
    return None
  }
  let arguments = self.delimited(TypeArguments, p => p.parse_type())
  ignore(self.expect(GreaterThanToken, ">"))
  Some(arguments)
}

///|
fn Parser::starts_expression_type_arguments(self : Parser) -> Bool {
  let kind = self.kind()
  (self.context & FlagJavaScript) == 0 &&
  (kind == LessThanToken || kind == LessThanLessThanToken)
}

///|
fn Parser::read_expression_type_arguments(
  self : Parser,
  target : ExpressionTypeArgumentTarget,
) -> ParserStep {
  let checkpoint = self.checkpoint()
  self.token = self.scanner.rescan_less(self.token)
  self.next()
  self.enter_type_list(
    TypeArguments,
    CompleteExpressionTypeArguments(checkpoint, target),
  )
}

///|
fn Parser::can_follow_expression_type_arguments(self : Parser) -> Bool {
  match self.kind() {
    OpenParenToken | NoSubstitutionTemplateLiteral | TemplateHead => true
    LessThanToken | GreaterThanToken | PlusToken | MinusToken => false
    kind =>
      self.token.preceding_line_break ||
      binary_precedence(kind, true) > 0 ||
      !self.starts_expression()
  }
}

///|
fn Parser::type_parameters(self : Parser) -> NodeList? {
  if !self.eat(LessThanToken) {
    return None
  }
  let params = self.delimited(TypeParameters, p => {
    p.parse_syntax(ReadType(ReadTypeParameter), expression=false)
  })
  ignore(self.expect(GreaterThanToken, ">"))
  Some(params)
}

///|
priv struct TypeParameterHeader {
  pos : Int32
  children : Array[Child]
  has_modifiers : Bool
  has_constraint : Bool
}

///|
fn Parser::read_type_parameter(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let modifiers = self.parse_modifiers(
    permit_const=true,
    allow_decorators=false,
  )
  let children = []
  list_child(children, modifiers)
  children.push(Single(self.identifier()))
  let has_extends = self.eat(ExtendsKeyword)
  let constraint = has_extends &&
    (starts_type(self.kind()) || !self.starts_expression())
  let header = {
    pos,
    children,
    has_modifiers: modifiers is Some(_),
    has_constraint: constraint,
  }
  if constraint {
    frames.push_type(FinishTypeParameterConstraint(header))
    return ReadType(StartType)
  }
  if has_extends {
    frames.push_type(FinishTypeParameterExpression(header))
    return ReadUnary(false)
  }
  self.read_type_parameter_default(header, None, frames)
}

///|
fn Parser::read_type_parameter_default(
  self : Parser,
  header : TypeParameterHeader,
  expression : Node?,
  frames : ParserFrames,
) -> ParserStep {
  if self.eat(EqualsToken) {
    frames.push_type(FinishTypeParameterDefault(header, expression))
    ReadType(StartType)
  } else {
    self.finish_type_parameter(header, None, expression)
  }
}

///|
fn Parser::finish_type_parameter(
  self : Parser,
  header : TypeParameterHeader,
  default_type : Node?,
  expression : Node?,
) -> ParserStep {
  let { pos, children, has_modifiers, has_constraint, } = header
  child(children, default_type)
  child(children, expression)
  let child_slot_mask = child_slots([
    has_modifiers,
    true,
    has_constraint,
    default_type is Some(_),
    expression is Some(_),
  ])
  ParsedNode(self.finish(TypeParameter, pos, children~, child_slot_mask~))
}

///|
fn Parser::read_type_or_predicate(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if self.is_identifier() {
    let checkpoint = self.checkpoint()
    let name = self.identifier()
    if self.kind() == IsKeyword && !self.token.preceding_line_break {
      self.next()
      frames.push_type(
        FinishTypeNode(
          statement_header(
            TypePredicate,
            pos,
            [Single(name)],
            child_slot_mask=child_slots([false, true, true]),
          ),
        ),
      )
      return ReadType(StartType)
    }
    self.restore(checkpoint)
  }
  ReadType(StartType)
}

///|
fn Parser::eat_return_type_start(self : Parser, type_signature : Bool) -> Bool {
  if self.eat(ColonToken) {
    true
  } else if type_signature && self.kind() == EqualsGreaterThanToken {
    self.error(1005, arguments=[":"])
    self.next()
    true
  } else {
    false
  }
}

///|
fn Parser::read_object_type(self : Parser, frames : ParserFrames) -> ParserStep {
  let pos = self.pos()
  self.next()
  let checkpoint = self.checkpoint()
  if self.kind() == PlusToken || self.kind() == MinusToken {
    self.next()
  }
  ignore(self.eat(ReadonlyKeyword))
  let mapped = self.eat(OpenBracketToken) &&
    is_identifier_name(self.kind()) &&
    self.peek().kind == InKeyword
  self.restore(checkpoint)
  if mapped {
    return self.read_mapped_type(pos, frames)
  }
  self.enter_undelimited_list(
    TypeMembers,
    CompleteTypeMembers(statement_header(TypeLiteral, pos, [])),
  )
}

///|
priv struct MappedTypeHeader {
  pos : Int32
  children : Array[Child]
  has_readonly : Bool
  mut has_name_type : Bool
  mut has_question : Bool
}

///|
fn Parser::read_mapped_type(
  self : Parser,
  pos : Int32,
  frames : ParserFrames,
) -> ParserStep {
  let children = []
  let has_readonly = match self.kind() {
    PlusToken | MinusToken | ReadonlyKeyword => {
      let readonly_modifier = self.consume_token()
      children.push(Single(readonly_modifier))
      if readonly_modifier.kind != ReadonlyKeyword {
        ignore(self.expect(ReadonlyKeyword, "readonly"))
      }
      true
    }
    _ => false
  }
  ignore(self.expect(OpenBracketToken, "["))
  let start = self.pos()
  let name = self.identifier(name=true)
  ignore(self.expect(InKeyword, "in"))
  let header = {
    pos,
    children,
    has_readonly,
    has_name_type: false,
    has_question: false,
  }
  frames.push_type(FinishMappedConstraint(header, start, name))
  ReadType(StartType)
}

///|
fn Parser::finish_mapped_constraint(
  self : Parser,
  header : MappedTypeHeader,
  start : Int32,
  name : Node,
  constraint : Node,
  frames : ParserFrames,
) -> ParserStep {
  header.children.push(
    Single(
      self.finish(
        TypeParameter,
        start,
        children=[Single(name), Single(constraint)],
        child_slot_mask=child_slots([false, true, true]),
      ),
    ),
  )
  if self.eat(AsKeyword) {
    header.has_name_type = true
    frames.push_type(FinishMappedName(header))
    ReadType(StartType)
  } else {
    self.read_mapped_value(header, frames)
  }
}

///|
fn Parser::read_mapped_value(
  self : Parser,
  header : MappedTypeHeader,
  frames : ParserFrames,
) -> ParserStep {
  ignore(self.expect(CloseBracketToken, "]"))
  header.has_question = match self.kind() {
    PlusToken | MinusToken | QuestionToken => {
      let optional = self.consume_token()
      header.children.push(Single(optional))
      if optional.kind != QuestionToken {
        ignore(self.expect(QuestionToken, "?"))
      }
      true
    }
    _ => false
  }
  if self.eat(ColonToken) {
    frames.push_type(FinishMappedValue(header))
    ReadType(StartType)
  } else {
    self.enter_mapped_members(header, None)
  }
}

///|
fn Parser::enter_mapped_members(
  self : Parser,
  header : MappedTypeHeader,
  annotation : Node?,
) -> ParserStep {
  child(header.children, annotation)
  self.semicolon()
  let child_slot_mask = child_slots([
    header.has_readonly,
    true,
    header.has_name_type,
    header.has_question,
    annotation is Some(_),
    true,
  ])
  let declaration = statement_header(
    MappedType,
    header.pos,
    header.children,
    child_slot_mask~,
  )
  self.enter_undelimited_list(TypeMembers, CompleteTypeMembers(declaration))
}
