///|
fn Parser::import_declaration(
  self : Parser,
  pos : Int32,
  modifiers : NodeList?,
) -> Node {
  self.next()
  let clause_pos = self.pos()
  let children = []
  list_child(children, modifiers)
  let mut identifier = if self.is_identifier() {
    Some(self.identifier())
  } else {
    None
  }
  let mut phase : SyntaxKind? = None
  if identifier is Some(name) {
    let kind = self.kind()
    if name.value == Some("type") &&
      (
        kind != FromKeyword ||
        self.peek().kind == FromKeyword ||
        self.peek().kind == EqualsToken
      ) &&
      (self.is_identifier() || kind == AsteriskToken || kind == OpenBraceToken) {
      phase = Some(TypeKeyword)
      identifier = if self.is_identifier() {
        Some(self.identifier())
      } else {
        None
      }
    } else if name.value == Some("defer") &&
      (if kind == FromKeyword {
        self.peek().kind != StringLiteral
      } else {
        kind != CommaToken && kind != EqualsToken
      }) {
      phase = Some(DeferKeyword)
      identifier = if self.is_identifier() {
        Some(self.identifier())
      } else {
        None
      }
    }
  }
  if identifier is Some(identifier) &&
    phase != Some(DeferKeyword) &&
    self.kind() != CommaToken &&
    self.kind() != FromKeyword {
    children.push(Single(identifier))
    ignore(self.expect(EqualsToken, "="))
    if self.kind() == RequireKeyword && self.peek().kind == OpenParenToken {
      let reference_pos = self.pos()
      self.next()
      self.next()
      let specifier = self.module_specifier()
      ignore(self.expect(CloseParenToken, ")"))
      children.push(
        Single(
          self.finish(ExternalModuleReference, reference_pos, children=[
            Single(specifier),
          ]),
        ),
      )
    } else {
      children.push(Single(self.entity_name(allow_reserved=false)))
    }
    self.semicolon()
    return self.finish(
      ImportEqualsDeclaration,
      pos,
      children~,
      child_slot_mask=child_slots([modifiers is Some(_), true, true]),
      is_type_only=phase == Some(TypeKeyword),
    )
  }
  let clause = self.import_clause(clause_pos, identifier, phase)
  child(children, clause)
  children.push(Single(self.module_specifier()))
  let attributes = self.import_attributes()
  child(children, attributes)
  self.semicolon()
  let child_slot_mask = child_slots([
    modifiers is Some(_),
    clause is Some(_),
    true,
    attributes is Some(_),
  ])
  self.finish(ImportDeclaration, pos, children~, child_slot_mask~)
}

///|
fn Parser::import_clause(
  self : Parser,
  pos : Int32,
  identifier : Node?,
  phase : SyntaxKind?,
  in_doc~ : Bool = false,
) -> Node? {
  if identifier is None && !(self.kind() is (AsteriskToken | OpenBraceToken)) {
    return None
  }
  let bindings = []
  child(bindings, identifier)
  let has_bindings = identifier is None || self.eat(CommaToken)
  if has_bindings {
    if in_doc {
      self.scanner.skip_doc_asterisks = true
    }
    let start = self.pos()
    if self.eat(AsteriskToken) {
      ignore(self.expect(AsKeyword, "as"))
      let name = self.identifier()
      bindings.push(
        Single(self.finish(NamespaceImport, start, children=[Single(name)])),
      )
    } else {
      bindings.push(Single(self.named_import_export(false)))
    }
    if in_doc {
      self.scanner.skip_doc_asterisks = false
    }
  }
  let clause = self.finish(
    ImportClause,
    pos,
    children=bindings,
    child_slot_mask=child_slots([identifier is Some(_), has_bindings]),
    operator?=phase,
    is_type_only=phase == Some(TypeKeyword),
  )
  ignore(self.expect(FromKeyword, "from"))
  Some(clause)
}

///|
fn Parser::module_specifier(self : Parser) -> Node {
  if self.kind() == StringLiteral {
    self.literal(intern=true)
  } else {
    self.expression()
  }
}

///|
fn Parser::module_export_name(self : Parser) -> Node {
  if self.kind() == StringLiteral {
    self.literal()
  } else {
    self.identifier(name=true)
  }
}

///|
fn Parser::named_import_export(self : Parser, is_export : Bool) -> Node {
  let pos = self.pos()
  let names = if self.expect(OpenBraceToken, "{") {
    let names = self.delimited(ImportExportSpecifiers, p => {
      p.import_export_specifier(is_export)
    })
    ignore(self.expect(CloseBraceToken, "}"))
    names
  } else {
    node_list(self.pos(), self.pos(), [], missing=true)
  }
  self.finish(if is_export { NamedExports } else { NamedImports }, pos, children=[
    List(names),
  ])
}

///|
fn Parser::import_export_specifier(self : Parser, is_export : Bool) -> Node {
  let pos = self.pos()
  let mut keyword = self.specifier_binding_keyword()
  let mut name = self.module_export_name()
  let mut is_type_only = false
  let mut property_name = None
  let mut can_parse_as = true
  if name.value == Some("type") && name.kind == Identifier {
    if self.kind() == AsKeyword {
      let first_as = self.identifier(name=true)
      if self.kind() == AsKeyword {
        let second_as = self.identifier(name=true)
        if self.can_parse_module_export_name() {
          is_type_only = true
          property_name = Some(first_as)
          keyword = self.specifier_binding_keyword()
          name = self.module_export_name()
        } else {
          property_name = Some(name)
          name = second_as
        }
        can_parse_as = false
      } else if self.can_parse_module_export_name() {
        property_name = Some(name)
        keyword = self.specifier_binding_keyword()
        name = self.module_export_name()
        can_parse_as = false
      } else {
        is_type_only = true
        name = first_as
      }
    } else if self.can_parse_module_export_name() {
      is_type_only = true
      keyword = self.specifier_binding_keyword()
      name = self.module_export_name()
    }
  }
  if can_parse_as && self.eat(AsKeyword) {
    property_name = Some(name)
    keyword = self.specifier_binding_keyword()
    name = self.module_export_name()
  }
  if !is_export {
    if name.kind != Identifier {
      self.report_node(1003, name)
      name = self.finish(Identifier, name.pos, value="", end=name.pos)
    } else if keyword is Some(token) {
      self.scanner.report(1003, token.start, token.end - token.start)
    }
  }
  let children = []
  child(children, property_name)
  children.push(Single(name))
  self.finish(
    if is_export {
      ExportSpecifier
    } else {
      ImportSpecifier
    },
    pos,
    children~,
    is_type_only~,
  )
}

///|
fn Parser::can_parse_module_export_name(self : Parser) -> Bool {
  is_identifier_name(self.kind()) || self.kind() == StringLiteral
}

///|
fn Parser::specifier_binding_keyword(self : Parser) -> Token? {
  let kind = self.kind()
  if kind.id() >= BreakKeyword.id() &&
    kind.id() <= DeferKeyword.id() &&
    !self.is_identifier() {
    Some(self.token)
  } else {
    None
  }
}

///|
fn Parser::import_attributes(self : Parser) -> Node? {
  let operator = self.kind()
  if operator != WithKeyword &&
    (operator != AssertKeyword || self.token.preceding_line_break) {
    return None
  }
  let pos = self.pos()
  self.next()
  Some(self.import_attribute_object(operator, pos~))
}

///|
fn Parser::import_attribute_object(
  self : Parser,
  operator : SyntaxKind,
  pos~ : Int32 = self.pos(),
) -> Node {
  let opening = self.token
  if !self.expect(OpenBraceToken, "{") {
    let elements = node_list(self.pos(), self.pos(), [])
    return self.finish(
      ImportAttributes,
      pos,
      children=[List(elements)],
      operator~,
      multi_line=false,
    )
  }
  let multi_line = self.token.preceding_line_break
  let elements = self.delimited(ImportAttributes, p => {
    let pos = p.pos()
    let name = p.module_export_name()
    ignore(p.expect(ColonToken, ":"))
    let value = p.assignment_allow_in()
    p.finish(ImportAttribute, pos, children=[Single(name), Single(value)])
  })
  self.expect_close(CloseBraceToken, Some(opening), related_to_last=true)
  self.finish(
    ImportAttributes,
    pos,
    children=[List(elements)],
    operator~,
    multi_line~,
  )
}

///|
fn Parser::export_declaration(
  self : Parser,
  pos : Int32,
  modifiers : NodeList?,
) -> Node {
  ignore(self.eat(ExportKeyword))
  let children = []
  list_child(children, modifiers)
  if self.eat(AsKeyword) {
    ignore(self.expect(NamespaceKeyword, "namespace"))
    children.push(Single(self.identifier()))
    self.semicolon()
    return self.finish(
      NamespaceExportDeclaration,
      pos,
      children~,
      child_slot_mask=child_slots([modifiers is Some(_), true]),
    )
  }
  let context = self.context
  self.context = context | FlagAwait
  if self.kind() == DefaultKeyword || self.kind() == EqualsToken {
    let operator = self.kind()
    self.next()
    children.push(Single(self.assignment_allow_in()))
    self.semicolon()
    self.context = context
    return self.finish(
      ExportAssignment,
      pos,
      children~,
      operator~,
      child_slot_mask=child_slots([modifiers is Some(_), true]),
    )
  }
  let is_type_only = self.eat(TypeKeyword)
  let start = self.pos()
  let (has_clause, has_specifier) = if self.eat(AsteriskToken) {
    let has_clause = self.eat(AsKeyword)
    if has_clause {
      let name = self.module_export_name()
      children.push(
        Single(self.finish(NamespaceExport, start, children=[Single(name)])),
      )
    }
    ignore(self.expect(FromKeyword, "from"))
    children.push(Single(self.module_specifier()))
    (has_clause, true)
  } else {
    children.push(Single(self.named_import_export(true)))
    if self.kind() == FromKeyword ||
      (self.kind() == StringLiteral && !self.token.preceding_line_break) {
      ignore(self.expect(FromKeyword, "from"))
      children.push(Single(self.module_specifier()))
      (true, true)
    } else {
      (true, false)
    }
  }
  let attributes = if has_specifier && !self.token.preceding_line_break {
    self.import_attributes()
  } else {
    None
  }
  child(children, attributes)
  self.semicolon()
  self.context = context
  let child_slot_mask = child_slots([
    modifiers is Some(_),
    has_clause,
    has_specifier,
    attributes is Some(_),
  ])
  self.finish(
    ExportDeclaration,
    pos,
    children~,
    is_type_only~,
    child_slot_mask~,
  )
}
