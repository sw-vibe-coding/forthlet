#!/usr/bin/env python3
"""Build the Forthlet talk deck.

Reproducible: run `docs/presentation/build-deck.sh` (needs python-pptx,
LibreOffice and, to refresh the 2D-source images, Playwright).  This script
writes forthlet-talk.pptx; build-deck.sh converts it to forthlet-talk.odp
(the LibreOffice Impress deck) and a PDF preview.

Every slide carries speaker notes.  Sources: docs/presentation-outline.md,
docs/rationale.md, docs/flt-vs-fth.md, docs/forth-first-plan.md,
docs/new-forth-design.md, docs/tuplet-implementation-parity-plan.md,
forth/PROVENANCE.md and the agentrail saga (.agentrail/).
"""
import os
import sys

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.util import Inches, Pt, Emu

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "forthlet-talk.pptx")

# Palette: deep navy, the dragon's green and gold, and a soft paper.
NAVY = RGBColor(0x14, 0x1E, 0x33)
INK = RGBColor(0x1F, 0x29, 0x37)
MUTED = RGBColor(0x5B, 0x67, 0x78)
GOLD = RGBColor(0xD4, 0xA0, 0x17)
GREEN = RGBColor(0x2E, 0x8B, 0x57)
PAPER = RGBColor(0xFA, 0xF8, 0xF2)
CODEBG = RGBColor(0xF1, 0xF3, 0xF6)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
RED = RGBColor(0xB4, 0x3C, 0x3C)

SANS = "DejaVu Sans"
MONO = "DejaVu Sans Mono"

prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)
W, H = prs.slide_width, prs.slide_height
BLANK = prs.slide_layouts[6]


def bg(slide, color):
    f = slide.background.fill
    f.solid()
    f.fore_color.rgb = color


def rect(slide, x, y, w, h, color, shape=MSO_SHAPE.RECTANGLE):
    s = slide.shapes.add_shape(shape, x, y, w, h)
    s.fill.solid()
    s.fill.fore_color.rgb = color
    s.line.fill.background()
    s.shadow.inherit = False
    return s


def text(slide, x, y, w, h, runs, size=20, color=INK, font=SANS, bold=False,
         align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP, spacing=1.0):
    """runs: a string, or a list of paragraphs; a paragraph is a string or
    a list of (text, {opts}) pieces."""
    tb = slide.shapes.add_textbox(x, y, w, h)
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Inches(0.05)
    paras = runs if isinstance(runs, list) else [runs]
    for i, para in enumerate(paras):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.line_spacing = spacing
        pieces = para if isinstance(para, list) else [(para, {})]
        for t, o in pieces:
            r = p.add_run()
            r.text = t
            r.font.name = o.get("font", font)
            r.font.size = Pt(o.get("size", size))
            r.font.bold = o.get("bold", bold)
            r.font.italic = o.get("italic", False)
            r.font.color.rgb = o.get("color", color)
    return tb


def bullets(slide, x, y, w, h, items, size=20, gap=8):
    """items: list of str or (str, level) or (rich-pieces, level)."""
    tb = slide.shapes.add_textbox(x, y, w, h)
    tf = tb.text_frame
    tf.word_wrap = True
    for i, it in enumerate(items):
        body, lvl = (it, 0) if not isinstance(it, tuple) else it
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(gap)
        mark = p.add_run()
        mark.text = ("▸  " if lvl == 0 else "      –  ")
        mark.font.size = Pt(size - 2 * lvl)
        mark.font.color.rgb = GOLD if lvl == 0 else MUTED
        mark.font.name = SANS
        pieces = body if isinstance(body, list) else [(body, {})]
        for t, o in pieces:
            r = p.add_run()
            r.text = t
            r.font.name = o.get("font", SANS)
            r.font.size = Pt(o.get("size", size - 2 * lvl))
            r.font.bold = o.get("bold", False)
            r.font.color.rgb = o.get("color", INK if lvl == 0 else MUTED)
    return tb


def code(slide, x, y, w, h, src, size=14):
    box = rect(slide, x, y, w, h, CODEBG, MSO_SHAPE.ROUNDED_RECTANGLE)
    box.adjustments[0] = 0.04
    text(slide, x + Inches(0.2), y + Inches(0.12), w - Inches(0.4), h - Inches(0.24),
         src.split("\n"), size=size, font=MONO, color=INK, spacing=1.05)


def table(slide, x, y, w, rows, colw, size=13, header=True, rowh=0.42):
    nrows, ncols = len(rows), len(rows[0])
    shp = slide.shapes.add_table(nrows, ncols, x, y, w, Inches(rowh * nrows))
    t = shp.table
    for j, cw in enumerate(colw):
        t.columns[j].width = Emu(int(w * cw))
    for i, row in enumerate(rows):
        for j, val in enumerate(row):
            c = t.cell(i, j)
            c.margin_left = c.margin_right = Inches(0.08)
            c.margin_top = c.margin_bottom = Inches(0.04)
            c.fill.solid()
            if header and i == 0:
                c.fill.fore_color.rgb = NAVY
            else:
                c.fill.fore_color.rgb = WHITE if i % 2 else PAPER
            tf = c.text_frame
            tf.word_wrap = True
            p = tf.paragraphs[0]
            r = p.add_run()
            r.text = val
            r.font.name = SANS
            r.font.size = Pt(size)
            r.font.bold = header and i == 0
            r.font.color.rgb = WHITE if header and i == 0 else INK
    return shp


def notes(slide, s):
    slide.notes_slide.notes_text_frame.text = s.strip()


def page(title, kicker=None):
    """A content slide: navy title band, gold rule, slide number."""
    s = prs.slides.add_slide(BLANK)
    bg(s, PAPER)
    rect(s, 0, 0, W, Inches(1.15), NAVY)
    rect(s, 0, Inches(1.15), W, Inches(0.06), GOLD)
    text(s, Inches(0.6), Inches(0.18), Inches(11), Inches(0.8), title,
         size=32, color=WHITE, bold=True, anchor=MSO_ANCHOR.MIDDLE)
    if kicker:
        text(s, Inches(8.3), Inches(0.18), Inches(4.5), Inches(0.8), kicker,
             size=14, color=GOLD, align=PP_ALIGN.RIGHT, anchor=MSO_ANCHOR.MIDDLE)
    n = len(prs.slides)
    text(s, W - Inches(1.2), H - Inches(0.5), Inches(0.9), Inches(0.35), str(n),
         size=11, color=MUTED, align=PP_ALIGN.RIGHT)
    text(s, Inches(0.6), H - Inches(0.5), Inches(6), Inches(0.35),
         "Forthlet · Tuplet in Forth, on its own Forth", size=11, color=MUTED)
    return s


def section(title, sub, part):
    s = prs.slides.add_slide(BLANK)
    bg(s, NAVY)
    rect(s, Inches(0.6), Inches(3.55), Inches(1.2), Inches(0.08), GOLD)
    text(s, Inches(0.6), Inches(2.0), Inches(12), Inches(0.6), part, size=18, color=GOLD)
    text(s, Inches(0.6), Inches(2.5), Inches(12), Inches(1.0), title, size=44,
         color=WHITE, bold=True)
    text(s, Inches(0.6), Inches(3.85), Inches(11.5), Inches(1.4), sub, size=20,
         color=RGBColor(0xC9, 0xD1, 0xDE))
    return s


def img(slide, name, x, y, w=None, h=None):
    return slide.shapes.add_picture(os.path.join(HERE, name), x, y, w, h)


# ---------------------------------------------------------------- 1. Title
s = prs.slides.add_slide(BLANK)
bg(s, NAVY)
s.shapes.add_picture(os.path.join(ROOT, "images", "forthlet-dragon.jpg"),
                     Inches(8.4), Inches(1.25), Inches(4.3), Inches(4.3))
text(s, Inches(0.7), Inches(1.5), Inches(7.6), Inches(1.2), "Forthlet",
     size=66, color=WHITE, bold=True)
rect(s, Inches(0.75), Inches(2.85), Inches(1.4), Inches(0.08), GOLD)
text(s, Inches(0.7), Inches(3.1), Inches(7.6), Inches(1.4),
     ["Tuplet, a 2D tuple-first language,", "written in Forth, on its own Forth"],
     size=26, color=RGBColor(0xE6, 0xEA, 0xF0))
text(s, Inches(0.7), Inches(4.6), Inches(7.6), Inches(1.0),
     [[("⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠", {"font": MONO, "color": GOLD}),
       ("   is   ", {"color": RGBColor(0xC9, 0xD1, 0xDE)}),
       ("( n e -- p )", {"font": MONO, "color": GOLD})]], size=24)
text(s, Inches(0.7), Inches(6.2), Inches(11), Inches(0.8),
     ["History · Goal · What it shows · Live demo · Questions · Next steps",
      "sw-vibe-coding.github.io/forthlet  ·  github.com/sw-vibe-coding/forthlet"],
     size=15, color=RGBColor(0x9A, 0xA6, 0xB8))
text(s, Inches(8.4), Inches(5.6), Inches(4.3), Inches(0.4), "The Forthlet Dragon",
     size=12, color=RGBColor(0x9A, 0xA6, 0xB8), align=PP_ALIGN.CENTER)
notes(s, """
Opening line: "Forthlet is a small Forth, and a 2D language called Tuplet
written in that Forth, that makes stack effects checked signatures instead
of comments."

The one idea to land in the whole talk: a Tuplet signature IS a Forth stack
effect. Tuples live on the data stack, verbs are dictionary entries, and you
can drop into Forth at any point.

Roadmap of the talk: where it came from (three roots), what it is for, what
it shows, a live demo in the middle, the hard questions, and what is left.
""")

# ---------------------------------------------------------------- 2. Agenda
s = page("Agenda")
items = [
    ("1", "History", "three roots: COR24 Forth, Reva via reva-fork, the Tuplet repos"),
    ("2", "Goal", "the experiment, and why Forth is the right host"),
    ("3", "What it shows", "checked signatures, rails, inline Forth, macros, stages"),
    ("4", "Live demo", "Forth → Power → stages → macros → Life"),
    ("5", "Questions & criticisms", "answers drawn from docs/*.md"),
    ("6", "What remains", "known gaps and next steps"),
]
for i, (n, t, d) in enumerate(items):
    y = Inches(1.65 + i * 0.86)
    c = rect(s, Inches(0.9), y, Inches(0.62), Inches(0.62), GOLD if n == "4" else NAVY,
             MSO_SHAPE.OVAL)
    text(s, Inches(0.9), y, Inches(0.62), Inches(0.62), n, size=20, color=WHITE,
         bold=True, align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)
    text(s, Inches(1.8), y - Inches(0.02), Inches(4), Inches(0.66), t, size=24, bold=True,
         anchor=MSO_ANCHOR.MIDDLE)
    text(s, Inches(5.4), y - Inches(0.02), Inches(7.4), Inches(0.66), d, size=18,
         color=MUTED, anchor=MSO_ANCHOR.MIDDLE)
notes(s, """
About 40 minutes: 10 history and goal, 5 what it shows, 15 live demo,
10 questions. The demo sits in the middle so the questions can point back
at things the audience has just seen run.
""")

# ======================================================= PART 1: HISTORY
s = section("Where it came from",
            "Three roots: a Forth for a small CPU, a Rust host for Reva Forth, "
            "and a family of Tuplet language experiments.", "Part 1 · History")
notes(s, """
Forthlet did not start from a blank page. It is the meeting point of three
earlier lines of work by the same author: COR24 Forth, reva-fork, and the
Tuplet design repos (tuplet, tuplet-rs, DiscoveryOne).
""")

# ---------------------------------------------------------------- roots map
s = page("Three roots, one project", "History")
cols = [
    ("COR24 Forth", "sw-cor24-forth", GREEN,
     ["Assembly Forth for the COR24 CPU",
      "Forth-in-Forth and Forth-from-Forth layers",
      "First host of Forthlet (tag cor24-v0.1)",
      "Gave: the layer design, the cross-compiler shape"]),
    ("Reva Forth", "reva-fork", GOLD,
     ["Rust host for Ron Aaron's Reva Forth",
      "Ran Reva by emulating IA-32 (“vx86”)",
      "Copied: host crates, primitive bodies",
      "Dropped: x86 emulation, Win32, Reva compatibility"]),
    ("Tuplet", "tuplet · tuplet-rs · DiscoveryOne", RGBColor(0x3B, 0x6E, 0xB5),
     ["The language design: tuples, minting, 2D rails",
      "tuplet: OCaml lexer/parser, Forth-lowering notes",
      "tuplet-rs: Rust compiler track, CLI spec, demos",
      "DiscoveryOne: spatial superset, demo polish"]),
]
for i, (t, sub, colr, pts) in enumerate(cols):
    x = Inches(0.6 + i * 4.1)
    card = rect(s, x, Inches(1.6), Inches(3.85), Inches(4.3), WHITE, MSO_SHAPE.ROUNDED_RECTANGLE)
    card.adjustments[0] = 0.04
    card.line.color.rgb = RGBColor(0xD8, 0xDD, 0xE5)
    rect(s, x, Inches(1.6), Inches(3.85), Inches(0.12), colr)
    text(s, x + Inches(0.25), Inches(1.85), Inches(3.4), Inches(0.5), t, size=24, bold=True)
    text(s, x + Inches(0.25), Inches(2.35), Inches(3.4), Inches(0.4), sub, size=13,
         color=MUTED, font=MONO)
    bullets(s, x + Inches(0.15), Inches(2.85), Inches(3.6), Inches(3), pts, size=15, gap=6)
rect(s, Inches(0.6), Inches(6.15), Inches(12.15), Inches(0.62), NAVY, MSO_SHAPE.ROUNDED_RECTANGLE)
text(s, Inches(0.6), Inches(6.15), Inches(12.15), Inches(0.62),
     [[("Forthlet", {"bold": True, "color": GOLD}),
       ("  =  Tuplet's design  +  COR24 Forth's layering  +  reva-fork's Rust parts  "
        "→  a Forth-hosted, executable Tuplet", {"color": WHITE})]],
     size=17, align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)
notes(s, """
One sentence each:
- COR24 Forth gave the architecture: a small kernel of primitives, then Forth
  written in Forth on top, then a kernel that Forth cross-compiles from
  Forth source.
- reva-fork gave working Rust: host crates (files, terminal, line editing,
  history, version) and the bodies of many primitives, detached from x86.
- The Tuplet repos gave the language: tuples as the unit of data, minting
  definitions, 2D source with rails, and a test corpus of demo names.
forth/PROVENANCE.md records exactly what was copied, from which commit.
""")

# ---------------------------------------------------------------- COR24
s = page("Root 1 · COR24 Forth", "History")
bullets(s, Inches(0.6), Inches(1.5), Inches(7.3), Inches(5.2), [
    [("sw-cor24-forth", {"font": MONO, "bold": True}),
     (": a Forth in assembly for the COR24 CPU (emulator and dev board)", {})],
    ("Layered: forth.s → forth-on-forthish → forth-in-forth → forth-from-forth", 1),
    ("Forthlet v0.1 ran there: the Power MVP", 0),
    ([("Power(2, 8)", {"font": MONO}), (" → 256,  ", {}), ("Power(5, 0)", {"font": MONO}),
      (" → precondition error", {})], 1),
    ("Seven .flt examples with lexer, parser and checker traces", 1),
    ("Its limits pushed the rewrite", 0),
    ("Much was fixed-string matching or shell parsing, not Forth", 1),
    ("Small machine, slow emulator turnaround, no browser story", 1),
    ([("Still here: tag ", {}), ("cor24-v0.1", {"font": MONO}),
      (", host/cor24.fth, the shared lexer still loads", {})], 0),
], size=18)
code(s, Inches(8.2), Inches(1.6), Inches(4.6), Inches(3.4),
     "Forthlet's stack today\n"
     "\n"
     "  Tuplet compiler  (Forth)\n"
     "        ▲\n"
     "  Forth-in-Forth layers\n"
     "   after sw-cor24-forth\n"
     "        ▲\n"
     "  kernel.fth → kernel.img\n"
     "   cross-compiled by Forth\n"
     "        ▲\n"
     "  token-threaded VM", size=13)
text(s, Inches(8.2), Inches(5.15), Inches(4.6), Inches(1.2),
     "The layer idea survived the move off COR24; "
     "the assembly did not.", size=14, color=MUTED)
notes(s, """
Forthlet started as a Tuplet REPL hosted on sw-cor24-forth. The first
milestone was Power: parse a mint of Power, register a two-in one-out verb,
run Power(2, 8) = 256 and Power(3, 4) = 81, and reject Power(5, 0) with a
precondition error. That is tag cor24-v0.1.

Honest note from docs/status.md and the README: much of that version was
fixed-string matching or shell parsing that printed expected traces. The
"Forth all the way down" goal could not be met there quickly, which drove
the decision on 2026-12-08 to build a new Forth in this repo.

What carried over: the Forth-in-Forth layers and the Forth-from-Forth
cross-compiler pattern. FORTHLET_HOST=cor24 still runs the scripts on the
emulator; host differences live in host/new.fth and host/cor24.fth.
""")

# ---------------------------------------------------------------- Reva
s = page("Root 2 · Reva Forth, via reva-fork", "History")
bullets(s, Inches(0.6), Inches(1.5), Inches(6.4), Inches(5.3), [
    [("reva-fork", {"font": MONO, "bold": True}),
     (": a Rust host for Ron Aaron's Reva Forth, on 64-bit hosts and WebAssembly", {})],
    ("Reva compiled to x86; reva-fork ran it by emulating IA-32 (vx86)", 1),
    ("Decision, 2026-12-08: a new Forth, in this repo", 0),
    ("Not Reva-compatible; no x86, no Windows emulation", 1),
    ("Primitives reuse reva-fork's Rust word bodies", 1),
    ("Compiler and interpreter are Forth, after COR24 Forth", 1),
    ("Saga steps 1–6 (forth-first-reva)", 0),
    ("harness → import hosts → VM primitives → Forth-in-Forth", 1),
    ("→ boot image cross-compiled from Forth → rename reva-* to forthlet-*", 1),
], size=17)
table(s, Inches(7.3), Inches(1.55), Inches(5.5), [
    ["Kept from reva-fork", "Left behind"],
    ["host crates: vfs, term, line editing, history", "x86* IA-32 emulation"],
    ["number parsing and formatting", "52 inline{ } machine-code words"],
    ["heap, hostcall, charset, macros", "Win32 / IUP / canvas UI"],
    ["WASM host shape (browser demo)", "Reva 7.0 compatibility"],
    ["MIT licence, recorded in PROVENANCE.md", "reva.f itself (public domain)"],
], [0.55, 0.45], size=12)
text(s, Inches(7.3), Inches(4.75), Inches(5.5), Inches(1.6),
     ["Result: a 32-bit, token-threaded VM with 73 primitives,",
      "a kernel rebuilt from forth/lib/kernel.fth, and one core",
      "shared by the CLI, the browser (WASM) and the desktop app."],
     size=14, color=MUTED)
notes(s, """
reva-fork is a Rust host for Reva Forth. Its core was "vx86", an IA-32
interpreter running Reva's compiled x86 code, and 52 words in reva.f were
inline machine code. All of that was dropped.

What was kept: the portable Rust parts, renamed forthlet-* in step 6 because
nothing in them was Reva-specific any more. Each Reva word was a "gate"
reading registers; the bodies were detached from x86 behind a trait.

Why not keep Reva? Reva compatibility was not a goal, and its compiler emits
x86. Forthlet wanted Forth's compiler written in Forth, small enough to
rebuild itself, portable to WASM. Step 42 (pending) investigates the next
move: bootstrapping the VM itself from Forth.
""")

# ---------------------------------------------------------------- Tuplet repos
s = page("Root 3 · Tuplet and its related repos", "History")
table(s, Inches(0.6), Inches(1.55), Inches(12.15), [
    ["Repo", "Role", "Strength it lent", "Why not just use it"],
    ["tuplet", "OCaml lexer/parser prototype", "syntax registry design, Forth-lowering notes",
     "demos mostly aspirational, not end to end"],
    ["tuplet-rs", "Rust compiler/evaluator track", "CLI-oriented spec, PRD, fixtures, demo catalog",
     "a Rust compiler; Forthlet's rule is Forth-only"],
    ["DiscoveryOne", "larger Rust superset, spatial (3D) source", "visual and web demo polish, WASM parity",
     "superset ideas are not Tuplet parity goals"],
    ["sw-cor24-plsw", "PL/SW language", "GEN DO … END → inline Forth (gen do … end)",
     "an idea, not a dependency"],
    ["forthlet", "Forth-hosted executable Tuplet subset", "runs: editor, REPL, macros, Life",
     "this talk"],
], [0.14, 0.26, 0.32, 0.28], size=13, rowh=0.62)
text(s, Inches(0.6), Inches(5.5), Inches(12.15), Inches(1.3),
     [[("Shared demo corpus: ", {"bold": True}),
       ("power, typed-var, tuple-var, tuple-arity, tuple-operators, plot-splicing, "
        "flow-notation, approx-predicate … each with a label: runtime / trace / shape / planned.",
        {"color": MUTED})],
      [("Language reference cites tuplet-rs's research.txt and prd.md as its sources.",
        {"color": MUTED})]], size=15)
notes(s, """
From docs/tuplet-implementation-parity-plan.md and docs/architecture.md.

Tuplet existed as a design before Forthlet: tuplet (OCaml) worked out the
lexer, parser and a syntax registry, with notes on lowering to Forth.
tuplet-rs is the current CLI-oriented spec and a Rust compiler track with a
good fixture style; its implementation was deliberately not reused because
Forthlet's requirement is that the lexer, parser, registry, checker and
runtime are Forth. DiscoveryOne is a spatial superset; useful for demo
presentation, but its 3D source model is not imported.

The repos share demo names so progress can be compared. Older Tuplet docs
used ASCII or obsolete glyph spellings; those are now aliases, not canonical
source.
""")

# ---------------------------------------------------------------- timeline
s = page("How it was built: a recorded saga", "History")
events = [
    ("Dec 8", "saga forth-first-reva", "new Forth decided; reva hosts imported"),
    ("1–7", "VM + live demo", "primitives, Forth-in-Forth, boot image, browser REPL"),
    ("9–12", "Forth reads .flt", "lexer, CREATE…DOES> registry, Power from 2D source"),
    ("13–18", "editor, gallery, TUI", "Ctrl-Enter 2D editor; inline Forth; multi-row REPL"),
    ("23–29", "tuples, host calls", "tuple word set, --allow net,fs,exec, glyph input"),
    ("30–37", "macros", "Name! templates, procedural macros, Macros page"),
    ("34, 38", "Life + desktop", "drawn patterns; Tauri desktop app"),
    ("Dec 18", "39 + talk prep", "src/ modules; presentation outline"),
]
y0 = Inches(1.75)
rect(s, Inches(0.9), y0 + Inches(0.18), Inches(11.6), Inches(0.05), GOLD)
for i, (d, t, desc) in enumerate(events):
    x = Inches(0.6 + i * 1.5)
    rect(s, x + Inches(0.55), y0 + Inches(0.06), Inches(0.28), Inches(0.28), NAVY, MSO_SHAPE.OVAL)
    text(s, x, y0 + Inches(0.45), Inches(1.45), Inches(0.4), d, size=14, bold=True,
         color=GOLD, align=PP_ALIGN.CENTER)
    text(s, x, y0 + Inches(0.85), Inches(1.45), Inches(0.8), t, size=13, bold=True,
         align=PP_ALIGN.CENTER)
    text(s, x, y0 + Inches(1.55), Inches(1.45), Inches(1.6), desc, size=11, color=MUTED,
         align=PP_ALIGN.CENTER)
bullets(s, Inches(0.6), Inches(5.1), Inches(12.2), Inches(1.8), [
    [("~50 steps in ~10 days, AI-assisted (Claude Code) under ", {}),
     ("agentrail", {"font": MONO}), (": every step's prompt, commits and summary are in ", {}),
     (".agentrail/", {"font": MONO})],
    "Design and direction are the author's; every demo claim is backed by scripts/test.sh",
], size=16)
notes(s, """
Numbers are saga step numbers from .agentrail/steps. The saga
"forth-first-reva" was created 2026-12-08; the presentation outline was
written 2026-12-18. Steps 40–44 and 50 are still pending (see the last part).

The process point matters for this audience's likely question "was this
written by AI?": yes, with assistance, but under a recorded plan. Each step
has a prompt, a summary and the commit it produced, and agentrail audit can
check the saga against git history.
""")

# ======================================================= PART 2: GOAL
s = section("The goal",
            "Can 2D, glyph-based source plus checked tuple signatures make stack code "
            "easier to read and write, without leaving Forth's model?",
            "Part 2 · Why it exists")
notes(s, """
This is an experiment, not a fix for Forth. Frame Forth's trade-offs as
chosen, not as flaws.
""")

s = page("The goal", "Why it exists")
bullets(s, Inches(0.6), Inches(1.5), Inches(6.2), Inches(5.3), [
    [("Test an idea: ", {"bold": True}),
     ("make Forth's conventions into rules the machine checks", {})],
    ("stack effects become signatures; arity is checked; control flow is drawn", 1),
    [("Forth all the way down: ", {"bold": True}),
     ("lexer, parser, registry, checker, runtime are Forth", {})],
    ("not shell scripts printing expected output (the v0.1 lesson)", 1),
    [("Its own Forth: ", {"bold": True}), ("small, open, rebuilds its own kernel", {})],
    [("Self-hosting as the direction: ", {"bold": True}),
     ("VM from Forth; Forthlet written in Forthlet", {})],
    [("Runs everywhere the talk might be: ", {"bold": True}),
     ("browser, CLI/TUI, desktop", {})],
], size=17)
table(s, Inches(7.1), Inches(1.55), Inches(5.7), [
    ["Forth leaves you to …", "What goes wrong"],
    ["keep the stack layout in your head", "ROT SWAP OVER chains"],
    ["write ( n e -- p ) as a comment", "comment and code drift"],
    ["check arity yourself", "one cell short reads garbage"],
    ["show control flow by discipline", "IF…THEN in BEGIN…REPEAT, one line"],
    ["debug immediate words", "you see the result, not the text"],
], [0.5, 0.5], size=13)
text(s, Inches(7.1), Inches(4.75), Inches(5.7), Inches(1.4),
     "“Forth can do all of this by convention. Tuplet makes it the default and checks it.”",
     size=17, color=GREEN, bold=True)
notes(s, """
Why Forth is the right host (rationale.md section 2): the compiler is open
(IMMEDIATE, POSTPONE, WORD, EVALUATE), so a whole language front end can be
written in Forth and extend the system while it runs. Compile time and run
time use one language. The kernel is small enough to rebuild from its own
source, and the live demo does that. A Tuplet compiler in Forth, on a Forth
whose kernel is Forth, is a short chain to keep honest.

Motivation taxonomy (docs/motivation.md): Forthlet is mostly Academic and
Antic: exploring an idea and the construction techniques, not a production
language.
""")

# ---------------------------------------------------------------- architecture
s = page("What it is, concretely", "Why it exists")
layers = [
    ("Tuplet 2D source  (.flt)", "verbs, rails, tuples, macros (Name!), inline Forth", RGBColor(0x3B, 0x6E, 0xB5)),
    ("Tuplet compiler, in Forth  (src/*.fth, ~2,100 lines)", "lexer · parser · registry · checker · macro expander · lowering", GREEN),
    ("Forthlet's Forth  (kernel + core library, ~730 lines)", "colon definitions, IMMEDIATE, EVALUATE, CATCH/THROW, templates", GOLD),
    ("Token-threaded VM in Rust  (~2,150 lines)", "CLI + REPL + TUI · browser (WASM, ~310 KB) · desktop (Tauri)", NAVY),
]
for i, (t, d, c) in enumerate(layers):
    y = Inches(1.55 + i * 1.12)
    rect(s, Inches(0.8), y, Inches(0.18), Inches(0.95), c)
    box = rect(s, Inches(0.98), y, Inches(7.3), Inches(0.95), WHITE)
    box.line.color.rgb = RGBColor(0xD8, 0xDD, 0xE5)
    text(s, Inches(1.2), y + Inches(0.08), Inches(7), Inches(0.45), t, size=17, bold=True)
    text(s, Inches(1.2), y + Inches(0.5), Inches(7), Inches(0.4), d, size=13, color=MUTED)
    if i < 3:
        text(s, Inches(8.35), y + Inches(0.6), Inches(0.6), Inches(0.6), "▼", size=16, color=MUTED)
bullets(s, Inches(9.0), Inches(1.55), Inches(3.9), Inches(4.8), [
    "Every Tuplet verb becomes a colon definition plus a registry entry",
    "Nothing runs “in Tuplet”: everything runs as Forth",
    "You can drop to Forth anywhere, or ignore Tuplet entirely",
    "Host calls (files, processes, HTTP) only with --allow",
], size=15)
text(s, Inches(0.8), Inches(6.15), Inches(12), Inches(0.5),
     "Line counts as of 2026-12-18 (docs/presentation-outline.md).", size=12, color=MUTED)
notes(s, """
Walk it bottom up: a small VM in Rust (73 primitives), a kernel that Forth
cross-compiles from forth/lib/kernel.fth, Forth-in-Forth layers after
sw-cor24-forth, then the Tuplet compiler as ordinary Forth source in src/
(tokens, lexer, parser, registry, compiler, macros, runtime, traces, repl).

The three front ends share one core: the CLI (with REPL and a 2D TUI
editor), the browser build (WebAssembly in a Web Worker), and the Tauri
desktop app where host calls go through a permission prompt.
""")

# ======================================================= PART 3: WHAT IT SHOWS
s = section("What it shows",
            "A signature is a stack effect; structure is drawn; code that writes code "
            "is checked; every stage is visible.", "Part 3 · What it shows")
notes(s, "Four claims, each backed by something that runs. Keep this part short: the demo follows.")

s = page("A signature is a stack effect", "What it shows")
img(s, "power.png", Inches(0.6), Inches(1.45), w=Inches(8.2))
code(s, Inches(0.6), Inches(3.2), Inches(8.2), Inches(3.55),
     ": Power ( n e -- p )\n"
     "  2 FRAME\n"
     "  1 SLOT 0 > 0= IF .\" error: precondition failed: e > 0\" CR\n"
     "                   PRECONDITION UNFRAME 0 EXIT THEN\n"
     "  1\n"
     "  1 SLOT 0 ?DO\n"
     "    0 SLOT *\n"
     "  LOOP\n"
     "  UNFRAME ;", size=14)
table(s, Inches(9.1), Inches(1.5), Inches(3.75), [
    ["Type", "Prints"],
    ["Power(2, 10)", "1024"],
    ["Power(2)", "arity mismatch: Power expects 2 inputs, got 1"],
    ["2 10 Power .", "1024"],
], [0.42, 0.58], size=12, rowh=0.6)
bullets(s, Inches(9.1), Inches(4.25), Inches(3.8), Inches(2.6), [
    "The rail on the right holds the branches",
    "iff guards a row",
    "Lowered Forth is code you could write by hand (--stages)",
], size=14, gap=6)
notes(s, """
Top: examples/power.flt as drawn in JuliaMono. ▪ mints Power; the signature
⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠ maps an input tuple to an output tuple; the rail
holds three branches: "1 ⟶" starts the result, "loop e times iff e is
positive" is a guarded loop, "n ❪×❫⟶" multiplies into the result.

Bottom: stage 3 of forthlet --stages examples/power.flt. Each generated line
carries a comment with the source row and column (elided here). FRAME/SLOT
are the named-slot mechanism.

Right: the three lines typed at the prompt in the demo. The middle one is
the point: the signature is checked, not a comment.
""")

s = page("What Tuplet adds to Forth", "What it shows")
table(s, Inches(0.6), Inches(1.5), Inches(12.15), [
    ["Addition", "In one line", "See"],
    ["Checked signatures", "the stack effect is the signature; wrong arity is an error before anything runs", "examples/power.flt"],
    ["Named slots", "{x} in inline Forth fetches slot x; no stack juggling", "examples/inline-forth.flt"],
    ["Contracts on inline Forth", "each forth ⟦ … ⟧ fragment's stack effect is checked at run time", "language reference"],
    ["Visible control flow", "branches on a rail, one per row, with guards (iff)", "clamp.flt, gcd.flt"],
    ["Tuples as values", "many inputs and outputs, by name, in signature order", "vectors.flt"],
    ["Checked, hygienic macros", "typed slots, renamed loop variables, errors that point at the call", "macros-user-guide.md"],
    ["Every stage visible", "--stages: source → expanded → Forth → threaded code", "fixtures/stages-*.out"],
    ["Host calls behind a gate", "files, processes, HTTP only with --allow (or the desktop prompt)", "host-calls.md"],
], [0.22, 0.58, 0.20], size=13, rowh=0.55)
notes(s, """
From rationale.md section 4. Close with the framing line: Forth can do all
of this by convention; Tuplet makes it the default and checks it.
""")

s = page("Tuples are stack cells, with names", "What it shows")
img(s, "vectors.png", Inches(0.6), Inches(1.45), w=Inches(12.1))
code(s, Inches(0.6), Inches(4.2), Inches(5.9), Inches(1.0),
     ": V+ ( x1 y1 x2 y2 -- x3 y3 )  ROT + >R + R> ;", size=13)
text(s, Inches(0.6), Inches(5.3), Inches(5.9), Inches(1.0),
     "Plain Forth: the meaning of the four cells lives only in the comment.",
     size=14, color=MUTED)
code(s, Inches(6.8), Inches(4.2), Inches(5.95), Inches(2.4),
     "V+(1, 2, 10, 20)     11 22\n"
     "DivMod₂(17, 5)       3 2\n"
     "V+(coord₂)           error: arity mismatch:\n"
     "                     V+ expects 4 inputs, got 2\n"
     "V+bad(1, 2, 3, 4)    error: stack effect: V+bad\n"
     "                     6:54 forth left 3, expected 2", size=12)
notes(s, """
aːcoord₂ is the two slots a.x and a.y, so the signature is the stack effect
with names. The first error is caught at the call against the registry; the
second at run time, because the inline Forth left 3 cells where the
signature promised 2, and the message names the verb and the source
position. Plain Forth gets the same idioms from lib/core/tuples.fth
(TUPLE:, field words, BOX, CHECKED).
""")

s = page("Macros two ways: the same Enum", "What it shows")
code(s, Inches(0.6), Inches(1.5), Inches(6.0), Inches(2.6),
     "\\ Forth: numbered slots + EVALUATE\n"
     ": ENUM: ( \"type\" \"name...\" -- )\n"
     "  WORD COUNT 0 ARG  0\n"
     "  BEGIN WORD DUP C@ WHILE\n"
     "    COUNT 1 ARG ...\n"
     "    GEN{ ... S\"  CONSTANT {1}\" +TEMPLATE GEN-EVAL\n"
     "  ...", size=12)
code(s, Inches(6.8), Inches(1.5), Inches(5.95), Inches(2.6),
     "-- Tuplet: a typed 2D macro\n"
     "Enum! ⎛tːname  namesːname…⎠ ───‣ ⎛code⎠\n"
     "\n"
     "Enum! pet cat dog\n"
     "pet.print(1)          dog\n"
     "1 pet.next pet.print  cat", size=13)
table(s, Inches(0.6), Inches(4.35), Inches(12.15), [
    ["", "Forth slots (.fth)", "Tuplet 2D macros (.flt)"],
    ["Slots", "{0}–{9}, untyped", "named, typed: name, verb, ℤ, text, block, …"],
    ["Template", "text built from pieces", "quote ⌜ … ⌟ that looks like its output"],
    ["Checking / hygiene", "none: errors come from EVALUATE", "kinds checked at the call's row:col; loop vars renamed"],
    ["Logic while expanding", "any Forth", "quotes, for each, lists, {count of}, {length of}"],
], [0.18, 0.36, 0.46], size=12, rowh=0.42)
notes(s, """
From docs/flt-vs-fth.md. Both run in the same Forth and both end up as
ordinary compiled words. 2D macros don't add power (Forth's compiler was
always open); they add typed arguments, hygiene, readable templates, error
positions, and visible output.

Which to use: 2D macro when you want to read the shape (enums, records,
folds, drawn data); Forth macro when generation needs real logic. They mix:
Life does both.
""")

# ======================================================= PART 4: LIVE DEMO
s = prs.slides.add_slide(BLANK)
bg(s, NAVY)
rect(s, 0, 0, Inches(0.35), H, GOLD)
text(s, Inches(1.0), Inches(0.7), Inches(11), Inches(0.6), "Part 4", size=18, color=GOLD)
text(s, Inches(1.0), Inches(1.15), Inches(11), Inches(1.2), "Live demo", size=60,
     color=WHITE, bold=True)
text(s, Inches(1.0), Inches(2.35), Inches(11), Inches(0.6),
     "sw-vibe-coding.github.io/forthlet   (reload with ⌘⇧R first)",
     size=20, color=RGBColor(0xC9, 0xD1, 0xDE), font=MONO)
steps = [
    ("1 min", "It is a Forth", "2 3 + .    : SQ DUP * ;  7 SQ ."),
    ("3 min", "Power", "Ctrl-Enter · Power(2, 10) · Power(2) · 2 10 Power ."),
    ("2 min", "What it compiles to", "forthlet --stages examples/power.flt"),
    ("4 min", "Macros: Enum!", "Enum! pet cat dog · pet.print(1) · MACROS"),
    ("3 min", "Life", "life.html · Play · Rpentomino · click cells"),
    ("opt.", "Extras", "desktop app · INCLUDE tools.fth  WORDS-LIKE print"),
]
for i, (t, h, k) in enumerate(steps):
    y = Inches(3.25 + i * 0.62)
    text(s, Inches(1.0), y, Inches(1.1), Inches(0.5), t, size=15, color=GOLD, bold=True)
    text(s, Inches(2.1), y, Inches(3.4), Inches(0.5), h, size=17, color=WHITE, bold=True)
    text(s, Inches(5.5), y, Inches(7.5), Inches(0.5), k, size=15,
         color=RGBColor(0xC9, 0xD1, 0xDE), font=MONO)
notes(s, """
LIVE DEMO (about 15 minutes). Full script: docs/presentation-outline.md
section 5. Switch to the browser now.

5.1 It is a Forth: type  2 3 + .  and  : SQ DUP * ;  7 SQ .  -> 5 and 49.
    Optionally click "The kernel rebuilds itself".
5.2 Power: the 2D editor opens on Power. Ctrl-Enter (Cmd-Enter on a Mac),
    then Power(2, 10) -> 1024; Power(2) -> arity mismatch; 2 10 Power . -> 1024.
    Point at the rail.
5.3 Stages: forth/target/debug/forthlet --stages examples/power.flt, or the
    Stages example in the picker. Show stage 3, the lowered Forth.
5.4 Macros: click "Macros: Enum!". Forth version first (ENUM: via EVALUATE),
    then the 2D macro. Type: Enum! pet cat dog / pet.print(1) /
    1 pet.next pet.print / MACROS. Open "Macros, step by step" if time.
5.5 Life: open life.html, press Play. Patterns drawn in source (Pattern!
    Glider), neighbour count drawn (Stencil!), bit work in inline Forth,
    board storage in a top-level gen block. Choose Rpentomino; click cells.

If something goes wrong: Reset (top right of the terminal) boots a fresh
system; after Reset, rerun the macro example before using Enum!.
"1 pet.print ." gives stack underflow: printing verbs return nothing.
""")

# ======================================================= PART 5: Q&A
s = section("Questions and criticisms",
            "Expected from a Forth audience. Answers draw on docs/rationale.md, "
            "docs/flt-vs-fth.md and docs/presentation-outline.md.", "Part 5 · Q&A")
notes(s, "Say the departures plainly before anyone raises them. This audience will notice anyway.")

s = page("Where it departs from Forth, on purpose", "Q&A")
table(s, Inches(0.6), Inches(1.5), Inches(12.15), [
    ["Forth principle", "Forthlet", "The defence"],
    ["minimal syntax: words and whitespace", "glyphs, rails, quotes; layout is syntax", "colorForth already made presentation carry meaning; here, columns"],
    ["interpret a word at a time", "reads a whole file, expands macros, then parses", "macros and checks need the whole picture; Forth underneath is unchanged"],
    ["values on the stack, few locals", "named slots in a frame (FRAME, SLOT)", "readability first; inline Forth can still use the stack"],
    ["stack effects are comments", "signatures are checked", "the contract cannot drift"],
    ["trust the programmer", "inline Forth marked host; host calls gated", "trust is explicit, not removed"],
    ["kernel in assembly, on the metal", "a VM in Rust", "portability, tests, browser; the kernel is still Forth source"],
    ["the whole system in your head", "a ~2,100-line front end on top", "the Forth underneath stays small; the front end is optional"],
], [0.28, 0.32, 0.40], size=12, rowh=0.6)
notes(s, """
From presentation-outline.md section 7 and rationale.md section 8.
What it keeps: the data stack as the meeting point, the dictionary, colon
definitions, IMMEDIATE, POSTPONE, EVALUATE, and the rule that a word exists
once its definition ends.
""")


def qa(title, pairs, note):
    s = page(title, "Q&A")
    n = len(pairs)
    colw = Inches(5.95)
    for i, (q, a) in enumerate(pairs):
        cx = Inches(0.6) + (i % 2) * (colw + Inches(0.25))
        cy = Inches(1.5) + (i // 2) * Inches(2.7)
        card = rect(s, cx, cy, colw, Inches(2.5), WHITE, MSO_SHAPE.ROUNDED_RECTANGLE)
        card.adjustments[0] = 0.05
        card.line.color.rgb = RGBColor(0xD8, 0xDD, 0xE5)
        rect(s, cx, cy + Inches(0.15), Inches(0.1), Inches(2.2), GOLD)
        text(s, cx + Inches(0.3), cy + Inches(0.12), colw - Inches(0.45), Inches(0.75),
             "“" + q + "”", size=15, bold=True, color=NAVY)
        text(s, cx + Inches(0.3), cy + Inches(0.88), colw - Inches(0.45), Inches(1.6),
             a, size=13, color=INK)
    notes(s, note)


qa("“This isn't Forth” and friends", [
    ("This isn't Forth. Forth is about minimalism.",
     "Tuplet isn't minimal; the Forth underneath is. Tuplet is a front end written in "
     "Forth and you can ignore it entirely. The claim isn't that Forth needed this, but "
     "that Forth makes it cheap to build."),
    ("Stack comments are enough. Good programmers don't make arity mistakes.",
     "Comments aren't checked, and they drift. Discipline works for one programmer; for "
     "code read by others, or generated by macros, a checked signature catches it at the "
     "call. Power(2) is a demo you just saw."),
    ("Locals are a crutch. Factor better.",
     "FRAME / SLOT is a readability choice in a notation where values have names. Inline "
     "Forth still works on the stack, and short verbs are still the norm. A trade-off, "
     "not a correction."),
    ("Why not CREATE … DOES> and IMMEDIATE? Forth already has metaprogramming.",
     "It does, and Forthlet uses them: the registry is CREATE … DOES>, Forth macros are "
     "EVALUATE and POSTPONE. 2D macros don't add power; they add typed arguments, "
     "hygiene, readable templates, error positions. See flt-vs-fth.md."),
], """
Tone: agree with the premise where it is true. These are Forth's chosen
trade-offs. Forthlet is an experiment in choosing differently on top of
Forth.
""")

qa("Syntax and layout", [
    ("Glyphs? I want to type my code.",
     "Every glyph has a typed alias (:mint → ▪, :maps → ───‣, :<- → ⟵). Espanso, an "
     "Emacs mode, the TUI and the demo expand them as you type. Glyphs are for reading, "
     "aliases for typing. Fully ASCII source isn't possible yet."),
    ("2D layout is fragile. One column off and it breaks.",
     "True: a rail one column out is a PERR RAIL with row and column. It is a new class "
     "of error and the cost is real; it is the price of visible structure. Fixed-width "
     "fonts and the editor modes keep rails in their column."),
    ("colorForth already did presentation-as-syntax.",
     "The best precedent: Moore himself moved meaning out of plain text. Tuplet uses "
     "position and glyphs rather than colour, which survives plain text files, diffs and "
     "monochrome terminals."),
    ("Why tuples? Forth has the stack.",
     "A tuple is stack cells, named and counted. ⎛nːℤ eːℤ⎠ ───‣ ⎛pːℤ⎠ is ( n e -- p ). "
     "Tuples make several inputs and outputs first-class without leaving the stack model."),
], """
If asked to show aliases live: in the demo's input line type n:::Z and it
becomes nːℤ. input/glyphs.tsv is the single table every input path reads.
""")

qa("Implementation, cost and trust", [
    ("A VM in Rust? Real Forth runs on the metal.",
     "The VM is small and portable and buys a browser demo and a test suite. The kernel is "
     "Forth source that rebuilds itself. It started on COR24 in assembly, so the design "
     "isn't tied to Rust; step 42 plans bootstrapping the VM from Forth."),
    ("What's the overhead?",
     "Unmeasured. Frames, slot access and run-time contract checks (GEN( … )GEN) add work "
     "per call. --stages shows exactly what is generated, so the cost is visible. "
     "Optimising is future work."),
    ("Is it ANS / Forth-2012 compliant?",
     "Not tested. Many standard words are there; some live in an optional tools.fth "
     "(2>R, WITHIN). Treat it as a Forth dialect, a Forth but not a conforming one."),
    ("Was this written by AI? What if the front end has a bug?",
     "Built with Claude Code under a recorded agentrail plan; design and direction are "
     "the author's; claims are backed by scripts/test.sh. Every stage is inspectable "
     "(--stages, MTRACE, .MACRO), and you can always fall back to plain Forth."),
], """
"Who is this for?": people who like Forth's model but want checked
interfaces; people teaching stack languages who want visible structure;
anyone curious whether 2D source can be practical. It is a research
prototype, not a production system.
""")

# ======================================================= PART 6: WHAT REMAINS
s = section("What remains", "Be upfront about the gaps, then show the road.",
            "Part 6 · Next steps")
notes(s, "Two slides: what is missing today, and what is planned.")

s = page("Known gaps, today", "What remains")
bullets(s, Inches(0.6), Inches(1.5), Inches(6.0), Inches(5.3), [
    [("Types: ", {"bold": True}), ("integers (ℤ), text and tuples; no floating point", {})],
    [("Language: ", {"bold": True}), ("no assignment from a verb call", {})],
    ("l ⟵ light.next(l) needs forth ⟦ … ⟧ today", 1),
    ("no nested calls in expressions, print statement, or minted constants", 1),
    ("global storage only via a top-level gen block", 1),
    [("Macros: ", {"bold": True}), ("no code slots; limited expansion arithmetic", {})],
    ("for each over a block has no index; long {name} can shift a rail", 1),
], size=16, gap=6)
bullets(s, Inches(6.9), Inches(1.5), Inches(6.0), Inches(5.3), [
    [("Standards: ", {"bold": True}), ("not tested against ANS or Forth-2012", {})],
    [("Rough edges: ", {"bold": True}), ("source can't be fully ASCII", {})],
    ("each Tuplet verb appears twice in WORDS", 1),
    ("terse errors (PERR RAIL 45:97)", 1),
    [("Performance: ", {"bold": True}), ("not measured or tuned", {})],
    [("COR24: ", {"bold": True}), ("no longer maintained beyond the shared lexer", {})],
    [("People: ", {"bold": True}), ("one author, a few weeks old: a research prototype", {})],
], size=16, gap=6)
notes(s, """
From presentation-outline.md section 8 and rationale.md section 9. Say these
before the audience does. The language and macro gaps are tracked in
macros-user-guide.md section 9 and docs/plan.md.
""")

s = page("Next steps", "What remains")
table(s, Inches(0.6), Inches(1.5), Inches(7.4), [
    ["Saga step (pending)", "What"],
    ["40 emacs-inferior-forthlet", "M-x forthlet-run; C-c C-c sends the 2D definition at point; PERR jumps to source"],
    ["41 flow-approx-in-forth", "flow notation and ≈ predicates computed in Forth, not canned traces"],
    ["42 reva-bootstrap-investigation", "self-hosting roadmap: VM from Forth, then Forthlet in Forthlet"],
    ["43 checker-from-registry", "arity and splicing checks driven by registry shapes"],
    ["44 demo-panes-and-docs", "registry/tokens pane; side-by-side Stages view linked to source rows"],
    ["50 sudoku-demo", "puzzle drawn as a grid; macros generate the 27 unit checks"],
    ["after the demo", "ENUMS: list every enum type made in the session"],
], [0.36, 0.64], size=12, rowh=0.58)
bullets(s, Inches(8.3), Inches(1.5), Inches(4.6), Inches(5.3), [
    [("Longer term", {"bold": True, "color": NAVY})],
    "Self-hosting: Rust → Forth, then Forth → .flt",
    "COR24 retrofit: the same layers on the dev board",
    "Syntax registry: user-minted forms (do _ while _ end, unless _ do _ end)",
    "Tuple model and verb refinements; demure typing",
    "Measure cost; optimise frames and contract checks",
    "ANS test suite; fully ASCII source; friendlier errors",
], size=15, gap=7)
notes(s, """
Pending steps come from .agentrail/steps (saga forth-first-reva, current
step 40). ENUMS is the deferred item in docs/plan.md, planned right after
this demo.

Longer-term items come from the README goals (self-hosting, two hosts),
docs/plan.md "Later Sagas" (2D parser generalization, extensible syntax and
minted forms, verb refinement inspection, tuple model expansion), the
parity plan's roadmap (syntax-registry, forth-lowering-generalization) and
the costs in rationale.md.

Invite contributions or feedback here: which of these would make it useful
to you?
""")

# ---------------------------------------------------------------- closing
s = prs.slides.add_slide(BLANK)
bg(s, NAVY)
s.shapes.add_picture(os.path.join(ROOT, "images", "forthlet-dragon.jpg"),
                     Inches(9.3), Inches(0.8), Inches(3.3), Inches(3.3))
text(s, Inches(0.7), Inches(0.8), Inches(8.4), Inches(0.9), "Summary", size=44,
     color=WHITE, bold=True)
rect(s, Inches(0.75), Inches(1.75), Inches(1.2), Inches(0.07), GOLD)
rows = [
    ("Forth stays:", "stack, dictionary, colon definitions, open compiler, self-rebuilding kernel"),
    ("Tuplet adds:", "checked signatures, visible control flow, typed hygienic macros, inspectable stages"),
    ("2D is optional", "for running code (everything lowers to Forth), and essential for the checks"),
]
for i, (a, b) in enumerate(rows):
    y = Inches(2.15 + i * 0.95)
    text(s, Inches(0.7), y, Inches(8.4), Inches(0.9),
         [[(a + "  ", {"bold": True, "color": GOLD}), (b, {"color": WHITE})]], size=20)
text(s, Inches(0.7), Inches(5.3), Inches(12), Inches(1.4),
     ["Try it:   sw-vibe-coding.github.io/forthlet",
      "Source:   github.com/sw-vibe-coding/forthlet",
      "Questions?"],
     size=20, color=RGBColor(0xC9, 0xD1, 0xDE), font=MONO)
notes(s, """
Close on the three bullets, then open the floor. Keep the browser tab with
the live demo open for questions that want a demonstration.
""")

prs.save(OUT)
print("wrote", OUT, "slides:", len(prs.slides))
