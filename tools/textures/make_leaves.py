"""Foliage atlas for tree, bush and grass cards: assets/textures/leaves.png (RGBA, 2 x 2 tiles).

    python tools/textures/make_leaves.py

Tiles: upper left broadleaf twig, upper right conifer bough, lower left small leaved bush, lower right grass tuft.
Colours are natural greens, the game only multiplies a tint on top.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S, K = 512, 3  # tile size, supersampling
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "leaves.png")
R = random.Random(11)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c) + (255,)


def leaf(d, x, y, a, l, w, c, k):
    """Pointed leaf with a lighter half and a midrib."""
    ca, sa = math.cos(a), math.sin(a)

    def p(u, v):
        return (x + ca * u * l - sa * v * w, y + sa * u * l + ca * v * w)
    prof = ((0, 0), (0.15, 0.3), (0.4, 0.5), (0.7, 0.36), (1, 0))
    d.polygon([p(u, v) for u, v in prof] + [p(u, -v) for u, v in reversed(prof)], fill=shade(c, k))
    d.polygon([p(u, v) for u, v in prof], fill=shade(c, k * 1.18))
    d.line([p(0, 0), p(0.95, 0)], fill=shade(c, k * 1.4), width=max(1, K // 2))


def broadleaf(size, count, ll, lw, cols):
    im = Image.new("RGBA", (S * K, S * K))
    d = ImageDraw.Draw(im)
    c = S * K / 2
    twigs = []
    for _ in range(11):
        a = R.uniform(0, 6.28)
        r = size * R.uniform(0.55, 0.95)
        e = (c + math.cos(a) * r * c, c + math.sin(a) * r * c)
        d.line([(c, c), ((c + e[0]) / 2 + R.uniform(-30, 30), (c + e[1]) / 2 + R.uniform(-30, 30)), e], fill=(74, 60, 44, 255), width=2 * K)
        twigs.append(e)
    for i in range(count):  # from the dark inside to the sunlit front
        t = i / count
        a = R.uniform(0, 6.28)
        r = size * math.sqrt(R.random()) * (1.0 - 0.12 * t)
        wob = 1 + 0.16 * math.sin(a * 3 + 1) + 0.1 * math.sin(a * 7)
        x, y = c + math.cos(a) * r * c * wob, c + math.sin(a) * r * c * wob
        k = (0.36 + 0.75 * t) * R.uniform(0.82, 1.12) * (1.0 + 0.12 * (c - y) / c)
        leaf(d, x, y, a + R.uniform(-1.3, 1.3), ll * K * R.uniform(0.7, 1.15), lw * K * R.uniform(0.8, 1.1), R.choice(cols), k)
    return im


def conifer():
    im = Image.new("RGBA", (S * K, S * K))
    d = ImageDraw.Draw(im)
    w = S * K

    def twig(x0, y0, x1, y1, n, ln, k):
        d.line([(x0, y0), (x1, y1)], fill=(70, 55, 40, 255), width=2 * K)
        a = math.atan2(y1 - y0, x1 - x0)
        for i in range(n):
            t = (i + R.random()) / n
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            s = R.choice((-1, 1))
            b = a + s * R.uniform(0.5, 1.15)
            l = ln * K * (1.1 - 0.5 * t) * R.uniform(0.7, 1.1)
            d.line([(x, y), (x + math.cos(b) * l, y + math.sin(b) * l)], fill=shade(R.choice(((58, 78, 42), (48, 70, 44), (70, 88, 48))), k * R.uniform(0.7, 1.25)), width=K + 1)
    for lay, k in ((0, 0.5), (1, 0.8), (2, 1.1)):
        for i in range(15):
            t = (i + 0.5) / 15
            y = w * (0.97 - 0.9 * t)
            for s in (-1, 1):
                l = w * 0.46 * (1 - t * 0.82) * R.uniform(0.8, 1.05)
                twig(w / 2, y, w / 2 + s * l, y - l * R.uniform(0.15, 0.5), 60, 20, k * R.uniform(0.85, 1.1))
        twig(w / 2, w * 0.99, w / 2, w * 0.04, 90, 22, k)
    return im


def grass():
    im = Image.new("RGBA", (S * K, S * K))
    d = ImageDraw.Draw(im)
    w = S * K
    for i in range(170):
        t = i / 170
        x = w * (0.5 + R.gauss(0, 0.17))
        h = w * R.uniform(0.35, 0.93) * (1 - abs(x / w - 0.5) * 0.9)
        bend = R.gauss(0, 0.16) * w + (x - w / 2) * 0.5
        c = R.choice(((96, 112, 52), (112, 122, 60), (132, 128, 74), (86, 104, 46), (150, 140, 92)))
        k = 0.5 + 0.6 * t
        wd = R.uniform(3.2, 6) * K
        pl, pr = [], []
        for j in range(9):
            q = j / 8
            px, py = x + bend * q * q, w - h * q
            ww = wd * (1 - q) ** 0.8 / 2 + 0.4 * K
            pl.append((px - ww, py))
            pr.append((px + ww, py))
        d.polygon(pl + pr[::-1], fill=shade(c, k * R.uniform(0.85, 1.1)))
    return im


def bleed(im):
    """Spreads the colour under the transparent area so that mipmaps do not get dark edges."""
    a = np.asarray(im, dtype=np.float32)
    rgb, al = a[..., :3] * (a[..., 3:] / 255), a[..., 3:] / 255
    out, w = rgb.copy(), al.copy()
    for r in (2, 5, 12, 30, 80):
        b = np.asarray(Image.merge("RGB", [Image.fromarray(np.clip(rgb[..., i], 0, 255).astype(np.uint8)) for i in range(3)]).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32)
        wb = np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32)[..., None] / 255
        m = (w < 0.02) & (wb > 0.02)
        out = np.where(m, b / np.maximum(wb, 1e-3), out)
        w = np.where(m, 1, w)
    col = np.where(al > 0.02, rgb / np.maximum(al, 1e-3), out)
    mean = (rgb.sum((0, 1)) / al.sum())
    col = np.where(w < 0.02, mean, col)
    return Image.fromarray(np.clip(np.concatenate([col, al * 255], -1), 0, 255).astype(np.uint8), "RGBA")


def main():
    atlas = Image.new("RGBA", (S * 2, S * 2))
    tiles = (broadleaf(0.82, 950, 34, 19, ((92, 112, 50), (80, 104, 46), (108, 122, 58), (74, 94, 48))), conifer(),
             broadleaf(0.84, 1500, 21, 12, ((86, 104, 54), (98, 114, 62), (76, 92, 46), (110, 116, 66))), grass())
    for i, t in enumerate(tiles):
        atlas.paste(bleed(t.resize((S, S), Image.LANCZOS)), ((i % 2) * S, (i // 2) * S))
    atlas.save(OUT)


main()
