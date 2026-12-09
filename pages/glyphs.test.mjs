// glyphs.test.mjs: node pages/glyphs.test.mjs -- glyphs.js expands like
// the CLI (forthlet --expand) on every example.
import { readFileSync, readdirSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { parseTable, expand, completed } from "./glyphs.js";

const root = new URL("..", import.meta.url).pathname;
const table = parseTable(readFileSync(`${root}input/glyphs.tsv`, "utf8"));
const cli = `${root}forth/target/debug/forthlet`;
let n = 0;
const check = (what, got, want) => {
  n++;
  if (got !== want) {
    console.error(`FAIL ${what}\n got: ${got}\nwant: ${want}`);
    process.exit(1);
  }
};
const byGlyph = new Map(table.map((a) => [a.glyph, a.alias]));
const typed = (s) => [...s].map((c) => byGlyph.get(c) ?? c).join("");

for (const f of readdirSync(`${root}examples`).filter((f) => f.endsWith(".flt"))) {
  const src = readFileSync(`${root}examples/${f}`, "utf8");
  // As typed, one key at a time, expanding the moment an alias completes.
  let text = "";
  for (const ch of typed(src)) {
    text += ch;
    const a = completed(table, text);
    if (a) text = text.slice(0, -a.alias.length) + a.glyph;
  }
  check(`${f} typed`, text, src);
  check(`${f} pasted`, expand(table, typed(src)), src);
  check(`${f} CLI`, execFileSync(cli, ["--expand"], { input: typed(src) }).toString(), src);
}
console.log(`glyphs.js: ${n} checks passed`);
