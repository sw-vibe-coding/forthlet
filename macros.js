// The Macros page: each macro, in Tuplet 2D and in Forth, stepped through
// from its real trace. The data (macros/NAME.2d.txt, macros/NAME.fth.txt)
// is made by scripts/macro-pages.sh from examples/macros/, by running
// forthlet with MTRACE (2D) or GEN-TRACE (Forth) on.

const $ = (s) => document.querySelector(s);
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

let toc = [];            // [{group, items: [{id, title, forth, like}]}]
let entry = null;        // the item shown
let kind = "2d";         // "2d" or "fth"
let page = null;         // parsed data file
let steps = [];
let at = 0;

// ---- The data file ---------------------------------------------------------------
// Sections "=== name"; the source splits at "# == macro" / "\ == macro"
// (and support, uses) into parts, each keeping its row numbers.
function parseData(text) {
  const sec = {};
  let name = null;
  for (const line of text.split("\n")) {
    const m = /^=== (\w+)$/.exec(line);
    if (m) { name = m[1]; sec[name] = []; continue; }
    if (name) sec[name].push(line);
  }
  for (const k in sec) while (sec[k].length && sec[k][sec[k].length - 1] === "") sec[k].pop();
  const parts = { intro: [], macro: [], support: [], uses: [] };
  let part = "intro";
  (sec.source || []).forEach((line, i) => {
    const m = /^(?:#|\\) == (macro|support|uses)\s*$/.exec(line);
    if (m) { part = m[1]; return; }
    if (part === "intro") parts.intro.push(line.replace(/^(?:#|\\) ?/, ""));
    else parts[part].push({ row: i + 1, text: line });
  });
  return { parts, trace: sec.trace || [], expanded: sec.expanded || [], output: sec.output || [] };
}

// ---- Steps from a 2D trace ----------------------------------------------------------
// call NAME r:c | seq xs = | a | b | bind x = v | each a , b in xs | to L |
// emit ROW | rename x -> x·k | fn {f} = v | splice L | row TEXT | end
function quoteRows(row) {
  // The quote that starts on row: up to the row holding its ⌟.
  const src = page.parts.macro;
  const i = src.findIndex((l) => l.row === row);
  if (i < 0) return [row];
  const rows = [];
  for (let j = i; j < src.length; j++) { rows.push(src[j].row); if (src[j].text.includes("⌟")) break; }
  return rows;
}
function rowsWith(textPart) {
  return page.parts.macro.filter((l) => l.text.includes(textPart)).map((l) => l.row);
}
function steps2d() {
  const out = [];
  let binds = new Map(), made = [], lists = {}, call = null, name = "", pendingTo = null, first = true, iter = 0;
  const lines = page.trace;
  const snap = () => ({ binds: new Map(binds), made: made.slice(), lists: JSON.parse(JSON.stringify(lists)) });
  for (let i = 0; i < lines.length; i++) {
    const t = lines[i];
    let m;
    if ((m = /^call (\S+) (\d+):(\d+)$/.exec(t))) {
      name = m[1]; call = +m[2]; binds = new Map(); made = []; lists = {}; first = true;
      out.push({ title: `${name} is called`, call, def: [],
        text: `The expander finds <code>${esc(name)}</code> at row ${m[2]}, column ${m[3]}. The macro runs now, while compiling: it reads the call's arguments, then runs its rows, top to bottom.`, ...snap() });
    } else if ((m = /^seq (\S+) =(.*)$/.exec(t))) {
      binds.set(m[1] + "…", m[2].split(" | ").slice(1).join(" · "));
      if (out.length) out[out.length - 1].binds = new Map(binds);   // shown with the call
    } else if (/^bind /.test(t)) {
      const got = [];
      while (i < lines.length && (m = /^bind (\S+) = (.*)$/.exec(lines[i]))) { binds.set(m[1], m[2]); got.push(m); i++; }
      i--;
      const list = got.map((g) => `<code>${esc(g[1])}</code> = <code>${esc(g[2])}</code>`).join(", ");
      out.push(first
        ? { title: "The arguments are bound", call, def: [],
            text: `Each slot of the signature gets its argument's text: ${list}${[...binds.keys()].some((k) => k.endsWith("…")) ? ", and the sequence slot gets the rest of the row" : ""}. These are text, not values: they are pasted into the quotes.`, ...snap() }
        : { title: iter++ ? "Next element" : "First element", call, def: rowsWith("for each"),
            text: `The loop binds ${list}.`, ...snap() });
      first = false;
    } else if ((m = /^each (.*) in (\S+)$/.exec(t))) {
      first = false;
      iter = 0;
      out.push({ title: `for each ${m[1]} in ${m[2]}`, call, def: rowsWith("for each"),
        text: `The rows under <code>for each</code> run once per element of <code>${esc(m[2])}</code>${m[1].includes(",") ? ", with the second name bound to the element's index (over a block: the right side of ⟶)" : ""}.`, ...snap() });
    } else if ((m = /^to (\S+)$/.exec(t))) {
      pendingTo = m[1];
    } else if ((m = /^emit (\d+)$/.exec(t))) {
      first = false;
      const row = +m[1], notes = [], rows = [];
      for (i++; i < lines.length; i++) {
        const u = lines[i];
        if ((m = /^row (.*)$/.exec(u))) rows.push(m[1]);
        else if ((m = /^rename (\S+) -> (\S+)$/.exec(u))) notes.push(`hygiene renames the quote's loop variable <code>${esc(m[1])}</code> to <code>${esc(m[2])}</code>`);
        else if ((m = /^fn (\{.*\}) = (.*)$/.exec(u))) notes.push(`<code>${esc(m[1])}</code> is worked out now: <code>${esc(m[2])}</code>`);
        else if ((m = /^splice (\S+)$/.exec(u))) notes.push(`<code>{${esc(m[1])}…}</code> splices the ${lists[m[1]] ? lists[m[1]].length : 0} rows of list <code>${esc(m[1])}</code>, one per row`);
        else break;
      }
      i--;
      let where;
      if (pendingTo) {
        (lists[pendingTo] = lists[pendingTo] || []).push(...rows.map((r) => r.trim()));
        where = `The filled rows go to the list <code>${esc(pendingTo)}</code> (⟶ ${esc(pendingTo)}), not to the output.`;
        pendingTo = null;
      } else {
        made.push(...rows);
        where = "The filled rows go to the output, in place of the call.";
      }
      out.push({ title: `The quote on row ${row} is filled`, call, def: quoteRows(row), fresh: rows,
        text: `Each <code>{hole}</code> becomes its bound text${notes.length ? "; " + notes.join("; ") : ""}. ${where}`, ...snap() });
    } else if (t === "end") {
      out.push({ title: `${name}'s expansion is done`, call, def: [],
        text: made.length ? "The call's row is replaced by the rows the macro made. Then the expander moves on; the new rows are read again in the next pass, in case they call macros." : "The macro made no rows: the call's row becomes blank.", ...snap() });
    }
  }
  out.push({ title: "The expanded source", call: null, def: [], final: "expanded",
    text: "Every call has been replaced. This is the source the parser, checker and compiler see (stage 2: <code>forthlet --stages</code> shows it, and <code>Expand!</code> shows one call)." });
  out.push({ title: "It runs", call: null, def: [], final: "output",
    text: "The program is compiled and its call rows run. No macro runs now: they ran while compiling." });
  return out;
}

// ---- Steps from a Forth trace -----------------------------------------------------
// bind {i} = text | template TEXT | eval TEXT | compile WORD | run WORD
function stepsFth() {
  const out = [];
  const lines = page.trace;
  let holes = new Map(), calls = 0, prev = "";
  const word = entry.forth;
  const snap = () => ({ binds: new Map(holes) });
  for (let i = 0; i < lines.length; i++) {
    const t = lines[i];
    let m;
    const kindOf = (s) => s.split(" ")[0];
    const k = kindOf(t);
    const newCall = (k === "bind" && /^bind \{0\}/.test(t) && prev !== "bind")
      || ((k === "compile" || k === "run") && prev !== "compile" && prev !== "run")
      || (calls === 0);
    if (newCall) {
      calls++; holes = new Map();
      out.push({ title: `${word} runs (call ${calls})`, call: calls, def: [],
        text: `The Forth interpreter (or compiler) meets <code>${esc(word)}</code>. It is an ordinary word${/IMMEDIATE/.test(page.parts.macro.map((l) => l.text).join("\n")) ? ", marked <code>IMMEDIATE</code>, so it runs even inside a colon definition" : ""}: it reads the words after it and makes code.`, ...snap() });
    }
    if (k === "bind") {
      const got = [];
      while (i < lines.length && (m = /^bind (\{\d\}) = (.*)$/.exec(lines[i]))) { holes.set(m[1], m[2]); got.push(m); i++; }
      i--;
      out.push({ title: "Holes are set", call: calls, def: got.flatMap((g) => rowsWith(`${g[1].slice(1, -1)} ARG`)),
        text: `<code>ARG</code> copies what the macro read into numbered holes: ${got.map((g) => `<code>${esc(g[1])}</code> = <code>${esc(g[2])}</code>`).join(", ")}.`, ...snap() });
    } else if ((m = /^template (.*)$/.exec(t))) {
      const filled = m[1].replace(/\{(\d)\}/g, (h) => holes.get(h) ?? h);
      out.push({ title: "A template is filled", call: calls, def: rowsWith(m[1].trim()),
        text: `<code>+TEMPLATE</code> appends <code>${esc(m[1])}</code> with each hole replaced: <code>${esc(filled)}</code>.`, ...snap() });
    } else if ((m = /^eval (.*)$/.exec(t))) {
      out.push({ title: "The text is evaluated", call: calls, def: rowsWith("GEN-EVAL"), fresh: [m[1]],
        text: "<code>GEN-EVAL</code> hands the generated text to Forth, as if it were typed here. Inside a definition it is compiled into it; outside, it defines new words.", ...snap() });
    } else if ((m = /^compile (.*)$/.exec(t))) {
      out.push({ title: `POSTPONE: ${m[1]} is compiled`, call: calls, def: rowsWith(`POSTPONE ${m[1]}`), fresh: [m[1]],
        text: `A word <code>POSTPONE</code>d in the macro is compiled into the definition being built, as if <code>${esc(m[1])}</code> were written at the call.`, ...snap() });
    } else if ((m = /^run (.*)$/.exec(t))) {
      out.push({ title: `POSTPONE: ${m[1]} runs`, call: calls, def: rowsWith(`POSTPONE ${m[1]}`), fresh: [m[1]],
        text: `<code>${esc(m[1])}</code> is <code>IMMEDIATE</code>, so <code>POSTPONE</code> made the macro run it now, as the compiler would at the call: it lays down its own code.`, ...snap() });
    }
    prev = k;
  }
  if (!lines.length)
    out.push({ title: `${word} makes nothing`, call: 1, def: [],
      text: "This macro leaves no trace: it reads past its text and compiles no code at all.", binds: new Map() });
  out.push({ title: "The generated text", call: null, def: [], final: "generated",
    text: "Everything the macro calls handed to Forth. (<code>EXPAND</code> shows one call without running it; <code>1 SHOW-GEN !</code> prints each as it is made.)" });
  out.push({ title: "It runs", call: null, def: [], final: "output",
    text: "The words the macros made run like any other Forth." });
  return out;
}

// ---- Call sites -------------------------------------------------------------------
// 2D: the trace gives the row. Forth: the n-th use of the macro's word.
function forthCallRow(n) {
  let seen = 0;
  for (const l of [...page.parts.support, ...page.parts.uses].sort((a, b) => a.row - b.row)) {
    for (const w of l.text.split(/\s+/)) if (w === entry.forth && ++seen === n) return l.row;
  }
  return null;
}

// ---- Drawing ------------------------------------------------------------------------
function codeBlock(lines, hl, call) {
  return lines.map((l) => {
    const cls = hl.includes(l.row) ? " hl" : l.row === call ? " call" : "";
    return `<span class="line${cls}"><span class="no">${l.row}</span>${esc(l.text) || " "}</span>`;
  }).join("");
}
function draw() {
  const s = steps[at];
  const callRow = s.call == null ? null : kind === "2d" ? s.call : forthCallRow(s.call);
  $("#def").innerHTML = codeBlock(page.parts.macro, s.def, null);
  $("#support-box").hidden = !page.parts.support.length;
  $("#support").innerHTML = codeBlock(page.parts.support, [], callRow);
  $("#uses").innerHTML = codeBlock(page.parts.uses, [], callRow);
  $("#step-no").textContent = `Step ${at + 1} of ${steps.length}`;
  $("#step-title").textContent = s.title;
  $("#step-text").innerHTML = s.text;
  const b = s.binds ? [...s.binds] : [];
  $("#binds-box").hidden = !b.length;
  $("#binds").innerHTML = b.map(([k, v]) => `<tr><th>${esc(k)}</th><td>${esc(v)}</td></tr>`).join("");
  const lists = s.lists ? Object.entries(s.lists) : [];
  $("#lists-box").hidden = !lists.length;
  $("#lists").innerHTML = lists.map(([k, rows]) => `<div class="list"><b>${esc(k)}</b><pre>${esc(rows.join("\n"))}</pre></div>`).join("");
  let made = "", madeLabel = kind === "2d" ? "Made so far (in place of the call)" : "Made by this step";
  if (s.final === "expanded") { made = page.expanded.join("\n"); madeLabel = "Expanded source"; }
  else if (s.final === "generated") {
    made = page.trace.filter((t) => /^eval /.test(t)).map((t) => t.slice(5)).join("\n") || "(nothing)";
    madeLabel = "Generated text";
  } else if (s.final === "output") { made = page.output.join("\n"); madeLabel = "Output"; }
  else if (kind === "2d") made = (s.made || []).join("\n");
  else made = (s.fresh || []).join("\n");
  const fresh = new Set(kind === "2d" && !s.final ? s.fresh || [] : []);
  $("#made-label").textContent = madeLabel;
  $("#made-box").hidden = !made;
  $("#made").innerHTML = made.split("\n").map((r) => fresh.has(r) ? `<span class="fresh">${esc(r) || " "}</span>` : esc(r)).join("\n");
  $("#prev").disabled = $("#first").disabled = at === 0;
  $("#next").disabled = $("#last").disabled = at === steps.length - 1;
  const hlEl = document.querySelector("#def .hl, #uses .call, #support .call");
  if (hlEl) hlEl.scrollIntoView({ block: "nearest" });
}

async function show(id, k) {
  for (const g of toc) for (const it of g.items) if (it.id === id) entry = it;
  if (!entry) entry = toc[0].items[0];
  kind = k === "fth" ? "fth" : "2d";
  history.replaceState(null, "", `#${entry.id}/${kind}`);
  document.querySelectorAll("#toc button").forEach((b) => b.classList.toggle("on", b.dataset.id === entry.id));
  $("#k2d").classList.toggle("on", kind === "2d");
  $("#kfth").classList.toggle("on", kind === "fth");
  $("#title").textContent = kind === "2d" ? entry.title : entry.forth;
  $("#like").textContent = `like ${entry.like}`;
  $("#other").textContent = kind === "2d" ? `Forth: ${entry.forth}` : `Tuplet: ${entry.title}`;
  const text = await (await fetch(`macros/${entry.id}.${kind}.txt`)).text();
  page = parseData(text);
  $("#intro").textContent = page.parts.intro.join(" ");
  steps = kind === "2d" ? steps2d() : stepsFth();
  at = 0;
  draw();
}

function go(n) { at = Math.max(0, Math.min(steps.length - 1, n)); draw(); }

async function main() {
  toc = await (await fetch("macros/index.json")).json();
  $("#toc").innerHTML = toc.map((g) => `<h3>${esc(g.group)}</h3><ul>${g.items.map((it) =>
    `<li><button data-id="${it.id}"><span>${esc(it.title)}</span><small>${esc(it.forth)}</small></button></li>`).join("")}</ul>`).join("");
  $("#toc").addEventListener("click", (e) => {
    const b = e.target.closest("button");
    if (b) show(b.dataset.id, kind);
  });
  $("#k2d").onclick = () => show(entry.id, "2d");
  $("#kfth").onclick = () => show(entry.id, "fth");
  $("#first").onclick = () => go(0);
  $("#prev").onclick = () => go(at - 1);
  $("#next").onclick = () => go(at + 1);
  $("#last").onclick = () => go(steps.length - 1);
  document.addEventListener("keydown", (e) => {
    if (e.target.closest("input, textarea, select")) return;
    if (e.key === "ArrowRight" || e.key === "j") go(at + 1);
    else if (e.key === "ArrowLeft" || e.key === "k") go(at - 1);
    else if (e.key === "Home") go(0);
    else if (e.key === "End") go(steps.length - 1);
    else if (e.key === "t") show(entry.id, kind === "2d" ? "fth" : "2d");
  });
  const [id, k] = location.hash.slice(1).split("/");
  show(id || "dbg", k || "2d");
  addEventListener("hashchange", () => {
    const [i2, k2] = location.hash.slice(1).split("/");
    if (i2 !== entry?.id || (k2 || "2d") !== kind) show(i2, k2);
  });
}
main();
