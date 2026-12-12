#!/usr/bin/env python3
"""Builds the Play feature graphic SVGs (1024x500), one per language.

Text is converted to outlines with fontTools, so the SVGs render the same
everywhere without the font installed. Needs Inter (OFL) and fontTools.

Usage: python3 design/make_feature_graphic.py [fonts_dir]
"""
import sys
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

FONTS = Path(sys.argv[1] if len(sys.argv) > 1 else "/usr/share/fonts/opentype/inter")
OUT = Path(__file__).parent

BG, TRACK, AMBER, CREAM = "#1E3A2F", "#2F5A49", "#F2B035", "#F5F1E6"
WIDTH, HEIGHT = 1024, 500
TEXT_X, TEXT_MAX_W = 400, 560
# Baselines and size chosen so the text block is centred on the mark.
TITLE_Y, TAGLINE_Y, TAGLINE_SIZE = 250, 312, 40

TAGLINES = {
    "en": ["Improve your chess"],
    "es": ["Mejora tu ajedrez"],
}


def outline(font, text, size):
    """Returns (svg path data at origin, advance width) for [text]."""
    glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
    scale = size / font["head"].unitsPerEm
    pen = SVGPathPen(glyphs)
    x = 0.0
    for ch in text:
        name = cmap[ord(ch)]
        # Flip Y: font units go up, SVG goes down.
        tpen = TransformPen(pen, (scale, 0, 0, -scale, x, 0))
        glyphs[name].draw(tpen)
        x += glyphs[name].width * scale
    return pen.getCommands(), x


def fit_size(font, text, size, max_w):
    _, w = outline(font, text, size)
    return size if w <= max_w else size * max_w / w


def build(lang):
    bold = TTFont(FONTS / "Inter-Bold.otf")
    medium = TTFont(FONTS / "Inter-Medium.otf")

    title_size = fit_size(bold, "ChessProve", 96, TEXT_MAX_W)
    lines = TAGLINES[lang]
    tag_size = min(fit_size(medium, line, TAGLINE_SIZE, TEXT_MAX_W) for line in lines)

    title_d, _ = outline(bold, "ChessProve", title_size)
    parts = [
        f'<path transform="translate({TEXT_X},{TITLE_Y})" fill="{CREAM}" d="{title_d}"/>'
    ]
    for i, line in enumerate(lines):
        d, _ = outline(medium, line, tag_size)
        y = TAGLINE_Y + i * tag_size * 1.35
        parts.append(
            f'<path transform="translate({TEXT_X},{y:.1f})" fill="{CREAM}" '
            f'fill-opacity="0.85" d="{d}"/>'
        )

    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}">
  <!-- Play feature graphic ({lang}): app mark on the left, name and tagline as outlines. -->
  <rect width="{WIDTH}" height="{HEIGHT}" fill="{BG}"/>
  <g transform="translate(205,250) scale(3.9) translate(-50,-50)">
    <circle cx="50" cy="50" r="36" fill="none" stroke="{TRACK}" stroke-width="7"/>
    <circle cx="50" cy="50" r="36" fill="none" stroke="{AMBER}" stroke-width="7"
            stroke-dasharray="170 226" stroke-linecap="round" transform="rotate(-90 50 50)"/>
    <g transform="translate(50,50) scale(0.55) translate(-46,-52)" fill="{CREAM}">
      <circle cx="46" cy="30" r="11"/>
      <rect x="34" y="43" width="24" height="5" rx="2"/>
      <path d="M39 46 Q36 62 29 74 L63 74 Q56 62 53 46 Z"/>
      <rect x="24" y="72" width="44" height="8" rx="3"/>
    </g>
  </g>
  {chr(10).join("  " + p for p in parts).strip()}
</svg>
"""


for lang in TAGLINES:
    path = OUT / f"feature_graphic_{lang}.svg"
    path.write_text(build(lang), encoding="utf-8")
    print("wrote", path)