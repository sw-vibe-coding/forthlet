// life.js: the Life page. examples/life.flt (copied to flt/ by
// scripts/build-web.sh) is compiled by Forthlet in the worker, the same as
// the live demo's 2D editor; each frame is what Show prints, between its
// @life and @end marker rows. Play sends "Step Show" whenever Forth is
// ready again, so the speed is never ahead of the VM.

const V = `?v=${Date.now()}`;
const worker = new Worker(`forthlet-worker.js${V}`);
const $ = (id) => document.getElementById(id);
const canvas = $("grid");
const ctx = canvas.getContext("2d");
const W = 30, H = 16, CELL = 20;

let out = "";            // output not yet parsed into frames
let board = null;        // the last frame: H strings of W chars
let gen = 0;
let playing = false;
let busy = true;         // Forth is running something
let compiled = false;
let timer = null;
let booted = false;      // the worker said ready once: lines may go
let pending = [];        // lines sent before that

const send = (text) => booted
  ? worker.postMessage({ type: "lines", text, quiet: true })
  : pending.push(text);

function draw() {
  const css = getComputedStyle(document.body);
  ctx.fillStyle = css.getPropertyValue("--life-bg").trim() || "#101418";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.fillStyle = css.getPropertyValue("--life-grid").trim() || "#1d242b";
  for (let r = 0; r < H; r++)
    for (let c = 0; c < W; c++) ctx.fillRect(c * CELL, r * CELL, CELL - 1, CELL - 1);
  if (!board) return;
  ctx.fillStyle = css.getPropertyValue("--life-cell").trim() || "#7ee0a1";
  board.forEach((row, r) => [...row].forEach((ch, c) => {
    if (ch === "#") ctx.fillRect(c * CELL + 1, r * CELL + 1, CELL - 3, CELL - 3);
  }));
}

function status(text) { $("msg").textContent = text; }
function showGen() { $("gen").textContent = `generation ${gen}`; }

// Take every complete frame out of the output; draw the last one.
function frames() {
  const re = /@life\r?\n([\s\S]*?)@end/g;
  let m, last = -1, end = 0;
  while ((m = re.exec(out))) { board = m[1].split(/\r?\n/).filter((l) => l.length === W); last = m.index; end = re.lastIndex; }
  if (last >= 0) { out = out.slice(end); draw(); }
  const err = out.match(/PERR[^\n]*|\S+ \?\n/);
  if (err) { status(`Forth says: ${err[0].trim()}`); out = ""; }
}

function run(text, steps = 0) {
  busy = true;
  gen += steps;
  send(text);
}

function tick() {
  timer = null;
  if (!playing || busy) return;
  run("Step Show", 1);
}

function schedule() {
  if (!playing || timer) return;
  const fps = Number($("speed").value);
  timer = setTimeout(tick, 1000 / fps);
}

worker.onmessage = (e) => {
  const m = e.data;
  if (m.type === "output") { out += m.text; frames(); }
  else if (m.type === "status") {
    if (m.status === "ready") {
      if (!booted) { booted = true; pending.splice(0).forEach(send); return; }
      busy = false;
      if (compiled) { showGen(); schedule(); }
    } else if (m.status === "halted") status("Forth halted: reload the page");
  } else if (m.type === "error") status(`error: ${m.message}`);
};

function controls(on) {
  for (const id of ["play", "step", "pattern"]) $(id).disabled = !on;
}

$("play").onclick = () => {
  playing = !playing;
  $("play").textContent = playing ? "Pause" : "Play";
  status(playing ? "running: Step Show, each frame" : "paused");
  schedule();
};
$("step").onclick = () => { if (!busy) run("Step Show", 1); };
$("pattern").onchange = () => { gen = 0; run(`${$("pattern").value} Show`); };
$("speed").oninput = () => { if (timer) { clearTimeout(timer); timer = null; schedule(); } };
canvas.onclick = (e) => {
  if (busy || !compiled) return;
  const box = canvas.getBoundingClientRect();
  const c = Math.floor((e.clientX - box.left) * canvas.width / box.width / CELL);
  const r = Math.floor((e.clientY - box.top) * canvas.height / box.height / CELL);
  if (r < 0 || r >= H || c < 0 || c >= W) return;
  run(`${r} ROWADDR DUP @ 1 ${c} LSHIFT XOR SWAP ! Show`);
};

// The source without its demo calls at the end (Gliders() Show() Step() …):
// the page makes its own.
async function start() {
  draw();
  const text = await (await fetch(`flt/life.flt${V}`)).text();
  $("src").textContent = text;
  const source = text.replace(/\n+$/, "").split("\n")
    .filter((l) => !/^[A-Z][A-Za-z]*\(\)\s*$/.test(l)).join("\n");
  worker.postMessage({ type: "init", wasm: `forthlet.wasm${V}` });
  send("INCLUDE tuplet.fth");
  send(`FLT{\n${source}\n}FLT`);
  send("FLT-SRC TUPLET");
  send("Gliders Show");
  status("compiling life.flt…");
  const wait = setInterval(() => {
    if (board) {
      clearInterval(wait);
      compiled = true;
      controls(true);
      status("compiled: press Play");
    }
  }, 50);
}

start();
