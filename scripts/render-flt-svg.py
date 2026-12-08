"""Render Tuplet 2D source as an SVG image drawn in JuliaMono.

GitHub shows code blocks in the browser's monospace font, and many fonts
draw some Tuplet glyphs (such as the long arrows) wider than one column,
which breaks the 2D alignment. This script draws every character from
JuliaMono's own outlines at an exact column position, so the image lines
up everywhere and needs no font on the reader's machine.

Usage:
    .venv/bin/python scripts/render-flt-svg.py SOURCE OUT.svg [--theme light|dark]
        [--font PATH] [--size PX]

SOURCE is a text file; tabs are not allowed (columns must be exact).
"""

import argparse
import pathlib
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

DEFAULT_FONT = pathlib.Path.home() / "Library/Fonts/JuliaMono-Regular.ttf"

THEMES = {
    # GitHub's code-block colours, so the image sits naturally in a README.
    "light": {"bg": "#f6f8fa", "fg": "#1f2328", "border": "#d1d9e0"},
    "dark": {"bg": "#151b23", "fg": "#e6edf3", "border": "#3d444d"},
}


def render(text: str, font: TTFont, size: float, theme: dict) -> str:
    lines = text.rstrip("\n").split("\n")
    if any("\t" in line for line in lines):
        sys.exit("render-flt-svg: tabs are not allowed in the source")
    cmap = font.getBestCmap()
    glyphs = font.getGlyphSet()
    upm = font["head"].unitsPerEm
    scale = size / upm
    advance = font["hmtx"]["space"][0] * scale
    line_height = size * 1.45
    ascent = font["hhea"].ascent * scale
    pad = size

    missing = sorted({ch for line in lines for ch in line if ord(ch) not in cmap and ch != " "})
    if missing:
        names = ", ".join(f"{ch} U+{ord(ch):04X}" for ch in missing)
        sys.exit(f"render-flt-svg: the font has no glyph for: {names}")

    width = max(len(line) for line in lines) * advance + 2 * pad
    height = len(lines) * line_height + 2 * pad - (line_height - size * 1.2)
    paths = []
    for row, line in enumerate(lines):
        baseline = pad + row * line_height + ascent
        for col, ch in enumerate(line):
            if ch == " ":
                continue
            pen = SVGPathPen(glyphs)
            x = pad + col * advance
            # Font units are y-up; SVG is y-down.
            glyphs[cmap[ord(ch)]].draw(TransformPen(pen, (scale, 0, 0, -scale, x, baseline)))
            d = pen.getCommands()
            if d:
                paths.append(d)

    title = "\n".join(lines)
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width:.0f}" height="{height:.0f}" '
        f'viewBox="0 0 {width:.2f} {height:.2f}" role="img">\n'
        f"<title>{escape(title)}</title>\n"
        f'<rect x="0.5" y="0.5" width="{width - 1:.2f}" height="{height - 1:.2f}" rx="6" '
        f'fill="{theme["bg"]}" stroke="{theme["border"]}"/>\n'
        f'<path fill="{theme["fg"]}" d="{" ".join(paths)}"/>\n'
        "</svg>\n"
    )


def escape(s: str) -> str:
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("source", type=pathlib.Path)
    p.add_argument("out", type=pathlib.Path)
    p.add_argument("--theme", choices=THEMES, default="light")
    p.add_argument("--font", type=pathlib.Path, default=DEFAULT_FONT)
    p.add_argument("--size", type=float, default=16.0)
    a = p.parse_args()
    font = TTFont(a.font)
    svg = render(a.source.read_text(encoding="utf-8"), font, a.size, THEMES[a.theme])
    a.out.write_text(svg, encoding="utf-8")


if __name__ == "__main__":
    main()
