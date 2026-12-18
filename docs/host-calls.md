# Host calls: the web, the file system and processes from Forthlet

Status (step 26): the CLI and TUI side is implemented. That covers
the `HOST` primitive, `lib/core/hostcalls.fth`, `--allow`, and the
demos `examples/host-*.flt`, which compile and run. The browser has no
host calls yet (every request gets ior 3), and the desktop app is a
later step. The decisions are at the end.

## Why the host

The VM never touches the machine. Every effect goes through the program
running the VM (the host), as file I/O already does:
- `OPEN-FILE` reads through a resolver that the host supplies;
- written files are handed to the host after each run slice
  (`Vm::take_written_files`).

The same VM runs in three hosts:
- the `forthlet` CLI and TUI, which have the whole machine;
- the browser, which has `fetch` and no processes;
- COR24, which has a UART.

So a web fetch or a directory listing cannot be a VM feature. It has to
be a request that each host answers in its own way, or refuses.

The VM boundary stays the same as reva's `forthlet-hostcall` crate. The
VM reads the arguments out of its memory, and the host sees bytes and
numbers, never VM addresses. A host that answers at once (the CLI)
replies straight away. A host that must wait (the browser's worker,
waiting on `fetch`) answers *later*: the VM stops with a new status,
`Status::HostCall`, and the host resumes it when the answer arrives.
Nothing is popped from the stack until the reply is in.

## One primitive, words on top

```forth
HOST ( req u buf max -- n ior )
```

- **Request:** `req u` is a request line: a service, a blank, then the
  argument, for example `net.get https://example.com` or `fs.dir .`.
- **Reply:** the host copies its reply into `buf` (at most `max` bytes)
  and returns the length `n`.
- **ior:**

  | ior | Meaning |
  |---|---|
  | 0 | worked |
  | 1 | failed; the reply is the message |
  | 2 | not allowed (see the gate) |
  | 3 | this host has no such service |
  | 4 | the reply was cut to `max` bytes |

The words that use it are plain Forth in `lib/core/hostcalls.fth`
(loaded by `boot.fth`). They share one reply buffer, `HOST-BUF` (64 KiB),
which holds a reply until the next host call:

| Word | Effect | Request | Capability |
|---|---|---|---|
| `HTTP-GET` | `( url u -- addr u ior )` the body | `net.get URL` | net |
| `DIR` | `( path u -- addr u ior )` names, one per line, sorted; directories end in `/` | `fs.dir PATH` | fs |
| `RUN` | `( cmd u -- addr u status )` stdout and stderr, and the exit status | `proc.run CMD` | exec |
| `GETENV` | `( name u -- addr u ior )` | `env.get NAME` | env |
| `LINES` | `( addr u -- n )` how many newlines a text holds | none | none |

`RUN`'s third result is the command's exit status, not an ior. A
refused or unsupported request gives status -1, with the message as
its output.

`OPEN-FILE`, `READ-FILE`, `WRITE-FILE` and `CREATE-FILE` stay as they
are. Their writes now pass the same gate (capability fs) before the CLI
puts them on disk.

Adding a service means adding a word in Forth and one arm in each
host's `host_call`. The VM does not change.

### What each host answers

| Service | CLI / TUI | Browser | Desktop app | COR24 |
|---|---|---|---|---|
| `net.get` | `ureq` (pure Rust: rustls with ring) | `fetch` (only sites whose CORS allows it) | `ureq` (no CORS) | 3 |
| `fs.dir` | `std::fs::read_dir` | 3 (the VM's own files are not this service) | `std::fs` | 3 |
| `proc.run` | `std::process::Command`, through `sh -c` (`cmd /C` on Windows); stopped after 30 s | 3 | `std::process`, after the prompt | 3 |
| `env.get` | `std::env::var` | 3 | `std::env`, after the prompt | 3 |

## The gate: host access is off until granted

Inline Forth is trusted code: a `.flt` file can hold `forth ⟦ … ⟧`, so
opening someone's example must not be able to run their commands. The
host keeps a set of capabilities (`net`, `fs`, `exec`, `env`), and a
request outside the set returns ior 2 with a message saying how to
allow it:

```text
error: host call proc.run not allowed: start forthlet with --allow exec
```

- **CLI:** `forthlet --allow net,fs` grants a list, and `--allow all`
  grants everything. Nothing is granted by default.
- **TUI:** `forthlet --tui --allow …`, the same as the CLI. Later, the
  first request for each capability could ask in the status line:
  `allow exec for this session? y/n`.
- **Browser:** `net` is on, since the browser's own sandbox and CORS
  apply: the worker answers `net.get` with `fetch` and refuses the rest
  (ior 3). `fs` is the in-memory file system, and nothing else exists.
- **Desktop app:** each capability asks once per session, in the page's
  own prompt (`Allow net?`): Allow grants it for the session, Deny
  answers ior 2 and the verb sees -1. Nothing is granted before the
  first prompt. Forthlet's own gate is the gate: the Tauri bundle ships
  no plugins and no webview permissions beyond `core:default`, so the
  prompt is the only path to the network, disk, processes or
  environment.

The answers are async in the browser and the desktop app, so the VM
parks the request: with `defer_host` set, `HOST` stops the run with
`Status::HostCall`, the driver takes the request
(`take_host_request`), answers it (`answer_host`), and runs again —
the primitive completes as if it had answered immediately. The CLI and
TUI answer in process and never defer.

Later, the REPL can mark verbs that reach the host: the registry would
flag a verb whose inline Forth names a host word, so `.REGISTRY` could
show `host` next to it.

## Tuplet: text is a tuple

Tuplet has no string type, and it needs none. Text is two cells, an
address and a length, which makes it a tuple:

```text
     ▪ text ───‣ ⎛addr len⎠
```

So `urlːtext` is the slots `url.addr` and `url.len` (step 24's tuple
slots), and Forth's `( addr u )` convention is the stack effect. A
string literal in a call row, `Fetch("https://example.com")`, splices
in as its two cells, as `V+(coord₂, coord₂)` splices a tuple variable.
The demos compile, and run under `forthlet --allow …`:

- **`examples/host-fetch.flt`:** `Fetch` bridges to `HTTP-GET`, `Lines`
  counts the newlines in a text, and `PageLines(url)` fetches a page and
  counts its lines, or gives -1.
- **`examples/host-dir.flt`:** `Dir` bridges to `DIR`, and `Ls(path)`
  prints the listing and gives the number of names.
- **`examples/host-run.flt`:** `Run` bridges to `RUN`, `Sh(cmd)` prints
  the output and gives the exit status, and `Succeeds(cmd)` is ⊤ when
  the command exits 0.
- **`examples/host-files.flt`:** `Save` and `Cat` are written in inline
  Forth over the standard file words.

```text
$ forthlet --allow exec --stages examples/host-run.flt
…
hello from the shell
3
-1
0
```

One form waits for the compiler: a verb call inside a rail row, such as
`body , ior ⟵ Fetch(url)`. host-fetch.flt keeps that version of
`PageLines` as a comment.

## Desktop app

These were the options for running Forthlet as a desktop app with
access to the host:

| | TUI (`forthlet --tui`) | Tauri 2 (webview + Rust) | wry (webview only) | egui |
|---|---|---|---|---|
| UI | ratatui, in a terminal | the live demo's pages, unchanged | the live demo's pages | written again in Rust |
| Where the VM runs | in process | in the Rust side; the page talks to it over IPC | the same, with IPC written by hand | in process |
| Host calls | direct | Rust commands, gated by the app's prompt | direct, gate written by hand | direct |
| Glyphs | the terminal's font | JuliaMono, as on the web | JuliaMono | JuliaMono (needs embedding) |
| Packaging | `cargo install` | `cargo tauri build`: .app, .msi, .deb, AppImage | by hand | `cargo build` |
| Node needed | no | no: static pages, `cargo install tauri-cli` | no | no |
| Work | the host calls only | a small src-tauri crate, plus a transport switch in pages/app.js | more than Tauri, for less | the most |

**Built: Tauri 2, with the TUI kept as the terminal version**
(`forth/crates/forthlet-desktop`). The page is the live demo's
unchanged: `app.js` picks the transport — a Web Worker in the browser,
Tauri commands in the app (`window.__TAURI__` is the switch) — so the
same editor, terminal and picker drive both. In the app, the VM runs in
Rust (`session.rs`: the worker's slice/run/feed shape, the CLI's host
calls through `forthlet-hostcalls`), and a parked host call surfaces as
a prompt: Allow grants the capability for the session, Deny answers
ior 2.

### Build and packaging

The Tauri side builds behind the `app` feature, so plain workspace
builds need no webview (macOS: built-in WebKit; Linux/Windows: the
usual Tauri system packages):

```sh
# once: the tauri-cli (no Node involved)
cargo install tauri-cli --version '^2'

cd forth
cargo build -p forthlet-desktop                  # session only, anywhere
cargo build -p forthlet-desktop --features app   # the app, links the webview
cargo tauri build --features app                 # the bundle
```

macOS first: `cargo tauri build --features app` produces
`target/release/bundle/macos/Forthlet.app` (add `dmg` for a disk image;
the conf's bundle targets are `["app", "dmg"]`). The page ships with
the app: `tauri.conf.json` embeds `pages/` through `frontendDist`, so a
page change means a rebuild. The icons in `icons/` are generated from
the dragon; `cargo tauri icon ../../../images/forthlet-dragon.jpg`
(run from `forth/crates/forthlet-desktop`) regenerates the full set. Linux needs `libwebkit2gtk-4.1-dev` (Debian/
Ubuntu) or the equivalent before `--features app` links; this keeps
headless machines (and `cargo test`) green without it.

Tests: `cargo test -p forthlet-desktop` drives the session headlessly
(boot, a word, park → prompt → grant → answer); `node
pages/transport.test.mjs` drives the transport switch against a fake of
the Rust commands.

## Decisions (settled with the user, 2026-12-15)

1. **HTTP client:** `ureq` 3, pure Rust: rustls with the ring provider,
   since the default provider, aws-lc-rs, needs a C toolchain.
2. **Default gate:** nothing is granted until `--allow`.
3. **`RUN`:** through the shell (`sh -c`, or `cmd /C` on Windows), so
   pipes and globs work.
4. **Desktop:** Tauri 2, as a later step (`desktop-tauri` in the saga).

## Still to do

- **Browser:** answer `net.get` with `fetch` (`Status::HostCall` and
  resume) and `fs.dir` from the in-memory file system.
- **TUI:** ask for a capability on first use instead of needing
  `--allow`.
- **Registry:** mark verbs that contain host calls.
- **Compiler:** calls inside rail rows (the commented `PageLines`).
