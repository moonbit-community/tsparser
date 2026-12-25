// Rebuild tables from the pinned Microsoft source. Usage:
// node tools/generate-syntax.mjs /path/to/TypeScript-v6.0.3 /path/to/npm/typescript
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { resolve } from "node:path";

const [checkout, compiler] = process.argv.slice(2);
if (!checkout || !compiler) throw new Error("Expected checkout and compiler paths");
const ts = createRequire(import.meta.url)(resolve(compiler));
if (ts.version !== "6.0.3") throw new Error(`Expected TypeScript 6.0.3, found ${ts.version}`);
const types = readFileSync(resolve(checkout, "src/compiler/types.ts"), "utf8");
const scanner = readFileSync(resolve(checkout, "src/compiler/scanner.ts"), "utf8");
const file = name => new URL(`../${name}`, import.meta.url);
const header = `// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the Apache License, Version 2.0. See LICENSE.
// Generated from TypeScript v6.0.3 by tools/generate-syntax.mjs.

`;
const kindNames = new Map();
const syntaxKind = types.match(/export const enum SyntaxKind \{([^]*?)^\}/m)?.[1];
for (const match of syntaxKind.matchAll(/^    (?:\/\*.*?\*\/ )?(\w+)(?:\s*=\s*[^,\r\n]+)?,/gm)) {
  const name = match[1];
  const id = ts.SyntaxKind[name];
  if (typeof id !== "number") throw new Error(`No released enum member ${name}`);
  if (!kindNames.has(id)) kindNames.set(id, name);
}
const kinds = Array.from(kindNames, ([id, name]) => ({ id, name })).sort((a, b) => a.id - b.id);
if (kinds.length !== ts.SyntaxKind.Count + 1 || kinds.some(({ id }, index) => id !== index)) {
  throw new Error("Expected contiguous SyntaxKind values up through Count");
}
const kindIdLines = kinds.map(({ id, name }) => `    ${name} => ${id}`);
const kindNameLines = kinds.map(({ name }) => `    ${name} => "${name}"`);
const kindArray = kinds.map(({ name }) => `  ${name},`).join("\n");
const keywordBody = scanner.match(/export const textToKeywordObj[^\{]+\{([^]*?)^\}/m)?.[1];
const keywords = Array.from(keywordBody.matchAll(/^    (\w+|\["" \+ "\w+"\]): SyntaxKind\.(\w+),/gm),
  ([, spelling, kind]) => `    "${spelling.match(/\w+/)[0]}" => ${kind}`);
if (keywords.length !== ts.SyntaxKind.LastKeyword - ts.SyntaxKind.FirstKeyword + 1) {
  throw new Error("Incomplete keyword table");
}
const keywordSpellings = [...keywordBody.matchAll(/^    (\w+|\["" \+ "\w+"\]): SyntaxKind\.(\w+),/gm)]
  .map(([, spelling]) => spelling.match(/\w+/)[0])
  .filter(spelling => spelling.length > 2);
writeFileSync(file("syntax_kind.mbt"), header + `///|
#derive(Eq)
pub(all) enum SyntaxKind {
${kinds.map(({ name }) => `  ${name}`).join("\n")}
}

///|
pub fn SyntaxKind::id(self : SyntaxKind) -> Int {
  match self {
${kindIdLines.join("\n")}
  }
}

///|
pub fn SyntaxKind::name(self : SyntaxKind) -> String {
  match self {
${kindNameLines.join("\n")}
  }
}

///|
let syntax_kind_ids : FixedArray[SyntaxKind] = [
${kindArray}
]

///|
pub fn SyntaxKind::from_id(id : Int) -> SyntaxKind? {
  if id >= 0 && id < syntax_kind_ids.length() {
    Some(syntax_kind_ids[id])
  } else {
    None
  }
}

///|
let keyword_spellings : FixedArray[String] = [
${keywordSpellings.map(word => "  " + JSON.stringify(word) + ",").join("\n")}
]

///|
fn keyword_kind(text : String) -> SyntaxKind {
  match text {
${keywords.join("\n")}
    _ => Identifier
  }
}
`);

const tableNames = new Map([
  ["unicodeESNextIdentifierStart", "identifier_start_ranges"],
  ["unicodeESNextIdentifierPart", "identifier_part_ranges"],
  ["unicodeES5IdentifierStart", "identifier_start_es5_ranges"],
  ["unicodeES5IdentifierPart", "identifier_part_es5_ranges"],
]);
const tables = Array.from(tableNames, ([name, destination]) => {
  const values = scanner.match(new RegExp(`const ${name} = (\\[[^\\]]+\\]);`))?.[1];
  const numbers = JSON.parse(values);
  const lines = [];
  for (let i = 0; i < numbers.length; i += 12) {
    lines.push(`  ${numbers.slice(i, i + 12).join(", ")},`);
  }
  return `///|\nlet ${destination} : FixedArray[Int] = [\n${lines.join("\n")}\n]\n`;
});
writeFileSync(file("unicode_identifiers.mbt"), header + tables.join("\n"));

const diagnosticNames = new Set();
for (const source of [scanner,
  readFileSync(resolve(checkout, "src/compiler/parser.ts"), "utf8"),
  readFileSync(resolve(checkout, "src/compiler/commandLineParser.ts"), "utf8"),
]) {
  for (const match of source.matchAll(/Diagnostics\.(\w+)/g)) diagnosticNames.add(match[1]);
}
const uniqueMessages = new Map();
for (const name of diagnosticNames) {
  const diag = ts.Diagnostics[name];
  if (diag) uniqueMessages.set(diag.code, diag.message);
}
const messages = [...uniqueMessages].sort(([a], [b]) => a - b)
  .map(([code, message]) => "    " + code + " => " + JSON.stringify(message));
writeFileSync(file("diagnostic_messages.mbt"), header + [
  "///|",
  "fn diagnostic_template(code : Int) -> String {",
  "  match code {",
  ...messages,
  '    _ => "TypeScript diagnostic \\{code}."',
  "  }",
  "}",
  "",
].join("\n"));
