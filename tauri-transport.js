// tauri-transport.js: the desktop transport. The same messages the Web
// Worker exchanges with app.js, carried instead to the VM running in the
// Tauri app's Rust side (forthlet-desktop): boot, run slices, feed lines,
// and host calls parked for the permission prompt. app.js picks this
// transport when window.__TAURI__ exists; everything else (terminal,
// editor, picker) is unchanged.
//
// page -> transport  init {}             boot (the Rust side answers with
//                                        the build stamp)
//                    lines {text, quiet} queue text, as in the worker
//                    stop {}             interrupt the running word
//                    reset {}            boot a fresh system
// transport -> page  echo/output/status/build/error, as in the worker

const SLICE = 250000;

export class TauriTransport {
  // invoke: window.__TAURI__.core.invoke; askAllow: async (cap) => bool,
  // the permission prompt (app.js builds it).
  constructor(invoke, askAllow) {
    this.invoke = invoke;
    this.askAllow = askAllow;
    this.onmessage = null;
    this.queue = [];
    this.running = false;
    this.stopRequested = false;
    this.halted = false;
    // The next slice's first output is a quiet compile's " ok": hidden.
    this.quiet = false;
  }

  post(m) {
    this.onmessage?.({ data: m });
  }

  postMessage(m) {
    if (m.type === "init") this.boot();
    else if (m.type === "lines") {
      if (this.halted) return;
      this.quiet = !!m.quiet;
      const echo = !m.quiet;
      for (const line of m.text.replace(/\r/g, "").replace(/\n$/, "").split("\n")) {
        this.queue.push({ line, echo });
      }
      this.pump();
    } else if (m.type === "stop") {
      if (this.running) this.stopRequested = true;
      else this.queue = [];
    } else if (m.type === "reset") {
      this.stopRequested = false;
      if (this.running) {
        // let the current slice finish, then boot
        const wait = () => (this.running ? setTimeout(wait, 5) : this.boot());
        this.stopRequested = true;
        wait();
      } else {
        this.boot();
      }
    }
  }

  async boot() {
    this.halted = false;
    this.queue = [];
    try {
      const build = await this.invoke("boot");
      this.post({ type: "build", text: build });
      this.post({ type: "status", status: "booting" });
      this.quiet = true; // boot's " ok" is not shown, as in the worker
      this.pump();
    } catch (e) {
      this.post({ type: "error", message: String(e) });
    }
  }

  // Run slices until Forth needs input, then feed the next queued line —
  // the worker's pump, over Tauri commands.
  pump() {
    if (this.running) return;
    this.running = true;
    this.post({ type: "status", status: "running" });
    const slice = async () => {
      try {
        if (this.stopRequested) {
          this.stopRequested = false;
          this.queue = [];
          await this.invoke("interrupt");
        }
        const { code, text } = await this.invoke("run", { budget: SLICE });
        // Booting and quiet compiles hide their " ok" (as the worker does).
        if (text && !(this.quiet && text.trim() === "ok")) this.post({ type: "output", text });
        this.quiet = false;
        if (code === 2) return setTimeout(slice, 0);
        if (code === 4) return this.hostCall(slice);
        if (code === 1 && this.queue.length) {
          const { line, echo } = this.queue.shift();
          if (echo) this.post({ type: "echo", text: line });
          await this.invoke("feed", { text: line + "\n" });
          return setTimeout(slice, 0);
        }
        this.running = false;
        if (code === 1) this.post({ type: "status", status: "ready" });
        else {
          this.halted = true;
          this.post({ type: "status", status: "halted" });
        }
      } catch (e) {
        this.running = false;
        this.halted = true;
        this.post({ type: "error", message: String(e) });
        this.post({ type: "status", status: "halted" });
      }
    };
    slice();
  }

  // A parked host call: has the capability been granted? If not, ask
  // (the prompt); then the Rust side answers it and we run again.
  async hostCall(slice) {
    try {
      const request = await this.invoke("host_request");
      const cap = request.split(" ")[0] === "net.get" ? "net"
        : request.split(" ")[0] === "fs.dir" ? "fs"
        : request.split(" ")[0] === "proc.run" ? "exec"
        : "env";
      if (!(await this.invoke("host_check", { cap })) && (await this.askAllow(cap))) {
        await this.invoke("grant", { cap });
      }
      const { ior, text } = await this.invoke("host_do", { request });
      await this.invoke("host_answer", { ior, text });
      setTimeout(slice, 0);
    } catch (e) {
      this.post({ type: "error", message: String(e) });
      setTimeout(slice, 0);
    }
  }
}
