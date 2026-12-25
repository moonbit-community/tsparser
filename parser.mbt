///|
const FlagLet : Int32 = 1

///|
const FlagConst : Int32 = 2

///|
const FlagUsing : Int32 = 4

///|
const FlagNestedNamespace : Int32 = 8

///|
const FlagNamespace : Int32 = 32

///|
const FlagOptionalChain : Int32 = 64

///|
const FlagDisallowIn : Int32 = 8192

///|
const FlagYield : Int32 = 16384

///|
const FlagDecorator : Int32 = 32768

///|
const FlagAwait : Int32 = 65536

///|
const FlagDisallowConditional : Int32 = 131072

///|
const FlagThisNodeHasError : Int32 = 262144

///|
const FlagJavaScript : Int32 = 524288

///|
const FlagThisNodeOrAnySubNodesHasError : Int32 = 1048576

///|
const FlagHasAggregatedChildData : Int32 = 2097152

///|
const FlagPossiblyContainsDynamicImport : Int32 = 4194304

///|
const FlagPossiblyContainsImportMeta : Int32 = 8388608

///|
const FlagJSDoc : Int32 = 16777216

///|
const FlagDeprecated : Int32 = 536870912

///|
const FlagAmbient : Int32 = 33554432

///|
const FlagInWith : Int32 = 67108864

///|
const FlagJson : Int32 = 134217728

///|
priv struct Parser {
  scanner : Scanner
  statistics : ParseStatistics
  js_doc_diagnostics : Array[Diagnostic]
  mut js_doc_diagnostic_start : Int32
  script_kind : ScriptKind
  mut token : Token
  mut context : Int32
  mut source_flags : Int32
  mut finished_error_epoch : Int32
  mut depth : Int32
  mut top_level : Bool
  failed_arrows : Map[Int32, Bool]
  lists : Array[ListContext]
  cursor : SyntaxCursor?
}

///|
fn Parser::from_scanner(
  scanner : Scanner,
  script_kind : ScriptKind,
  context : Int32,
  source_flags~ : Int32 = context,
  depth~ : Int32 = 0,
  scan_initial~ : Bool = true,
  lists~ : Array[ListContext] = [],
  failed_arrows~ : Map[Int32, Bool] = {},
  statistics~ : ParseStatistics = ParseStatistics::new(),
  cursor? : SyntaxCursor,
) -> Parser {
  scanner.parsing = true
  {
    scanner,
    statistics,
    script_kind,
    js_doc_diagnostics: [],
    js_doc_diagnostic_start: 0,
    token: if scan_initial {
      scanner.next()
    } else {
      scanner.token(EndOfFileToken, 0, 0)
    },
    context,
    source_flags,
    finished_error_epoch: 0,
    depth,
    top_level: true,
    failed_arrows,
    lists,
    cursor,
  }
}

///|
priv struct Checkpoint {
  token : Token
  diagnostics : Int32
  js_doc_diagnostics : Int32
  error_epoch : Int32
  finished_error_epoch : Int32
  source_flags : Int32
}

///|
fn Parser::checkpoint(self : Parser) -> Checkpoint {
  {
    token: self.token,
    diagnostics: self.scanner.diagnostics.length(),
    js_doc_diagnostics: self.js_doc_diagnostics.length(),
    error_epoch: self.scanner.error_epoch,
    finished_error_epoch: self.finished_error_epoch,
    source_flags: self.source_flags,
  }
}

///|
fn Parser::restore(self : Parser, checkpoint : Checkpoint) -> Unit {
  // Allocations and identifier interning persist across speculative parses.
  self.token = checkpoint.token
  self.scanner.offset = checkpoint.token.end
  self.scanner.preceding_line_break = checkpoint.token.preceding_line_break
  self.scanner.unterminated = checkpoint.token.unterminated
  self.scanner.unicode_escape = checkpoint.token.unicode_escape
  self.scanner.extended_unicode_escape = checkpoint.token.extended_unicode_escape
  self.scanner.invalid_escape = checkpoint.token.invalid_escape
  self.scanner.token_flags = checkpoint.token.flags
  self.scanner.diagnostics.truncate(checkpoint.diagnostics)
  self.js_doc_diagnostics.truncate(checkpoint.js_doc_diagnostics)
  self.scanner.error_epoch = checkpoint.error_epoch
  self.finished_error_epoch = checkpoint.finished_error_epoch
  self.source_flags = checkpoint.source_flags
}

///|
fn Parser::kind(self : Parser) -> SyntaxKind {
  self.token.kind
}

///|
fn Parser::pos(self : Parser) -> Int32 {
  self.token.pos
}

///|
fn Parser::next(self : Parser) -> Unit {
  if self.token.unicode_escape &&
    self.kind().id() >= BreakKeyword.id() &&
    self.kind().id() <= DeferKeyword.id() {
    self.error(1260)
  }
  self.next_unchecked()
}

///|
fn Parser::next_unchecked(self : Parser) -> Unit {
  self.token = self.scanner.next()
}

///|
fn Parser::peek(self : Parser) -> Token {
  let checkpoint = self.checkpoint()
  self.next()
  let token = self.token
  self.restore(checkpoint)
  token
}

///|
fn Parser::eat(self : Parser, kind : SyntaxKind) -> Bool {
  if self.kind() == kind {
    self.next()
    true
  } else {
    false
  }
}

///|
fn Parser::error(
  self : Parser,
  code : Int32,
  arguments~ : Array[String] = [],
) -> Unit {
  let start = self.token.start
  self.scanner.report(code, start, self.token.end - start, arguments~)
}

///|
fn Parser::missing_identifier(
  self : Parser,
  diagnostic : Int32,
  parsed~ : Bool = false,
) -> Node {
  if parsed {
    self.statistics.identifier_count += 1
  }
  let pos = self.pos()
  if self.kind() == EndOfFileToken {
    self.scanner.report(diagnostic, pos, 0)
  } else {
    self.error(diagnostic)
  }
  self.finish(Identifier, pos, value="")
}

///|
fn Parser::expect(self : Parser, kind : SyntaxKind, spelling : String) -> Bool {
  if self.eat(kind) {
    true
  } else {
    self.error(1005, arguments=[spelling])
    false
  }
}

///|
fn Parser::finish(
  self : Parser,
  kind : SyntaxKind,
  pos : Int32,
  children~ : Array[Child] = [],
  value? : String,
  operator? : SyntaxKind,
  is_type_only? : Bool,
  literal? : LiteralDetails,
  multi_line? : Bool,
  js_doc_details? : JSDocDetails,
  child_slot_mask~ : Int32 = -1,
  flags~ : Int32 = 0,
  end? : Int32,
  attach_doc~ : Bool = true,
) -> Node {
  self.statistics.node_count += 1
  let error_epoch = self.scanner.error_epoch
  let error_flag = if error_epoch != self.finished_error_epoch {
    self.finished_error_epoch = error_epoch
    FlagThisNodeHasError
  } else {
    0
  }
  let node : Node = {
    kind,
    pos,
    end: end.unwrap_or(self.pos()),
    flags: self.context | flags | error_flag,
    transform_flags: 0,
    parent_slot: -1,
    children,
    child_slot_mask,
    value,
    operator,
    is_type_only,
    literal,
    multi_line,
    js_doc: None,
    js_doc_details,
  }
  if attach_doc {
    self.attach_js_doc(node)
  } else {
    node
  }
}

///|
fn Parser::consume_token(self : Parser) -> Node {
  let token = self.token
  self.next()
  self.finish(token.kind, token.pos, end=token.end)
}

///|
fn Parser::optional_token(self : Parser, kind : SyntaxKind) -> Node? {
  if self.kind() == kind {
    Some(self.consume_token())
  } else {
    None
  }
}

///|
fn Parser::expect_token(
  self : Parser,
  kind : SyntaxKind,
  spelling : String,
) -> Node {
  match self.optional_token(kind) {
    Some(token) => token
    None => {
      self.error(1005, arguments=[spelling])
      self.finish(kind, self.pos())
    }
  }
}

///|
fn is_identifier_name(kind : SyntaxKind) -> Bool {
  kind == Identifier ||
  kind == PrivateIdentifier ||
  (kind.id() >= BreakKeyword.id() && kind.id() <= DeferKeyword.id())
}

///|
fn is_binding_word(kind : SyntaxKind) -> Bool {
  kind == Identifier ||
  (kind.id() > WithKeyword.id() && kind.id() <= DeferKeyword.id())
}

///|
fn Parser::binding_identifier(self : Parser) -> Node {
  self.identifier(name=is_binding_word(self.kind()))
}

///|
fn Parser::is_identifier(self : Parser) -> Bool {
  let kind = self.kind()
  is_binding_word(kind) &&
  (kind != AwaitKeyword || (self.context & FlagAwait) == 0) &&
  (kind != YieldKeyword || (self.context & FlagYield) == 0)
}

///|
fn Parser::identifier(
  self : Parser,
  name~ : Bool = false,
  private_name~ : Bool = false,
) -> Node {
  if self.kind() == Unknown {
    self.token = self.scanner.rescan_invalid_identifier(self.token)
  }
  let token = self.token
  if (name && is_identifier_name(token.kind)) ||
    (!name && self.is_identifier()) ||
    token.kind == PrivateIdentifier {
    if token.kind == PrivateIdentifier && !private_name && !name {
      self.error(18016)
    }
    let kind = if private_name && token.kind == PrivateIdentifier {
      PrivateIdentifier
    } else {
      self.statistics.identifier_count += 1
      Identifier
    }
    let value = self.statistics.intern(token.value.unwrap_or(""))
    self.next_unchecked()
    self.finish(
      kind,
      if (token.flags & TokenPrecedingJSDocAsterisk) != 0 {
        token.start
      } else {
        token.pos
      },
      value~,
      end=token.end,
      flags=if token.extended_unicode_escape && kind == Identifier {
        256
      } else {
        0
      },
    )
  } else {
    self.statistics.identifier_count += 1
    if token.kind == EndOfFileToken {
      self.scanner.report(1003, self.pos(), 0)
    } else if token.kind.id() >= BreakKeyword.id() &&
      token.kind.id() <= WithKeyword.id() {
      self.error(1359, arguments=[token.value.unwrap_or("")])
    } else {
      self.error(1003)
    }
    self.finish(Identifier, self.pos(), value="")
  }
}

///|
fn Parser::after_dot(
  self : Parser,
  private_name~ : Bool = true,
  escape~ : Bool = true,
  allow_reserved~ : Bool = true,
) -> Node {
  if self.token.preceding_line_break && is_identifier_name(self.kind()) {
    let next = self.peek()
    if !next.preceding_line_break && is_identifier_name(next.kind) {
      self.scanner.report(1003, self.pos(), 0)
      return self.finish(Identifier, self.pos(), value="")
    }
  }
  if self.kind() == PrivateIdentifier && !private_name {
    ignore(self.identifier(private_name=true))
    self.scanner.report(1003, self.pos(), 0)
    return self.finish(Identifier, self.pos(), value="")
  }
  if !escape && self.token.unicode_escape {
    self.error(17021)
  }
  self.identifier(name=allow_reserved, private_name~)
}

///|
fn Parser::literal(self : Parser, intern~ : Bool = false) -> Node {
  let token = self.token
  let literal = self.literal_details(token)
  let value = if intern {
    token.value.map(text => self.statistics.intern(text))
  } else {
    token.value
  }
  self.next()
  self.finish(token.kind, token.pos, value?, end=token.end, literal?)
}

///|
fn Parser::literal_details(self : Parser, token : Token) -> LiteralDetails? {
  let raw_text = match token.kind {
    NoSubstitutionTemplateLiteral
    | TemplateHead
    | TemplateMiddle
    | TemplateTail => {
      let suffix = if token.unterminated {
        0
      } else if token.kind == TemplateHead || token.kind == TemplateMiddle {
        2
      } else {
        1
      }
      Some(slice_text(self.scanner.text, token.start + 1, token.end - suffix))
    }
    _ => None
  }
  let flags = match token.kind {
    NumericLiteral =>
      token.flags & (16 | 32 | 64 | 128 | 256 | 512 | 8192 | 16384)
    NoSubstitutionTemplateLiteral
    | TemplateHead
    | TemplateMiddle
    | TemplateTail => token.flags & (8 | 1024 | 2048 | 4096)
    _ => 0
  }
  if raw_text is None &&
    flags == 0 &&
    !token.extended_unicode_escape &&
    !token.unterminated {
    None
  } else {
    Some({
      raw_text,
      flags,
      unterminated: token.unterminated,
      extended_unicode_escape: token.extended_unicode_escape,
      jsx_whitespace_only: false,
    })
  }
}

///|
fn Parser::can_insert_semicolon(self : Parser) -> Bool {
  self.token.preceding_line_break ||
  self.kind() == CloseBraceToken ||
  self.kind() == EndOfFileToken
}

///|
fn Parser::semicolon(self : Parser) -> Unit {
  if !self.eat(SemicolonToken) && !self.can_insert_semicolon() {
    self.error(1005, arguments=[";"])
  }
}

///|
pub fn parse_source_file(
  file_name : String,
  text : String,
  script_kind~ : ScriptKind = script_kind_from_name(file_name),
  script_target~ : Int32 = 99,
  js_doc_mode~ : JSDocParsingMode = ParseAll,
  set_parent_nodes~ : Bool = false,
  implied_node_format? : Int32,
  set_external_module_indicator? : (ModuleDetectionInput) -> ExternalModuleIndicator,
) -> ParseResult {
  parse_file(
    file_name,
    text,
    if script_target == 100 {
      JSON
    } else {
      script_kind
    },
    script_target,
    js_doc_mode,
    validate_json=true,
    set_parent_nodes~,
    implied_node_format?,
    set_external_module_indicator?,
  )
}

///|
/// Parse JSON and retain the JSON syntax tree, including recoverable errors.
pub fn parse_json_text(
  file_name : String,
  text : String,
  script_target~ : Int32 = 2,
  set_parent_nodes~ : Bool = false,
) -> ParseResult {
  parse_file(
    file_name,
    text,
    JSON,
    script_target,
    ParseAll,
    validate_json=false,
    set_parent_nodes~,
  )
}

///|
/// Parse an Identifier or QualifiedName, allowing keywords as names.
/// A lexically invalid name or any remaining token makes the parse fail.
pub fn parse_isolated_entity_name(
  text : String,
  script_target~ : Int32 = 99,
) -> Node? {
  let scanner = Scanner::new(text, JS, script_target~)
  let parser = Parser::from_scanner(scanner, JS, FlagJavaScript)
  let name = parser.entity_name()
  if parser.kind() != EndOfFileToken || !scanner.diagnostics.is_empty() {
    return None
  }
  set_transform_flags(name)
  Some(name)
}

///|
fn parse_file(
  file_name : String,
  text : String,
  script_kind : ScriptKind,
  script_target : Int32,
  js_doc_mode : JSDocParsingMode,
  validate_json~ : Bool,
  set_parent_nodes~ : Bool,
  implied_node_format? : Int32,
  set_external_module_indicator? : (ModuleDetectionInput) -> ExternalModuleIndicator,
  cursor? : SyntaxCursor,
) -> ParseResult {
  let implied_node_format = if script_kind == JSON {
    None
  } else {
    implied_node_format
  }
  let set_external_module_indicator = if script_kind == JSON {
    None
  } else {
    set_external_module_indicator
  }
  let file_name = if script_kind == JSON {
    file_name
  } else {
    normalize_source_file_name(file_name)
  }
  let scanner = Scanner::new(text, script_kind, script_target~, js_doc_mode~)
  let is_declaration = script_kind != JSON &&
    is_declaration_file_name(file_name)
  let context = (if script_kind == JS ||
      script_kind == JSX ||
      script_kind == JSON {
      FlagJavaScript
    } else {
      0
    }) |
    (if is_declaration { FlagAmbient } else { 0 }) |
    (if script_kind == JSON { FlagJson } else { 0 })
  let parser = Parser::from_scanner(scanner, script_kind, context, cursor?)
  let statements = if script_kind == JSON {
    parser.json_statements()
  } else {
    parser.undelimited(SourceStatements, p => p.statement())
  }
  let eof = parser.finish(EndOfFileToken, parser.pos(), end=text.length())
  parser.statistics.node_count += 1
  let mut root : Node = {
    kind: SourceFile,
    pos: 0,
    end: text.length(),
    literal: None,
    multi_line: None,
    flags: parser.source_flags,
    transform_flags: 0,
    parent_slot: -1,
    children: [List(statements), Single(eof)],
    child_slot_mask: -1,
    value: None,
    operator: None,
    is_type_only: None,
    js_doc: None,
    js_doc_details: None,
  }
  set_transform_flags(root)
  let initial_indicator = parser.detect_external_module(
    root, statements, file_name, is_declaration, implied_node_format, set_external_module_indicator,
  )
  let reparsed = parser.reparse_top_level_await(
    root,
    statements,
    !(initial_indicator is NotExternalModule),
  )
  let indicator = if physical_equal(reparsed, statements) {
    initial_indicator
  } else {
    parser.statistics.node_count += 1
    root = {
      ..root,
      flags: parser.source_flags,
      children: [List(reparsed), Single(eof)],
    }
    set_transform_flags(root)
    parser.detect_external_module(
      root, reparsed, file_name, is_declaration, implied_node_format, set_external_module_indicator,
    )
  }
  root.flags = parser.source_flags
  if validate_json &&
    script_kind == JSON &&
    reparsed.nodes is [statement] &&
    statement.children is [Single(expression)] {
    parser.validate_json(expression)
  }
  let metadata = parser.source_metadata(
    is_declaration, indicator, implied_node_format,
  )
  {
    root,
    metadata,
    statistics: parser.statistics,
    diagnostics: scanner.diagnostics,
    js_doc_diagnostics: parser.js_doc_diagnostics,
    file_name,
    text,
    parent_index: if set_parent_nodes || !scanner.doc_eligible.is_empty() {
      bind_parse_parents(root, set_parent_nodes)
    } else {
      None
    },
    validate_json,
    set_external_module_indicator,
    incrementally_updated: false,
  }
}

///|
fn Parser::node_start(self : Parser, node : Node) -> Int32 {
  self.skip_trivia_at(node.pos).min(node.end)
}

///|
fn Parser::skip_trivia_at(self : Parser, pos : Int32) -> Int32 {
  let scanner = Scanner::new(self.scanner.text, self.script_kind)
  scanner.offset = pos
  scanner.skip_trivia()
  scanner.offset
}

///|
fn Parser::report_node(
  self : Parser,
  code : Int32,
  node : Node,
  arguments~ : Array[String] = [],
) -> Unit {
  let start = self.node_start(node)
  self.scanner.report(code, start, node.end - start, arguments~)
}
