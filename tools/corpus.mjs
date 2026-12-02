// Compiler fixture directives follow TypeScript v6.0.3's makeUnitsFromTest
// in src/harness/harnessIO.ts. Virtual file contents are fed to the parser.
import { readFileSync, readdirSync } from "node:fs";
import { basename, join } from "node:path";

const directive = /^\/{2}\s*@(\w+)\s*:\s*([^\r\n]*)/;
const symlink = /^\/{2}\s*@link\s*:\s*[^\r\n]*\s*->\s*[^\r\n]*/;
const fourSlashDirective = /^\s*@(\w+):\s*(.*)\s*/;
export const sourceName = /\.(?:[cm]?ts|tsx|[cm]?js|jsx|json)$/i;

export function readSource(path) {
  const bytes = readFileSync(path);
  if (bytes[0] === 0xff && bytes[1] === 0xfe) {
    return bytes.subarray(2).toString("utf16le");
  }
  if (bytes[0] === 0xfe && bytes[1] === 0xff) {
    const body = bytes.subarray(2, bytes.length - (bytes.length % 2));
    return body.swap16().toString("utf16le");
  }
  const text = bytes.toString("utf8");
  return text.charCodeAt(0) === 0xfeff ? text.slice(1) : text;
}

export function* walk(directory) {
  const entries = readdirSync(directory, { withFileTypes: true });
  entries.sort((a, b) => a.name < b.name ? -1 : a.name > b.name ? 1 : 0);
  for (const entry of entries) {
    const path = join(directory, entry.name);
    if (entry.isDirectory()) yield* walk(path);
    else if (entry.isFile()) yield path;
  }
}

export function fixtureTargets(text) {
  let target;
  for (const line of text.split(/\r?\n/)) {
    const metadata = directive.exec(line);
    if (metadata?.[1].toLowerCase() === "target") target = metadata[2];
  }
  return target?.split(",").map(name => name.trim()).filter(Boolean) ?? [];
}

export function* compilerUnits(path, text) {
  let name;
  let content = "";
  for (const line of text.split(/\r?\n/)) {
    if (symlink.test(line)) continue;
    const metadata = directive.exec(line);
    if (metadata) {
      if (metadata[1].toLowerCase() !== "filename") continue;
      if (name !== undefined) yield { name, text: content };
      name = metadata[2].trim();
      content = "";
    } else {
      if (content) content += "\n";
      content += line;
    }
  }
  yield { name: name ?? basename(path), text: content };
}

function removeFourSlashMarkup(text) {
  // The upstream harness removes a single leading space when all nonempty
  // lines have one, then processes its named markers and selection ranges.
  const lines = text.split("\n");
  if (lines.every(line => !line || line.startsWith(" "))) {
    text = lines.map(line => line.slice(1)).join("\n");
  }
  let textStart = 0;
  let markerStart = 0;
  let state = "text";
  let previous = text[0];
  const chunks = [];
  function remove(start, end) {
    chunks.push(text.slice(textStart, start));
    textStart = end;
  }

  // A closing slash can also open the next marker, as in /*/**/.
  for (let index = 1; index < text.length; index++) {
    const current = text[index];
    const pair = previous + current;
    if (state === "object") {
      if (pair === "|}") {
        remove(markerStart, index + 1);
        state = "text";
      }
    } else if (state === "comment") {
      if (pair === "*/") {
        remove(markerStart, index + 1);
        state = "text";
      } else if (!/[\w$]/.test(current) && !(current === "*" && text[index + 1] === "/")) {
        state = "text";
      }
    } else if (pair === "/*" || pair === "{|") {
      markerStart = index - 1;
      state = pair === "/*" ? "comment" : "object";
    } else if (pair === "[|" || pair === "|]") {
      remove(index - 1, index + 1);
    }

    if (current !== "\r" && current !== "\n") previous = current;
  }
  chunks.push(text.slice(textStart));
  return chunks.join("");
}

export function* fourSlashUnits(path, text) {
  let name = basename(path);
  let lines = [];
  for (const inputLine of text.split("\n")) {
    const line = inputLine.endsWith("\r") ? inputLine.slice(0, -1) : inputLine;
    if (line.startsWith("////")) {
      lines.push(line.slice(4));
      continue;
    }
    if (line.startsWith("///") && lines.length) {
      throw new Error("Three-slash line in the middle of a FourSlash unit in " + path);
    }
    const metadata = line.startsWith("//") && !symlink.test(line)
      ? fourSlashDirective.exec(line.slice(2))
      : null;
    if (metadata?.[1].toLowerCase() === "filename") {
      if (lines.length) yield { name, text: removeFourSlashMarkup(lines.join("\n")) };
      lines = [];
      name = metadata[2];
    } else if (line && !line.startsWith("//") && lines.length) {
      yield { name, text: removeFourSlashMarkup(lines.join("\n")) };
      lines = [];
      name = basename(path);
    }
  }
  // Like the upstream harness, close a unit at a directive or a test command.
  // Pending four-slash lines at EOF can be inside a command's template literal.
}
