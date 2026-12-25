///|
priv enum ListContext {
  SourceStatements
  BlockStatements
  SwitchClauses
  SwitchStatements
  TypeMembers
  ClassMembers
  HeritageClauses
  HeritageElements
  EnumMembers
  ObjectProperties
  VariableDeclarations
  ObjectBindings
  ArrayBindings
  ArgumentExpressions
  ArrayExpressions
  Parameters
  JSDocParameters
  TypeParameters
  TypeArguments
  TupleElements
  ImportExportSpecifiers
  ImportAttributes
  JsxAttributesContext
  JsxChildrenContext
  JSDocCommentContext
}

///|
fn is_property_token(kind : SyntaxKind) -> Bool {
  is_identifier_name(kind) ||
  kind == StringLiteral ||
  kind == NumericLiteral ||
  kind == BigIntLiteral
}

///|
fn Parser::starts_binding(self : Parser) -> Bool {
  self.is_identifier() ||
  (match self.kind() {
    PrivateIdentifier
    | OpenBracketToken
    | OpenBraceToken
    | AwaitKeyword
    | YieldKeyword => true
    _ => false
  })
}

///|
fn Parser::starts_list_element(
  self : Parser,
  context : ListContext,
  recovering : Bool,
) -> Bool {
  let kind = self.kind()
  match context {
    SourceStatements | BlockStatements | SwitchStatements =>
      if recovering && kind == SemicolonToken {
        false
      } else {
        match kind {
          SemicolonToken
          | OpenBraceToken
          | IfKeyword
          | DoKeyword
          | WhileKeyword
          | ForKeyword
          | SwitchKeyword
          | TryKeyword
          | WithKeyword
          | BreakKeyword
          | ContinueKeyword
          | ReturnKeyword
          | ThrowKeyword
          | DebuggerKeyword
          | CatchKeyword
          | FinallyKeyword
          | AtToken
          | VarKeyword
          | ConstKeyword
          | EnumKeyword => true
          ExportKeyword => self.is_declaration_start()
          AccessorKeyword
          | PublicKeyword
          | PrivateKeyword
          | ProtectedKeyword
          | StaticKeyword
          | ReadonlyKeyword => {
            let next = self.peek()
            self.is_declaration_start() ||
            next.preceding_line_break ||
            !is_identifier_name(next.kind)
          }
          _ => self.starts_expression() || self.is_declaration_start()
        }
      }
    SwitchClauses => kind == CaseKeyword || kind == DefaultKeyword
    TypeMembers => self.starts_type_member()
    ClassMembers => self.starts_class_member(recovering)
    HeritageClauses => is_heritage_keyword(kind)
    HeritageElements => self.starts_heritage_element(recovering)
    EnumMembers => kind == OpenBracketToken || is_property_token(kind)
    ObjectProperties =>
      kind == OpenBracketToken ||
      kind == AsteriskToken ||
      kind == DotDotDotToken ||
      kind == DotToken ||
      is_property_token(kind)
    ObjectBindings =>
      kind == OpenBracketToken ||
      kind == DotDotDotToken ||
      is_property_token(kind)
    ImportAttributes => kind == StringLiteral || is_identifier_name(kind)
    JsxAttributesContext => is_identifier_name(kind) || kind == OpenBraceToken
    JsxChildrenContext | JSDocCommentContext => true
    VariableDeclarations => self.starts_binding()
    ArrayBindings =>
      kind == CommaToken || kind == DotDotDotToken || self.starts_binding()
    TypeParameters =>
      kind == InKeyword || kind == ConstKeyword || self.is_identifier()
    ArrayExpressions if kind == CommaToken || kind == DotToken => true
    ArrayExpressions | ArgumentExpressions =>
      kind == DotDotDotToken || self.starts_expression()
    Parameters | JSDocParameters =>
      kind == DotDotDotToken ||
      kind == AtToken ||
      self.starts_binding() ||
      is_modifier(kind) ||
      (
        starts_type(kind) &&
        (
          context is JSDocParameters ||
          (
            kind != OpenParenToken &&
            kind != MinusToken &&
            kind != FunctionKeyword
          )
        )
      )
    TypeArguments | TupleElements => kind == CommaToken || starts_type(kind)
    ImportExportSpecifiers =>
      if kind == FromKeyword && self.peek().kind == StringLiteral {
        false
      } else {
        kind == StringLiteral || is_identifier_name(kind)
      }
  }
}

///|
fn Parser::list_terminates(self : Parser, context : ListContext) -> Bool {
  let kind = self.kind()
  if kind == EndOfFileToken {
    return true
  }
  match context {
    SourceStatements | JSDocCommentContext => false
    BlockStatements
    | SwitchClauses
    | TypeMembers
    | ClassMembers
    | EnumMembers
    | ObjectProperties
    | ObjectBindings
    | ImportExportSpecifiers
    | ImportAttributes => kind == CloseBraceToken
    SwitchStatements =>
      kind == CloseBraceToken || kind == CaseKeyword || kind == DefaultKeyword
    VariableDeclarations =>
      self.can_insert_semicolon() ||
      kind == SemicolonToken ||
      kind == InKeyword ||
      kind == OfKeyword ||
      kind == EqualsGreaterThanToken
    TypeParameters =>
      kind == GreaterThanToken ||
      kind == OpenParenToken ||
      kind == OpenBraceToken ||
      kind == ExtendsKeyword ||
      kind == ImplementsKeyword
    ArgumentExpressions => kind == CloseParenToken || kind == SemicolonToken
    ArrayExpressions | TupleElements | ArrayBindings =>
      kind == CloseBracketToken
    Parameters | JSDocParameters =>
      kind == CloseParenToken || kind == CloseBracketToken
    TypeArguments => kind != CommaToken
    HeritageClauses => kind == OpenBraceToken || kind == CloseBraceToken
    HeritageElements => kind == OpenBraceToken || is_heritage_keyword(kind)
    JsxAttributesContext => kind == GreaterThanToken || kind == SlashToken
    JsxChildrenContext => kind == LessThanSlashToken
  }
}

///|
fn Parser::recover_list(self : Parser, context : ListContext) -> Bool {
  let kind = self.kind()
  let keyword = kind.id() >= BreakKeyword.id() && kind.id() <= DeferKeyword.id()
  match context {
    SourceStatements if kind == DefaultKeyword =>
      self.error(1005, arguments=["export"])
    SourceStatements | BlockStatements => self.error(1128)
    SwitchClauses => self.error(1130)
    SwitchStatements => self.error(1129)
    TypeMembers => self.error(1131)
    ClassMembers => self.error(1068)
    HeritageClauses => self.error(1179)
    HeritageElements => self.error(1109)
    EnumMembers => self.error(1132)
    VariableDeclarations if keyword =>
      self.error(1389, arguments=[self.token.value.unwrap_or("")])
    VariableDeclarations => self.error(1134)
    ObjectBindings => self.error(1180)
    ArrayBindings => self.error(1181)
    ArgumentExpressions => self.error(1135)
    ObjectProperties => self.error(1136)
    ArrayExpressions => self.error(1137)
    Parameters if keyword =>
      self.error(1390, arguments=[self.token.value.unwrap_or("")])
    Parameters | JSDocParameters => self.error(1138)
    TypeParameters => self.error(1139)
    TypeArguments => self.error(1140)
    TupleElements => self.error(1110)
    ImportExportSpecifiers if kind == FromKeyword =>
      self.error(1005, arguments=["}"])
    ImportExportSpecifiers => self.error(1003)
    ImportAttributes => self.error(1478)
    JsxAttributesContext | JsxChildrenContext | JSDocCommentContext =>
      self.error(1003)
  }
  for enclosing in self.lists {
    if self.list_terminates(enclosing) ||
      self.starts_list_element(enclosing, true) {
      return true
    }
  }
  self.next()
  false
}

///|
priv enum DelimitedSeparator {
  CommaSeparator
  EndOfList
  MissingSeparator
}

///|
fn Parser::delimited_separator(
  self : Parser,
  context : ListContext,
  start : Int32,
) -> DelimitedSeparator {
  if self.eat(CommaToken) {
    return CommaSeparator
  }
  if self.list_terminates(context) {
    return EndOfList
  }
  match context {
    EnumMembers => self.error(1357)
    _ => self.error(1005, arguments=[","])
  }
  if (context is ObjectProperties || context is ImportAttributes) &&
    self.kind() == SemicolonToken &&
    !self.token.preceding_line_break {
    self.next()
  }
  if self.token.start == start {
    self.next()
  }
  MissingSeparator
}

///|
fn Parser::delimited(
  self : Parser,
  context : ListContext,
  parse_element : (Parser) -> Node,
) -> NodeList {
  let pos = self.pos()
  let nodes = []
  let mut trailing_comma = false
  self.lists.push(context)
  while self.next_list_element(context) is Some(next) {
    let start = self.token.start
    let node = match next {
      ReusedElement(node) => self.consume_reused_node(node)
      FreshElement => parse_element(self)
    }
    nodes.push(node)
    let separator = self.delimited_separator(context, start)
    trailing_comma = separator is CommaSeparator
    if separator is EndOfList {
      break
    }
  }
  ignore(self.lists.pop())
  node_list(pos, self.pos(), nodes, trailing_comma~)
}

///|
priv enum ListElement {
  ReusedElement(Node)
  FreshElement
}

///|
fn Parser::next_list_element(
  self : Parser,
  context : ListContext,
) -> ListElement? {
  while true {
    if self.reusable_node(context, self.pos()) is Some(node) {
      return Some(ReusedElement(node))
    }
    if self.starts_list_element(context, false) {
      return Some(FreshElement)
    }
    if self.list_terminates(context) || self.recover_list(context) {
      return None
    }
  } nobreak {
    None
  }
}

///|
fn Parser::append_undelimited_element(
  self : Parser,
  context : ListContext,
  start : Int32,
  node : Node,
  nodes : Array[Node],
) -> Unit {
  if self.token.start == start {
    if self.recover_list(context) {
      // The lookahead accepted a token that the production could not consume.
      self.next()
    }
  } else {
    nodes.push(node)
  }
}

///|
fn Parser::undelimited(
  self : Parser,
  context : ListContext,
  parse_element : (Parser) -> Node,
) -> NodeList {
  let pos = self.pos()
  let nodes = []
  self.lists.push(context)
  while self.next_list_element(context) is Some(next) {
    let start = self.token.start
    let element = match next {
      ReusedElement(node) => self.consume_reused_node(node)
      FreshElement => parse_element(self)
    }
    self.append_undelimited_element(context, start, element, nodes)
  }
  ignore(self.lists.pop())
  node_list(pos, self.pos(), nodes)
}

///|
fn Parser::starts_type_member(self : Parser) -> Bool {
  let kind = self.kind()
  if kind == OpenParenToken ||
    kind == LessThanToken ||
    kind == OpenBracketToken ||
    kind == GetKeyword ||
    kind == SetKeyword {
    return true
  }
  if !is_property_token(kind) {
    return false
  }
  let checkpoint = self.checkpoint()
  while is_modifier(self.kind()) {
    self.next()
  }
  let result = if self.kind() == OpenBracketToken {
    true
  } else {
    if is_property_token(self.kind()) {
      self.next()
    }
    let kind = self.kind()
    kind == OpenParenToken ||
    kind == LessThanToken ||
    kind == QuestionToken ||
    kind == ColonToken ||
    kind == CommaToken ||
    kind == SemicolonToken ||
    self.can_insert_semicolon()
  }
  self.restore(checkpoint)
  result
}

///|
fn Parser::starts_class_member(self : Parser, recovering : Bool) -> Bool {
  match self.kind() {
    AtToken | AsteriskToken | OpenBracketToken | PrivateIdentifier =>
      return true
    SemicolonToken => return !recovering
    _ => ()
  }
  let checkpoint = self.checkpoint()
  let result = self.starts_class_member_worker()
  self.restore(checkpoint)
  result
}

///|
fn Parser::starts_class_member_worker(self : Parser) -> Bool {
  let mut name = None
  while is_modifier(self.kind()) {
    match self.kind() {
      PublicKeyword | PrivateKeyword | ProtectedKeyword | StaticKeyword =>
        return true
      kind => name = Some(kind)
    }
    self.next()
  }
  if self.kind() == AsteriskToken {
    return true
  }
  if is_property_token(self.kind()) {
    name = Some(self.kind())
    self.next()
  }
  if self.kind() == OpenBracketToken {
    return true
  }
  guard name is Some(name) else { return false }
  if name == Identifier ||
    !is_identifier_name(name) ||
    name == GetKeyword ||
    name == SetKeyword {
    return true
  }
  match self.kind() {
    OpenParenToken
    | LessThanToken
    | ExclamationToken
    | ColonToken
    | EqualsToken
    | QuestionToken
    | SemicolonToken => true
    _ => self.can_insert_semicolon()
  }
}
