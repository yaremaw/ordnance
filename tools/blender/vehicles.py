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
            m._face(q if (nx > 0) == (sg < 0) else q[::-1], "5c5852")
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
