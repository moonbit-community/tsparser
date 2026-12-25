///|
/// TypeScript diagnostics use UTF-16 code unit offsets, including positions in
/// files containing supplementary Unicode characters.
pub(all) struct Diagnostic {
  code : Int32
  start : Int32
  length : Int32
  arguments : Array[String]
  related : Array[Diagnostic]?
}

///|
pub(all) struct Token {
  kind : SyntaxKind
  pos : Int32
  start : Int32
  end : Int32
  preceding_line_break : Bool
  value : String?
  unterminated : Bool
  unicode_escape : Bool
  extended_unicode_escape : Bool
  invalid_escape : Bool
  flags : Int32
}

///|
#derive(Eq)
pub(all) enum ScriptKind {
  TS
  TSX
  JS
  JSX
  JSON
}

///|
#derive(Eq)
pub(all) enum LanguageVariant {
  Standard
  JSX
}

///|
pub fn LanguageVariant::id(self : LanguageVariant) -> Int32 {
  match self {
    Standard => 0
    JSX => 1
  }
}

///|
pub fn ScriptKind::language_variant(self : ScriptKind) -> LanguageVariant {
  match self {
    TS => Standard
    TSX | JS | JSX | JSON => JSX
  }
}

///|
#derive(Eq)
pub(all) enum JSDocParsingMode {
  ParseAll
  ParseNone
  ParseForTypeErrors
  ParseForTypeInfo
}

///|
pub fn JSDocParsingMode::id(self : JSDocParsingMode) -> Int32 {
  match self {
    ParseAll => 0
    ParseNone => 1
    ParseForTypeErrors => 2
    ParseForTypeInfo => 3
  }
}

///|
pub fn script_kind_from_name(file_name : String) -> ScriptKind {
  let name = file_name.to_lower()
  if name.has_suffix(".tsx") {
    TSX
  } else if name.has_suffix(".jsx") {
    JSX
  } else if name.has_suffix(".js") ||
    name.has_suffix(".mjs") ||
    name.has_suffix(".cjs") {
    JS
  } else if name.has_suffix(".json") {
    JSON
  } else {
    TS
  }
}

///|
fn code_unit(text : String, index : Int32) -> Int32 {
  match text.get(index) {
    Some(unit) => unit.to_int()
    None => -1
  }
}

///|
fn code_point(text : String, index : Int32) -> Int32 {
  let high = code_unit(text, index)
  if high >= 0xD800 && high <= 0xDBFF {
    let low = code_unit(text, index + 1)
    if low >= 0xDC00 && low <= 0xDFFF {
      return 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00)
    }
  }
  high
}

///|
fn code_point_width(code : Int32) -> Int32 {
  if code > 0xFFFF {
    2
  } else {
    1
  }
}

///|
fn slice_text(text : String, start : Int32, end : Int32) -> String {
  text.unsafe_substring(start~, end~)
}

///|
fn is_line_break(code : Int32) -> Bool {
  code == 10 || code == 13 || code == 0x2028 || code == 0x2029
}

///|
fn is_white_space(code : Int32) -> Bool {
  match code {
    9
    | 11
    | 12
    | 32
    | 0x85
    | 0xA0
    | 0x1680
    | 0x202F
    | 0x205F
    | 0x3000
    | 0xFEFF => true
    _ => code >= 0x2000 && code <= 0x200B
  }
}

///|
fn is_digit(code : Int32) -> Bool {
  code >= 48 && code <= 57
}

///|
fn digit_value(code : Int32) -> Int32 {
  if is_digit(code) {
    code - 48
  } else if code >= 65 && code <= 70 {
    code - 55
  } else if code >= 97 && code <= 102 {
    code - 87
  } else {
    -1
  }
}

///|
fn in_identifier_ranges(ranges : FixedArray[Int32], code : Int32) -> Bool {
  let mut low = 0
  let mut high = ranges.length() / 2
  while low < high {
    let middle = (low + high) / 2
    if code < ranges[2 * middle] {
      high = middle
    } else if code > ranges[2 * middle + 1] {
      low = middle + 1
    } else {
      return true
    }
  }
  false
}

///|
fn is_identifier_start(code : Int32) -> Bool {
  if code < 128 {
    code == 36 ||
    code == 95 ||
    (code >= 65 && code <= 90) ||
    (code >= 97 && code <= 122)
  } else {
    in_identifier_ranges(identifier_start_ranges, code)
  }
}

///|
fn is_identifier_part(code : Int32) -> Bool {
  if code < 128 {
    is_identifier_start(code) || is_digit(code)
  } else {
    code == 0x200C ||
    code == 0x200D ||
    in_identifier_ranges(identifier_part_ranges, code)
  }
}
