const jsxWrappers = [
  ["", ""], ["const x = ", ";"], ["const [x] = [", "];"], ["foo(", ");"],
  ["function f(){ return ", "; }"], ["const x = test ? ", " : null;"],
  ["const f = () => (", ");"], ["export default ", ";"], ["const x = void ", ";"],
  ["<OUT alpha='x'>", "</OUT>"], ["<OUT alpha={", "} />"],
  ["async function f(){ return await ", "; }"], ["for (let x = ", "; x; ) {}"],
  ["class C{ static p = ", "; }"], ["const x = <N<{ [", "]: T }> />;"],
];
const jsxTags = [
  ["<N>", "</N>"], ["<N.A a='z'>", "</N.A>"], ["<ns:item ns:key='&'>", "</ns:item>"],
  ["<>", "</>"], ["<N<T> {...props}>", "</N>"], ["<N<{ [key]:T }> a=<Q/>>", "</N>"],
  ["<N data-\u0061='v'>", "</N>"], ["<N<T, U> value={..}>", "</N>"],
  ["<N a=>", "</N>"], ["<N a={> ", "</N>"], ["<N {props}>", "</N>"],
  ["<N>", "</M>"], ["<>", "</N>"],
];
const jsxBodies = [
  "", "x&lt; raw \n",
  "{x, y} after", "{...x}", "{/* comment */}", "{...}",
  "{<C t={<D/>} />}", '{tag`t${<C />}`}', "{<M><L></M>}",
  "{<M>{foo(</M>}", "<A/> <B/>", "<A><B></N>", "a } > b",
  "{ foo < bar > baz }", "<:bad/>", "{ () => { return <X/>; } }",
  "{class C { static field = <V/>; }}",
];
function* jsxUnits() {
  let index = 0;
  for (const [prefix, suffix] of jsxWrappers) {
    for (const [opening, closing] of jsxTags) {
      for (const body of jsxBodies) {
        const text = prefix + opening + body + closing + suffix;
        const id = "parsergenerated/jsx/" + index++;
        const name = index % 8 === 0 ? "probe.jsx" : "probe.tsx";
        yield { id, units: [{ name, text }] };
      }
    }
  }
}

const jsDocImportNames = [
  "html-parser", "type-module", "at--rule", "name-1", "name-", "ñ-parser", "escaped-\\u0061",
  "escaped-\\u0061-part", "a\\u0062-parser", "r-\\u{61}-end", "this-value", "normal",
];
const jsDocImportPatterns = [
  name => "@import " + name + " from 'source'",
  name => "@import " + name + ", { a as b } from 'source'",
  name => "@import " + name + ", {\n * one,\n * two as three\n * } from 'source' with { mode: 'import' }",
  name => "@import " + name + " from 's'\n * trailing prose",
  name => "URL specified by the @import " + name + ".\n *\n * [Reference](https://example.com/)",
  name => "@import " + name + "\n * from 'source'",
  name => "@import " + name + " .member",
  name => "@import " + name + ";",
];
function* jsDocImportUnits() {
  let index = 0;
  for (const name of jsDocImportNames) {
    for (const pattern of jsDocImportPatterns) {
      for (const fileName of ["doc.js", "doc.d.ts"]) {
        const text = "/** " + pattern(name) + " */\nconst x = 0;";
        yield { id: "parsergenerated/jsdocImport/" + index++, units: [{ name: fileName, text }] };
      }
    }
  }
}

export function* parserGeneratedUnits() {
  yield* jsxUnits();
  yield* jsDocImportUnits();
}
