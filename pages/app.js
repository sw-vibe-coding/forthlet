// app.js: the page around forthlet-worker.js: a Forth terminal, an input
// line with history, and the examples in examples.json.

const term = document.getElementById("term");
const input = document.getElementById("input");
const statusEl = document.getElementById("status");
const list = document.getElementById("examples");
// The site version (publish-pages.sh stamps ?v=<sha> on app.js): every
// file is fetched with it, so a new publish never mixes with cached files.
const V = new URL(import.meta.url).search;
const worker = new Worker(`forthlet-worker.js${V}`);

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
  halted: "session ended (BYE): press Reset",
};

let booting = false;
worker.onmessage = (e) => {
  const m = e.data;
  if (m.type === "output") write(m.text);
  else if (m.type === "echo") write(m.text + " ", "echo");
  else if (m.type === "status") {
    if (m.status === "booting") booting = true;
    if (m.status === "ready" && booting) {
      booting = false;
      greet();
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

function send(text) {
  worker.postMessage({ type: "lines", text });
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
    send(line);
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
  const box = document.getElementById("glyph-list");
  for (const a of table) {
    const b = document.createElement("button");
    b.title = `${a.alias}  ${a.name}`;
    b.innerHTML = `<span class="g"></span><span class="a"></span>`;
    b.querySelector(".g").textContent = a.glyph;
    b.querySelector(".a").textContent = a.alias;
    b.onclick = () => g.insert(input, a.glyph);
    box.appendChild(b);
  }
});

// ---- examples ----
fetch(`examples.json${V}`)
  .then((r) => r.json())
  .then((examples) => {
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
