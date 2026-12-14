"""Vehicles, guns, rolling stock and ships. All face +Y. Designs are generic, not copies of real types."""
import math

from mathutils import Vector

from kit import Model

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


P = "paint"


# ============================================================== tracked hull ==
def _track(m, x, w, prof, c="track"):
    """Track band: closed side profile [(y, z)], extruded over the width, with a visible thickness."""
    n = len(prof)
    s = 0.0
    m.seed = 1.0  # tells the shader to run the band along
    cy, cz = sum(p[0] for p in prof) / n, sum(p[1] for p in prof) / n
    for i in range(n):
        (y0, z0), (y1, z1) = prof[i], prof[(i + 1) % n]
        ln = math.hypot(y1 - y0, z1 - z0)
        a, b = x - w / 2, x + w / 2
        uv = [(0, s), (w, s), (w, s + ln), (0, s + ln)]
        q = [(a, y0, z0), (b, y0, z0), (b, y1, z1), (a, y1, z1)]
        nx = (y1 - y0) * (z0 - cz) - (z1 - z0) * (y0 - cy)
        if nx > 0:
            q, uv = [q[1], q[0], q[3], q[2]], [uv[1], uv[0], uv[3], uv[2]]
        m._face(q, c, uv=uv)
        k = 0.07
        iy0, iz0 = y0 + (cy - y0) * k * 0.5, z0 + math.copysign(0.07, cz - z0)
        iy1, iz1 = y1 + (cy - y1) * k * 0.5, z1 + math.copysign(0.07, cz - z1)
        m._face([(a, iy0, iz0), (a, iy1, iz1), (b, iy1, iz1), (b, iy0, iz0)] if nx > 0 else
                [(b, iy0, iz0), (b, iy1, iz1), (a, iy1, iz1), (a, iy0, iz0)], c)
        for xx, sg in ((a, -1), (b, 1)):
            q = [(xx, y0, z0), (xx, y1, z1), (xx, iy1, iz1), (xx, iy0, iz0)]
            m._face(q if (nx > 0) == (sg < 0) else q[::-1], "steel")
        s += ln
    m.seed = 0.5


def tank_hull(m, c="plain", mat=P, wheels=7, skirts=True, deck=True):
    """Running gear and lower hull shared by the self-propelled gun and the wreck. The tank has its own file."""
    split = getattr(m, "split", False)
    prof = [(-3.22, 0.62), (-3.1, 0.36), (-2.55, 0.02), (2.35, 0.02), (3.0, 0.42), (3.16, 0.66), (3.05, 0.9), (2.8, 1.0),
            (1.2, 0.95), (-1.0, 0.95), (-2.85, 1.0), (-3.14, 0.86)]
    hub = "olive" if mat == P else c
    for s in (-1, 1):
        x = s * 1.42
        if split:
            m.part("track_" + "lr"[s > 0])
        _track(m, x, 0.58, prof, "track" if mat == P else "rust")
        for i in range(wheels):
            y = -2.42 + i * 4.66 / (wheels - 1)
            if split:
                m.part("wheel_%s%d" % ("lr"[s > 0], i), (x, y, 0.4))
            m.spinning(y, 0.4)
            for dx in (-0.16, 0.16):
                m.tube((x + dx - 0.07, y, 0.4), (x + dx + 0.07, y, 0.4), 0.33, "rubber", seg=16)
                m.tube((x + dx - 0.075, y, 0.4), (x + dx + 0.075, y, 0.4), 0.26, hub, seg=14, mat=mat)
            m.tube((x, y, 0.4), (x + s * 0.28, y, 0.4), 0.09, hub, seg=10, mat=mat)
        for y, z, r in ((-2.86, 0.62, 0.30), (2.82, 0.64, 0.29)):
            if split:
                m.part("cog_%s%d" % ("lr"[s > 0], y > 0), (x, y, z))
            m.spinning(y, z)
            m.tube((x - 0.24, y, z), (x + 0.24, y, z), r, hub, seg=14, mat=mat)
            m.tube((x, y, z), (x + s * 0.28, y, z), r * 0.45, "steel", seg=10)
            for k in range(10):
                t = 2 * math.pi * k / 10
                m.tube((x + s * 0.12, y + math.cos(t) * r * 0.9, z + math.sin(t) * r * 0.9),
                       (x + s * 0.12, y + math.cos(t) * r * 1.16, z + math.sin(t) * r * 1.16), 0.035, "steel", seg=4)
        m.spinning(None, 0).part("body")
        # track guards, stowage bins and skirts
        m.cbox(s * 1.45, -0.05, 1.04, 0.74, 6.15, 0.07, c, 0.015, mat)
        m.hull([(s * 1.09, 3.0, 1.04), (s * 1.81, 3.0, 1.04), (s * 1.09, 3.0, 1.1), (s * 1.81, 3.0, 1.1),
                (s * 1.09, 3.42, 0.74), (s * 1.81, 3.42, 0.74), (s * 1.09, 3.45, 0.78), (s * 1.81, 3.45, 0.78)], c, mat, 0.01)
        m.box(s * 1.45, -3.2, 0.62, 0.66, 0.04, 0.42, "rubber")
        for y, l in ((-2.2, 1.5), (-0.55, 1.6), (1.0, 1.3)):
            m.cbox(s * 1.53, y, 1.1, 0.52, l, 0.34, c, 0.035, mat)
            for k in (-0.3, 0.3):
                m.box(s * 1.8, y + k * l, 1.24, 0.03, 0.07, 0.12, "steel")
        if skirts:
            for i in range(6):
                m.cbox(s * 1.83, -2.55 + i * 1.02, 0.52, 0.055, 0.97, 0.56, c, 0.02, mat)
                for k in (-0.35, 0.35):
                    m.tube((s * 1.85, -2.55 + i * 1.02 + k, 0.98), (s * 1.875, -2.55 + i * 1.02 + k, 0.98), 0.035, "steel", seg=6)
    m.hull([(-1.1, -3.15, 0.5), (1.1, -3.15, 0.5), (-1.1, 2.5, 0.35), (1.1, 2.5, 0.35), (-1.1, 3.35, 0.95), (1.1, 3.35, 0.95),
            (-1.1, 1.95, 1.47), (1.1, 1.95, 1.47), (-1.1, -3.15, 1.5), (1.1, -3.15, 1.5), (-1.1, -3.38, 0.9), (1.1, -3.38, 0.9)], c, mat, 0.04)
    if not deck:
        return
    # engine deck
    for x in (-0.55, 0.55):
        m.box(x, -2.45, 1.5, 0.95, 1.0, 0.035, "grilled").box(x, -1.72, 1.5, 0.85, 0.3, 0.05, c, mat)
        m.cyl(x, -2.45, 1.53, 0.3, 0.03, "steel", seg=14)
    m.box(0, -3.4, 0.98, 1.5, 0.06, 0.34, "grilled")
    # glacis: bolted armour bricks, hatch, periscopes, lamps, hooks, tow cable
    n = Vector((0, 0.48, 1.4)).normalized()
    for i in range(5):
        for j in range(2):
            x, t = -0.84 + i * 0.42, 0.22 + j * 0.34
            y, z = 3.35 - 1.4 * t, 0.95 + 0.52 * t
            m.hull([(x + a * 0.19, y + b * 0.21 + n.y * k, z - b * 0.078 + n.z * k) for a in (-1, 1) for b in (-1, 1) for k in (0, 0.09)], c, mat, 0.018)
    m.cyl(0, 1.75, 1.47, 0.34, 0.05, c, seg=18, mat=mat)
    for k in (-0.2, 0, 0.2):
        m.box(k, 2.08, 1.44, 0.15, 0.1, 0.1, "black").pane("x", 2.13, 1, k, 1.46, 0.12, 0.06, 0.005, 17)
    for s in (-1, 1):
        m.cbox(s * 0.92, 2.9, 1.12, 0.26, 0.16, 0.2, c, 0.02, mat)
        m.tube((s * 0.92, 2.96, 1.22), (s * 0.92, 3.01, 1.22), 0.08, "cream", seg=12)
        m.pipe([(s * 0.76, 2.86, 1.1), (s * 0.76, 3.08, 1.38), (s * 1.08, 3.08, 1.38), (s * 1.08, 2.86, 1.1)], 0.015, "steel", 5)
        m.box(s * 0.8, 3.36, 0.72, 0.09, 0.2, 0.14, "steel").box(s * 0.8, -3.45, 0.66, 0.09, 0.16, 0.14, "steel")
        m.box(s * 1.3, -3.28, 1.18, 0.2, 0.05, 0.1, "warn")
    m.pipe([(-1.16, 1.5, 1.52), (-1.14, 0.2, 1.54), (-1.16, -1.2, 1.53), (-1.0, -1.45, 1.54)], 0.03, "steel", 6)
    m.tube((-0.75, -3.56, 1.3), (0.75, -3.56, 1.3), 0.12, "woodd", seg=10)
    for k in range(3):
        m.box(0.32 + k * 0.17, -1.35, 1.5, 0.14, 0.4, 0.06, "track")


def own_wheel(m, i, x, y, z, *a, **kw):
    if getattr(m, "skip", None) == i:  # the game places these, see fleet.lorry
        return m
    if getattr(m, "split", False):
        m.part("wheel_%s%d" % ("lr"[x > 0], i), (x, y, z))
        m.wheel(x, y, z, *a, **kw)
        return m.part("body")
    return m.wheel(x, y, z, *a, **kw)


def _cupola(m, x, y, z, r=0.36, c="plain"):
    m.cyl(x, y, z, r, 0.15, c, seg=18, mat=P)
    for k in range(7):
        t = 2 * math.pi * k / 7
        px, py = x + math.cos(t) * r * 0.88, y + math.sin(t) * r * 0.88
        m.box(px, py, z + 0.13, 0.13, 0.13, 0.08, "black")
    m.cyl(x, y, z + 0.15, r * 0.66, 0.06, c, seg=16, mat=P).box(x, y - r * 0.7, z + 0.16, 0.22, 0.08, 0.06, "steel")


def _smoke(m, s, x, y, z):
    """Bank of smoke launchers on one turret side."""
    m.box(x, y, z - 0.05, 0.1, 0.66, 0.12, "framed")
    for i in range(4):
        yy = y - 0.24 + i * 0.16
        m.tube((x, yy, z + 0.02), (x + s * 0.2, yy + 0.11, z + 0.16), 0.055, "olive", seg=10)
        m.tube((x + s * 0.2, yy + 0.11, z + 0.16), (x + s * 0.205, yy + 0.113, z + 0.163), 0.045, "black", seg=10)


def _mg(m, x, y, z):
    m.cyl(x, y, z, 0.05, 0.2, "framed", seg=8).cbox(x, y, z + 0.2, 0.12, 0.6, 0.15, "black", 0.015)
    m.tube((x, y + 0.3, z + 0.28), (x, y + 1.0, z + 0.28), 0.028, "black", seg=8).tube((x, y + 0.35, z + 0.28), (x, y + 0.65, z + 0.28), 0.045, "black", seg=8)
    m.box(x - 0.16, y, z + 0.14, 0.14, 0.3, 0.2, "olive").box(x, y - 0.36, z + 0.2, 0.2, 0.04, 0.1, "black")


def _sight(m, x, y, z, w=0.42, l=0.5, h=0.38):
    m.cbox(x, y, z, w, l, h, "plain", 0.04, P)
    m.box(x, y + l / 2, z + 0.08, w * 0.8, 0.03, h * 0.66, "black").pane("x", y + l / 2 + 0.03, 1, x, z + 0.1, w * 0.62, h * 0.5, 0.004, 17)


def _bustle(m, x0, x1, y, z, h=0.34, d=0.55):
    """Open rack behind a turret, filled with rolled tarpaulins, boxes and cans."""
    w = x1 - x0
    for zz in (z, z + h):
        m.pipe([(x0, y, zz), (x0, y - d, zz), (x1, y - d, zz), (x1, y, zz)], 0.022, "steel", 5)
    for i in range(6):
        x = x0 + w * i / 5
        m.tube((x, y - d, z), (x, y - d, z + h), 0.016, "steel", seg=4)
    m.box((x0 + x1) / 2, y - d / 2, z - 0.02, w, d, 0.02, "steel", bottom=True)
    m.tube((x0 + 0.1, y - 0.18, z + 0.16), (x0 + w * 0.55, y - 0.18, z + 0.16), 0.15, "tarp", seg=10)
    m.tube((x0 + 0.15, y - 0.4, z + 0.12), (x0 + w * 0.5, y - 0.4, z + 0.12), 0.12, "sandbag", seg=10)
    m.cbox(x0 + w * 0.72, y - 0.28, z, 0.42, 0.4, 0.34, "olive", 0.02)
    m.cbox(x0 + w * 0.92, y - 0.28, z, 0.17, 0.36, 0.44, "olive", 0.03)


def _barrel(m, a, b, r0, r1, evac=0.5, brake=False, sleeve=True):
    """Gun tube with thermal sleeve clamps, fume extractor and muzzle."""
    a, b = Vector(a), Vector(b)
    m.tube(a, b, r0, "plain", r1, 16, P)
    d = (b - a).normalized()
    ln = (b - a).length
    if sleeve:
        for k in (0.12, 0.24, 0.36, 0.64, 0.76, 0.88):
            p = a + d * ln * k
            m.tube(p - d * 0.025, p + d * 0.025, r0 * 1.12, "framed", seg=14)
    if evac:
        p = a + d * ln * evac
        m.tube(p - d * 0.42, p - d * 0.3, r0, "plain", r0 * 1.55, 14, P).tube(p - d * 0.3, p + d * 0.3, r0 * 1.55, "plain", seg=14, mat=P)
        m.tube(p + d * 0.3, p + d * 0.42, r0 * 1.55, "plain", r0, 14, P)
    if brake:
        m.tube(b - d * 0.05, b + d * 0.12, r1 * 1.25, "dark", seg=14)
        for k in range(3):
            q = b + d * (0.16 + k * 0.17)
            m.tube(q, q + d * 0.1, r1 * 1.75, "dark", seg=14).tube(q + d * 0.1, q + d * 0.17, r1 * 1.05, "dark", seg=12)
        b = b + d * 0.66
    else:
        m.tube(b - d * 0.12, b, r1 * 1.22, "dark", seg=14)
    m.tube(b, b + d * 0.004, r1 * 0.72, "black", seg=12)


def driven(fn):
    """Second version of a vehicle whose wheels are objects of their own, for the physics and the assembly line."""
    name = fn.__name__ + "_drive"

    def make():
        m = Model(name)
        m.split = True
        return fn(m)
    REG[name] = make
    REG[fn.__name__] = lambda: fn(None)
    return fn


@driven
def spg(m=None):
    m = m or Model("spg")
    tank_hull(m, skirts=False)
    m.box(0.6, 1.55, 1.46, 1.0, 0.9, 0.05, "grilled")
    for s in (-1, 1):  # travel lock
        m.tube((s * 0.45, 2.75, 1.2), (s * 0.12, 3.1, 1.95), 0.035, "plain", seg=6, mat=P)
    m.part("turret", (0, -1.2, 1.5))
    m.cyl(0, -1.2, 1.47, 1.2, 0.1, "plain", seg=28, mat=P)
    m.hull([(-1.1, 0.85, 1.56), (1.1, 0.85, 1.56), (-1.55, 0.1, 1.56), (1.55, 0.1, 1.56), (-1.55, -3.25, 1.56), (1.55, -3.25, 1.56),
            (-0.95, 0.45, 2.95), (0.95, 0.45, 2.95), (-1.35, -0.2, 3.05), (1.35, -0.2, 3.05), (-1.38, -3.2, 3.05), (1.38, -3.2, 3.05)], "plain", P, 0.05)
    for s in (-1, 1):
        for i in range(3):
            m.cbox(s * 1.5, -0.55 - i * 1.02, 1.75, 0.18, 0.92, 0.72, "plain", 0.04, P)
            m.box(s * 1.6, -0.55 - i * 1.02, 2.2, 0.03, 0.16, 0.05, "steel")
        m.pipe([(s * 1.42, -0.1, 3.0), (s * 1.42, -0.1, 3.12), (s * 1.42, -2.9, 3.12), (s * 1.42, -2.9, 3.0)], 0.018, "steel", 5)
        _smoke(m, s, s * 1.46, 0.2, 2.5)
        m.tube((s * 1.2, -2.95, 3.05), (s * 1.22, -3.15, 5.0), 0.012, "black", seg=4)
        m.box(s * 0.42, -3.26, 1.72, 0.78, 0.05, 1.12, "plain", P).box(s * 0.12, -3.3, 2.3, 0.06, 0.05, 0.2, "steel")
    m.ladder(1.0, -3.36, 1.0, 2.9, 0, -1)
    _cupola(m, 0.72, -1.3, 3.05)
    _cupola(m, -0.72, -1.6, 3.05, 0.32)
    _sight(m, 0.75, -0.35, 3.0, 0.4, 0.45, 0.34)
    _sight(m, -0.75, -0.45, 3.0, 0.3, 0.35, 0.26)
    _mg(m, 0.72, -1.0, 3.22)
    _bustle(m, -1.1, 0.5, -3.28, 2.35, 0.3, 0.4)
    m.part("barrel", (0, 0.6, 2.3))
    m.hull([(x, y, z) for x in (-0.46, 0.46) for y, z in ((0.3, 1.9), (1.05, 1.98), (1.2, 2.3), (1.05, 2.66), (0.3, 2.75))], "plain", P, 0.06)
    m.tube((0, 1.1, 2.33), (0, 2.5, 2.43), 0.2, "plain", 0.17, 16, P)
    _barrel(m, (0, 1.0, 2.32), (0, 6.6, 2.74), 0.125, 0.1, 0.62, True, False)
    return m


@driven
def apc(m=None):
    m = m or Model("apc")
    for s in (-1, 1):
        for i, y in enumerate((-2.5, -1.05, 0.75, 2.2)):
            own_wheel(m, i, s * 1.22, y, 0.58, 0.58, 0.42, lugs=18, hub="plain", mat=P)
            m.tube((s * 0.5, y, 0.58), (s * 1.1, y, 0.58), 0.1, "framed", seg=8)
    m.hull([(-0.55, 2.9, 0.62), (0.55, 2.9, 0.62), (-0.55, -3.3, 0.52), (0.55, -3.3, 0.52), (-1.0, 3.3, 0.9), (1.0, 3.3, 0.9),
            (-0.98, -3.45, 0.95), (0.98, -3.45, 0.95), (-1.0, 3.3, 1.1), (1.0, 3.3, 1.1), (-0.98, -3.45, 1.3), (0.98, -3.45, 1.3)], "plain", P, 0.04)
    m.hull([(-1.38, 3.0, 1.2), (1.38, 3.0, 1.2), (-1.0, 3.42, 1.06), (1.0, 3.42, 1.06), (-1.45, -3.5, 1.2), (1.45, -3.5, 1.2),
            (-1.45, 2.5, 1.42), (1.45, 2.5, 1.42), (-1.5, -3.5, 1.42), (1.5, -3.5, 1.42),
            (-1.08, 1.45, 2.18), (1.08, 1.45, 2.18), (-1.2, -3.38, 2.22), (1.2, -3.38, 2.22)], "plain", P, 0.05)
    for s in (-1, 1):
        for y in (-1.78, 1.47):  # armour over the wheel pairs
            m.cbox(s * 1.47, y, 1.08, 0.08, 2.75, 0.34, "plain", 0.03, P)
        for i in range(5):
            y = -2.9 + i * 0.86
            m.hull([(s * (1.42 + a), y + b * 0.4, 1.46 + a * -0.4 + k * 0.5) if k == 0 else (s * (1.24 + a), y + b * 0.4, 1.98) for a in (0, 0.07) for b in (-1, 1) for k in (0, 1)], "plain", P, 0.02)
        m.ball(s * 1.12, 3.1, 1.32, 0.1, "cream", 10, 8).pipe([(s * 0.96, 3.0, 1.22), (s * 0.96, 3.28, 1.44), (s * 1.28, 3.16, 1.44), (s * 1.28, 2.9, 1.22)], 0.015, "steel", 5)
        m.tube((s * 1.28, 1.9, 1.75), (s * 1.62, 2.1, 1.95), 0.018, "steel", seg=5).box(s * 1.64, 2.1, 1.82, 0.16, 0.04, 0.26, "black")
        m.tube((s * 1.12, -3.1, 2.2), (s * 1.14, -3.3, 4.0), 0.012, "black", seg=4)
        m.box(s * 1.3, -3.53, 1.28, 0.16, 0.04, 0.12, "warn").box(s * 0.72, 3.4, 0.82, 0.1, 0.18, 0.14, "steel")
        m.pane("x", 1.82, 1, s * 0.5, 1.88, 0.56, 0.2, 0.02, 17)
        m.box(s * 0.5, 1.76, 1.84, 0.68, 0.1, 0.32, "framed")
        _smoke(m, s, s * 0.95, 1.0, 2.2)
    m.pipe([(1.42, -0.4, 1.5), (1.5, -1.2, 1.62), (1.5, -2.6, 1.62), (1.42, -2.9, 1.9)], 0.07, "rust", 8)
    m.box(0, -3.5, 0.72, 1.7, 0.1, 1.28, "plain", P)
    for k in (-0.6, 0.6):
        m.box(k, -3.58, 0.75, 0.08, 0.06, 1.1, "steel")
    m.box(0.45, -3.58, 1.05, 0.34, 0.06, 0.5, "plain", P)
    m.cyl(-0.55, 1.15, 2.18, 0.3, 0.06, "plain", seg=16, mat=P).box(0.55, 0.7, 2.18, 0.9, 0.8, 0.04, "grilled")
    for x in (-0.55, 0.55):
        m.cbox(x, -2.6, 2.2, 0.75, 1.0, 0.06, "plain", 0.02, P)
    m.tube((-0.7, -3.75, 1.75), (0.7, -3.75, 1.75), 0.15, "tarp", seg=10)
    m.box(0, 3.4, 1.0, 1.7, 0.05, 0.5, "plain", P)
    m.part("turret", (0, -0.5, 2.18))
    m.cyl(0, -0.5, 2.16, 0.78, 0.08, "plain", seg=24, mat=P)
    m.hull([(-0.5, 0.45, 2.24), (0.5, 0.45, 2.24), (-0.74, -0.1, 2.24), (0.74, -0.1, 2.24), (-0.7, -1.35, 2.24), (0.7, -1.35, 2.24),
            (-0.36, 0.2, 2.72), (0.36, 0.2, 2.72), (-0.56, -1.3, 2.8), (0.56, -1.3, 2.8)], "plain", P, 0.035)
    _sight(m, 0.32, -0.3, 2.74, 0.26, 0.32, 0.26)
    m.cyl(-0.28, -0.75, 2.76, 0.24, 0.07, "plain", seg=16, mat=P)
    m.cbox(0.84, -0.5, 2.36, 0.2, 1.15, 0.3, "plain", 0.03, P)
    for z in (2.43, 2.58):
        m.tube((0.84, 0.08, z), (0.84, 0.1, z), 0.06, "black", seg=10)
    m.part("barrel", (0, 0.4, 2.45))
    m.cbox(0, 0.42, 2.32, 0.34, 0.4, 0.28, "plain", 0.04, P)
    m.tube((0, 0.6, 2.46), (0, 1.2, 2.47), 0.075, "dark", 0.06, 12).tube((0, 1.2, 2.47), (0, 2.6, 2.5), 0.042, "dark", 0.036, 10)
    m.tube((0, 2.5, 2.5), (0, 2.72, 2.505), 0.062, "black", seg=10).tube((0.2, 0.55, 2.42), (0.2, 0.95, 2.43), 0.025, "black", seg=8)
    return m


@driven
def howitzer(m=None):
    m = m or Model("howitzer")
    for s in (-1, 1):
        own_wheel(m, 0, s * 1.02, 0, 0.6, 0.6, 0.34, lugs=16, hub="plain", mat=P)
        m.hull([(s * (0.28 + a), -0.2, 0.52 + b) for a in (0, 0.18) for b in (0, 0.2)] + [(s * (0.95 + a), -4.2, 0.2 + b) for a in (0, 0.14) for b in (0, 0.16)], "plain", P, 0.02)
        m.hull([(s * 0.75, -4.25, 0.0), (s * 1.3, -4.25, 0.0), (s * 0.75, -4.3, 0.55), (s * 1.3, -4.3, 0.55), (s * 0.75, -4.36, 0.0), (s * 1.3, -4.36, 0.0)], "plain", P, 0.015)
        m.pipe([(s * 0.75, -2.6, 0.5), (s * 0.75, -2.6, 0.68), (s * 0.85, -3.2, 0.62), (s * 0.85, -3.2, 0.42)], 0.02, "steel", 5)
        # shield in two halves with ribs
        m.hull([(s * 0.24, 0.62, 0.7), (s * 1.28, 0.5, 0.7), (s * 1.28, 0.5, 1.2), (s * 0.24, 0.3, 1.95), (s * 0.92, 0.22, 1.95),
                (s * 0.24, 0.65, 0.7), (s * 1.28, 0.53, 0.7), (s * 1.28, 0.53, 1.2), (s * 0.24, 0.33, 1.95), (s * 0.92, 0.25, 1.95)], "plain", P, 0.008)
        m.tube((s * 0.62, 0.5, 0.75), (s * 0.58, 0.22, 1.9), 0.025, "plain", seg=5, mat=P)
        m.tube((s * 0.2, 0.1, 0.75), (s * 0.2, 0.75, 1.32), 0.07, "plain", seg=10, mat=P)
        m.tube((s * 0.2, 0.5, 1.1), (s * 0.2, 0.9, 1.45), 0.045, "steell", seg=10)
    m.cbox(0, 0, 0.45, 1.5, 0.7, 0.42, "plain", 0.06, P).tube((-0.9, 0, 0.6), (0.9, 0, 0.6), 0.09, "framed", seg=10)
    for s, y in ((-1, -0.35), (-1, -0.75)):
        m.tube((s * 0.5, y, 1.15), (s * 0.56, y, 1.15), 0.16, "steel", seg=14).tube((s * 0.4, y, 1.15), (s * 0.5, y, 1.15), 0.03, "steel", seg=6)
    m.part("barrel", (0, 0, 1.2))
    d = Vector((0, 5.6, 0.6)).normalized()
    m.hull([(x, y, z + y * 0.107) for x in (-0.2, 0.2) for y in (-1.0, 2.3) for z in (1.02, 1.22)], "plain", P, 0.03)
    m.cbox(0, -1.05, 1.1, 0.46, 0.5, 0.46, "steel", 0.04).box(0.28, -1.05, 1.24, 0.12, 0.12, 0.2, "steell")
    for x in (-0.12, 0.12):
        m.tube((x, -0.5, 1.02), (x, 2.5, 1.02 + 3 * 0.107), 0.06, "steell", seg=10)
        m.tube((x, -0.6, 1.0), (x, 0.9, 1.0 + 1.5 * 0.107), 0.08, "plain", seg=10, mat=P)
    m.tube((0, -0.3, 1.58), (0, 1.9, 1.58 + 2.2 * 0.107), 0.085, "plain", seg=12, mat=P)
    for k in (-0.2, 0.7, 1.6):
        m.box(0, k, 1.15 + k * 0.107, 0.36, 0.08, 0.5, "plain", P)
    a = Vector((0, -0.9, 1.33))
    _barrel(m, a, a + d * 5.6, 0.135, 0.095, 0, True, False)
    m.cbox(-0.36, -0.45, 1.5, 0.12, 0.2, 0.3, "framed", 0.02)
    return m


# =================================================================== wheeled ==
def _cab(m, c, mat="body"):
    """Cab-over truck cab."""
    m.hull([(-1.16, 2.2, 0.78), (1.16, 2.2, 0.78), (-1.14, 4.02, 0.62), (1.14, 4.02, 0.62), (-1.16, 2.2, 2.2), (1.16, 2.2, 2.2),
            (-1.14, 4.1, 1.62), (1.14, 4.1, 1.62), (-1.02, 2.28, 2.82), (1.02, 2.28, 2.82), (-1.0, 3.72, 2.8), (1.0, 3.72, 2.8)], c, mat, 0.06)
    m.quad((1.0, 4.13, 1.68), (-1.0, 4.13, 1.68), (-0.9, 3.78, 2.62), (0.9, 3.78, 2.62), "blue", "glass", panes=2 * 16 + 1)
    for s in (-1, 1):
        q = [(s * 1.175, 3.0, 1.65), (s * 1.175, 3.92, 1.65), (s * 1.06, 3.62, 2.55), (s * 1.06, 3.0, 2.55)]
        if s < 0:
            q = [q[1], q[0], q[3], q[2]]
        m.quad(*q, "blue", "glass", panes=17)
        m.box(s * 1.17, 2.6, 1.0, 0.02, 0.03, 1.6, "black").box(s * 1.18, 2.72, 1.5, 0.03, 0.16, 0.05, "black")
        m.box(s * 0.86, 4.1, 0.86, 0.34, 0.05, 0.2, "framed").box(s * 0.9, 4.13, 0.89, 0.22, 0.03, 0.14, "cream")
        m.tube((s * 1.15, 3.95, 2.3), (s * 1.4, 4.05, 2.3), 0.018, "black", seg=5).box(s * 1.42, 4.05, 1.85, 0.2, 0.06, 0.5, "black")
        m.box(s * 1.12, 2.95, 0.5, 0.14, 0.6, 0.06, "grilled").box(s * 1.15, 3.9, 1.25, 0.05, 0.12, 0.1, "orange")
    m.box(0, 4.08, 1.0, 1.35, 0.05, 0.52, "grilled").box(0, 4.14, 0.42, 2.32, 0.2, 0.3, "framed").box(0, 4.25, 0.5, 0.5, 0.02, 0.13, "frame")
    for k in (-0.45, 0.35):
        m.tube((k, 4.12, 1.66), (k + 0.4, 3.98, 2.1), 0.012, "black", seg=4)
    for k in (-0.7, 0, 0.7):
        m.box(k, 3.6, 2.82, 0.14, 0.08, 0.05, "orange")


def _truck_base(m, hub="grey"):
    for s in (-1, 1):
        m.box(s * 0.42, -0.4, 0.62, 0.12, 7.2, 0.26, "framed", bottom=True)
        own_wheel(m, 2, s * 0.98, 3.15, 0.52, 0.52, 0.34, hub=hub, lugs=16)
        for i, y in enumerate((-2.9, -1.6)):
            own_wheel(m, i, s * 0.94, y, 0.52, 0.52, 0.46, hub=hub, lugs=16)
            m.box(s * 0.95, y, 1.08, 0.5, 1.15, 0.03, "black", bottom=True)
        m.box(s * 0.95, -3.62, 0.4, 0.5, 0.03, 0.55, "rubber").box(s * 0.85, -4.18, 0.7, 0.36, 0.05, 0.12, "warn")
        for y in (-1.6, -2.9, 3.15):
            m.tube((0, y, 0.52), (s * 0.9, y, 0.52), 0.07, "framed", seg=8)
    m.tube((1.0, 0.25, 0.78), (1.0, 1.55, 0.78), 0.3, "steell", seg=14).tube((1.0, 0.5, 0.78), (1.0, 0.56, 0.78), 0.31, "black", seg=14).tube((1.0, 1.25, 0.78), (1.0, 1.31, 0.78), 0.31, "black", seg=14)
    m.cbox(-1.0, 0.9, 0.52, 0.4, 1.0, 0.5, "framed", 0.04)
    m.tube((-0.95, 2.02, 0.7), (-0.95, 2.02, 2.7), 0.07, "steel", seg=8).tube((0.5, 1.98, 1.0), (0.5, 1.98, 1.9), 0.42, "rubber", seg=16)
    m.box(0, -4.2, 0.5, 2.2, 0.08, 0.14, "framed", bottom=True)


@driven
def truck(m=None):
    m = m or Model("truck")
    _truck_base(m, "olive")
    _cab(m, "olive")
    m.box(0, -1.2, 0.98, 2.44, 6.0, 0.12, "woodd", bottom=True)
    for s in (-1, 1):
        m.box(s * 1.2, -1.2, 1.1, 0.05, 6.0, 0.55, "wood", bottom=True)
        for i in range(7):
            m.box(s * 1.24, -4.1 + i * 0.97, 0.95, 0.05, 0.09, 0.75, "olive", bottom=True)
        for i in range(12):
            m.tube((s * 1.23, -4.0 + i * 0.5, 1.75), (s * 1.25, -3.85 + i * 0.5, 1.45), 0.008, "cream", seg=3)
    # tarpaulin, sagging between five bows
    prof = [(-1.21, 1.6), (-1.2, 2.45), (-1.02, 2.85), (-0.55, 3.08), (0, 3.14), (0.55, 3.08), (1.02, 2.85), (1.2, 2.45), (1.21, 1.6)]
    n = 16
    for i in range(n):
        y0, y1 = -4.2 + 6.0 * i / n, -4.2 + 6.0 * (i + 1) / n
        k0, k1 = (1 - 0.022 * abs(math.sin(math.pi * 4 * j / n)) for j in (i, i + 1))
        for (xa, za), (xb, zb) in zip(prof, prof[1:]):
            m._face([(xa * k0, y0, za * k0), (xb * k0, y0, zb * k0), (xb * k1, y1, zb * k1), (xa * k1, y1, za * k1)][::-1], "tarp")
    m._face([(x, -4.2, z) for x, z in prof][::-1], "tarp")
    m._face([(x, 1.8, z) for x, z in prof], "tarp")
    m.box(0, -4.22, 1.1, 2.4, 0.05, 0.55, "wood")
    return m


@model
def supply_truck():
    m = Model("supply_truck")
    _truck_base(m)
    _cab(m, "signal")
    m.box(0, -1.2, 0.95, 2.4, 6, 0.14, "framed", bottom=True).box(0, -1.2, 1.1, 2.44, 6.0, 2.25, "white")
    for s in (-1, 1):
        for yy in (-4.2, 1.8):
            m.box(s * 1.2, yy, 1.05, 0.08, 0.08, 2.34, "galv")
        m.box(s * 1.2, -1.2, 3.32, 0.08, 6.06, 0.07, "galv").box(s * 1.2, -1.2, 1.05, 0.08, 6.06, 0.1, "galv")
        m.tube((s * 0.2, -4.24, 1.15), (s * 0.2, -4.24, 3.3), 0.02, "galv", seg=5)
    m.box(0, -4.21, 1.15, 0.02, 0.03, 2.15, "black")
    return m


@model
def car():
    m = Model("car")
    m.hull([(-0.82, -2.12, 0.34), (0.82, -2.12, 0.34), (-0.82, 2.08, 0.32), (0.82, 2.08, 0.32), (-0.89, -1.9, 0.62), (0.89, -1.9, 0.62),
            (-0.89, 1.8, 0.58), (0.89, 1.8, 0.58), (-0.8, -2.1, 0.92), (0.8, -2.1, 0.92), (-0.84, 0.95, 0.94), (0.84, 0.95, 0.94), (-0.74, 2.02, 0.74), (0.74, 2.02, 0.74)], "smooth", P, 0.05)
    m.hull([(-0.8, -1.65, 0.88), (0.8, -1.65, 0.88), (-0.8, 0.95, 0.9), (0.8, 0.95, 0.9), (-0.6, -1.0, 1.42), (0.6, -1.0, 1.42), (-0.6, 0.15, 1.44), (0.6, 0.15, 1.44)], "black", "body", 0.02)
    m.hull([(-0.62, -1.05, 1.4), (0.62, -1.05, 1.4), (-0.62, 0.18, 1.42), (0.62, 0.18, 1.42), (-0.56, -0.95, 1.47), (0.56, -0.95, 1.47), (-0.56, 0.1, 1.48), (0.56, 0.1, 1.48)], "smooth", P, 0.015)
    m.quad((0.7, 0.93, 0.95), (-0.7, 0.93, 0.95), (-0.55, 0.23, 1.39), (0.55, 0.23, 1.39), "blue", "glass", panes=17)
    m.quad((-0.7, -1.63, 0.95), (0.7, -1.63, 0.95), (0.55, -1.07, 1.37), (-0.55, -1.07, 1.37), "blue", "glass", panes=17)
    for s in (-1, 1):
        q = [(s * 0.81, -1.3, 0.96), (s * 0.81, 0.65, 0.96), (s * 0.625, 0.1, 1.38), (s * 0.625, -0.95, 1.36)]
        m.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=2 * 16 + 1)
        for y in (-1.32, 1.32):
            m.tube((s * 0.6, y, 0.34), (s * 0.9, y, 0.34), 0.4, "black", seg=16)
            m.wheel(s * 0.8, y, 0.33, 0.32, 0.22, hub="steell")
        m.box(s * 0.6, 2.04, 0.58, 0.36, 0.08, 0.13, "cream").box(s * 0.64, -2.1, 0.7, 0.3, 0.05, 0.12, "warn")
        m.box(s * 0.92, 0.6, 0.95, 0.16, 0.1, 0.1, "black")
    m.box(0, 2.06, 0.4, 0.7, 0.06, 0.16, "black").box(0, 2.1, 0.48, 0.42, 0.02, 0.09, "frame").box(0, -2.12, 0.55, 0.42, 0.02, 0.09, "frame")
    return m


# ===================================================================== rails ==
def _bogie(m, y, r=0.43, d=0.85):
    for s in (-1, 1):
        for k in (-d, d):
            m.tube((s * 0.62, y + k, r + 0.07), (s * 0.74, y + k, r + 0.07), r, "steel", seg=18).tube((s * 0.58, y + k, r + 0.07), (s * 0.62, y + k, r + 0.07), r * 1.08, "steel", seg=18)
            m.cbox(s * 0.92, y + k, r - 0.07, 0.2, 0.28, 0.28, "framed", 0.04)
        m.hull([(s * (0.84 + a), y + b, z) for a in (0, 0.12) for b, z in ((-d - 0.3, 0.62), (-d - 0.3, 0.74), (-0.35, 0.4), (0.35, 0.4), (d + 0.3, 0.62), (d + 0.3, 0.74), (0.3, 0.84), (-0.3, 0.84))], "framed")
        for k in (-0.15, 0, 0.15):
            m.tube((s * 0.98, y + k, 0.45), (s * 0.98, y + k, 0.74), 0.06, "rust", seg=8)
    for k in (-d, d):
        m.tube((-0.62, y + k, r + 0.07), (0.62, y + k, r + 0.07), 0.08, "steel", seg=8)
    m.box(0, y, 0.6, 1.7, 0.5, 0.26, "framed", bottom=True)


def _ends(m, l, w=2.7):
    for s in (-1, 1):
        for k in (-0.88, 0.88):
            m.tube((k, s * l, 1.02), (k, s * (l + 0.32), 1.02), 0.09, "framed", seg=10).tube((k, s * (l + 0.32), 1.02), (k, s * (l + 0.37), 1.02), 0.2, "steel", seg=14)
        m.box(0, s * (l + 0.15), 0.9, 0.2, 0.4, 0.16, "steel", bottom=True)
        m.pipe([(0.35, s * (l + 0.02), 0.85), (0.35, s * (l + 0.25), 0.6), (0.2, s * (l + 0.35), 0.55)], 0.03, "black", 6)


@model
def locomotive():
    m = Model("locomotive")
    for y in (-3.7, 3.7):
        _bogie(m, y, 0.48, 0.95)
    _ends(m, 6.6)
    m.box(0, 0, 1.0, 2.8, 13.2, 0.28, "framed", bottom=True)
    m.cbox(0, 0, 0.42, 2.0, 3.2, 0.6, "framed", 0.12)
    # cab
    m.hull([(x, y, z) for x in (-1.4, 1.4) for y, z in ((3.7, 1.28), (6.3, 1.28), (6.42, 2.4), (6.05, 3.5), (3.7, 3.6))] + [(x, y, 3.9) for x in (-1.0, 1.0) for y in (3.8, 5.8)], "signal", "body", 0.07)
    m.box(0, 5.1, 1.62, 2.86, 2.75, 0.26, "cream")
    m.quad((1.15, 6.46, 2.5), (-1.15, 6.46, 2.5), (-1.1, 6.12, 3.4), (1.1, 6.12, 3.4), "blue", "glass", panes=2 * 16 + 1)
    for s in (-1, 1):
        m.windows("y", s * 1.4, 4.0, 5.9, 2.5, 0.85, 2, out=s, gap=0.2)
        m.box(s * 0.95, 6.36, 1.75, 0.36, 0.14, 0.22, "framed")
        m.lampbox(s * 0.95, 6.48, 1.79, 0.24, 0.06, 0.14)
        m.rail([(s * 1.36, -6.5, 1.28), (s * 1.36, 3.6, 1.28)], 0.95, "cream")
        m.ladder(s * 1.42, 3.3, 0.35, 1.3, s, 0)
        m.ladder(s * 1.42, -6.2, 0.35, 1.3, s, 0)
    # hood with grilles, doors, fans and exhaust
    m.cbox(0, -1.45, 1.28, 1.9, 10.1, 2.05, "signal", 0.12)
    for s in (-1, 1):
        m.box(s * 0.95, -1.45, 1.7, 0.03, 10.0, 0.22, "cream")
        for i in range(9):
            m.box(s * 0.96, -5.9 + i * 1.1, 2.05, 0.03, 0.95, 1.05, "grille" if i in (0, 1, 5, 6) else "signal")
            m.box(s * 0.985, -5.55 + i * 1.1, 2.5, 0.02, 0.05, 0.14, "steel")
    for y in (-5.3, -3.7, 1.6):
        m.cyl(0, y, 3.33, 0.62, 0.14, "steel", seg=20).cyl(0, y, 3.47, 0.56, 0.02, "grilled", seg=20)
    m.box(0, -1.2, 3.33, 0.5, 1.3, 0.3, "framed").box(0, -1.2, 3.63, 0.3, 1.0, 0.02, "black")
    m.cyl(0.5, 5.0, 3.9, 0.06, 0.2, "brass", seg=8).tube((0.3, 5.2, 4.0), (0.3, 5.75, 4.0), 0.05, "brass", 0.1, 8)
    for s in (-1, 1):
        m.box(0, s * 6.62, 0.72, 2.6, 0.08, 0.5, "warn")
        for k in range(4):
            m.hull([(-1.1 + k * 0.6 + a, s * 6.665, z) for a, z in ((0, 0.74), (0.22, 0.74), (0.45, 1.2), (0.23, 1.2))] + [(-1.1 + k * 0.6 + a, s * 6.675, z) for a, z in ((0, 0.74), (0.22, 0.74), (0.45, 1.2), (0.23, 1.2))], "cream")
    return m


@model
def flatcar():
    m = Model("flatcar")
    for y in (-4, 4):
        _bogie(m, y)
    _ends(m, 5.8)
    m.box(0, 0, 1.02, 2.75, 11.6, 0.2, "framed", bottom=True, top="woodd")
    for s in (-1, 1):
        m.box(s * 1.36, 0, 0.86, 0.1, 11.6, 0.36, "rust", bottom=True)
        for i in range(8):
            m.box(s * 1.43, -5.2 + i * 1.49, 0.88, 0.1, 0.14, 0.3, "framed").box(s * 1.43, -5.2 + i * 1.49, 1.18, 0.07, 0.1, 0.42, "steel")
    for y in (-2.2, 0, 2.2):
        m.box(0, y, 0.72, 2.4, 0.14, 0.3, "framed", bottom=True)
    m.tube((-0.5, -1.2, 0.72), (-0.5, 1.0, 0.72), 0.2, "black", seg=12)
    return m


@model
def boxcar():
    m = Model("boxcar")
    for y in (-4, 4):
        _bogie(m, y)
    _ends(m, 5.8)
    m.box(0, 0, 0.95, 2.75, 11.6, 0.2, "framed", bottom=True).box(0, 0, 1.15, 2.66, 11.4, 2.45, "7a4234", bottom=True)
    prof = [(-1.4, 3.58), (-1.05, 3.8), (-0.4, 3.94), (0.4, 3.94), (1.05, 3.8), (1.4, 3.58)]
    for (xa, za), (xb, zb) in zip(prof, prof[1:]):
        m.quad((xa, -5.78, za), (xb, -5.78, zb), (xb, 5.78, zb), (xa, 5.78, za), "roof")
    for s in (-1, 1):
        m._face([(x, s * 5.72, z) for x, z in (prof if s < 0 else prof[::-1])][::-1] if s < 0 else [(x, s * 5.72, z) for x, z in prof], "7a4234")
        for i in range(9):
            y = -5.62 + i * 1.405
            if abs(y) > 1.45:
                m.box(s * 1.35, y, 1.15, 0.07, 0.11, 2.45, "6b382c")
        m.box(s * 1.39, 0.25, 1.22, 0.07, 2.5, 2.3, "824a3a").box(s * 1.42, 0, 3.5, 0.1, 5.4, 0.08, "steel").box(s * 1.42, 0, 1.12, 0.1, 5.4, 0.08, "steel")
        for k in (-0.7, 0.25, 1.2):
            m.box(s * 1.43, k, 1.25, 0.03, 0.07, 2.2, "6b382c")
        m.box(s * 1.45, 1.35, 2.1, 0.05, 0.08, 0.4, "steel").ladder(s * 1.44, -5.4, 1.0, 3.6, s, 0)
        m.box(s * 1.37, -3.0, 2.3, 0.02, 1.3, 0.5, "cream")
    m.box(0, 0, 3.96, 0.5, 11.4, 0.05, "grille", bottom=True)
    return m


# ===================================================================== ships ==
def _ship(m, L, B, H, boot="hullred"):
    """Smooth hull from lofted sections, bow at +Y. Waterline at z=0."""
    N = 24
    secs = []
    for i in range(N + 1):
        t = i / N
        y = -L / 2 + L * t
        w = B / 2 * (0.88 + 0.12 * min(1, t * 4)) * (1 if t < 0.5 else max(0.012, 1 - ((t - 0.5) / 0.5) ** 2.2))
        h = H * (1 + 0.5 * max(0, (t - 0.42) / 0.58) ** 1.7)
        k = max(0, (t - 0.55) / 0.45)
        rake = L * 0.085 * k ** 3
        low = 1 - 0.45 * k ** 1.5
        secs.append([Vector(p) for p in ((-w, y, h), (-w * (0.97 - 0.12 * k), y - rake * 0.45, h * 0.5), (-w * 0.9 * low, y - rake * 0.9, 0.22),
                                         (-w * 0.74 * low, y - rake, -0.8), (0, y - rake * 1.05, -1.5), (w * 0.74 * low, y - rake, -0.8),
                                         (w * 0.9 * low, y - rake * 0.9, 0.22), (w * (0.97 - 0.12 * k), y - rake * 0.45, h * 0.5), (w, y, h))])
    nr = []
    for i in range(N + 1):
        row = []
        for k in range(9):
            du = secs[min(i + 1, N)][k] - secs[max(i - 1, 0)][k]
            dv = secs[i][min(k + 1, 8)] - secs[i][max(k - 1, 0)]
            row.append((-du.cross(dv)).normalized() if du.cross(dv).length > 1e-6 else Vector((0, 1, 0)))
        nr.append(row)
    for i in range(N):
        a, b, na, nb = secs[i], secs[i + 1], nr[i], nr[i + 1]
        for k in range(8):
            c, mat = ("plain", P) if k in (0, 1, 6, 7) else (boot, "body")
            m._face([b[k], b[k + 1], a[k + 1], a[k]], c, mat, nrm=[-n if n.dot(Vector((1 if k > 3 else -1, 0, 0))) < -0.3 else n for n in (nb[k], nb[k + 1], na[k + 1], na[k])])
        m._face([b[8], b[0], a[0], a[8]], "deck")
        for s, k in ((-1, 0), (1, 8)):  # toe rail
            m.tube(a[k], b[k], 0.045, "plain", seg=4, mat=P, caps=False)
    m._face(secs[0], "plain", P)
    return secs


def _deckrail(m, secs, i0, i1, s, c="navy"):
    k = 0 if s < 0 else 8
    m.rail([tuple(secs[i][k] - Vector((s * 0.1, 0, 0))) for i in range(i0, i1 + 1)], 0.95, c, posts=True)


def _anchor(m, x, y, z, s):
    m.box(x, y, z, 0.1, 0.5, 0.12, "steel", bottom=True).box(x, y, z + 0.1, 0.1, 0.1, 0.5, "steel")


def _raft(m, x, y, z):
    m.tube((x, y - 0.5, z + 0.3), (x, y + 0.5, z + 0.3), 0.28, "frame", seg=12)
    for k in (-0.3, 0.3):
        m.tube((x, y + k - 0.03, z + 0.3), (x, y + k + 0.03, z + 0.3), 0.29, "framed", seg=12)
        m.box(x, y + k, z, 0.5, 0.08, 0.1, "navy")


def _rhib(m, x, y, z):
    for s in (-1, 1):
        m.pipe([(x + s * 0.75, y - 1.9, z + 0.4), (x + s * 0.75, y + 1.1, z + 0.4), (x + s * 0.3, y + 2.1, z + 0.55), (x, y + 2.3, z + 0.6)], 0.24, "orange", 8)
    m.hull([(x - 0.7, y - 1.8, z + 0.3), (x + 0.7, y - 1.8, z + 0.3), (x - 0.6, y + 1.2, z + 0.3), (x + 0.6, y + 1.2, z + 0.3), (x, y - 1.8, z - 0.1), (x, y + 1.6, z), (x, y + 2.1, z + 0.35)], "framed")
    m.cbox(x, y - 0.2, z + 0.3, 0.5, 0.6, 0.6, "framed", 0.05).box(x, y - 2.0, z + 0.3, 0.4, 0.3, 0.6, "black")


def _gun(m, x, y, z, s=1.0):
    """Naval gun house (turret part) and barrel part."""
    m.part("turret", (0, y, z)).cyl(x, y, z - 0.25, 1.05 * s, 0.3, "navy", seg=24)
    m.hull([(x + a * s, y + b * s, z + c * s) for a0, b, c in ((0.82, -1.0, 0.05), (0.82, 0.75, 0.05), (0.5, 1.15, 0.35), (0.62, -0.95, 1.25), (0.42, 0.45, 1.2)) for a in (-a0, a0)], "plain", P, 0.05)
    m.box(x + 0.35 * s, y - 0.3 * s, z + 1.2 * s, 0.3 * s, 0.3 * s, 0.1, "navy")
    m.part("barrel", (0, y + 0.7 * s, z + 0.72 * s))
    m.cbox(x, y + 0.85 * s, z + 0.5 * s, 0.4 * s, 0.6 * s, 0.45 * s, "plain", 0.05, P)
    m.tube((x, y + 1.1 * s, z + 0.72 * s), (x, y + 2.0 * s, z + 0.76 * s), 0.12 * s, "navy", 0.1 * s, 12)
    m.tube((x, y + 2.0 * s, z + 0.76 * s), (x, y + 3.9 * s, z + 0.86 * s), 0.075 * s, "dark", 0.06 * s, 12).part("body")


@model
def patrol_boat():
    m = Model("patrol_boat", ao_ground=False)
    secs = _ship(m, 20, 5, 1.5)
    m.hull([(-1.75, -3.9, 1.5), (1.75, -3.9, 1.5), (-1.65, 3.4, 1.6), (1.65, 3.4, 1.6), (-1.6, -3.7, 3.35), (1.6, -3.7, 3.35), (-1.4, 2.2, 3.4), (1.4, 2.2, 3.4)], "plain", P, 0.05)
    m.hull([(-1.45, -1.9, 3.4), (1.45, -1.9, 3.4), (-1.3, 1.7, 3.4), (1.3, 1.7, 3.4), (-1.4, -1.8, 4.2), (1.4, -1.8, 4.2), (-1.3, 1.75, 4.2), (1.3, 1.75, 4.2), (-1.2, -1.7, 5.1), (1.2, -1.7, 5.1), (-1.05, 1.0, 5.1), (1.05, 1.0, 5.1)], "plain", P, 0.04)
    m.quad((1.15, 1.72, 4.28), (-1.15, 1.72, 4.28), (-0.98, 1.1, 4.95), (0.98, 1.1, 4.95), "blue", "glass", panes=5 * 16 + 1)
    for s in (-1, 1):
        q = [(s * 1.41, -1.5, 4.28), (s * 1.33, 1.5, 4.28), (s * 1.13, 0.95, 4.95), (s * 1.26, -1.5, 4.95)]
        m.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=4 * 16 + 1)
        for y in (-2.9, -1.4, 0.2, 1.7):
            m.tube((s * 1.6, y, 2.6), (s * 1.66, y, 2.6), 0.16, "framed", seg=14)
        _deckrail(m, secs, 1, 21, s)
        _raft(m, s * 2.0, -3.4, 1.55)
        m.box(s * 1.72, -0.5, 1.6, 0.06, 0.7, 1.5, "navy")
        _anchor(m, secs[20][0 if s < 0 else 8].x * 0.96, secs[20][0].y, 1.35, s)
    m.rail([(-1.15, -1.6, 5.1), (1.15, -1.6, 5.1), (1.0, 0.9, 5.1), (-1.0, 0.9, 5.1), (-1.15, -1.6, 5.1)], 0.7, "navy")
    m.truss((0, -1.0, 5.1), (0, -1.0, 8.2), 0.5, "navy").box(0, -1.0, 6.6, 2.2, 0.1, 0.1, "navy", bottom=True).ball(0, -0.2, 5.75, 0.5, "frame", 16, 12).cyl(0, -0.2, 5.1, 0.25, 0.4, "navy", seg=12)
    m.box(0, -0.8, 7.5, 1.5, 0.14, 0.2, "framed", bottom=True)
    for x in (-0.95, -0.5, 0.5, 0.95):
        m.tube((x, -1.0, 6.7), (x, -1.0, 8.0 + abs(x)), 0.014, "black", seg=4)
    m.cbox(0, -3.0, 3.35, 1.3, 1.0, 1.0, "plain", 0.06, P).box(0, -3.0, 4.35, 0.9, 0.7, 0.05, "black")
    _rhib(m, 0, -6.6, 1.65)
    m.pipe([(1.7, -5.0, 1.5), (1.7, -5.0, 3.6), (0.6, -6.0, 4.3)], 0.1, "navy", 8)
    m.cyl(0, 7.6, 2.0, 0.22, 0.3, "steel", seg=12)
    _gun(m, 0, 5.0, 1.95, 0.8)
    return m


@model
def corvette():
    m = Model("corvette", ao_ground=False)
    secs = _ship(m, 34, 7.2, 2.2)
    # superstructure with sloped sides
    m.hull([(-3.3, -6.6, 2.15), (3.3, -6.6, 2.15), (-3.05, 5.6, 2.3), (3.05, 5.6, 2.3), (-2.75, -6.4, 4.7), (2.75, -6.4, 4.7), (-2.45, 4.2, 4.8), (2.45, 4.2, 4.8)], "plain", P, 0.06)
    m.hull([(-2.5, -0.9, 4.75), (2.5, -0.9, 4.75), (-2.25, 3.6, 4.75), (2.25, 3.6, 4.75), (-2.35, -0.8, 5.7), (2.35, -0.8, 5.7), (-2.2, 3.75, 5.7), (2.2, 3.75, 5.7),
            (-2.05, -0.7, 6.9), (2.05, -0.7, 6.9), (-1.8, 2.7, 6.9), (1.8, 2.7, 6.9)], "plain", P, 0.05)
    m.quad((2.0, 3.74, 5.78), (-2.0, 3.74, 5.78), (-1.72, 2.86, 6.75), (1.72, 2.86, 6.75), "blue", "glass", panes=8 * 16 + 1)
    for s in (-1, 1):
        q = [(s * 2.36, 0.6, 5.78), (s * 2.24, 3.4, 5.78), (s * 1.88, 2.65, 6.75), (s * 2.03, 0.6, 6.75)]
        m.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=4 * 16 + 1)
        m.box(s * 2.7, 2.9, 4.75, 0.9, 1.6, 0.1, "deck", bottom=True).rail([(s * 2.3, 2.1, 4.85), (s * 3.1, 2.1, 4.85), (s * 3.1, 3.7, 4.85), (s * 2.3, 3.7, 4.85)], 0.9, "navy")
        _deckrail(m, secs, 1, 6, s)
        _deckrail(m, secs, 17, 23, s)
        for y in (-4.6, -3.2):
            _raft(m, s * 2.2, y, 4.75)
        for y in (-5.2, -2.6, 0.0, 2.6):
            m.tube((s * 3.02, y, 3.5), (s * 3.1, y, 3.5), 0.16, "framed", seg=12)
        m.cbox(s * 3.06, -3.8, 2.25, 0.16, 1.5, 1.7, "plain", 0.03, P)
        _anchor(m, secs[22][0 if s < 0 else 8].x * 0.96, secs[22][0].y - 0.3, 2.2, s)
        for k in range(3):  # decoy launchers
            m.tube((s * 1.9, 4.0 - k * 0.22, 4.85), (s * 2.3, 4.15 - k * 0.22, 5.35), 0.09, "framed", seg=8)
        # missile canisters, crossed
        for i in range(2):
            m.box(s * 0.75, -1.75 - i * 0.75, 4.78, 1.9, 0.12, 0.24, "navy")
            for k in (-1, 1):
                a, b = Vector((s * 0.15, -1.75 - i * 0.75 + k * 0.19, 5.15)), Vector((s * 2.15, -1.75 - i * 0.75 + k * 0.19, 5.75))
                m.tube(a, b, 0.17, "navy", seg=12).tube(b, b + (b - a).normalized() * 0.03, 0.15, "framed", seg=12)
    # integrated mast with radar and aerials
    m.hull([(a * 1.05, b, 6.9) for a in (-1, 1) for b in (-0.5, 1.3)] + [(a * 0.42, b, 10.2) for a in (-1, 1) for b in (-0.1, 0.65)], "plain", P, 0.05)
    for s in (-1, 1):
        m.cbox(s * 0.82, 0.4, 8.0, 0.12, 0.9, 0.9, "navy", 0.03).box(s * 1.1, 0.3, 9.3, 1.5, 0.12, 0.1, "navy", bottom=True)
        for k in (0.9, 1.4, 1.8):
            m.tube((s * k, 0.3, 9.3), (s * k, 0.3, 10.2 + k * 0.5), 0.016, "black", seg=4)
    m.cyl(0, 0.3, 10.2, 0.18, 0.8, "navy", seg=10).tube((0, 0.3, 11.0), (0, 0.3, 13.0), 0.03, "navy", seg=6)
    m.part("dish", (0, 0, 11.2)).hull([(a * 1.25, y, z) for a in (-1, 1) for y, z in ((0.12, 11.0), (0.22, 11.35), (0.12, 11.7), (0.02, 11.05), (0.1, 11.68))], "framed", "body", 0.02).part("body")
    for s in (-1, 1):
        m.cyl(s * 1.45, -0.1, 6.9, 0.2, 0.35, "navy", seg=10).ball(s * 1.45, -0.1, 7.6, 0.45, "frame", 16, 12)
    # funnel, close-in gun, hangar edge, flight deck
    m.hull([(-1.25, -5.9, 4.75), (1.25, -5.9, 4.75), (-1.25, -3.7, 4.75), (1.25, -3.7, 4.75), (-0.9, -5.6, 6.7), (0.9, -5.6, 6.7), (-0.9, -4.1, 6.7), (0.9, -4.1, 6.7)], "plain", P, 0.05)
    m.box(0, -4.85, 6.7, 1.4, 1.2, 0.08, "black")
    for k in (-0.35, 0.35):
        m.cyl(k, -4.85, 6.7, 0.24, 0.35, "dark", seg=12)
    for s in (-1, 1):
        m.box(s * 1.12, -4.8, 5.2, 0.05, 1.1, 0.8, "grilled")
    m.wbox("x", -6.5, -1, 0, 0, 2.3, 4.0, 0.08, 2.2, "roller")
    m.box(0, -11.6, 2.22, 5.9, 8.6, 0.05, "deck", top="slabd")
    for a, b in (((-1.2, -13.4), (-1.2, -9.8)), ((1.2, -13.4), (1.2, -9.8)), ((-1.2, -11.6), (1.2, -11.6))):
        m.mark(a[0], a[1], b[0], b[1], 2.29, "frame", 0.35)
    ring = [(2.5 * math.cos(t), -11.6 + 2.5 * math.sin(t)) for t in (2 * math.pi * i / 28 for i in range(29))]
    for a, b in zip(ring, ring[1:]):
        m.mark(a[0], a[1], b[0], b[1], 2.29, "frame", 0.14)
    for s in (-1, 1):
        m.mark(s * 2.8, -15.6, s * 2.8, -7.6, 2.29, "frame", 0.12)
    # vertical launch cells, capstans and breakwater on the foredeck
    for i in range(4):
        for j in range(2):
            m.box(-0.9 + i * 0.6, 6.5 + j * 0.65, 2.5, 0.54, 0.58, 0.14, "navy")
    m.hull([(-2.4, 11.0, 3.0), (0, 11.9, 3.05), (2.4, 11.0, 3.0), (-2.4, 10.95, 3.0), (2.4, 10.95, 3.0), (-2.2, 11.0, 3.5), (0, 11.85, 3.55), (2.2, 11.0, 3.5)], "plain", P, 0.01)
    for s in (-0.5, 0.5):
        m.cyl(s, 13.0, 3.1, 0.2, 0.35, "steel", seg=12)
    _gun(m, 0, 9.2, 3.05, 1.0)
    return m


# ==================================================================== people ==
def _figure(m, cloth, vest, helmet, rifle):
    """Standing figure. The seed tells the shader which limb a face belongs to: 1/2 thigh, 3/4 shin, 5/6 arm, 7/8 forearm."""
    for s in (-1, 1):
        side = 0 if s < 0 else 1
        m.seed = 1.0 + side
        m.tube((s * 0.1, 0.0, 0.46), (s * 0.1, 0.0, 0.88), 0.075, cloth, 0.1, 8)
        m.seed = 3.0 + side
        m.tube((s * 0.11, 0, 0.08), (s * 0.1, 0, 0.48), 0.055, cloth, 0.075, 8).cbox(s * 0.11, 0.05, 0, 0.11, 0.28, 0.11, "black", 0.03)
        if rifle:
            m.seed = 0.5
            m.tube((s * 0.22, 0, 1.4), (s * 0.25, 0.16, 1.16), 0.055, cloth, 0.05, 8).tube((s * 0.25, 0.16, 1.16), (s * 0.05, 0.42, 1.3), 0.045, cloth, 0.035, 8)
            m.ball(s * 0.05, 0.43, 1.3, 0.045, "skin", 8, 6)
        else:
            m.seed = 5.0 + side
            m.tube((s * 0.24, 0, 1.4), (s * 0.27, 0, 1.12), 0.055, cloth, 0.045, 8)
            m.seed = 7.0 + side
            m.tube((s * 0.27, 0, 1.13), (s * 0.27, 0.02, 0.86), 0.045, cloth, 0.035, 8).ball(s * 0.27, 0.02, 0.82, 0.045, "skin", 8, 6)
    m.seed = 0.5
    m.hull([(a * w, b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((0.15, 0.09, 0.84), (0.17, 0.11, 1.1), (0.22, 0.12, 1.36), (0.12, 0.08, 1.48))], cloth, "body", 0.03)
    m.hull([(a * w, b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((0.175, 0.125, 0.95), (0.2, 0.15, 1.1), (0.21, 0.15, 1.36), (0.14, 0.1, 1.46))], vest, "body", 0.03)
    m.cyl(0, 0, 1.46, 0.055, 0.08, "skin", seg=8).ball(0, 0.01, 1.63, 0.1, "skin", 12, 8, 1.2)
    m.ball(0, 0, 1.66, 0.135, helmet, 12, 8, 0.95, half=True).cyl(0, 0.0, 1.65, 0.15, 0.015, helmet, seg=12)


@model
def person():
    m = Model("person", ao_ground=False)
    _figure(m, "denim", "hivis", "frame", False)
    for z in (1.02, 1.2):
        m.box(0, 0, z, 0.41, 0.31, 0.04, "frame")
    return m


@model
def soldier():
    m = Model("soldier", ao_ground=False)
    _figure(m, "uniform", "olive", "uniform", True)
    for x in (-0.1, 0, 0.1):
        m.box(x, 0.17, 1.0, 0.075, 0.06, 0.14, "olive")
    m.cbox(0, -0.21, 1.02, 0.3, 0.16, 0.36, "tarp", 0.04)
    m.cbox(0.05, 0.4, 1.33, 0.04, 0.42, 0.07, "black", 0.01).tube((0.05, 0.6, 1.375), (0.05, 0.98, 1.375), 0.012, "black", seg=6)
    m.box(0.05, 0.36, 1.2, 0.03, 0.07, 0.15, "black", bottom=True).box(0.05, 0.1, 1.31, 0.035, 0.22, 0.09, "black").tube((0.05, 0.28, 1.43), (0.05, 0.42, 1.43), 0.02, "black", seg=8)
    return m
