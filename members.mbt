///|
fn Parser::read_interface(
  self : Parser,
  pos : Int32,
  modifiers : NodeList?,
) -> ParserStep {
  self.next()
  let children = []
  list_child(children, modifiers)
  children.push(Single(self.identifier()))
  let types = self.type_parameters()
  list_child(children, types)
  self.read_heritage_clauses(
    InterfaceDeclaration,
    pos,
    children,
    modifiers is Some(_),
    true,
    types is Some(_),
    self.context,
  )
}

///|
fn Parser::read_class(
  self : Parser,
  kind : SyntaxKind,
  modifiers : NodeList?,
) -> ParserStep {
  let pos = modifiers.map(list => list.pos).unwrap_or(self.pos())
  self.next()
  let children = []
  list_child(children, modifiers)
  let named = is_binding_word(self.kind()) &&
    (self.kind() != ImplementsKeyword || !is_identifier_name(self.peek().kind))
  if named {
    children.push(Single(self.binding_identifier()))
  }
  let types = self.type_parameters()
  list_child(children, types)
  let context = self.context
  if has_modifier(modifiers, ExportKeyword) {
    self.context = context | FlagAwait
  }
  self.read_heritage_clauses(
    kind,
    pos,
    children,
    modifiers is Some(_),
    named,
    types is Some(_),
    context,
  )
}

///|
fn Parser::read_heritage_clauses(
  self : Parser,
  kind : SyntaxKind,
  pos : Int32,
  children : Array[Child],
  has_modifiers : Bool,
  named : Bool,
  has_types : Bool,
  context : Int32,
) -> ParserStep {
  let heritage = is_heritage_keyword(self.kind())
  let child_slot_mask = child_slots([
    has_modifiers, named, has_types, heritage, true,
  ])
  let header = statement_header(kind, pos, children, child_slot_mask~)
  if heritage {
    self.enter_undelimited_list(
      HeritageClauses,
      CompleteHeritageClauses(header, context),
    )
  } else {
    self.read_declaration_members(header, context)
  }
}

///|
fn Parser::read_declaration_members(
  self : Parser,
  header : StatementHeader,
  context : Int32,
) -> ParserStep {
  if self.expect(OpenBraceToken, "{") {
    let list_context = if header.kind == InterfaceDeclaration {
      TypeMembers
    } else {
      ClassMembers
    }
    self.enter_undelimited_list(
      list_context,
      CompleteDeclarationMembers(header, context),
    )
  } else {
    let members = node_list(self.pos(), self.pos(), [], missing=true)
    self.finish_declaration_members(header, context, members)
  }
}

///|
fn Parser::finish_declaration_members(
  self : Parser,
  header : StatementHeader,
  context : Int32,
  members : NodeList,
) -> ParserStep {
  self.context = context
  header.children.push(List(members))
  ParsedNode(
    self.finish(
      header.kind,
      header.pos,
      children=header.children,
      child_slot_mask=header.child_slot_mask,
    ),
  )
}

///|
fn is_heritage_keyword(kind : SyntaxKind) -> Bool {
  kind == ExtendsKeyword || kind == ImplementsKeyword
}

///|
fn Parser::starts_heritage_element(self : Parser, recovering : Bool) -> Bool {
  let kind = self.kind()
  if kind == OpenBraceToken {
    let checkpoint = self.checkpoint()
    self.next()
    let valid = if self.kind() == CloseBraceToken {
      let after = self.peek().kind
      after == CommaToken ||
      after == OpenBraceToken ||
      is_heritage_keyword(after)
    } else {
      true
    }
    self.restore(checkpoint)
    return valid
  }
  let starts = if recovering {
    self.is_identifier()
  } else {
    self.starts_left_hand_side()
  }
  if !starts || !is_heritage_keyword(kind) {
    return starts
  }
  let checkpoint = self.checkpoint()
  self.next()
  let starts_clause = self.starts_expression()
  self.restore(checkpoint)
  !starts_clause
}

///|
priv struct HeritageClauseFrame {
  pos : Int32
  elements_pos : Int32
  operator : SyntaxKind
  elements : Array[Node]
  mut trailing_comma : Bool
}

///|
fn Parser::read_heritage_clause(self : Parser) -> ParserStep {
  let pos = self.pos()
  let operator = self.kind()
  self.next()
  self.lists.push(HeritageElements)
  ReadHeritageElements({
    pos,
    elements_pos: self.pos(),
    operator,
    elements: [],
    trailing_comma: false,
  })
}

///|
fn Parser::read_heritage_elements(
  self : Parser,
  clause : HeritageClauseFrame,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(HeritageElements) {
    Some(FreshElement) => {
      frames.push_statement(
        FinishHeritageElement(clause, self.pos(), self.token.start),
      )
      ReadLeftHandSide(true)
    }
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_heritage_element(clause, start, node)
    }
    None => self.finish_heritage_clause(clause)
  }
}

///|
fn Parser::append_heritage_element(
  self : Parser,
  clause : HeritageClauseFrame,
  start : Int32,
  element : Node,
) -> ParserStep {
  clause.elements.push(element)
  let separator = self.delimited_separator(HeritageElements, start)
  clause.trailing_comma = separator is CommaSeparator
  if separator is EndOfList {
    self.finish_heritage_clause(clause)
  } else {
    ReadHeritageElements(clause)
  }
}

///|
fn Parser::finish_heritage_clause(
  self : Parser,
  clause : HeritageClauseFrame,
) -> ParserStep {
  ignore(self.lists.pop())
  let elements = node_list(
    clause.elements_pos,
    self.pos(),
    clause.elements,
    trailing_comma=clause.trailing_comma,
  )
  ParsedNode(
    self.finish(
      HeritageClause,
      clause.pos,
      children=[List(elements)],
      operator=clause.operator,
    ),
  )
}

///|
priv struct MemberHeader {
  pos : Int32
  children : Array[Child]
  in_class : Bool
  has_modifiers : Bool
  is_async : Bool
}

///|
priv enum MemberNameCompletion {
  AccessorName(SyntaxKind)
  PropertyOrMethodName(Node?, Bool)
}

///|
priv struct PropertyHeader {
  node : StatementHeader
  name : Node
  has_type : Bool
}

///|
fn Parser::read_member(
  self : Parser,
  in_class : Bool,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if in_class && self.eat(SemicolonToken) {
    return ParsedNode(self.finish(SemicolonClassElement, pos))
  }
  let modifiers = self.parse_modifiers(
    permit_const=in_class,
    allow_decorators=in_class,
    stop_before_static_block=in_class,
  )
  let children = []
  if in_class &&
    self.kind() == StaticKeyword &&
    self.peek().kind == OpenBraceToken {
    ignore(self.consume_token())
    let context = self.context
    list_child(children, modifiers)
    let child_slot_mask = child_slots([modifiers is Some(_), true])
    frames.push_statement(
      FinishStatementBody(
        statement_header(
          ClassStaticBlockDeclaration,
          pos,
          children,
          child_slot_mask~,
        ),
      ),
    )
    frames.push_statement(RestoreStatementContext(context))
    self.context = (context & FlagYield.lnot()) | FlagAwait
    return ReadBlock(Block, false, None)
  }
  let context = self.context
  let ambient = in_class && has_modifier(modifiers, DeclareKeyword)
  list_child(children, modifiers)
  if !in_class &&
    (self.kind() == OpenParenToken || self.kind() == LessThanToken) {
    return ReadMethod(method_header(CallSignature, pos, children))
  }
  if !in_class && self.kind() == NewKeyword {
    let next = self.peek().kind
    if next == OpenParenToken || next == LessThanToken {
      self.next()
      return ReadMethod(method_header(ConstructSignature, pos, children))
    }
  }
  if self.kind() == OpenBracketToken {
    let checkpoint = self.checkpoint()
    self.next()
    let is_index = match self.kind() {
      DotDotDotToken | CloseBracketToken => true
      kind if is_modifier(kind) || self.is_identifier() => {
        self.next()
        if is_modifier(kind) && self.is_identifier() {
          true
        } else if self.eat(QuestionToken) {
          self.kind() == ColonToken ||
          self.kind() == CommaToken ||
          self.kind() == CloseBracketToken
        } else {
          self.kind() == ColonToken || self.kind() == CommaToken
        }
      }
      _ => false
    }
    self.restore(checkpoint)
    if is_index {
      self.next()
      return self.enter_parameter_list(
        (self.context & FlagAwait) != 0,
        IndexParameters(pos, children, in_class, modifiers is Some(_)),
      )
    }
  }
  let header = {
    pos,
    children,
    in_class,
    has_modifiers: modifiers is Some(_),
    is_async: has_modifier(modifiers, AsyncKeyword),
  }
  if self.accessor_kind() is Some(accessor) {
    self.next()
    return self.read_member_name(header, AccessorName(accessor), frames)
  }
  let is_constructor = if !in_class {
    false
  } else if self.eat(ConstructorKeyword) {
    true
  } else if self.kind() == StringLiteral && self.peek().kind == OpenParenToken {
    let checkpoint = self.checkpoint()
    let literal = self.literal()
    if literal.value == Some("constructor") {
      true
    } else {
      self.restore(checkpoint)
      false
    }
  } else {
    false
  }
  if is_constructor {
    return ReadMethod(
      method_header(
        Constructor,
        pos,
        children,
        prefix_slots=child_slots([header.has_modifiers, false]),
        missing_brace_diagnostic=1144,
      ),
    )
  }
  if ambient &&
    modifiers is Some(list) &&
    (
      is_property_token(self.kind()) ||
      self.kind() == AsteriskToken ||
      self.kind() == OpenBracketToken
    ) {
    frames.push_statement(RestoreStatementContext(context))
    self.context = context | FlagAmbient
    children[0] = List({
      ..list,
      nodes: list.nodes.map(node => { ..node, flags: node.flags | FlagAmbient, }),
    })
  }
  let star = self.optional_token(AsteriskToken)
  child(children, star)
  let missing_name = in_class &&
    header.has_modifiers &&
    star is None &&
    !is_property_token(self.kind()) &&
    self.kind() != PrivateIdentifier &&
    self.kind() != OpenBracketToken
  self.read_member_name(
    header,
    PropertyOrMethodName(star, missing_name),
    frames,
  )
}

///|
fn Parser::finish_index_signature(
  self : Parser,
  pos : Int32,
  children : Array[Child],
  in_class : Bool,
  has_modifiers : Bool,
  parameters : NodeList,
  frames : ParserFrames,
) -> ParserStep {
  children.push(List(parameters))
  let has_annotation = self.eat(ColonToken)
  let child_slot_mask = child_slots([has_modifiers, false, true, has_annotation])
  let header = statement_header(IndexSignature, pos, children, child_slot_mask~)
  if has_annotation {
    frames.push_statement(FinishIndexAnnotation(header, in_class))
    ReadType(StartType)
  } else {
    self.finish_index_annotation(header, in_class, None)
  }
}

///|
fn Parser::finish_index_annotation(
  self : Parser,
  header : StatementHeader,
  in_class : Bool,
  annotation : Node?,
) -> ParserStep {
  child(header.children, annotation)
  self.member_semicolon(in_class)
  ParsedNode(
    self.finish(
      IndexSignature,
      header.pos,
      children=header.children,
      child_slot_mask=header.child_slot_mask,
    ),
  )
}

///|
fn Parser::read_member_name(
  self : Parser,
  header : MemberHeader,
  completion : MemberNameCompletion,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if self.eat(OpenBracketToken) {
    frames.push_statement(
      FinishComputedMember(header, completion, pos, self.context),
    )
    self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
    return ReadCommaExpression
  }
  let name = if completion is PropertyOrMethodName(_, true) {
    self.scanner.report(1146, pos, 0)
    self.finish(Identifier, pos, value="")
  } else {
    self.property_name()
  }
  self.finish_member_name(header, completion, name, frames)
}

///|
fn Parser::finish_member_name(
  self : Parser,
  header : MemberHeader,
  completion : MemberNameCompletion,
  name : Node,
  frames : ParserFrames,
) -> ParserStep {
  let { pos, children, in_class, has_modifiers, is_async, } = header
  children.push(Single(name))
  let (star, missing_name) = match completion {
    AccessorName(accessor) =>
      return ReadMethod(
        method_header(
          accessor,
          pos,
          children,
          prefix_slots=child_slots([has_modifiers, true]),
          type_accessor=!in_class,
        ),
      )
    PropertyOrMethodName(star, missing_name) => (star, missing_name)
  }
  let question = if missing_name {
    None
  } else {
    self.optional_token(QuestionToken)
  }
  child(children, question)
  if !missing_name &&
    (
      self.kind() == OpenParenToken ||
      self.kind() == LessThanToken ||
      star is Some(_)
    ) {
    let kind = if in_class { MethodDeclaration } else { MethodSignature }
    let prefix_slots = if in_class {
      child_slots([
        has_modifiers,
        star is Some(_),
        true,
        question is Some(_),
        false,
      ])
    } else {
      child_slots([has_modifiers, true, question is Some(_)])
    }
    return ReadMethod(
      method_header(
        kind,
        pos,
        children,
        generator=star is Some(_),
        async_function=is_async && in_class,
        prefix_slots~,
        missing_brace_diagnostic?=if in_class { Some(1144) } else { None },
      ),
    )
  }
  let bang = if in_class && question is None && !self.token.preceding_line_break {
    self.optional_token(ExclamationToken)
  } else {
    None
  }
  child(children, bang)
  let question = question is Some(_)
  let bang = bang is Some(_)
  if self.eat(ColonToken) {
    frames.push_statement(
      FinishPropertyAnnotation(header, name, question, bang),
    )
    ReadType(StartType)
  } else {
    self.finish_property_annotation(header, name, question, bang, None, frames)
  }
}

///|
fn Parser::finish_property_annotation(
  self : Parser,
  header : MemberHeader,
  name : Node,
  question : Bool,
  bang : Bool,
  annotation : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let { pos, children, in_class, has_modifiers, .. } = header
  child(children, annotation)
  let initializer = self.eat(EqualsToken)
  let child_slot_mask = if in_class {
    child_slots([
      has_modifiers,
      true,
      question,
      bang,
      annotation is Some(_),
      initializer,
    ])
  } else {
    child_slots([
      has_modifiers,
      true,
      question,
      annotation is Some(_),
      initializer,
    ])
  }
  let kind = if in_class { PropertyDeclaration } else { PropertySignature }
  let property = {
    node: statement_header(kind, pos, children, child_slot_mask~),
    name,
    has_type: annotation is Some(_),
  }
  if initializer {
    let context = self.context
    frames.push_statement(FinishPropertyInitializer(property, context))
    if in_class {
      self.context = context & (FlagYield | FlagAwait | FlagDisallowIn).lnot()
    }
    ReadAssignment(true)
  } else {
    ParsedNode(self.finish_property_member(property, None))
  }
}

///|
fn Parser::finish_property_member(
  self : Parser,
  property : PropertyHeader,
  initializer : Node?,
) -> Node {
  let header = property.node
  child(header.children, initializer)
  if header.kind == PropertyDeclaration {
    self.property_semicolon(
      property.name,
      property.has_type,
      initializer is Some(_),
    )
  } else {
    self.member_semicolon(false)
  }
  self.finish(
    header.kind,
    header.pos,
    children=header.children,
    child_slot_mask=header.child_slot_mask,
  )
}

///|
fn Parser::property_semicolon(
  self : Parser,
  name : Node,
  annotation : Bool,
  initializer : Bool,
) -> Unit {
  if self.kind() == AtToken && !self.token.preceding_line_break {
    self.error(1436)
  } else if self.kind() == OpenParenToken {
    self.error(1441)
    self.next()
  } else if self.eat(SemicolonToken) || self.can_insert_semicolon() {
    ()
  } else if initializer {
    self.error(1005, arguments=[";"])
  } else if annotation {
    self.error(1442)
  } else {
    self.missing_semicolon_after(name)
  }
}

///|
fn Parser::accessor_kind(self : Parser) -> SyntaxKind? {
  let kind = self.kind()
  if kind != GetKeyword && kind != SetKeyword {
    return None
  }
  let next = self.peek()
  if is_property_token(next.kind) || next.kind == OpenBracketToken {
    Some(if kind == GetKeyword { GetAccessor } else { SetAccessor })
  } else {
    None
  }
}

///|
fn Parser::member_semicolon(self : Parser, in_class : Bool) -> Unit {
  if in_class || !self.eat(CommaToken) {
    self.semicolon()
  }
}
