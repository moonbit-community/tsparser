///|
pub(all) struct FileReference {
  file_name : String
  pos : Int32
  end : Int32
  resolution_mode : Int32?
  preserve : Bool
}

///|
pub(all) struct AmdDependency {
  path : String
  name : String?
}

///|
pub(all) struct CheckJsDirective {
  enabled : Bool
  pos : Int32
  end : Int32
}

///|
pub(all) struct CommentDirective {
  pos : Int32
  end : Int32
  is_expect_error : Bool
}

///|
pub(all) struct PragmaArgument {
  name : String
  value : String
  span : (Int32, Int32)?
}

///|
pub(all) struct Pragma {
  name : String
  pos : Int32
  end : Int32
  multiline : Bool
  arguments : Array[PragmaArgument]
}

///|
pub(all) struct SourceMetadata {
  script_kind : ScriptKind
  language_version : Int32
  language_variant : LanguageVariant
  is_declaration_file : Bool
  has_no_default_lib : Bool
  external_module_indicator : Node?
  is_external_module : Bool
  implied_node_format : Int32?
  referenced_files : Array[FileReference]
  type_references : Array[FileReference]
  lib_references : Array[FileReference]
  amd_module_name : String?
  amd_dependencies : Array[AmdDependency]
  check_js : CheckJsDirective?
  comment_directives : Array[CommentDirective]
  js_doc_mode : JSDocParsingMode?
  pragmas : Array[Pragma]
}

///|
priv struct CommentRange {
  pos : Int32
  end : Int32
  multiline : Bool
}

///|
fn Scanner::record_comment(
  self : Scanner,
  from_source_start : Bool,
  start : Int32,
  last_line_start : Int32,
  multiline : Bool,
) -> Unit {
  if !self.parsing {
    return
  }
  if from_source_start &&
    !(self.leading_comments.last() is Some(last) && last.pos >= start) {
    self.leading_comments.push({ pos: start, end: self.offset, multiline, })
  }
  let mut cursor = doc_whitespace(self.text, last_line_start, self.offset)
  if multiline {
    while cursor < self.offset {
      let code = code_unit(self.text, cursor)
      if code != 47 && code != 42 {
        break
      }
      cursor += 1
    }
  } else {
    cursor += if code_unit(self.text, cursor + 2) == 47 { 3 } else { 2 }
  }
  cursor = doc_whitespace(self.text, cursor, self.offset)
  if code_unit(self.text, cursor) != 64 {
    return
  }
  let name_at = cursor + 1
  let matches = (spelling : String) => {
    pragma_match(self.text, spelling, name_at, self.offset)
  }
  let is_expect_error = matches("ts-expect-error")
  if is_expect_error || matches("ts-ignore") {
    self.comment_directives[last_line_start] = {
      pos: last_line_start,
      end: self.offset,
      is_expect_error,
    }
  }
}

///|
fn is_declaration_file_name(name : String) -> Bool {
  let trimmed = if name.has_suffix("/") {
    name.unsafe_view(start=0, end=name.length() - 1)
  } else {
    name.to_string_view()
  }
  if trimmed.has_suffix(".d.ts") ||
    trimmed.has_suffix(".d.mts") ||
    trimmed.has_suffix(".d.cts") {
    return true
  }
  if name.length() <= 3 || !name.has_suffix(".ts") {
    return false
  }
  let basename_start = (name.rev_find_code_unit(47).unwrap_or(-1) + 1).max(
    path_root_length(name),
  )
  name.unsafe_view(start=basename_start, end=name.length()).contains(".d.")
}

///|
fn script_kind_id(kind : ScriptKind) -> Int32 {
  match kind {
    JS => 1
    JSX => 2
    TS => 3
    TSX => 4
    JSON => 6
  }
}

///|
pub fn ScriptKind::id(self : ScriptKind) -> Int32 {
  script_kind_id(self)
}

///|
fn pragma_match(
  text : String,
  spelling : String,
  pos : Int32,
  limit : Int32,
) -> Bool {
  pos + spelling.length() <= limit &&
  text.unsafe_range_equal(
    start=pos,
    spelling,
    other_start=0,
    len=spelling.length(),
  )
}

///|
fn pragma_word_end(
  text : String,
  from : Int32,
  limit : Int32,
  stop_at_colon : Bool,
) -> Int32 {
  let mut cursor = from
  while cursor < limit {
    let code = code_unit(text, cursor)
    if is_white_space(code) ||
      is_line_break(code) ||
      (stop_at_colon && code == 58) {
      break
    }
    cursor += 1
  }
  cursor
}

///|
fn pragma_arg(
  text : String,
  name : String,
  range : CommentRange,
  capture : Bool,
) -> PragmaArgument? {
  for pos = range.pos + 1; pos < range.end; pos = pos + 1 {
    let previous = code_unit(text, pos - 1)
    if !(is_white_space(previous) || is_line_break(previous)) ||
      pos + name.length() > range.end ||
      slice_text(text, pos, pos + name.length()).to_lower() != name {
      continue
    }
    let equals = doc_whitespace(text, pos + name.length(), range.end)
    if code_unit(text, equals) != 61 {
      continue
    }
    let quote_pos = doc_whitespace(text, equals + 1, range.end)
    let quote = code_unit(text, quote_pos)
    if quote != 34 && quote != 39 {
      continue
    }
    let start = quote_pos + 1
    let mut end = start
    while end < range.end && code_unit(text, end) != quote {
      end += 1
    }
    if end < range.end {
      let value = slice_text(text, start, end)
      return Some({
        name,
        value,
        span: if capture {
          Some((start, end))
        } else {
          None
        },
      })
    }
  }
  None
}

///|
fn xml_pragma(text : String, range : CommentRange, name : String) -> Pragma? {
  let comment = slice_text(text, range.pos, range.end)
  // Attribute names are case-insensitive; keep original offsets for their values.
  let local_range : CommentRange = { ..range, pos: 0, end: comment.length(), }
  let args = []
  for
    argument in (match name {
      "reference" =>
        [
          "types", "lib", "path", "no-default-lib", "resolution-mode", "preserve",
        ]
      "amd-dependency" => ["path", "name"]
      "amd-module" => ["name"]
      _ => return None
    }) {
    let capture = name == "reference" &&
      (argument == "types" || argument == "lib" || argument == "path")
    let result = pragma_arg(comment, argument, local_range, capture)
    if result is Some(value) {
      args.push({
        ..value,
        span: value.span.map(span => (span.0 + range.pos, span.1 + range.pos)),
      })
    } else if (name == "amd-dependency" && argument == "path") ||
      name == "amd-module" {
      return None
    }
  }
  Some({
    name,
    pos: range.pos,
    end: range.end,
    multiline: false,
    arguments: args,
  })
}

///|
fn comment_pragmas(
  text : String,
  range : CommentRange,
  output : Array[Pragma],
) -> Unit {
  if !range.multiline {
    let triple = code_unit(text, range.pos + 2) == 47
    let start = doc_whitespace(
      text,
      range.pos + (if triple { 3 } else { 2 }),
      range.end,
    )
    if triple && code_unit(text, start) == 60 {
      let end = pragma_word_end(text, start + 1, range.end, false)
      if end < range.end && slice_text(text, end, range.end).contains("/>") {
        let name = slice_text(text, start + 1, end).to_lower()
        if xml_pragma(text, range, name) is Some(pragma) {
          output.push(pragma)
        }
        return
      }
    }
    if code_unit(text, start) == 64 {
      let end = pragma_word_end(text, start + 1, range.end, true)
      let name = slice_text(text, start + 1, end).to_lower()
      if name == "ts-check" || name == "ts-nocheck" {
        output.push({
          name,
          pos: range.pos,
          end: range.end,
          multiline: false,
          arguments: [],
        })
      }
    }
    return
  }
  let mut pos = range.pos + 2
  while pos < range.end {
    if code_unit(text, pos) != 64 {
      pos += 1
      continue
    }
    let name_end = pragma_word_end(text, pos + 1, range.end, false)
    let name = slice_text(text, pos + 1, name_end).to_lower()
    if name == "jsx" ||
      name == "jsxfrag" ||
      name == "jsximportsource" ||
      name == "jsxruntime" {
      let start = doc_whitespace(text, name_end, range.end)
      let end = pragma_word_end(text, start, range.end, false)
      let arguments = if start == range.end {
        []
      } else {
        [{ name: "factory", value: slice_text(text, start, end), span: None, }]
      }
      output.push({
        name,
        pos: range.pos,
        end: range.end,
        multiline: true,
        arguments,
      })
      pos = end
    } else {
      pos = name_end.max(pos + 1)
    }
  }
}

///|
fn Pragma::arg(self : Pragma, name : String) -> PragmaArgument? {
  self.arguments.iter().find_first(arg => arg.name == name)
}

///|
fn Parser::source_metadata(
  self : Parser,
  is_declaration_file : Bool,
  indicator : ExternalModuleIndicator,
  implied_node_format : Int32?,
) -> SourceMetadata {
  let source = self.scanner.text
  let text_mode = self.script_kind != JSON
  let pragmas = []
  if text_mode {
    for range in self.scanner.leading_comments {
      comment_pragmas(source, range, pragmas)
    }
  }
  let referenced_files = []
  let type_references = []
  let lib_references = []
  let amd_dependencies = []
  let mut amd_module_name : String? = None
  let mut check_js = None
  for pragma in pragmas {
    match pragma.name {
      "reference" if pragma.arg("no-default-lib").map(arg => arg.value) !=
        Some("true") => {
        let preserve = pragma.arg("preserve").map(arg => arg.value) ==
          Some("true")
        let file = pragma.arguments
          .iter()
          .find_first(arg => arg.span is Some(_))
        if file is Some(arg) && arg.span is Some((pos, end)) {
          let resolution_mode = if arg.name == "types" {
            match pragma.arg("resolution-mode").map(arg => arg.value) {
              Some("import") => Some(99)
              Some("require") => Some(1)
              None | Some("") => None
              Some(_) => {
                self.scanner.report(1453, pos, end - pos, deduplicate=false)
                None
              }
            }
          } else {
            None
          }
          let reference : FileReference = {
            file_name: arg.value,
            pos,
            end,
            resolution_mode,
            preserve,
          }
          match arg.name {
            "types" => type_references.push(reference)
            "lib" => lib_references.push(reference)
            _ => referenced_files.push(reference)
          }
        } else {
          self.scanner.report(
            1084,
            pragma.pos,
            pragma.end - pragma.pos,
            deduplicate=false,
          )
        }
      }
      "amd-dependency" =>
        amd_dependencies.push({
          path: pragma.arg("path").unwrap().value,
          name: pragma.arg("name").map(arg => arg.value),
        })
      "amd-module" => {
        if amd_module_name is Some(name) && !name.is_empty() {
          self.scanner.report(
            2458,
            pragma.pos,
            pragma.end - pragma.pos,
            deduplicate=false,
          )
        }
        amd_module_name = pragma.arg("name").map(arg => arg.value)
      }
      "ts-check" | "ts-nocheck" =>
        check_js = Some({
          enabled: pragma.name == "ts-check",
          pos: pragma.pos,
          end: pragma.end,
        })
      _ => ()
    }
  }
  let comment_directives = if text_mode {
    self.scanner.comment_directives.values().collect()
  } else {
    []
  }
  comment_directives.sort_by((a, b) => a.pos.compare(b.pos))
  {
    script_kind: self.script_kind,
    language_version: if text_mode {
      self.scanner.script_target
    } else {
      2
    },
    language_variant: self.script_kind.language_variant(),
    is_declaration_file,
    has_no_default_lib: false,
    external_module_indicator: match indicator {
      ExternalModuleNode(node) => Some(node)
      _ => None
    },
    is_external_module: !(indicator is NotExternalModule),
    implied_node_format,
    referenced_files,
    type_references,
    lib_references,
    amd_module_name,
    amd_dependencies,
    check_js,
    comment_directives,
    pragmas,
    js_doc_mode: if text_mode {
      Some(self.scanner.js_doc_mode)
    } else {
      None
    },
  }
}
