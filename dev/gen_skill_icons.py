#!/usr/bin/env python3
"""Generates placeholder skill icons (64x64 SVG) into _Assets/UI/SkillIcons/.
File names match the `skill_name` of each SkillNode. Run from anywhere:
	python3 dev/gen_skill_icons.py
Edit a glyph function and re-run to regenerate. Delete this file once real art replaces the icons."""
import math
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_Assets", "UI", "SkillIcons")

W = "#ffffff"
GLYPH_SCALE = 0.76  # glyph size relative to the 64x64 tile, keeps it off the edges
GOLD = "#f5c542"
GREEN = "#8fd16a"
WOOD = "#e0b78a"
DARK = "#1c1c24"

CATEGORY_COLOR = {
	"Mobility": "#2f6bb3",
	"Marksmanship": "#b0442f",
	"Deception": "#7a45ad",
	"Detection": "#1f8a84",
	"Mercantilism": "#a0801f",
}


def f(v):
	return ("%.2f" % v).rstrip("0").rstrip(".")


def head(x, y, ang, size=8, fill=W):
	"""Arrow head with its tip at (x, y), pointing along angle `ang` (radians)."""
	bx, by = x - size * math.cos(ang), y - size * math.sin(ang)
	px, py = -math.sin(ang) * size * 0.6, math.cos(ang) * size * 0.6
	pts = [(x, y), (bx + px, by + py), (bx - px, by - py)]
	return '<polygon points="%s" fill="%s" stroke="none"/>' % (" ".join("%s,%s" % (f(a), f(b)) for a, b in pts), fill)


def arrow(x1, y1, x2, y2, op=1.0, size=8, width=3.5):
	ang = math.atan2(y2 - y1, x2 - x1)
	ex, ey = x2 - size * 0.6 * math.cos(ang), y2 - size * 0.6 * math.sin(ang)
	return '<g opacity="%s"><line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="%s"/>%s</g>' % (
		f(op), f(x1), f(y1), f(ex), f(ey), f(width), head(x2, y2, ang, size))


def star(cx, cy, r, fill=W):
	return '<path d="M%s %s Q%s %s %s %s Q%s %s %s %s Q%s %s %s %s Q%s %s %s %s Z" fill="%s" stroke="none"/>' % (
		f(cx), f(cy - r), f(cx), f(cy), f(cx + r), f(cy), f(cx), f(cy), f(cx), f(cy + r),
		f(cx), f(cy), f(cx - r), f(cy), f(cx), f(cy), f(cx), f(cy - r), fill)


def burst(cx, cy, r_out, r_in, n, fill):
	pts = []
	for i in range(n * 2):
		r = r_out if i % 2 == 0 else r_in
		a = math.pi * i / n - math.pi / 2
		pts.append("%s,%s" % (f(cx + r * math.cos(a)), f(cy + r * math.sin(a))))
	return '<polygon points="%s" fill="%s" stroke="none"/>' % (" ".join(pts), fill)


def figure(cx, cy, op=1.0):
	return ('<g opacity="%s" fill="%s" stroke="none"><circle cx="%s" cy="%s" r="7"/>'
		'<path d="M%s %s V%s Q%s %s %s %s Q%s %s %s %s V%s Z"/></g>') % (
		f(op), W, f(cx), f(cy - 11),
		f(cx - 13), f(cy + 18), f(cy + 14), f(cx - 13), f(cy + 1), f(cx), f(cy + 1),
		f(cx + 13), f(cy + 1), f(cx + 13), f(cy + 14), f(cy + 18))


EYE = "M5 32 Q32 8 59 32 Q32 56 5 32 Z"


def tree(cx, cy, s=1.0):
	g = '<g transform="translate(%s %s) scale(%s)" stroke="none">' % (f(cx), f(cy), f(s))
	g += '<rect x="-4" y="6" width="8" height="18" rx="2" fill="%s"/>' % WOOD
	for x, y, r in ((0, -12, 14), (-11, -2, 11), (11, -2, 11), (0, 2, 11)):
		g += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (x, y, r, GREEN)
	return g + "</g>"


def coin(cx, cy, r):
	return '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="2.5"/>' % (f(cx), f(cy), f(r), GOLD, W)


def mobility_bg():
	return CATEGORY_COLOR["Mobility"]


# --- glyphs: name -> (category, svg body, needs_bg_color) ---

def glyphs(bg):
	g = {}

	# Mobility
	g["Athlete"] = ("Mobility",
		'<circle cx="39" cy="14" r="5.5" fill="%s" stroke="none"/>'
		'<path d="M37 22 L31 38 M37 25 L46 31 M36 26 L27 28 M31 38 L39 46 L37 57 M31 38 L22 44 L14 42"/>'
		'<path d="M6 20 H16 M4 30 H12 M7 40 H13" opacity="0.6" stroke-width="3"/>')
	g["Blink"] = ("Mobility",
		'<circle cx="15" cy="32" r="8" stroke-dasharray="3.5 3.5" opacity="0.8"/>'
		'<circle cx="49" cy="32" r="9" fill="%s" stroke="none"/>' % W +
		arrow(26, 32, 37, 32, size=7) + star(52, 14, 6, "#ffe27a"))
	g["ArrowSwap"] = ("Mobility",
		arrow(8, 56, 40, 24) +
		'<circle cx="46" cy="18" r="11" stroke-dasharray="3.5 3.5"/>'
		'<path d="M52 36 A12 12 0 0 1 36 52" opacity="0.8"/>' + head(36, 52, math.radians(170), 6))
	g["Dodge"] = ("Mobility",
		figure(18, 38, 0.3) + arrow(18, 3, 18, 21, size=7) +
		'<path d="M28 12 Q40 3 46 14" stroke-width="3"/>' + head(46, 18, math.radians(75), 7) +
		figure(46, 38))
	g["UncannyReflexes"] = ("Mobility",
		'<path d="M36 6 L16 36 H29 L25 58 L47 26 H34 Z" fill="#ffe27a" stroke="none"/>'
		'<circle cx="32" cy="32" r="26" opacity="0.5" stroke-dasharray="5 5"/>')

	# Marksmanship
	g["Quickdraw"] = ("Marksmanship",
		'<path d="M14 8 Q42 32 14 56"/><path d="M14 8 L14 56" stroke-width="2"/>' + arrow(14, 32, 56, 32) +
		'<circle cx="47" cy="48" r="10" fill="%s"/><path d="M47 48 V42 M47 48 H52" stroke-width="2.5"/>' % bg)
	g["Quickshot"] = ("Marksmanship",
		arrow(4, 32, 22, 32, op=0.4, size=7) + arrow(20, 32, 40, 32, op=0.7, size=7) + arrow(38, 32, 60, 32, size=8))
	g["Multishot"] = ("Marksmanship",
		arrow(8, 32, 56, 12) + arrow(8, 32, 58, 32) + arrow(8, 32, 56, 52))
	g["ExplosiveShot"] = ("Marksmanship",
		burst(41, 24, 20, 10, 9, "#ffb02e") + arrow(6, 58, 38, 28))
	g["DrawStrength"] = ("Marksmanship",
		'<path d="M44 6 Q62 32 44 58"/><path d="M44 6 L16 32 L44 58" stroke-width="2.5"/>' + arrow(16, 32, 56, 32) +
		'<path d="M6 22 L12 15 L18 22" stroke="#ffe27a" stroke-width="3"/>')
	g["PiercingShot"] = ("Marksmanship",
		'<rect x="27" y="10" width="10" height="44" rx="2" fill="%s" fill-opacity="0.35"/>' % W + arrow(4, 32, 60, 32))
	g["EtherealShot"] = ("Marksmanship",
		'<g stroke-dasharray="4 4" opacity="0.85"><line x1="4" y1="13" x2="50" y2="13"/></g>' + head(60, 13, 0, 9) +
		figure(44, 42) +
		'<path d="M7 36 H21 L14 47 Z M14 47 L7 58 H21 Z" stroke-width="2.5"/>')
	g["EnsnaringShot"] = ("Marksmanship",
		'<g stroke-width="2" opacity="0.85"><circle cx="40" cy="28" r="20"/><circle cx="40" cy="28" r="10"/>'
		'<path d="M40 8 V48 M20 28 H60 M26 14 L54 42 M54 14 L26 42"/></g>' + arrow(4, 58, 38, 30))

	# Deception
	g["Illusion"] = ("Deception", figure(12, 34, 0.3) + figure(52, 34, 0.3) + figure(32, 34))
	g["Hide"] = ("Deception",
		'<path d="%s"/><circle cx="32" cy="32" r="8"/>' % EYE +
		'<line x1="10" y1="56" x2="54" y2="8" stroke="%s" stroke-width="9"/>' % bg +
		'<line x1="10" y1="56" x2="54" y2="8"/>')
	g["Disguise"] = ("Deception",
		tree(32, 28, 1.0) + '<circle cx="25" cy="30" r="4.5" fill="%s" stroke="none"/>' % W +
		'<circle cx="39" cy="30" r="4.5" fill="%s" stroke="none"/>' % W +
		'<circle cx="26" cy="30.5" r="2" fill="%s" stroke="none"/><circle cx="40" cy="30.5" r="2" fill="%s" stroke="none"/>' % (DARK, DARK))
	g["Blur"] = ("Deception", figure(20, 34, 0.2) + figure(28, 34, 0.45) + figure(38, 34))
	g["SoundDecoy"] = ("Deception",
		'<path d="M8 25 H19 L32 14 V50 L19 39 H8 Z" fill="%s" stroke-width="2.5"/>' % W +
		'<path d="M40 23 Q47 32 40 41"/><path d="M47 16 Q61 32 47 48" opacity="0.7"/>')

	# Detection
	g["OnTheWind"] = ("Detection",
		'<path d="M6 22 H34 a6.5 6.5 0 1 0 -6.5 -6.5"/><path d="M6 34 H48 a7 7 0 1 1 -7 7"/><path d="M6 46 H28"/>')
	g["KeenEyes"] = ("Detection",
		'<path d="%s"/><circle cx="32" cy="32" r="9" fill="%s" stroke="none"/>' % (EYE, "#ffe27a") +
		'<circle cx="32" cy="32" r="4" fill="%s" stroke="none"/>' % DARK)
	g["EldritchSight"] = ("Detection",
		'<path d="M5 36 Q32 12 59 36 Q32 60 5 36 Z"/><ellipse cx="32" cy="36" rx="4.5" ry="10" fill="#b6ff6a" stroke="none"/>'
		'<path d="M32 4 V11 M17 9 L20 15 M47 9 L44 15" stroke="#b6ff6a" stroke-width="3"/>')
	g["LookBeyond"] = ("Detection",
		'<circle cx="26" cy="26" r="18"/><path d="M39 39 L57 57" stroke-width="6"/>' + tree(26, 25, 0.55) +
		'<circle cx="22" cy="23" r="3.2" fill="%s" stroke="none"/><circle cx="30" cy="23" r="3.2" fill="%s" stroke="none"/>' % (W, W) +
		'<circle cx="22.5" cy="23.3" r="1.4" fill="%s" stroke="none"/><circle cx="30.5" cy="23.3" r="1.4" fill="%s" stroke="none"/>' % (DARK, DARK))
	g["PixieDust"] = ("Detection",
		star(26, 36, 18) + star(48, 15, 9, "#ffe27a") + star(51, 47, 6) + star(11, 12, 6) +
		'<circle cx="12" cy="52" r="2.5" fill="%s" stroke="none"/><circle cx="58" cy="30" r="2" fill="%s" stroke="none"/>' % (W, W))

	# Mercantilism
	g["GreedIsGood"] = ("Mercantilism",
		'<path d="M14 44 V51 A18 6.5 0 0 0 50 51 V44" fill="%s" stroke="%s" stroke-width="2.5"/>' % ("#d8a92c", W) +
		'<ellipse cx="32" cy="44" rx="18" ry="6.5" fill="%s" stroke="%s" stroke-width="2.5"/>' % (GOLD, W) +
		'<path d="M14 32 V39 A18 6.5 0 0 0 50 39 V32" fill="%s" stroke="%s" stroke-width="2.5"/>' % ("#d8a92c", W) +
		'<ellipse cx="32" cy="32" rx="18" ry="6.5" fill="%s" stroke="%s" stroke-width="2.5"/>' % (GOLD, W) +
		'<path d="M14 20 V27 A18 6.5 0 0 0 50 27 V20" fill="%s" stroke="%s" stroke-width="2.5"/>' % ("#d8a92c", W) +
		'<ellipse cx="32" cy="20" rx="18" ry="6.5" fill="%s" stroke="%s" stroke-width="2.5"/>' % (GOLD, W) +
		star(50, 8, 6, W))
	g["Gambler"] = ("Mercantilism",
		'<g transform="rotate(12 32 32)"><rect x="12" y="12" width="40" height="40" rx="7" fill="%s" stroke="none"/>' % W +
		"".join('<circle cx="%s" cy="%s" r="3.8" fill="%s" stroke="none"/>' % (x, y, DARK)
			for x, y in ((22, 22), (42, 22), (32, 32), (22, 42), (42, 42))) + "</g>")
	g["Investor"] = ("Mercantilism",
		coin(17, 45, 10) + '<path d="M22 36 L34 28 L41 34 L55 18"/>' + head(58, 15, math.radians(-50), 9))
	return g


NOT_IMPL_OUT = os.path.join(OUT, "NotImplemented")
NOT_IMPL_BG = "#4a4a52"
NOT_IMPL_BORDER = "#2a2a30"
HAZARD_YELLOW = "#ffcc33"


def hazard_ribbon():
	"""Yellow/black construction ribbon across the bottom-right corner of the 64x64 tile."""
	band = "30,64 64,30 64,44 44,64"
	s = ('<defs><clipPath id="band"><polygon points="%s"/></clipPath>'
		'<clipPath id="tile"><rect x="1.5" y="1.5" width="61" height="61" rx="10"/></clipPath></defs>') % band
	s += '<g clip-path="url(#tile)"><polygon points="%s" fill="%s"/>' % (band, HAZARD_YELLOW)
	# black stripes as parallelograms from the band's lower edge (x+y=94) to its upper edge (x+y=108),
	# slanted by `shift` along the band; the tile clip trims what sticks out past the tile edge
	w, shift = 3.5, 4.0
	for u in range(-10, 44, 7):
		pts = [(30 + u, 64 - u), (30 + u + w, 64 - u - w), (37 + u + w + shift, 71 - u - w - shift), (37 + u + shift, 71 - u - shift)]
		s += '<polygon points="%s" fill="%s"/>' % (" ".join("%s,%s" % (f(a), f(b)) for a, b in pts), DARK)
	return s + "</g>"


def build():
	os.makedirs(OUT, exist_ok=True)
	os.makedirs(NOT_IMPL_OUT, exist_ok=True)
	names = []
	for cat, col in CATEGORY_COLOR.items():
		bg = col
		for name, (c, body) in glyphs(bg).items():
			if c != cat:
				continue
			border = "#%02x%02x%02x" % tuple(int(int(col[i:i + 2], 16) * 0.55) for i in (1, 3, 5))
			svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">\n'
				'<rect x="1.5" y="1.5" width="61" height="61" rx="10" fill="%s" stroke="%s" stroke-width="3"/>\n'
				'<g transform="translate(32 32) scale(%s) translate(-32 -32)" fill="none" stroke="%s" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round">%s</g>\n'
				'</svg>\n') % (col, border, GLYPH_SCALE, W, body)
			with open(os.path.join(OUT, name + ".svg"), "w") as fh:
				fh.write(svg)
			# "not implemented" variant: grey tile, faded glyph, construction ribbon in the corner
			grey_body = glyphs(NOT_IMPL_BG)[name][1]
			svg_ni = ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">\n'
				'<rect x="1.5" y="1.5" width="61" height="61" rx="10" fill="%s" stroke="%s" stroke-width="3"/>\n'
				'<g opacity="0.45" transform="translate(32 32) scale(%s) translate(-32 -32)" fill="none" stroke="%s" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round">%s</g>\n'
				'%s\n'
				'<rect x="1.5" y="1.5" width="61" height="61" rx="10" fill="none" stroke="%s" stroke-width="3"/>\n'
				'</svg>\n') % (NOT_IMPL_BG, NOT_IMPL_BORDER, GLYPH_SCALE, W, grey_body, hazard_ribbon(), NOT_IMPL_BORDER)
			with open(os.path.join(NOT_IMPL_OUT, name + ".svg"), "w") as fh:
				fh.write(svg_ni)
			names.append(name)
	print(len(names), "icons written to", os.path.normpath(OUT), "(+ NotImplemented/ variants)")


if __name__ == "__main__":
	build()
