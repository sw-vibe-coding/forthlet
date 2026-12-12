// forthlet-worker.js: Forthlet's Forth (forthlet.wasm) in a Web Worker, so
// the page never waits for it. The VM runs in slices of SLICE steps and
// yields between them, so "stop" is seen within one slice.
//
// page -> worker  init  { wasm }         load and boot (wasm: URL)
//                 lines { text, quiet }  queue text; it is fed a line at a
//                                        time, each echoed before it runs
//                                        (not when quiet: the 2D editor's
//                                        source)
//                 stop  {}               interrupt the running word
//                 reset {}               boot a fresh system
// worker -> page  echo   { text }        a queued line, as it is fed
//                 output { text }        what Forth printed
//                 status { status }      "booting" "running" "ready" "halted"
//                 build  { text }        "host sha timestamp" of this build
//                 error  { message }

const SLICE = 250000;
const enc = new TextEncoder();
const dec = new TextDecoder();
let x = null;          // the wasm exports
let queue = [];        // lines not yet fed
let running = false;
let stopRequested = false;
let halted = false;

function output() {
  const ptr = x.fl_output();
  const len = x.fl_output_len();
  return dec.decode(new Uint8Array(x.memory.buffer, ptr, len).slice());
}

function feed(text) {
  const bytes = enc.encode(text);
  const ptr = x.fl_input(bytes.length);
  new Uint8Array(x.memory.buffer, ptr, bytes.length).set(bytes);
  x.fl_feed(bytes.length);
}

function boot(quiet) {
  halted = false;
  queue = [];
  if (x.fl_boot() !== 0) {
    postMessage({ type: "error", message: output() });
    return;
  }
  postMessage({ type: "status", status: "booting" });
  pump(quiet);
}

// Run slices until Forth needs input, then feed the next queued line.
function pump(quiet = false) {
  if (running) return;
  running = true;
  postMessage({ type: "status", status: "running" });
  const slice = () => {
    if (stopRequested) {
      stopRequested = false;
      queue = [];
      x.fl_interrupt();
    }
    const status = x.fl_run(SLICE);
    const text = output();
    // Booting prints only the prompt for "INCLUDE boot.fth": not shown.
    if (text && !(quiet && text.trim() === "ok")) postMessage({ type: "output", text });
    quiet = false;
    if (status === 2) {
      setTimeout(slice, 0);
      return;
    }
    if (status === 1 && queue.length) {
      const { line, echo } = queue.shift();
      if (echo) postMessage({ type: "echo", text: line });
      feed(line + "\n");
      setTimeout(slice, 0);
      return;
    }
    running = false;
    if (status === 1) {
      postMessage({ type: "status", status: "ready" });
    } else {
      halted = true;
      postMessage({ type: "status", status: "halted" });
    }
  };
  slice();
}

onmessage = async (e) => {
  const m = e.data;
  try {
    if (m.type === "init") {
      const { instance } = await WebAssembly.instantiateStreaming(fetch(m.wasm), {});
      x = instance.exports;
      x.fl_build();
      postMessage({ type: "build", text: output() });
      boot(true);
    } else if (m.type === "lines") {
      if (halted) return;
      const echo = !m.quiet;
      for (const line of m.text.replace(/\r/g, "").replace(/\n$/, "").split("\n")) {
        queue.push({ line, echo });
      }
      pump();
    } else if (m.type === "stop") {
      if (running) stopRequested = true;
      else queue = [];
    } else if (m.type === "reset") {
      stopRequested = false;
      if (running) {
        // let the current slice finish, then boot
        const wait = () => (running ? setTimeout(wait, 5) : boot(true));
        stopRequested = true;
        wait();
      } else {
        boot(true);
      }
    }
  } catch (err) {
    postMessage({ type: "error", message: String(err) });
  }
};
