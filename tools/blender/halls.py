"""Small things that lie and stand about the yards: coils, beams, plates, light masts, gantry cranes. The halls themselves are in works*.py."""
import math

from buildings import text
from interior import crane, hoist

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


def bunting(m, x, y, r=1.6, n=40, c="rust steel rust dark"):
    """Heap of scrap."""
    q = m.rnd
    for _ in range(n):
        a, d = q.uniform(0, 6.28), q.uniform(0, r)
        o = m.push(x + math.cos(a) * d, y + math.sin(a) * d, 0.1 + (r - d) * 0.7 * q.random(), q.uniform(0, 180))
        m.box(0, 0, 0, q.uniform(0.3, 1.2), q.uniform(0.1, 0.5), q.uniform(0.08, 0.4), q.choice(c.split()), bottom=True)
        m.pop(o)
    return m


def coil(m, x, y, r=0.8, w=1.5, z=0.15):
    m.tube((x, y - w / 2, z + r), (x, y + w / 2, z + r), r, "steell", seg=22).tube((x, y - w / 2 - 0.02, z + r), (x, y + w / 2 + 0.02, z + r), r * 0.42, "black", seg=12)
    for k in (-0.4, 0.4):
        m.box(x, y + k * w * 0.6, z, r * 1.6, 0.1, 0.14, "woodd")
    return m


def ibeams(m, x, y, l, rows=3, n=5, rz=0):
    o = m.push(x, y, 0, rz)
    for r in range(rows):
        for i in range(n - r):
            xx, z = (i - n / 2) * 0.75 + r * 0.37, 0.25 + r * 0.42
            m.box(xx, 0, z, 0.56, l, 0.06, "rust", bottom=True).box(xx, 0, z + 0.3, 0.56, l, 0.06, "rust", bottom=True).box(xx, 0, z + 0.06, 0.07, l, 0.24, "rust")
    for k in (-0.35, 0.35):
        m.box(0, k * l, 0.15, n * 0.75, 0.16, 0.1, "woodd")
    return m.pop(o)


def plates(m, x, y, sx=5.0, sy=2.4, n=6, rz=0):
    o = m.push(x, y, 0, rz)
    for r in range(n):
        for k in (-0.4, 0, 0.4):
            m.box(k * sx, 0, 0.15 + r * 0.2, 0.12, sy, 0.1, "woodd")
        m.box((r % 3 - 1) * 0.08, (r % 2) * 0.06, 0.25 + r * 0.2, sx, sy, 0.09, "steel" if r % 2 else "rust")
    return m.pop(o)


def mast(m, x, y, h=9):
    m.cyl(x, y, 0.15, 0.11, h, "steel", 0.07, seg=8).box(x, y, h + 0.1, 1.3, 0.4, 0.14, "framed")
    return m.lampbox(x - 0.35, y, h + 0.04, 0.5, 0.3, 0.06).lampbox(x + 0.35, y, h + 0.04, 0.5, 0.3, 0.06)


def gantry(m, name, x, y0, y1, h, w=5.0, over=0.0, tag="20 t", c="yellow", run=None, drive=False):
    """Portal crane on rails along x. drive: trolley, rope and hook are parts that the game moves, see interior.hoist."""
    if not drive:
        m.note("crane", x, (y0 + y1) / 2, 0, part=name, run=run or [-5, 5])
        if run == [0, 0]:   # it stands still: nobody drives through its legs
            for y in (y0, y1):
                for dx in (-w / 2, w / 2):
                    m.box(x + dx, y, 0.16, 1.3, 0.5, 0.4, c)
    m.part(name, (x, 0, 0.15))
    for y in (y0, y1):
        for dx in (-w / 2, w / 2):
            m.truss((x + dx, y, 0.8), (x + dx * 0.72, y, h), 0.55, c, int(h / 1.1)).cbox(x + dx, y, 0.2, 1.4, 0.55, 0.65, c, 0.05)
            for k in (-0.45, 0.45):
                m.tube((x + dx + k, y - 0.1, 0.36), (x + dx + k, y + 0.1, 0.36), 0.2, "steel", seg=12)
        m.box(x, y, 2.6, w * 0.95, 0.3, 0.35, c, bottom=True)
    a, b = y0 - over, y1 + over
    for dx in (-w * 0.36, w * 0.36):
        m.box(x + dx, (a + b) / 2, h, 0.55, b - a, 1.1, c, bottom=True)
        n = int((b - a) / 2)
        for k in range(n + 1):
            m.box(x + dx, a + (b - a) * k / n, h + 0.04, 0.62, 0.07, 1.02, c)
        m.rail([(x + dx + math.copysign(0.35, dx), a, h + 1.1), (x + dx + math.copysign(0.35, dx), b, h + 1.1)], 0.9, "steell")
    cy = (y0 + y1) / 2 + (y1 - y0) * 0.18
    if drive:
        k = name.split("_")[1]
        m.note("hoist", x, cy, h, part=k, run=run, span=round((y1 - y0) / 2 + over - 1.2, 2), mid=-(y0 + y1) / 2)
        text(m, tag, "y", x + w * 0.36 + 0.28, 1, (a + b) / 2, h + 0.22, 0.75, "black")
        m.cbox(x - w * 0.36, y0 + 2.4, h - 2.0, 1.5, 1.6, 1.8, "cream", 0.06).pane("x", y0 + 1.6, -1, x - w * 0.36, h - 1.6, 1.2, 1.1).pane("y", x - w * 0.36 + 0.75, 1, y0 + 2.4, h - 1.6, 1.3, 1.1)
        m.part("trolley_" + k, (x, cy, h))
        m.cbox(x, cy, h + 1.1, w * 0.95, 2.0, 0.45, "grey", 0.05).tube((x - 1, cy, h + 1.95), (x + 1, cy, h + 1.95), 0.4, "steel", seg=14).cbox(x + w * 0.3, cy, h + 1.5, 0.9, 1.4, 0.9, "framed", 0.05)
        m.part("rope_" + k, (x, cy, h + 0.8))
        for p in (-0.5, 0.5):
            for q in (-0.2, 0.2):
                m.tube((x + p, cy + q, h + 0.8), (x + p, cy + q, h - 0.2), 0.025, "black", seg=4, caps=False)
        m.part("hook_" + k, (x, cy, h))
        m.cbox(x, cy, h, 1.5, 0.6, 0.6, c, 0.05).box(x, cy, h - 0.4, 4.4, 0.24, 0.3, c, bottom=True)
        for p in (-1, 1):
            for q in (-1, 1):
                m.tube((x + p * 2.1, cy, h - 0.4), (x + p * 1.9, cy + q * 0.9, h - 1.3), 0.025, "black", seg=4)
        return m.part("body")
    m.cbox(x, cy, h + 1.1, w * 0.95, 2.0, 0.45, "grey", 0.05).tube((x - 1, cy, h + 1.95), (x + 1, cy, h + 1.95), 0.4, "steel", seg=14).cbox(x + w * 0.3, cy, h + 1.5, 0.9, 1.4, 0.9, "framed", 0.05)
    m.cbox(x - w * 0.36, cy - 2.4, h - 2.0, 1.5, 1.6, 1.8, "cream", 0.06).pane("x", cy - 3.2, -1, x - w * 0.36, h - 1.6, 1.2, 1.1).pane("y", x - w * 0.36 + 0.75, 1, cy - 2.4, h - 1.6, 1.3, 1.1)
    for p in (-0.9, 0.9):
        for q in (-0.3, 0.3):
            m.tube((x + p * 0.5, cy + q, h + 1.1), (x + p, cy + q, h * 0.62), 0.022, "black", seg=4)
    m.cbox(x, cy, h * 0.62 - 0.4, 2.5, 0.9, 0.4, c, 0.04)
    text(m, tag, "y", x + w * 0.36 + 0.28, 1, (a + b) / 2, h + 0.22, 0.75, "black")
    return m.part("body")
