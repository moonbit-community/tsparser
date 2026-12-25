///|
/// The external-module indicator may be a syntax node or a forced boolean.
pub(all) enum ExternalModuleIndicator {
  NotExternalModule
  ExternalModuleNode(Node)
  ForcedExternalModule
}

///|
pub(all) struct ModuleDetectionInput {
  root : Node
  statements : NodeList
  file_name : String
  text : String
  script_kind : ScriptKind
  language_version : Int32
  is_declaration_file : Bool
  implied_node_format : Int32?
  default_indicator : Node?
}

///|
fn Parser::detect_external_module(
  self : Parser,
  root : Node,
  statements : NodeList,
  file_name : String,
  is_declaration_file : Bool,
  implied_node_format : Int32?,
  set_external_module_indicator : ((ModuleDetectionInput) -> ExternalModuleIndicator)?,
) -> ExternalModuleIndicator {
  if self.script_kind == JSON {
    return NotExternalModule
  }
  let default_indicator = self.external_module_indicator(statements)
  match set_external_module_indicator {
    Some(detect) =>
      detect({
        root,
        statements,
        file_name,
        text: self.scanner.text,
        script_kind: self.script_kind,
        language_version: self.scanner.script_target,
        is_declaration_file,
        implied_node_format,
        default_indicator,
      })
    None if default_indicator is Some(node) => ExternalModuleNode(node)
    None => NotExternalModule
  }
}

///|
fn external_module_statement(node : Node) -> Bool {
  match node.kind {
    ImportDeclaration | ExportDeclaration | ExportAssignment => true
    ImportEqualsDeclaration =>
      has_export_modifier(node) ||
      (
        node.children.last() is Some(Single(reference)) &&
        reference.kind == ExternalModuleReference
      )
    VariableStatement
    | FunctionDeclaration
    | ClassDeclaration
    | InterfaceDeclaration
    | TypeAliasDeclaration
    | EnumDeclaration
    | ModuleDeclaration => has_export_modifier(node)
    _ => false
  }
}

///|
fn has_export_modifier(node : Node) -> Bool {
  node.children.get(0) is Some(List(modifiers)) &&
  modifiers.nodes.iter().any(modifier => modifier.kind == ExportKeyword)
}

///|
fn Parser::external_module_indicator(
  self : Parser,
  statements : NodeList,
) -> Node? {
  let declaration = statements.nodes
    .iter()
    .find_first(external_module_statement)
  if declaration is Some(_) ||
    (self.source_flags & FlagPossiblyContainsImportMeta) == 0 {
    return declaration
  }
  let stack = []
  for index = statements.nodes.length() - 1; index >= 0; index = index - 1 {
    stack.push(statements.nodes[index])
  }
  while stack.pop() is Some(node) {
    if node.kind == MetaProperty &&
      node.operator == Some(ImportKeyword) &&
      node.children is [Single(name)] &&
      name.value == Some("meta") {
      return Some(node)
    }
    for index = node.children.length() - 1; index >= 0; index = index - 1 {
      match node.children[index] {
        Single(node) => stack.push(node)
        List(list) =>
          for index = list.nodes.length() - 1; index >= 0; index = index - 1 {
            stack.push(list.nodes[index])
          }
      }
    }
  }
  None
}

///|
fn statement_may_contain_await(statement : Node) -> Bool {
  (statement.flags & FlagAwait) == 0 &&
  (statement.transform_flags & TransformPossibleTopLevelAwait) != 0
}

///|
fn Parser::reparse_top_level_await(
  self : Parser,
  root : Node,
  original : NodeList,
  is_external_module : Bool,
) -> NodeList {
  if (self.context & (FlagAmbient | FlagJson)) != 0 ||
    (root.transform_flags & TransformPossibleTopLevelAwait) == 0 ||
    !is_external_module {
    return original
  }
  let nodes = original.nodes
  let await_statements = nodes.map(statement_may_contain_await)
  if !await_statements.iter().any(found => found) {
    return original
  }

  let statements = []
  let cursor : SyntaxCursor = {
    root,
    change_start: -1,
    new_end: -1,
    reparsing_await: true,
    siblings: nodes,
    index: 0,
    last_pos: -1,
  }
  let original_diagnostics = self.scanner.diagnostics.copy()
  let diagnostics = []
  let mut diagnostic_index = 0
  let mut index = 0
  while index < nodes.length() {
    if !await_statements[index] {
      let statement = nodes[index]
      statements.push(statement)
      while diagnostic_index < original_diagnostics.length() &&
            original_diagnostics[diagnostic_index].start < statement.end {
        diagnostics.push(original_diagnostics[diagnostic_index])
        diagnostic_index += 1
      }
      index += 1
      continue
    }

    let start_pos = nodes[index].pos
    while diagnostic_index < original_diagnostics.length() &&
          original_diagnostics[diagnostic_index].start < start_pos {
      diagnostics.push(original_diagnostics[diagnostic_index])
      diagnostic_index += 1
    }
    let scanner = Scanner::new(
      self.scanner.text,
      self.script_kind,
      script_target=self.scanner.script_target,
      js_doc_mode=self.scanner.js_doc_mode,
    )
    scanner.offset = start_pos
    let reparser = Parser::from_scanner(
      scanner,
      self.script_kind,
      self.context | FlagAwait,
      source_flags=self.source_flags,
      failed_arrows=self.failed_arrows,
      statistics=self.statistics,
      cursor~,
    )
    index += 1
    while index < nodes.length() && await_statements[index] {
      index += 1
    }
    while reparser.kind() != EndOfFileToken {
      let start = reparser.pos()
      let statement = reparser.list_element(SourceStatements, p => p.statement())
      statements.push(statement)
      if reparser.pos() == start {
        reparser.next()
      }
      if index < nodes.length() {
        if statement.end == nodes[index].pos {
          break
        }
        if statement.end > nodes[index].pos {
          index += 1
          while index < nodes.length() && await_statements[index] {
            index += 1
          }
        }
      }
    }
    self.source_flags = self.source_flags | reparser.source_flags
    let end_pos = if index < nodes.length() {
      nodes[index].pos
    } else {
      self.scanner.text.length() + 1
    }
    for diagnostic in scanner.diagnostics {
      if diagnostic.start < end_pos {
        diagnostics.push(diagnostic)
      }
    }
    while diagnostic_index < original_diagnostics.length() &&
          original_diagnostics[diagnostic_index].start < end_pos {
      diagnostic_index += 1
    }
  }
  diagnostics.append(original_diagnostics[diagnostic_index:])
  self.scanner.diagnostics.clear()
  self.scanner.diagnostics.append(diagnostics[:])
  self.finished_error_epoch = self.scanner.error_epoch
  { ..original, nodes: statements, }
}
