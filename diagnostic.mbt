///|
pub fn Diagnostic::message(self : Diagnostic) -> String {
  let template = diagnostic_template(self.code)
  let out = StringBuilder()
  let mut cursor = 0
  let mut segment = 0
  while cursor + 2 < template.length() {
    if code_unit(template, cursor) == 123 &&
      is_digit(code_unit(template, cursor + 1)) &&
      code_unit(template, cursor + 2) == 125 {
      let index = code_unit(template, cursor + 1) - 48
      if self.arguments.get(index) is Some(value) {
        out.write_substring(template, segment, cursor - segment)
        out.write_string(value)
        cursor += 3
        segment = cursor
        continue
      }
    }
    cursor += 1
  }
  out.write_substring(template, segment, template.length() - segment)
  out.to_string()
}

///|
fn Parser::expect_close(
  self : Parser,
  kind : SyntaxKind,
  opening : Token?,
  related_to_last~ : Bool = false,
) -> Unit {
  if self.eat(kind) {
    return
  }
  let (open, close) = match kind {
    CloseBraceToken => ("{", "}")
    CloseBracketToken => ("[", "]")
    CloseParenToken => ("(", ")")
    _ => abort("expect_close requires a bracket token")
  }
  let related : Array[Diagnostic]? = opening.map(token => {
    [
      {
        code: 1007,
        start: token.start,
        length: (token.end - token.start).min(1),
        arguments: [open, close],
        related: None,
      },
    ]
  })
  let diagnostics = self.scanner.diagnostics
  let count = diagnostics.length()
  self.scanner.report(
    1005,
    self.token.start,
    self.token.end - self.token.start,
    arguments=[close],
    related?,
  )
  if related_to_last &&
    diagnostics.length() == count &&
    diagnostics.last() is Some(last) &&
    last.code == 1005 &&
    related is Some(items) {
    let combined = last.related.unwrap_or([])
    combined.append(items)
    diagnostics[count - 1] = { ..last, related: Some(combined), }
  }
}

///|
fn word_distance(a : String, b : String) -> Int32 {
  // These weights are scaled by ten to avoid rounding differences for
  // substitutions which only change the case.
  let lower_a = a.to_lower()
  let lower_b = b.to_lower()
  let mut prev = FixedArray::make(b.length() + 1, 0)
  let mut curr = FixedArray::make(b.length() + 1, 0)
  for col = 0; col <= b.length(); col = col + 1 {
    prev[col] = col * 10
  }
  for row = 1; row <= a.length(); row = row + 1 {
    curr[0] = row * 10
    for col = 1; col <= b.length(); col = col + 1 {
      curr[col] = if code_unit(a, row - 1) == code_unit(b, col - 1) {
        prev[col - 1]
      } else {
        let substitution = if code_unit(lower_a, row - 1) ==
          code_unit(lower_b, col - 1) {
          1
        } else {
          20
        }
        (prev[col] + 10)
        .min(curr[col - 1] + 10)
        .min(prev[col - 1] + substitution)
      }
    }
    let temporary = prev
    prev = curr
    curr = temporary
  }
  prev[b.length()]
}

///|
fn suggest_keyword(name : String) -> String? {
  let mut best = None
  let mut best_distance = (name.length() * 4 / 10 + 1) * 10
  let length_delta = (name.length() * 34 / 100).max(2)
  for keyword in keyword_spellings {
    let delta = keyword.length() - name.length()
    if delta.abs() <= length_delta && keyword != name {
      let distance = word_distance(name, keyword)
      if distance < best_distance {
        best = Some(keyword)
        best_distance = distance
      }
    }
  }
  if best is Some(_) {
    return best
  }
  for keyword in keyword_spellings {
    if name.length() > keyword.length() + 2 && name.has_prefix(keyword) {
      return Some(
        keyword + " " + slice_text(name, keyword.length(), name.length()),
      )
    }
  }
  None
}

///|
fn Parser::missing_name(
  self : Parser,
  code : Int32,
  blank : Int32,
  token : SyntaxKind,
) -> Unit {
  if self.kind() == token {
    self.error(blank)
  } else {
    self.error(code, arguments=[self.token.value.unwrap_or("")])
  }
}

///|
fn Parser::missing_semicolon_after(self : Parser, expression : Node) -> Unit {
  if expression.kind == TaggedTemplateExpression &&
    expression.children.last() is Some(Single(template)) {
    self.report_node(1443, template)
    return
  }
  let name = expression.value.unwrap_or("")
  if expression.kind != Identifier ||
    name.is_empty() ||
    !self.scanner.identifier_start(code_point(name, 0)) ||
    !name.iter().all(ch => self.scanner.identifier_part(ch.to_int())) {
    self.error(1005, arguments=[";"])
    return
  }
  match name {
    "const" | "let" | "var" => self.report_node(1440, expression)
    "declare" => ()
    "interface" => self.missing_name(2427, 1438, OpenBraceToken)
    "module" | "namespace" => self.missing_name(2819, 1437, OpenBraceToken)
    "type" => self.missing_name(2457, 1439, EqualsToken)
    "is" => {
      let start = self.node_start(expression)
      self.scanner.report(1228, start, self.token.start - start)
    }
    _ =>
      if suggest_keyword(name) is Some(suggestion) {
        self.report_node(1435, expression, arguments=[suggestion])
      } else if self.kind() != Unknown {
        self.report_node(1434, expression)
      }
  }
}
