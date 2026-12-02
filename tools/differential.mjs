import { existsSync, readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { parseArgs } from "node:util";
import { basename, dirname, join, relative, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { deflateRawSync, inflateRawSync } from "node:zlib";
import { parserStressUnits, parserUnits } from "./parser-units.mjs";
import { parserGeneratedUnits } from "./generated-parser-units.mjs";
import { compilerUnits, fixtureTargets, fourSlashUnits, readSource, sourceName, walk } from "./corpus.mjs";

const { values: options, positionals: inputs } = parseArgs({
  allowPositionals: true,
  allowNegative: true,
  options: {
    upstream: { type: "string" },
    typescript: { type: "string", default: "typescript" },
    bridge: { type: "string", default: "_build/js/release/build/tools/bridge/bridge.js" },
    suites: { type: "string", default: "compiler,conformance,transpile,project,projects,fourslash,unittests,parserunits,parserstress,declarations,compilersource" },
    filter: { type: "string" },
    shard: { type: "string", default: "0/1" },
    mode: { type: "string", default: "parse" },
    target: { type: "string", default: "Latest" },
    jsdoc: { type: "string", default: "all" },
    parents: { type: "boolean" },
    statistics: { type: "boolean" },
    "profile": { type: "boolean" },
    limit: { type: "string" },
    "max-details": { type: "string", default: "12" },
  },
});
if (!options.upstream && !inputs.length) throw new Error("Pass --upstream or explicit source files");
if (options.mode !== "parse" && options.mode !== "scan") throw new Error("Expected --mode parse or scan");
if (options.statistics && options.mode !== "parse") throw new Error("--statistics requires parse mode");
const compareStatistics = options.mode === "parse" && options.statistics !== false;

const require = createRequire(join(process.cwd(), "package.json"));
const compilerPath = require.resolve(options.typescript.startsWith(".") ? resolve(options.typescript) : options.typescript);
const ts = require(compilerPath);
if (ts.version !== "6.0.3") throw new Error("Expected official TypeScript 6.0.3, received " + ts.version);
const scriptTargets = new Map(Object.entries(ts.ScriptTarget)
  .filter(([, value]) => typeof value === "number")
  .map(([name, value]) => [name.toLowerCase(), value]));
scriptTargets.set("es6", ts.ScriptTarget.ES2015);
const useFixtureTargets = options.target.toLowerCase() === "fixture";
const compilerTargetOptions = ts.optionDeclarations.find(option => option.name === "target").type;
let invalidTargetDirectives = 0;
function fixtureScriptTargets(names) {
  const selected = new Set();
  const excluded = new Set();
  for (const name of names) {
    const key = name.toLowerCase();
    if (key === "*") {
      for (const target of compilerTargetOptions.values()) selected.add(target);
      continue;
    }
    const option = compilerTargetOptions.get(key.startsWith("-") ? key.slice(1) : key);
    if (option === undefined) {
      invalidTargetDirectives++;
    } else if (key.startsWith("-")) {
      excluded.add(option);
    } else {
      selected.add(option);
    }
  }
  return [...selected].filter(target => !excluded.has(target));
}
function scriptTarget(name) {
  const target = scriptTargets.get(name.toLowerCase());
  if (target === undefined) throw new Error("Unknown ScriptTarget " + name);
  return target;
}
const defaultTarget = useFixtureTargets ? ts.ScriptTarget.Latest : scriptTarget(options.target);
const jsDocMode = new Map([["all", 0], ["none", 1], ["type-errors", 2], ["type-info", 3]]).get(options.jsdoc);
if (jsDocMode === undefined) throw new Error("Expected --jsdoc all, none, type-errors, or type-info");
const setParentNodes = options.parents ?? false;
const statisticsFields = ["nodeCount", "identifierCount", "identifiers"];
async function loadBridge(path) {
  if (!path.endsWith(".wasm")) return import(pathToFileURL(resolve(path)).href);
  const module = new WebAssembly.Module(readFileSync(path), {
    builtins: ["js-string"],
    importedStringConstants: "_",
  });
  return new WebAssembly.Instance(module).exports;
}
const moon = await loadBridge(options.bridge);
const childFieldSchemas = new Map();
let namedFieldsVerified = false;
if (options.mode === "parse") {
  for (let id = 0; id < ts.SyntaxKind.Count; id++) {
    const schema = moon.childFieldSchema(id);
    if (schema) childFieldSchemas.set(id, schema.split(","));
  }
  if (options.upstream) {
    const parserFile = join(options.upstream, "src", "compiler", "parser.ts");
    if (existsSync(parserFile)) {
      verifyChildFieldSchemas(parserFile);
      namedFieldsVerified = true;
      globalThis.gc?.();
    }
  }
}
const filter = options.filter ? new RegExp(options.filter) : null;
const shardMatch = /^(\d+)\/([1-9]\d*)$/.exec(options.shard);
if (!shardMatch || Number(shardMatch[1]) >= Number(shardMatch[2])) {
  throw new Error("Expected --shard INDEX/COUNT with 0 <= INDEX < COUNT");
}
const [, shard, shardCount] = shardMatch.map(Number);
const maxDetails = Number(options["max-details"]);
const limit = options.limit === undefined ? Infinity : Number(options.limit);
if (!Number.isSafeInteger(maxDetails) || maxDetails < 0 ||
  (limit !== Infinity && (!Number.isSafeInteger(limit) || limit < 1))) {
  throw new Error("Expected nonnegative detail limit and positive case limit");
}

const diagnosticTemplates = new Map(Object.values(ts.Diagnostics).map(d => [d.code, d.message]));

function verifyChildFieldSchemas(path) {
  const file = ts.createSourceFile(path, readFileSync(path, "utf8"), ts.ScriptTarget.Latest);
  const functions = new Map(file.statements.filter(ts.isFunctionDeclaration)
    .map(declaration => [declaration.name?.text, declaration]));
  const table = file.statements.filter(ts.isVariableStatement)
    .flatMap(statement => [...statement.declarationList.declarations])
    .find(declaration => declaration.name.text === "forEachChildTable")?.initializer;
  if (!table || !ts.isObjectLiteralExpression(table)) throw new Error("Cannot read the upstream AST visitor table");
  const visitorCalls = new Set(["visitNode", "visitNodes", "forEach"]);
  function visitFields(node, fields) {
    if (ts.isCallExpression(node) && visitorCalls.has(node.expression.text)) {
      const repeated = node.expression.text === "forEach";
      const property = repeated ? node.arguments[0] : node.arguments.at(-1);
      if (!property || !ts.isPropertyAccessExpression(property)) throw new Error("Unknown upstream AST field expression");
      fields.add((repeated ? "*" : "") + property.name.text);
    }
    ts.forEachChild(node, child => {
      visitFields(child, fields);
    });
  }
  for (const property of table.properties) {
    const name = property.name.expression.name.text;
    const visitor = ts.isIdentifier(property.initializer)
      ? functions.get(property.initializer.text) : property.initializer;
    const expected = new Set();
    visitFields(visitor, expected);
    const actual = childFieldSchemas.get(ts.SyntaxKind[name]) ?? [];
    if (actual.length !== expected.size || actual.some(field => !expected.has(field))) {
      throw new Error("AST fields for " + name + " differ from the upstream visitor table");
    }
  }
  if (childFieldSchemas.size !== table.properties.length) throw new Error("Unexpected AST field schemas");
}

const valueKinds = new Set([
  ts.SyntaxKind.Identifier, ts.SyntaxKind.PrivateIdentifier,
  ts.SyntaxKind.NumericLiteral, ts.SyntaxKind.BigIntLiteral, ts.SyntaxKind.StringLiteral,
  ts.SyntaxKind.RegularExpressionLiteral, ts.SyntaxKind.NoSubstitutionTemplateLiteral,
  ts.SyntaxKind.TemplateHead, ts.SyntaxKind.TemplateMiddle, ts.SyntaxKind.TemplateTail,
  ts.SyntaxKind.JsxText, ts.SyntaxKind.JsxTextAllWhiteSpaces,
  ts.SyntaxKind.JSDocText, ts.SyntaxKind.JSDocLink,
  ts.SyntaxKind.JSDocLinkCode, ts.SyntaxKind.JSDocLinkPlain,
]);

function nodeHeader(node, children, parent) {
  let value = null;
  if (node.kind === ts.SyntaxKind.Identifier || node.kind === ts.SyntaxKind.PrivateIdentifier) {
    value = ts.idText(node);
  } else if (valueKinds.has(node.kind)) {
    value = node.text ?? null;
  } else if (typeof node.comment === "string" &&
    (node.kind === ts.SyntaxKind.JSDoc || ts.isJSDocTag(node))) {
    value = node.comment;
  }
  let operator = node.operator ?? node.token ?? node.phaseModifier ?? node.keywordToken ?? null;
  if (node.kind === ts.SyntaxKind.ImportType && node.isTypeOf) operator = ts.SyntaxKind.TypeOfKeyword;
  if (node.kind === ts.SyntaxKind.ExportAssignment) {
    operator = node.isExportEquals ? ts.SyntaxKind.EqualsToken : ts.SyntaxKind.DefaultKeyword;
  }
  const literalFlags = node.numericLiteralFlags ?? node.templateFlags ?? 0;
  const literal = valueKinds.has(node.kind) &&
    node.kind !== ts.SyntaxKind.Identifier && node.kind !== ts.SyntaxKind.PrivateIdentifier &&
    (node.rawText !== undefined || literalFlags || node.isUnterminated ||
      node.hasExtendedUnicodeEscape || node.containsOnlyTriviaWhiteSpaces) ?
    ["literal", node.rawText ?? null, literalFlags, !!node.isUnterminated,
      !!node.hasExtendedUnicodeEscape, !!node.containsOnlyTriviaWhiteSpaces] : null;
  const record = [
    node.kind, node.pos, node.end, node.flags, value, operator,
    node.isTypeOnly ?? null, children.length, node.jsDoc?.length ?? 0, literal, node.multiLine ?? null,
  ];
  const fields = childFieldSchemas.get(node.kind);
  if (fields) {
    record.push(childFieldRecord(node, children, fields));
  }
  if (node.kind === ts.SyntaxKind.JSDocParameterTag || node.kind === ts.SyntaxKind.JSDocPropertyTag) {
    record.push(node.isNameFirst, node.isBracketed);
  } else if (node.kind === ts.SyntaxKind.JSDocTypeLiteral) {
    record.push(node.isArrayType);
  } else if (node.kind === ts.SyntaxKind.JSDocNullableType || node.kind === ts.SyntaxKind.JSDocNonNullableType) {
    record.push(node.postfix);
  }
  record.push(node.transformFlags, node.parent ? node.parent === parent : null);
  return record;
}

function childFieldRecord(node, children, fields) {
  // Resolve properties by identity in the reference tree. JSDoc signatures
  // visit some arrays element by element and some tags vary the field order.
  if (node.kind === ts.SyntaxKind.JSDoc || node.kind === ts.SyntaxKind.JSDocSignature ||
    node.kind === ts.SyntaxKind.JSDocTypeLiteral ||
    (node.kind >= ts.SyntaxKind.FirstJSDocTagNode && node.kind <= ts.SyntaxKind.LastJSDocTagNode)) {
    return children.map(child => {
      for (const field of fields) {
        if (field.startsWith("*")) {
          const name = field.slice(1);
          if (node[name]?.includes(child)) return name;
        } else if (node[field] === child) {
          return field;
        }
      }
      throw new Error("Missing field in the schema for " + ts.SyntaxKind[node.kind]);
    }).join(",");
  }
  let mask = 0;
  let index = 0;
  for (const child of children) {
    while (index < fields.length && node[fields[index]] !== child) index++;
    if (index === fields.length) {
      throw new Error("Missing or unordered field in the schema for " + ts.SyntaxKind[node.kind]);
    }
    mask |= 1 << index++;
  }
  return mask;
}

function* nodeRecords(root) {
  // Keep one frame per active node list. The source AST remains the only
  // expanded tree on this side of the differential comparison.
  const stack = [{ entries: [root], next: 0, parent: undefined }];
  while (stack.length) {
    const frame = stack[stack.length - 1];
    const entry = frame.entries[frame.next++];
    if (entry === undefined) {
      stack.pop();
    } else if (Array.isArray(entry)) {
      yield ["list", entry.pos, entry.end, !!entry.hasTrailingComma, entry.length, !!entry.isMissingList, entry.transformFlags];
      stack.push({ entries: entry, next: 0, parent: frame.parent });
    } else {
      const children = [];
      ts.forEachChild(entry, child => {
        children.push(child);
      }, list => {
        children.push(list);
      });
      yield nodeHeader(entry, children, frame.parent);
      if (entry.jsDoc?.length) children.push(...entry.jsDoc);
      if (children.length) stack.push({ entries: children, next: 0, parent: entry });
    }
  }
}

function normalizeDiagnostic(diagnostic) {
  return [
    diagnostic.code, diagnostic.start, diagnostic.length,
    ts.flattenDiagnosticMessageText(diagnostic.messageText, "\n"),
    diagnostic.relatedInformation?.map(normalizeDiagnostic) ?? null,
  ];
}

function scannerDiagnostics(diagnostics) {
  return diagnostics.map(([code, start, length, args]) => [
    code, start, length,
    diagnosticTemplates.get(code)?.replace(/\{(\d+)\}/g, (placeholder, index) => args[index] ?? placeholder) ?? null,
    null,
  ]);
}

function comparePragma(a, b) {
  return a[1] - b[1] || a[2] - b[2] || a[0].localeCompare(b[0]);
}

function normalizedMetadata(source) {
  const reference = r => [r.fileName, r.pos, r.end, r.resolutionMode ?? null, !!r.preserve];
  const node = source.externalModuleIndicator;
  const directives = new Map();
  for (const directive of source.commentDirectives ?? []) {
    const { pos, end } = directive.range;
    directives.set(pos, [pos, end, directive.type === 0]);
  }
  const pragmas = [];
  for (const [name, entries] of source.pragmas ?? []) {
    for (const entry of Array.isArray(entries) ? entries : [entries]) {
      const args = [];
      for (const [key, arg] of Object.entries(entry.arguments)) {
        if (arg === undefined) continue;
        args.push(typeof arg === "string" ? [key, arg, null] : [key, arg.value, [arg.pos, arg.end]]);
      }
      const { pos, end, kind } = entry.range;
      pragmas.push([name, pos, end, kind === ts.SyntaxKind.MultiLineCommentTrivia, args]);
    }
  }
  const check = source.checkJsDirective;
  return [
    source.scriptKind, source.languageVersion, source.isDeclarationFile,
    node === true ? true : node ? [node.kind, node.pos, node.end] : null,
    (source.referencedFiles ?? []).map(reference),
    (source.typeReferenceDirectives ?? []).map(reference),
    (source.libReferenceDirectives ?? []).map(reference),
    source.moduleName ?? null,
    (source.amdDependencies ?? []).map(dependency => [dependency.path, dependency.name ?? null]),
    check ? [check.enabled, check.pos, check.end] : null,
    [...directives.values()].sort((a, b) => a[0] - b[0]),
    pragmas.sort(comparePragma),
    source.jsDocParsingMode ?? null,
    (source.jsDocDiagnostics ?? []).map(normalizeDiagnostic),
    source.fileName,
    source.languageVariant,
    source.hasNoDefaultLib,
    source.impliedNodeFormat ?? null,
  ];
}

function referenceParse({ name, text, rawJson, target, edit, isolated, impliedNodeFormat, externalModuleMode }, docMode) {
  if (isolated === "entity") {
    const root = ts.parseIsolatedEntityName(text, target);
    return [root ? nodeRecords(root) : [], () => [], () => null, null];
  }
  if (isolated) {
    const parsed = isolated === "type" ? ts.parseJSDocTypeExpressionForTests(text) : ts.parseIsolatedJSDocComment(text);
    const root = parsed?.jsDocTypeExpression ?? parsed?.jsDoc;
    return [root ? nodeRecords(root) : [], () => parsed?.diagnostics.map(normalizeDiagnostic) ?? [], () => null, null];
  }
  const options = { languageVersion: target, jsDocParsingMode: docMode, impliedNodeFormat };
  switch (externalModuleMode) {
    case 1:
      options.setExternalModuleIndicator = file => { file.externalModuleIndicator = true; };
      break;
    case 2:
      options.setExternalModuleIndicator = file => { file.externalModuleIndicator = undefined; };
      break;
    case 3:
      options.setExternalModuleIndicator = file => { file.externalModuleIndicator = file.statements[0]; };
      break;
    case 4:
      options.setExternalModuleIndicator = file => {
        file.externalModuleIndicator = file.impliedNodeFormat === ts.ModuleKind.ESNext
          ? true : ts.isFileProbablyExternalModule(file);
      };
      break;
    case 5:
      options.setExternalModuleIndicator = file => {
        file.externalModuleIndicator = file.statements[0]?.expression?.kind === ts.SyntaxKind.CallExpression
          ? true : undefined;
      };
      break;
  }
  let source;
  let reusedNodes = null;
  if (edit) {
    const previous = ts.createSourceFile(name, edit.previous, options, setParentNodes);
    const oldNodes = new Map([[previous, 0]]);
    let oldIndex = 0;
    ts.forEachChildRecursively(previous, child => { oldNodes.set(child, ++oldIndex); });
    source = ts.updateSourceFile(previous, text, edit.change);
    reusedNodes = oldNodes.has(source) ? [[0, 0]] : [];
    let index = 0;
    ts.forEachChildRecursively(source, child => {
      index++;
      const previousIndex = oldNodes.get(child);
      if (previousIndex !== undefined) reusedNodes.push([index, previousIndex]);
    });
  } else {
    source = rawJson
      ? ts.parseJsonText(name, text)
      : ts.createSourceFile(name, text, options, setParentNodes);
    if (rawJson && setParentNodes) ts.setParentRecursive(source, true);
  }
  return [
    nodeRecords(source),
    () => source.parseDiagnostics.map(normalizeDiagnostic),
    () => normalizedMetadata(source),
    reusedNodes,
    () => [source.nodeCount, source.identifierCount, [...source.identifiers]],
  ];
}

function compactReferenceParse(unit, docMode) {
  const [records, getDiagnostics, getMetadata, reusedNodes, getStatistics] = referenceParse(unit, docMode);
  const chunks = [];
  const lines = [];
  function pack() {
    // Copy the compressed region so the backing allocation is sized to it.
    chunks.push(Buffer.from(deflateRawSync(lines.join("\n"), { level: 1, chunkSize: 4096 })));
    lines.length = 0;
  }
  for (const record of records) {
    lines.push(JSON.stringify(record));
    if (lines.length === 256) pack();
  }
  if (lines.length) pack();
  const diagnostics = getDiagnostics();
  const metadata = getMetadata();
  const statistics = compareStatistics && getStatistics ? getStatistics() : null;
  function* replay() {
    for (let index = 0; index < chunks.length; index++) {
      const chunk = chunks[index];
      chunks[index] = null;
      yield* inflateRawSync(chunk).toString().split("\n");
    }
  }
  return [replay(), () => diagnostics, () => metadata, reusedNodes, statistics && (() => statistics)];
}

function referenceScan({ name, text, target }, docMode) {
  const diagnostics = [];
  const variant = ts.getLanguageVariant(ts.getScriptKindFromFileName(name));
  const scanner = ts.createScanner(target, true, variant, text, (d, length, arg) => {
    diagnostics.push([d.code, scanner.getTextPos(), length ?? 0, arg === undefined ? [] : [String(arg)]]);
  });
  scanner.setScriptKind(ts.getScriptKindFromFileName(name));
  scanner.setJSDocParsingMode(docMode);
  function* records() {
    for (;;) {
      const kind = scanner.scan();
      const hasValue = valueKinds.has(kind) ||
        (kind >= ts.SyntaxKind.FirstKeyword && kind <= ts.SyntaxKind.LastKeyword);
      yield [
        kind, scanner.getTokenFullStart(), scanner.getTokenStart(), scanner.getTokenEnd(),
        scanner.hasPrecedingLineBreak(), hasValue ? scanner.getTokenValue() : null,
        scanner.isUnterminated(), scanner.hasUnicodeEscape() || scanner.hasExtendedUnicodeEscape(),
        scanner.getTokenFlags(),
      ];
      if (kind === ts.SyntaxKind.EndOfFileToken) return;
    }
  }
  return [records(), () => scannerDiagnostics(diagnostics)];
}

function compareRecords(expected, readChunk) {
  let difference = null;
  let row = 0;
  let chunk = "";
  let start = 0;
  function readRecord() {
    if (start === chunk.length) {
      chunk = readChunk();
      start = 0;
      if (!chunk) return null;
    }
    const end = chunk.indexOf("\n", start);
    if (end < 0) throw new Error("Incomplete MoonBit comparison record");
    const record = chunk.slice(start, end);
    start = end + 1;
    return record;
  }
  for (const record of expected) {
    if (!difference) {
      const actual = readRecord();
      const serialized = typeof record === "string";
      if (actual === null) {
        difference = { indices: [row], expected: serialized ? JSON.parse(record) : record, actual: "end of records" };
      } else if ((serialized ? record : JSON.stringify(record)) !== actual) {
        // Different JSON escaping can represent identical strings.
        const expectedRecord = serialized ? JSON.parse(record) : record;
        const actualRecord = JSON.parse(actual);
        difference = firstDifference(expectedRecord, actualRecord, [row]);
        if (difference) Object.assign(difference, {
          expectedKind: expectedRecord[0], expectedPos: expectedRecord[1],
        });
      }
    }
    row++;
    if (difference && options.mode === "parse") return difference;
  }
  if (difference) {
    // The streaming scanners must reach EOF to collect all lexical errors.
    while (readChunk()) {}
  } else {
    const actual = readRecord();
    if (actual !== null) return { indices: [row], expected: "end of records", actual: JSON.parse(actual) };
  }
  return difference;
}

function firstDifference(expected, actual, indices = []) {
  if (Object.is(expected, actual)) return null;
  if (!Array.isArray(expected) || !Array.isArray(actual)) return { indices, expected, actual };
  const count = Math.min(expected.length, actual.length);
  for (let i = 0; i < count; i++) {
    indices.push(i);
    const difference = firstDifference(expected[i], actual[i], indices);
    if (difference) return difference;
    indices.pop();
  }
  if (expected.length !== actual.length) {
    return { indices, expected: "length " + expected.length, actual: "length " + actual.length };
  }
  return null;
}

function preview(value, depth = 2) {
  if (Array.isArray(value)) {
    if (depth === 0) return "[…]";
    const items = value.slice(0, 10).map(item => preview(item, depth - 1));
    if (value.length > items.length) items.push("…");
    return "[" + items.join(", ") + "]";
  }
  const text = JSON.stringify(value) ?? String(value);
  return text.length > 180 ? text.slice(0, 176) + "…" : text;
}

function* sources() {
  if (options.upstream) {
    const directory = join(options.upstream, "tests", "cases");
    const declarations = join(options.upstream, "declarations");
    for (const suite of options.suites.split(",")) {
      if (!/^[a-z]+$/.test(suite)) throw new Error("Invalid suite " + suite);
      if (suite === "declarations" || suite === "compilersource") {
        const sourceDirectory = suite === "declarations"
          ? (existsSync(declarations) ? declarations : dirname(compilerPath))
          : join(options.upstream, "src", "compiler");
        const extension = suite === "declarations" ? /\.d\.[cm]?ts$/i : /\.(?:[cm]?ts|tsx)$/i;
        for (const path of walk(sourceDirectory)) {
          if (!extension.test(path)) continue;
          const id = suite + "/" + relative(sourceDirectory, path);
          if (!filter || filter.test(id)) {
            yield { id, units: [{ name: basename(path), text: readSource(path) }] };
          }
        }
        continue;
      }
      if (suite === "parserunits" || suite === "parserstress" || suite === "parsergenerated") {
        if (options.mode === "parse") {
          const tests = suite === "parserunits" ? parserUnits(ts, options.upstream)
            : suite === "parserstress" ? parserStressUnits() : parserGeneratedUnits();
          for (const test of tests) {
            if (!filter || filter.test(test.id)) yield test;
          }
        }
        continue;
      }
      for (const path of walk(join(directory, suite))) {
        if (!sourceName.test(path)) continue;
        const id = relative(directory, path);
        if (filter && !filter.test(id)) continue;
        const text = readSource(path);
        const units = suite === "fourslash" ? fourSlashUnits(path, text)
          : suite === "compiler" || suite === "conformance" || suite === "transpile" ? compilerUnits(path, text)
          : [{ name: basename(path), text }];
        const targets = useFixtureTargets
          ? fixtureScriptTargets(fixtureTargets(text))
          : [];
        yield { id, units, targets };
      }
    }
  }
  for (const input of inputs) {
    if (filter && !filter.test(input)) continue;
    yield { id: input, units: [{ name: basename(input), text: readSource(input) }] };
  }
}

function* targetUnits(units, targets) {
  const effectiveTargets = targets?.length ? targets : [defaultTarget];
  for (const unit of units) {
    if (unit.target !== undefined) {
      yield unit;
    } else if (sourceName.test(unit.name)) {
      for (const target of effectiveTargets) yield { ...unit, target };
    } else {
      yield unit;
    }
  }
}

const frequencies = new Map();
function countDifference(key, example) {
  const group = frequencies.get(key) ?? { count: 0, examples: [] };
  group.count++;
  if (group.examples.length < 2) group.examples.push(example);
  frequencies.set(key, group);
}

let seen = 0;
let cases = 0;
let passed = 0;
let failed = 0;
let skippedUnits = 0;
let errors = 0;
const statisticsCompared = [0, 0, 0];
const statisticsPassed = [0, 0, 0];
for (const { id, units, targets } of sources()) {
  if (seen++ % shardCount !== shard) continue;
  cases++;
  for (const unit of targetUnits(units, targets)) {
    const { name, text, rawJson = false, target, edit, isolated, docMode = jsDocMode,
      impliedNodeFormat = 0, externalModuleMode = 0 } = unit;
    if (!sourceName.test(name)) {
      skippedUnits++;
      continue;
    }
    if (passed + failed >= limit) break;
    const unitName = useFixtureTargets ? name + " @ " + ts.ScriptTarget[target] : name;
    if (process.env.TSPARSER_TRACE_CASES) console.error("case " + id + " [" + unitName + "]");
    try {
      const scan = options.mode === "scan";
      let compactReference;
      if (text.length > 128 * 1024) {
        globalThis.gc?.();
        if (!scan) {
          // Retain compact records for large inputs so the two expanded
          // source trees are never live together.
          compactReference = compactReferenceParse(unit, docMode);
          globalThis.gc?.();
        }
      }
      const stream = scan ? moon.openScanStream(name, text, target, docMode)
        : isolated === "entity" ? moon.openEntityNameStream(text, target)
        : isolated ? moon.openJSDocStream(text, isolated === "type")
        : edit ? moon.openUpdateStream(name, edit.previous, text, target, docMode,
          edit.change.span.start, edit.change.span.length, edit.change.newLength, setParentNodes,
          impliedNodeFormat, externalModuleMode)
          : moon.openParseStream(name, text, target, rawJson, docMode, setParentNodes,
            impliedNodeFormat, externalModuleMode);
      const readChunk = scan ? moon.readScanChunk : moon.readParseChunk;
      const readDiagnostics = scan ? moon.scanDiagnostics : moon.parseDiagnostics;
      const [expectedTree, expectedDiagnostics, expectedMetadata, expectedReuse, expectedStatistics] = compactReference ??
        (scan ? referenceScan : referenceParse)(unit, docMode);
      const shapeDifference = compareRecords(expectedTree, () => readChunk(stream));
      const diagnostics = JSON.parse(readDiagnostics(stream));
      const diagnosticDifference = firstDifference(expectedDiagnostics(), diagnostics);
      let metadataDifference = null;
      if (!scan && !isolated) {
        const metadata = JSON.parse(moon.parseMetadata(stream));
        metadata[11].sort(comparePragma);
        metadataDifference = firstDifference(expectedMetadata(), metadata);
      }
      const reuseDifference = edit ? firstDifference(expectedReuse, JSON.parse(moon.reusedNodeIndices(stream))) : null;
      const differences = [["tree", shapeDifference], ["diagnostics", diagnosticDifference],
        ["metadata", metadataDifference], ["reuse", reuseDifference]];
      if (compareStatistics && expectedStatistics) {
        const expected = expectedStatistics();
        const actual = JSON.parse(moon.parseStatistics(stream));
        for (const [index, field] of statisticsFields.entries()) {
          const difference = firstDifference(expected[index], actual[index]);
          statisticsCompared[index]++;
          if (difference) {
            differences.push([field, difference]);
            if (options.profile) countDifference(field, id);
          } else {
            statisticsPassed[index]++;
          }
        }
      }
      if (differences.some(([, difference]) => difference)) {
        if (options.profile && metadataDifference) {
          countDifference("source metadata field " + (metadataDifference.indices[0] ?? "count"), id);
        }
        if (options.profile) {
          if (shapeDifference) {
            const kind = ts.SyntaxKind[shapeDifference.expectedKind] ?? shapeDifference.expectedKind;
            countDifference("tree " + kind + " field " + (shapeDifference.indices[1] ?? "count"), id);
          }
          if (diagnosticDifference) {
            const expected = expectedDiagnostics();
            const actual = diagnostics;
            const row = diagnosticDifference.indices[0] ?? 0;
            countDifference("diagnostic " + (expected[row]?.[0] ?? "-") + " vs " + (actual[row]?.[0] ?? "-"), id);
          }
          if (reuseDifference) countDifference("incremental node reuse", id);
        }
        if (failed < maxDetails) {
          console.error(id + " [" + unitName + "]");
          for (const [domain, diff] of differences) {
            if (!diff) continue;
            const location = domain === "tree" && diff.expectedPos !== undefined
              ? " (" + (ts.SyntaxKind[diff.expectedKind] ?? diff.expectedKind) + " at " + diff.expectedPos + ")"
              : "";
            console.error("  " + domain + " /" + diff.indices.join("/") +
              location + " expected " + preview(diff.expected) + ", got " + preview(diff.actual));
          }
        }
        failed++;
      } else {
        passed++;
      }
    } catch (error) {
      if (failed < maxDetails) console.error(id + " [" + name + "] " + error.stack);
      errors++;
      failed++;
    }
  }
  if (passed + failed >= limit) break;
}
console.log(JSON.stringify({
  mode: options.mode, target: options.target, jsDoc: options.jsdoc, cases, passed, failed, errors, skippedUnits, invalidTargetDirectives,
  ...(options.mode === "parse" && { namedFieldKinds: childFieldSchemas.size, namedFieldsVerified, setParentNodes }),
  ...(compareStatistics && { statistics: Object.fromEntries(statisticsFields.map((field, index) =>
    [field, { passed: statisticsPassed[index], compared: statisticsCompared[index] }])) }),
  peakRssMiB: Math.round(process.resourceUsage().maxRSS / 1024),
}));
if (options.profile) {
  for (const [key, group] of [...frequencies].sort((a, b) => b[1].count - a[1].count).slice(0, 25)) {
    console.log(group.count, key, group.examples.join(", "));
  }
}
process.exitCode = failed || passed === 0 ? 1 : 0;
