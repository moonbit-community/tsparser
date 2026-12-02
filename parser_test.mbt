///|
test "UTF-16 spans, comments, private names, and cooked literals" {
  let text = "let 𐐀 = /*\n */ '\\u{1F642}'\n#secret"
  let scanned = @tsparser.scan(text)
  assert_true(scanned.diagnostics.is_empty())
  assert_true(scanned.tokens.length() == 6)
  let identifier = scanned.tokens[1]
  assert_true(identifier.kind == Identifier)
  assert_true(
    identifier.pos == 3 && identifier.start == 4 && identifier.end == 6,
  )
  assert_true(identifier.value == Some("𐐀"))
  let literal = scanned.tokens[3]
  assert_true(literal.kind == StringLiteral)
  assert_true(literal.preceding_line_break && literal.unicode_escape)
  assert_true(literal.value == Some("🙂"))
  assert_true(scanned.tokens[4].kind == PrivateIdentifier)
}

///|
test "scanner supports older Unicode tables" {
  let old_target = @tsparser.scan("𐐀", script_target=1)
  let new_target = @tsparser.scan("𐐀", script_target=2)
  assert_true(old_target.tokens[0].kind == Unknown)
  assert_true(old_target.diagnostics[0].length == 2)
  assert_true(new_target.tokens[0].kind == Identifier)
}

///|
test "nested type arguments and operator rescans" {
  let parsed = @tsparser.parse_source_file(
    "input.ts", "const applied = parse<Box<T>>(x); const shifted = n >> 2;",
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] else {
    fail("source statements")
  }
  assert_true(statements.nodes.length() == 2)
  guard statements.nodes[0].children is [Single(decls)] &&
    decls.children is [List(declarations)] &&
    declarations.nodes[0].children is [Single(_), Single(call)] else {
    fail("initializer")
  }
  assert_true(call.kind == CallExpression)
  guard call.children is [Single(_), List(type_args), List(args)] else {
    fail("call type arguments and normal arguments")
  }
  assert_true(type_args.nodes[0].kind == TypeReference)
  assert_true(args.nodes[0].value == Some("x"))
}

///|
test "source statistics retain speculative identifiers and interning order" {
  let parsed = @tsparser.parse_source_file(
    "input.ts", "class Box { #key; } function f(): string { return obj[\"slot\"]; } const result = lhs < Mid > rhs;",
  )
  assert_eq(parsed.statistics.node_count, 30)
  assert_eq(parsed.statistics.identifier_count, 10)
  assert_eq(parsed.statistics.identifiers.keys().to_array(), [
    "Box", "#key", "f", "string", "obj", "slot", "result", "lhs", "Mid", "rhs",
  ])
}

///|
test "source statistics include JSDoc signature speculation" {
  let parsed = @tsparser.parse_source_file(
    "docs.js", "/**\n * @callback MapEntry\n * @param {string} [key=\"default\"]\n * @returns {Result}\n */\nconst value = 0;",
  )
  assert_eq(parsed.statistics.node_count, 27)
  assert_eq(parsed.statistics.identifier_count, 10)
  assert_eq(parsed.statistics.identifiers.keys().to_array(), [
    "value", "callback", "MapEntry", "param", "string", "key", "returns", "Result",
  ])
}

///|
test "incremental statistics count freshly parsed nodes" {
  let original = @tsparser.parse_source_file(
    "input.ts", "function first() {} function second() {}",
  )
  let parsed = @tsparser.update_source_file(
    original,
    "function fresh() {} function second() {}",
    { start: 9, length: 5, new_length: 5, },
  )
  assert_eq(parsed.statistics.node_count, 5)
  assert_eq(parsed.statistics.identifier_count, 1)
  assert_eq(parsed.statistics.identifiers.keys().to_array(), ["fresh"])
}

///|
test "JSX text, generic tags and embedded expressions" {
  let parsed = @tsparser.parse_source_file(
    "input.tsx", "const v = <View<T> title=\"a\\nb\">Text{value}<b /></View>;",
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] &&
    statements.nodes[0].children is [Single(decls)] &&
    decls.children is [List(declarations)] &&
    declarations.nodes[0].children is [Single(_), Single(element)] &&
    element.children is [Single(opening), List(contents), Single(closing)] else {
    fail("JSX element")
  }
  assert_true(
    opening.kind == JsxOpeningElement && closing.kind == JsxClosingElement,
  )
  assert_true(contents.nodes.length() == 3)
  assert_true(contents.nodes[0].kind == JsxText)
  assert_true(contents.nodes[1].kind == JsxExpression)
  assert_true(contents.nodes[2].kind == JsxSelfClosingElement)
  assert_true(contents.nodes[0].value == Some("Text"))
}

///|
test "JSON accepts trailing commas and reports invalid string quotes" {
  let parsed = @tsparser.parse_source_file(
    "tsconfig.json", "{'x': [1, true,],}",
  )
  assert_true(parsed.diagnostics.length() == 1)
  let diagnostic = parsed.diagnostics[0]
  assert_true(
    diagnostic.code == 1327 && diagnostic.start == 1 && diagnostic.length == 3,
  )
  assert_true(parsed.root.kind == SourceFile)
}

///|
test "recover after an omitted comma in an array" {
  let parsed = @tsparser.parse_source_file(
    "input.ts", "const x = [1 2,];\nconst after = 3;",
  )
  assert_true(parsed.diagnostics.length() == 1)
  assert_true(parsed.diagnostics[0].code == 1005)
  assert_true(parsed.diagnostics[0].arguments == [","])
  guard parsed.root.children is [List(statements), Single(_)] else {
    fail("source statements")
  }
  assert_true(statements.nodes.length() == 2)
}

///|
test "JSDoc type attaches to its declaration" {
  let parsed = @tsparser.parse_source_file(
    "input.js", "/** @type {number} */\nlet value = 1;",
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] &&
    statements.nodes[0].js_doc is Some([doc]) &&
    doc.children is [List(tags)] else {
    fail("JSDoc attached to declaration")
  }
  assert_true(doc.kind == JSDoc && doc.pos == 0 && doc.end == 21)
  assert_true(tags.nodes[0].kind == JSDocTypeTag)
}

///|
test "unterminated regex stops at the enclosing bracket" {
  let parsed = @tsparser.parse_source_file(
    "input.ts", "(/[a]\t ); let after = 1;",
  )
  assert_true(parsed.diagnostics.length() == 1)
  let diagnostic = parsed.diagnostics[0]
  assert_true(
    diagnostic.code == 1161 && diagnostic.start == 1 && diagnostic.length == 4,
  )
}

///|
test "unclosed brackets retain their related diagnostic" {
  let result = @tsparser.parse_source_file("input.ts", "const x = [1")
  assert_true(result.diagnostics.length() == 1)
  let diagnostic = result.diagnostics[0]
  assert_true(diagnostic.message() == "']' expected.")
  guard diagnostic.related is Some([opening]) else { fail("opening bracket") }
  assert_true(
    opening.code == 1007 && opening.start == 10 && opening.length == 1,
  )
}

///|
test "top-level await reparse preserves surrounding statement contexts" {
  let parsed = @tsparser.parse_source_file(
    "input.ts", "export {}; await(f()); const untouched = 1;",
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] else {
    fail("source statements")
  }
  assert_true(statements.nodes.length() == 3)
  assert_true(statements.nodes[0].flags == 0 && statements.nodes[2].flags == 0)
  guard statements.nodes[1].children is [Single(expression)] else {
    fail("await expression")
  }
  assert_true(expression.kind == AwaitExpression && expression.flags == 65536)
}

///|
test "reference, checking, and line directives retain source ranges" {
  let text = "/// <reference types=\"foo\" resolution-mode=\"require\" preserve=\"true\" />\n// @ts-check\nlet x = 0;\n// @ts-expect-error\nx = '';"
  let result = @tsparser.parse_source_file("input.js", text)
  assert_true(result.diagnostics.is_empty())
  let metadata = result.metadata
  guard metadata.type_references is [reference] &&
    metadata.check_js is Some(check) &&
    metadata.comment_directives is [directive] else {
    fail("source directives")
  }
  assert_true(
    reference.file_name == "foo" && reference.pos == 22 && reference.end == 25,
  )
  assert_true(reference.resolution_mode == Some(1) && reference.preserve)
  assert_true(check.enabled)
  assert_true(directive.is_expect_error)
}

///|
test "template literal keeps the cooked and original text" {
  let result = @tsparser.parse_source_file(
    "input.ts", "const x = \u{0060}a\\nb\u{0060};",
  )
  assert_true(result.diagnostics.is_empty())
  guard result.root.children is [List(statements), Single(_)] &&
    statements.nodes[0].children is [Single(decls)] &&
    decls.children is [List(declarations)] &&
    declarations.nodes[0].children is [Single(_), Single(template)] &&
    template.literal is Some(literal) else {
    fail("template literal")
  }
  assert_true(template.value == Some("a\nb"))
  assert_true(literal.raw_text == Some("a\\nb"))
}

///|
test "JSDoc parsing can be disabled for a single file" {
  let parsed = @tsparser.parse_source_file(
    "input.js",
    "/** @type {number} */\nlet x = 0;",
    js_doc_mode=ParseNone,
  )
  guard parsed.root.children is [List(statements), Single(_)] else {
    fail("source statements")
  }
  assert_true(statements.nodes[0].js_doc is None)
  assert_true(parsed.metadata.js_doc_mode == Some(ParseNone))
}

///|
test "named for fields distinguish the optional expression slots" {
  let parsed = @tsparser.parse_source_file(
    "input.ts", "for (; x;); for (;; x);",
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] else {
    fail("source statements")
  }
  assert_true(statements.nodes.length() == 2)
  let first = statements.nodes[0]
  let second = statements.nodes[1]
  assert_true(first.child_field(0) == Some("condition"))
  assert_true(second.child_field(0) == Some("incrementor"))
  assert_true(first.child_field(1) == Some("statement"))
  assert_true(second.child_field(1) == Some("statement"))
}

///|
test "successive updates reuse unaffected statements" {
  let original = @tsparser.parse_source_file(
    "input.ts", "const a = 1;\nfunction f() { return a; }\n",
  )
  guard original.root.children is [List(original_statements), Single(_)] else {
    fail("source statements")
  }
  let function_statement = original_statements.nodes[1]
  let function_pos = function_statement.pos
  let first = @tsparser.update_source_file(
    original,
    "const a = 10;\nfunction f() { return a; }\n",
    { start: 10, length: 1, new_length: 2, },
  )
  guard first.root.children is [List(first_statements), Single(_)] else {
    fail("statements after editing the initializer")
  }
  assert_true(first.diagnostics.is_empty())
  assert_true(physical_equal(function_statement, first_statements.nodes[1]))
  assert_true(function_statement.pos == function_pos + 1)
  let second = @tsparser.update_source_file(
    first,
    "const a = 10;\nfunction f() { return 2; }\n",
    { start: 36, length: 1, new_length: 1, },
  )
  guard second.root.children is [List(second_statements), Single(_)] else {
    fail("statements after editing the return")
  }
  assert_true(second.diagnostics.is_empty())
  assert_true(
    physical_equal(first_statements.nodes[0], second_statements.nodes[0]),
  )
  let unchanged = @tsparser.update_source_file(second, second.text, {
    start: 0,
    length: 0,
    new_length: 0,
  })
  assert_true(physical_equal(second.root, unchanged.root))
}

///|
test "isolated JSDoc ranges use offsets in the original UTF-16 source" {
  let comment = @tsparser.parse_isolated_js_doc(
    "\u{1F4A1}/** note */extra",
    start=2,
    length=11,
  )
  guard comment is Some(comment) else { fail("expected a JSDoc comment") }
  assert_true(comment.root.kind == JSDoc)
  assert_true(comment.root.pos == 2 && comment.root.end == 13)
  assert_true(comment.root.value == Some("note"))
  assert_true(comment.diagnostics.is_empty())
  let type_expression = @tsparser.parse_js_doc_type_expression(
    "\u{1F4A1}prefix {number?} suffix",
    start=9,
    length=9,
  )
  assert_true(type_expression.root.pos == 9 && type_expression.root.end == 18)
  assert_true(type_expression.diagnostics.is_empty())
  guard type_expression.root.children is [Single(nullable)] else {
    fail("expected a JSDoc nullable type")
  }
  assert_true(nullable.kind == JSDocNullableType)
  assert_true(nullable.pos == 10 && nullable.end == 17)
}

///|
test "deep grammar frames across MoonBit targets" {
  let text = "{".repeat(512) +
    "type T = " +
    "Box<number, ".repeat(400) +
    "Symbol" +
    ">".repeat(400) +
    "; const value = " +
    "(".repeat(240) +
    "!".repeat(1000) +
    "x" +
    ")".repeat(240) +
    "; const mixed = " +
    "x => ".repeat(420) +
    "f({ x: [0, ".repeat(140) +
    "x" +
    "] })".repeat(140) +
    ";" +
    "}".repeat(512)
  let parsed = @tsparser.parse_source_file(
    "deep.ts",
    text,
    set_parent_nodes=true,
  )
  assert_true(parsed.diagnostics.is_empty())
  let mut parent = parsed.root
  for _ in 0..<512 {
    guard parent.children.get(0) is Some(List(list)) &&
      list.nodes.get(0) is Some(block) else {
      fail("nested statements")
    }
    assert_true(block.kind == Block)
    assert_true(
      parsed.parent_of(block) is Some(node) && physical_equal(node, parent),
    )
    parent = block
  }
  guard parent.children is [List(statements)] else { fail("innermost block") }
  assert_true(statements.nodes.length() == 3)
}

///|
test "deep functions and binding patterns across MoonBit targets" {
  let text = "function f(){".repeat(450) +
    "const " +
    "[".repeat(500) +
    "value" +
    "]".repeat(500) +
    " = []; return value;" +
    "}".repeat(450)
  let parsed = @tsparser.parse_source_file(
    "deep.ts",
    text,
    set_parent_nodes=true,
  )
  assert_true(parsed.diagnostics.is_empty())
  let mut container = parsed.root
  for _ in 0..<450 {
    guard container.children.get(0) is Some(List(statements)) &&
      statements.nodes.get(0) is Some(function) &&
      function.children is [Single(_), List(_), Single(body)] else {
      fail("nested function declaration")
    }
    assert_true(function.kind == FunctionDeclaration && body.kind == Block)
    assert_true(
      parsed.parent_of(function) is Some(parent) &&
      physical_equal(parent, container),
    )
    assert_true(
      parsed.parent_of(body) is Some(parent) && physical_equal(parent, function),
    )
    container = body
  }
  guard container.children is [List(statements)] &&
    statements.nodes is [declaration, returned] else {
    fail("innermost function statements")
  }
  assert_true(
    declaration.kind == VariableStatement && returned.kind == ReturnStatement,
  )
}

///|
test "deep class members and condition expressions across MoonBit targets" {
  let text = "export " +
    "class C { static { ".repeat(400) +
    "if (function f(){ ".repeat(200) +
    "f();" +
    "}) f();".repeat(200) +
    "} }".repeat(400)
  let parsed = @tsparser.parse_source_file(
    "deep.ts",
    text,
    set_parent_nodes=true,
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(top_level), Single(_)] &&
    top_level.nodes is [outer] &&
    parsed.metadata.external_module_indicator is Some(indicator) else {
    fail("exported class")
  }
  assert_true(physical_equal(outer, indicator))
  let mut container = parsed.root
  for _ in 0..<400 {
    guard container.children.get(0) is Some(List(statements)) &&
      statements.nodes is [declaration] &&
      declaration.children.last() is Some(List(members)) &&
      members.nodes is [static_block] &&
      static_block.children is [Single(body)] else {
      fail("nested class static block")
    }
    assert_true(
      declaration.kind == ClassDeclaration &&
      static_block.kind == ClassStaticBlockDeclaration,
    )
    assert_true(
      parsed.parent_of(static_block) is Some(parent) &&
      physical_equal(parent, declaration),
    )
    assert_true(
      parsed.parent_of(body) is Some(parent) &&
      physical_equal(parent, static_block),
    )
    container = body
  }
  guard container.children is [List(statements)] &&
    statements.nodes is [statement] else {
    fail("innermost conditional statement")
  }
  assert_true(statement.kind == IfStatement)
}

///|
test "deep parameter defaults across MoonBit targets" {
  let text = "const value = " +
    "function f(x = ".repeat(400) +
    "0" +
    ") {}".repeat(400) +
    ";"
  let parsed = @tsparser.parse_source_file(
    "deep.ts",
    text,
    set_parent_nodes=true,
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] &&
    statements.nodes is [statement] &&
    statement.children is [Single(declarations)] &&
    declarations.children is [List(list)] &&
    list.nodes is [declaration] &&
    declaration.children is [Single(_), Single(initializer)] else {
    fail("variable declaration with a function initializer")
  }
  let mut function_value = initializer
  for _ in 0..<400 {
    guard function_value.children is [Single(_), List(parameters), Single(_)] &&
      parameters.nodes is [parameter] &&
      parameter.children is [Single(_), Single(default_value)] else {
      fail("nested function parameter initializer")
    }
    assert_true(
      function_value.kind == FunctionExpression && parameter.kind == Parameter,
    )
    assert_true(
      parsed.parent_of(parameter) is Some(parent) &&
      physical_equal(parent, function_value),
    )
    assert_true(
      parsed.parent_of(default_value) is Some(parent) &&
      physical_equal(parent, parameter),
    )
    function_value = default_value
  }
  assert_true(
    function_value.kind == NumericLiteral && function_value.value == Some("0"),
  )
}

///|
test "module detection receives both trees for top-level await" {
  let calls : Array[@tsparser.ModuleDetectionInput] = []
  let text = "await(f());\nconst value = 0;"
  let parsed = @tsparser.parse_source_file(
    "src/../test.mts",
    text,
    implied_node_format=99,
    set_parent_nodes=true,
    set_external_module_indicator=input => {
      calls.push(input)
      if input.statements.nodes.get(0) is Some(statement) {
        @tsparser.ExternalModuleNode(statement)
      } else {
        @tsparser.NotExternalModule
      }
    },
  )
  guard calls is [before, after] &&
    before.statements.nodes.get(0) is Some(initial) &&
    initial.children is [Single(call)] &&
    after.statements.nodes.get(0) is Some(reparsed) &&
    reparsed.children is [Single(await_expression)] &&
    parsed.metadata.external_module_indicator is Some(module_node) else {
    fail("module detection before and after reparsing")
  }
  assert_true(
    before.file_name == "test.mts" && before.implied_node_format == Some(99),
  )
  assert_true(after.text == text && after.implied_node_format == Some(99))
  assert_true(
    !physical_equal(before.root, after.root) &&
    physical_equal(after.root, parsed.root),
  )
  assert_true(
    call.kind == CallExpression && await_expression.kind == AwaitExpression,
  )
  assert_true(
    parsed.metadata.is_external_module && physical_equal(module_node, reparsed),
  )

  let updated = @tsparser.update_source_file(
    parsed,
    "await(f());\nconst value = 10;",
    { start: text.length() - 2, length: 1, new_length: 2, },
  )
  assert_true(calls.length() > 2 && updated.metadata.is_external_module)
  assert_true(updated.metadata.implied_node_format == Some(99))
}

///|
test "deep type continuations and parents across MoonBit targets" {
  let text = "type T = " +
    "(".repeat(400) +
    "A[".repeat(400) +
    "() => ".repeat(400) +
    "number" +
    "]".repeat(400) +
    ")".repeat(400) +
    ";"
  let parsed = @tsparser.parse_source_file(
    "deep.ts",
    text,
    set_parent_nodes=true,
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] &&
    statements.nodes is [declaration] &&
    declaration.children is [Single(_), Single(annotation)] else {
    fail("type alias with a nested annotation")
  }
  let mut current = annotation
  let kinds : Array[@tsparser.SyntaxKind] = [
    ParenthesizedType,
    IndexedAccessType,
    FunctionType,
  ]
  for kind in kinds {
    for _ in 0..<400 {
      assert_true(current.kind == kind)
      guard current.children.last() is Some(Single(inner)) else {
        fail("nested type operand")
      }
      assert_true(
        parsed.parent_of(inner) is Some(parent) &&
        physical_equal(parent, current),
      )
      current = inner
    }
  }
  assert_true(current.kind == NumberKeyword)
}

///|
test "nested JSX attributes and child expressions across MoonBit targets" {
  let text = "const v = " +
    "<N a={<M>{".repeat(250) +
    "x" +
    "}</M>} />".repeat(250) +
    "; let tail = 1;"
  let parsed = @tsparser.parse_source_file(
    "deep.tsx",
    text,
    set_parent_nodes=true,
  )
  assert_true(parsed.diagnostics.is_empty())
  guard parsed.root.children is [List(statements), Single(_)] &&
    statements.nodes is [first, tail] &&
    first.children is [Single(declarations)] &&
    declarations.children is [List(list)] &&
    list.nodes is [declaration] &&
    declaration.children is [Single(_), Single(initializer)] else {
    fail("JSX initializer followed by a normal statement")
  }
  assert_true(tail.kind == VariableStatement)
  let mut outer = initializer
  for _ in 0..<250 {
    guard outer.children is [Single(_), Single(attributes)] &&
      attributes.children is [List(attributes_list)] &&
      attributes_list.nodes is [attribute] &&
      attribute.children is [Single(_), Single(attribute_expression)] &&
      attribute_expression.children is [Single(element)] &&
      element.children is [Single(_), List(children), Single(_)] &&
      children.nodes is [child_expression] &&
      child_expression.children is [Single(inner)] else {
      fail("JSX element in an attribute expression and a JSX child expression")
    }
    assert_true(
      outer.kind == JsxSelfClosingElement && element.kind == JsxElement,
    )
    assert_true(
      parsed.parent_of(element) is Some(parent) &&
      physical_equal(parent, attribute_expression),
    )
    assert_true(
      parsed.parent_of(inner) is Some(parent) &&
      physical_equal(parent, child_expression),
    )
    outer = inner
  }
  assert_true(outer.kind == Identifier && outer.value == Some("x"))
}
