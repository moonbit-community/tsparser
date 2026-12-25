///|
fn Parser::json_statements(self : Parser) -> NodeList {
  let pos = self.pos()
  if self.kind() == EndOfFileToken {
    return node_list(pos, pos, [])
  }
  let expressions = []
  while self.kind() != EndOfFileToken {
    let start = self.token.start
    let expression = match self.kind() {
      OpenBracketToken | TrueKeyword | FalseKeyword | NullKeyword =>
        self.primary()
      NumericLiteral | StringLiteral if self.peek().kind != ColonToken =>
        self.literal()
      MinusToken if self.peek().kind == NumericLiteral => self.unary()
      OpenBraceToken => self.primary()
      _ => {
        let pos = self.pos()
        ignore(self.expect(OpenBraceToken, "{"))
        let multi_line = self.token.preceding_line_break
        let properties = self.delimited(ObjectProperties, p => {
          p.object_property()
        })
        ignore(self.expect(CloseBraceToken, "}"))
        self.finish(
          ObjectLiteralExpression,
          pos,
          children=[List(properties)],
          multi_line~,
        )
      }
    }
    expressions.push(expression)
    if self.token.start == start {
      self.next()
    }
    if expressions.length() == 1 && self.kind() != EndOfFileToken {
      self.error(1012)
    }
  }
  let expression = if expressions.length() == 1 {
    expressions[0]
  } else {
    self.finish(ArrayLiteralExpression, pos, children=[
      List(node_list(-1, -1, expressions)),
    ])
  }
  let statement = self.finish(ExpressionStatement, pos, children=[
    Single(expression),
  ])
  node_list(pos, self.pos(), [statement])
}

///|
priv enum JsonValidationStep {
  ValidateValue(Node)
  ValidateElements(Array[Node], Int32)
  ValidateProperties(Array[Node], Int32)
}

///|
fn Parser::validate_json(self : Parser, node : Node) -> Unit {
  let pending = [ValidateValue(node)]
  while pending.pop() is Some(step) {
    match step {
      ValidateValue(node) =>
        match node.kind {
          TrueKeyword | FalseKeyword | NullKeyword | NumericLiteral => ()
          StringLiteral => self.validate_json_string(node)
          PrefixUnaryExpression if node.operator == Some(MinusToken) &&
            node.children is [Single(operand)] &&
            operand.kind == NumericLiteral => ()
          ArrayLiteralExpression =>
            if node.children is [List(elements)] {
              pending.push(ValidateElements(elements.nodes, 0))
            }
          ObjectLiteralExpression =>
            if node.children is [List(properties)] {
              pending.push(ValidateProperties(properties.nodes, 0))
            }
          _ => self.report_node(1328, node)
        }
      ValidateElements(nodes, index) =>
        if nodes.get(index) is Some(value) {
          if index + 1 < nodes.length() {
            pending.push(ValidateElements(nodes, index + 1))
          }
          pending.push(ValidateValue(value))
        }
      ValidateProperties(nodes, index) =>
        if nodes.get(index) is Some(property) {
          if index + 1 < nodes.length() {
            pending.push(ValidateProperties(nodes, index + 1))
          }
          if property.kind == PropertyAssignment &&
            property.children is [Single(name), .., Single(value)] {
            self.validate_json_string(name)
            pending.push(ValidateValue(value))
          } else {
            self.report_node(1136, property)
          }
        }
    }
  }
}

///|
fn Parser::validate_json_string(self : Parser, node : Node) -> Unit {
  if node.kind != StringLiteral ||
    code_unit(self.scanner.text, self.node_start(node)) != 34 {
    self.report_node(1327, node)
  }
}
