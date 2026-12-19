// app.js: the page around forthlet-worker.js: a Forth terminal, an input
// line with history, and the examples in examples.json.

const term = document.getElementById("term");
const input = document.getElementById("input");
const statusEl = document.getElementById("status");
const list = document.getElementById("examples");
// The site version (publish-pages.sh stamps ?v=<sha> on app.js): every
// file is fetched with it, so a new publish never mixes with cached files.
const V = new URL(import.meta.url).search;

// The permission prompt (desktop only): a host call needs a capability
// it has not been granted yet. Resolves true on Allow, false on Deny.
function askAllow(cap) {
  return new Promise((resolve) => {
    const bar = document.getElementById("allow-bar");
    bar.querySelector("span").textContent =
      `Forthlet asks to ${ { net: "fetch web pages (net)", fs: "list directories and write files (fs)", exec: "run shell commands (exec)", env: "read environment variables (env)" }[cap] }`;
    bar.hidden = false;
    const done = (ok) => {
      bar.hidden = true;
      for (const b of bar.querySelectorAll("button")) b.onclick = null;
      resolve(ok);
    };
    bar.querySelector(".yes").onclick = () => done(true);
    bar.querySelector(".no").onclick = () => done(false);
  });
}

// The transport: a Web Worker in the browser (net.get answered with
// fetch); in the desktop app (Tauri), the same messages go to the VM
// running in the Rust side, which answers host calls behind the
// permission prompt above. The terminal, editor and picker are the same.
const worker = window.__TAURI__
  ? new (await import(`./tauri-transport.js${V}`)).TauriTransport(window.__TAURI__.core.invoke, askAllow)
  : new Worker(`forthlet-worker.js${V}`);

function write(text, cls) {
  const span = document.createElement("span");
  if (cls) span.className = cls;
  span.textContent = text;
  term.appendChild(span);
  term.scrollTop = term.scrollHeight;
}

const labels = {
  booting: "booting…",
  running: "running…",
  ready: "ready",
  halted: "session ended (BYE, HALT or a panic): press Reset",
};

let booting = false;
worker.onmessage = (e) => {
  const m = e.data;
  if (m.type === "output") {
    write(m.text);
    if (capture !== null) capture += m.text;
  }
  else if (m.type === "echo") {
    // An example (or you) loaded the 2D front end: do not load it again
    // (that would empty its tables, such as the minted macros).
    if (/^\s*INCLUDE\s+tuplet\.fth\s*$/i.test(m.text)) tupletLoaded = true;
    write(m.text + " ", "echo");
  }
  else if (m.type === "status") {
    if (m.status === "booting") booting = true;
    if (m.status === "ready" && booting) {
      booting = false;
      greet();
    }
    if (m.status === "booting") tupletLoaded = false;
    if (m.status === "ready" && capture !== null) {
      const out = capture;
      capture = null;
      compiled(out);
    }
    statusEl.textContent = labels[m.status] ?? m.status;
    statusEl.dataset.status = m.status;
  } else if (m.type === "build") {
    document.getElementById("build").textContent = `Build (${m.text})`;
  } else if (m.type === "error") write(`*** ${m.message}\n`, "error");
};
worker.postMessage({ type: "init", wasm: `forthlet.wasm${V}` });

function greet() {
  write("Forthlet Forth: a token-threaded VM booted from a Forth-built kernel image.\n", "banner");
  write("Pick an example, or type Forth: try  2 3 + .   or   : SQ DUP * ;  7 SQ .\n\n", "banner");
}

function send(text, quiet = false) {
  worker.postMessage({ type: "lines", text, quiet });
}

// The Tuplet front end (lib/tuplet.fth: lexer, registry, 2D parser and
// compiler, all Forth) is loaded on first use; a Reset boots without it.
let tupletLoaded = false;
function ensureTuplet() {
  if (!tupletLoaded) send("INCLUDE tuplet.fth");
  tupletLoaded = true;
}

// A line such as Power(2, 10) is a Tuplet call: it runs through the
// registry (TUPLET checks the arity). Anything else is Forth. The name
// starts with a letter, so .( text) stays Forth. A call with a string
// argument, Ls("examples"), goes as raw source (FLT{ … }FLT): S" cannot
// hold a quote.
// A row that starts with a macro name (Fold! Sum + 0: a letter, a lower
// case letter somewhere, a final !) expands and compiles the same way;
// Forth words such as C! are upper case. A row that starts with ▪ is a
// one-row definition (▪ foo ⎛a⎠ ───‣ ⎛b⎠ ⟵ body): the CLI's REPL takes
// those at the prompt too, as 2D source; the rail form stays in the
// editor (Ctrl-Enter).
const CALL = /^\s*\p{L}[^\s()"]*\(.*\)\s*$/u;
const MACRO_ROW = /^\s*(?=\S*\p{Ll})\p{L}[^\s()"]*!(\s|$)/u;
const MINT_ROW = /^\s*▪/u;
function sendLine(line) {
  if (CALL.test(line) || MACRO_ROW.test(line) || MINT_ROW.test(line)) {
    ensureTuplet();
    if (line.includes('"') || MACRO_ROW.test(line) || MINT_ROW.test(line)) {
      send(`FLT{\n${line.trim()}\n}FLT`, true);
      send("FLT-SRC TUPLET");
    } else {
      send(`S" ${line.trim()}" TUPLET`);
    }
  } else {
    send(line);
  }
}

// ---- input line with history ----
const history = [];
let hpos = 0;
input.addEventListener("keydown", (e) => {
  if (e.key === "Enter") {
    const line = input.value;
    if (line.trim()) history.push(line);
    hpos = history.length;
    input.value = "";
    sendLine(line);
  } else if (e.key === "ArrowUp" && hpos > 0) {
    input.value = history[--hpos];
    e.preventDefault();
  } else if (e.key === "ArrowDown") {
    hpos = Math.min(hpos + 1, history.length);
    input.value = history[hpos] ?? "";
    e.preventDefault();
  } else if (e.key === "c" && e.ctrlKey) {
    worker.postMessage({ type: "stop" });
  }
});

document.getElementById("stop").onclick = () => worker.postMessage({ type: "stop" });
document.getElementById("reset").onclick = () => {
  term.textContent = "";
  worker.postMessage({ type: "reset" });
};
document.getElementById("clear").onclick = () => (term.textContent = "");
term.addEventListener("click", () => {
  if (!window.getSelection().toString()) input.focus();
});

// ---- glyph aliases (glyphs.js, input/glyphs.tsv) ----
import(`./glyphs.js${V}`).then(async (g) => {
  const table = g.parseTable(await (await fetch(`glyphs.tsv${V}`)).text());
  g.attach(input, table);
  g.attach(editor, table);
  const box = document.getElementById("glyph-list");
  for (const a of table) {
    const b = document.createElement("button");
    b.title = `${a.alias}  ${a.name}`;
    b.innerHTML = `<span class="g"></span><span class="a"></span>`;
    b.querySelector(".g").textContent = a.glyph;
    b.querySelector(".a").textContent = a.alias;
    b.onclick = () => g.insert(lastField, a.glyph);
    box.appendChild(b);
  }
});

// ---- examples ----
fetch(`examples.json${V}`)
  .then((r) => r.json())
  .then((examples) => {
    for (const name of new Set(examples.flatMap((ex) => [].concat(ex.flt ?? [])))) {
      const o = document.createElement("option");
      o.value = name;
      o.textContent = label(name);
      pick.appendChild(o);
    }
    for (const ex of examples) {
      const b = document.createElement("button");
      b.textContent = ex.title;
      b.onclick = async () => {
        const src = await (await fetch(`examples/${ex.file}${V}`)).text();
        write(`\n── ${ex.title} ──\n`, "banner");
        for (const name of [].concat(ex.flt ?? [])) {
          const flt = await (await fetch(`flt/${name}${V}`)).text();
          write(`examples/${name}:\n`, "dim");
          write(flt.endsWith("\n") ? flt : flt + "\n", "flt");
        }
        send(src);
        input.focus();
      };
      const li = document.createElement("li");
      li.appendChild(b);
      list.appendChild(li);
    }
  });
input.focus();

// ---- the 2D editor ----
// Ctrl-Enter (or ⌘-Enter) sends the text to Forth between FLT{ and }FLT
// lines, read raw so glyphs and columns stay intact; COMPILE-SHOW prints
// the Forth it lowers to, compiles it (the registry entry points at the
// new word), runs its call rows and shows the compiled code. A PERR
// kind row:col in the output moves the caret to that cell.
const editor = document.getElementById("editor");
const pick = document.getElementById("flt-pick");
const edpos = document.getElementById("edpos");
const edmsg = document.getElementById("edmsg");
let capture = null; // output of the compile in flight
let lastField = input; // where the glyph list inserts

for (const el of [editor, input]) el.addEventListener("focus", () => (lastField = el));

// What each example in the picker does today. Anything not listed compiles.
// Update it as steps land (docs/forth-first-plan.md has the order).
const WAITING = {
  "flow-notation.flt": "tuple flow rows: step 39",
  "tuple-operators.flt": "the tuple operators ⋏ ⋎ (vectors.flt has ÷₂): a later step",
  "plot-splicing.flt": "splicing names and percents into calls (vectors.flt splices numbers): a later step",
  "approx-predicate.flt": "the approx predicate: step 39",
};
// Examples that compile but whose host calls only the CLI answers.
const HOSTED = Object.fromEntries(
  ["host-dir.flt", "host-run.flt", "host-files.flt"].map((n) => [n, "host calls need the forthlet CLI with --allow; here they give -1"]),
);
const DECLARES = new Set(["typed-var.flt", "tuple-var.flt"]);
function label(name) {
  if (HOSTED[name]) return `${name}  ✓ compiles (${HOSTED[name]})`;
  if (name === "macro-wrong.flt") return `${name}  ✓ compiles (wrong on purpose: macro errors)`;
  if (name === "macro-rust.flt") return `${name}  ✓ compiles (Fail() panics: the session ends, press Reset)`;
  if (WAITING[name]) return `${name}  (design sketch: ${WAITING[name]})`;
  if (DECLARES.has(name)) return `${name}  (declarations: no verbs)`;
  if (name === "inline-forth-wrong.flt") return `${name}  ✓ compiles (wrong on purpose: call Twice(5))`;
  if (name === "vectors-wrong.flt") return `${name}  ✓ compiles (wrong on purpose: its call rows fail)`;
  return `${name}  ✓ compiles`;
}
let loaded = ""; // the picker's file in the editor, until it is edited
editor.addEventListener("input", () => (loaded = ""));

const DEFAULT = `# Power, as 2D Tuplet: press Ctrl-Enter to compile it (the demo script
# below has more). The last row is a call: it runs once Power is compiled.
                                        ╭
                                        ┊ 1 ⟶
     ▪ Power ⎛nːℤ  eːℤ⎠ ───‣ ⎛pːℤ⎠  ⟵   ┊ loop e times     iff e is positive
                                        ┊    n ❪×❫⟶
                                        ╰
Power(2, 10)
`;
editor.value = DEFAULT;

// Row and column (1-based, in characters, as Forth's lexer counts them).
function rowCol() {
  const before = editor.value.slice(0, editor.selectionStart);
  const lines = before.split("\n");
  return [lines.length, Array.from(lines[lines.length - 1]).length + 1];
}
function showPos() {
  const [r, c] = rowCol();
  edpos.textContent = `${r}:${c}`;
}
for (const ev of ["keyup", "click", "input", "focus"]) editor.addEventListener(ev, showPos);

// Select the character at row:col (or the end of the row: col "end").
function gotoCell(row, col) {
  const lines = editor.value.split("\n");
  let at = 0;
  for (let i = 0; i < Math.min(row - 1, lines.length); i++) at += lines[i].length + 1;
  const line = lines[Math.min(row, lines.length) - 1] ?? "";
  const chars = Array.from(line);
  const n = col === "end" ? chars.length : Math.min(Number(col) - 1, chars.length);
  const off = chars.slice(0, n).join("").length;
  const len = chars[n] ? chars[n].length : 0;
  editor.focus();
  editor.setSelectionRange(at + off, at + off + len);
  // Scroll the row into view (one line is the font's line height).
  const lh = parseFloat(getComputedStyle(editor).lineHeight) || 20;
  editor.scrollTop = Math.max(0, (row - 3) * lh);
  showPos();
}

const WHY = {
  RAIL: "a rail glyph is out of its column, or a ╭ has no ┊ in an anchor row",
  BODY: "the compiler does not know this row (it knows: value ⟶, value ❪op❫⟶, ⟶ name, a , b ⟵ …, loop … times / over a‥b / while, iff, otherwise), or the verb has no rail",
  SIG: "the signature: ▪ name ⎛ins⎠ ───‣ ⎛outs⎠ ⟵",
  VAR: "a variable: ▪ name ː type",
  TVAR: "a tuple variable or its values",
  MINT: "▪ must be followed by a name",
  CALL: "a call: name(a, b)",
};

function compile() {
  const text = editor.value.replace(/\n+$/, "");
  if (text.split("\n").some((l) => l === "}FLT")) {
    edmsg.textContent = "a line that is just }FLT ends the source early: change it";
    return;
  }
  ensureTuplet();
  write("\n── compiling the 2D editor ──\n", "banner");
  edmsg.textContent = "compiling…";
  edmsg.className = "";
  capture = "";
  send(`FLT{\n${text}\n}FLT`, true);
  send("FLT-SRC COMPILE-SHOW");
}

function compiled(out) {
  const err = out.match(/PERR (\S+) (\d+):(\d+|end)/);
  if (err) {
    const [, kind, row, col] = err;
    if (WAITING[loaded]) {
      edmsg.textContent = `expected: ${loaded} needs ${WAITING[loaded]}. The compiler stops at ${row}:${col} (PERR ${kind}).`;
      edmsg.className = "note";
      gotoCell(Number(row), col);
      return;
    }
    edmsg.textContent = `PERR ${kind} at ${row}:${col}: ${WHY[kind] ?? "see the terminal"}`;
    edmsg.className = "err";
    gotoCell(Number(row), col);
    return;
  }
  // The lowered signatures, ": Clamp ( x lo hi -- y )": name and input count.
  const sigs = [...out.matchAll(/^: (\S+) \(([^)]*?)--/gm)];
  const arity = Object.fromEntries(sigs.map((m) => [m[1], m[2].trim().split(/\s+/).filter(Boolean).length]));
  const SAMPLE = [[], [5], [2, 10], [15, 0, 10]];
  const call = (v) => `${v}(${(SAMPLE[arity[v]] ?? Array(arity[v]).fill(1)).join(", ")})`;
  const names = [...out.matchAll(/^: (\S+) /gm)].map((m) => m[1]);
  const seen = [...new Set(names)];
  if (!seen.length && WAITING[loaded]) {
    edmsg.textContent = `${loaded} is a design sketch: nothing in it compiles until ${WAITING[loaded]} land`;
    edmsg.className = "note";
    return;
  }
  edmsg.className = "ok";
  edmsg.textContent = seen.length
    ? `compiled ${seen.join(", ")}: call it at the prompt, e.g. ${call(seen[0])}`
    : "nothing to compile: a verb is ▪ name ⎛ins⎠ ───‣ ⎛outs⎠ ⟵ on a rail";
}

document.getElementById("compile").onclick = compile;

editor.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && (e.ctrlKey || e.metaKey)) {
    e.preventDefault();
    compile();
    return;
  }
  // Enter on a row with a rail (╭ or ┊) starts the next row on the rail.
  if (e.key === "Enter" && !e.shiftKey && !e.altKey) {
    const start = editor.value.lastIndexOf("\n", editor.selectionStart - 1) + 1;
    const line = editor.value.slice(start, editor.selectionStart);
    const chars = Array.from(line);
    const at = chars.findIndex((ch) => ch === "┊" || ch === "╭");
    if (at >= 0) {
      e.preventDefault();
      editor.setRangeText(`\n${" ".repeat(at)}┊ `, editor.selectionStart, editor.selectionEnd, "end");
      showPos();
    }
  }
});

pick.addEventListener("change", async () => {
  if (!pick.value) return;
  editor.value = await (await fetch(`flt/${pick.value}${V}`)).text();
  loaded = pick.value;
  edmsg.textContent = WAITING[loaded]
    ? `${loaded} is a design sketch: it compiles once ${WAITING[loaded]} land. Ctrl-Enter shows how far it gets.`
    : DECLARES.has(loaded)
    ? `${loaded} declares variables only: nothing to call`
    : `loaded ${loaded}: Ctrl-Enter compiles it`;
  edmsg.className = WAITING[loaded] ? "note" : "";
  pick.value = "";
  editor.focus();
  editor.setSelectionRange(0, 0);
  showPos();
});
