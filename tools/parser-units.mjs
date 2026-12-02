import assert from "node:assert";
import { createHash } from "node:crypto";
import { join } from "node:path";
import { runInNewContext } from "node:vm";
import { readSource } from "./corpus.mjs";

function* descendants(ts, node) {
  yield node;
  const children = [];
  ts.forEachChild(node, child => {
    children.push(child);
  });
  for (const child of children) yield* descendants(ts, child);
}

function upstreamUnit(ts, directory, name) {
  return ts.createSourceFile(name, readSource(join(directory, name)), ts.ScriptTarget.Latest, true);
}

function* jsonRecoveryUnits(ts, directory) {
  const file = upstreamUnit(ts, directory, "jsonParserRecovery.ts");
  for (const node of descendants(ts, file)) {
    if (!ts.isCallExpression(node) || !ts.isIdentifier(node.expression) ||
      node.expression.text !== "parsesToValidSourceFileWithErrors") continue;
    const [title, text] = node.arguments;
    if (!title || !text || !ts.isStringLiteral(title) || !ts.isStringLiteralLike(text)) {
      throw new Error("Unrecognized upstream JSON parser unit");
    }
    const name = title.text.replace(/[^\w-]/g, "_") + ".json";
    yield {
      id: "parserunits/jsonParserRecovery/" + name,
      units: [{ name, text: text.text, rawJson: true }],
    };
  }
}

function* regexpRecoveryUnits(ts, directory) {
  const file = upstreamUnit(ts, directory, "regExpScannerRecovery.ts");
  const initializer = new Map();
  for (const node of descendants(ts, file)) {
    if (ts.isVariableDeclaration(node) && ts.isIdentifier(node.name) &&
      node.initializer && ts.isArrayLiteralExpression(node.initializer)) {
      initializer.set(node.name.text, node.initializer.elements);
    }
  }
  const cases = initializer.get("testCases");
  const whitespaces = initializer.get("whiteSpaceSequences");
  const sources = initializer.get("sources");
  if (!cases?.length || !whitespaces?.length || !sources?.length) {
    throw new Error("Unrecognized upstream regular expression recovery units");
  }
  for (const [caseIndex, regex] of cases.entries()) {
    for (const [spaceIndex, whitespace] of whitespaces.entries()) {
      for (const [sourceIndex, source] of sources.entries()) {
        if (!ts.isStringLiteral(regex) || !ts.isStringLiteral(whitespace) ||
          !ts.isTemplateExpression(source) || source.templateSpans.length !== 1 ||
          source.templateSpans[0].expression.getText(file) !== "testCaseWithWhiteSpaces") {
          throw new Error("Unrecognized upstream regular expression recovery fixture");
        }
        const text = source.head.text + regex.text + whitespace.text + source.templateSpans[0].literal.text;
        const name = [caseIndex, spaceIndex, sourceIndex].join("-") + ".ts";
        yield { id: "parserunits/regExpScannerRecovery/" + name, units: [{ name, text }] };
      }
    }
  }
}

function* jsDocUnits(ts, directory) {
  const file = upstreamUnit(ts, directory, "jsDocParsing.ts");
  for (const node of descendants(ts, file)) {
    if (!ts.isCallExpression(node)) continue;
    if (ts.isIdentifier(node.expression) && node.expression.text === "describe") {
      const [title, callback] = node.arguments;
      if (!ts.isStringLiteral(title) || !["TypeExpressions", "DocComments"].includes(title.text)) continue;
      const isolated = title.text === "TypeExpressions" ? "type" : "comment";
      for (const call of descendants(ts, callback)) {
        if (!ts.isCallExpression(call) || !ts.isIdentifier(call.expression) ||
          !["parsesCorrectly", "parsesIncorrectly"].includes(call.expression.text)) continue;
        const [name, text] = call.arguments;
        if (!name || !text || !ts.isStringLiteral(name) || !ts.isStringLiteralLike(text)) {
          throw new Error("Unrecognized upstream JSDoc parser unit");
        }
        yield {
          id: `parserunits/jsDocParsing/${title.text}/${call.expression.text}/${name.text}`,
          units: [{ name: "file.js", text: text.text, isolated, target: ts.ScriptTarget.Latest }],
        };
      }
    } else if (ts.isPropertyAccessExpression(node.expression) &&
      node.expression.expression.getText(file) === "ts") {
      const method = node.expression.name.text;
      const [first, second] = node.arguments;
      if (method === "parseIsolatedJSDocComment" && ts.isStringLiteralLike(first)) {
        yield {
          id: "parserunits/jsDocParsing/parseIsolatedJSDocComment/" + node.getStart(file),
          units: [{ name: "file.js", text: first.text, isolated: "comment", target: ts.ScriptTarget.Latest }],
        };
      } else if (method === "createSourceFile") {
        if (!ts.isStringLiteral(first)) throw new Error("Unrecognized filename in upstream JSDoc unit");
        let input = second;
        if (ts.isIdentifier(input)) {
          const scope = ts.findAncestor(node, ts.isBlock);
          const variable = [...descendants(ts, scope)].find(part => ts.isVariableDeclaration(part) &&
            ts.isIdentifier(part.name) && part.name.text === second.text);
          input = variable?.initializer;
        }
        if (!input || !ts.isStringLiteralLike(input)) throw new Error("Unrecognized source in upstream JSDoc unit");
        yield {
          id: "parserunits/jsDocParsing/createSourceFile/" + node.getStart(file),
          units: [{ name: first.text, text: input.text, target: ts.ScriptTarget.ES5 }],
        };
      }
    }
  }
}

function* skipJsDocUnits(ts, directory) {
  const file = upstreamUnit(ts, directory, "skipJSDocParsing.ts");
  for (const node of descendants(ts, file)) {
    if (!ts.isCallExpression(node) || !ts.isIdentifier(node.expression) || node.expression.text !== "diffSourceFiles") continue;
    const [title, text] = node.arguments;
    if (!title || !text || !ts.isStringLiteral(title) || !ts.isStringLiteralLike(text)) {
      throw new Error("Unrecognized upstream JSDoc parsing mode unit");
    }
    const units = [];
    for (const docMode of [0, 1, 2, 3]) {
      for (const suffix of ["ts", "js"]) {
        units.push({ name: `mode-${docMode}.${suffix}`, text: text.text, docMode, target: ts.ScriptTarget.ESNext });
      }
    }
    yield { id: "parserunits/skipJSDocParsing/" + title.text, units };
  }
}

function* incrementalEditUnits(ts, directory) {
  const file = upstreamUnit(ts, directory, "incrementalParser.ts");
  const digest = createHash("sha256").update(file.text.replaceAll("\r\n", "\n")).digest("hex");
  if (digest !== "5bdf35d9223f9d02cb7672d1fb8fbca73b5db9aff8f5a5984c62c807418f83ac") {
    throw new Error("Expected TypeScript v6.0.3 incrementalParser.ts");
  }
  const compare = file.statements.find(node => ts.isFunctionDeclaration(node) && node.name?.text === "compareTrees");
  if (!compare?.body) throw new Error("Unrecognized upstream incremental parser unit");
  // Execute the pinned fixture's edit generators with a hook at the point
  // where they hand an old snapshot, a new snapshot, and an edit to the parser.
  const body = "{ return captureEdit(oldText, newText, textChangeRange, oldTree); }";
  const source = file.text.slice(0, compare.body.getStart(file)) + body + file.text.slice(compare.body.end);
  const compiled = ts.transpileModule(source, {
    compilerOptions: { target: ts.ScriptTarget.ES2022, module: ts.ModuleKind.CommonJS },
    fileName: file.fileName,
  }).outputText;
  const tests = [];
  const suites = [];
  let edits;
  function captureEdit(oldText, newText, change, oldTree) {
    const previous = ts.getSnapshotText(oldText);
    const text = ts.getSnapshotText(newText);
    edits.push({ text, edit: { previous, change } });
    oldTree ??= ts.createLanguageServiceSourceFile("", oldText, ts.ScriptTarget.Latest, ".", true);
    const version = oldTree.version + ".";
    const newTree = ts.createLanguageServiceSourceFile("", newText, ts.ScriptTarget.Latest, version, true);
    const incrementalNewTree = ts.updateLanguageServiceSourceFile(oldTree, newText, version, change);
    return { oldTree, newTree, incrementalNewTree };
  }
  runInNewContext(compiled, {
    assert,
    captureEdit,
    exports: {},
    require(path) {
      if (path === "../_namespaces/ts.js") return ts;
      throw new Error("Unexpected import from incremental parser fixture: " + path);
    },
    describe(name, callback) {
      suites.push(name);
      callback();
      suites.pop();
    },
    it(name, callback) {
      tests.push({ name: [...suites.slice(1), name].join("/"), callback });
    },
  }, { filename: file.fileName });
  for (const [index, test] of tests.entries()) {
    edits = [];
    test.callback();
    if (!edits.length) throw new Error("No edits produced by " + test.name);
    const units = edits.map((edit, editIndex) => ({
      name: "edit-" + (index + 1) + "-" + (editIndex + 1) + ".ts",
      ...edit,
    }));
    yield { id: "parserunits/incrementalParser/" + test.name, units };
  }
}

export function* parserUnits(ts, upstream) {
  const directory = join(upstream, "src", "testRunner", "unittests");
  yield* jsonRecoveryUnits(ts, directory);
  yield* regexpRecoveryUnits(ts, directory);
  yield* incrementalEditUnits(ts, directory);
  yield* jsDocUnits(ts, directory);
  yield* skipJsDocUnits(ts, directory);
  yield {
    id: "parserunits/sourceFileMetadata/fileNames",
    units: [
      "./src/../file.ts",
      "../lib/../../file.d.ts",
      "src/././file.d.custom.ts",
      "lib.d.ts/../file.ts",
      "C:\\workspace\\..\\file.JSX",
      "c:/./../lib.d.mts",
      "\\\\server\\folder\\..\\file.TSX",
      "/////file.ts",
      "https://example.com/path//../file.mjs",
      "https://server.d.custom.ts",
      "file:///C%3a/foo/../../file.d.cts",
      "file://localhost/c:/./../../config.JSON",
    ].map(name => ({
      name,
      text: name.endsWith("JSON") ? "{}" : '/// <reference no-default-lib="true" />\nconst value = 1;',
    })),
  };
  yield {
    id: "parserunits/sourceFileMetadata/jsonFileNames",
    units: [
      { name: "src/../data.json", text: "{}", rawJson: true },
      { name: "src/../data.ts", text: "{}", target: ts.ScriptTarget.JSON },
    ],
  };
  yield {
    id: "parserunits/topLevelAwait/computedMethodName",
    units: [{
      name: "await.ts",
      text: "export {}; const value = ({ [await](){return await} });",
    }],
  };
  const esm = ts.ModuleKind.ESNext;
  const cjs = ts.ModuleKind.CommonJS;
  const awaitCall = "await(f());\nconst value = 0;";
  yield {
    id: "parserunits/sourceFileMetadata/moduleOptions",
    units: [
      { name: "format-only.mts", text: awaitCall, impliedNodeFormat: esm },
      { name: "forced.ts", text: awaitCall, externalModuleMode: 1 },
      { name: "suppressed.ts", text: "export {};\n" + awaitCall, externalModuleMode: 2 },
      { name: "custom-node.ts", text: awaitCall, externalModuleMode: 3 },
      { name: "empty.ts", text: "", externalModuleMode: 3 },
      { name: "condition-esm.ts", text: awaitCall, impliedNodeFormat: esm, externalModuleMode: 4 },
      { name: "condition-cjs.ts", text: awaitCall, impliedNodeFormat: cjs, externalModuleMode: 4 },
      { name: "condition-cjs-with-export.ts", text: "export {};\n" + awaitCall, impliedNodeFormat: cjs, externalModuleMode: 4 },
      { name: "reclassified.ts", text: awaitCall, impliedNodeFormat: esm, externalModuleMode: 5 },
      { name: "ambient.d.ts", text: awaitCall, impliedNodeFormat: esm, externalModuleMode: 1 },
      { name: "mode.json", text: "{}", impliedNodeFormat: esm, externalModuleMode: 1 },
      { name: "target.ts", text: "{}", target: ts.ScriptTarget.JSON, impliedNodeFormat: cjs, externalModuleMode: 1 },
    ],
  };
  yield {
    id: "parserunits/sourceFileMetadata/incrementalModuleOptions",
    units: [3, 4, 5].map(externalModuleMode => ({
      name: `incremental-module-${externalModuleMode}.ts`,
      text: awaitCall.replace("0", "100"),
      externalModuleMode,
      impliedNodeFormat: esm,
      edit: {
        previous: awaitCall,
        change: { span: { start: awaitCall.indexOf("0"), length: 1 }, newLength: 3 },
      },
    })),
  };
  yield {
    id: "parserunits/propertySignature/initializerContexts",
    units: [
      { name: "interface-property.ts", text:
        "async function* f() { interface I { x = await(f()); y = yield(g()); } "
        + "class C { x = await(f()); y = yield(g()); } }" },
      { name: "interface-recovery.ts", text:
        "async function* f(){ interface I { new ({ x = (\u0024{1}), [n]: t = f() }, [a, ...b]): T; } }" },
    ],
  };
  yield {
    id: "parserunits/objectSpread/missingComma",
    units: [{ name: "spread.ts", text: "const object = { a: 1 ...rest };" }],
  };
  yield {
    id: "parserunits/tupleType/recoverNestedLabels",
    units: [
      { name: "tuple.ts", text: "type T = [a?: b?: C, ...D[], E?];" },
      { name: "tuple-call.ts", text: "const p = f<[a?: b?: C, ...D[], E?]>(x);" },
      { name: "tuple-doc.js", text: "/** @type {[a?: b?: C, ...D[], E?]} */\nvar x;" },
    ],
  };
  yield {
    id: "parserunits/jsDocParsing/missingTypeClosingBrace",
    units: [
      { name: "type.js", text: "/** @type {string */\nvar x;" },
      { name: "return.js", text: "/** @return {function({key:} */\nfunction f() {}" },
      { name: "satisfies.js", text: "/** @satisfies {() => */\nvar x;" },
    ],
  };
  yield {
    id: "parserunits/jsDocParsing/hyphenatedImportIdentifier",
    units: [
      { name: "style.d.ts", text: "/** URL specified by the @import at-rule.\n *\n * [Reference](https://example.com/)\n */\ndeclare const url: string;" },
      { name: "import.js", text: "/** @import html-parser from 'module' */\nconst x = 0;" },
    ],
  };
  yield {
    id: "parserunits/jsx/adjacentMissingName",
    units: [{ name: "adjacent.tsx", text: "const value = <A /> <[T]>(x);" }],
  };
  yield {
    id: "parserunits/isolatedEntityName",
    units: ["", "x", "  N . /* note */ x", "new.await.class", "𐐀.α",
      "\\u{61}wait.N", "await.await", "A.", ".x", "x..y", "x.#y",
      "#x", "x y", "A< B >", "x;"].flatMap(text =>
        [ts.ScriptTarget.ES5, ts.ScriptTarget.Latest].map(target => ({
          name: "file.js", text, isolated: "entity", target,
        }))),
  };
}

export function* parserStressUnits() {
  const cases = [
    ["parentheses-128", "const value = " + "(".repeat(128) + "x" + ")".repeat(128) + ";"],
    ["parentheses-200", "const value = " + "(".repeat(200) + "x" + ")".repeat(200) + ";"],
    ["parentheses-with-suffixes", "const value = " + "(".repeat(240) + "x" + ").m(1) ?? y".repeat(239) + ");"],
    ["parentheses-missing-close", "const value = " + "(".repeat(240) + "x" + ")".repeat(239) + ";"],
    ["parentheses-binary-operands", "const value = " + "(0 + ".repeat(240) + "x" + ")".repeat(240) + ";"],
    ["object-literal-values", "const value = " + "{ child: ".repeat(240) + "x" + " }".repeat(240) + ";"],
    ["object-literal-missing-close", "const value = " + "{ child: ".repeat(240) + "x" + " }".repeat(239) + ";"],
    ["array-literal-elements", "const value = " + "[1, ".repeat(240) + "x" + "]".repeat(240) + ";"],
    ["mixed-object-array-parentheses", "const value = " + "({x: [0, ".repeat(130) + "x" + "]})".repeat(130) + ";"],
    ["call-arguments-360", "const value = " + "f(0, ".repeat(360) + "x" + ")".repeat(360) + ";"],
    ["call-arguments-missing-close", "const value = " + "f(".repeat(360) + "x" + ")".repeat(359) + ";"],
    ["element-indices-300", "const value = " + "a?.[".repeat(300) + "x" + "]".repeat(300) + ";"],
    ["new-expressions-700", "const value = " + "new ".repeat(700) + "T();"],
    ["mixed-call-element-object", "const value = " + "f({x:a[(".repeat(120) + "x" + ")]})".repeat(120) + ";"],
    ["computed-property-names", "const value = " + "{[".repeat(240) + "x" + "]: y }".repeat(240) + ";"],
    ["template-substitutions", "const value = " + "`a${".repeat(240) + "x" + "}b`".repeat(240) + ";"],
    ["tagged-template-substitutions", "const value = " + "tag<T>`a${f(".repeat(140) + "x" + ")}b`".repeat(140) + ";"],
    ["tagged-template-missing-close", "const value = " + "tag`a${".repeat(240) + "x" + "}b`".repeat(239) + ";"],
    ["conditional-consequents-450", "const value = " + "x ? ".repeat(450) + "y" + " : z".repeat(450) + ";"],
    ["arrow-bodies-600", "const value = " + "x => ".repeat(600) + "x;"],
    ["typed-arrow-bodies-450", "const value = " + "async (x: T): T => ".repeat(450) + "x;"],
    ["jsx-elements-450", "const value = " + "<N>".repeat(450) + "{x}" + "</N>".repeat(450) + ";", "tsx"],
    ["jsx-elements-and-fragments", "const value = " + "<> <N>".repeat(225) + "x" + "</N></>".repeat(225) + ";", "tsx"],
    ["jsx-misplaced-closing-element", "const value = " + "<N>".repeat(448) + "<B><C></B>" + "</N>".repeat(448) + ";", "tsx"],
    ["jsx-adjacent-elements-450", "const value = " + "<N />".repeat(450) + ";", "tsx"],
    ["jsx-child-expressions-400", "const v = " + "<N>{".repeat(400) + "x" + "}</N>".repeat(400) + ";", "tsx"],
    ["jsx-child-arrays-400", "const v = " + "<N>{[".repeat(400) + "x" + "]}</N>".repeat(400) + ";", "tsx"],
    ["jsx-attribute-expressions-400", "const v = " + "<N x={".repeat(400) + "x" + "} />".repeat(400) + ";", "tsx"],
    ["jsx-attribute-elements-400", "const v = " + "<N x=".repeat(400) + "<Q/>" + " />".repeat(400) + ";", "tsx"],
    ["jsx-spread-attributes-400", "const v = " + "<N {...".repeat(400) + "x" + "} />".repeat(400) + ";", "tsx"],
    ["jsx-type-computed-names-200", "const v = " + "<N<{ [".repeat(200) + "x" + "]: T }> />".repeat(200) + ";", "tsx"],
    ["jsx-mixed-attributes-and-text", "const v = " + '<N a="text" b={<M>{'.repeat(200)
      + "x" + "}</M>}> tail </N>".repeat(200) + ";", "tsx"],
    ["jsx-expression-missing-close", "const v = " + "<N>{".repeat(350) + "<M>{a</M>"
      + "}</N>".repeat(350) + ";", "tsx"],
    ["generic-types-400", "type T = " + "Box<".repeat(400) + "T" + ">".repeat(400) + ";"],
    ["generic-types-with-suffixes", "type T = " + "Ns.Box<".repeat(200) + "T" + "[] & A | B, U>".repeat(200) + ";"],
    ["generic-types-later-arguments", "type T = " + "Box<number, Ns.X, ".repeat(400) + "T" + ">".repeat(400) + ";"],
    ["generic-types-missing-close", "type T = " + "Box<".repeat(400) + "T" + ">".repeat(399) + ";"],
    ["type-operators-1200", "type T = " + "keyof readonly unique ".repeat(400) + "A;"],
    ["deep-type-parentheses-400", "type T = " + "(".repeat(400) + "number" + ")".repeat(400) + ";"],
    ["deep-type-parentheses-missing-close", "type T = " + "(".repeat(400) + "number" + ")".repeat(399) + "; let x = 0;"],
    ["deep-type-function-returns-400", "type T = " + "() => ".repeat(400) + "number;"],
    ["deep-type-constructor-returns-400", "type T = " + "new () => ".repeat(400) + "number;"],
    ["deep-type-object-400", "type T = " + "{ x: ".repeat(400) + "number" + " }".repeat(400) + ";"],
    ["deep-type-mapped-400", "type T = " + "{ [K in Keys]: ".repeat(400) + "number" + " }".repeat(400) + ";"],
    ["deep-type-tuple-400", "type T = " + "[1, ".repeat(400) + "number" + "]".repeat(400) + ";"],
    ["deep-type-query-400", "type T = " + "typeof X<".repeat(400) + "number" + ">".repeat(400) + ";"],
    ["deep-type-import-400", "type T = " + "import(".repeat(400) + '"p"' + ")".repeat(400) + ";"],
    ["deep-type-template-400", "type T = " + "`x${".repeat(400) + "T" + "}y`".repeat(400) + ";"],
    ["deep-type-index-400", "type T = " + "T[".repeat(400) + "number" + "]".repeat(400) + ";"],
    ["deep-type-conditional-true-400", "type T = " + "X extends Y ? ".repeat(400) + "number" + " : Z".repeat(400) + ";"],
    ["deep-type-conditional-false-400", "type T = " + "X extends Y ? Z : ".repeat(400) + "number;"],
    ["deep-type-signature-parameters-400", "type T = " + "((x: ".repeat(400) + "number" + ") => R)".repeat(400) + ";"],
    ["deep-type-parameter-defaults-400", "type T = " + "(<T = ".repeat(400) + "number" + ">() => R)".repeat(400) + ";"],
    ["deep-type-jsdoc-functions-400", "type T = " + "function(string): ".repeat(400) + "number;"],
    ["deep-type-jsdoc-prefix-400", "type T = " + "!".repeat(400) + "number;"],
    ["deep-type-method-returns-400", "type T = " + "{ m(): ".repeat(400) + "number" + " }".repeat(400) + ";"],
    ["deep-type-method-parameter-defaults-400", "type T = " + "{ m<T = ".repeat(400) + "number" + ">(): void }".repeat(400) + ";"],
    ["deep-type-cast-member-names-400", "const v = " + "x as { [".repeat(400) + "x" + "]: T }".repeat(400) + ";"],
    ["deep-type-assertion-member-names-400", "const v = " + "<{ [".repeat(400) + "x" + "]: T }>x".repeat(400) + ";"],
    ["deep-type-call-arguments-400", "const v = " + "f<{ [".repeat(400) + "x" + "]: T }>()".repeat(400) + ";"],
    ["deep-type-optional-call-arguments-400", "const v = " + "f?.<{ [".repeat(400) + "x" + "]: T }>()".repeat(400) + ";"],
    ["deep-type-alias-member-names-200", "(function(){ type T = { [".repeat(200) + "0" + "]: Y }; })".repeat(200) + ";"],
    ["unary-expressions-1000", "const value = " + "!".repeat(1000) + "x;"],
    ["block-statements-512", "{".repeat(512) + "x;" + "}".repeat(512)],
    ["block-statements-missing-close", "let x = 0; " + "{ x++; ".repeat(512) + "return; " + "}".repeat(511)],
    ["function-declarations-450", "function f(){".repeat(450) + "x();" + "}".repeat(450)],
    ["function-declarations-missing-close", "function f(){".repeat(450) + "x();" + "}".repeat(449)],
    ["function-contexts-450",
      "async function f(){ await x; function* g(){ yield x; function h(){ ".repeat(150)
      + "return 0;" + "} yield h; } await g; }".repeat(150)],
    ["function-expressions-in-return-values",
      "const value = " + "function f(){ return ".repeat(350) + "0" + "; }".repeat(350) + ";"],
    ["function-parameter-defaults-400",
      "const f = " + "function f(x = ".repeat(400) + "0" + ") {}".repeat(400) + ";"],
    ["arrow-parameter-defaults-400",
      "const f = " + "(x = ".repeat(400) + "0" + ") => 0".repeat(400) + ";"],
    ["async-generator-parameter-defaults-400",
      "const f = " + ("async function* f(a = await q, b = yield q, c = "
        + "function g(c = ".repeat(99)).repeat(4)
      + "0" + (") {}".repeat(99) + ") { yield c; }").repeat(4) + ";"],
    ["method-parameter-binding-defaults-400",
      "const value = " + ("{ m({ x = " + "function f(x = ".repeat(3)).repeat(100)
      + "0" + (") {}".repeat(3) + " } = {}) {} }").repeat(100) + ";"],
    ["index-signature-parameter-defaults-400",
      "const value = " + "class { [k: string = ".repeat(400) + "0" + "]: number; }".repeat(400) + ";"],
    ["function-parameter-defaults-missing-closure",
      "const f = " + "function f(x = ".repeat(400) + "0" + ") {}".repeat(399) + ";"],
    ["arrow-functions-with-block-bodies",
      "const value = " + "() => { return ".repeat(350) + "0" + "; }".repeat(350) + ";"],
    ["functions-in-variable-initializers",
      "const value = " + "function f(){ const x = ".repeat(350) + "0" + ", y = x; return y; }".repeat(350) + ";"],
    ["object-methods-in-return-values",
      "const value = " + "{ async *[m](){ await x; yield x; return ".repeat(300) + "0"
      + "; } }".repeat(300) + ";"],
    ["object-accessors-in-return-values",
      "const value = " + "{ get m(){ return ".repeat(300) + "0" + "; } }".repeat(300) + ";"],
    ["array-bindings-500", "const " + "[".repeat(500) + "x" + "]".repeat(500) + " = [];"],
    ["mixed-binding-patterns-450",
      "function f(" + "{ [k]: [, ".repeat(225) + "x = 0"
      + ", ...tail,] = [], fallback = 0, }".repeat(225) + ") {}"],
    ["missing-nested-binding-closures", "const " + "{ value: [".repeat(225) + "value"],
    ["class-methods-400", "class C { m(){ ".repeat(400) + "f();" + "} }".repeat(400)],
    ["class-static-blocks-400", "class C { static { await x; ".repeat(400) + "f();" + "} }".repeat(400)],
    ["class-constructors-400", "class C { constructor(){ ".repeat(400) + "f();" + "} }".repeat(400)],
    ["class-property-initializers-400", "const value = " + "class { p = ".repeat(400) + "0" + "; }".repeat(400) + ";"],
    ["class-accessors-400", "const value = " + "class { get p(){ return ".repeat(400) + "0" + "; } }".repeat(400) + ";"],
    ["class-computed-members-400", "const value = " + "class { [".repeat(400) + "x" + "] = 1; }".repeat(400) + ";"],
    ["class-heritage-expressions-400", "const value = " + "class extends ".repeat(400) + "Base" + " {}".repeat(400) + ";"],
    ["class-members-missing-closures", "class C { m(){ ".repeat(400) + "f();" + "} }".repeat(399)],
    ["mixed-control-and-function-bodies",
      "function f(){ label: for(;;) if(x) try { switch(y){ case z: while(w) { ".repeat(150)
      + "return;" + "} } } catch({message}) { throw message; } else {} }".repeat(150)],
    ["dotted-namespace-500", "namespace " + "N.".repeat(499) + "N { export const x = 0; }"],
    ["nested-namespace-450", "namespace N { ".repeat(450) + "export const x = 0;" + " }".repeat(450)],
    ["if-statements-450", "if (x) ".repeat(450) + "f();" + "else g();".repeat(450)],
    ["else-if-statements-450", "if (x) f(); else ".repeat(450) + "g();"],
    ["functions-in-if-conditions-400", "if (function f(){ ".repeat(400) + ";" + "}) f();".repeat(400)],
    ["functions-in-do-conditions-400", "do ; while (function f(){ ".repeat(400) + ";" + "});".repeat(400)],
    ["functions-in-switch-cases-400", "switch (x) { case function f(){ ".repeat(400) + ";" + "}: break; }".repeat(400)],
    ["functions-in-switch-and-with-expressions-400",
      "switch (function f(){ with(function g(){ ".repeat(200) + ";" + "}) g(); }) {}".repeat(200)],
    ["functions-in-for-initializers-400",
      "for (let x = function f(){ ".repeat(400) + ";" + "}; ; ) ;".repeat(400)],
    ["functions-in-for-in-of-and-condition-420",
      "for (const x in function f(){ for (const y of function g(){ for (; function h(){ ".repeat(140)
      + ";" + "};) ; }) ; }) ;".repeat(140)],
    ["functions-in-for-update-and-while-conditions-400",
      "for (;; function f(){ while (function g(){ ".repeat(200) + ";" + "}) ; }) ;".repeat(200)],
    ["functions-in-catch-initializers-400",
      "try {} catch (x = function f(){ ".repeat(400) + ";" + "}) {}".repeat(400)],
    ["left-associative-expression-16384", "const value = x" + "+x".repeat(16384) + ";"],
    ["exponentiation-1200", "const value = x" + " ** x".repeat(1200) + ";"],
    ["assignment-1000", "const value = " + "x = ".repeat(1000) + "x;"],
    ["conditional-alternatives-600", "const value = " + "x ? y : ".repeat(600) + "z;"],
    ["optional-chain-non-null-600", "const value = x?.y" + "!".repeat(600) + ".z();"],
    ["nested-json-values", '{"child": ['.repeat(300) + "0" + "]}".repeat(300), "json"],
    ["nested-json-diagnostic-order", "{'child': [".repeat(240) + "value" + "]}".repeat(240), "json"],
  ];
  for (const [name, text, extension = "ts"] of cases) {
    yield { id: "parserstress/" + name, units: [{ name: name + "." + extension, text }] };
  }
}
