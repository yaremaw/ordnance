"""Small and medium houses of the first years: sheds, huts, garages and workshops of a run-down Soviet site that a private
business moves into in 1992. See works.py for the conventions.

Fronts face -Y and stand close to the front edge, lorries load there. Every workshop has the parts body, inside and shell of
interior.py, so the roof opens and people are seen at the benches. No belts and no forklifts in here: only notes of the kinds
work, walk, spark, smoke, melt and plant.
"""
import math

from mathutils import Vector

from buildings import text
from halls import bunting
from interior import CUT, crane, engine, frame, furnace, lathe, press, rack, stand
from kit import Model
from kit_core import C
from stroy import arches, board, brickstack, coal_heap, entrance, gates as _gates, hipped, lantern, nave, pilasters, ribbon, shells, wins
from works import model
from works_people import flag, seat

C.update({   # painted boards, corrugated iron and asbestos sheets on the surfaces that are there already
    "plankg": ("5b614c", "wood"), "plankb": ("566066", "wood"), "planky": ("8a7a5a", "wood"), "plankr": ("5f463a", "wood"),
    "plankw": ("b3b0a0", "wood"), "plankd": ("5d5248", "wood"), "tin": ("8a8783", "sheet"), "tinr": ("6a4536", "sheet"),
    "ting": ("5d5e43", "sheet"), "tinb": ("535a5e", "sheet"), "tind": ("78736d", "sheet"), "asb": ("86847e", "sheet"),
    "asbd": ("75726c", "sheet"), "tar": ("43403d", "bitumen"), "earth": ("745a42", "ballast"), "floorw": ("6a5a48", "wood"),
    "soot": ("43352e", "brick"), "trod": ("7a6a56", "yard"), "log": ("7a6650", "wood"),
    # precast office of the user's picture (2026-12-18): light grey panels, the upper front painted cream
    "offg": ("a4a29b", "panel"), "offl": ("b1aea6", "conc"), "offy": ("b7a988", "panel"), "offj": ("98968f", "plain"),
    "offd": ("8b8f8f", "metal"), "asbg": ("8a9096", "sheet"), "offr": ("77695f", "metal"),
})


# ======================================================================= shell ==
def base(m, w, d, c="slabd", floor=None):
    """Concrete or trodden ground under the house alone, see one(). floor: (x, y, sx, sy, colour) of the room."""
    m.ground = c
    for x, y, sx, sy, col in [floor] if floor else []:
        m.quad((x - sx / 2, y - sy / 2, 0.158), (x + sx / 2, y - sy / 2, 0.158), (x + sx / 2, y + sy / 2, 0.158), (x - sx / 2, y + sy / 2, 0.158), col)
    return m


def house(m, x, y, w, d):
    """The one house of a model: everything else is taken away by one()."""
    if not hasattr(m, "main"):
        m.main = (x, y, w, d)
    return m


def one(fn):
    """A model of exactly one house: no yard, no annex and nothing lying around it. The house goes to the middle."""
    def run():
        m = fn()
        x, y, w, d = m.main
        c = getattr(m, "ground", "slabd")
        m.part("body").at()
        a, b = w / 2 + 0.3, d / 2 + 0.3
        if c:   # base(m, ..., None): no pad, the house stands in the grass on its own plinth
            m.hull([(x + i * (a - k), y + j * (b - k), z) for i in (-1, 1) for j in (-1, 1) for k, z in ((0, 0), (0.12, 0.15))], c, bev=0)
        m.trim(x, y, w, d)
        print(f"HOUSE {fn.__name__} {w + 1.0:.1f} {d + 1.0:.1f}", flush=True)
        return m
    run.__name__ = fn.__name__
    return model(run)


def gates(m, axis, fixed, at, w, h, c="maching", out=-1, **more):
    if axis == "x" and out == -1:
        m.note("door", at, fixed, 0, w=round(w, 2), car=1)
    return _gates(m, axis, fixed, at, w, h, c, out, **more)


def side(x, y, sx, sy, s):
    return {"s": ("x", y - sy / 2, -1, x - sx / 2, x + sx / 2), "n": ("x", y + sy / 2, 1, x - sx / 2, x + sx / 2),
            "w": ("y", x - sx / 2, -1, y - sy / 2, y + sy / 2), "e": ("y", x + sx / 2, 1, y - sy / 2, y + sy / 2)}[s]


def hut(m, x, y, sx, sy, h, c, gaps=(), plinth="plinth", ph=0.4, t=0.25, open_=(), low=None, corners=None):
    """Four walls: the lower part stays (body), the rest belongs to the shell. gaps: (side, centre, width). open_: sides
    without a wall. corners: colour of the corner boards."""
    house(m, x, y, sx, sy)
    lay = C[c][1] if c in C else "plain"
    m.reveal = "plankw" if lay == "wood" else "concl" if lay in ("brick", "brickw", "plaster", "render") else m.reveal   # white trims round the windows of a timber house
    for s in "snwe":
        if s in open_:
            continue
        axis, fixed, out, a0, a1 = side(x, y, sx, sy, s)
        if axis == "y":
            a0, a1 = a0 + t, a1 - t
        m.part("body")
        cur = a0
        for at, w in sorted((g[1], g[2]) for g in gaps if g[0] == s) + [(a1 + 1, 2.0)]:
            e = min(a1, at - w / 2)
            if e - cur > 0.04:
                mid, l = (cur + e) / 2, e - cur
                p = (mid, fixed - out * t / 2, l, t) if axis == "x" else (fixed - out * t / 2, mid, t, l)
                m.box(p[0], p[1], 0.15, p[2], p[3], CUT - 0.15, low or c, top="ledge", step=4)
                if ph:
                    m.wbox(axis, fixed, out, mid, 0, 0.1, l + (0 if axis == "x" else 2 * t), 0.05, ph, plinth, bottom=False)
            cur = at + w / 2
        m.part("shell")
        mid, l = (a0 + a1) / 2, a1 - a0
        p = (mid, fixed - out * t / 2, l, t) if axis == "x" else (fixed - out * t / 2, mid, t, l)
        m.box(p[0], p[1], CUT, p[2], p[3], h + 0.15 - CUT, c, step=4)
    if corners:
        for a in (-1, 1):
            for b in (-1, 1):
                xx, yy = x + a * (sx / 2 - 0.06), y + b * (sy / 2 - 0.06)
                m.part("body").box(xx, yy, 0.15, 0.2, 0.2, CUT - 0.15, corners).part("shell").box(xx, yy, CUT, 0.2, 0.2, h + 0.15 - CUT, corners)
    return m.part("shell")


# ================================================================ architecture ==
# Pieces of real buildings: pilasters, brick eaves, parapets, downpipes and log walls (user, 2026-12-17: every
# building its own shape and height, small windows, nothing standing beside it)
def piers(m, x, y, w, d, h, c, bay=3.0, sides="snwe", skip=(), wide=0.5, out=0.1, z0=0.15):
    """Pilasters at the corners and every bay. skip: (side, centre, width) of gates they keep clear of."""
    for s in sides:
        axis, fixed, o, a0, a1 = side(x, y, w, d, s)
        n = max(1, round((a1 - a0) / bay))
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            if any(g[0] == s and abs(a - g[1]) < g[2] / 2 + wide / 2 + 0.1 for g in skip):
                continue
            a = min(max(a, a0 + wide / 2), a1 - wide / 2)
            m.part("body").wbox(axis, fixed, o, a, 0, z0, wide, out, CUT - z0, c)
            m.part("shell").wbox(axis, fixed, o, a, 0, CUT, wide, out, h + 0.15 - CUT, c)
    return m.part("shell")


def eaves(m, x, y, w, d, z, c, sides="snwe", teeth=True):
    """Corbelled brick eaves: three courses that step out and a row of dentils under them."""
    m.part("shell")
    for s in sides:
        axis, fixed, o, a0, a1 = side(x, y, w, d, s)
        l = a1 - a0
        for k, (oo, hh) in enumerate(((0.07, 0.08), (0.14, 0.08), (0.21, 0.12))):
            m.wbox(axis, fixed, o, (a0 + a1) / 2, 0, z + 0.14 + k * 0.08, l + 2 * oo, oo, hh, c)
        if teeth:
            n = max(2, int(l / 0.34))
            for i in range(n):
                m.wbox(axis, fixed, o, a0 + (i + 0.5) * l / n, 0, z, 0.12, 0.11, 0.13, c)
    return m


def parapet(m, x, y, z, w, d, c, h=0.6, cap="galv", roof="felt", t=0.28, sides="snwe"):
    """Flat roof behind a low wall with a sheet metal coping."""
    m.part("shell")
    m.box(x, y, z - 0.06, w - 0.1, d - 0.1, 0.06, roof, step=3)
    for s in sides:
        axis, fixed, o, a0, a1 = side(x, y, w, d, s)
        m.wbox(axis, fixed, o, (a0 + a1) / 2, -t, z, a1 - a0, t, h, c)
        m.wbox(axis, fixed, o, (a0 + a1) / 2, -t - 0.03, z + h, a1 - a0 + 0.06, t + 0.08, 0.06, cap)
    return m


def downpipe(m, axis, fixed, out, a, z):
    """Rain pipe from the eaves to the ground, with a funnel and brackets."""
    f = m._on_wall(axis, fixed, out)
    px, py, _ = f(a, 0.13, 0)
    m.tube((px, py, 0.32), (px, py, z - 0.3), 0.055, "galv", seg=8)
    bx, by, _ = f(a, 0.28, 0)
    m.tube((px, py, 0.32), (bx, by, 0.18), 0.055, "galv", seg=8)
    m.wbox(axis, fixed, out, a, 0.03, z - 0.34, 0.24, 0.22, 0.24, "galv")
    for zz in range(1, int((z - 0.5) / 1.6) + 1):
        m.wbox(axis, fixed, out, a, 0, zz * 1.6, 0.03, 0.12, 0.03, "galv")
    return m


def holes(s, a0, a1, n, w, z, h):
    """Openings of a row of windows made by win(), for logs()."""
    st = (a1 - a0) / n
    return [(s, a0 + st * (i + 0.5), w + 0.12, z - 0.05, z + h + 0.05) for i in range(n)]


def logs(m, x, y, w, d, h, c="log", r=0.13, gaps=(), z0=0.5, over=0.28):
    """Walls of round logs that cross at the corners. gaps: (side, centre, width, bottom, top) of doors and windows."""
    house(m, x, y, w, d)
    xa, xb, ya, yb = x - w / 2 + r, x + w / 2 - r, y - d / 2 + r, y + d / 2 - r
    step = 2 * r * 0.88
    i = 0
    while True:
        for k, along in ((0.0, "x"), (0.5, "y")):
            z = z0 + r + (i + k) * step
            if z > 0.15 + h:
                break
            m.part("body" if z < CUT else "shell")
            for fixed, s in (((ya, "s"), (yb, "n")) if along == "x" else ((xa, "w"), (xb, "e"))):
                a0, a1 = (xa if along == "x" else ya) - r - over, (xb if along == "x" else yb) + r + over
                cuts = sorted((g[1] - g[2] / 2, g[1] + g[2] / 2) for g in gaps if g[0] == s and g[3] < z + r * 0.5 and z - r * 0.5 < g[4])
                cur = a0
                for c0, c1 in cuts + [(a1, a1)]:
                    if c0 - cur > 0.1:
                        p0, p1 = ((cur, fixed, z), (c0, fixed, z)) if along == "x" else ((fixed, cur, z), (fixed, c0, z))
                        m.tube(p0, p1, r, c, seg=10)
                    cur = c1
        else:
            i += 1
            continue
        break
    m.part("body").box(x, y, 0.15, w - 0.1, d - 0.1, z0 - 0.12, "plinth", step=4)
    return m.part("shell")



def pitch(m, x, y, z, sx, sy, h, c, wall, over=0.4, along="x", mend=0, cols="tinr tar tin"):
    """Gable roof with mended places."""
    mend = 0   # no mended patches: the roofs are kept up (user, 2026-12-17)
    o = m.push(x, y, 0, 0 if along == "x" else 90)
    if along != "x":
        sx, sy = sy, sx
    m.gable(0, 0, z, sx, sy, h, c, wall, over)
    k = h / (sy / 2)
    r = m.rnd
    for i in range(mend):
        s = -1 if i % 2 == 0 else 1
        w, l = r.uniform(0.9, 2.2), r.uniform(0.9, 1.8)
        u = r.uniform(-sx / 2 + w / 2, sx / 2 - w / 2)
        v = r.uniform(0.3, max(0.35, sy / 2 - l))
        q = [(u + a * w / 2, s * b, z + h - k * b + 0.025) for a, b in ((-1, v + l), (1, v + l), (1, v), (-1, v))]
        m.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), r.choice(cols.split()), step=5)
    return m.pop(o)


def mono(m, x, y, z, sx, sy, rise, c, wall, over=0.35, hi="n", mend=0, cols="tinr tar tin", front=None):
    """Single slope over walls that end at z. hi: the side where it is high. front: overhang at the low side."""
    mend = 0
    o = m.push(x, y, 0, {"n": 0, "w": 90, "s": 180, "e": -90}[hi])
    if hi in "ew":
        sx, sy = sy, sx
    a, b, f = sx / 2, sy / 2, over if front is None else front
    k = rise / sy
    if wall:
        for s in (-1, 1):
            t = [(s * a, -b, z), (s * a, b, z), (s * a, b, z + rise)]
            m._face(t if s > 0 else t[::-1], wall)
        m.quad((a, b, z), (-a, b, z), (-a, b, z + rise), (a, b, z + rise), wall, step=4)
    q = [(-a - over, -b - f, z - k * f), (a + over, -b - f, z - k * f), (a + over, b + over, z + rise + k * over), (-a - over, b + over, z + rise + k * over)]
    top = [(p[0], p[1], p[2] + 0.14) for p in q]
    m.quad(*top, c, step=4)
    m.quad(q[1], q[0], q[3], q[2], "woodd", step=9)
    for i in range(4):
        j = (i + 1) % 4
        m._face([q[i], q[j], top[j], top[i]], "ledge")
    r = m.rnd
    for _ in range(mend):
        w, l = r.uniform(0.9, 2.2), r.uniform(0.9, 1.8)
        u, v = r.uniform(-a + w / 2, a - w / 2), r.uniform(-b, b - l)
        m.quad(*[(u + i * w / 2, v + j * l, z + k * (v + j * l + b) + 0.165) for i, j in ((-1, 0), (1, 0), (1, 1), (-1, 1))], r.choice(cols.split()), step=5)
    if sx > 5:
        m.tube((-a - over, -b - f - 0.06, z - k * f + 0.02), (a + over, -b - f - 0.06, z - k * f + 0.02), 0.07, "galv", seg=6)
        m.tube((a - 0.2, -b - 0.1, z - 0.15), (a - 0.2, -b - 0.1, 0.25), 0.05, "galv", seg=6)
    return m.pop(o)


def slab_roof(m, x, y, z, sx, sy, c="felt", rim="concl", h=0.28):
    """Flat roof: slab with a low rim of sheet metal."""
    m.box(x, y, z, sx, sy, h, rim, bottom=True, step=5)
    m.box(x, y, z + h, sx - 0.3, sy - 0.3, 0.03, c, step=3)
    for s in (-1, 1):
        m.box(x, y + s * (sy / 2 - 0.08), z + h, sx, 0.16, 0.1, "galv").box(x + s * (sx / 2 - 0.08), y, z + h, 0.16, sy - 0.32, 0.1, "galv")
    return m


def arch(m, x, y, a, b, l, c, seg=14, cols=("tin",), t=0.12):
    """Arched hangar of corrugated iron, the ridge along y: half an ellipse 2a wide and b high, l deep."""
    house(m, x, y, 2 * a, l)
    def pt(u, r=0.0):
        return x + (a + r) * math.cos(u), 0.15 + (b + r) * math.sin(u)
    cut = math.asin((CUT - 0.15) / b)
    n = max(3, round(l / 2.1))
    us = [0.0, cut] + [cut + (math.pi - 2 * cut) * i / seg for i in range(1, seg)] + [math.pi - cut, math.pi]
    run = [0.0]
    for u0, u1 in zip(us, us[1:]):
        p, q = pt(u0), pt(u1)
        run.append(run[-1] + math.hypot(q[0] - p[0], q[1] - p[1]))
    pick = [[c for _ in range(n)] for _ in range(6)]   # one sheet colour, no odd ones
    for i, (u0, u1) in enumerate(zip(us, us[1:])):
        m.part("body" if i in (0, len(us) - 2) else "shell")
        nr = [Vector((math.cos(u) / a, 0, math.sin(u) / b)).normalized() for u in (u0, u1)]
        for r, out in ((0, 1), (-t, -1)):
            (xa, za), (xb, zb) = pt(u0, r), pt(u1, r)
            for k in range(n if out > 0 else 3):
                nn = n if out > 0 else 3
                y0, y1 = y - l / 2 + l * k / nn, y - l / 2 + l * (k + 1) / nn
                q = [(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)]
                uv = [(y0, run[i]), (y1, run[i]), (y1, run[i + 1]), (y0, run[i + 1])]
                nv = [nr[0], nr[0], nr[1], nr[1]]
                if out < 0:
                    q, uv, nv = q[::-1], uv[::-1], [-v for v in nv[::-1]]
                m._face(q, pick[min(5, i * 6 // len(us))][k] if out > 0 else "tind", uv=uv, nrm=nv)
                if out > 0 and k:   # ribs
                    (xc, zc), (xd, zd) = pt(u0, 0.07), pt(u1, 0.07)
                    m._face([(xc, y0 - 0.07, zc), (xc, y0 + 0.07, zc), (xd, y0 + 0.07, zd), (xd, y0 - 0.07, zd)], "steel", nrm=nv)
                    for e in (-0.07, 0.07):
                        f = [(xa, y0 + e, za), (xc, y0 + e, zc), (xd, y0 + e, zd), (xb, y0 + e, zb)]
                        m._face(f if e < 0 else f[::-1], "steel")
        for yy, s in ((y - l / 2, -1), (y + l / 2, 1)):   # angle iron at both ends
            (xa, za), (xb, zb), (xc, zc), (xd, zd) = pt(u0, -t), pt(u1, -t), pt(u0, 0.07), pt(u1, 0.07)
            f = [(xa, yy, za), (xc, yy, zc), (xd, yy, zd), (xb, yy, zb)]
            m._face(f if s < 0 else f[::-1], "steel")
            g = [(xc, yy, zc), (xc, yy - s * 0.14, zc), (xd, yy - s * 0.14, zd), (xd, yy, zd)]
            m._face(g if s < 0 else g[::-1], "steel")
            h = [(xa, yy - s * 0.14, za), (xc, yy - s * 0.14, zc), (xd, yy - s * 0.14, zd), (xb, yy - s * 0.14, zb)]
            m._face(h if s > 0 else h[::-1], "steel")
    m.part("body")
    for s in (-1, 1):
        m._solid([(x + s * a, y - l / 2, 0.1), (x + s * (a - 0.5), y + l / 2, 2.4)])
    return m.part("shell")


def arch_end(m, x, yy, a, b, out, c, gap=None, seg=12, inner="woodd"):
    """Wall that closes an arch. gap: (centre, width) of a gate."""
    top = lambda xx: 0.15 + (b - 0.12) * math.sqrt(max(0.0, 1 - ((xx - x) / (a - 0.12)) ** 2))
    e = a - 0.14
    k = (a - 0.12) * math.sqrt(1 - ((CUT - 0.15) / (b - 0.12)) ** 2)
    xs = {x - e, x + e, *[x + k * math.sin(math.pi / 2 * (-1 + 2 * i / seg)) for i in range(seg + 1)]}
    g0, g1 = (gap[0] - gap[1] / 2, gap[0] + gap[1] / 2) if gap else (1e9, 1e9)
    xs = sorted(xs | ({g0, g1} if gap else set()))

    def put(p, way, col):
        n = (Vector(p[1]) - Vector(p[0])).cross(Vector(p[2]) - Vector(p[0]))
        m._face(p if n.y * way > 0 else p[::-1], col)
    for x0, x1 in zip(xs, xs[1:]):
        if x1 - x0 < 0.01:
            continue
        wall = not g0 - 0.01 < (x0 + x1) / 2 < g1 + 0.01
        for o, way, col in ((yy, out, c), (yy - out * 0.14, -out, inner)):
            if wall:
                m.part("body")
                put([(x0, o, 0.15), (x1, o, 0.15), (x1, o, min(CUT, top(x1))), (x0, o, min(CUT, top(x0)))], way, col)
            if x0 >= x - k - 0.01 and x1 <= x + k + 0.01:
                m.part("shell")
                put([(x0, o, CUT), (x1, o, CUT), (x1, o, max(CUT + 0.001, top(x1))), (x0, o, max(CUT + 0.001, top(x0)))], way, col)
        if wall:
            m.part("body")
            ya, yb = min(yy, yy - out * 0.14), max(yy, yy - out * 0.14)
            m._face([(x0, ya, min(CUT, top(x0))), (x1, ya, min(CUT, top(x1))), (x1, yb, min(CUT, top(x1))), (x0, yb, min(CUT, top(x0)))], "ledge")
    m.part("body")
    for x0, x1 in ((x - e, g0), (g1, x + e)) if gap else ((x - e, x + e),):
        m._solid([(x0, yy - 0.15, 0.15), (x1, yy + 0.15, 2.2)])
    return m.part("shell")


# ====================================================================== pieces ==
def win(m, axis, fixed, out, a0, a1, z, h, n, w=None, c="frame", skip=(), bars=None, trim=None):
    """Windows; trim: colour of the boards around them."""
    wins(m, axis, fixed, out, a0, a1, z, h, n, w, c, bars, skip=skip)
    if trim:
        st = (a1 - a0) / n
        for i in range(n):
            if i not in skip:
                a, ww = a0 + st * (i + 0.5), w or st - 0.3
                for s in (-1, 1):
                    m.wbox(axis, fixed, out, a + s * (ww / 2 + 0.11), 0, z - 0.12, 0.12, 0.08, h + 0.24, trim)
                m.wbox(axis, fixed, out, a, 0, z + h + 0.08, ww + 0.44, 0.1, 0.16, trim)
    return m


def door(m, axis, fixed, out, at, w=0.95, h=2.05, c="plankd", z=0.15, step=True, frame="frame", lamp=False):
    """Plank door with its frame and a step."""
    if axis == "x" and out == -1:
        m.note("door", at, fixed, 0, w=round(w, 2))
    def wb(a, o, zz, ww, d, hh, col):
        return m.wbox(axis, fixed, out, a, o, zz, ww, d, hh, col)
    for s in (-1, 1):
        wb(at + s * (w / 2 + 0.05), -0.02, z, 0.1, 0.12, h + 0.1, frame)
    wb(at, -0.02, z + h, w + 0.2, 0.12, 0.1, frame).wbox(axis, fixed, out, at, 0, z, w, 0.06, h, c)
    for zz in (0.3, h - 0.4):
        wb(at, 0.06, z + zz, w - 0.06, 0.03, 0.12, c)
    wb(at + w * 0.38, 0.06, z + h * 0.47, 0.04, 0.08, 0.14, "steell")
    if step:
        wb(at, 0, 0.1, w + 0.4, 0.35, max(0.1, z - 0.04), "concl")
    return m.lamp(axis, fixed, out, at, z + h + 0.45) if lamp else m


def smoke(m, x, y, z0, z1, r=0.12, c="rust", hat=True, note=0.5):
    """Stove pipe with a hat."""
    m.tube((x, y, z0), (x, y, z1), r, c, seg=8)
    if hat:
        m.tube((x, y, z1 + 0.12), (x, y, z1 + 0.26), r * 2.1, c, 0.02, seg=8).box(x, y, z1 - 0.02, 0.03, r * 1.8, 0.16, c)
    return m.note("smoke", x, y, z1 + 0.3, r=note) if note else m


def flue(m, x, y, z0, z1, w=0.7, c="brick", note=0.6):
    """Square brick chimney."""
    m.box(x, y, z0, w, w, z1 - z0, c, step=4).box(x, y, z1 - 0.3, w + 0.14, w + 0.14, 0.16, c, bottom=True).box(x, y, z1, w * 0.6, w * 0.6, 0.02, "black")
    return m.note("smoke", x, y, z1 + 0.2, r=note) if note else m


def vent(m, x, y, z, r=0.24, h=0.8):
    """Round ventilator."""
    return m.cyl(x, y, z, r, h, "galv", seg=10).cyl(x, y, z + h, r * 1.75, r * 0.9, "galv", 0.05, seg=10)


def barrel(m, x, y, z=0.15, c=None):
    c = c or m.rnd.choice(["signal", "warn", "grey", "rust", "maching", "dark"])
    m.cyl(x, y, z, 0.29, 0.88, c, seg=10)
    for k in (0.28, 0.57):
        m.tube((x, y, z + k), (x, y, z + k + 0.04), 0.302, c, seg=10, caps=False)
    return m.cyl(x + 0.14, y, z + 0.88, 0.04, 0.02, "steel", seg=6)


def barrels(m, x, y, nx, ny, lay=0, z=0.15, c=None, miss=()):
    """Group of drums, some lie on top."""
    for i in range(nx):
        for j in range(ny):
            if (i, j) not in miss:
                barrel(m, x + i * 0.64 + m.rnd.uniform(-0.03, 0.03), y + j * 0.64 + m.rnd.uniform(-0.03, 0.03), z, c)
    for i in range(lay):
        yy = y + (ny - 1) * 0.32
        m.tube((x + i * 0.64, yy - 0.44, z + 1.17), (x + i * 0.64, yy + 0.44, z + 1.17), 0.29, c or "rust", seg=10)
    return m


def crate(m, x, y, z=0.15, l=1.1, w=0.7, h=0.6, c="wood", rz=0):
    o = m.push(x, y, z, rz)
    m.box(0, 0, 0.05, l, w, h - 0.05, c, step=3)
    for a in (-1, 1):
        m.box(a * (l / 2 - 0.1), 0, 0, 0.1, w + 0.05, h + 0.025, "woodd" if c in ("wood", "woodd") else c, step=3)
    return m.pop(o)


def crates(m, x, y, z=0.15, n=3, high=2, c="wood", l=1.1, w=0.7, h=0.5, rz=0):
    """Stack of crates along x."""
    o = m.push(x, y, z, rz)
    for k in range(high):
        for i in range(n - (1 if k and m.rnd.random() < 0.6 and n > 1 else 0)):
            crate(m, (i - (n - 1) / 2) * (l + 0.06) + m.rnd.uniform(-0.04, 0.04), m.rnd.uniform(-0.04, 0.04), k * h, l, w, h, c, m.rnd.uniform(-2, 2))
    return m.pop(o)


def pallets(m, x, y, n=5, z=0.15, rz=0):
    o = m.push(x, y, z, rz)
    for i in range(n):
        p = m.push(m.rnd.uniform(-0.05, 0.05), m.rnd.uniform(-0.05, 0.05), i * 0.145, m.rnd.uniform(-3, 3))
        m.box(0, 0, 0.1, 1.2, 0.95, 0.04, "wood", bottom=True)
        for k in (-0.52, 0, 0.52):
            m.box(k, 0, 0, 0.1, 0.95, 0.1, "woodd")
        m.pop(p)
    return m.pop(o)


def firewood(m, x, y, l=2.4, h=1.2, rz=0, z=0.15):
    """Split logs stacked between two posts, seen from local -y."""
    o = m.push(x, y, z, rz)
    m.box(0, 0.05, 0, l, 0.46, h - 0.06, "woodd", step=3)
    r, d = m.rnd, 0.2
    for k in range(int(h / d)):
        for i in range(int(l / d)):
            a = -l / 2 + (i + 0.4 + 0.25 * (k % 2)) * d
            m.tube((a, -0.16, 0.1 + k * d), (a, -0.21 - r.uniform(0, 0.07), 0.1 + k * d), r.uniform(0.075, 0.105), r.choice(("wood", "wood", "woodd")), seg=5)
    for s in (-1, 1):
        m.box(s * (l / 2 + 0.05), 0, 0, 0.08, 0.1, h + 0.15, "woodd")
    return m.pop(o)


def tyres(m, x, y, n=4, r=0.5, z=0.15):
    for i in range(n):
        xx, yy = x + m.rnd.uniform(-0.05, 0.05), y + m.rnd.uniform(-0.05, 0.05)
        m.tube((xx, yy, z + i * 0.27), (xx, yy, z + i * 0.27 + 0.25), r, "rubber", seg=12)
    return m.cyl(xx, yy, z + n * 0.27 - 0.02, r * 0.56, 0.008, "black", seg=10)


def bottles(m, x, y, n=3, rz=0, z=0.15):
    """Gas cylinders chained to a rail."""
    o = m.push(x, y, z, rz)
    for i in range(n):
        c = ("signal", "signal", "cream", "warn")[i % 4]
        m.cyl(i * 0.27, 0, 0, 0.11, 1.25, c, seg=8).cyl(i * 0.27, 0, 1.25, 0.11, 0.12, c, 0.04, seg=8).cyl(i * 0.27, 0, 1.37, 0.05, 0.12, "brass", seg=6)
    return m.box((n - 1) * 0.135, 0.15, 0.8, n * 0.27 + 0.1, 0.05, 0.06, "steel", bottom=True).pop(o)


def bars(m, x, y, l, n=8, w=1.2, rz=0, z=0.15, c="steel rust steel"):
    """Bars, tubes and angles on timber sleepers."""
    o = m.push(x, y, z, rz)
    for k in (-0.35, 0.35):
        m.box(k * l, 0, 0, 0.16, w + 0.2, 0.14, "woodd")
    r, cc = m.rnd, c.split()
    for i in range(n):
        e, yy = r.uniform(0, 0.6), -w / 2 + (i + 0.5) * w / n
        if i % 3:
            m.tube((-l / 2 + e, yy, 0.2), (l / 2 - r.uniform(0, 0.4), yy, 0.2), 0.055, cc[i % len(cc)], seg=6)
        else:
            m.box(0, yy, 0.14, l - e, 0.11, 0.11, cc[i % len(cc)])
    for i in range(n // 2):
        yy = -w / 2 + (i * 2 + 1) * w / n
        m.tube((-l / 2 + r.uniform(0, 0.5), yy, 0.3), (l / 2 - r.uniform(0, 0.5), yy, 0.3), 0.05, cc[(i + 1) % len(cc)], seg=6)
    return m.pop(o)


def insulators(m, axis, fixed, out, a, z, n=3):
    """Where the power line comes to the house: a bracket with white insulators."""
    f = m._on_wall(axis, fixed, out)
    m.wbox(axis, fixed, out, a, 0.22, z, n * 0.35, 0.06, 0.06, "steel").wbox(axis, fixed, out, a, 0, z, 0.06, 0.25, 0.06, "steel")
    for i in range(n):
        p = f(a + (i - (n - 1) / 2) * 0.32, 0.25, z + 0.06)
        m.cyl(*p, 0.05, 0.16, "renderw", 0.035, seg=6)
    return m


def stair(m, x, y, z0, z1, run, rz=0, w=0.95, c="steel", rail="framed"):
    """Outside stair that climbs along local +x from (x, y)."""
    o = m.push(x, y, 0, rz)
    n = max(3, round((z1 - z0) / 0.2))
    for i in range(n):
        m.box(run * (i + 0.5) / n, 0, z0 + (z1 - z0) * (i + 1) / n - 0.05, run / n + 0.04, w, 0.05, c, bottom=True)
    for s in (-1, 1):
        m.tube((0, s * w / 2, z0), (run, s * w / 2, z1 - 0.08), 0.07, c, seg=4, smooth=False)
        m.tube((0, s * w / 2, z0 + 1.0), (run, s * w / 2, z1 + 1.0), 0.03, rail, seg=4)
        for i in range(4):
            k = i / 3
            m.tube((run * k, s * w / 2, z0 + (z1 - z0) * k), (run * k, s * w / 2, z0 + (z1 - z0) * k + 1.0), 0.025, rail, seg=4)
    return m.pop(o)


def weeds(m, *pts):
    for x, y, s in pts:
        m.note("plant", x, y, 0.1, id=("scrub", "bush", "scrub")[int(abs(x * 5 + y * 3)) % 3], s=s)
    return m


def walk(m, x0, y0, x1, y1):
    """Somebody goes to and fro here."""
    return m.note("walk", x0, y0, 0.16, to=[round(x1, 2), round(-y1, 2)])


def posts(m, x0, x1, y, h, n, c="woodd"):
    """Timber posts with braces under an open eave."""
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        m.box(x, y, 0.15, 0.2, 0.2, h, c)
        for s in (-1, 1):
            if (i or s > 0) and (i < n - 1 or s < 0):
                m.tube((x, y, h - 0.65), (x + s * 0.7, y, h + 0.1), 0.06, c, seg=4, smooth=False)
    return m.box((x0 + x1) / 2, y, h - 0.07, x1 - x0 + 0.3, 0.2, 0.22, c, bottom=True, step=6)


# ================================================================= what is inside ==
def gun(m, f):
    """Simple rifle. f maps (along, up, sideways) to a place."""
    for l0, l1, u0, u1, w, c in ((-0.42, -0.12, -0.06, 0.05, 0.02, "wood"), (-0.14, 0.2, -0.02, 0.06, 0.022, "black"), (0.18, 0.44, -0.01, 0.04, 0.02, "wood"), (0.42, 0.66, 0.012, 0.034, 0.012, "steel")):
        m.hull([f(a, b, s * w) for a, b in ((l1, u0 * 0.6), (l0, u0), (l1, u1), (l0, u1)) for s in (-1, 1)], c, bev=0)
    return m.hull([f(a, b, s * 0.014) for a, b in ((0.04, -0.02), (0.11, -0.02), (0.1, -0.19), (0.16, -0.18)) for s in (-1, 1)], "dark", bev=0)


def gunrack(m, x, y, n=8, rz=0):
    """Wooden rack with finished rifles, open to local -y."""
    o = m.push(x, y, 0.15, rz)
    l = n * 0.17 + 0.2
    m.box(0, 0, 0, l, 0.42, 0.12, "woodd").box(0, 0.14, 0.82, l, 0.05, 0.09, "wood", bottom=True).box(0, 0.16, 0.45, l, 0.04, 0.07, "wood", bottom=True)
    for s in (-1, 1):
        m.box(s * l / 2, 0.06, 0, 0.06, 0.34, 1.05, "woodd")
    for i in range(n):
        xx = -l / 2 + 0.18 + i * 0.17
        gun(m, lambda a, u, w: (xx + w, 0.02 - u + (a + 0.4) * 0.06, 0.56 + a))
    return m.pop(o)


def vice(m, x, y, z):
    m.box(x, y, z, 0.12, 0.16, 0.14, "maching").box(x, y - 0.14, z + 0.04, 0.14, 0.07, 0.12, "maching", bottom=True)
    return m.tube((x - 0.12, y - 0.24, z + 0.09), (x + 0.12, y - 0.24, z + 0.09), 0.012, "steel", seg=4)


def wbench(m, x, y, rz=0, l=2.4, kind="gun", men=1, lamp=True, d=0.8):
    """Heavy wooden bench with vices. Who works there stands at local -y. kind: gun, parts, brass, grenade, plans or empty."""
    o = m.push(x, y, 0.15, rz)
    r, t = m.rnd, 0.92
    m.box(0, 0, 0.84, l, d, 0.08, "wood", bottom=True, step=3)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * (l / 2 - 0.12), b * (d / 2 - 0.1), 0, 0.1, 0.1, 0.84, "woodd")
    m.box(0, 0.05, 0.25, l - 0.2, d - 0.25, 0.05, "woodd", bottom=True)
    for i in range(max(1, int(l / 1.3))):
        crate(m, -l / 2 + 0.6 + i * 1.2, 0.05, 0.3, 0.6, 0.4, 0.3, r.choice(("wood", "olive", "steel")))
    for i in range(men):
        a = (i + 0.5 - men / 2) * l / men
        m.note("work", a + r.uniform(-0.1, 0.1), -d / 2 - 0.38, 0)
        if kind == "gun":
            vice(m, a - 0.5, -d / 2 + 0.16, t)
            gun(m, lambda q, u, w: (a + 0.1 + q, -0.05 + u + q * 0.15, t + 0.025 + w))
            m.box(a + 0.5, -0.26, t, 0.2, 0.14, 0.06, "framed").box(a - 0.5, 0.22, t, 0.26, 0.18, 0.1, "olive")
        elif kind == "parts":
            vice(m, a - 0.4, -d / 2 + 0.16, t)
            for k in range(3):
                u = a + r.uniform(-0.1, 0.5)
                m.tube((u, -0.2 + k * 0.15, t + 0.05), (u + r.uniform(0.15, 0.35), -0.2 + k * 0.15, t + 0.05), 0.05, "steell", seg=6)
            m.box(a + 0.1, 0.28, t, 0.35, 0.2, 0.14, "maching")
        elif kind == "brass":
            m.box(a + 0.28, 0.12, t, 0.42, 0.3, 0.07, "brass").box(a - 0.35, 0.15, t, 0.36, 0.3, 0.1, "wood").box(a - 0.35, 0.15, t + 0.1, 0.3, 0.24, 0.01, "copper")
        elif kind == "grenade":
            for k in range(4):
                m.cyl(a - 0.15 + k * 0.16, 0.12, t, 0.055, 0.13, "uniform", 0.045, seg=7)
            m.box(a - 0.5, 0.1, t, 0.3, 0.3, 0.1, "wood")
        elif kind == "plans":
            m.box(a, 0, t, 0.9, 0.6, 0.012, "frame").box(a + 0.1, -0.12, t + 0.012, 0.5, 0.04, 0.02, "wood")
    if lamp:
        m.tube((0, d / 2 - 0.04, t), (0, d / 2 - 0.1, t + 0.75), 0.015, "framed", seg=4).box(0, d / 2 - 0.2, t + 0.72, 0.4, 0.2, 0.06, "frame", bottom=True)
    return m.pop(o)


def drill(m, x, y, rz=0):
    """Pillar drill."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, 0.6, 0.7, 0.12, "maching").cyl(0, 0.15, 0.12, 0.07, 1.75, "steel", seg=8).box(0, -0.12, 0.85, 0.46, 0.46, 0.07, "steel", bottom=True)
    m.cbox(0, -0.02, 1.45, 0.3, 0.7, 0.42, "maching", 0.05).cyl(0, -0.22, 1.12, 0.035, 0.34, "steell", seg=6).cyl(0, 0.25, 1.87, 0.13, 0.26, "maching", seg=8)
    m.tube((0.15, -0.15, 1.55), (0.42, -0.3, 1.38), 0.015, "steel", seg=4)
    return m.note("work", 0, -0.85, 0).pop(o)


def mill(m, x, y, rz=0, c="maching"):
    """Knee milling machine."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0.1, 0, 0.9, 1.3, 0.2, c).box(0, 0.45, 0.2, 0.7, 0.6, 1.5, c).cbox(0, 0.1, 1.45, 0.5, 1.3, 0.4, c, 0.05)
    m.box(0, -0.2, 0.2, 0.34, 0.5, 0.6, c).box(0, -0.2, 0.8, 1.5, 0.36, 0.12, "steel", bottom=True).cyl(0, -0.3, 1.1, 0.1, 0.36, "steell", seg=8)
    m.box(0.1, -0.2, 0.92, 0.5, 0.2, 0.1, "steell").tube((0.8, -0.2, 0.86), (0.88, -0.2, 0.86), 0.13, "steel", seg=8)
    return m.note("work", 0.35, -0.95, 0).note("spark", 0.1, -0.3, 1.1, c="chips").pop(o)


def handpress(m, x, y, rz=0, c="maching", s=1.0, work=True):
    """Flywheel press of the thirties."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, 0.8 * s, 0.9 * s, 0.75 * s, c).box(0, -0.1 * s, 0.75 * s, 0.7 * s, 0.6 * s, 0.1 * s, "steel")
    m.box(0, 0.28 * s, 0.75 * s, 0.6 * s, 0.32 * s, 1.0 * s, c).cbox(0, -0.02 * s, 1.5 * s, 0.6 * s, 0.9 * s, 0.4 * s, c, 0.05).box(0, -0.2 * s, 1.1 * s, 0.22 * s, 0.22 * s, 0.42 * s, "steell", bottom=True)
    m.tube((0.34 * s, 0.1 * s, 1.7 * s), (0.44 * s, 0.1 * s, 1.7 * s), 0.46 * s, "steel", seg=14).tube((0.3 * s, 0.1 * s, 1.7 * s), (0.5 * s, 0.1 * s, 1.7 * s), 0.1 * s, "framed", seg=8)
    m.box(-0.62 * s, -0.2 * s, 0, 0.36, 0.36, 0.55, "wood").box(-0.62 * s, -0.2 * s, 0.55, 0.3, 0.3, 0.02, "brass")
    return (m.note("work", 0, -0.95 * s, 0) if work else m).pop(o)


def grinder(m, x, y, rz=0):
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, 0.36, 0.36, 0.85, "maching").tube((-0.2, 0, 1.0), (0.2, 0, 1.0), 0.13, "maching", seg=8)
    for s in (-1, 1):
        m.tube((s * 0.24, 0, 1.0), (s * 0.31, 0, 1.0), 0.17, "concl", seg=10)
    return m.note("work", 0.2, -0.7, 0).note("spark", 0.27, -0.2, 1.0, c="chips").pop(o)


def genset(m, x, y, rz=0, s=1.0, c="maching", work=True):
    """Diesel engine, radiator and generator on one frame, 3.6 m long."""
    o = m.push(x, y, 0.15, rz)
    for k in (-1, 1):
        m.box(0, k * 0.42 * s, 0, 3.7 * s, 0.14 * s, 0.22 * s, "framed")
    m.cbox(-0.35 * s, 0, 0.25 * s, 1.7 * s, 0.66 * s, 0.8 * s, c, 0.05).box(-0.35 * s, 0, 1.05 * s, 1.6 * s, 0.42 * s, 0.22 * s, "steell").box(-0.35 * s, 0, 0.2 * s, 1.5 * s, 0.9 * s, 0.1 * s, "steel")
    for i in range(4):
        m.box((-0.95 + i * 0.4) * s, 0, 1.27 * s, 0.26 * s, 0.34 * s, 0.1 * s, c)
        m.tube(((-0.95 + i * 0.4) * s, 0.2 * s, 1.1 * s), ((-0.95 + i * 0.4) * s, 0.42 * s, 1.16 * s), 0.05 * s, "rust", seg=6)
    m.tube((-1.1 * s, 0.44 * s, 1.16 * s), (0.4 * s, 0.44 * s, 1.16 * s), 0.08 * s, "rust", seg=8)
    m.box(-1.55 * s, 0, 0.25 * s, 0.22 * s, 1.0 * s, 1.25 * s, c).box(-1.67 * s, 0, 0.33 * s, 0.04, 0.88 * s, 1.08 * s, "grille")
    m.tube((0.5 * s, 0, 0.68 * s), (0.66 * s, 0, 0.68 * s), 0.42 * s, "steel", seg=14).tube((0.66 * s, 0, 0.68 * s), (1.6 * s, 0, 0.68 * s), 0.36 * s, "machineb", seg=14).box(1.15 * s, 0, 1.0 * s, 0.5 * s, 0.4 * s, 0.28 * s, "grey")
    if work:
        m.note("work", 0.2 * s, -1.05 * s, 0)
    return m.pop(o)


# ================================================================ the first nine ==
@one
def site_office():
    """The company office, after the user's second picture (2026-12-18): two floors of precast concrete panels, the
    upper one painted cream and standing out on a slab belt with corbels, four wide steel windows over the front, a low
    gable roof of corrugated sheets, a sheet canopy on brackets over the door, three concrete steps and a roof ladder
    on the east end."""
    m = Model("site_office")
    w, d, f1, f2 = 10.0, 7.0, 3.2, 3.0
    base(m, 12, 10, None)   # no platform: it stands in the grass (user, 2026-12-18)
    m.reveal = "offg"       # the panels go right up to the steel frames, no trim round the windows
    house(m, 0, -0.7, w + 0.9, d + 1.8)   # with the steps and the canopy
    y0, y1, x0, x1 = -d / 2, d / 2, -w / 2, w / 2
    ov = 0.35                                 # the upper floor stands out over the ground floor, front and ends
    X0, X1, Y0, Y1 = x0 - ov, x1 + ov, y0 - ov, y1
    W, D, yu = X1 - X0, Y1 - Y0, (Y0 + Y1) / 2
    z1 = 0.45 + f1          # the floor slab between the floors
    zu = z1 + 0.26          # bottom of the upper walls
    h = zu + f2             # eaves
    m.box(0, 0, 0.0, w + 0.5, d + 0.5, 0.2, "concd", step=5)      # plinth in two steps
    m.box(0, 0, 0.2, w + 0.24, d + 0.24, 0.25, "concd", step=5)
    m.box(0, 0, 0.45, w, d, z1 - 0.45, "offg", step=4)
    m.box(0, yu, z1, W + 0.1, D + 0.1, 0.12, "offl", step=5)           # the slab, its edge a belt in two steps
    m.box(0, yu, z1 + 0.12, W + 0.26, D + 0.26, 0.14, "offl", step=5)
    m.box(0, yu, zu, W, D, f2, "offg", step=4)
    for axis, fixed, o, at, l in (("x", Y0, -1, 0, W), ("y", X0, -1, yu, D), ("y", X1, 1, yu, D)):   # cream paint: front and ends
        m.wbox(axis, fixed, o, at, 0, zu, l + (0.08 if axis == "x" else 0), 0.04, f2 - 0.2, "offy")
    m.box(0, yu, h - 0.2, W + 0.1, D + 0.1, 0.2, "offl", step=5)       # ring beam under the eaves
    # corbels under the belt
    for i in range(5):
        m.wbox("x", y0, -1, x0 + w * (i + 0.5) / 5, 0, z1 - 0.22, 0.4, ov - 0.03, 0.22, "offl")
    for xx, o in ((x0, -1), (x1, 1)):
        for i in range(3):
            m.wbox("y", xx, o, y0 + d * (i + 0.5) / 3, 0, z1 - 0.22, 0.4, ov - 0.03, 0.22, "offl")
    # joints between the panels: thin, a little darker
    def joint_v(axis, fixed, out, at, za, zb, o=-0.01):
        m.wbox(axis, fixed, out, at, o, za, 0.03, 0.02, zb - za, "offj")
    def joint_h(axis, fixed, out, a0, a1, z, o=-0.01):
        m.wbox(axis, fixed, out, (a0 + a1) / 2, o, z, a1 - a0, 0.02, 0.03, "offj")
    def bolt(axis, fixed, out, at, z):
        m.wbox(axis, fixed, out, at, 0, z - 0.025, 0.05, 0.02, 0.05, "offj")
    zb0, zb1 = 0.45 + 0.3, z1 - 0.5
    for yy, o in ((y0, -1), (y1, 1)):   # ground floor: four panels, a bolt in every corner
        for i in range(1, 4):
            a = x0 + w * i / 4
            joint_v("x", yy, o, a, 0.45, z1 - 0.22)
            for sx in (-0.18, 0.18):
                for zz in (zb0, zb1):
                    bolt("x", yy, o, a + sx, zz)
        joint_h("x", yy, o, x0, x1, 0.45 + 0.62)
    for xx, o in ((x0, -1), (x1, 1)):
        for i in range(1, 3):
            a = y0 + d * i / 3
            joint_v("y", xx, o, a, 0.45, z1 - 0.22)
            for sy in (-0.18, 0.18):
                for zz in (zb0, zb1):
                    bolt("y", xx, o, a + sy, zz)
        joint_h("y", xx, o, y0, y1, 0.45 + 0.62)
    for yy, o, k in ((Y0, -1, 0.035), (Y1, 1, -0.01)):   # upper floor: one panel a window
        for i in range(1, 4):
            joint_v("x", yy, o, X0 + W * i / 4, zu, h - 0.2, k)
        joint_h("x", yy, o, X0, X1, zu + 0.55, k)
    for xx, o in ((X0, -1), (X1, 1)):
        for i in range(1, 3):
            joint_v("y", xx, o, Y0 + D * i / 3, zu, h - 0.2, 0.035)
        joint_h("y", xx, o, Y0, Y1, zu + 0.55, 0.035)
    # windows: steel frames, three lights wide and two high; four over the front, three beside the door
    up, low, B = zu + 0.75, 0.45 + 0.95, 3 * 16 + 2
    m.steel = True
    win(m, "x", Y1, 1, X0, X1, up, 1.6, 4, 1.55, "framed", bars=B)
    win(m, "x", y0, -1, x0, x1, low, 1.55, 4, 1.5, "framed", bars=B, skip=(0,))
    win(m, "x", y1, 1, x0, x1, low, 1.55, 4, 1.5, "framed", bars=B, skip=(1,))
    m.reveal = "offy"       # in the painted walls
    win(m, "x", Y0, -1, X0, X1, up, 1.6, 4, 1.55, "framed", bars=B)
    win(m, "y", X1, 1, Y1 - 2.2, Y1 - 0.7, up + 0.15, 1.45, 1, 0.95, "framed", bars=2 * 16 + 3)   # east end: one small one
    win(m, "y", X0, -1, -0.9, 0.9, up, 1.6, 1, 1.55, "framed", bars=B)
    m.reveal = "offg"
    # door, its canopy of sheet on two brackets, the lamp and three concrete steps
    xd = x0 + w / 8
    m.part("body")
    door(m, "x", y0, -1, xd, 1.0, 2.15, "offd", z=0.45, step=False, frame="offl")
    m.wbox("x", y0, -1, xd, 0.065, 0.45 + 1.25, 0.5, 0.02, 0.6, "framed")   # the light in the door
    for i, (dy, dw) in enumerate(((1.5, 2.6), (1.15, 2.3), (0.8, 2.0))):
        m.box(xd, y0 - dy / 2, 0.15 * i, dw, dy, 0.15, "offl")
    mono(m, xd, y0 - 0.6, 2.9, 2.0, 1.2, 0.45, "asbg", None, over=0.05, hi="n")
    for sx in (-0.9, 0.9):   # brackets: a strut and a tie
        m.tube((xd + sx, y0 - 0.03, 2.15), (xd + sx, y0 - 1.1, 2.9), 0.025, "offr", seg=5)
        m.tube((xd + sx, y0 - 0.03, 2.15), (xd + sx, y0 - 0.03, 3.3), 0.025, "offr", seg=5)
    m.wbox("x", y0, -1, xd + 0.1, 0, 3.42, 0.34, 0.1, 0.18, "framed")   # bulkhead lamp over the canopy
    m.lamp("x", y0, -1, xd + 0.1, 3.4)
    # east end: the electric box with its pipe up to the belt and along it, the ladder to the roof
    ye = y0 + 1.3
    m.wbox("y", x1, 1, ye, 0, 1.0, 0.45, 0.16, 0.6, "offd")
    m.tube((x1 + 0.05, ye, 1.6), (x1 + 0.05, ye, z1 - 0.35), 0.02, "steel", seg=5)
    m.tube((x1 + 0.05, ye, z1 - 0.35), (x1 + 0.05, y1 - 0.4, z1 - 0.35), 0.02, "steel", seg=5)
    m.wbox("y", x1, 1, y1 - 0.4, 0, z1 - 0.5, 0.2, 0.1, 0.3, "offd")
    m.part("shell")
    yl, xl, top = 0.3, X1 + 0.22, h + 0.75
    for sy in (-0.24, 0.24):
        m.tube((xl, yl + sy, 1.5), (xl, yl + sy, top), 0.022, "offr", seg=5)
        m.tube((xl, yl + sy, top), (xl - 0.25, yl + sy, top + 0.22), 0.022, "offr", seg=5)   # the hoops over the eaves
        m.tube((xl - 0.25, yl + sy, top + 0.22), (xl - 0.5, yl + sy, top), 0.022, "offr", seg=5)
        m.tube((xl - 0.5, yl + sy, top), (xl - 0.5, yl + sy, h + 0.45), 0.022, "offr", seg=5)
        for zz in (2.0, zu + 0.5, zu + 1.9):   # stays to the wall
            m.tube((xl, yl + sy, zz), ((x1 if zz < z1 else X1), yl + sy, zz), 0.016, "offr", seg=4)
    for i in range(int((top - 1.7) / 0.32)):
        m.tube((xl, yl - 0.24, 1.7 + i * 0.32), (xl, yl + 0.24, 1.7 + i * 0.32), 0.016, "offr", seg=4)
    # low gable roof of corrugated sheets, ridge along the front, the gables clad in sheet
    pitch(m, 0, yu, h, W, D, 1.35, "asbg", "tind", 0.4)
    m.box(0, yu, h + 1.35 + 0.02, W + 0.8, 0.7, 0.05, "galv", step=5)   # the flat ridge sheet
    vent(m, 0.6, yu, h + 1.35, 0.1, 0.6)
    m.box(0.6, yu, h + 1.38, 0.45, 0.45, 0.06, "offr")
    for yy, o in ((Y0, -1), (Y1, 1)):   # gutters and the down pipes: at the east corner in front, both behind
        m.tube((X0 - 0.4, yy + o * 0.45, h - 0.08), (X1 + 0.4, yy + o * 0.45, h - 0.08), 0.06, "offr", seg=6)
        yw = (y0 if o < 0 else y1) + o * 0.1
        for xx, xw in ((X0 + 0.1, x0 + 0.1), (X1 - 0.1, x1 - 0.1)):   # down the upper wall, a bend under the belt, down the lower
            if o < 0 and xx < 0:
                continue
            m.tube((xx, yy + o * 0.45, h - 0.08), (xx, yy + o * 0.1, h - 0.4), 0.045, "galv", seg=6)
            m.tube((xx, yy + o * 0.1, h - 0.4), (xx, yy + o * 0.1, z1 + 0.5), 0.045, "galv", seg=6)
            m.tube((xx, yy + o * 0.1, z1 + 0.5), (xw, yw, z1 - 0.3), 0.045, "galv", seg=6)
            m.tube((xw, yw, z1 - 0.3), (xw, yw, 0.25), 0.045, "galv", seg=6)
    return m


@one
def lathe_shop():
    """Brick shop with a step of glass in the roof over a row of old lathes."""
    m = Model("lathe_shop")
    x, y, w, d, h = -0.9, -0.2, 13.0, 9.8, 3.3
    base(m, 16, 11, "slabd", (x, y, w, d, "conc"))
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "brick", [("s", x, 2.8)], t=0.3)
    for yy, o in ((y0, -1), (y1, 1)):
        arches(m, "x", yy, o, x0 + 0.3, x1 - 0.3, 1.4, 1.75, 5, 1.5, "brick", "brickd", "concl", skip=(2,) if o < 0 else ())
    arches(m, "y", x1, 1, y0 + 0.4, y1 - 0.4, 1.4, 1.75, 3, 1.6, "brick", "brickd", "concl")
    arches(m, "y", x0, -1, y0 + 0.4, y1 - 0.4, 1.4, 1.75, 3, 1.6, "brick", "brickd", "concl")
    gates(m, "x", y0, x, 2.7, 2.6, "plankg", lamp=False)
    m.lamp("x", y0, -1, x + 1.9, 3.0)
    z, ym = 0.15 + h, y - 0.6   # the front slope rises to the glass, the back slope falls from it
    mono(m, x, (y0 + ym) / 2, z, w, ym - y0, 0.95, "asb", "brick", 0.35, mend=3, cols="tar tinr asbd")
    top = z + 2.35
    m.box(x, ym + 0.07, z + 1.0, w, 0.16, 1.35, "brickd", step=4)
    win(m, "x", ym, -1, x0 + 0.1, x1 - 0.1, z + 1.3, 0.85, 5, 2.4, "framed", bars=5 * 16 + 2)
    mono(m, x, (ym + y1) / 2, z, w, y1 - ym, top - z, "asb", "brick", 0.35, hi="s", mend=3, cols="tar tinr asbd")
    flue(m, x0 + 1.4, y1 - 0.9, z, z + 2.5, 0.65)
    m.part("inside")
    for i, (a, b) in enumerate(((-4.2, 0.9), (4.0, 0.9), (-4.2, -2.3), (4.0, -2.3))):
        lathe(m, x + a, y + b, 0, 3.2, 0.07 + 0.03 * i)
    wbench(m, x - 2.6, y1 - 1.0, 0, 3.4, "parts", 2)
    drill(m, x + 0.6, y1 - 1.0)
    grinder(m, x + 2.0, y1 - 1.0)
    rack(m, x + 4.6, y1 - 0.95, 2.6, 2, 0.95, 0.8, 0, "steel rust maching", 0.9)
    for s in (-1, 1):
        m.box(x + s * 1.5, ym, 0.15, 0.2, 0.2, h, "steel")
    walk(m, x, y0 + 1.2, x, y + 2.4)
    m.part("body")
    bars(m, 6.55, 1.4, 5.6, 7, 1.2, 90)
    m.box(6.5, -3.2, 0.15, 1.6, 1.4, 0.7, "rust").box(6.5, -3.2, 0.8, 1.45, 1.25, 0.1, "steell")   # swarf
    barrels(m, 6.3, 4.6, 2, 1)
    weeds(m, (-7.6, 3.6, 0.4), (7.3, -4.6, 0.35))
    return m


# ============================================================= the other small ones ==
def bank(m, x0, y0, x1, y1, h, top=0.9, c="grass"):
    """Earth bank with sloped sides."""
    k = min(h * 0.75, (x1 - x0 - 0.3) / 2, (y1 - y0 - 0.3) / 2)
    k = min(k, (min(x1 - x0, y1 - y0) - top) / 2)
    return m.hull([p for p in ((x0, y0, 0.1), (x1, y0, 0.1), (x1, y1, 0.1), (x0, y1, 0.1), (x0 + k, y0 + k, h), (x1 - k, y0 + k, h), (x1 - k, y1 - k, h), (x0 + k, y1 - k, h))], c, bev=0)


@one
def cartridge_shop():
    """Long low house of peeling plaster, women at rows of hand presses behind many windows."""
    m = Model("cartridge_shop")
    x, y, w, d, h = -0.3, -1.3, 18.4, 8.6, 3.2
    base(m, 20, 12, "slabd", (x, y, w, d, "floorw"))
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "plaster", [("s", x, 2.6)], "concd", 0.5, 0.3)
    z = 0.15 + h
    for yy, o in ((y0, -1), (y1, 1)):
        win(m, "x", yy, o, x0 + 0.4, x - 1.7, 1.4, 1.35, 5, 1.0, bars=2 * 16 + 3)
        win(m, "x", yy, o, x + 1.7, x1 - 0.4, 1.4, 1.35, 5, 1.0, bars=2 * 16 + 3)
        m.wbox("x", yy, o, x, 0, 2.95, w, 0.08, 0.16, "concl")
    for xx, s in ((x0, -1), (x1, 1)):
        win(m, "y", xx, s, y0 + 0.5, y1 - 0.5, 1.4, 1.35, 3, 1.0, bars=2 * 16 + 3)
        win(m, "y", xx, s, y - 0.6, y + 0.6, 3.7, 0.7, 1, 0.8)
    pitch(m, x, y, z, w, d, 1.9, "asbd", "plaster", 0.4, mend=5, cols="asb tinr tar asb")
    gates(m, "x", y0, x, 2.5, 2.4, "plankb", lamp=False)
    m.lamp("x", y0, -1, x - 1.75, 2.6)
    # gablet over the door
    m.hull([(x + s * 1.75, y0 - 0.28, 3.0) for s in (-1, 1)] + [(x + s * 1.75, y0 + 1.6, 3.0) for s in (-1, 1)] + [(x + s * 1.75, b, 3.55) for s in (-1, 1) for b in (y0 - 0.28, y0 + 1.6)] + [(x, b, 4.5) for b in (y0 - 0.28, y0 + 1.6)], "plaster", bev=0)
    for s in (-1, 1):
        q = [(x + s * 2.05, y0 - 0.45, 3.45), (x + s * 2.05, y0 + 2.6, 3.45), (x, y0 + 2.6, 4.62), (x, y0 - 0.45, 4.62)]
        m.quad(*(q if s > 0 else q[::-1]), "asbd", step=5)
    text(m, "ЦЕХ 2", "x", y0 - 0.29, -1, x, 3.45, 0.36, "framed")
    for k in (-6.6, -3.2, 3.4, 6.8):
        vent(m, x + k, y, z + 1.6, 0.2, 0.75)
    flue(m, x0 + 2.0, y + 1.8, z + 0.8, z + 2.9, 0.6)
    m.part("inside")
    for i in range(4):
        for s in (-1, 1):
            handpress(m, x + s * (2.6 + i * 1.75), y - 1.2, 0, ("maching", "machineb")[i % 2], 0.9)
    for s in (-1, 1):
        wbench(m, x + s * 5.2, y1 - 1.0, 0, 5.6, "brass", 3)
        crates(m, x + s * 5.6, y0 + 0.75, n=3, high=2, c="olive", l=1.0, w=0.5, h=0.35)
    walk(m, x, y0 + 1.2, x, y + 2.6)
    walk(m, x0 + 1.6, y + 1.3, x1 - 1.6, y + 1.3)
    m.part("body")
    crates(m, -6.2, 4.3, n=4, high=2, c="olive", l=1.0, w=0.6, h=0.4)
    crates(m, -0.6, 4.4, n=2, high=2, c="wood", l=1.2, w=0.9, h=0.6)
    pallets(m, 3.0, 4.5, 5)
    barrels(m, 5.2, 4.4, 4, 1)
    m.box(8.6, 4.3, 0.15, 1.5, 1.2, 0.75, "rust").box(8.6, 4.3, 0.86, 1.3, 1.0, 0.1, "brass")
    weeds(m, (-9.2, 4.6, 0.45), (1.6, 5.2, 0.35))
    return m


@one
def powder_hut():
    """Light hut between earth banks: if it goes up, the roof flies and the neighbours stay."""
    m = Model("powder_hut")
    x, y, w, d, h = 0.0, -1.95, 6.2, 5.2, 2.7
    base(m, 14, 10, "trod", (x, y, w, d, "floorw"))
    house(m, 0.0, 0.1, 13.6, 9.4)   # with its banks
    y0 = y - d / 2
    bank(m, -6.8, -4.6, -3.5, 4.8, 2.1)
    bank(m, 3.5, -4.6, 6.8, 4.8, 2.1)
    bank(m, -6.8, 1.5, 6.8, 4.8, 2.1)
    for a, b, c in ((-5.1, -2, 1.9), (-5.0, 1.0, 1.9), (5.1, -1.2, 1.9), (5.2, 2.4, 1.9), (-1.5, 3.2, 1.9), (1.8, 3.1, 1.9), (-6.0, -0.6, 0.9), (6.0, 0.8, 0.9)):
        m.note("plant", a, b, c, id=m.rnd.choice(("bush", "scrub", "scrub")), s=round(m.rnd.uniform(0.4, 0.7), 2))
    for s in (-1, 1):   # timber at the ends of the banks
        m.box(s * 3.45, -2.4, 0.15, 0.12, 3.8, 1.0, "woodd")
    hut(m, x, y, w, d, h, "plankw", [("s", x, 1.9)], "brick", 0.4, 0.15, corners="plankr")
    z = 0.15 + h
    pitch(m, x, y, z, w, d, 1.5, "asb", "plankw", 0.35, mend=2, cols="asbd tar")
    for s in (-1, 1):
        a = x + s * 0.47
        m.wbox("x", y0, -1, a, 0, 0.18, 0.92, 0.07, 2.15, "plankr")
        for zz in (0.4, 1.9):
            m.wbox("x", y0, -1, a, 0.07, zz, 0.86, 0.03, 0.14, "plankr")
        m.wbox("x", y0, -1, x + s * 0.99, -0.02, 0.15, 0.12, 0.12, 2.3, "frame")
        win(m, "x", y0, -1, x + s * 2.1 - 0.6, x + s * 2.1 + 0.6, 1.45, 0.8, 1, 0.8, trim="plankr")
        win(m, "y", x + s * w / 2, s, y - 1.8, y + 1.8, 1.6, 0.7, 2, 0.8, trim="plankr")
    m.wbox("x", y0, -1, x, -0.02, 2.33, 2.1, 0.12, 0.12, "frame")
    text(m, "ОГНЕОПАСНО", "x", y0 - 0.04, -1, x, 2.59, 0.14)
    vent(m, x, y, z + 1.35, 0.2, 0.5)
    m.part("inside")
    wbench(m, x - 1.7, y + 1.7, 0, 2.4, "brass", 1, False)
    wbench(m, x + 1.5, y + 1.7, 0, 2.4, "brass", 1, False)
    for k in range(3):
        m.cyl(x + 2.5, y - 1.6 + k * 0.6, 0.16, 0.24, 0.6, "wood", seg=9).cyl(x + 2.5, y - 1.6 + k * 0.6, 0.76, 0.2, 0.02, "woodd", seg=9)
    crates(m, x - 2.4, y - 1.2, n=1, high=3, c="wood", l=0.9, w=0.6, h=0.35, rz=90)
    m.note("work", x + 1.7, y - 1.2, 0, -90)
    m.part("body")
    for s in (-1, 1):   # lightning rods
        m.cyl(s * 5.9, 4.0, 0.1, 0.1, 5.5, "steell", 0.07, seg=6).cyl(s * 5.9, 4.0, 5.6, 0.05, 4.6, "steell", 0.015, seg=5)
        m.box(s * 5.9, 4.0, 0.1, 0.5, 0.5, 1.3, "concd")
    m.box(-2.75, -4.72, 0.95, 0.9, 0.06, 0.8, "warn", bottom=True).box(-3.1, -4.72, 0.15, 0.07, 0.07, 1.65, "warn").box(-2.4, -4.72, 0.15, 0.07, 0.07, 1.65, "warn")
    for k in (-3.0, -2.5):
        m.cyl(k, -4.8, 1.15, 0.09, 0.24, "warn", r2=0.13, seg=8)
    return m


@one
def grenade_shop():
    """Old brick shop with a stepped gable and the filling room behind thick concrete at its side."""
    m = Model("grenade_shop")
    base(m, 18, 12, "slabd", (-0.2, -0.2, 17, 11, "conc"))
    x, y, w, d, h = -3.1, -0.25, 11.2, 10.8, 3.9
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "brick", [("s", x, 3.0)], t=0.35)
    z = 0.15 + h
    pitch(m, x, y + 0.2, z, w, d - 0.5, 2.9, "asbd", "brick", 0.15, along="y", mend=4, cols="asb tinr tar asb")
    for yy, o in ((y0, -1), (y1, 1)):   # stepped gables
        for k in range(5):
            ww = w + 0.3 - k * 2.25
            m.box(x, yy - o * 0.17, z + k * 0.72 - (0.3 if k == 0 else 0), ww, 0.42, 0.72 + (0.3 if k == 0 else 0.0), "brick", step=4).box(x, yy - o * 0.17, z + (k + 1) * 0.72, ww + 0.12, 0.54, 0.09, "concl")
        m.tube((x, yy, z + 1.25), (x, yy + o * 0.08, z + 1.25), 0.72, "concl", seg=18).tube((x, yy, z + 1.25), (x, yy + o * 0.1, z + 1.25), 0.56, "framed", seg=18)
        m.pane("x", yy, o, x, z + 0.87, 0.76, 0.76, 0.11, 2 * 16 + 2)
    for s in (-1, 1):
        arches(m, "x", y0, -1, x + s * 3.7 - 1.6, x + s * 3.7 + 1.6, 1.4, 2.2, 2, 1.1, "brick", "brickd", "concl")
    arches(m, "x", y1, 1, x0 + 0.4, x1 - 0.4, 1.4, 2.2, 5, 1.3, "brick", "brickd", "concl")
    arches(m, "y", x0, -1, y0 + 0.4, y1 - 0.4, 1.4, 2.2, 5, 1.3, "brick", "brickd", "concl")
    gates(m, "x", y0, x, 2.9, 2.9, "signal", lamp=False)
    m.lamp("x", y0, -1, x, 3.55)
    # filling room
    fx, fw, fd, fh = 5.55, 6.0, 8.8, 2.9
    fy = y0 + fd / 2 + 0.6
    hut(m, fx, fy, fw, fd, fh, "conc", [("s", fx + 1.3, 1.1)], "concd", 0.3, 0.45)
    slab_roof(m, fx, fy, 0.15 + fh, fw + 0.2, fd + 0.3, "felt", "concd", 0.22)
    m.part("body")
    for k in range(4):   # buttresses
        b = fy - fd / 2 + 0.5 + k * (fd - 1.0) / 3
        m.hull([(fx + fw / 2 + a, b + e, zz) for e in (-0.2, 0.2) for a, zz in ((-0.05, 0.15), (0.42, 0.15), (-0.05, 1.34), (0.26, 1.34))], "concd", bev=0)
        m.part("shell").hull([(fx + fw / 2 + a, b + e, zz) for e in (-0.2, 0.2) for a, zz in ((-0.05, 1.34), (0.26, 1.34), (-0.05, 2.7), (0.04, 2.7))], "concd", bev=0)
        m.part("body")
    m.part("shell")
    win(m, "y", fx + fw / 2, 1, fy - fd / 2 + 0.6, fy + fd / 2 - 0.6, 1.95, 0.6, 3, 1.3, "framed")
    win(m, "x", fy + fd / 2, 1, fx - 2.4, fx + 2.4, 1.95, 0.6, 2, 1.3, "framed")
    door(m, "x", fy - fd / 2, -1, fx + 1.3, 1.0, 2.05, "warn", lamp=True)
    text(m, "НЕ КУРИТЬ", "x", fy - fd / 2 - 0.04, -1, fx - 1.0, 1.75, 0.18, "black")
    for k in (-2.4, 0.4, 2.8):
        vent(m, fx, fy + k, 3.2, 0.2, 0.6)
    m.part("inside")
    for i in range(2):
        wbench(m, x - 3.0, y - 1.6 + i * 3.0, 0, 4.4, "grenade", 2)
        handpress(m, x + 2.6, y - 1.6 + i * 3.0, 0, "machineb")
        drill(m, x + 4.2, y - 1.5 + i * 3.0)
    lathe(m, x - 3.0, y1 - 1.2, 0, 2.8, 0.07)
    crates(m, x + 2.8, y1 - 1.0, n=3, high=2, c="olive", l=1.0, w=0.6, h=0.4)
    wbench(m, fx - 0.2, fy + 2.6, 0, 4.4, "grenade", 2)
    m.box(fx + 0.6, fy + 0.7, 0.15, 3.6, 0.3, 2.0, "conc")
    crates(m, fx - 1.8, fy - 2.8, n=1, high=3, c="olive", l=1.1, w=0.6, h=0.4, rz=90)
    m.note("work", fx + 0.4, fy - 1.0, 0, 180)
    walk(m, x, y0 + 1.4, x, y + 2.8)
    m.part("body")
    crates(m, 4.0, 4.9, n=2, high=2, c="olive", l=1.1, w=0.7, h=0.45)
    barrels(m, 6.4, 4.8, 3, 1)
    weeds(m, (8.4, 5.4, 0.35))
    return m


@one
def forge():
    """Smithy with a hearth, a power hammer and a small melting furnace: sooty brick, a smoke vent along the ridge."""
    m = Model("forge")
    x, y, w, d, h = -2.0, -1.1, 13.4, 10.0, 4.0
    base(m, 18, 13, "slabd", (x, y, w, d, "trod"))
    house(m, -0.9, y, 15.6, d)   # with the stack beside the hearth
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "soot", [("s", x - 2.2, 3.4)], "concd", 0.4, 0.35)
    z = 0.15 + h
    pitch(m, x, y, z, w, d, 2.7, "roofr", "soot", 0.4, mend=5, cols="tind tar tin")
    m.box(x, y, z + 2.15, w - 3.6, 1.7, 1.0, "tind", step=4)   # smoke vent with slats
    for s in (-1, 1):
        for k in range(3):
            m.wbox("x", y + s * 0.85, s, x, 0.0, z + 2.62 + k * 0.16, w - 3.9, 0.1, 0.06, "framed")
    pitch(m, x, y, z + 3.15, w - 3.6, 1.7, 0.45, "roofr", "tind", 0.3)
    for k in (0.4, 2.6, 4.8):
        win(m, "x", y0, -1, x + k, x + k + 1.8, 1.6, 2.0, 1, 1.35, "framed", bars=3 * 16 + 4)
    win(m, "x", y0, -1, x0 + 0.35, x0 + 1.95, 1.6, 2.0, 1, 1.35, "framed", bars=3 * 16 + 4)
    win(m, "x", y1, 1, x0 + 0.6, x1 - 0.6, 1.6, 2.0, 5, 1.35, "framed", bars=3 * 16 + 4)
    for xx, s in ((x0, -1), (x1, 1)):
        win(m, "y", xx, s, y0 + 0.6, y1 - 0.6, 1.6, 2.0, 3, 1.35, "framed", bars=3 * 16 + 4)
    gates(m, "x", y0, x - 2.2, 3.3, 3.2, "dark", lamp=False)
    m.lamp("x", y0, -1, x - 2.2, 3.85)
    text(m, "КУЗНИЦА", "x", y0 - 0.02, -1, x + 2.7, 3.72, 0.3, "concl")
    m.part("body")
    sx, sy = 6.0, 1.6
    brickstack(m, sx, sy, 0.62, 14.5, "soot", 1.4)
    m.box((x1 + sx) / 2, sy, 1.5, sx - x1, 0.8, 0.8, "soot", bottom=True)
    m.part("inside")
    # double hearth under a hood
    hx, hy = x1 - 1.6, sy
    m.box(hx, hy, 0.15, 1.8, 2.8, 0.75, "soot").box(hx - 0.1, hy, 0.9, 1.2, 2.2, 0.07, "coal").box(hx - 0.15, hy - 0.5, 0.97, 0.5, 0.5, 0.04, "orange", "hot").box(hx - 0.15, hy + 0.6, 0.97, 0.4, 0.4, 0.04, "orange", "hot")
    m.hull([(hx + a, hy + b, zz) for a, b, zz in ((-0.9, -1.3, 2.0), (0.9, -1.3, 2.0), (-0.9, 1.3, 2.0), (0.9, 1.3, 2.0), (0.2, -0.4, 3.1), (0.8, -0.4, 3.1), (0.2, 0.4, 3.1), (0.8, 0.4, 3.1))], "rust", bev=0)
    for b in (-1.2, 1.2):
        m.box(hx - 0.8, hy + b, 0.9, 0.07, 0.07, 1.1, "steel")
    m.note("work", hx - 1.6, hy - 0.5, 0, -90)
    for ax, ay, rz in ((x + 1.6, y + 1.2, 0), (x + 1.4, y - 1.8, 0)):   # anvils
        o = m.push(ax, ay, 0.15, rz)
        m.cyl(0, 0, 0, 0.3, 0.5, "woodd", seg=9).box(0, 0, 0.5, 0.3, 0.22, 0.16, "steel").hull([(a, b, zz) for b in (-0.08, 0.08) for a, zz in ((-0.3, 0.66), (0.28, 0.66), (-0.3, 0.84), (0.55, 0.84), (0.28, 0.84))], "steel", bev=0)
        m.box(-0.1, 0, 0.84, 0.3, 0.06, 0.05, "orange", "hot").note("work", 0, -0.75, 0).note("spark", 0, 0, 1.0, c="weld").pop(o)
    # power hammer
    o = m.push(x - 3.2, y + 2.3, 0.15)
    m.box(0, 0, 0, 1.5, 1.2, 0.5, "framed").box(0, 0.3, 0.5, 0.7, 0.6, 1.6, "maching").cbox(0, -0.05, 2.0, 0.6, 1.3, 0.55, "maching", 0.06).box(0, -0.42, 1.2, 0.26, 0.26, 0.85, "steell", bottom=True).box(0, -0.42, 0.5, 0.4, 0.4, 0.4, "steel")
    m.tube((0.36, 0.3, 2.0), (0.46, 0.3, 2.0), 0.45, "steel", seg=14).note("work", 0, -1.2, 0).pop(o)
    # small melting furnace and moulding boxes
    m.cyl(x - 5.2, y + 2.6, 0.15, 0.75, 1.2, "rust", seg=14).cyl(x - 5.2, y + 2.6, 1.35, 0.82, 0.14, "steel", seg=14).cyl(x - 5.2, y + 2.6, 1.46, 0.5, 0.05, "orange", seg=12, mat="hot").note("melt", x - 5.2, y + 2.6, 1.6).note("work", x - 5.3, y + 1.2, 0)
    for k in range(3):
        m.box(x - 5.6 + k * 0.95, y - 1.0, 0.15, 0.8, 0.6, 0.4, "rust").box(x - 5.6 + k * 0.95, y - 1.0, 0.55, 0.68, 0.48, 0.02, "dirt")
    m.cyl(x + 3.0, y - 0.4, 0.15, 0.36, 0.7, "steel", seg=10)
    wbench(m, x + 3.4, y0 + 1.0, 180, 3.0, "parts", 1, False)
    walk(m, x - 2.0, y0 + 1.4, x - 1.4, y + 1.4)
    m.part("body")
    # coal bin, scrap, castings
    for p in ((7.0, -2.4, 2.9, 0.14), (8.4, -4.2, 0.14, 3.6), (5.55, -4.2, 0.14, 3.6)):
        m.box(p[0], p[1], 0.15, p[2], p[3], 1.1, "plankd")
    coal_heap(m, 6.98, -4.2, 2.7, 3.4, 1.15)
    bunting(m, -6.4, 5.1, 0.8, 16)
    bars(m, -1.2, 5.3, 6.0, 7, 1.0, c="rust rust steel")
    for i in range(3):
        m.box(3.4 + i * 0.95, 5.3, 0.15, 0.8, 0.8, 0.35 + 0.2 * (i % 2), "rust")
    barrels(m, 7.3, 4.8, 2, 1, c="rust")
    weeds(m, (8.3, 5.6, 0.4), (-8.4, 2.0, 0.35))
    return m


@one
def tool_room():
    """Neat plastered workshop under a hipped roof: the best fitters, milling machines and tall windows."""
    m = Model("tool_room")
    x, y, w, d, h = -0.6, -0.5, 12.0, 8.2, 3.7
    base(m, 14, 10, "slab", (x, y, w, d, "floorw"))
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "renderg", [("s", x, 2.2)], "concd", 0.55, 0.3)
    z = 0.15 + h
    for yy, o in ((y0, -1), (y1, 1)):
        for s in (-1, 1):
            win(m, "x", yy, o, x + s * 3.55 - 2.3, x + s * 3.55 + 2.3, 1.4, 1.9, 2, 1.6, bars=3 * 16 + 3, trim="renderw")
    for xx, s in ((x0, -1), (x1, 1)):
        win(m, "y", xx, s, y0 + 0.5, y1 - 0.5, 1.4, 1.9, 2, 1.6, bars=3 * 16 + 3, trim="renderw")
    win(m, "x", y1, 1, x - 0.8, x + 0.8, 1.4, 1.9, 1, 1.0, trim="renderw")
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * (w / 2 - 0.12), y + b * (d / 2 - 0.12), CUT, 0.4, 0.4, z - CUT, "renderw")
    m.box(x, y, z - 0.25, w + 0.3, d + 0.3, 0.14, "renderw", bottom=True, step=6)
    hipped(m, x, y, z, w, d, 2.2, "tile", 0.42)
    o = m.push(x, y0 + 0.6, 0)   # dormer over the door
    m.box(0, 0, z, 2.6, 1.8, 0.9, "renderg")
    m.pane("x", -0.9, -1, 0, z + 0.2, 1.2, 0.6, 0.03, 3 * 16 + 1)
    pitch(m, 0, 0.5, z + 0.9, 2.6, 2.9, 0.75, "tile", "renderg", 0.18, along="y")
    m.pop(o)
    gates(m, "x", y0, x, 2.1, 2.35, "plankr", lamp=False)
    m.lamp("x", y0, -1, x, 2.95)
    flue(m, x + 3.4, y + 1.4, z + 0.8, z + 3.0, 0.6)
    m.part("inside")
    mill(m, x - 4.4, y + 0.4)
    mill(m, x - 2.6, y + 0.4, 0, "machineb")
    lathe(m, x + 3.6, y + 0.4, 0, 2.6, 0.06)
    wbench(m, x - 3.2, y1 - 0.85, 0, 4.6, "parts", 2)
    wbench(m, x + 2.0, y1 - 0.85, 0, 3.6, "parts", 2)
    drill(m, x + 4.8, y1 - 0.9)
    grinder(m, x - 4.9, y0 + 1.2, 180)
    m.box(x + 4.0, y0 + 1.5, 0.15, 1.5, 1.0, 0.75, "framed").box(x + 4.0, y0 + 1.5, 0.9, 1.6, 1.1, 0.14, "steell").note("work", x + 4.0, y0 + 2.5, 0, 180)   # marking plate
    m.box(x + 5.5, y - 1.0, 0.15, 0.45, 1.6, 1.7, "maching").box(x - 3.2, y0 + 0.55, 0.15, 1.8, 0.45, 1.2, "wood")
    walk(m, x, y0 + 1.1, x, y + 2.0)
    m.part("body")
    bars(m, 6.15, 0.8, 4.0, 5, 0.8, 90)
    crates(m, -3.0, 4.35, n=2, high=1, l=1.1, w=0.7, h=0.55)
    firewood(m, 2.6, 4.45, 2.6, 1.1, 180)
    barrel(m, 6.2, -2.6, c="maching")
    weeds(m, (6.3, 4.2, 0.4), (-5.6, 4.4, 0.35))
    return m


@one
def boiler_hut():
    """Small boiler house: a coal heap, a man with a shovel and a thin steel stack on guy wires."""
    m = Model("boiler_hut")
    x, y, w, d, h = -2.5, -0.9, 7.2, 7.4, 3.4
    base(m, 13, 10, "slabd", (x, y, w, d, "conc"))
    house(m, 0.05, y, 12.3, d)   # with the stack and the coal heap
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "brickd", [("s", x - 1.2, 2.4)], "concd", 0.4, 0.3)
    z = 0.15 + h
    mono(m, x, y, z, w, d, 1.3, "tar", "brickd", 0.35, mend=3, cols="tin tinr asbd")
    gates(m, "x", y0, x - 1.2, 2.3, 2.5, "warn", lamp=False)
    m.lamp("x", y0, -1, x - 1.2, 3.1)
    win(m, "x", y0, -1, x + 0.7, x + 3.0, 1.5, 1.4, 1, 1.5, "framed")
    for xx, s in ((x0, -1), (x1, 1)):
        win(m, "y", xx, s, y0 + 0.6, y1 - 0.6, 1.5, 1.4, 2, 1.6, "framed")
    win(m, "x", y1, 1, x0 + 0.5, x1 - 0.5, 2.0, 1.6, 2, 2.0, "framed")
    vent(m, x - 1.6, y + 1.0, z + 0.9, 0.22, 0.7)
    m.part("body")
    sx, sy, top = 2.35, 2.3, 15.5
    m.box(sx, sy, 0.1, 1.3, 1.3, 1.0, "brickd").cyl(sx, sy, 1.1, 0.42, 0.5, "rust", 0.3, seg=14)
    for k in range(4):
        m.cyl(sx, sy, 1.6 + k * (top - 1.6) / 4, 0.3, (top - 1.6) / 4, ("rust", "steel", "steel", "rust")[k], 0.3, seg=12).cyl(sx, sy, 1.6 + (k + 1) * (top - 1.6) / 4 - 0.05, 0.35, 0.1, "steel", seg=12)
    m.note("smoke", sx, sy, top + 0.3, r=1.0).cyl(sx, sy, top, 0.27, 0.04, "black", seg=10)
    for ax, ay in ((5.8, 3.2), (-6.0, 3.2), (5.8, -4.4)):
        m.tube((sx, sy, 11.2), (ax, ay, 0.2), 0.018, "steel", seg=3, caps=False).box(ax, ay, 0.1, 0.35, 0.35, 0.35, "concd")
    m.tube((x1 - 0.2, sy, 2.4), (sx, sy, 2.4), 0.3, "rust", seg=10).tube((x1 - 0.05, sy, 2.4), (x1 + 0.05, sy, 2.4), 0.42, "steel", seg=10)
    coal_heap(m, 4.2, -0.9, 3.6, 3.6, 1.5)
    for p in ((4.2, 1.0, 4.0, 0.15), (6.15, -0.8, 0.15, 3.6)):
        m.box(p[0], p[1], 0.15, p[2], p[3], 1.3, "plankd")
    # hot water: lagged pipes leave at the side
    for k in (0, 0.55):
        m.pipe([(x0, y - 1.6 + k, 0.8), (-6.28 + 0.0, y - 1.6 + k, 0.8)], 0.17, "galv", 8)
    barrels(m, -5.6, 3.9, 3, 1, c="rust")
    m.box(-1.6, 3.9, 0.15, 1.8, 1.2, 0.7, "rust").box(-1.6, 3.9, 0.76, 1.6, 1.0, 0.1, "dirt")
    m.part("inside")
    bx, by = x + 1.4, y + 0.9
    m.box(bx, by, 0.15, 2.2, 3.8, 0.5, "brick").tube((bx, by - 1.8, 1.55), (bx, by + 1.8, 1.55), 0.95, "grey", seg=18).box(bx, by - 1.86, 0.6, 1.5, 0.12, 1.7, "framed")
    m.box(bx, by - 1.95, 0.95, 0.5, 0.06, 0.4, "orange", "hot").box(bx - 0.42, by - 2.0, 0.9, 0.34, 0.06, 0.5, "rust").cyl(bx, by + 0.4, 2.4, 0.3, 0.7, "steel", seg=10)
    m.pipe([(bx - 0.6, by - 0.6, 2.3), (bx - 0.6, by - 0.6, 2.9), (x0 + 0.4, by - 0.6, 2.9), (x0 + 0.4, by - 0.6, 0.8)], 0.1, "maching", 6)
    m.note("work", bx, by - 2.9, 0, 0)
    m.box(x - 2.6, y + 1.8, 0.15, 0.9, 0.7, 0.4, "concd").tube((x - 3.0, y + 1.8, 0.85), (x - 2.2, y + 1.8, 0.85), 0.26, "machineb", seg=10)
    m.hull([(bx - 1.7 + a, by - 2.0 + b, zz) for a, b, zz in ((-0.6, -0.5, 0.15), (0.6, -0.5, 0.15), (0.6, 0.5, 0.15), (-0.6, 0.5, 0.15), (0, 0, 0.7), (0.2, 0.2, 0.65))], "coal", bev=0)
    m.part("body")
    weeds(m, (-5.9, 2.6, 0.35))
    return m


@one
def transformer_kiosk():
    """Transformer tower of white brick where the overhead line comes down."""
    m = Model("transformer_kiosk")
    base(m, 6, 6, "slabd")
    x, y, w, d, h = -0.2, -0.75, 3.7, 3.7, 7.6
    house(m, x, y, w, d)
    y0, y1, x0, x1 = y - d / 2, y + d / 2, x - w / 2, x + w / 2
    m.box(x, y, 0.15, w, d, h, "brickw", step=3).box(x, y, 0.15, w + 0.14, d + 0.14, 0.5, "concd")
    z = 0.15 + h
    for zz in (4.6, z - 0.4):
        m.box(x, y, zz, w + 0.24, d + 0.24, 0.2, "brick", bottom=True)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * (w / 2 - 0.2), y + b * (d / 2 - 0.2), 0.6, 0.5, 0.5, z - 0.9, "brickw")
    pitch(m, x, y, z, w, d, 1.15, "roofr", "brickw", 0.28, mend=1, cols="tin")
    for s in (-1, 1):   # steel doors with louvres
        a = x + s * 0.62
        m.wbox("x", y0, -1, a, 0.02, 0.35, 1.14, 0.07, 2.3, "gate")
        for zz in (0.55, 1.85):
            m.wbox("x", y0, -1, a, 0.09, zz, 0.8, 0.03, 0.6, "grille")
        m.wbox("x", y0, -1, a, 0.1, 1.3, 0.3, 0.02, 0.3, "yellow")
    m.wbox("x", y0, -1, x, -0.02, 2.65, 2.7, 0.14, 0.14, "framed").wbox("x", y0, -1, x, 0, 0.1, 2.8, 0.5, 0.22, "concl")
    text(m, "ТП-14", "x", y0 - 0.06, -1, x, 3.35, 0.4, "framed")
    door(m, "y", x1, 1, y - 0.5, 0.9, 2.05, "maching", z=0.3)
    m.wbox("y", x1, 1, y + 1.0, 0, 1.2, 0.5, 0.2, 0.9, "grey")
    for axis, fixed, out, c in (("y", x1, 1, y), ("y", x0, -1, y), ("x", y1, 1, x)):
        m.wbox(axis, fixed, out, c, 0, 3.2, 1.0, 0.05, 0.7, "framed").wbox(axis, fixed, out, c, 0.05, 3.25, 0.9, 0.03, 0.6, "grille")
    m.wbox("x", y0, -1, x, 0, 5.9, 0.9, 0.05, 0.6, "framed").wbox("x", y0, -1, x, 0.05, 5.95, 0.8, 0.03, 0.5, "grille")
    # high line on the right, low lines on the left and at the back
    for axis, fixed, out, c, zz, n, r in (("y", x1, 1, y, 6.3, 3, 1.0), ("y", x0, -1, y, 5.5, 4, 0.7), ("x", y1, 1, x, 5.5, 4, 0.7)):
        f = m._on_wall(axis, fixed, out)
        m.wbox(axis, fixed, out, c, 0.55, zz, 3.0, 0.08, 0.1, "steel")
        for a in (-1.1, 1.1):
            m.wbox(axis, fixed, out, c + a, 0, zz, 0.08, 0.6, 0.08, "steel")
            m.tube(f(c + a, 0.0, zz - 0.6), f(c + a, 0.55, zz), 0.03, "steel", seg=4)
        for i in range(n):
            a = c + (i - (n - 1) / 2) * 2.5 / (n - 1)
            p = f(a, 0.59, zz + 0.1)
            for k in range(3 if r == 1.0 else 1):
                m.cyl(p[0], p[1], p[2] + k * 0.13, 0.1 * r, 0.12, "renderw" if r < 1 else "brickl", 0.05, seg=8, layer="plain")
            g = f(a, 0.0, zz - 0.35)
            m.tube((p[0], p[1], p[2] + 0.2), g, 0.014, "black", seg=3, caps=False)
            m.tube(f(a, -0.02, zz - 0.35), f(a, 0.12, zz - 0.35), 0.07, "renderw", seg=6)
    for s in (-0.45, 0.45):   # cable drum
        m.tube((2.2 + s - 0.04, 1.95, 0.85), (2.2 + s + 0.04, 1.95, 0.85), 0.7, "wood", seg=14)
    m.tube((1.8, 1.95, 0.85), (2.6, 1.95, 0.85), 0.45, "black", seg=12)
    weeds(m, (-2.4, 2.3, 0.4), (0.3, 2.4, 0.3))
    return m


@one
def diesel_station():
    """Three diesel sets in a hall of concrete panels, each with its silencer on the roof and its radiator at the side."""
    m = Model("diesel_station")
    x, y, w, d, h = -1.9, -0.9, 13.2, 9.2, 4.6
    base(m, 20, 12, "slab", (x, y, w, d, "conc"))
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    hut(m, x, y, w, d, h, "panell", [("s", x - 1.4, 3.0)], "concd", 0.5, 0.3)
    z = 0.15 + h
    for yy, o, a0, a1, n in ((y0, -1, x0 + 0.4, x - 3.3, 1), (y0, -1, x + 0.5, x1 - 0.4, 3), (y1, 1, x0 + 0.5, x1 - 0.4, 6)):
        win(m, "x", yy, o, a0, a1, 2.6, 1.4, n, 1.75, "framed", bars=3 * 16 + 2)
    win(m, "y", x0, -1, y0 + 0.5, y1 - 0.5, 2.6, 1.4, 4, 1.75, "framed", bars=3 * 16 + 2)
    win(m, "y", x1, 1, y0 + 0.5, y1 - 0.5, 3.6, 0.8, 4, 1.75, "framed")
    for a in (x - 6.3, x - 3.3, x + 0.5, x + 2.4, x + 4.3, x + 6.3):
        m.wbox("x", y0, -1, a, 0, 2.4, 0.24, 0.14, z - 2.4, "concl")
    gates(m, "x", y0, x - 1.4, 2.9, 3.2, "signal", lamp=False)
    m.lamp("x", y0, -1, x - 1.4, 3.85)
    text(m, "ДИЗЕЛЬНАЯ", "x", y0 - 0.02, -1, x + 3.4, 1.75, 0.42, "framed")
    slab_roof(m, x, y, z, w + 0.5, d + 0.5, "felt", "concl", 0.35)
    zr = z + 0.38
    for i in range(3):
        a = x - 3.4 + i * 3.9
        m.tube((a, y + 2.6, z), (a, y + 2.6, zr + 0.9), 0.17, "rust", seg=10).tube((a, y + 2.5, zr + 0.9), (a, y + 2.2, zr + 0.9), 0.17, "rust", seg=10)
        m.tube((a, y + 2.2, zr + 0.9), (a, y - 0.4, zr + 0.9), 0.42, ("rust", "steel", "rust")[i], seg=14).tube((a, y - 0.4, zr + 0.9), (a, y - 0.9, zr + 0.9), 0.17, "rust", seg=10)
        m.tube((a, y - 0.9, zr + 0.8), (a, y - 0.9, zr + 4.2), 0.19, "rust", seg=10).tube((a, y - 0.9, zr + 4.2), (a, y - 1.2, zr + 4.5), 0.19, "rust", seg=10)
        for b in (1.6, 0.2):
            m.box(a, y + b, zr, 0.7, 0.14, 0.5, "steel")
        m.note("smoke", a, y - 1.2, zr + 4.6, r=0.9)
    m.part("inside")
    for i in range(3):
        a = x - 3.4 + i * 3.9
        m.box(a, y + 0.3, 0.15, 1.7, 5.4, 0.12, "concd")
        genset(m, a, y + 0.3, 90, 1.35, ("maching", "maching", "machineb")[i], False)
        m.tube((a - 0.6, y + 1.2, 1.75), (a, y + 2.6, 4.4), 0.12, "rust", seg=8).note("work", a + 1.35, y + 0.2, 0, 90)
    for i in range(4):
        m.box(x1 - 4.6 + i * 1.1, y0 + 0.75, 0.15, 1.05, 0.6, 1.95, "grey").box(x1 - 4.6 + i * 1.1, y0 + 1.06, 1.1, 0.7, 0.02, 0.5, "frame")
    m.note("work", x1 - 3.0, y0 + 1.9, 0, 180)
    walk(m, x - 4.6, y0 + 1.6, x + 4.6, y0 + 2.4)
    m.part("body")
    # radiators with fans
    for i in range(3):
        b = y0 + 1.7 + i * 2.7
        m.box(6.3, b, 0.15, 2.3, 2.2, 0.3, "concd").box(6.3, b, 0.45, 2.1, 2.0, 1.9, "grille").box(6.3, b, 2.35, 2.2, 2.1, 0.14, "maching", bottom=True).cyl(6.3, b, 2.49, 0.85, 0.35, "maching", seg=16).cyl(6.3, b, 2.8, 0.76, 0.05, "black", seg=14)
        for a in (-1, 1):
            for e in (-1, 1):
                m.box(6.3 + a * 1.05, b + e * 1.0, 0.45, 0.12, 0.12, 1.95, "maching")
        for e in (-0.5, 0.5):
            m.pipe([(5.25, b + e, 0.9 + (e > 0) * 0.9), (x1, b + e, 0.9 + (e > 0) * 0.9)], 0.1, ("maching", "warn")[e > 0], 7)
    # fuel tanks behind the hall
    for i, a in enumerate((-5.6, -0.6)):
        m.tube((a - 2.1, 4.75, 1.15), (a + 2.1, 4.75, 1.15), 0.72, ("cream", "maching")[i], seg=18).cyl(a, 4.75, 1.85, 0.2, 0.18, "steel", seg=8)
        for e in (-1.3, 1.3):
            m.box(a + e, 4.75, 0.1, 0.3, 1.3, 0.5, "concd")
    text(m, "ДТ", "x", 4.75 + 0.73, 1, -5.6, 1.0, 0.4, "framed")
    barrels(m, 3.6, 4.6, 3, 1)
    weeds(m, (9.2, 5.0, 0.4), (7.2, 4.9, 0.45))
    return m


# ================================================================ the medium ones ==
def rounds(m, x, y, n=3, z=0.15, rz=0, r=0.09, h=0.5):
    """Shell bodies standing on a pallet."""
    o = m.push(x, y, z, rz)
    m.box(0, 0, 0, 1.2, 0.95, 0.12, "wood")
    for i in range(n + 1):
        for j in range(n):
            m.cyl(-0.42 + i * 0.84 / n, -0.32 + j * 0.64 / max(1, n - 1), 0.12, r, h * 0.65, "steell", seg=7).cyl(-0.42 + i * 0.84 / n, -0.32 + j * 0.64 / max(1, n - 1), 0.12 + h * 0.65, r, h * 0.35, "steell", r * 0.35, seg=7)
    return m.pop(o)


@one
def rifle_works():
    """Two brick halls side by side with round windows in their gables, the office at the end."""
    m = Model("rifle_works")
    X, Y, W, D, H = 5.0, -0.6, 24.6, 18.0, 4.9
    base(m, 36, 20, "slab", (X, Y, W, D, "conc"))
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    c = (X - W / 4, X + W / 4)
    hut(m, X, Y, W, D, H, "brick", [("s", c[0], 3.6), ("s", c[1], 3.6)], "concd", 0.6, 0.35)
    z = 0.15 + H
    for i, a in enumerate(c):
        pitch(m, a, Y, z, W / 2, D, 3.1, "asbd" if i else "asb", "brick", 0.35, along="y", mend=4, cols="tinr tar asb asbd")
        gates(m, "x", y0, a, 3.5, 3.6, ("plankg", "signal")[i], lamp=False)
        m.lamp("x", y0, -1, a - 2.3, 3.7)
        text(m, ("ЦЕХ 1", "ЦЕХ 2")[i], "x", y0 - 0.02, -1, a, 4.35, 0.4)
        for yy, o in ((y0, -1), (y1, 1)):
            m.tube((a, yy, z + 1.25), (a, yy + o * 0.08, z + 1.25), 0.95, "concl", seg=20).tube((a, yy, z + 1.25), (a, yy + o * 0.1, z + 1.25), 0.78, "framed", seg=20)
            m.pane("x", yy, o, a, z + 0.72, 1.06, 1.06, 0.11, 3 * 16 + 3)
            m.wbox("x", yy, o, a, 0, z - 0.14, W / 2 - 0.3, 0.12, 0.2, "brickd")
            for s in (-1, 1):
                arches(m, "x", yy, o, a + s * 4.0 - 1.9, a + s * 4.0 + 1.9, 1.5, 2.6, 2, 1.25, "brick", "brickd", "concl")
        for k in (-4.5, 2.5):
            vent(m, a, Y + k, z + 2.9, 0.28, 0.9)
        for k in (-1.0, 6.0):   # roof lights
            q = [(a + 3.6, Y + k - 1.0, z + 3.1 * (1 - 3.6 * 4 / W) + 0.06), (a + 3.6, Y + k + 1.0, z + 3.1 * (1 - 3.6 * 4 / W) + 0.06), (a + 1.6, Y + k + 1.0, z + 3.1 * (1 - 1.6 * 4 / W) + 0.06), (a + 1.6, Y + k - 1.0, z + 3.1 * (1 - 1.6 * 4 / W) + 0.06)]
            m.quad(*q, "blue", "glass", panes=3 * 16 + 3)
    m.box(X, Y, z - 0.02, 0.7, D + 0.5, 0.14, "galv", bottom=True, step=6)
    arches(m, "x", y1, 1, c[0] - 1.6, c[0] + 1.6, 1.5, 2.6, 2, 1.25, "brick", "brickd", "concl")
    arches(m, "x", y1, 1, c[1] - 1.6, c[1] + 1.6, 1.5, 2.6, 2, 1.25, "brick", "brickd", "concl")
    arches(m, "y", x1, 1, y0 + 0.5, y1 - 0.5, 1.5, 2.6, 7, 1.4, "brick", "brickd", "concl")
    arches(m, "y", x0, -1, y0 + 9.6, y1 - 0.4, 1.5, 2.6, 3, 1.4, "brick", "brickd", "concl")
    m.part("inside")
    for k in range(4):
        m.box(X, y0 + 2.4 + k * 4.4, 0.15, 0.25, 0.25, H, "steel")
    for k in range(3):   # barrels and receivers are machined on the left
        b = Y - 4.6 + k * 4.2
        lathe(m, c[0] - 3.6, b, 0, 3.0, 0.05)
        mill(m, c[0] + 2.4, b, 0, ("maching", "machineb")[k % 2])
        mill(m, c[0] + 4.6, b, 0, "maching")
    drill(m, c[0] - 4.8, y1 - 1.0)
    grinder(m, c[0] - 3.4, y1 - 1.0)
    rack(m, c[0] + 2.4, y1 - 0.95, 5.2, 2, 1.0, 0.9, 0, "steel maching wood rust", 0.9)
    for k in range(3):   # and put together on the right
        b = Y - 4.4 + k * 4.0
        wbench(m, c[1] - 3.5, b, 0, 4.0, "gun", 2)
        wbench(m, c[1] + 3.3, b, 0, 4.0, "gun", 2)
    for s in (-1, 1):
        gunrack(m, c[1] + s * 3.6, y1 - 0.8, 12)
        gunrack(m, c[1] + s * 3.6, y0 + 0.85, 12, 180)
    crates(m, c[1], y1 - 1.2, n=2, high=3, c="olive", l=1.3, w=0.55, h=0.36)
    for a in c:
        walk(m, a, y0 + 1.6, a, y1 - 2.6)
    m.part("body")
    # office of two floors
    bx, bw, bd, bh = -12.5, 10.2, 9.6, 6.6
    by = y0 + bd / 2
    m.box(bx, by, 0.15, bw, bd, bh, "rendery", step=4).box(bx, by, 0.15, bw + 0.14, bd + 0.14, 0.6, "concd", step=5).box(bx, by, 3.4, bw + 0.14, bd + 0.14, 0.16, "renderw", bottom=True).box(bx, by, 0.15 + bh - 0.2, bw + 0.3, bd + 0.3, 0.2, "renderw", bottom=True)
    hipped(m, bx, by, 0.15 + bh, bw, bd, 2.1, "tile", 0.4)
    for k in range(2):
        zz = 1.35 + k * 3.25
        win(m, "x", by - bd / 2, -1, bx - 4.9, bx + 4.9, zz, 1.6, 5, 1.1, skip=(2,) if k == 0 else (), trim="renderw")
        win(m, "x", by + bd / 2, 1, bx - 4.9, bx + 4.9, zz, 1.6, 5, 1.1, trim="renderw")
        win(m, "y", bx - bw / 2, -1, by - 4.6, by + 4.6, zz, 1.6, 4, 1.1, trim="renderw")
    entrance(m, "x", by - bd / 2, -1, bx, 1.4, 2.1, 0.2, "plankr")
    flue(m, bx - 2.4, by + 1.5, 7.6, 9.8, 0.7)
    # yard behind the office
    bars(m, -14.2, 2.2, 6.2, 8, 1.3)
    bars(m, -14.2, 4.0, 6.2, 8, 1.3, c="rust rust steel")
    crates(m, -15.4, 6.0, n=3, high=2, c="wood", l=1.3, w=0.9, h=0.6)
    pallets(m, -11.6, 6.1, 6)
    pallets(m, -10.2, 6.0, 3)
    barrels(m, -16.8, 8.0, 5, 2, 2, miss=((2, 1),))
    firewood(m, -10.4, 8.6, 4.0, 1.4, 180)
    weeds(m, (-17.0, 3.2, 0.5), (-12.8, 9.2, 0.45), (17.4, 8.9, 0.35))
    return m


@one
def machine_hall():
    """Sawtooth roof over lathes and milling machines, concrete panels below."""
    m = Model("machine_hall")
    X, Y, W, D, H = -0.9, -1.2, 33.4, 16.8, 5.0
    base(m, 36, 20, "slab", (X, Y, W, D, "conc"))
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    gx = (X + W / 12, X - W / 12 * 5)
    hut(m, X, Y, W, D, H, "brickg", [("s", gx[0], 3.8), ("s", gx[1], 3.8)], "concd", 0.6, 0.3)
    z = 0.15 + H
    o = m.push(X, Y, 0, 180)
    m.sawtooth(0, 0, z, W, D, 2.7, 6, "felt", "brickg")
    m.pop(o)
    pilasters(m, "x", y0, -1, x0 + 0.3, x1 - 0.3, 6, CUT, H - 1.5, "brick", w=0.5, d=0.16)
    pilasters(m, "x", y1, 1, x0 + 0.3, x1 - 0.3, 6, CUT, H - 1.5, "brick", w=0.5, d=0.16)
    st = (W - 0.6) / 6
    for i in range(6):
        a = x0 + 0.3 + st * (i + 0.5)
        if i not in (3, 0):
            win(m, "x", y0, -1, a - 2.4, a + 2.4, 1.5, 2.6, 2, 2.05, "framed", bars=3 * 16 + 4)
        win(m, "x", y1, 1, a - 2.4, a + 2.4, 1.5, 2.6, 2, 2.05, "framed", bars=3 * 16 + 4)
    gx = (x0 + 0.3 + st * 3.5, x0 + 0.3 + st * 0.5)
    for i, a in enumerate(gx):
        gates(m, "x", y0, a, 3.7, 3.7, ("maching", "warn")[i], lamp=False)
        m.lamp("x", y0, -1, a, 4.4)
    for xx, s in ((x0, -1), (x1, 1)):
        win(m, "y", xx, s, y0 + 0.5, y1 - 0.5, 1.5, 2.6, 6, 2.1, "framed", bars=3 * 16 + 4)
    text(m, "МЕХАНИЧЕСКИЙ ЦЕХ", "x", y0 - 0.02, -1, x0 + 0.3 + st * 5, 4.5, 0.42, "framed")
    m.part("inside")
    for i in range(1, 6):
        for b in (Y - 4.0, Y + 4.0):
            m.box(X - W / 2 + i * W / 6, b, 0.15, 0.24, 0.24, H, "steel")
    for i in range(5):
        a = X - 13.0 + i * 5.6
        lathe(m, a, Y + 1.6, 0, 3.4, 0.06 + 0.03 * i)
        if i not in (1,):
            (lathe(m, a, Y - 2.4, 0, 3.0, 0.1) if i % 2 == 0 else mill(m, a, Y - 2.4))
        mill(m, a - 0.9, Y + 5.2, 0, ("maching", "machineb")[i % 2])
        (drill if i % 2 else mill)(m, a + 1.2, Y + 5.2)
    wbench(m, X + 15.0, Y + 3.0, -90, 5.0, "parts", 2)
    wbench(m, X - 7.0, y1 - 0.8, 0, 5.0, "parts", 2)
    wbench(m, X + 1.0, y1 - 0.8, 0, 5.0, "parts", 2)
    rack(m, X + 8.6, y1 - 0.85, 5.4, 2, 1.1, 0.9, 0, "steel rust maching steell", 0.9)
    rack(m, X - 5.6, y0 + 1.0, 8.0, 2, 1.1, 0.9, 180, "steel rust steell wood", 0.9)
    walk(m, X - 14.5, Y - 0.6, X + 13.0, Y - 0.6)
    walk(m, gx[0], y0 + 1.6, gx[0], Y + 3.2)
    m.part("body")
    # compressor lean-to, bars and chips behind
    lx, ly = -12.6, 8.4
    m.box(lx, ly, 0.15, 5.6, 2.3, 2.5, "brick")
    mono(m, lx, ly, 2.65, 5.6, 2.3, 0.6, "asbd", "brick", 0.2, hi="s", mend=1)
    door(m, "x", ly + 1.15, 1, lx - 1.6, 0.95, 2.0, "plankg")
    win(m, "x", ly + 1.15, 1, lx - 0.4, lx + 2.4, 1.3, 0.9, 1, 1.6, "framed")
    m.cyl(-8.6, 8.4, 0.15, 0.7, 2.7, "maching", seg=16).ball(-8.6, 8.4, 2.85, 0.7, "maching", 16, 6, 0.4, half=True).pipe([(-9.2, 8.4, 2.2), (-9.8, 8.4, 2.2)], 0.07, "steel", 6)
    bars(m, -2.6, 8.4, 8.0, 10, 1.6)
    for i in range(2):
        m.box(4.2 + i * 2.4, 8.4, 0.15, 2.0, 1.6, 0.9, ("rust", "warn")[i]).box(4.2 + i * 2.4, 8.4, 1.0, 1.8, 1.4, 0.12, "steell")
    pallets(m, 9.2, 8.3, 6)
    crates(m, 12.0, 8.4, n=3, high=2, l=1.2, w=0.9, h=0.6)
    barrels(m, 14.6, 8.2, 4, 2, 2)
    weeds(m, (17.2, 7.8, 0.5), (17.3, -2.0, 0.35))
    return m


@one
def shell_shop():
    """Three thin vaults over the presses, the filling house stands apart behind an earth bank."""
    m = Model("shell_shop")
    X, Y, W, D, H = -4.4, -0.8, 24.6, 17.4, 4.6
    base(m, 34, 20, "slabd", (X, Y, W, D, "conc"))
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    st = W / 3
    cx = [x0 + st * (i + 0.5) for i in range(3)]
    hut(m, X, Y, W, D, H, "brickw", [("s", cx[1], 3.8), ("s", cx[2], 3.8)], "concd", 0.6, 0.3)
    z = 0.15 + H
    shells(m, x0, x1, y0, y1, z, 3, 2.3, "concl", lights=False)
    for yy, o in ((y0, -1), (y1, 1)):
        for i in range(4):
            m.wbox("x", yy, o, x0 + i * st + (0.25 if i == 0 else -0.25 if i == 3 else 0), 0, CUT, 0.5, 0.2, z - CUT, "concl")
        m.wbox("x", yy, o, X, 0, z - 0.3, W + 0.1, 0.24, 0.3, "concl")
    for i in range(3):
        if i == 0:
            win(m, "x", y0, -1, cx[i] - 3.5, cx[i] + 3.5, 1.5, 2.2, 3, 1.9, "framed", bars=3 * 16 + 4)
        else:
            gates(m, "x", y0, cx[i], 3.7, 3.6, "warn" if i == 2 else "maching", lamp=False)
            m.lamp("x", y0, -1, cx[i] - 2.5, 3.7)
        win(m, "x", y1, 1, cx[i] - 3.5, cx[i] + 3.5, 1.5, 2.2, 3, 1.9, "framed", bars=3 * 16 + 4)
        vent(m, cx[i], Y - 3, z + 2.2, 0.3, 0.9)
        vent(m, cx[i], Y + 4, z + 2.2, 0.3, 0.9)
    for xx, s in ((x0, -1), (x1, 1)):
        win(m, "y", xx, s, y0 + 0.5, y1 - 0.5, 1.9, 1.8, 6, 2.0, "framed", bars=3 * 16 + 4)
    text(m, "ЦЕХ 3", "x", y0 - 0.02, -1, cx[0], 4.0, 0.36, "framed")
    m.part("inside")
    for i in (1, 2):
        for k in range(3):
            m.box(x0 + i * st, y0 + 3.4 + k * 5.2, 0.15, 0.3, 0.3, H, "conc")
    press(m, "a", cx[0] - 1.6, Y + 5.0, 0, 0.8, "maching")
    press(m, "b", cx[0] + 1.6, Y + 5.0, 0, 0.8, "machineb")
    for k in range(2):
        lathe(m, cx[1] - 2.4, Y - 2.4 + k * 4.0, 0, 3.2, 0.1)
        lathe(m, cx[1] + 2.4, Y - 2.4 + k * 4.0, 0, 3.2, 0.1)
    handpress(m, cx[0] - 2.4, Y - 0.6, 0, "maching", 1.2)
    handpress(m, cx[0] + 2.4, Y - 0.6, 0, "machineb", 1.2)
    wbench(m, cx[1], y1 - 0.85, 0, 6.0, "parts", 3)
    wbench(m, cx[2] - 2.0, Y + 1.4, 0, 3.4, "parts", 2)
    wbench(m, cx[2] + 2.0, Y + 1.4, 0, 3.4, "parts", 2)
    for i in range(3):
        rounds(m, cx[2] - 2.6 + i * 2.6, y1 - 1.1)
        rounds(m, cx[0] - 2.4 + i * 2.4, y0 + 1.2)
    crates(m, cx[2] + 2.4, Y - 4.4, n=2, high=3, c="olive", l=1.3, w=0.7, h=0.45)
    rounds(m, cx[0] - 3.0, Y - 3.6)
    for i in (1, 2):
        walk(m, cx[i], y0 + 1.6, cx[i], Y + 4.6)
    # filling house
    m.part("body")
    fx, fy, fw, fd, fh = 11.1, -3.6, 4.6, 8.8, 2.9
    hut(m, fx, fy, fw, fd, fh, "conc", [("s", fx, 2.0)], "concd", 0.3, 0.4)
    slab_roof(m, fx, fy, 0.15 + fh, fw + 0.3, fd + 0.3, "tar", "concd", 0.25)
    gates(m, "x", fy - fd / 2, fx, 1.9, 2.3, "warn", lamp=False)
    m.lamp("x", fy - fd / 2, -1, fx + 1.5, 2.6)
    win(m, "y", fx + fw / 2, 1, fy - 4.0, fy + 4.0, 2.2, 0.5, 3, 1.4, "framed")
    for k in (-2.5, 2.0):
        vent(m, fx, fy + k, 3.3, 0.22, 0.6)
    m.part("inside")
    wbench(m, fx, fy + 3.2, 0, 3.6, "brass", 2)
    wbench(m, fx, fy + 0.6, 0, 3.6, "brass", 2)
    rounds(m, fx - 1.2, fy - 2.6)
    m.part("body")
    m.box((x1 + fx - fw / 2) / 2, fy + 1.4, 0.15, fx - fw / 2 - x1 + 0.1, 1.6, 2.3, "concd")
    bank(m, 13.8, -8.9, 16.9, 4.7, 2.0)
    bank(m, 8.5, 1.5, 16.9, 4.7, 2.0)
    for a, b in ((15.3, -5.0), (15.2, -1.2), (12.5, 3.1), (15.4, 2.8)):
        m.note("plant", a, b, 1.8, id=m.rnd.choice(("bush", "scrub")), s=round(m.rnd.uniform(0.45, 0.7), 2))
    for a in (9.4, 16.3):
        m.cyl(a, 5.4, 0.1, 0.1, 6.0, "steell", 0.07, seg=6).cyl(a, 5.4, 6.1, 0.05, 5.0, "steell", 0.015, seg=5)
    for i in range(4):
        rounds(m, 9.4 + i * 1.5, 7.2, 2, r=0.11, h=0.55)
    crates(m, 15.4, 7.4, n=2, high=2, c="olive", l=1.2, w=0.8, h=0.5)
    barrels(m, 9.3, 8.5, 4, 1)
    pallets(m, 13.2, 8.6, 5)
    weeds(m, (16.4, 9.0, 0.5), (-16.6, 8.9, 0.4))
    return m


@one
def small_foundry():
    """High casting bay between low aisles, a cupola furnace with its charging hoist at the side."""
    m = Model("small_foundry")
    X, Y, W, D, low, high = -2.8, -1.4, 28.0, 20.0, 4.6, 8.2
    base(m, 36, 24, "slabd", (X, Y, W, D, "trod"))
    house(m, -0.6, Y, 32.4, D)   # with the cupola
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    g = (X - 7.0, X + 7.0)
    hut(m, X, Y, W, D, low, "brickd", [("s", a, 4.0) for a in g], "concd", 0.6, 0.35)
    ya, yb = y0 + 4.6, y1 - 4.6
    nave(m, X, W, y0, y1, ya, yb, low, high, 2.3, "brickd", "roofr", "tar", 1.7, 4.6)
    lantern(m, X, Y, 0.15 + high + 1.6, W - 8, 2.6, 1.5)
    zn = 0.15 + high
    for xx, s in ((x0, -1), (x1, 1)):   # stepped head of the casting bay
        win(m, "y", xx, s, y0 + 0.6, y1 - 0.6, 1.6, 2.2, 6, 1.7, "framed", bars=3 * 16 + 4)
        win(m, "y", xx, s, ya + 1.0, yb - 1.0, 5.2, 2.2, 3, 1.9, "framed", bars=3 * 16 + 4)
        m.wbox("y", xx, s, Y, 0, zn - 0.2, yb - ya, 0.12, 0.2, "brick")
    for a in g:
        gates(m, "x", y0, a, 3.9, 3.6, "dark", lamp=False)
        m.lamp("x", y0, -1, a + 2.5, 3.7)
    for a0, a1, n in ((x0 + 0.4, g[0] - 2.2, 2), (g[0] + 2.4, g[1] - 2.4, 4), (g[1] + 2.2, x1 - 0.4, 2)):
        win(m, "x", y0, -1, a0, a1, 1.6, 2.2, n, 1.7, "framed", bars=3 * 16 + 4)
    win(m, "x", y1, 1, x0 + 0.6, x1 - 0.6, 1.6, 2.2, 11, 1.7, "framed", bars=3 * 16 + 4)
    text(m, "ЛИТЕЙНЫЙ ЦЕХ", "x", y0 - 0.02, -1, X, 4.1, 0.4, "concl")
    for k in (-10, 10):
        m.cyl(X + k, Y - 2.2, zn + 1.0, 0.4, 2.2, "rust", seg=12).cyl(X + k, Y - 2.2, zn + 3.2, 0.66, 0.36, "rust", 0.08, seg=12)
    frame(m, X, Y, W, yb - ya - 0.7, 7.6, 6.6)
    crane(m, "crane_a", X - 2, Y, yb - ya - 0.7, 7.6, load="ladle", tag="3 t", run=[round(X - 9), round(X + 7)])
    m.part("inside")
    furnace(m, X + 8.2, Y + 3.0, 0.75)
    for i in range(4):   # moulding boxes in rows on the sand floor
        for j in range(2):
            a, b = X - 11.6 + i * 2.7, Y - 1.6 + j * 2.4
            m.box(a, b, 0.15, 1.9, 1.3, 0.45, "rust").box(a, b, 0.6, 1.75, 1.15, 0.04, "dirt")
            if (i + j) % 3 == 0:
                m.box(a + 0.3, b, 0.64, 0.22, 0.22, 0.03, "orange", "hot")
    m.note("melt", X - 11.3, Y - 1.6, 0.7).note("melt", X - 8.6, Y + 0.8, 0.7)
    for a, b, r in ((X - 10.4, Y - 3.1, 0), (X - 5.2, Y - 3.0, 0), (X - 7.8, Y + 2.4, 180), (X - 1.4, Y - 1.4, -90)):
        m.note("work", a, b, 0, r)
    m.hull([(X - 12.6 + a, y1 - 1.6 + b, zz) for a, b, zz in ((-1.0, -1.0, 0.15), (1.8, -1.0, 0.15), (1.8, 1.0, 0.15), (-1.0, 1.0, 0.15), (0, 0.4, 1.1), (0.8, 0.6, 1.2))], "dirt", bev=0)
    for k in range(2):
        wbench(m, X - 5.4 + k * 5.2, y1 - 1.2, 0, 4.4, "parts", 2, False)
        wbench(m, X - 1.6 + k * 3.6, y0 + 1.2, 180, 3.2, "parts", 1, False)
    grinder(m, X + 3.0, Y - 2.6)
    grinder(m, X + 4.6, Y - 2.6)
    rack(m, X + 10.0, y1 - 1.0, 5.4, 2, 1.0, 0.9, 0, "rust steel rust", 0.9)
    for a in g:
        walk(m, a, y0 + 1.6, a, Y + 0.6 if a > X else Y - 3.6)
    m.part("body")
    # cupola: shaft on legs, charging platform with a skip on rails, spark catcher
    cx, cy = 13.2, 1.2
    for a in (-0.7, 0.7):
        for b in (-0.7, 0.7):
            m.box(cx + a, cy + b, 0.15, 0.2, 0.2, 1.5, "steel")
    m.cyl(cx, cy, 1.5, 1.05, 5.0, "rust", seg=18).cyl(cx, cy, 6.5, 0.95, 5.6, "rust", 0.85, seg=18).cyl(cx, cy, 12.1, 0.85, 1.0, "steel", 1.35, seg=18).cyl(cx, cy, 13.1, 1.35, 1.0, "steel", 0.7, seg=18).cyl(cx, cy, 14.06, 0.6, 0.06, "black", seg=12)
    for zz in (2.2, 3.1, 4.6, 8.4, 10.4):
        m.cyl(cx, cy, zz, 1.1, 0.12, "steel", seg=18)
    m.tube((cx, cy, 2.75), (cx, cy, 3.05), 1.3, "steel", seg=18).pipe([(cx + 1.2, cy, 2.9), (cx + 1.9, cy, 2.9), (cx + 1.9, cy + 2.6, 2.9), (cx + 1.9, cy + 2.6, 1.2)], 0.2, "steel", 8)
    m.box(cx + 1.9, cy + 2.9, 0.15, 1.2, 1.2, 1.1, "maching")
    m.note("smoke", cx, cy, 14.6, r=1.6)
    m.box(cx, cy, 6.3, 3.6, 3.4, 0.12, "steel", bottom=True).rail([(cx - 1.7, cy - 1.6, 6.42), (cx + 1.7, cy - 1.6, 6.42), (cx + 1.7, cy + 1.6, 6.42), (cx - 1.7, cy + 1.6, 6.42)], 1.0, "yellow", posts=True)
    for b in (-0.35, 0.35):
        m.tube((cx + b, cy - 6.4, 0.3), (cx + b, cy - 1.5, 7.4), 0.07, "steel", seg=4, smooth=False)
    m.hull([(cx + a, cy - 4.4 + b, zz) for a in (-0.42, 0.42) for b, zz in ((-0.3, 2.9), (0.6, 3.3), (-0.6, 3.6), (0.5, 4.1))], "rust", bev=0)
    m.ladder(cx + 1.75, cy + 0.9, 0.2, 7.4, 1, 0)
    for b in (-1.4, 1.4):
        m.box(cx + 1.6, cy + b, 0.15, 0.16, 0.16, 6.2, "steel")
    # coke, pig iron and scrap
    for a in (11.9, 14.5, 17.0):
        m.box(a, 7.6, 0.15, 0.2, 4.6, 1.6, "concd")
    m.box(14.45, 9.95, 0.15, 5.3, 0.2, 1.6, "concd")
    coal_heap(m, 13.2, 7.8, 2.3, 4.0, 1.3)
    bunting(m, 15.75, 8.0, 1.0, 26)
    for k in range(3):
        for i in range(5 - k):
            m.box(-12.8 + i * 0.7 + k * 0.35, 10.2, 0.15 + k * 0.28, 0.5, 2.0, 0.26, "rust")
    for i in range(3):
        m.box(-6.4 + i * 1.9, 10.2, 0.15, 1.6, 1.2, 0.5 + 0.45 * (i % 2), "rust")
    barrels(m, 1.4, 10.0, 4, 2, 1, c="rust")
    pallets(m, 6.0, 10.2, 5)
    weeds(m, (17.2, 11.0, 0.5), (-16.9, 10.6, 0.5), (9.0, 10.8, 0.4))
    return m


@one
def motor_workshop():
    """Iron hall on a brick foot for engines, the test room with its big silencers at the end."""
    m = Model("motor_workshop")
    X, Y, W, D, H = -3.4, -1.0, 26.4, 17.2, 5.0
    base(m, 34, 20, "slab", (X, Y, W, D, "conc"))
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    hut(m, X, Y, W, D, H, "ting", [("s", X, 4.2)], "brick", CUT - 0.1, 0.2, low="brick")
    z = 0.15 + H
    pitch(m, X, Y, z, W, D, 2.5, "roofl", "ting", 0.4, mend=5, cols="tind tinr tin")
    lantern(m, X, Y, z + 1.75, W - 8, 3.0, 1.5)
    for s in (-1, 1):
        ribbon(m, "x", y0, -1, X + s * 7.75 - 4.9, X + s * 7.75 + 4.9, 1.55, 2.3, 2.45)
    ribbon(m, "x", y1, 1, x0 + 0.6, x1 - 0.6, 1.55, 2.3, 2.5)
    ribbon(m, "y", x0, -1, y0 + 0.6, y1 - 0.6, 1.55, 2.3, 2.6)
    win(m, "y", x0, -1, Y - 2.6, Y + 2.6, z + 0.35, 0.9, 3, 1.4, "framed")
    win(m, "y", x1, 1, Y - 2.6, Y + 2.6, z + 0.35, 0.9, 3, 1.4, "framed")
    gates(m, "x", y0, X, 4.1, 4.1, "signal", lamp=False)
    m.lamp("x", y0, -1, X - 2.7, 4.3).lamp("x", y0, -1, X + 2.7, 4.3)
    text(m, "МОТОРНЫЙ ЦЕХ", "x", y0 - 0.02, -1, X - 7.6, 4.3, 0.4)
    m.part("inside")
    for i in range(1, 4):
        for b in (Y - 4.2, Y + 4.2):
            m.box(x0 + i * W / 4, b, 0.15, 0.22, 0.22, H, "steel")
    for i in range(3):   # engines on trolleys along the middle
        stand(m, X - 9.6 + i * 3.0, Y - 1.4)
        stand(m, X + 4.4 + i * 3.0, Y - 1.4)
    for i in range(2):
        wbench(m, X - 8.4 + i * 5.6, y1 - 0.9, 0, 4.6, "parts", 2)
        lathe(m, X - 9.6 + i * 4.8, Y + 3.4, 0, 3.2, 0.1)
        wbench(m, X - 9.2 + i * 18.4, y0 + 1.2, 180, 4.4, "parts", 2)
    drill(m, X + 2.6, Y + 4.0)
    mill(m, X + 4.8, Y + 4.0)
    mill(m, X + 7.0, Y + 4.0, 0, "machineb")
    rack(m, X + 4.6, y1 - 0.95, 5.4, 2, 1.1, 0.9, 0, "steel maching grey rust", 0.9)
    for i in range(3):   # crankcases on sleepers
        m.box(X + 9.4 + i * 1.3, y1 - 1.2, 0.15, 1.0, 1.2, 0.12, "woodd").cbox(X + 9.4 + i * 1.3, y1 - 1.2, 0.27, 0.8, 1.1, 0.7, ("grey", "steel", "grey")[i], 0.06)
    o = m.push(X + 1.0, Y - 0.6, 0)   # chain hoist on a portal
    for s in (-1, 1):
        m.tube((s * 1.6, -0.6, 0.2), (s * 1.5, 0, 3.2), 0.07, "yellow", seg=5).tube((s * 1.6, 0.6, 0.2), (s * 1.5, 0, 3.2), 0.07, "yellow", seg=5)
    m.box(0, 0, 3.15, 3.4, 0.16, 0.26, "yellow", bottom=True).tube((0, 0, 3.1), (0, 0, 1.7), 0.02, "black", seg=4)
    engine(m, 0, 0, 0.75, 90, 0.95)
    m.pop(o)
    walk(m, X - 10.5, Y + 0.9, X + 10.5, Y + 0.9)
    walk(m, X - 0.9, y0 + 1.6, X - 0.9, Y - 2.4)
    m.part("body")
    # test room
    tx, tw, td, th = 13.2, 6.6, 11.6, 3.9
    ty = y0 + 1.0 + td / 2
    hut(m, tx, ty, tw, td, th, "brickw", [("s", tx - 0.6, 2.8)], "concd", 0.5, 0.35)
    slab_roof(m, tx, ty, 0.15 + th, tw + 0.3, td + 0.4, "felt", "concl", 0.3)
    gates(m, "x", ty - td / 2, tx - 0.6, 2.7, 3.0, "maching", lamp=False)
    m.lamp("x", ty - td / 2, -1, tx - 0.6, 3.6)
    for k in range(3):
        m.wbox("y", tx + tw / 2, 1, ty - 3.8 + k * 3.8, 0, 1.7, 1.9, 0.08, 1.5, "framed").wbox("y", tx + tw / 2, 1, ty - 3.8 + k * 3.8, 0.08, 1.78, 1.75, 0.03, 1.34, "grille")
    win(m, "x", ty + td / 2, 1, tx - 2.8, tx + 2.8, 1.7, 1.4, 2, 1.8, "framed")
    zr = th + 0.5
    for b in (ty - 2.6, ty + 2.2):
        m.tube((tx + 1.2, b, zr - 0.1), (tx + 1.2, b, zr + 0.8), 0.2, "rust", seg=10).tube((tx + 1.2, b, zr + 0.8), (tx - 1.4, b, zr + 0.8), 0.5, "rust", seg=16)
        m.tube((tx - 1.4, b, zr + 0.8), (tx - 1.9, b, zr + 0.8), 0.2, "rust", seg=10).tube((tx - 1.9, b, zr + 0.7), (tx - 1.9, b, zr + 4.0), 0.22, "rust", seg=10).cyl(tx - 1.9, b, zr + 4.1, 0.42, 0.24, "rust", 0.05, seg=10)
        for a in (-0.9, 0.7):
            m.box(tx + a, b, zr - 0.1, 0.14, 0.8, 0.5, "steel")
        m.note("smoke", tx - 1.9, b, zr + 4.5, r=0.8)
    m.part("inside")
    for b in (ty - 2.0, ty + 2.6):   # engines drive a water brake
        m.box(tx - 0.2, b, 0.15, 4.2, 1.7, 0.2, "concd")
        genset(m, tx - 0.2, b, 0, 1.15, "maching", False)
        m.note("work", tx + 0.6, b - 1.5, 0, 0)
    m.box(tx - 2.8, ty + 0.4, 0.15, 0.5, 2.4, 1.5, "grey")
    m.part("body")
    barrels(m, 10.4, 4.4, 4, 2, 3, miss=((3, 1),))
    m.tube((10.9, 7.9, 1.2), (15.3, 7.9, 1.2), 0.75, "cream", seg=18)
    for a in (11.8, 14.4):
        m.box(a, 7.9, 0.1, 0.3, 1.4, 0.55, "concd")
    for i in range(3):   # old engines under the wall
        m.box(-14.0 + i * 2.0, 8.75, 0.15, 1.5, 1.0, 0.12, "woodd")
        engine(m, -14.0 + i * 2.0, 8.75, 0.25, 90, 0.95)
    pallets(m, -6.4, 8.8, 5)
    crates(m, -2.6, 8.8, n=3, high=2, l=1.3, w=0.9, h=0.6)
    tyres(m, 2.4, 8.8, 5)
    tyres(m, 3.6, 8.8, 3)
    weeds(m, (16.2, 5.0, 0.4), (6.6, 9.0, 0.45))
    return m


@one
def garage_row():
    """Five boxes under one sloping roof, every gate painted from another tin, and a ramp to look under the lorries."""
    m = Model("garage_row")
    X, Y, W, D, H = -2.0, -0.5, 23.2, 10.0, 3.9
    base(m, 28, 12, "slabd", (X, Y, W, D, "conc"))
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    st = W / 5
    cx = [x0 + st * (i + 0.5) for i in range(5)]
    hut(m, X, Y, W, D, H, "brick", [("s", a, 3.5) for a in cx], "concd", 0.45, 0.3)
    z = 0.15 + H
    mono(m, X, Y, z, W, D, 0.95, "tar", "brick", 0.4, hi="s", mend=7, cols="asbd tin tinr tar")
    cs = ("signal", "plankg", "warn", "maching", "dark")
    for i, a in enumerate(cx):
        gates(m, "x", y0, a, 3.4, 3.5, cs[i], lamp=False)
        text(m, str(i + 1), "x", y0 - 0.02, -1, a, 4.2, 0.5, "frame")
        win(m, "x", y1, 1, a - 1.2, a + 1.2, 1.9, 0.8, 1, 1.5, "framed")
    for a in (x0 + st * 1, x0 + st * 2, x0 + st * 3, x0 + st * 4):
        m.wbox("x", y0, -1, a, 0, CUT, 0.45, 0.16, H - 0.6, "brickw")
    for a in (cx[0] + st / 2, cx[3] - st / 2):
        m.lamp("x", y0, -1, a, 3.95)
    for k in (0, 2, 4):
        smoke(m, cx[k] + 1.0, y1 - 1.0, z + 0.1, z + 1.6, 0.08, note=0.3 if k == 2 else 0)
    win(m, "y", x0, -1, Y - 2.8, Y + 2.8, 1.9, 0.9, 2, 1.5, "framed")
    win(m, "y", x1, 1, Y - 2.8, Y + 2.8, 1.9, 0.9, 2, 1.5, "framed")
    m.part("inside")
    for i in range(1, 5):   # walls between the boxes
        m.box(x0 + st * i, Y + 1.2, 0.15, 0.2, D - 3.0, 1.2, "brickw", top="ledge")
    for i, a in enumerate(cx):
        if i % 2 == 0:
            wbench(m, a, y1 - 0.85, 0, 3.2, "parts", 1)
        else:
            rack(m, a, y1 - 0.85, 2.7, 2, 1.0, 0.8, 0, "steel rust maching wood", 0.8)
            m.note("work", a + 0.4, y1 - 2.1, 0)
        if i in (1, 3):
            m.box(a, Y - 0.4, 0.16, 0.9, 5.0, 0.012, "black")
            for s in (-1, 1):
                m.box(a + s * 0.52, Y - 0.4, 0.16, 0.12, 5.2, 0.05, "yellow")
        else:
            tyres(m, a + 1.5, Y + 1.6, 4)
            barrels(m, a - 1.7, Y - 0.6, 1, 2)
    engine(m, cx[2], Y + 0.6, 0.35, 0, 0.95)
    m.box(cx[2], Y + 0.6, 0.15, 1.0, 1.5, 0.2, "woodd").note("work", cx[2] + 1.0, Y + 0.6, 0, 90)
    m.part("body")
    # inspection ramp of concrete beams
    rx = 11.9
    for s in (-1, 1):
        a = rx + s * 0.95
        m.hull([(a + e, b, zz) for e in (-0.28, 0.28) for b, zz in ((-5.6, 0.12), (-2.6, 0.15), (-5.6, 0.16), (-2.6, 1.15))], "conc", bev=0)
        m.box(a, -0.1, 0.95, 0.56, 5.0, 0.2, "conc", bottom=True)
        for b in (-0.4, 2.2):
            m.box(a, b, 0.15, 0.5, 0.35, 0.8, "concd")
        m.box(a + s * 0.26, -0.1, 1.15, 0.06, 5.0, 0.14, "steel")
    m.box(rx, 2.4, 1.15, 2.4, 0.16, 0.2, "woodd", bottom=True)
    tyres(m, 11.0, 4.4, 4)
    tyres(m, 12.2, 4.5, 5)
    barrels(m, 13.2, 3.9, 1, 3, c="rust")
    barrels(m, -9.0, 5.2, 4, 1)
    m.box(-4.4, 5.25, 0.15, 2.4, 0.9, 0.7, "rust")
    bars(m, 1.0, 5.25, 5.0, 5, 0.7, c="rust rust steel")
    pallets(m, 5.4, 5.2, 4)
    weeds(m, (8.0, 5.3, 0.45), (-12.0, 5.3, 0.4))
    return m


def mass(m, x, y, sx, sy, z0, z1, c):
    """Solid block of wall split where the cutaway cuts it."""
    if z0 < CUT:
        m.part("body").box(x, y, z0, sx, sy, min(z1, CUT) - z0, c)
    if z1 > CUT:
        m.part("shell").box(x, y, max(z0, CUT), sx, sy, z1 - max(z0, CUT), c)
    return m.part("shell")


@one
def crew_huts():
    """Long log barrack on a stone foot: a gabled porch over the door, two brick chimneys, carved window boards."""
    m = Model("crew_huts")
    base(m, 14, 9, "trod", (0, 0, 12.0, 6.0, "floorw"))
    x, y, w, d, h, r = 0.0, 0.0, 12.0, 6.0, 2.55, 0.14
    y0, y1 = y - d / 2, y + d / 2
    m.reveal = "plankw"
    gaps = [("s", x - 0.4, 1.1, 0, 2.5)] + holes("s", x - 5.6, x - 1.5, 3, 0.8, 1.15, 1.1) + holes("s", x + 0.7, x + 5.6, 3, 0.8, 1.15, 1.1)
    gaps += holes("n", x - 5.6, x + 5.6, 5, 0.8, 1.15, 1.1)
    for s_ in "we":
        gaps += holes(s_, y - 1.6, y + 1.6, 2, 0.8, 1.15, 1.1)
    logs(m, x, y, w, d, h, "log", r, gaps)
    z = 0.15 + h + 0.12
    pitch(m, x, y, z, w, d, 2.3, "asb", "plankd", 0.55)
    # porch: a little gable on two carved posts
    pitch(m, x - 0.4, y0 - 0.1, 2.6, 2.1, 1.0, 0.75, "asb", "plankd", 0.12, along="y")
    for s in (-1, 1):
        m.cyl(x - 0.4 + s * 0.85, y0 - 0.48, 0.15, 0.07, 2.45, "plankw", seg=8)
    m.box(x - 0.4, y0 - 0.3, 0.15, 2.2, 0.75, 0.32, "concl")
    door(m, "x", y0, -1, x - 0.4, 1.0, 2.05, "plankr", z=0.47, step=False)
    m.lamp("x", y0, -1, x + 0.75, 2.2)
    win(m, "x", y0, -1, x - 5.6, x - 1.5, 1.15, 1.1, 3, 0.8)
    win(m, "x", y0, -1, x + 0.7, x + 5.6, 1.15, 1.1, 3, 0.8)
    win(m, "x", y1, 1, x - 5.6, x + 5.6, 1.15, 1.1, 5, 0.8)
    for s in (-1, 1):
        win(m, "y", x + s * w / 2, s, y - 1.6, y + 1.6, 1.15, 1.1, 2, 0.8)
        win(m, "y", x + s * w / 2, s, y - 0.4, y + 0.4, 3.35, 0.55, 1, 0.5)
    flue(m, x + 2.6, y + 1.2, 3.8, 5.8, 0.55)
    flue(m, x - 3.6, y + 1.2, 3.8, 5.8, 0.55, note=0.4)
    m.part("inside")
    m.box(x, y + 1.6, 0.16, w - 0.8, 0.12, 2.2, "plankw")   # wall of the corridor
    for i in range(4):   # bunks in the rooms
        bx = x - 4.4 + i * 2.9
        m.box(bx, y - 1.9, 0.16, 1.9, 0.8, 0.45, "woodd").box(bx, y - 1.9, 1.3, 1.9, 0.8, 0.12, "woodd", bottom=True)
        m.box(bx, y - 0.4, 0.16, 0.8, 0.6, 0.75, "wood")
        m.note("work", bx + 0.6, y - 0.9, 0, 180 if i % 2 else 0)
    m.part("body")
    return m


@one
def field_kitchen():
    """Whitewashed brick cookhouse under a steep iron roof, a tall chimney and a serving hatch with a flap."""
    m = Model("field_kitchen")
    base(m, 10, 7, "trod")
    x, y, w, d, h = -2.5, -0.5, 4.5, 5.4, 2.45
    y0, y1, e = y - d / 2, y + d / 2, x + w / 2
    hut(m, x, y, w, d, h, "renderw", [("s", x - 1.15, 1.0)], "brick", 0.55, 0.3)
    pitch(m, x, y, 0.15 + h, w, d, 2.1, "roofr", "renderw", 0.35, along="y")
    door(m, "x", y0, -1, x - 1.15, 0.95, 2.0, "woodd")
    m.wbox("x", y0, -1, x - 1.15, 0, 2.38, 1.5, 0.62, 0.08, "roofr")
    text(m, "СТОЛОВАЯ", "x", y0 - 0.06, -1, x + 0.75, 2.06, 0.2, "frame")
    win(m, "x", y0, -1, x + 0.05, x + 1.45, 1.0, 0.9, 1, 0.8)
    win(m, "y", x - w / 2, -1, y - 1.8, y + 1.8, 1.05, 1.0, 2, 0.8)
    win(m, "x", y1, 1, x - 0.8, x + 0.8, 1.05, 1.0, 1, 0.8)
    m.wbox("y", e, 1, y - 0.6, 0, 1.1, 1.8, 0.03, 0.9, "black").wbox("y", e, 1, y - 0.6, 0, 1.02, 2.1, 0.4, 0.07, "wood")
    m.hull([(e + o, y - 0.6 + s * 1.0, z) for s in (-1, 1) for o, z in ((0.02, 2.1), (0.02, 2.16), (0.6, 2.32), (0.6, 2.38))], "woodd", bev=0)
    for s in (-1, 1):
        m.tube((e + 0.02, y - 0.6 + s * 0.9, 1.6), (e + 0.55, y - 0.6 + s * 0.9, 2.3), 0.025, "framed", seg=5)
    for k in range(3):
        m.cyl(e + 0.22, y - 1.2 + k * 0.4, 1.09, 0.12, 0.2, "steell", seg=8)
    flue(m, x + 0.9, y + 1.5, 2.6, 6.2, 0.72, note=0.6)
    m.box(x + 0.9, y + 1.5, 6.2, 0.86, 0.86, 0.06, "concl").box(x + 0.9, y + 1.5, 6.5, 0.9, 0.9, 0.08, "concl")
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + 0.9 + a * 0.36, y + 1.5 + b * 0.36, 6.26, 0.1, 0.1, 0.24, "brick")
    m.part("inside")
    m.box(x + 0.9, y + 1.3, 0.15, 1.4, 1.0, 0.85, "brickw").box(x + 0.9, y + 1.3, 1.0, 1.4, 1.0, 0.04, "black")
    m.box(x - 1.3, y + 1.6, 0.15, 0.6, 1.8, 0.9, "steell")
    m.note("work", e - 0.6, y - 0.6, 0, -90).note("work", x + 0.2, y + 0.4, 0, 0)
    m.part("body")
    return m


@one
def store_shed():
    """Store of white sand-lime brick on a red brick foot: a low hall with a steel gate and a two-floor end with the
    storekeeper's room, its roof turned the other way."""
    m = Model("store_shed")
    x, y, w, d = -0.5, -0.5, 16.0, 10.0
    base(m, 18, 12, "slabd", (x, y, w, d, "floorw"))
    house(m, x, y, w, d)
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    xa, wa, ha = x0 + 2.5, 5.0, 6.0
    xb, wb, hb = x0 + 5.0 + 5.5, 11.0, 3.6
    hut(m, xb, y, wb, d, hb, "brickw", [("s", x, 3.4)], "brick", 0.6, 0.3)
    hut(m, xa, y, wa, d, ha, "brickw", [("s", xa - 1.0, 1.0)], "brick", 0.6, 0.3)
    m.reveal = "brick"
    piers(m, xb, y, wb, d, hb, "brickw", 3.7, "sne", [("s", x, 3.4)])
    piers(m, xa, y, wa, d, ha, "brickw", 2.5, "snwe", [("s", xa - 1.0, 1.0)])
    eaves(m, xb, y, wb, d, 0.15 + hb - 0.42, "brickw", "sn")
    eaves(m, xa, y, wa, d, 0.15 + ha - 0.42, "brickw", "we")
    for s in "snwe":   # a red brick band between the floors
        axis, fixed, o, a0, a1 = side(xa, y, wa, d, s)
        m.wbox(axis, fixed, o, (a0 + a1) / 2, 0, 3.05, a1 - a0 + 0.2, 0.1, 0.22, "brick")
    pitch(m, xb, y, 0.15 + hb, wb, d, 1.9, "asb", "brickw", 0.45)
    pitch(m, xa, y, 0.15 + ha, wa, d, 2.6, "asb", "brickw", 0.4, along="y")
    gates(m, "x", y0, x, 3.4, 3.0, "gate", lamp=False)
    m.wbox("x", y0, -1, x, 0, 3.35, 4.4, 0.95, 0.16, "concl")
    m.lamp("x", y0, -1, x - 2.4, 2.9)
    door(m, "x", y0, -1, xa - 1.0, 1.0, 2.1, "woodd", lamp=True)
    win(m, "x", y0, -1, xa + 0.3, xa + 1.9, 1.1, 1.3, 1, 0.9)
    for yy, o in ((y0, -1), (y1, 1)):
        win(m, "x", yy, o, xa - 2.1, xa + 2.1, 3.75, 1.3, 2, 0.9)
        win(m, "x", yy, o, x + 2.3, x1 - 0.6, 2.35, 0.7, 2, 1.1, bars=3 * 16 + 2)
    win(m, "x", y1, 1, xb - 5.2, x - 0.6, 2.35, 0.7, 2, 1.1, bars=3 * 16 + 2)
    win(m, "x", y1, 1, xa - 1.0, xa + 1.0, 1.1, 1.3, 1, 0.9)
    win(m, "y", x0, -1, y - 3.6, y + 3.6, 1.1, 1.3, 3, 0.9)
    win(m, "y", x0, -1, y - 3.6, y + 3.6, 3.75, 1.3, 3, 0.9)
    win(m, "y", x1, 1, y - 3.6, y + 3.6, 2.35, 0.7, 2, 1.1, bars=3 * 16 + 2)
    text(m, "СКЛАД №2", "x", y0 - 0.12, -1, xa, 3.12, 0.17, "frame")
    for a in (x + 3.2, x1 - 0.35):
        downpipe(m, "x", y0, -1, a, 0.15 + hb)
        downpipe(m, "x", y1, 1, a, 0.15 + hb)
    flue(m, xa + 1.2, y + 2.0, 6.0, 9.0, 0.6)
    m.part("inside")
    for i in range(2):
        rack(m, x + 1.6, y1 - 1.1 - i * 3.0, 5.4, 3, 1.25, 1.0, 0, "wood olive sandbag grey", 0.85)
        rack(m, x + 6.0, y1 - 1.1 - i * 3.2, 2.6, 3, 1.25, 1.0, 0, "wood olive sandbag grey", 0.85)
    m.box(xa, y, 3.05, wa - 0.6, d - 0.6, 0.12, "floorw", bottom=True)
    crates(m, xa - 1.0, y + 2.0, n=3, high=2, c="wood")
    crates(m, x + 5.2, y0 + 1.4, n=3, high=2, c="olive", l=1.2, w=0.6, h=0.4)
    m.box(xa + 1.0, y0 + 0.9, 0.15, 1.0, 0.6, 0.9, "wood").note("work", xa + 1.0, y0 + 1.7, 0, 180).note("work", x - 1.4, y + 2.6, 0)
    m.part("body")
    return m


@one
def supply_shed():
    """Open shed on brick piers under a single slope, a closed brick store with a flat roof at its west end."""
    m = Model("supply_shed")
    base(m, 18, 12, "slabd")
    x, y, w, d = -0.2, -1.25, 16.6, 8.6
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    house(m, x, y, w, d)
    xa, wa, ha = x0 + 2.2, 4.4, 4.6
    xb, wb, hb = x0 + 4.4 + 6.1, 12.2, 3.2
    hut(m, xa, y, wa, d, ha, "brick", [("s", xa, 2.2)], "concd", 0.45, 0.3)
    m.reveal = "brick"
    piers(m, xa, y, wa, d, ha, "brick", 2.2, "swn", [("s", xa, 2.2)])
    parapet(m, xa, y, 0.15 + ha, wa, d, "brick", 0.55)
    hut(m, xb, y, wb, d, hb, "brick", [], "concd", 0.45, 0.3, open_="sw")
    piers(m, xb, y, wb, d, hb, "brick", 3.05, "ne")
    zt = 0.15 + hb + 1.0
    for i in range(5):   # brick piers along the open front and a steel beam over them
        a = xb - wb / 2 + 0.3 + i * (wb - 0.6) / 4
        mass(m, a, y0 + 0.3, 0.55, 0.55, 0.15, zt - 0.32, "brick")
        m.box(a, y0 + 0.3, 0.15, 0.7, 0.7, 0.35, "concd")
    m.box(xb, y0 + 0.3, zt - 0.32, wb, 0.24, 0.32, "steel", bottom=True)
    mono(m, xb, y, 0.15 + hb, wb, d, 1.0, "roofl", "brick", 0.4, hi="s")
    gates(m, "x", y0, xa, 2.2, 2.4, "gate", lamp=False)
    m.lamp("x", y0, -1, xa, 3.1)
    text(m, "СКЛАД 1", "x", y0 - 0.12, -1, xa, 3.55, 0.3, "frame")
    win(m, "y", x0, -1, y - 2.2, y + 2.2, 2.6, 0.8, 2, 0.9, bars=3 * 16 + 2)
    win(m, "x", y1, 1, xb - 5.4, xb + 5.4, 2.2, 0.6, 4, 1.0, bars=3 * 16 + 2)
    for a in (xb - 5.6, xb + 5.6):
        downpipe(m, "x", y1, 1, a, 0.15 + hb)
    # bar steel on arms along the back wall
    bx, by = x0 + 10.6, y1 - 1.3
    for i in range(4):
        a = bx - 4.2 + i * 2.8
        m.box(a, by + 0.75, 0.15, 0.16, 0.16, 2.6, "steel")
        for k in range(3):
            m.box(a, by + 0.2, 0.5 + k * 0.8, 0.1, 1.1, 0.1, "steel", bottom=True)
    for k in range(3):
        for j in range(5):
            e = m.rnd.uniform(0, 0.7)
            c = ("rust", "steel", "steell")[(k + j) % 3]
            if (j + k) % 2:
                m.tube((bx - 5 + e, by - 0.2 + j * 0.17, 0.67 + k * 0.8), (bx + 5 - e, by - 0.2 + j * 0.17, 0.67 + k * 0.8), 0.06, c, seg=6)
            else:
                m.box(bx, by - 0.2 + j * 0.17, 0.6 + k * 0.8, 10 - e * 2, 0.12, 0.12, c)
    bars(m, x0 + 8.4, y - 0.9, 6.0, 8, 1.3)
    barrels(m, x1 - 2.5, y - 0.9, 3, 3, 2, miss=((0, 0),))
    crates(m, x1 - 1.9, y0 + 1.5, n=2, high=2, l=1.2, w=0.9, h=0.65)
    for i in range(2):
        m.pallet(x0 + 5.6 + i * 1.4, y0 + 2.2, 0.15, "sacks", 0.6, 90)
    m.part("inside").lampbox(xb, y, 3.6, 0.9, 0.2, 0.08).note("work", x0 + 8.0, y - 2.1, 0).note("work", x1 - 2.6, y - 1.9, 0, 10)
    walk(m, x0 + 5.6, y0 + 4.2, x1 - 3.6, y0 + 4.0)
    m.part("body")
    return m


@one
def dispatch_garage():
    """Red brick garage for two lorries behind a stepped gable, the dispatcher's room in a low wing at the back."""
    m = Model("dispatch_garage")
    x, y, w, d = -2.1, -0.3, 13.2, 10.6
    base(m, 18, 12, "slab", (x, y, w, d, "conc"))
    house(m, x, y, w, d)
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    dh, hh = 7.0, 4.4
    yh, yr = y0 + dh / 2, y0 + dh + (d - dh) / 2
    gaps = [("s", x - 3.2, 3.9), ("s", x + 3.2, 3.9)]
    hut(m, x, yh, w, dh, hh, "brick", gaps, "concd", 0.5, 0.3)
    hut(m, x, yr, w, d - dh, 2.9, "brick", [], "concd", 0.5, 0.3)
    m.reveal = "brick"
    piers(m, x, yh, w, dh, hh, "brick", 3.3, "swe", gaps)
    eaves(m, x, yh, w, dh, 0.15 + hh - 0.42, "brick", "we")
    z = 0.15 + hh
    pitch(m, x, yh, z, w, dh, 1.5, "roofl", "brick", 0.3, along="y")
    mono(m, x, yr, 3.05, w, d - dh, 0.45, "felt", "brick", 0.3, hi="s")
    # the stepped gable stands over the roof at the front
    n = 5
    for i in range(n):
        for s in (-1, 1):
            a0 = x + s * (w / 2) * i / n
            a1 = x + s * (w / 2) * (i + 1) / n
            top = z + 1.5 * (1 - i / n) + 0.45
            m.box((a0 + a1) / 2, y0 + 0.15, z, abs(a1 - a0) + 0.02, 0.36, top - z, "brick")
            m.box((a0 + a1) / 2, y0 + 0.15, top, abs(a1 - a0) + 0.1, 0.46, 0.06, "galv")
    m.box(x, y0 + 0.12, z + 0.5, 1.2, 0.4, 0.9, "concl")
    text(m, "ГАРАЖ", "x", y0 - 0.1, -1, x, z + 0.7, 0.24, "framed")
    for s, c in ((-1, "gate"), (1, "signal")):
        gates(m, "x", y0, x + s * 3.2, 3.8, 3.6, c, lamp=False)
        m.lamp("x", y0, -1, x + s * 3.2, 4.25)
        text(m, "12"[s > 0], "x", y0 - 0.05, -1, x + s * 3.2 - 2.45, 3.2, 0.45, "frame")
    win(m, "y", x0, -1, y0 + 0.8, y0 + dh - 0.8, 2.7, 1.0, 3, 1.1)
    win(m, "y", x1, 1, y0 + 0.8, y0 + dh - 0.8, 2.7, 1.0, 3, 1.1)
    win(m, "x", y1, 1, x0 + 0.5, x1 - 2.0, 1.1, 1.1, 5, 0.9)
    door(m, "x", y1, 1, x1 - 1.1, 0.95, 2.05, "woodd")
    win(m, "y", x1, 1, yr - 1.0, yr + 1.0, 1.1, 1.2, 1, 1.4)
    win(m, "y", x0, -1, yr - 1.0, yr + 1.0, 1.1, 1.1, 1, 0.9)
    for a in (y0 + 0.4, y0 + dh - 0.5):
        downpipe(m, "y", x0, -1, a, z)
        downpipe(m, "y", x1, 1, a, z)
    m.part("inside")
    for s in (-1, 1):   # inspection pits
        m.box(x + s * 3.2, y0 + 3.6, 0.16, 0.95, 5.4, 0.012, "black")
        for k in (-0.55, 0.55):
            m.box(x + s * 3.2 + k, y0 + 3.6, 0.16, 0.12, 5.6, 0.05, "yellow")
    m.box(x, y0 + dh, 0.15, w - 0.6, 0.15, 2.8, "brick")
    wbench(m, x - 3.4, y1 - 0.85, 0, 4.0, "parts", 1)
    wbench(m, x + 2.2, y1 - 0.85, 0, 2.6, "plans", 1)
    tyres(m, x + 5.6, y0 + dh - 0.8, 4)
    barrels(m, x0 + 0.8, y0 + 2.0, 1, 3)
    m.cbox(x, y0 + 5.6, 0.15, 0.7, 1.3, 0.9, "machineb", 0.08).note("work", x + 0.9, y0 + 5.6, 0, 90)
    m.note("work", x - 3.2 + 1.0, y0 + 3.0, 0, 90)
    walk(m, x, y0 + 1.6, x, y0 + 5.0)
    m.part("body")
    return m


@one
def diesel_generator():
    """What it is shows at once: a big diesel set under an open steel canopy, its radiator fan, the silencer and stack on
    the roof, the fuel tank, the switch cabinet and the pole the line leaves from (user, 2026-12-17: no plain boxes)."""
    m = Model("diesel_generator")
    w, d = 5.6, 5.4
    base(m, 7, 7, "slabd")
    house(m, 0, 0, w, d)
    y0 = -d / 2
    m.part("body").box(0, 0, 0.15, w, d, 0.22, "concl", step=4)
    cx, cw = -0.7, 4.2        # the canopy over the set
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(cx + a * (cw / 2 - 0.12), b * (d / 2 - 0.12), 0.37, 0.16, 0.24, 2.9, "steel")
    m.box(cx, d / 2 - 0.14, 0.37, cw - 0.2, 0.2, 2.9, "brickl")    # the back wall keeps the wind off
    for b in (-1, 1):   # mesh on the sides, open above
        m.box(cx - cw / 2 + 0.12, b * 1.25, 0.37, 0.05, 2.3, 1.9, "grille")
    m.part("shell")
    m.box(cx, 0, 3.27, cw + 0.1, d, 0.26, "steel", bottom=True)
    mono(m, cx, 0, 3.53, cw, d, 0.45, "tin", None, 0.3, hi="n")
    m.part("body")
    genset(m, cx, -0.1, 0, 1.15)
    # radiator with its fan, at the west end of the set
    rx = cx - 2.15
    rx = cx - 1.92 * 1.15
    m.tube((rx + 0.02, -0.1, 1.15), (rx - 0.04, -0.1, 1.15), 0.5, "grilled", seg=18)
    m.tube((rx, -0.1, 1.15), (rx - 0.08, -0.1, 1.15), 0.1, "steel", seg=8)
    # exhaust up through the roof, silencer lying on it, the stack with its flap
    ex, ey = cx + 0.4, 0.55
    m.tube((ex, ey, 1.5), (ex, ey, 4.0), 0.11, "rust", seg=8)
    m.part("shell")
    m.tube((ex, ey, 4.2), (ex + 1.5, ey, 4.2), 0.34, "rust", seg=14)
    for k in (0.2, 1.3):
        m.box(ex + k, ey, 3.86, 0.08, 0.5, 0.2, "steel")
    m.tube((ex + 1.5, ey, 4.2), (ex + 1.6, ey, 4.2), 0.14, "rust", seg=8).tube((ex + 1.6, ey, 4.2), (ex + 1.6, ey, 6.0), 0.12, "rust", seg=8)
    m.hull([(ex + 1.6 + u, ey + v, 6.0 + 0.12 * u) for u in (-0.13, 0.13) for v in (-0.13, 0.13)] +
           [(ex + 1.6 + u, ey + v, 6.04 + 0.12 * u) for u in (-0.13, 0.13) for v in (-0.13, 0.13)], "rust", bev=0)
    m.note("smoke", ex + 1.6, ey, 6.2, r=0.5)
    m.part("body")
    # beside the canopy: fuel tank, switch cabinet, the pole of the line
    fx = 2.2
    for b in (0.6, 1.9):
        m.box(fx, b, 0.37, 0.9, 0.24, 0.55, "concl")
    m.tube((fx, 0.15, 1.42), (fx, 2.35, 1.42), 0.5, "yellow", seg=16).cyl(fx, 1.2, 1.9, 0.12, 0.18, "steel", seg=8)
    m.pipe([(fx - 0.3, 0.3, 1.0), (fx - 0.3, 0.3, 0.45), (cx + 1.0, 0.3, 0.45)], 0.035, "steel", 6)
    m.box(fx, -1.2, 0.37, 1.0, 0.6, 1.9, "grey").box(fx, -1.51, 1.4, 0.8, 0.02, 0.6, "framed")
    m.box(fx - 0.2, -1.51, 1.1, 0.12, 0.02, 0.12, "warn")
    m.pipe([(fx, -1.2, 2.27), (fx, -1.2, 2.6), (cx + 0.9, -1.2, 2.6), (cx + 0.9, -0.4, 1.7)], 0.05, "black", 6)
    px, py = 2.4, -2.35
    m.tube((px, py, 0.15), (px, py, 7.0), 0.12, "woodd", seg=8)
    m.box(px, py, 6.4, 1.8, 0.1, 0.12, "woodd")
    for k in (-0.75, 0.0, 0.75):
        m.cyl(px + k, py, 6.52, 0.06, 0.2, "renderw", 0.04, seg=6)
    m.tube((fx + 0.2, -1.2, 2.27), (px, py, 5.6), 0.04, "black", seg=5)
    m.note("door", cx, y0, 0, w=2.0)
    m.part("inside").note("work", cx + 0.2, -1.45, 0, 0)
    return m.part("body")


@one
def gun_hangar():
    """Arched iron hangar behind a stepped brick front with pilasters, the gate in the middle, a brick back wall."""
    m = Model("gun_hangar")
    x, y, a, b, l = -2.4, 0.0, 8.0, 6.7, 12.0
    base(m, 26, 13, "slabd", (x, y, 15.6, 11.8, "conc"))
    y0, y1 = y - l / 2, y + l / 2
    f = y0 + 0.25
    arch(m, x, y, a, b, l, "tin", 14, ("tin",))
    arch_end(m, x, f, a, b, -1, "brick", (x, 4.0), inner="brick")
    arch_end(m, x, y1 - 0.25, a, b, 1, "brick", inner="brick")
    m.reveal = "brick"
    for s in (-1, 1):   # a low concrete foot along the sides
        m.part("body").box(x + s * (a - 0.12), y, 0.15, 0.36, l, 0.5, "concd")
    # the front: stepped brick wall in front of the arch
    fy, t = y0 - 0.2, 0.4
    for a0, a1, top in ((2.0, 4.6, 7.9), (4.6, 6.6, 6.6), (6.6, a + 0.35, 4.4)):
        for s in (-1, 1):
            cx = x + s * (a0 + a1) / 2
            mass(m, cx, fy, a1 - a0, t, 0.15, top, "brick")
            m.box(cx, fy, top, a1 - a0 + 0.12, t + 0.12, 0.08, "galv")
            m.box(x + s * a1, fy - 0.05, 0.15, 0.5, t + 0.1, top - 0.15, "brick")
    mass(m, x, fy, 4.0, t, 3.65, 7.9, "brick")
    m.box(x, fy, 7.9, 4.1, t + 0.12, 0.08, "galv")
    m.box(x, fy - 0.1, 3.55, 4.4, t + 0.1, 0.18, "concl")
    for k, zz in enumerate((5.3, 6.1)):
        m.box(x, fy - 0.05, zz, 13.2 if k == 0 else 9.2, t + 0.1, 0.12, "brickd")
    gates(m, "x", fy - t / 2, x, 3.9, 3.4, "gate", lamp=False)
    m.lamp("x", fy - t / 2, -1, x - 2.6, 3.4).lamp("x", fy - t / 2, -1, x + 2.6, 3.4)
    for s in (-1, 1):
        win(m, "x", fy - t / 2, -1, x + s * 3.3 - 0.6, x + s * 3.3 + 0.6, 1.4, 1.5, 1, 0.9)
        win(m, "x", fy - t / 2, -1, x + s * 5.6 - 0.6, x + s * 5.6 + 0.6, 1.4, 1.5, 1, 0.9)
        win(m, "x", y1 - 0.25, 1, x + s * 3.4 - 1.6, x + s * 3.4 + 1.6, 1.6, 1.3, 2, 0.9)
    win(m, "x", fy - t / 2, -1, x - 1.5, x + 1.5, 4.25, 0.9, 3, 0.7)
    text(m, "МАСТЕРСКАЯ", "x", fy - t / 2 - 0.03, -1, x, 6.5, 0.34, "frame")
    for yy in (y - 3.2, y + 3.2):   # roof lights and ventilators
        for s in (-1, 1):
            q = [(x + s * (a + 0.05) * math.cos(u), yy + e, 0.15 + (b + 0.05) * math.sin(u)) for u, e in ((0.98, -0.9), (0.98, 0.9), (1.22, 0.9), (1.22, -0.9))]
            m.quad(*(q if s > 0 else q[::-1]), "blue", "glass", panes=3 * 16 + 2)
    for yy in (y - 1.0, y + 4.8):
        vent(m, x, yy, b - 0.1)
    smoke(m, x - 5.3, y + 4.3, 4.4, 8.0, 0.13, note=0.5)
    insulators(m, "x", fy - t / 2, -1, x + 7.6, 3.6, 3)
    m.part("inside")
    for i in range(2):
        wbench(m, x - 4.6, y - 2.4 + i * 2.5, 0, 4.2, "gun", 2)
        wbench(m, x + 4.6, y - 2.4 + i * 2.5, 0, 4.2, "gun" if i else "parts", 2)
    wbench(m, x - 1.0, y + 4.9, 0, 5.0, "gun", 2)
    drill(m, x + 2.9, y + 4.7)
    grinder(m, x + 4.3, y + 4.8)
    lathe(m, x + 4.9, y + 2.7, 0, 2.6, 0.06)
    gunrack(m, x + 6.75, y - 4.0, 9, -90)
    gunrack(m, x - 3.4, y0 + 0.85, 10, 180)
    gunrack(m, x + 3.4, y0 + 0.85, 10, 180)
    crates(m, x - 6.2, y0 + 1.5, n=1, high=3, c="olive", l=1.3, w=0.55, h=0.36)
    crates(m, x - 5.4, y + 2.5, n=2, high=2, c="olive", l=1.25, w=0.55, h=0.36)
    m.cyl(x - 5.3, y + 4.3, 0.3, 0.36, 0.95, "rust", seg=12).box(x - 5.3, y + 3.93, 0.5, 0.3, 0.1, 0.25, "orange", "hot").cyl(x - 5.3, y + 4.3, 1.25, 0.12, 3.2, "rust", seg=8)
    walk(m, x + 0.4, y0 + 1.4, x + 0.4, y + 3.4)
    walk(m, x - 0.8, y0 + 2.0, x - 0.8, y + 3.2)
    m.part("body")
    return m
