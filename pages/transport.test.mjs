// transport.test.mjs: node pages/transport.test.mjs -- the Tauri
// transport speaks the worker's protocol against a fake of the Rust
// side: boot, slices, queued lines, the permission prompt (allow and
// deny), and quiet compiles.
import { TauriTransport } from "./tauri-transport.js";

let n = 0;
const check = (what, got, want) => {
  n++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    console.error(`FAIL ${what}\n got: ${JSON.stringify(got)}\nwant: ${JSON.stringify(want)}`);
    process.exit(1);
  }
};

// A fake of the Rust side (forthlet-desktop's commands): boot, run
// slices, feed, and host calls, scripted. `run` answers per the script,
// one entry per call: {code, text} or, for a parked host call, a token
// the fake resolves when host_answer arrives.
function fakeRust(script) {
  const state = { queue: [], granted: new Set(), calls: [] };
  const step = () => {
    const next = script.shift();
    if (next === undefined) return { code: 1, text: "" };
    if (typeof next === "function") return next(state);
    return next;
  };
  return {
    state,
    invoke: async (cmd, args = {}) => {
      state.calls.push(cmd);
      switch (cmd) {
        case "boot": return "test-host abc 2026";
        case "run": return step();
        case "feed": state.queue.push(args.text); return null;
        case "interrupt": state.queue = []; return null;
        case "host_request": return state.pending ?? "";
        case "host_check": return state.granted.has(args.cap);
        case "grant": state.granted.add(args.cap); return null;
        case "host_do":
          return state.hostDo
            ? state.hostDo(args.request, state.granted.has(args.request.split(" ")[0] === "net.get" ? "net" : "fs"))
            : { ior: 3, text: `no host service ${args.request}` };
        case "host_answer": {
          const r = state.waiting;
          state.waiting = null;
          r?.(args);
          return null;
        }
        default: throw new Error(`fake: no ${cmd}`);
      }
    },
  };
}

// Drive a transport until it settles (status ready/halted) or time runs
// out; return the messages it posted.
async function run(transport, ms = 500) {
  const messages = [];
  transport.onmessage = (e) => messages.push(e.data);
  transport.postMessage({ type: "init" });
  const end = Date.now() + ms;
  while (Date.now() < end) {
    const last = messages.at(-1);
    if (last && (last.type === "status") && (last.status === "ready" || last.status === "halted")) break;
    await new Promise((r) => setTimeout(r, 5));
  }
  return messages;
}

const bootMessages = (build) => [
  { type: "build", text: build },
  { type: "status", status: "booting" },
];

// ---- boot and one echoed line ----
{
  const rust = fakeRust([{ code: 1, text: "" }]);
  const t = new TauriTransport(rust.invoke, async () => false);
  const msgs = await run(t);
  check("boot sequence", msgs, [
    ...bootMessages("test-host abc 2026"),
    { type: "status", status: "running" },
    { type: "status", status: "ready" },
  ]);
}

// ---- a queued line: echoed, run, ready ----
{
  // boot, then: run asks for input (echo+feed), then the line's output.
  const rust = fakeRust([{ code: 1, text: "" }, { code: 1, text: "" }, { code: 1, text: "5  ok\n" }]);
  const t = new TauriTransport(rust.invoke, async () => false);
  t.onmessage = () => {};
  t.postMessage({ type: "init" });
  await new Promise((r) => setTimeout(r, 30)); // boot settles
  const messages = [];
  t.onmessage = (e) => messages.push(e.data);
  t.postMessage({ type: "lines", text: "2 3 + ." });
  await new Promise((r) => setTimeout(r, 30));
  check("echo + output", messages, [
    { type: "status", status: "running" },
    { type: "echo", text: "2 3 + ." },
    { type: "output", text: "5  ok\n" },
    { type: "status", status: "ready" },
  ]);
  check("fed with newline", rust.state.queue, ["2 3 + .\n"]);
}

// ---- the permission prompt: allow, then the answer lands ----
{
  // boot, feed (echo), the line runs into a parked host call (code 4):
  // the transport asks, grants, and the Rust side answers.
  const rust = fakeRust([
    { code: 1, text: "" },
    { code: 1, text: "" },
    { code: 4, text: "" },
    { code: 1, text: "1\n" },
  ]);
  rust.state.pending = "net.get http://x";
  rust.state.hostDo = (req, allowed) => allowed ? { ior: 0, text: "page" } : { ior: 2, text: "denied" };
  let asked = 0;
  const t = new TauriTransport(rust.invoke, async (cap) => { asked++; return cap === "net"; });
  t.onmessage = () => {};
  t.postMessage({ type: "init" });
  await new Promise((r) => setTimeout(r, 30));
  const msgs = await runLine(t);
  check("prompt asked once", asked, 1);
  check("net granted", rust.state.granted.has("net"), true);
  check("answer output", msgs.at(-2), { type: "output", text: "1\n" });
  check("ready after answer", msgs.at(-1), { type: "status", status: "ready" });
  check("call order", rust.state.calls.slice(0, 11),
    ["boot", "run", "run", "feed", "run", "host_request", "host_check", "grant", "host_do", "host_answer", "run"]);
}

// ---- the prompt denied: no grant, the denial still lands ----
{
  const rust = fakeRust([
    { code: 1, text: "" },
    { code: 1, text: "" },
    { code: 4, text: "" },
    { code: 1, text: "-1\n" },
  ]);
  rust.state.pending = "net.get http://x";
  rust.state.hostDo = (req, allowed) => allowed ? { ior: 0, text: "page" } : { ior: 2, text: "denied" };
  const t = new TauriTransport(rust.invoke, async () => false);
  t.onmessage = () => {};
  t.postMessage({ type: "init" });
  await new Promise((r) => setTimeout(r, 30));
  const msgs = await runLine(t);
  check("no grant on deny", rust.state.granted.has("net"), false);
  check("denial output", msgs.at(-2), { type: "output", text: "-1\n" });
}

// Collect a transport's messages while it settles one queued line.
async function runLine(t, ms = 500) {
  const messages = [];
  t.onmessage = (e) => messages.push(e.data);
  t.postMessage({ type: "lines", text: "Fetch(x)" });
  const end = Date.now() + ms;
  while (Date.now() < end) {
    const last = messages.at(-1);
    if (last && last.type === "status" && last.status === "ready") break;
    await new Promise((r) => setTimeout(r, 5));
  }
  return messages;
}

// ---- a quiet compile hides its " ok" ----
{
  const rust = fakeRust([
    { code: 1, text: "" },
    { code: 1, text: " ok" },
    { code: 1, text: " ok\ncompiled Power\n" },
  ]);
  const t = new TauriTransport(rust.invoke, async () => false);
  const messages = [];
  t.onmessage = (e) => messages.push(e.data);
  t.postMessage({ type: "init" });
  await new Promise((r) => setTimeout(r, 30));
  t.postMessage({ type: "lines", text: "FLT{\nPower\n}FLT", quiet: true });
  await new Promise((r) => setTimeout(r, 30));
  check("quiet ok hidden", messages.filter((m) => m.type === "output"), [
    { type: "output", text: " ok\ncompiled Power\n" },
  ]);
}

// ---- stop clears the queue ----
{
  const rust = fakeRust([{ code: 1, text: "" }]);
  const t = new TauriTransport(rust.invoke, async () => false);
  t.onmessage = () => {};
  t.postMessage({ type: "init" });
  await new Promise((r) => setTimeout(r, 30));
  t.postMessage({ type: "lines", text: "1\n2\n3" });
  t.postMessage({ type: "stop" });
  await new Promise((r) => setTimeout(r, 30));
  check("queue cleared", rust.state.queue.length, 0);
}

console.log(`tauri-transport.js: ${n} checks passed`);
