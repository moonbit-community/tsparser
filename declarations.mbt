///|
fn is_modifier(kind : SyntaxKind) -> Bool {
  match kind {
    AbstractKeyword
    | AccessorKeyword
    | AsyncKeyword
    | ConstKeyword
    | DeclareKeyword
    | DefaultKeyword
    | ExportKeyword
    | InKeyword
    | PrivateKeyword
    | ProtectedKeyword
    | PublicKeyword
    | ReadonlyKeyword
    | StaticKeyword
    | OutKeyword
    | OverrideKeyword => true
    _ => false
  }
}

///|
fn Parser::is_variable_start(self : Parser, in_for~ : Bool = false) -> Bool {
  match self.kind() {
    VarKeyword | ConstKeyword => true
    LetKeyword if in_for => true
    LetKeyword | UsingKeyword => {
      let next = self.peek()
      if in_for && next.kind == OfKeyword {
        let checkpoint = self.checkpoint()
        self.next()
        let after = self.peek().kind
        self.restore(checkpoint)
        return after == EqualsToken ||
          after == SemicolonToken ||
          after == ColonToken
      }
      let binding = is_binding_word(next.kind) ||
        next.kind == OpenBraceToken ||
        (self.kind() == LetKeyword && next.kind == OpenBracketToken)
      binding && (!next.preceding_line_break || self.kind() == LetKeyword)
    }
    AwaitKeyword => {
      let next = self.peek()
      if next.kind != UsingKeyword {
        return false
      }
      let checkpoint = self.checkpoint()
      self.next()
      let result = self.is_variable_start()
      self.restore(checkpoint)
      result
    }
    _ => false
  }
}

///|
fn Parser::is_declaration_start(self : Parser) -> Bool {
  match self.kind() {
    VarKeyword
    | ConstKeyword
    | FunctionKeyword
    | ClassKeyword
    | EnumKeyword
    | AtToken => return true
    LetKeyword | UsingKeyword | AwaitKeyword => return self.is_variable_start()
    DeferKeyword => return false
    _ => ()
  }
  let checkpoint = self.checkpoint()
  let result = self.declaration_start_worker()
  self.restore(checkpoint)
  result
}

///|
fn Parser::declaration_start_worker(self : Parser) -> Bool {
  while true {
    match self.kind() {
      VarKeyword
      | LetKeyword
      | ConstKeyword
      | FunctionKeyword
      | ClassKeyword
      | EnumKeyword => return true
      UsingKeyword | AwaitKeyword => return self.is_variable_start()
      InterfaceKeyword | TypeKeyword | DeferKeyword => {
        self.next()
        return !self.token.preceding_line_break && self.is_identifier()
      }
      NamespaceKeyword | ModuleKeyword => {
        self.next()
        return !self.token.preceding_line_break &&
          (self.is_identifier() || self.kind() == StringLiteral)
      }
      GlobalKeyword => {
        let next = self.peek().kind
        return next == OpenBraceToken ||
          next == Identifier ||
          next == ExportKeyword
      }
      ImportKeyword => {
        let next = self.peek().kind
        return next == StringLiteral ||
          next == AsteriskToken ||
          next == OpenBraceToken ||
          is_identifier_name(next)
      }
      ExportKeyword => {
        self.next()
        let next = if self.kind() == TypeKeyword {
          self.peek().kind
        } else {
          self.kind()
        }
        match next {
          EqualsToken
          | AsteriskToken
          | OpenBraceToken
          | DefaultKeyword
          | AsKeyword
          | AtToken => return true
          _ => ()
        }
      }
      StaticKeyword => self.next()
      AbstractKeyword
      | AccessorKeyword
      | AsyncKeyword
      | DeclareKeyword
      | PrivateKeyword
      | ProtectedKeyword
      | PublicKeyword
      | ReadonlyKeyword => {
        let ambient = self.kind() == DeclareKeyword
        self.next()
        if self.token.preceding_line_break {
          return false
        }
        if ambient && self.kind() == TypeKeyword {
          return true
        }
      }
      _ => return false
    }
  }
  false
}

///|
fn Parser::can_follow_default_modifier(self : Parser) -> Bool {
  match self.kind() {
    FunctionKeyword | ClassKeyword | InterfaceKeyword | AtToken => true
    AsyncKeyword => {
      let next = self.peek()
      next.kind == FunctionKeyword && !next.preceding_line_break
    }
    AbstractKeyword => {
      let next = self.peek()
      next.kind == ClassKeyword && !next.preceding_line_break
    }
    _ => false
  }
}

///|
fn can_follow_modifier(kind : SyntaxKind) -> Bool {
  kind == OpenBracketToken ||
  kind == OpenBraceToken ||
  kind == AsteriskToken ||
  kind == DotDotDotToken ||
  is_property_token(kind)
}

///|
fn Parser::is_contextual_modifier(self : Parser, permit_const : Bool) -> Bool {
  let kind = self.kind()
  let checkpoint = self.checkpoint()
  self.next()
  let result = match kind {
    ConstKeyword if !permit_const => self.kind() == EnumKeyword
    DefaultKeyword => self.can_follow_default_modifier()
    ExportKeyword =>
      if self.kind() == DefaultKeyword {
        self.next()
        self.can_follow_default_modifier()
      } else {
        let next = if self.kind() == TypeKeyword {
          self.peek().kind
        } else {
          self.kind()
        }
        next == AtToken ||
        (
          next != OpenBraceToken &&
          next != AsteriskToken &&
          next != AsKeyword &&
          can_follow_modifier(next)
        )
      }
    StaticKeyword => can_follow_modifier(self.kind())
    _ => !self.token.preceding_line_break && can_follow_modifier(self.kind())
  }
  self.restore(checkpoint)
  result
}

///|
fn Parser::decorator(self : Parser) -> Node {
  let pos = self.pos()
  self.next()
  let context = self.context
  self.context = context | FlagDecorator
  let expression = if (context & FlagAwait) != 0 && self.kind() == AwaitKeyword {
    let pos = self.pos()
    let missing = self.missing_identifier(1109, parsed=true)
    self.next()
    self.call_access(pos, missing)
  } else {
    self.left_hand_side(true)
  }
  self.context = context
  self.finish(Decorator, pos, children=[Single(expression)])
}

///|
fn has_modifier(modifiers : NodeList?, kind : SyntaxKind) -> Bool {
  match modifiers {
    Some(list) => list.nodes.iter().any(node => node.kind == kind)
    None => false
  }
}

///|
fn Parser::read_declaration(self : Parser, frames : ParserFrames) -> ParserStep {
  let pos = self.pos()
  let context = self.context
  let modifiers = self.parse_modifiers()
  if has_modifier(modifiers, DeclareKeyword) {
    self.context = context | FlagAmbient
    if self.lists.last() is Some(list) &&
      self.reusable_node(list, pos) is Some(node) {
      self.context = context
      return ParsedNode(self.consume_reused_node(node))
    }
  }
  let modifiers = if (self.context & FlagAmbient) != 0 {
    modifiers.map(list => {
      ..list,
      nodes: list.nodes.map(node => { ..node, flags: node.flags | FlagAmbient, }),
    })
  } else {
    modifiers
  }
  let result = match self.kind() {
    VarKeyword | LetKeyword | ConstKeyword | UsingKeyword | AwaitKeyword if self.kind() !=
      AwaitKeyword ||
      self.is_variable_start() => {
      let children = []
      list_child(children, modifiers)
      let child_slot_mask = child_slots([modifiers is Some(_), true])
      frames.push_statement(RestoreStatementContext(context))
      frames.push_statement(
        FinishVariableStatement(
          statement_header(VariableStatement, pos, children, child_slot_mask~),
        ),
      )
      return ReadVariableList(false)
    }
    FunctionKeyword => {
      frames.push_statement(RestoreStatementContext(context))
      return ReadFunction(FunctionDeclaration, modifiers)
    }
    ClassKeyword => {
      frames.push_statement(RestoreStatementContext(context))
      return ReadClass(ClassDeclaration, modifiers)
    }
    InterfaceKeyword => {
      frames.push_statement(RestoreStatementContext(context))
      return self.read_interface(pos, modifiers)
    }
    TypeKeyword => {
      frames.push_statement(RestoreStatementContext(context))
      return self.read_type_alias(pos, modifiers, frames)
    }
    EnumKeyword => self.enum_declaration(pos, modifiers)
    NamespaceKeyword | ModuleKeyword | GlobalKeyword => {
      frames.push_statement(RestoreStatementContext(context))
      return self.read_module_declaration(pos, modifiers, frames)
    }
    ImportKeyword => self.import_declaration(pos, modifiers)
    ExportKeyword | DefaultKeyword => self.export_declaration(pos, modifiers)
    _ => {
      self.scanner.report(1146, self.pos(), 0)
      let children = []
      list_child(children, modifiers)
      self.finish(MissingDeclaration, pos, children~)
    }
  }
  self.context = context
  ParsedNode(result)
}

///|
priv struct VariableListFrame {
  pos : Int32
  list_pos : Int32
  flags : Int32
  context : Int32
  in_for : Bool
  declarations : Array[Node]
  mut trailing_comma : Bool
}

///|
fn Parser::read_variable_list(self : Parser, in_for : Bool) -> ParserStep {
  let pos = self.pos()
  let flags = match self.kind() {
    LetKeyword => FlagLet
    ConstKeyword => FlagConst
    UsingKeyword => FlagUsing
    AwaitKeyword => FlagConst | FlagUsing
    _ => 0
  }
  self.next()
  if flags == (FlagConst | FlagUsing) {
    ignore(self.eat(UsingKeyword))
  }
  let missing = if self.kind() == OfKeyword {
    let checkpoint = self.checkpoint()
    self.next()
    let result = self.is_identifier() && self.peek().kind == CloseParenToken
    self.restore(checkpoint)
    result
  } else {
    false
  }
  if missing {
    let declarations = node_list(self.pos(), self.pos(), [], missing=true)
    return ParsedNode(
      self.finish(
        VariableDeclarationList,
        pos,
        children=[List(declarations)],
        flags~,
      ),
    )
  }
  let context = self.context
  self.context = if in_for {
    context | FlagDisallowIn
  } else {
    context & FlagDisallowIn.lnot()
  }
  self.lists.push(VariableDeclarations)
  ReadVariableDeclarations({
    pos,
    list_pos: self.pos(),
    flags,
    context,
    in_for,
    declarations: [],
    trailing_comma: false,
  })
}

///|
fn Parser::read_variable_declarations(
  self : Parser,
  list : VariableListFrame,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(VariableDeclarations) {
    Some(FreshElement) => {
      frames.push_statement(FinishVariableDeclaration(list, self.token.start))
      ReadVariableDeclaration(!list.in_for)
    }
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_variable_declaration(list, start, node)
    }
    None => self.finish_variable_list(list)
  }
}

///|
fn Parser::append_variable_declaration(
  self : Parser,
  list : VariableListFrame,
  start : Int32,
  node : Node,
) -> ParserStep {
  list.declarations.push(node)
  let separator = self.delimited_separator(VariableDeclarations, start)
  list.trailing_comma = separator is CommaSeparator
  if separator is EndOfList {
    self.finish_variable_list(list)
  } else {
    ReadVariableDeclarations(list)
  }
}

///|
fn Parser::finish_variable_list(
  self : Parser,
  list : VariableListFrame,
) -> ParserStep {
  ignore(self.lists.pop())
  let declarations = node_list(
    list.list_pos,
    self.pos(),
    list.declarations,
    trailing_comma=list.trailing_comma,
  )
  self.context = list.context
  ParsedNode(
    self.finish(
      VariableDeclarationList,
      list.pos,
      children=[List(declarations)],
      flags=list.flags,
    ),
  )
}

///|
fn Parser::read_variable_declaration(
  self : Parser,
  allow_exclamation : Bool,
  frames : ParserFrames,
) -> ParserStep {
  frames.push_statement(
    ContinueVariableDeclaration(self.pos(), allow_exclamation),
  )
  ReadBindingName(18029)
}

///|
fn Parser::finish_variable_declaration(
  self : Parser,
  pos : Int32,
  allow_exclamation : Bool,
  name : Node,
  frames : ParserFrames,
) -> ParserStep {
  let children = [Single(name)]
  let bang = if allow_exclamation &&
    name.kind == Identifier &&
    !self.token.preceding_line_break {
    self.optional_token(ExclamationToken)
  } else {
    None
  }
  child(children, bang)
  let has_bang = bang is Some(_)
  if self.eat(ColonToken) {
    frames.push_statement(FinishVariableAnnotation(pos, children, has_bang))
    ReadType(StartType)
  } else {
    self.finish_variable_annotation(pos, children, has_bang, None, frames)
  }
}

///|
fn Parser::finish_variable_annotation(
  self : Parser,
  pos : Int32,
  children : Array[Child],
  has_bang : Bool,
  annotation : Node?,
  frames : ParserFrames,
) -> ParserStep {
  child(children, annotation)
  let initializer = self.eat(EqualsToken)
  let child_slot_mask = child_slots([
    true,
    has_bang,
    annotation is Some(_),
    initializer,
  ])
  if initializer {
    frames.push_statement(
      FinishStatementBody(
        statement_header(VariableDeclaration, pos, children, child_slot_mask~),
      ),
    )
    ReadAssignment(true)
  } else {
    ParsedNode(
      self.finish(VariableDeclaration, pos, children~, child_slot_mask~),
    )
  }
}

///|
fn Parser::parse_modifiers(
  self : Parser,
  permit_const~ : Bool = false,
  allow_decorators~ : Bool = true,
  stop_before_static_block~ : Bool = false,
) -> NodeList? {
  let pos = self.pos()
  let nodes = []
  let mut seen_static = false
  for group = 0; group < 2; group = group + 1 {
    while allow_decorators && self.kind() == AtToken {
      nodes.push(self.decorator())
    }
    let first_modifier = nodes.length()
    while is_modifier(self.kind()) {
      let kind = self.kind()
      if kind == StaticKeyword &&
        (
          seen_static ||
          (stop_before_static_block && self.peek().kind == OpenBraceToken)
        ) {
        break
      }
      if !self.is_contextual_modifier(permit_const) {
        break
      }
      nodes.push(self.consume_token())
      if kind == StaticKeyword {
        seen_static = true
      }
    }
    if !allow_decorators ||
      self.kind() != AtToken ||
      first_modifier == nodes.length() {
      break
    }
  }
  if nodes.is_empty() {
    None
  } else {
    Some(node_list(pos, self.pos(), nodes))
  }
}

///|
fn Parser::read_function(
  self : Parser,
  kind : SyntaxKind,
  modifiers : NodeList?,
) -> ParserStep {
  let pos = modifiers.map(list => list.pos).unwrap_or(self.pos())
  self.next()
  let children = []
  list_child(children, modifiers)
  let star = self.optional_token(AsteriskToken)
  child(children, star)
  let is_async = has_modifier(modifiers, AsyncKeyword)
  let context = self.context
  if kind == FunctionExpression {
    self.context = context |
      (if star is Some(_) { FlagYield } else { 0 }) |
      (if is_async { FlagAwait } else { 0 })
  }
  let named = is_binding_word(self.kind()) ||
    (kind == FunctionDeclaration && !has_modifier(modifiers, DefaultKeyword))
  if named {
    children.push(Single(self.binding_identifier()))
  }
  self.context = context
  ReadMethod({
    kind,
    pos,
    children,
    generator: star is Some(_),
    async_function: is_async,
    prefix_slots: child_slots([modifiers is Some(_), star is Some(_), named]),
    exported: has_modifier(modifiers, ExportKeyword),
    type_accessor: false,
    missing_brace_diagnostic: if kind == FunctionDeclaration {
      Some(1144)
    } else {
      None
    },
  })
}

///|
fn method_header(
  kind : SyntaxKind,
  pos : Int32,
  children : Array[Child],
  generator~ : Bool = false,
  async_function~ : Bool = false,
  prefix_slots~ : Int32 = 0,
  exported~ : Bool = false,
  type_accessor~ : Bool = false,
  missing_brace_diagnostic? : Int32,
) -> MethodHeader {
  {
    kind,
    pos,
    children,
    generator,
    async_function,
    prefix_slots,
    exported,
    type_accessor,
    missing_brace_diagnostic,
  }
}

///|
priv struct MethodHeader {
  kind : SyntaxKind
  pos : Int32
  children : Array[Child]
  generator : Bool
  async_function : Bool
  prefix_slots : Int32
  exported : Bool
  type_accessor : Bool
  missing_brace_diagnostic : Int32?
}

///|
priv struct MethodParametersFrame {
  declaration : MethodHeader
  context : Int32
  signature_context : Int32
  has_type_parameters : Bool
}

///|
fn Parser::read_method(
  self : Parser,
  header : MethodHeader,
  frames : ParserFrames,
) -> ParserStep {
  let context = self.context
  let signature_context = (context & (FlagYield | FlagAwait).lnot()) |
    (if header.generator { FlagYield } else { 0 }) |
    (if header.async_function { FlagAwait } else { 0 })
  let has_type_parameters = self.eat(LessThanToken)
  let signature = {
    declaration: header,
    context,
    signature_context,
    has_type_parameters,
  }
  if has_type_parameters {
    self.enter_type_list(
      TypeParameters,
      CompleteMethodTypeParameters(signature),
    )
  } else {
    self.read_method_parameters(signature, frames)
  }
}

///|
fn Parser::read_method_parameters(
  self : Parser,
  signature : MethodParametersFrame,
  frames : ParserFrames,
) -> ParserStep {
  let outer_await = signature.declaration.exported ||
    (signature.context & FlagAwait) != 0
  self.context = signature.signature_context
  self.start_parameters(outer_await, MethodParameters(signature), frames)
}

///|
fn Parser::finish_method_signature(
  self : Parser,
  signature : MethodParametersFrame,
  parameters : NodeList,
  frames : ParserFrames,
) -> ParserStep {
  let declaration = signature.declaration
  declaration.children.push(List(parameters))
  let context = signature.context
  self.context = if declaration.exported {
    context | FlagAwait
  } else {
    context
  }
  let type_signature = declaration.kind
    is (MethodSignature | CallSignature | ConstructSignature)
  if self.eat_return_type_start(type_signature) {
    frames.push_statement(FinishMethodReturn(signature, type_signature))
    ReadType(ReadReturnAnnotation)
  } else {
    self.finish_method_return(signature, type_signature, None, frames)
  }
}

///|
fn Parser::finish_method_return(
  self : Parser,
  signature : MethodParametersFrame,
  type_signature : Bool,
  annotation : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let { declaration, context, signature_context, has_type_parameters, } = signature
  let {
    kind,
    pos,
    children,
    prefix_slots,
    type_accessor,
    missing_brace_diagnostic,
    ..
  } = declaration
  child(children, annotation)
  let body = if type_signature ||
    (type_accessor && self.kind() != OpenBraceToken) {
    self.member_semicolon(false)
    false
  } else if self.kind() == OpenBraceToken ||
    kind == FunctionExpression ||
    (self.kind() != SemicolonToken && !self.can_insert_semicolon()) {
    true
  } else {
    self.semicolon()
    false
  }
  let prefix_width = match kind {
    FunctionDeclaration | FunctionExpression | MethodSignature => 3
    MethodDeclaration => 5
    Constructor | GetAccessor | SetAccessor => 2
    _ => 0
  }
  let tail = child_slots([
    has_type_parameters,
    true,
    annotation is Some(_),
    body,
  ])
  let child_slot_mask = prefix_slots | (tail << prefix_width)
  if body {
    let finish = statement_header(kind, pos, children, child_slot_mask~)
    frames.push_statement(FinishFunctionBody(finish, context, self.top_level))
    self.context = signature_context & FlagDecorator.lnot()
    self.top_level = false
    ReadBlock(Block, false, missing_brace_diagnostic)
  } else {
    self.context = context
    ParsedNode(self.finish(kind, pos, children~, child_slot_mask~))
  }
}

///|
fn Parser::read_type_alias(
  self : Parser,
  pos : Int32,
  modifiers : NodeList?,
  frames : ParserFrames,
) -> ParserStep {
  self.next()
  if self.token.preceding_line_break {
    self.error(1142)
  }
  let children = []
  list_child(children, modifiers)
  children.push(Single(self.identifier()))
  let types = self.type_parameters()
  list_child(children, types)
  ignore(self.expect(EqualsToken, "="))
  let child_slot_mask = child_slots([
    modifiers is Some(_),
    true,
    types is Some(_),
    true,
  ])
  let header = statement_header(
    TypeAliasDeclaration,
    pos,
    children,
    child_slot_mask~,
  )
  if self.kind() == IntrinsicKeyword && self.peek().kind != DotToken {
    let target = self.consume_token()
    self.finish_type_alias(header, target)
  } else {
    frames.push_statement(FinishTypeAlias(header))
    ReadType(StartType)
  }
}

///|
fn Parser::finish_type_alias(
  self : Parser,
  header : StatementHeader,
  target : Node,
) -> ParserStep {
  self.semicolon()
  ParsedNode(self.finish_statement_body(header, target))
}

///|
fn Parser::enum_declaration(
  self : Parser,
  pos : Int32,
  modifiers : NodeList?,
) -> Node {
  self.next()
  let children = []
  list_child(children, modifiers)
  children.push(Single(self.identifier()))
  if self.expect(OpenBraceToken, "{") {
    let context = self.context
    self.context = context & (FlagYield | FlagAwait).lnot()
    let members = self.delimited(EnumMembers, p => {
      let pos = p.pos()
      let children = [Single(p.property_name())]
      if p.eat(EqualsToken) {
        children.push(Single(p.assignment_allow_in()))
      }
      p.finish(EnumMember, pos, children~)
    })
    self.context = context
    children.push(List(members))
    ignore(self.expect(CloseBraceToken, "}"))
  } else {
    children.push(List(node_list(self.pos(), self.pos(), [], missing=true)))
  }
  let child_slot_mask = child_slots([modifiers is Some(_), true, true])
  self.finish(EnumDeclaration, pos, children~, child_slot_mask~)
}

///|
fn Parser::read_module_declaration(
  self : Parser,
  pos : Int32,
  modifiers : NodeList?,
  frames : ParserFrames,
) -> ParserStep {
  let kind = self.kind()
  if kind != GlobalKeyword {
    self.next()
  }
  let mut flags = if kind == NamespaceKeyword {
    FlagNamespace
  } else if kind == GlobalKeyword {
    2048
  } else {
    0
  }
  let mut pos = pos
  let mut modifiers = modifiers
  while true {
    let children = []
    list_child(children, modifiers)
    let string_name = flags == 0 && self.kind() == StringLiteral
    let external = string_name || (flags & 2048) != 0
    let name = if string_name {
      self.literal(intern=true)
    } else {
      self.identifier(name=(flags & FlagNestedNamespace) != 0)
    }
    children.push(Single(name))
    let nested = !external && self.eat(DotToken)
    let body = nested || !external || self.kind() == OpenBraceToken
    let child_slot_mask = child_slots([modifiers is Some(_), true, body])
    if !body {
      self.semicolon()
      return ParsedNode(
        self.finish(ModuleDeclaration, pos, children~, flags~, child_slot_mask~),
      )
    }
    frames.push_statement(
      FinishStatementBody(
        statement_header(
          ModuleDeclaration,
          pos,
          children,
          child_slot_mask~,
          flags~,
        ),
      ),
    )
    if !nested {
      return ReadBlock(ModuleBlock, false, None)
    }
    pos = self.pos()
    modifiers = None
    flags = flags | FlagNestedNamespace
  } nobreak {
    abort("unfinished module declaration")
  }
}
