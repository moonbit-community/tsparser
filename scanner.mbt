///|
const TokenPrecedingJSDocAsterisk : Int32 = 32768

///|
pub struct Scanner {
  priv text : String
  priv jsx : Bool
  priv script_target : Int32
  priv js_doc_mode : JSDocParsingMode
  priv typed_script : Bool
  priv mut offset : Int32
  priv mut preceding_line_break : Bool
  priv mut unterminated : Bool
  priv mut unicode_escape : Bool
  priv mut extended_unicode_escape : Bool
  priv mut invalid_escape : Bool
  priv mut token_flags : Int32
  priv mut skip_doc_asterisks : Bool
  priv diagnostics : Array[Diagnostic]
  priv mut parsing : Bool
  priv mut error_epoch : Int32
  priv doc_ranges : Map[Int32, Array[(Int32, Int32, Bool)]]
  priv doc_eligible : Map[Int32, Bool]
  priv leading_comments : Array[CommentRange]
  priv comment_directives : Map[Int32, CommentDirective]
}

///|
pub fn Scanner::new(
  text : String,
  script_kind : ScriptKind,
  script_target~ : Int32 = 99,
  js_doc_mode~ : JSDocParsingMode = ParseAll,
) -> Scanner {
  {
    text,
    script_target,
    js_doc_mode,
    typed_script: script_kind == TS || script_kind == TSX,
    jsx: script_kind.language_variant() is JSX,
    offset: 0,
    preceding_line_break: false,
    unterminated: false,
    unicode_escape: false,
    extended_unicode_escape: false,
    invalid_escape: false,
    token_flags: 0,
    skip_doc_asterisks: false,
    diagnostics: [],
    parsing: false,
    error_epoch: 0,
    doc_ranges: {},
    doc_eligible: {},
    leading_comments: [],
    comment_directives: {},
  }
}

///|
fn Scanner::identifier_start(self : Scanner, code : Int32) -> Bool {
  if code < 128 || self.script_target >= 2 {
    is_identifier_start(code)
  } else {
    in_identifier_ranges(identifier_start_es5_ranges, code)
  }
}

///|
fn Scanner::identifier_part(self : Scanner, code : Int32) -> Bool {
  if code < 128 || self.script_target >= 2 {
    is_identifier_part(code)
  } else {
    code == 0x200C ||
    code == 0x200D ||
    in_identifier_ranges(identifier_part_es5_ranges, code)
  }
}

///|
fn Scanner::unit(self : Scanner, relative : Int32) -> Int32 {
  code_unit(self.text, self.offset + relative)
}

///|
fn Scanner::point(self : Scanner) -> Int32 {
  code_point(self.text, self.offset)
}

///|
fn Scanner::report(
  self : Scanner,
  code : Int32,
  start : Int32,
  length : Int32,
  arguments~ : Array[String] = [],
  related? : Array[Diagnostic],
  deduplicate~ : Bool = self.parsing,
) -> Unit {
  self.error_epoch += 1
  if deduplicate && self.diagnostics.last() is Some(last) && last.start == start {
    return
  }
  self.diagnostics.push({ code, start, length, arguments, related, })
}

///|
fn Scanner::token(
  self : Scanner,
  kind : SyntaxKind,
  pos : Int32,
  start : Int32,
  value? : String,
) -> Token {
  {
    kind,
    pos,
    start,
    end: self.offset,
    preceding_line_break: self.preceding_line_break,
    unterminated: self.unterminated,
    unicode_escape: self.unicode_escape,
    extended_unicode_escape: self.extended_unicode_escape,
    invalid_escape: self.invalid_escape,
    flags: self.token_flags |
    (if self.preceding_line_break { 1 } else { 0 }) |
    (if self.unterminated { 4 } else { 0 }) |
    (if self.extended_unicode_escape { 8 } else { 0 }) |
    (if self.invalid_escape { 2048 } else { 0 }),
    value,
  }
}

///|
fn Scanner::starts_with(self : Scanner, spelling : String) -> Bool {
  self.offset + spelling.length() <= self.text.length() &&
  self.text.unsafe_range_equal(
    start=self.offset,
    spelling,
    other_start=0,
    len=spelling.length(),
  )
}

///|
fn Scanner::is_conflict_marker(self : Scanner) -> Bool {
  let ch = self.unit(0)
  if (ch != 60 && ch != 62 && ch != 61 && ch != 124) ||
    (self.offset > 0 && !is_line_break(self.unit(-1))) ||
    self.unit(7) == -1 {
    return false
  }
  for index = 1; index < 7; index = index + 1 {
    if self.unit(index) != ch {
      return false
    }
  }
  ch == 61 || self.unit(7) == 32
}

///|
fn Scanner::skip_line(self : Scanner) -> Unit {
  while self.offset < self.text.length() && !is_line_break(self.unit(0)) {
    self.offset += 1
  }
}

///|
fn Scanner::skip_conflict_marker(self : Scanner) -> Unit {
  let ch = self.unit(0)
  self.report(1185, self.offset, 7)
  if ch == 60 || ch == 62 {
    self.skip_line()
  } else {
    self.offset += 7
    while self.offset < self.text.length() {
      let current = self.unit(0)
      if current != ch &&
        (current == 61 || current == 62) &&
        self.is_conflict_marker() {
        break
      }
      self.offset += 1
    }
  }
}

///|
fn Scanner::should_parse_js_doc(self : Scanner, full_start : Int32) -> Bool {
  match self.js_doc_mode {
    ParseAll => true
    ParseNone => false
    ParseForTypeInfo => !self.typed_script
    ParseForTypeErrors =>
      if !self.typed_script {
        true
      } else {
        let comment = slice_text(self.text, full_start, self.offset).to_lower()
        comment.contains("@see") || comment.contains("@link")
      }
  }
}

///|
fn Scanner::skip_trivia(self : Scanner) -> Unit {
  let full_start = self.offset
  let mut leading_comment = full_start == 0
  while self.offset < self.text.length() {
    let ch = self.unit(0)
    if is_white_space(ch) {
      self.offset += 1
    } else if is_line_break(ch) {
      if ch == 10 || ch == 13 {
        leading_comment = true
      }
      self.offset += 1
      self.preceding_line_break = true
    } else if ch == 42 &&
      self.skip_doc_asterisks &&
      self.preceding_line_break &&
      (self.token_flags & TokenPrecedingJSDocAsterisk) == 0 &&
      self.unit(1) != 42 &&
      self.unit(1) != 61 {
      self.offset += 1
      self.token_flags = self.token_flags | TokenPrecedingJSDocAsterisk
    } else if ch == 47 && self.unit(1) == 47 {
      let start = self.offset
      self.skip_line()
      self.record_comment(full_start == 0, start, start, false)
    } else if self.offset == 0 && ch == 35 && self.unit(1) == 33 {
      self.skip_line()
    } else if ch == 47 && self.unit(1) == 42 {
      let start = self.offset
      let mut last_line_start = start
      let js_doc = self.unit(2) == 42 && self.unit(3) != 47
      self.offset += 2
      while self.offset < self.text.length() && !self.starts_with("*/") {
        if is_line_break(self.unit(0)) {
          last_line_start = self.offset + 1
          self.preceding_line_break = true
        }
        self.offset += 1
      }
      if self.offset < self.text.length() {
        self.offset += 2
      } else {
        self.report(1010, self.offset, 0)
      }
      if js_doc && self.parsing {
        let docs = match self.doc_ranges.get(full_start) {
          Some(docs) => docs
          None => {
            let docs = []
            self.doc_ranges[full_start] = docs
            docs
          }
        }
        if !(docs.last() is Some((old, _, _)) && old >= start) {
          docs.push((start, self.offset, leading_comment))
        }
      }
      if js_doc && self.should_parse_js_doc(full_start) {
        self.token_flags = self.token_flags | 2
        if self.parsing {
          self.doc_eligible[full_start] = true
        }
      }
      self.record_comment(full_start == 0, start, last_line_start, true)
    } else if self.is_conflict_marker() {
      self.skip_conflict_marker()
    } else {
      break
    }
  }
}

///|
/// Read an identifier Unicode escape without modifying the scan position.
fn Scanner::identifier_escape(self : Scanner) -> (Int32, Int32)? {
  if self.unit(0) != 92 || self.unit(1) != 117 {
    return None
  }
  let braces = self.unit(2) == 123
  let first = if braces { 3 } else { 2 }
  let mut cursor = first
  let mut value = 0
  while braces || cursor < 6 {
    let digit = digit_value(self.unit(cursor))
    if digit < 0 {
      break
    }
    value = (value << 4) + digit
    if value > 0x10FFFF {
      return None
    }
    cursor += 1
  }
  if braces {
    if cursor == first || self.unit(cursor) != 125 {
      return None
    }
    Some((value, cursor + 1))
  } else if cursor == 6 {
    Some((value, cursor))
  } else {
    None
  }
}

///|
fn Scanner::scan_identifier(
  self : Scanner,
  private_name : Bool,
  initial~ : Bool = true,
) -> String {
  let start = self.offset
  if private_name {
    self.offset += 1
  }
  let mut segment = start
  let mut first = initial
  let mut escaped : StringBuilder? = None
  while self.offset < self.text.length() {
    let code = self.point()
    if (if first {
        self.identifier_start(code)
      } else {
        self.identifier_part(code)
      }) {
      self.offset += code_point_width(code)
    } else if code == 92 {
      match self.identifier_escape() {
        Some((value, width)) if (if first {
            self.identifier_start(value)
          } else {
            self.identifier_part(value)
          }) => {
          let builder = escaped.unwrap_or_else(() => StringBuilder())
          builder.write_substring(self.text, segment, self.offset - segment)
          builder.write_char(value.unsafe_to_char())
          escaped = Some(builder)
          if self.unit(2) == 123 {
            self.extended_unicode_escape = true
          } else {
            self.token_flags = self.token_flags | 1024
          }
          self.offset += width
          segment = self.offset
          self.unicode_escape = true
        }
        _ => break
      }
    } else {
      break
    }
    first = false
  }
  match escaped {
    Some(builder) => {
      builder.write_substring(self.text, segment, self.offset - segment)
      builder.to_string()
    }
    None => slice_text(self.text, start, self.offset)
  }
}

///|
fn Scanner::scan_escape(
  self : Scanner,
  builder : StringBuilder,
  report_errors : Bool,
) -> Unit {
  let start = self.offset
  self.offset += 1
  let code = self.unit(0)
  if code == -1 {
    self.report(1126, self.offset, 0)
    return
  }
  self.offset += 1
  match code {
    98 => builder.write_char('\b')
    102 => builder.write_char('\u{000C}')
    110 => builder.write_char('\n')
    114 => builder.write_char('\r')
    116 => builder.write_char('\t')
    118 => builder.write_char('\u{000B}')
    13 => if self.unit(0) == 10 { self.offset += 1 }
    10 | 0x2028 | 0x2029 => ()
    117 if self.unit(0) == 123 => {
      self.offset += 1
      let digits_start = self.offset
      let mut value = 0
      while digit_value(self.unit(0)) >= 0 {
        if value <= 0x10FFFF {
          value = (value << 4) + digit_value(self.unit(0))
        }
        self.offset += 1
      }
      let mut invalid = self.offset == digits_start || value > 0x10FFFF
      if report_errors {
        if self.offset == digits_start {
          self.report(1125, self.offset, 0)
        } else if value > 0x10FFFF {
          self.report(1198, digits_start, self.offset - digits_start)
        }
      }
      match self.unit(0) {
        125 => self.offset += 1
        code => {
          invalid = true
          if report_errors {
            self.report(if code == -1 { 1126 } else { 1199 }, self.offset, 0)
          }
        }
      }
      if invalid {
        self.invalid_escape = true
        builder.write_substring(self.text, start, self.offset - start)
      } else {
        self.unicode_escape = true
        self.extended_unicode_escape = true
        builder.write_char(value.unsafe_to_char())
      }
    }
    120 | 117 => {
      let width = if code == 120 { 2 } else { 4 }
      let mut value = 0
      let limit = self.offset + width
      while self.offset < limit && digit_value(self.unit(0)) >= 0 {
        value = (value << 4) + digit_value(self.unit(0))
        self.offset += 1
      }
      if self.offset == limit {
        if code == 117 {
          self.unicode_escape = true
          self.token_flags = self.token_flags | 1024
        } else {
          self.token_flags = self.token_flags | 4096
        }
        builder.write_char(value.unsafe_to_char())
      } else {
        self.invalid_escape = true
        if report_errors {
          self.report(1125, self.offset, 0)
        }
        builder.write_substring(self.text, start, self.offset - start)
      }
    }
    48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 => {
      let mut value = code - 48
      if code != 48 || is_digit(self.unit(0)) {
        let limit = if code <= 51 { start + 4 } else { start + 3 }
        while self.offset < limit && self.unit(0) >= 48 && self.unit(0) <= 55 {
          value = value * 8 + self.unit(0) - 48
          self.offset += 1
        }
        self.invalid_escape = true
        if report_errors {
          let hex = value.to_string(radix=16).pad_start(2, '0')
          self.report(1487, start, self.offset - start, arguments=["\\x" + hex])
        } else {
          builder.write_substring(self.text, start, self.offset - start)
          return
        }
      }
      builder.write_char(value.unsafe_to_char())
    }
    56 | 57 => {
      self.invalid_escape = true
      let escaped = slice_text(self.text, start, self.offset)
      if report_errors {
        self.report(1488, start, 2, arguments=[escaped])
        builder.write_substring(self.text, start + 1, self.offset - start - 1)
      } else {
        builder.write_string(escaped)
      }
    }
    _ => {
      // Preserve original UTF-16 here, including an escaped surrogate pair.
      self.offset = start +
        1 +
        code_point_width(code_point(self.text, start + 1))
      builder.write_substring(self.text, start + 1, self.offset - start - 1)
    }
  }
}

///|
fn Scanner::scan_string(self : Scanner, jsx_attribute : Bool) -> String {
  let quote = self.unit(0)
  self.offset += 1
  let mut segment = self.offset
  let mut escaped : StringBuilder? = None
  while true {
    let ch = self.unit(0)
    if ch == quote || ch == -1 || (!jsx_attribute && (ch == 10 || ch == 13)) {
      let value = match escaped {
        Some(builder) => {
          builder.write_substring(self.text, segment, self.offset - segment)
          builder.to_string()
        }
        None => slice_text(self.text, segment, self.offset)
      }
      if ch == quote {
        self.offset += 1
      } else {
        self.unterminated = true
        self.report(1002, self.offset, 0)
      }
      return value
    }
    if ch == 92 && !jsx_attribute {
      let builder = escaped.unwrap_or_else(() => StringBuilder())
      builder.write_substring(self.text, segment, self.offset - segment)
      self.scan_escape(builder, true)
      segment = self.offset
      escaped = Some(builder)
    } else {
      self.offset += 1
    }
  }
  abort("string scanner must reach a delimiter or EOF")
}

///|
fn Scanner::scan_template(
  self : Scanner,
  pos : Int32,
  start : Int32,
  tagged : Bool,
) -> Token {
  let initial = self.unit(0) == 96
  self.offset += 1
  let mut segment = self.offset
  let builder = StringBuilder()
  while true {
    let ch = self.unit(0)
    if ch == -1 || ch == 96 || (ch == 36 && self.unit(1) == 123) {
      builder.write_substring(self.text, segment, self.offset - segment)
      let kind = if ch == 36 {
        self.offset += 2
        if initial {
          TemplateHead
        } else {
          TemplateMiddle
        }
      } else {
        if ch == 96 {
          self.offset += 1
        } else {
          self.unterminated = true
          self.report(1160, self.offset, 0)
        }
        if initial {
          NoSubstitutionTemplateLiteral
        } else {
          TemplateTail
        }
      }
      return self.token(kind, pos, start, value=builder.to_string())
    }
    if ch == 92 || ch == 13 {
      builder.write_substring(self.text, segment, self.offset - segment)
      if ch == 92 {
        self.scan_escape(builder, !tagged)
      } else {
        self.offset += 1
        if self.unit(0) == 10 {
          self.offset += 1
        }
        builder.write_char('\n')
      }
      segment = self.offset
    } else {
      self.offset += 1
    }
  }
  abort("template scanner must reach a delimiter or EOF")
}

///|
fn Scanner::scan_digits(self : Scanner, radix : Int32) -> String {
  let builder = StringBuilder()
  let mut previous_digit = false
  let mut previous_separator = false
  let mut trailing_separator = -1
  while true {
    let code = self.unit(0)
    let digit = digit_value(code)
    if digit >= 0 && digit < radix {
      builder.write_char(code.unsafe_to_char())
      previous_digit = true
      previous_separator = false
      trailing_separator = -1
    } else if code == 95 {
      self.token_flags = self.token_flags | 512
      if previous_digit {
        previous_separator = true
      } else {
        self.report(
          if previous_separator {
            6189
          } else {
            6188
          },
          self.offset,
          1,
        )
        if radix == 10 {
          self.token_flags = self.token_flags | 16384
        }
      }
      previous_digit = false
      trailing_separator = self.offset
    } else {
      break
    }
    self.offset += 1
  }
  if trailing_separator >= 0 {
    self.report(6188, trailing_separator, 1)
    if radix == 10 {
      self.token_flags = self.token_flags | 16384
    }
  }
  builder.to_string()
}

///|
fn numeric_value(spelling : String) -> String {
  // Double formatting in core uses the ECMAScript shortest representation.
  if spelling.length() <= 15 &&
    !spelling.has_prefix("0") &&
    spelling.code_units().iter().all(unit => is_digit(unit.to_int())) {
    return spelling
  }
  @string.parse_double(spelling).to_string() catch {
    _ => {
      let mut mantissa_nonzero = false
      for index = 0; index < spelling.length(); index = index + 1 {
        let code = code_unit(spelling, index)
        if code == 69 || code == 101 {
          if code_unit(spelling, index + 1) == 45 {
            return "0"
          }
          break
        }
        mantissa_nonzero = mantissa_nonzero || (code >= 49 && code <= 57)
      }
      if mantissa_nonzero {
        "Infinity"
      } else {
        "0"
      }
    }
  }
}

///|
fn Scanner::scan_number(self : Scanner, pos : Int32, start : Int32) -> Token {
  let radix = if self.unit(0) == 48 && self.unit(2) != -1 {
    match self.unit(1) {
      120 | 88 => 16
      111 | 79 => 8
      98 | 66 => 2
      _ => 10
    }
  } else {
    10
  }
  if radix != 10 {
    self.token_flags = self.token_flags |
      (match radix {
        16 => 64
        2 => 128
        _ => 256
      })
    self.offset += 2
    let digits = self.scan_digits(radix).to_lower()
    let digits = if digits.is_empty() {
      self.report(
        match radix {
          16 => 1125
          8 => 1178
          _ => 1177
        },
        self.offset,
        0,
      )
      "0"
    } else {
      digits
    }
    let exact = try! @string.parse_bigint(digits, radix~)
    if self.unit(0) == 110 {
      self.offset += 1
      let value = if radix == 16 { "0x" + digits } else { exact.to_string() }
      return self.token(BigIntLiteral, pos, start, value=value + "n")
    }
    return self.token(
      NumericLiteral,
      pos,
      start,
      value=exact.to_double().to_string(),
    )
  }

  let mut leading_zero = false
  let integer = if self.unit(0) == 48 && self.unit(1) == 95 {
    self.token_flags = self.token_flags | 16384
    self.report(6188, self.offset + 1, 1)
    self.scan_digits(10)
  } else if self.unit(0) == 48 && is_digit(self.unit(1)) {
    self.offset += 1
    let mut octal = true
    while is_digit(self.unit(0)) {
      octal = octal && self.unit(0) <= 55
      self.offset += 1
    }
    let digits = slice_text(self.text, start, self.offset)
    if octal {
      self.token_flags = self.token_flags | 32
      let value = try! @string.parse_bigint(digits, radix=8)
      let minus = pos > 0 && code_unit(self.text, pos - 1) == 45
      let diagnostic_start = if minus { start - 1 } else { start }
      let suggestion = (if minus { "-0o" } else { "0o" }) +
        value.to_string(radix=8)
      self.report(1121, diagnostic_start, self.offset - diagnostic_start, arguments=[
        suggestion,
      ])
      return self.token(
        NumericLiteral,
        pos,
        start,
        value=value.to_double().to_string(),
      )
    }
    self.token_flags = self.token_flags | 8192
    leading_zero = true
    digits
  } else {
    self.scan_digits(10)
  }

  let mut value = integer
  let decimal = self.unit(0) == 46
  if decimal {
    self.offset += 1
    value = value + "." + self.scan_digits(10)
  }
  let mut number_end = self.offset
  let scientific = self.unit(0) == 101 || self.unit(0) == 69
  if scientific {
    self.token_flags = self.token_flags | 16
    let exponent = self.offset
    self.offset += 1
    if self.unit(0) == 43 || self.unit(0) == 45 {
      self.offset += 1
    }
    let exponent_digits = self.offset
    let digits = self.scan_digits(10)
    if digits.is_empty() {
      self.report(1124, self.offset, 0)
    } else {
      value = value + slice_text(self.text, exponent, exponent_digits) + digits
      number_end = self.offset
    }
  }
  if leading_zero {
    self.report(1489, start, number_end - start)
    return self.token(NumericLiteral, pos, start, value=numeric_value(value))
  }
  let bigint = !decimal && !scientific && self.unit(0) == 110
  if bigint {
    self.offset += 1
  }
  if self.identifier_start(self.point()) {
    let name_start = self.offset
    while self.identifier_part(self.point()) {
      self.offset += code_point_width(self.point())
    }
    if (decimal || scientific) &&
      self.offset == name_start + 1 &&
      code_unit(self.text, name_start) == 110 {
      self.report(
        if scientific && !decimal {
          1352
        } else {
          1353
        },
        start,
        self.offset - start,
      )
    } else {
      self.report(1351, name_start, self.offset - name_start)
      self.offset = name_start
    }
  }
  if bigint {
    self.token(BigIntLiteral, pos, start, value=value + "n")
  } else {
    self.token(NumericLiteral, pos, start, value=numeric_value(value))
  }
}

///|
fn Scanner::punctuation(self : Scanner, c : Int32) -> (SyntaxKind, Int32) {
  let second = self.unit(1)
  let third = self.unit(2)
  match (c, second, third) {
    (123, _, _) => (OpenBraceToken, 1)
    (125, _, _) => (CloseBraceToken, 1)
    (40, _, _) => (OpenParenToken, 1)
    (41, _, _) => (CloseParenToken, 1)
    (91, _, _) => (OpenBracketToken, 1)
    (93, _, _) => (CloseBracketToken, 1)
    (46, 46, 46) => (DotDotDotToken, 3)
    (46, _, _) => (DotToken, 1)
    (59, _, _) => (SemicolonToken, 1)
    (44, _, _) => (CommaToken, 1)
    (63, 46, _) if !is_digit(third) => (QuestionDotToken, 2)
    (60, 60, 61) => (LessThanLessThanEqualsToken, 3)
    (60, 60, _) => (LessThanLessThanToken, 2)
    (60, 61, _) => (LessThanEqualsToken, 2)
    (60, 47, _) if self.jsx && third != 42 => (LessThanSlashToken, 2)
    (60, _, _) => (LessThanToken, 1)
    (62, _, _) => (GreaterThanToken, 1)
    (61, 61, 61) => (EqualsEqualsEqualsToken, 3)
    (61, 61, _) => (EqualsEqualsToken, 2)
    (61, 62, _) => (EqualsGreaterThanToken, 2)
    (61, _, _) => (EqualsToken, 1)
    (33, 61, 61) => (ExclamationEqualsEqualsToken, 3)
    (33, 61, _) => (ExclamationEqualsToken, 2)
    (33, _, _) => (ExclamationToken, 1)
    (43, 43, _) => (PlusPlusToken, 2)
    (43, 61, _) => (PlusEqualsToken, 2)
    (43, _, _) => (PlusToken, 1)
    (45, 45, _) => (MinusMinusToken, 2)
    (45, 61, _) => (MinusEqualsToken, 2)
    (45, _, _) => (MinusToken, 1)
    (42, 42, 61) => (AsteriskAsteriskEqualsToken, 3)
    (42, 42, _) => (AsteriskAsteriskToken, 2)
    (42, 61, _) => (AsteriskEqualsToken, 2)
    (42, _, _) => (AsteriskToken, 1)
    (47, 61, _) => (SlashEqualsToken, 2)
    (47, _, _) => (SlashToken, 1)
    (37, 61, _) => (PercentEqualsToken, 2)
    (37, _, _) => (PercentToken, 1)
    (38, 38, 61) => (AmpersandAmpersandEqualsToken, 3)
    (38, 38, _) => (AmpersandAmpersandToken, 2)
    (38, 61, _) => (AmpersandEqualsToken, 2)
    (38, _, _) => (AmpersandToken, 1)
    (124, 124, 61) => (BarBarEqualsToken, 3)
    (124, 124, _) => (BarBarToken, 2)
    (124, 61, _) => (BarEqualsToken, 2)
    (124, _, _) => (BarToken, 1)
    (94, 61, _) => (CaretEqualsToken, 2)
    (94, _, _) => (CaretToken, 1)
    (126, _, _) => (TildeToken, 1)
    (63, 63, 61) => (QuestionQuestionEqualsToken, 3)
    (63, 63, _) => (QuestionQuestionToken, 2)
    (63, _, _) => (QuestionToken, 1)
    (58, _, _) => (ColonToken, 1)
    (64, _, _) => (AtToken, 1)
    _ => (Unknown, 0)
  }
}

///|
fn Scanner::next(self : Scanner, jsx_attribute~ : Bool = false) -> Token {
  let pos = self.offset
  self.preceding_line_break = false
  self.unterminated = false
  self.unicode_escape = false
  self.extended_unicode_escape = false
  self.invalid_escape = false
  self.token_flags = 0
  self.skip_trivia()
  let start = self.offset
  let code = self.point()
  if code == -1 {
    return self.token(EndOfFileToken, pos, start)
  }
  if code == 34 || code == 39 {
    let value = self.scan_string(jsx_attribute)
    return self.token(StringLiteral, pos, start, value~)
  }
  if code == 96 {
    return self.scan_template(pos, start, true)
  }
  if is_digit(code) || (code == 46 && is_digit(self.unit(1))) {
    return self.scan_number(pos, start)
  }
  if code == 35 {
    if self.unit(1) == 33 {
      self.report(18026, start, 2)
      self.offset += 1
      return self.token(Unknown, pos, start)
    }
    let value = self.scan_identifier(true)
    if self.offset == start + 1 {
      self.report(1127, start, 1)
    }
    return self.token(PrivateIdentifier, pos, start, value~)
  }
  if self.identifier_start(code) || code == 92 {
    let value = self.scan_identifier(false)
    if self.offset > start {
      return self.token(keyword_kind(value), pos, start, value~)
    }
  }
  if code == 0xFFFD {
    self.report(1490, 0, 0)
    self.offset = self.text.length()
    return self.token(NonTextFileMarkerTrivia, pos, start)
  }
  let (kind, width) = self.punctuation(code)
  if width > 0 {
    self.offset += width
    return self.token(kind, pos, start)
  }
  let width = code_point_width(code)
  self.report(1127, start, if code == 92 { 0 } else { width })
  self.offset += width
  self.token(Unknown, pos, start)
}

///|
fn Scanner::rescan_greater(self : Scanner, token : Token) -> Token {
  if token.kind != GreaterThanToken {
    return token
  }
  let (kind, width) = match (self.unit(0), self.unit(1), self.unit(2)) {
    (62, 62, 61) => (GreaterThanGreaterThanGreaterThanEqualsToken, 3)
    (62, 62, _) => (GreaterThanGreaterThanGreaterThanToken, 2)
    (62, 61, _) => (GreaterThanGreaterThanEqualsToken, 2)
    (62, _, _) => (GreaterThanGreaterThanToken, 1)
    (61, _, _) => (GreaterThanEqualsToken, 1)
    _ => return token
  }
  self.offset += width
  { ..token, kind, end: self.offset, }
}

///|
fn Scanner::rescan_less(self : Scanner, token : Token) -> Token {
  match token.kind {
    LessThanLessThanToken | LessThanLessThanEqualsToken => {
      self.offset = token.start + 1
      { ..token, kind: LessThanToken, end: self.offset, }
    }
    _ => token
  }
}

///|
fn Scanner::rescan_jsdoc_type_prefix(self : Scanner, token : Token) -> Token {
  let kind = match token.kind {
    AsteriskEqualsToken => AsteriskToken
    QuestionQuestionToken => QuestionToken
    _ => return token
  }
  self.offset = token.start + 1
  { ..token, kind, end: self.offset, }
}

///|
fn Scanner::rescan_invalid_identifier(self : Scanner, token : Token) -> Token {
  let start = token.pos
  let code = code_point(self.text, start)
  if !is_identifier_start(code) {
    return token
  }
  self.offset = start + code_point_width(code)
  while is_identifier_part(self.point()) {
    self.offset += code_point_width(self.point())
  }
  self.preceding_line_break = false
  self.token_flags = 0
  let prefix = slice_text(self.text, start, self.offset)
  let value = if self.unit(0) == 92 {
    prefix + self.scan_identifier(false, initial=false)
  } else {
    prefix
  }
  self.token(Identifier, start, start, value~)
}

///|
fn Scanner::rescan_template(
  self : Scanner,
  token : Token,
  tagged : Bool,
) -> Token {
  self.offset = token.start
  self.preceding_line_break = token.preceding_line_break
  self.unterminated = false
  self.unicode_escape = false
  self.extended_unicode_escape = false
  self.invalid_escape = false
  self.scan_template(token.pos, token.start, tagged)
}

///|
fn Scanner::recover_unterminated_regex(self : Scanner, start : Int32) -> Unit {
  let end = self.offset
  self.offset = start
  let mut escaped = false
  let mut classes = 0
  let mut groups = 0
  let mut quantifier = false
  while self.offset < end {
    let code = self.unit(0)
    if escaped {
      escaped = false
    } else {
      match code {
        92 => escaped = true
        91 => classes += 1
        93 if classes > 0 => classes -= 1
        123 if classes == 0 => quantifier = true
        125 if classes == 0 && quantifier => quantifier = false
        40 if classes == 0 && !quantifier => groups += 1
        41 if classes == 0 && !quantifier && groups > 0 => groups -= 1
        41 | 93 | 125 if classes == 0 && !quantifier => break
        _ => ()
      }
    }
    self.offset += 1
  }
  while self.offset > start {
    let code = self.unit(-1)
    if !is_white_space(code) && !is_line_break(code) && code != 59 {
      break
    }
    self.offset -= 1
  }
}

///|
fn Scanner::rescan_regex(self : Scanner, token : Token) -> Token {
  self.offset = token.start + 1
  self.preceding_line_break = token.preceding_line_break
  self.unterminated = false
  self.unicode_escape = false
  self.extended_unicode_escape = false
  self.invalid_escape = false
  let mut in_class = false
  let mut escaped = false
  while true {
    let ch = self.unit(0)
    if ch == -1 || is_line_break(ch) {
      self.unterminated = true
      self.recover_unterminated_regex(token.start + 1)
      self.report(1161, token.start, self.offset - token.start)
      break
    }
    if escaped {
      escaped = false
    } else {
      match ch {
        47 if !in_class => {
          self.offset += 1
          while self.identifier_part(self.point()) {
            self.offset += code_point_width(self.point())
          }
          break
        }
        92 => escaped = true
        91 => in_class = true
        93 => in_class = false
        _ => ()
      }
    }
    self.offset += 1
  }
  self.token(
    RegularExpressionLiteral,
    token.pos,
    token.start,
    value=slice_text(self.text, token.start, self.offset),
  )
}

///|
/// Advance the scanner using the default lexical goal.
pub fn Scanner::next_token(self : Scanner) -> Token {
  self.next()
}

///|
/// Return the lexical diagnostics collected since the scanner was created.
pub fn Scanner::diagnostics(self : Scanner) -> Array[Diagnostic] {
  self.diagnostics.copy()
}

///|
pub(all) struct ScanResult {
  tokens : Array[Token]
  diagnostics : Array[Diagnostic]
}

///|
/// Scan the source using the default lexical goal. Parsing also uses contextual
/// rescans for regular expressions, templates, JSX and angle brackets.
pub fn scan(
  text : String,
  script_kind~ : ScriptKind = TS,
  script_target~ : Int32 = 99,
) -> ScanResult {
  let scanner = Scanner::new(text, script_kind, script_target~)
  let tokens = []
  while true {
    let token = scanner.next()
    tokens.push(token)
    if token.kind == EndOfFileToken {
      break
    }
  }
  { tokens, diagnostics: scanner.diagnostics, }
}
