"""Pictures for the cards of trees and bushes: assets/textures/flora.png (RGBA, 4 x 4 tiles of 512).

    blender -b --factory-startup -P tools/blender/twigs.py -- tools/textures/twigs twigs fern
    blender -b --factory-startup -P tools/blender/twig_scans.py -- tools/textures/twigs <folder with the scans>
    python tools/textures/make_flora.py

The branches are made of scanned trees of https://polyhaven.com (CC0), see twig_scans.py. The bark too, from its textures
bark_willow_02, bark_brown_02 and pine_bark (2K, colour and normal) in the folder that the variable ORDNANCE_BARK names.
All branches are brought to the same pale green, FloraRules gives every kind of tree its own. The order is FloraRules.Tile;
the barks are half a tile wide: fir, birch, broad-leaved tree, pine.
"""
import math
import os

import numpy as np
from PIL import Image, ImageFilter

S = 512
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "textures", "flora.png")


def linear(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


LUM = np.array([0.2126, 0.7152, 0.0722])
PALE = np.array([0.44, 0.55, 0.3])     # what the greens of FloraRules count on


def clumps(seed, n):
    """Soft patches 0..1, n of them across the tile."""
    q = Image.fromarray((np.random.default_rng(seed).random((n, n)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)
    q = np.asarray(q, np.float32) / 255
    return np.clip((q - 0.5) * 1.7 + 0.5, 0, 1)


def twig(name, light, keep=0.75, depth=1.1, thick=1.0, clump=0.0):
    """A branch, brought to the brightness and the pale green. keep: how much the leaves differ from each other in colour.
    clump: gaps and shade between groups of leaves, which can still be seen where single leaves are too small."""
    im = Image.open(os.path.join(HERE, "twigs", name + ".png")).convert("RGBA").resize((S, S), Image.LANCZOS)
    a = np.asarray(im, np.float32) / 255
    rgb, al = linear(a[..., :3]), np.clip(a[..., 3:] * thick, 0, 1)
    if clump > 0:
        seed = sum(map(ord, name))
        q = clumps(seed, 9) * 0.55 + clumps(seed + 1, 19) * 0.45
        rgb = rgb * (1 + clump * 2.2 * (q - 0.5))[..., None]
        al = al * np.clip(1 - clump * np.clip((0.4 - q) * 7, 0, 1), 0, 1)[..., None]
    each = rgb @ LUM
    rgb = rgb * (np.clip(each / np.median(each[al[..., 0] > 0.5]), 0.05, 4) ** (depth - 1))[..., None]   # depth between the leaves
    mean = (rgb * al).sum((0, 1)) / al.sum()
    if keep > 0:
        hue = rgb / np.maximum(rgb @ LUM, 1e-4)[..., None] / (mean / (mean @ LUM))
        rgb = (rgb @ LUM)[..., None] * np.clip(hue, 0.3, 3) ** keep * (PALE / (PALE @ LUM))
        mean = (rgb * al).sum((0, 1)) / al.sum()
    rgb = rgb * light / (mean @ LUM)
    return Image.fromarray((np.dstack([srgb(rgb), al]) * 255).astype(np.uint8), "RGBA")


def scan(name, light, tint=(1, 1, 1), keep=1.0):
    """Scanned bark round the trunk, twice up the tile, with the light and shade of its ridges in it."""
    d = os.environ["ORDNANCE_BARK"]
    c, n = (np.asarray(Image.open(os.path.join(d, "%s_%s_2k.jpg" % (name, k))).convert("RGB").resize((S // 2, S // 2), Image.LANCZOS), np.float32) / 255 for k in ("diff", "nor_gl"))
    c = linear(c)
    grey = (c @ LUM)[..., None]
    c = grey + (c - grey) * keep
    n = n * 2 - 1
    c = c * np.clip(0.45 + 0.62 * n[..., 2:] + 0.75 * n[..., 1:2] - 0.4 * n[..., :1], 0.15, 2.2) ** 1.2 * np.array(tint)
    c = c * light / (c @ LUM).mean()
    c = np.concatenate([c, c], 0)
    return np.clip(srgb(c) * 255, 0, 255)


def birch_bark():
    """2 m of a trunk: the white skin of a birch with its dark scars."""
    r = np.random.default_rng(3)
    w = S // 2

    def field(nx, ny, seed):
        """Soft noise that closes round the trunk."""
        q = np.random.default_rng(seed).random((ny, nx))
        q = np.concatenate([q, q, q], 1)
        a = Image.fromarray((q * 255).astype(np.uint8)).resize((w * 3, S), Image.BICUBIC)
        return np.asarray(a, np.float32)[:, w:2 * w] / 255
    y = np.arange(S)[:, None]
    fine = field(120, 170, 7) * 0.5 + field(60, 40, 8) * 0.5
    pale = np.array([172, 168, 157]) * (0.8 + 0.2 * field(8, 60, 11)[..., None] + 0.08 * (fine[..., None] - 0.5))
    peel = np.clip((field(7, 26, 12) - 0.6) * 4, 0, 0.5)[..., None]
    pale = pale * (1 - peel) + np.array([150, 128, 104]) * peel
    dark = np.zeros((S, w))
    for _ in range(95):   # short dark lines across
        cx, cy, lw, lh = r.random() * w, r.random() * S, r.uniform(5, 34), r.uniform(1.0, 2.6)
        dx = np.abs((np.arange(w)[None] - cx + w / 2) % w - w / 2)
        dark = np.maximum(dark, np.clip(1.4 - (dx / lw) ** 2 - ((y - cy) / lh) ** 2, 0, 1) * r.uniform(0.5, 0.9))
    for _ in range(7):    # black scars where branches were
        cx, cy, z = r.random() * w, r.random() * S, r.uniform(9, 22)
        dx = np.abs((np.arange(w)[None] - cx + w / 2) % w - w / 2)
        dark = np.maximum(dark, np.clip(1.6 - (dx / z) ** 2 - ((y - cy + dx * 0.5) / (z * 0.55)) ** 2 + (fine - 0.5) * 1.6, 0, 1))
    return pale * (1 - dark[..., None]) + np.array([38, 34, 31]) * dark[..., None]


def barks(left, right):
    return Image.fromarray(np.clip(np.concatenate([left, right], 1), 0, 255).astype(np.uint8)).convert("RGBA")


def bleed(im):
    """Colour runs on under the clear parts, or the small sizes get dark rims."""
    a = np.asarray(im, np.float32)
    al = a[..., 3:] / 255
    out, done = a[..., :3].copy(), al > 0.5
    pre = a[..., :3] * al
    for rad in (2, 5, 12, 30, 90):
        b = np.stack([np.asarray(Image.fromarray(pre[..., i].astype(np.uint8)).filter(ImageFilter.GaussianBlur(rad)), np.float32) for i in range(3)], 2)
        w = np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(rad)), np.float32)[..., None] / 255
        fill = ~done & (w > 0.03)
        out = np.where(fill, b / np.maximum(w, 1e-3), out)
        done |= fill
    out = np.where(done, out, pre.sum((0, 1)) / max(al.sum(), 1))
    return Image.fromarray(np.clip(np.concatenate([out, al * 255], 2), 0, 255).astype(np.uint8), "RGBA")


def far():
    """The pictures that tests/scenarios/flora_bake.gd took, at half size and with their colour run on."""
    p = os.path.join(os.path.dirname(OUT), "flora_far.png")
    im = Image.open(p).convert("RGBA")
    a = np.asarray(im, np.float32)
    a = a.reshape(a.shape[0] // 2, 2, a.shape[1] // 2, 2, 4)
    w = a[..., 3:]
    rgb = (a[..., :3] * w).sum((1, 3)) / np.maximum(w.sum((1, 3)), 1)
    bleed(Image.fromarray(np.concatenate([rgb, w.mean((1, 3))], 2).astype(np.uint8), "RGBA")).save(p)


if __name__ == "__main__":
    import sys
    if "far" in sys.argv:
        far()
        sys.exit()
    tiles = (twig("broad", 0.295, 0.6, 1.35, 1.0, 0.75), twig("birch", 0.29, 0.6, 1.35, 1.0, 0.75), twig("bough", 0.225, 0.6, 1.25, 1.0, 0.45), twig("tufts", 0.25, 0.8, 1.25, 1.1, 0.4),
             twig("twigs", 0.18, 0), twig("fern", 0.36, 0), twig("shrub", 0.31, 0.6, 1.25, 1.0, 0.6),
             barks(scan("bark_willow_02", 0.115, (1.0, 0.97, 0.93), 0.8), birch_bark()),
             twig("broad2", 0.295, 0.6, 1.35, 1.0, 0.75), twig("birch2", 0.29, 0.6, 1.35, 1.0, 0.75), twig("bough2", 0.225, 0.6, 1.25, 1.0, 0.45), twig("tufts2", 0.25, 0.8, 1.25, 1.1, 0.4),
             twig("bough3", 0.225, 0.6, 1.25, 1.0, 0.45), twig("dead", 0.12, 0, 1.0, 1.2),
             barks(scan("bark_brown_02", 0.1, (1, 1, 1), 0.6), scan("pine_bark", 0.12, (1.08, 0.97, 0.85), 0.85)), None)
    sheet = Image.new("RGBA", (S * 4, S * 4))
    for i, t in enumerate(tiles):
        if t is not None:
            sheet.paste(t if t.getextrema()[3][0] == 255 else bleed(t), (i % 4 * S, i // 4 * S))
    sheet.save(OUT)
