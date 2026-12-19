"""Draws the surfaces of the interface into assets/ui: enamelled plates, paper, blueprint and the stencilled name.
Nothing is downloaded. Run: python tools/textures/make_ui.py   (then import in Godot)"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui")
FONT = "C:/Windows/Fonts/bahnschrift.ttf"   # only its shapes are painted into the picture of the name
S = 4   # drawn larger, then made smaller
rng = np.random.default_rng(7)
random.seed(7)

ENAMEL = (64, 80, 70)
EDGE = (27, 34, 29)
CREAM = (242, 236, 217)
PAPER = (235, 229, 211)
BLUE = (31, 54, 64)


def noise(w, h, cell, seamless=True):
	"""Soft seamless noise, -1..1."""
	n = max(2, round(w / cell)), max(2, round(h / cell))
	g = rng.uniform(-1, 1, (n[1], n[0]))
	x = np.arange(w) / w * n[0]
	y = np.arange(h) / h * n[1]
	xi, yi = x.astype(int), y.astype(int)
	fx, fy = x - xi, (y - yi)[:, None]
	fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
	a = g[yi % n[1]][:, xi % n[0]]
	b = g[yi % n[1]][:, (xi + 1) % n[0]]
	c = g[(yi + 1) % n[1]][:, xi % n[0]]
	d = g[(yi + 1) % n[1]][:, (xi + 1) % n[0]]
	return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def mask(size, box, r):
	"""Rounded rectangle, smooth."""
	im = Image.new("L", (size * S, size * S), 0)
	ImageDraw.Draw(im).rounded_rectangle([v * S for v in box[:2]] + [v * S - 1 for v in box[2:]], r * S, fill=255)
	return np.asarray(im.resize((size, size), Image.LANCZOS), np.float32) / 255


def over(rgb, a, col, m):
	"""Paints a colour through a mask."""
	for k in range(3):
		rgb[..., k] = rgb[..., k] * (1 - m) + col[k] * m
	return rgb


def chips(size, box, n, reach, inside):
	"""Where the enamel has come off: small blots at the corners only, so nothing is stretched."""
	im = Image.new("L", (size * S, size * S), 0)
	d = ImageDraw.Draw(im)
	x0, y0, x1, y1 = box
	for _ in range(n):
		c = random.choice([(x0, y0), (x1, y0), (x0, y1), (x1, y1)])
		along = random.uniform(1, reach)
		deep = random.uniform(-0.6, 0.7)
		sx, sy = (1 if c[0] == x0 else -1), (1 if c[1] == y0 else -1)
		p = (c[0] + sx * along, c[1] + sy * deep) if random.random() < 0.5 else (c[0] + sx * deep, c[1] + sy * along)
		r = random.uniform(0.5, 1.5)
		pts = [(p[0] * S + math.cos(t) * r * S * random.uniform(0.6, 1.2), p[1] * S + math.sin(t) * r * S * random.uniform(0.6, 1.2)) for t in np.linspace(0, 6.28, 9)[:-1]]
		d.polygon(pts, fill=255)
	return np.asarray(im.resize((size, size), Image.LANCZOS), np.float32) / 255 * inside


def plate(name, size, pad, base, line=0.20, screws=False, shadow=0.42, wear=14, rad=4, sheet=False):
	"""Enamelled steel: dark rim, light upper edge, a fine cream line as on enamel signs. pad: room for the shadow."""
	box = (pad, pad, size - pad, size - pad)
	body = mask(size, box, rad)
	inner = mask(size, (pad + 1, pad + 1, size - pad - 1, size - pad - 1), rad - 1)
	rgb = np.zeros((size, size, 3), np.float32) + np.array(EDGE, np.float32)
	grain = noise(size, size, 3) * 1.1 + noise(size, size, 24) * 1.6
	col = np.array(base, np.float32)[None, None] + grain[..., None]
	for k in range(3):
		rgb[..., k] = rgb[..., k] * (1 - inner) + col[..., k] * inner
	top = np.clip(inner - np.roll(inner, 1, 0), 0, 1)
	bot = np.clip(inner - np.roll(inner, -1, 0), 0, 1)
	over(rgb, None, tuple(min(255, c + 46) for c in base), top * 0.8)
	over(rgb, None, EDGE, bot * 0.55)
	if line:
		a = mask(size, (pad + 4, pad + 4, size - pad - 4, size - pad - 4), 2.5)
		b = mask(size, (pad + 5, pad + 5, size - pad - 5, size - pad - 5), 1.5)
		over(rgb, None, CREAM, np.clip(a - b, 0, 1) * line)
	if wear:
		c = chips(size, box, wear, 18, inner)
		over(rgb, None, (38, 33, 28), c * 0.85)
		over(rgb, None, (112, 74, 48), np.clip(c - np.roll(c, 1, 1), 0, 1) * 0.5)
	if screws:
		for cx in (pad + 10.5, size - pad - 10.5):
			for cy in (pad + 10.5, size - pad - 10.5):
				im = Image.new("L", (size * S, size * S), 0)
				d = ImageDraw.Draw(im)
				d.ellipse([(cx - 3.4) * S, (cy - 3.4) * S, (cx + 3.4) * S, (cy + 3.4) * S], fill=255)
				m = np.asarray(im.resize((size, size), Image.LANCZOS), np.float32) / 255
				over(rgb, None, (28, 33, 30), np.roll(m, 1, 0) * 0.5)
				over(rgb, None, (126, 134, 124), m)
				over(rgb, None, (168, 176, 163), np.clip(m - np.roll(m, 1, 0), 0, 1) * 0.8)
				im = Image.new("L", (size * S, size * S), 0)
				t = random.uniform(0, math.pi)
				v = (math.cos(t) * 3 * S, math.sin(t) * 3 * S)
				ImageDraw.Draw(im).line([cx * S - v[0], cy * S - v[1], cx * S + v[0], cy * S + v[1]], fill=255, width=S)
				over(rgb, None, (44, 48, 43), np.asarray(im.resize((size, size), Image.LANCZOS), np.float32) / 255)
	if sheet:   # paper in an enamelled frame
		m = mask(size, (pad + 5, pad + 5, size - pad - 5, size - pad - 5), 1.5)
		over(rgb, None, EDGE, np.clip(mask(size, (pad + 4, pad + 4, size - pad - 4, size - pad - 4), 2) - m, 0, 1) * 0.6)
		col = np.array(PAPER, np.float32)[None, None] + (noise(size, size, 2) * 1.5 + noise(size, size, 7) + noise(size, size, 40) * 1.6)[..., None]
		for k in range(3):
			rgb[..., k] = rgb[..., k] * (1 - m) + col[..., k] * m
	alpha = body
	if shadow:
		sh = Image.fromarray((mask(size, (pad, pad + 3, size - pad, size - pad + 3), rad) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(pad * 0.36))
		sh = np.asarray(sh, np.float32) / 255 * shadow
		alpha = body + sh * (1 - body)
		k = np.where(alpha > 0, body / np.maximum(alpha, 1e-4), 1)
		rgb = rgb * k[..., None] + np.array([10, 14, 11]) * (1 - k[..., None])
	save(name, rgb, alpha)


def paper(name, size, base, edge, pad=0, strength=1.0):
	inner = mask(size, (1, 1, size - 1, size - 1), 1)
	body = mask(size, (0, 0, size, size), 2)
	col = np.array(base, np.float32)[None, None] + ((noise(size, size, 2) * 1.5 + noise(size, size, 7) * 1.0 + noise(size, size, 40) * 1.6) * strength)[..., None]
	rgb = np.zeros((size, size, 3), np.float32) + np.array(edge, np.float32)
	for k in range(3):
		rgb[..., k] = rgb[..., k] * (1 - inner) + col[..., k] * inner
	save(name, rgb, body)


def blueprint(name, size=240, step=24):
	"""Seamless sheet with a fine grid, every fifth line a little stronger."""
	col = np.array(BLUE, np.float32)[None, None] + (noise(size, size, 3) * 1.2 + noise(size, size, 60) * 2.2 + noise(size, size, 17) * 1.2)[..., None]
	rgb = np.repeat(col, 1, 2) if col.shape[2] == 3 else col
	rgb = np.broadcast_to(rgb, (size, size, 3)).copy()
	m = np.zeros((size, size), np.float32)
	m[::step, :] = 0.055
	m[:, ::step] = 0.055
	m[::step * 5, :] = 0.11
	m[:, ::step * 5] = 0.11
	over(rgb, None, (205, 228, 226), m)
	save(name, rgb, np.ones((size, size), np.float32))


def stencil(name, text, size, width):
	"""The name of the game as it would be sprayed through a stencil on a crate: bridges, a little missing paint."""
	f = ImageFont.truetype(FONT, size * 2)
	f.set_variation_by_axes([700, 87])
	gap = size * 2 * 0.085
	w = int(sum(f.getlength(c) + gap for c in text) + 40)
	h = int(size * 2 * 1.15)
	im = Image.new("L", (w, h), 0)
	d = ImageDraw.Draw(im)
	x = 16.0
	top = size * 2 * 0.02
	cut = []
	box = f.getbbox("H")
	mid = (box[1] + box[3]) / 2 + top
	for c in text:
		d.text((x, top), c, font=f, fill=255)
		l = f.getlength(c)
		if c in "ODQ08":
			cut.append((x + l / 2, box[1] - 9 + top, box[3] + 9 + top))
		elif c in "RAPB":
			cut.append((x + l * (0.5 if c == "A" else 0.36), box[1] - 9 + top, mid + (14 if c == "A" else 10)))
		elif c == "N":
			cut.append((x + l * 0.5, mid - 60, mid + 60, 0.0))
		elif c == "E":
			cut.append((x + l * 0.40, box[1] - 9 + top, box[3] + 9 + top))
		elif c == "C":
			cut.append((x + l * 0.52, box[1] - 9 + top, box[3] + 9 + top))
		x += l + gap
	b = size * 2 * 0.028
	for q in cut:
		if len(q) == 4:
			continue
		d.rectangle([q[0] - b, q[1], q[0] + b, q[2]], fill=0)
	a = np.asarray(im.filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255
	big = (w + 63) // 64 * 64
	n = noise(big, big, 5)[:h, :w] * 0.5 + noise(big, big, 2)[:h, :w] * 0.5 + noise(big, big, 60)[:h, :w] * 0.35
	a *= 1 - np.clip((n - 0.60) * 5, 0, 0.75)
	im = Image.fromarray((a * 255).astype(np.uint8))
	im = im.crop(im.getbbox())
	im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
	a = np.asarray(im, np.float32) / 255
	save(name, np.zeros(a.shape + (3,), np.float32) + 255, a)


def save(name, rgb, a):
	out = np.dstack([np.clip(rgb, 0, 255), np.clip(a, 0, 1) * 255]).round().astype(np.uint8)
	Image.fromarray(out, "RGBA").save(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
	os.makedirs(OUT, exist_ok=True)
	plate("frame", 128, 14, ENAMEL, wear=12)                         # round panels
	plate("plate", 128, 14, ENAMEL, screws=True, wear=10)            # screwed on: dock, adviser
	plate("sheet", 128, 14, ENAMEL, line=0.0, wear=8, sheet=True)    # paper in a frame
	plate("bar", 128, 14, ENAMEL, line=0.0, wear=0, rad=1)           # top bar
	plate("note", 96, 12, (38, 47, 41), line=0.16, wear=0, rad=3)    # small dark signs: messages, hints at the mouse
	paper("paper", 128, PAPER, (150, 143, 120))
	paper("card", 96, (247, 243, 232), (190, 182, 158), strength=0.6)
	blueprint("blueprint")
	stencil("name", "ORDNANCE", 120, 356)
