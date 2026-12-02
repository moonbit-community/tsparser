import assert from "node:assert/strict";
import test from "node:test";
import { fourSlashUnits } from "./corpus.mjs";

test("extracts FourSlash short markers and named virtual files", () => {
  const input = [
    "// @filename: code.ts",
    "//// let [|/*marker*/x|] = 1;",
    "//// /*/**/",
    "//// let y = {|\"name\": \"value\"|}x; /* ordinary comment */",
    "// @filename: other.ts",
    "//// let z = 2;",
    "verify.noErrors();",
  ].join("\r\n");
  assert.deepEqual([...fourSlashUnits("fixture.ts", input)], [
    { name: "code.ts", text: "let x = 1;\n\nlet y = x; /* ordinary comment */" },
    { name: "other.ts", text: "let z = 2;" },
  ]);
});

test("leaves FourSlash text inside a trailing test command out of the corpus", () => {
  const input = [
    "//// const value = 1;",
    "edit.insert(`",
    "//// const inserted = 2;`);",
  ].join("\n");
  assert.deepEqual([...fourSlashUnits("fixture.ts", input)], [
    { name: "fixture.ts", text: "const value = 1;" },
  ]);
});
