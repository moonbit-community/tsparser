///|
fn diagnostic_json(diagnostic : @tsparser.Diagnostic) -> Json {
  Json::array([
    Json(diagnostic.code),
    Json(diagnostic.start),
    Json(diagnostic.length),
    Json::string(diagnostic.message()),
    match diagnostic.related {
      Some(related) => Json::array(related.map(diagnostic_json))
      None => Json::null()
    },
  ])
}

///|
fn write_number(out : StringBuilder, number : Int32) -> Unit {
  out.write_char(',')
  out.write_string(number.to_string())
}

///|
fn write_bool(out : StringBuilder, value : Bool) -> Unit {
  out.write_string(if value { ",true" } else { ",false" })
}

///|
fn write_string(out : StringBuilder, text : String?) -> Unit {
  out.write_char(',')
  match text {
    Some(value) => out.write_string(Json::string(value).stringify())
    None => out.write_string("null")
  }
}

///|
pub fn child_field_schema(kind : Int32) -> String {
  if @tsparser.SyntaxKind::from_id(kind) is Some(kind) {
    kind.child_field_schema()
  } else {
    ""
  }
}

///|
fn write_node_header(
  out : StringBuilder,
  node : @tsparser.Node,
  parent : @tsparser.Node?,
  parent_index : @tsparser.ParentIndex?,
) -> Unit {
  out.write_char('[')
  out.write_string(node.kind.id().to_string())
  write_number(out, node.pos)
  write_number(out, node.end)
  write_number(out, node.flags)
  write_string(out, node.value)
  match node.operator {
    Some(operator) => write_number(out, operator.id())
    None => out.write_string(",null")
  }
  match node.is_type_only {
    Some(value) => write_bool(out, value)
    None => out.write_string(",null")
  }
  write_number(out, node.children.length())
  write_number(out, node.js_doc.map(docs => docs.length()).unwrap_or(0))
  if node.literal is Some(literal) {
    out.write_string(",[\"literal\"")
    write_string(out, literal.raw_text)
    write_number(out, literal.flags)
    write_bool(out, literal.unterminated)
    write_bool(out, literal.extended_unicode_escape)
    write_bool(out, literal.jsx_whitespace_only)
    out.write_char(']')
  } else {
    out.write_string(",null")
  }
  match node.multi_line {
    Some(multi_line) => write_bool(out, multi_line)
    None => out.write_string(",null")
  }
  if !node.kind.child_field_schema().is_empty() {
    if node.kind.dynamic_child_fields() {
      let fields = StringBuilder()
      for index = 0; index < node.children.length(); index = index + 1 {
        if index > 0 {
          fields.write_char(',')
        }
        fields.write_string(node.child_field(index).unwrap_or(""))
      }
      write_string(out, Some(fields.to_string()))
    } else {
      write_number(out, node.child_field_mask())
    }
  }
  match node.js_doc_details {
    Some(PropertyLike(is_name_first~, is_bracketed~)) => {
      write_bool(out, is_name_first)
      write_bool(out, is_bracketed)
    }
    Some(ObjectType(is_array_type~)) => write_bool(out, is_array_type)
    Some(TypeModifier(postfix~)) => write_bool(out, postfix)
    None => ()
  }
  write_number(out, node.transform_flags)
  if parent_index is Some(index) && index.parent_of(node) is Some(actual) {
    write_bool(
      out,
      parent is Some(expected) && physical_equal(expected, actual),
    )
  } else {
    out.write_string(",null")
  }
  out.write_string("]\n")
}

///|
priv enum Walk {
  Children(@tsparser.Node, Int32)
  Elements(Array[@tsparser.Node], Int32, @tsparser.Node?)
}

///|
fn push_node_contents(stack : Array[Walk], node : @tsparser.Node) -> Unit {
  if node.js_doc is Some(docs) {
    stack.push(Elements(docs, 0, Some(node)))
  }
  if !node.children.is_empty() {
    stack.push(Children(node, 0))
  }
}

///|
fn write_next_node(
  out : StringBuilder,
  stack : Array[Walk],
  parent_index : @tsparser.ParentIndex?,
) -> Bool {
  while stack.pop() is Some(frame) {
    match frame {
      Children(parent, index) if index < parent.children.length() => {
        if index + 1 < parent.children.length() {
          stack.push(Children(parent, index + 1))
        }
        match parent.children[index] {
          Single(node) => {
            write_node_header(out, node, Some(parent), parent_index)
            push_node_contents(stack, node)
          }
          List(list) => {
            out.write_string("[\"list\"")
            write_number(out, list.pos)
            write_number(out, list.end)
            write_bool(out, list.trailing_comma)
            write_number(out, list.nodes.length())
            write_bool(out, list.missing)
            write_number(out, list.transform_flags)
            out.write_string("]\n")
            stack.push(Elements(list.nodes, 0, Some(parent)))
          }
        }
        return true
      }
      Elements(elements, index, parent) if index < elements.length() => {
        if index + 1 < elements.length() {
          stack.push(Elements(elements, index + 1, parent))
        }
        let node = elements[index]
        write_node_header(out, node, parent, parent_index)
        push_node_contents(stack, node)
        return true
      }
      _ => ()
    }
  }
  false
}

///|
fn write_token(out : StringBuilder, token : @tsparser.Token) -> Unit {
  out.write_char('[')
  out.write_string(token.kind.id().to_string())
  write_number(out, token.pos)
  write_number(out, token.start)
  write_number(out, token.end)
  write_bool(out, token.preceding_line_break)
  write_string(out, token.value)
  write_bool(out, token.unterminated)
  write_bool(out, token.unicode_escape)
  write_number(out, token.flags)
  out.write_string("]\n")
}

///|
fn doc_mode(id : Int32) -> @tsparser.JSDocParsingMode {
  match id {
    1 => ParseNone
    2 => ParseForTypeErrors
    3 => ParseForTypeInfo
    _ => ParseAll
  }
}

///|
pub struct ParseStream {
  priv stack : Array[Walk]
  priv diagnostics : Array[@tsparser.Diagnostic]
  priv js_doc_diagnostics : Array[@tsparser.Diagnostic]
  priv metadata : @tsparser.SourceMetadata?
  priv statistics : @tsparser.ParseStatistics?
  priv file_name : String
  priv parent_index : @tsparser.ParentIndex?
  priv reused_nodes : Array[(Int32, Int32)]
}

///|
pub fn open_parse_stream(
  file_name : String,
  text : String,
  script_target : Int32,
  raw_json : Bool,
  js_doc_mode : Int32,
  set_parent_nodes : Bool,
  implied_node_format : Int32,
  external_module_mode : Int32,
) -> ParseStream {
  let parsed = if raw_json {
    @tsparser.parse_json_text(
      file_name,
      text,
      script_target~,
      set_parent_nodes~,
    )
  } else {
    @tsparser.parse_source_file(
      file_name,
      text,
      script_target~,
      js_doc_mode=doc_mode(js_doc_mode),
      set_parent_nodes~,
      implied_node_format?=node_format(implied_node_format),
      set_external_module_indicator?=module_detection(external_module_mode),
    )
  }
  parse_stream(parsed, [])
}

///|
fn node_format(value : Int32) -> Int32? {
  match value {
    1 | 99 => Some(value)
    _ => None
  }
}

///|
fn module_detection(
  mode : Int32,
) -> ((@tsparser.ModuleDetectionInput) -> @tsparser.ExternalModuleIndicator)? {
  match mode {
    1 => Some(_ => @tsparser.ForcedExternalModule)
    2 => Some(_ => @tsparser.NotExternalModule)
    3 =>
      Some(input => {
        input.statements.nodes
        .get(0)
        .map(node => @tsparser.ExternalModuleNode(node))
        .unwrap_or(@tsparser.NotExternalModule)
      })
    4 =>
      Some(input => {
        if input.implied_node_format == Some(99) {
          @tsparser.ForcedExternalModule
        } else {
          input.default_indicator
          .map(node => @tsparser.ExternalModuleNode(node))
          .unwrap_or(@tsparser.NotExternalModule)
        }
      })
    5 =>
      Some(input => {
        if input.statements.nodes.get(0) is Some(statement) &&
          statement.kind == ExpressionStatement &&
          statement.children is [Single(expression)] &&
          expression.kind == CallExpression {
          @tsparser.ForcedExternalModule
        } else {
          @tsparser.NotExternalModule
        }
      })
    _ => None
  }
}

///|
fn parse_stream(
  parsed : @tsparser.ParseResult,
  reused_nodes : Array[(Int32, Int32)],
) -> ParseStream {
  {
    stack: [Elements([parsed.root], 0, None)],
    diagnostics: parsed.diagnostics,
    js_doc_diagnostics: parsed.js_doc_diagnostics,
    metadata: Some(parsed.metadata),
    statistics: Some(parsed.statistics),
    file_name: parsed.file_name,
    parent_index: parsed.parent_index,
    reused_nodes,
  }
}

///|
pub fn open_js_doc_stream(text : String, type_expression : Bool) -> ParseStream {
  let result = if type_expression {
    Some(@tsparser.parse_js_doc_type_expression(text))
  } else {
    @tsparser.parse_isolated_js_doc(text)
  }
  isolated_parse_stream(
    result.map(parsed => parsed.root),
    result.map(parsed => parsed.diagnostics).unwrap_or([]),
    result.bind(parsed => parsed.parent_index),
  )
}

///|
pub fn open_entity_name_stream(
  text : String,
  script_target : Int32,
) -> ParseStream {
  isolated_parse_stream(
    @tsparser.parse_isolated_entity_name(text, script_target~),
    [],
    None,
  )
}

///|
fn isolated_parse_stream(
  root : @tsparser.Node?,
  diagnostics : Array[@tsparser.Diagnostic],
  parent_index : @tsparser.ParentIndex?,
) -> ParseStream {
  {
    stack: match root {
      Some(node) => [Elements([node], 0, None)]
      None => []
    },
    diagnostics,
    js_doc_diagnostics: [],
    metadata: None,
    statistics: None,
    file_name: "",
    parent_index,
    reused_nodes: [],
  }
}

///|
fn syntax_nodes(root : @tsparser.Node) -> Array[@tsparser.Node] {
  let nodes = []
  let pending = [root]
  while pending.pop() is Some(node) {
    nodes.push(node)
    for index = node.children.length() - 1; index >= 0; index = index - 1 {
      match node.children[index] {
        Single(child) => pending.push(child)
        List(list) =>
          for i = list.nodes.length() - 1; i >= 0; i = i - 1 {
            pending.push(list.nodes[i])
          }
      }
    }
  }
  nodes
}

///|
pub fn open_update_stream(
  file_name : String,
  previous_text : String,
  text : String,
  script_target : Int32,
  js_doc_mode : Int32,
  start : Int32,
  length : Int32,
  new_length : Int32,
  set_parent_nodes : Bool,
  implied_node_format : Int32,
  external_module_mode : Int32,
) -> ParseStream {
  let previous = @tsparser.parse_source_file(
    file_name,
    previous_text,
    script_target~,
    js_doc_mode=doc_mode(js_doc_mode),
    set_parent_nodes~,
    implied_node_format?=node_format(implied_node_format),
    set_external_module_indicator?=module_detection(external_module_mode),
  )
  let old_nodes = syntax_nodes(previous.root)
  let parsed = try! @tsparser.update_source_file(previous, text, {
    start,
    length,
    new_length,
  })
  let reused_nodes = []
  for index, node in syntax_nodes(parsed.root) {
    for old_index, old_node in old_nodes {
      if physical_equal(node, old_node) {
        reused_nodes.push((index, old_index))
        break
      }
    }
  }
  parse_stream(parsed, reused_nodes)
}

///|
pub fn reused_node_indices(stream : ParseStream) -> String {
  Json::array(
    stream.reused_nodes.map(pair => Json::array([Json(pair.0), Json(pair.1)])),
  ).stringify()
}

///|
pub fn read_parse_chunk(stream : ParseStream) -> String {
  let out = StringBuilder(capacity=8192)
  for row = 0; row < 256; row = row + 1 {
    if !write_next_node(out, stream.stack, stream.parent_index) {
      break
    }
  }
  out.to_string()
}

///|
pub fn parse_diagnostics(stream : ParseStream) -> String {
  Json::array(stream.diagnostics.map(diagnostic_json)).stringify()
}

///|
fn reference_json(reference : @tsparser.FileReference) -> Json {
  Json::array([
    Json(reference.file_name),
    Json(reference.pos),
    Json(reference.end),
    match reference.resolution_mode {
      Some(mode) => Json(mode)
      None => Json::null()
    },
    Json(reference.preserve),
  ])
}

///|
fn optional_text(value : String?) -> Json {
  match value {
    Some(value) => Json::string(value)
    None => Json::null()
  }
}

///|
pub fn parse_statistics(stream : ParseStream) -> String {
  guard stream.statistics is Some(statistics) else { return "null" }
  let identifiers = []
  for key, value in statistics.identifiers {
    identifiers.push(Json::array([Json(key), Json(value)]))
  }
  Json::array([
    Json(statistics.node_count),
    Json(statistics.identifier_count),
    Json::array(identifiers),
  ]).stringify()
}

///|
pub fn parse_metadata(stream : ParseStream) -> String {
  guard stream.metadata is Some(metadata) else { return "null" }
  Json::array([
    Json(metadata.script_kind.id()),
    Json(metadata.language_version),
    Json(metadata.is_declaration_file),
    match metadata.external_module_indicator {
      Some(node) =>
        Json::array([Json(node.kind.id()), Json(node.pos), Json(node.end)])
      None if metadata.is_external_module => Json(true)
      None => Json::null()
    },
    Json::array(metadata.referenced_files.map(reference_json)),
    Json::array(metadata.type_references.map(reference_json)),
    Json::array(metadata.lib_references.map(reference_json)),
    optional_text(metadata.amd_module_name),
    Json::array(
      metadata.amd_dependencies.map(dependency => {
        Json::array([Json(dependency.path), optional_text(dependency.name)])
      }),
    ),
    match metadata.check_js {
      Some(check) =>
        Json::array([Json(check.enabled), Json(check.pos), Json(check.end)])
      None => Json::null()
    },
    Json::array(
      metadata.comment_directives.map(directive => {
        Json::array([
          Json(directive.pos),
          Json(directive.end),
          Json(directive.is_expect_error),
        ])
      }),
    ),
    Json::array(
      metadata.pragmas.map(pragma => {
        Json::array([
          Json(pragma.name),
          Json(pragma.pos),
          Json(pragma.end),
          Json(pragma.multiline),
          Json::array(
            pragma.arguments.map(arg => {
              Json::array([
                Json(arg.name),
                Json(arg.value),
                match arg.span {
                  Some((pos, end)) => Json::array([Json(pos), Json(end)])
                  None => Json::null()
                },
              ])
            }),
          ),
        ])
      }),
    ),
    match metadata.js_doc_mode {
      Some(mode) => Json(mode.id())
      None => Json::null()
    },
    Json::array(stream.js_doc_diagnostics.map(diagnostic_json)),
    Json(stream.file_name),
    Json(metadata.language_variant.id()),
    Json(metadata.has_no_default_lib),
    match metadata.implied_node_format {
      Some(value) => Json(value)
      None => Json::null()
    },
  ]).stringify()
}

///|
pub struct ScanStream {
  priv scanner : @tsparser.Scanner
  priv mut done : Bool
}

///|
pub fn open_scan_stream(
  file_name : String,
  text : String,
  script_target : Int32,
  js_doc_mode : Int32,
) -> ScanStream {
  let scanner = @tsparser.Scanner::new(
    text,
    @tsparser.script_kind_from_name(file_name),
    script_target~,
    js_doc_mode=doc_mode(js_doc_mode),
  )
  { scanner, done: false, }
}

///|
pub fn read_scan_chunk(stream : ScanStream) -> String {
  if stream.done {
    return ""
  }
  let out = StringBuilder(capacity=8192)
  for row = 0; row < 256; row = row + 1 {
    let token = stream.scanner.next_token()
    write_token(out, token)
    if token.kind == EndOfFileToken {
      stream.done = true
      break
    }
  }
  out.to_string()
}

///|
pub fn scan_diagnostics(stream : ScanStream) -> String {
  Json::array(stream.scanner.diagnostics().map(diagnostic_json)).stringify()
}
