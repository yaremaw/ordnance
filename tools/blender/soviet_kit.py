"""Shapes that the soviet vehicles share: lofted castings, wheels, tracks, lamps, hatches, guns, stowage.

Vehicles face +Y and +X is their right side. "plain" on the paint material is the military paint that the game tints,
everything else is a colour of kit_core.C. s is always the side of the vehicle: -1 left, 1 right.
"""
import math

from mathutils import Vector

from kit import Model
from kit_core import C
from vehicles import P, REG

TAU = 2 * math.pi
C.setdefault("tarpb", ("6e5746", "canvas"))      # brown canvas of gun covers
DARKG = "3c4133"       # rubber and canvas skirts
MUD = "4b4d42"         # worn inside of wheels


def mat_of(c):
    return P if c == "plain" else "body"


def family(name, fn, *a):
    """Registers a vehicle and its second version, whose wheels and tracks are objects of their own: for the physics and
    the assembly line."""
    def plain():
        return fn(Model(name), *a)

    def split():
        m = Model(name + "_drive")
        m.split = True
        return fn(m, *a)
    REG[name], REG[name + "_drive"] = plain, split


# ===================================================================== skins ==
def loft(m, rings, c="plain", mat=P, cap=True):
    """Smooth skin over closed rings of points, counter-clockwise from above, from the lowest ring up."""
    rings = [[Vector(p) for p in r] for r in rings]
    n, k = len(rings[0]), len(rings)

    def normal(j, i):
        a = rings[j][(i + 1) % n] - rings[j][i - 1]
        b = rings[min(k - 1, j + 1)][i] - rings[max(0, j - 1)][i]
        return a.cross(b).normalized()
    nr = [[normal(j, i) for i in range(n)] for j in range(k)]
    up = [0.0]
    for j in range(1, k):
        up.append(up[-1] + (rings[j][0] - rings[j - 1][0]).length)
    along = [0.0]
    wide = rings[len(rings) // 3]
    for i in range(n):
        along.append(along[-1] + (wide[(i + 1) % n] - wide[i]).length)
    for j in range(k - 1):
        for i in range(n):
            h = (i + 1) % n
            q = [(j, i), (j, h), (j + 1, h), (j + 1, i)]
            m._face([rings[a][b] for a, b in q], c, mat, None, [nr[a][b] for a, b in q],
                    [(along[i], up[j]), (along[i + 1], up[j]), (along[i + 1], up[j + 1]), (along[i], up[j + 1])])
    if cap:
        m._face(rings[-1], c, mat)
    return m


def sheet(m, prof, x0, x1, t=0.018, c="plain", mat=P):
    """Bent metal sheet: side profile [(y, z)] from the back to the front, between x0 and x1."""
    n = len(prof)
    nr = []
    for i in range(n):
        a, b = prof[max(0, i - 1)], prof[min(n - 1, i + 1)]
        nr.append(Vector((0, -(b[1] - a[1]), b[0] - a[0])).normalized())
    for i in range(n - 1):
        (y0, z0), (y1, z1) = prof[i], prof[i + 1]
        m._face([(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)], c, mat, nrm=[nr[i], nr[i], nr[i + 1], nr[i + 1]])
        a, b = nr[i] * t, nr[i + 1] * t
        lo0, lo1 = (y0 - a.y, z0 - a.z), (y1 - b.y, z1 - b.z)
        m._face([(x0, *lo1), (x1, *lo1), (x1, *lo0), (x0, *lo0)], c, mat, nrm=[-nr[i + 1], -nr[i + 1], -nr[i], -nr[i]])
        m._face([(x1, *lo0), (x1, *lo1), (x1, y1, z1), (x1, y0, z0)], c, mat)
        m._face([(x0, *lo1), (x0, *lo0), (x0, y0, z0), (x0, y1, z1)], c, mat)
    return m


def facing(m, pts, c, ref, mat=None, **kw):
    """One polygon that looks away from the point ref."""
    pts = [Vector(p) for p in pts]
    n = Vector((0, 0, 0))
    for a, b in zip(pts[1:], pts[2:]):
        n += (a - pts[0]).cross(b - pts[0])
    if n.dot(sum(pts, Vector()) / len(pts) - Vector(ref)) < 0:
        pts.reverse()
    return m._face(pts, c, mat or mat_of(c), **kw)


def slab(m, pts, n, h, c="plain", mat=None, bottom=False):
    """Plate on a surface: its outline, lifted by h along n. Cheaper than a hull: no bevels, no underside."""
    pts, n = [Vector(p) for p in pts], Vector(n).normalized()
    mat = mat or mat_of(c)
    mid = sum(pts, Vector()) / len(pts)
    top = [p + n * h for p in pts]
    facing(m, top, c, mid - n, mat)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        facing(m, [pts[i], pts[j], top[j], top[i]], c, mid, mat)
    if bottom:
        facing(m, pts, c, mid + n, mat)
    return m


def ring(m, x, y, z, r0, r1, s, c, mat="body", seg=20):
    """Flat ring that faces along x: s = 1 to the right, -1 to the left."""
    for i in range(seg):
        a, b = TAU * i / seg, TAU * (i + 1) / seg
        q = [(x, y + math.cos(t) * r, z + math.sin(t) * r) for t, r in ((a, r0), (a, r1), (b, r1), (b, r0))]
        m._face(q if s > 0 else q[::-1], c, mat)
    return m


def lathe(m, x, y, z, prof, s=1, seg=20, start=0.0):
    """Turned body around an axle across the vehicle. prof: (out, radius, colour of the band that starts here), from the
    inside of the vehicle outwards and then to the middle. s turns it to that side."""
    cs = [(math.cos(start + TAU * i / seg), math.sin(start + TAU * i / seg)) for i in range(seg + 1)]
    c = "plain"
    for a, b in zip(prof, prof[1:]):
        (d0, r0), (d1, r1) = a[:2], b[:2]
        c = a[2] if len(a) > 2 else c
        n = Vector((r0 - r1, d1 - d0))
        if n.length < 1e-6:
            continue
        n.normalize()
        disc = abs(n.x) > 0.7
        for i in range(seg):
            (c0, s0), (c1, s1) = cs[i], cs[i + 1]
            na, nb = Vector((s * n.x, n.y * c0, n.y * s0)), Vector((s * n.x, n.y * c1, n.y * s1))
            p = [(x + s * d0, y + c0 * r0, z + s0 * r0), (x + s * d0, y + c1 * r0, z + s1 * r0),
                 (x + s * d1, y + c1 * r1, z + s1 * r1), (x + s * d1, y + c0 * r1, z + s0 * r1)]
            nn = [na, nb, nb, na]
            t = (TAU * i / seg * max(r0, r1), TAU * (i + 1) / seg * max(r0, r1))
            uv = [(q[1], q[2]) for q in p] if disc else [(d0, t[0]), (d0, t[1]), (d1, t[1]), (d1, t[0])]
            keep = [0, 2, 3] if r0 < 1e-5 else [0, 1, 2] if r1 < 1e-5 else [0, 1, 2, 3]
            if s < 0:
                keep.reverse()
            m._face([p[k] for k in keep], c, mat_of(c), nrm=[nn[k] for k in keep], uv=[uv[k] for k in keep])
    return m


def bolts(m, p, n, r, count, size=0.014, c="steel", start=0.0):
    """Circle of bolt heads on a surface at p that looks along n."""
    p, n = Vector(p), Vector(n).normalized()
    u = n.orthogonal().normalized()
    v = n.cross(u)
    for k in range(count):
        t = start + TAU * k / count
        o = p + u * math.cos(t) * r + v * math.sin(t) * r
        bolt(m, o, n, size, c)
    return m


def bolt(m, o, n, size=0.014, c="steel"):
    """Bolt head as a flat pyramid, four triangles."""
    o, n = Vector(o), Vector(n).normalized()
    u = n.orthogonal().normalized() * size
    v = n.cross(u)
    e = [o + u, o + v, o - u, o - v]
    top = o + n * size
    for i in range(4):
        m._face([e[i], e[(i + 1) % 4], top], c, mat_of(c))
    return m


def row(m, a, b, n, normal, size=0.014, c="steel"):
    a, b = Vector(a), Vector(b)
    for i in range(n):
        bolt(m, a.lerp(b, i / max(1, n - 1)), normal, size, c)
    return m


def loop(m, p, out, w=0.10, d=0.045, r=0.008, c="plain"):
    """Small welded handle on a wall. out: direction away from the wall."""
    p, out = Vector(p), Vector(out).normalized()
    side = out.cross(Vector((0, 0, 1)))
    side = (side if side.length > 0.1 else Vector((1, 0, 0))).normalized() * w / 2
    q = [p - side, p - side + out * d, p + side + out * d, p + side]
    for a, b in zip(q, q[1:]):
        m.tube(a, b, r, c, seg=4, caps=False, mat=mat_of(c))
    return m


def wire(m, pts, r=0.018, c="steel", seg=5):
    """Cable or bent rod without balls at its bends."""
    for a, b in zip(pts, pts[1:]):
        m.tube(a, b, r, c, seg=seg, caps=False, mat=mat_of(c))
    return m


# =============================================================== running gear ==
def rotor(m, name, x, y, z):
    """Faces made from now on belong to a wheel: a part of its own in the driven version, otherwise it turns in the shader."""
    if getattr(m, "split", False):
        m.part(name, (x, y, z))
    return m.spinning(y, z)


def track_wheel(m, x, y, z, s, r, w, ribs=8, dish=0.05, tyre=0.06, cap=0.42, seg=20, lite=False):
    """Double road wheel: rubber tyres, a pressed or cast disc with ribs and a hub cap with bolts.
    w: width of the pair, cap: radius of the hub as a share of the wheel. lite: half the triangles."""
    t = w * 0.40
    if lite:
        o, h = w / 2, r * cap * 0.86
        lathe(m, x - s * (w / 2 - t / 2), y, z, [(-t / 2, r, "rubber"), (t / 2, r), (t / 2, r * 0.55, MUD), (t / 2 - 0.02, r * 0.3)], s, seg)
        lathe(m, x, y, z, [(o - t, r, "rubber"), (o, r), (o, r - tyre, "plain"), (o - dish, r - tyre - 0.04), (o, h)], s, seg)
        lathe(m, x, y, z, [(o, h, "plain"), (o + 0.028, h * 0.94), (o + 0.03, h * 0.5), (o + 0.055, h * 0.42), (o + 0.055, 0)], s, 10)
        bolts(m, (x + s * (o + 0.029), y, z), (s, 0, 0), h * 0.74, 6, 0.014)
        for k in range(ribs):
            a = TAU * (k + 0.5) / ribs
            u, v = Vector((0, math.cos(a), math.sin(a))), Vector((0, -math.sin(a), math.cos(a)))
            c, e = Vector((x + s * (o - dish * 0.7), y, z)), Vector((s * dish * 0.85, 0, 0))
            a0, b0 = c + u * h * 0.95 + e * 0.8, c + u * (r - tyre - 0.035)
            for f in (-1, 1):      # a ridge of two faces
                facing(m, [a0 + v * f * 0.022, b0 + v * f * 0.03, b0 + e, a0 + e], "plain", c - e, P)
        return m
    lathe(m, x - s * (w / 2 - t / 2), y, z, [(-t / 2, r * 0.45, MUD), (-t / 2, r - tyre, "rubber"), (-t / 2, r), (t / 2, r), (t / 2, r - tyre, MUD), (t / 2 - 0.02, r * 0.4)], s, seg)
    o = w / 2
    lathe(m, x, y, z, [(o - t, r * 0.6, MUD), (o - t, r - tyre, "rubber"), (o - t, r - 0.01), (o - t + 0.012, r), (o - 0.012, r), (o, r - 0.012), (o, r - tyre, "plain"),
                       (o - dish, r - tyre - 0.035), (o - dish * 0.7, r * cap), (o + 0.01, r * cap * 0.86)], s, seg)
    h = r * cap * 0.86
    lathe(m, x, y, z, [(o + 0.01, h, "plain"), (o + 0.028, h * 0.96), (o + 0.028, h * 0.56), (o + 0.055, h * 0.5), (o + 0.055, 0)], s, 12)
    bolts(m, (x + s * (o + 0.028), y, z), (s, 0, 0), h * 0.76, 8, 0.013)
    r0, r1 = r * cap * 0.95, r - tyre - 0.03
    for k in range(ribs):
        a = TAU * (k + 0.5) / ribs
        u, v = Vector((0, math.cos(a), math.sin(a))), Vector((0, -math.sin(a), math.cos(a)))
        c = Vector((x + s * (o - dish * 0.86), y, z))
        e = Vector((s * dish * 0.9, 0, 0))
        a0, a1, b0, b1 = c + u * r0 - v * 0.018, c + u * r0 + v * 0.018, c + u * r1 - v * 0.022, c + u * r1 + v * 0.022
        for q in ([a0 + e, b0 + e * 0.75, b1 + e * 0.75, a1 + e], [a0, b0, b0 + e * 0.75, a0 + e], [a1, b1, b1 + e * 0.75, a1 + e]):
            facing(m, q, "plain", c - e, P)
    return m


def sprocket(m, x, y, z, s, r, w, teeth=14, holes=6, lite=False):
    """Drive wheel: two toothed rims on a drum. r: radius at which the pins lie."""
    if lite:
        for dx in (-w / 2, w / 2):
            out = [(math.cos(TAU * i / teeth / 2) * r * q, math.sin(TAU * i / teeth / 2) * r * q) for i in range(teeth * 2) for q in (0.92 if i % 2 else 1.15,)]
            f = 1 if dx > 0 else -1
            for i in range(len(out)):
                (ay, az), (by, bz) = out[i], out[(i + 1) % len(out)]
                q = [(x + dx + f * 0.02, y + ay * k, z + az * k) for k in (0.6, 1)] + [(x + dx + f * 0.02, y + by * k, z + bz * k) for k in (1, 0.6)]
                m._face(q if f > 0 else q[::-1], "steel")
                m._face([(x + dx - 0.02, y + ay, z + az), (x + dx - 0.02, y + by, z + bz), (x + dx + 0.02, y + by, z + bz), (x + dx + 0.02, y + ay, z + az)], "steel")
        o = w / 2 + 0.02
        lathe(m, x, y, z, [(-o, r * 0.68, "plain"), (o, r * 0.68), (o + 0.02, r * 0.62), (o - 0.02, r * 0.44), (o + 0.05, r * 0.34), (o + 0.06, 0)], s, 14)
        return bolts(m, (x + s * (o + 0.012), y, z), (s, 0, 0), r * 0.56, 8, 0.015)
    for dx in (-w / 2, w / 2):
        out = []
        for i in range(teeth):
            for a, q in ((-0.28, 0.93), (-0.1, 1.13), (0.1, 1.13), (0.28, 0.93)):
                t = TAU * (i + a) / teeth
                out.append((math.cos(t) * r * q, math.sin(t) * r * q))
        n = len(out)
        for i in range(n):
            (ay, az), (by, bz) = out[i], out[(i + 1) % n]
            tooth = i % 4 == 1
            for f in (-1, 1):
                if f * dx * s < 0 and not tooth:
                    continue     # between the rims only the teeth show
                k = 0.62 / (0.93 if i % 4 == 3 else 1.05)
                q = [(x + dx + f * 0.02, y + ay * k, z + az * k), (x + dx + f * 0.02, y + ay, z + az), (x + dx + f * 0.02, y + by, z + bz), (x + dx + f * 0.02, y + by * k, z + bz * k)]
                m._face(q if f > 0 else q[::-1], "steel")
            m._face([(x + dx - 0.02, y + ay, z + az), (x + dx - 0.02, y + by, z + bz), (x + dx + 0.02, y + by, z + bz), (x + dx + 0.02, y + ay, z + az)], "steel")
    o = w / 2 + 0.02
    lathe(m, x, y, z, [(-o, 0.3 * r, MUD), (-o, r * 0.7), (o, r * 0.7, "plain"), (o + 0.02, r * 0.66), (o + 0.02, r * 0.5), (o - 0.02, r * 0.46), (o + 0.05, r * 0.34), (o + 0.07, r * 0.2), (o + 0.07, 0)], s, 18)
    bolts(m, (x + s * (o + 0.02), y, z), (s, 0, 0), r * 0.58, holes * 2, 0.012)
    return m


def idler(m, x, y, z, s, r, w, spokes=8, open_=True, c="plain", lite=False):
    """Guide wheel: a double steel rim on spokes."""
    if lite:
        lathe(m, x - s * w * 0.28, y, z, [(-w * 0.11, r, "steel"), (w * 0.11, r, MUD), (w * 0.11, r * 0.3)], s, 14)
        lathe(m, x + s * w * 0.28, y, z, [(-w * 0.11, r, "steel"), (w * 0.11, r, c), (w * 0.11, r * 0.8), (w * 0.02, r * 0.74), (w * 0.12, r * 0.26), (w * 0.22, r * 0.2), (w * 0.22, 0)], s, 14)
        for k in range(spokes):
            t = TAU * k / spokes
            u, v = Vector((0, math.cos(t), math.sin(t))), Vector((0, -math.sin(t), math.cos(t)))
            c0, e = Vector((x + s * w * 0.31, y, z)), Vector((s * 0.045, 0, 0))
            for f in (-1, 1):
                facing(m, [c0 + u * r * 0.24 + v * f * 0.025, c0 + u * r * 0.8 + v * f * 0.025, c0 + u * r * 0.8 + e, c0 + u * r * 0.24 + e], c, c0 - e)
        return m
    for e in (-1, 1):
        o = e * w * 0.28
        lathe(m, x + s * o, y, z, [(-w * 0.11, r * 0.74, MUD), (-w * 0.11, r, "steel"), (w * 0.11, r, c), (w * 0.11, r * 0.8, MUD), (w * 0.04, r * 0.74), (w * 0.02, r * 0.2)], s, 18)
    if open_:
        for k in range(spokes):
            t = TAU * k / spokes
            u, v = Vector((0, math.cos(t), math.sin(t))), Vector((0, -math.sin(t), math.cos(t)))
            c0 = Vector((x + s * w * 0.32, y, z))
            e = Vector((s * 0.035, 0, 0))
            q = [c0 + u * r * 0.2 - v * 0.03, c0 + u * r * 0.82 - v * 0.022, c0 + u * r * 0.82 + v * 0.022, c0 + u * r * 0.2 + v * 0.03]
            slab(m, q, e, 0.035, c)
    lathe(m, x, y, z, [(-w * 0.3, 0, c), (-w * 0.3, r * 0.24), (w * 0.45, r * 0.24), (w * 0.5, r * 0.18), (w * 0.5, 0)], s, 12)
    return m


def roller(m, x, y, z, s, r, w, hull_x, lite=False):
    """Small wheel that carries the upper run of the track."""
    if lite:
        lathe(m, x, y, z, [(-w / 2, r, "rubber"), (w / 2, r), (w / 2, r * 0.75, "plain"), (w / 2 + 0.015, 0)], s, 10)
        return m.tube((hull_x, y, z), (x - s * w / 2, y, z), r * 0.5, "plain", seg=6, mat=P, caps=False)
    lathe(m, x, y, z, [(-w / 2, r * 0.3, MUD), (-w / 2, r, "rubber"), (w / 2, r), (w / 2, r * 0.75, "plain"), (w / 2 + 0.015, r * 0.35), (w / 2 + 0.015, 0)], s, 12)
    m.tube((hull_x, y, z), (x - s * w / 2, y, z), r * 0.45, "plain", seg=8, mat=P)
    return m


def outline(cogs, wheels, hub, r, rollers=(), lift=0.03, n=7):
    """Outline of a track from the side, clockwise from the rear along the ground. cogs: rear and front (y, z, radius).
    The belt runs straight between the wheels it touches and round each of them."""
    out = []

    def belt(a, b):
        """Direction out of the lower run from circle a to circle b, which lies further ahead."""
        d = (b[0] - a[0], b[1] - a[1])
        return math.atan2(d[1], d[0]) - math.acos((a[2] - b[2]) / math.hypot(*d))

    def arc(c, t0, t1, k):
        for i in range(k):
            t = t0 + (t1 - t0) * i / (k - 1)
            out.append((c[0] + math.cos(t) * (c[2] + lift), c[1] + math.sin(t) * (c[2] + lift)))
    rear, first = cogs
    back, fore = (wheels[-1], hub, r), (wheels[0], hub, r)
    a, b = belt(rear, back), belt(fore, first)
    arc(rear, math.pi * 0.52, a + TAU, n)
    arc(back, a, -math.pi / 2, 3)
    arc(fore, -math.pi / 2, b, 3)
    arc(first, b, math.pi * 0.48, n)
    tops = [(y, z + q + lift) for y, z, q in rollers] or [(y, hub + r + lift) for y in wheels]
    for i, (y, z) in enumerate(tops):     # it hangs a little between the rollers
        out.append((y, z))
        if i + 1 < len(tops):
            out.append(((y + tops[i + 1][0]) / 2, (z + tops[i + 1][1]) / 2 - 0.025))
    return out


def tyre(m, x, y, z, r, w, hub="plain", lugs=12, seg=18, flat=False, deep=0.2, c="rubber", lug="2b2b2b", nuts=8):
    """Big tyre with staggered lugs that reach over the shoulder. The sign of x decides which side faces out.
    deep: how far the disc of the rim lies inside, as a share of the width. flat: closed disc like that of the BTR."""
    s = 1 if x > 0 else -1
    h = w / 2
    b = r * 0.968 if lugs else r
    m.spinning(y, z)
    lathe(m, x, y, z, [(-h, r * 0.56, c), (-h, r * 0.88), (-h * 0.78, b), (h * 0.78, b), (h, r * 0.88), (h * 1.02, r * 0.74), (h * 0.9, r * 0.57)], s, seg)
    o = h * 0.9
    d = h - w * deep
    if flat:
        lathe(m, x, y, z, [(o, r * 0.575, hub), (o - 0.02, r * 0.53), (o + 0.005, r * 0.44), (o + 0.03, r * 0.24), (o + 0.07, r * 0.20), (o + 0.07, 0)], s, 14)
        bolts(m, (x + s * (o + 0.012), y, z), (s, 0, 0), r * 0.36, nuts, 0.017, hub)
    else:
        lathe(m, x, y, z, [(o, r * 0.575, hub), (d, r * 0.50), (d, r * 0.33), (o + 0.02, r * 0.25), (o + 0.05, r * 0.17), (o + 0.05, 0)], s, 14)
        bolts(m, (x + s * d, y, z), (s, 0, 0), r * 0.41, nuts, 0.02, "steel")
    ha, sw = 0.23 * TAU / max(1, lugs), 0.55 * TAU / max(1, lugs)
    for k in range(lugs):
        for e in (-1, 1):
            t = TAU * (k + (0.25 if e > 0 else -0.25)) / lugs

            def at(d, a, q):
                return Vector((x + d, y + math.cos(a) * q, z + math.sin(a) * q))
            mid = at(0, t, r * 0.5)
            q = [at(e * w * 0.02, t - ha, r), at(e * w * 0.02, t + ha, r), at(e * h * 0.95, t + sw * 0.4 + ha, r * 0.99), at(e * h * 0.95, t + sw * 0.4 - ha, r * 0.99)]
            facing(m, q, lug, mid)
            if e == s or seg > 18:
                facing(m, [q[3], q[2], at(e * h * 1.05, t + sw * 0.5 + ha * 0.9, r * 0.86), at(e * h * 1.05, t + sw * 0.5 - ha * 0.9, r * 0.86)], lug, mid)
    return m.spinning(None, 0)


def own(m, i, x, y, z):
    """Starts wheel i of one side as a part of its own in the driven version."""
    if getattr(m, "split", False):
        m.part("wheel_%s%d" % ("lr"[x > 0], i), (x, y, z))
    return m


# ===================================================================== fittings ==
def headlight(m, p, r=0.085, cage=0.0, c="plain", glass="cream"):
    """Round lamp that looks ahead, with a wire guard of that size."""
    x, y, z = p
    mt = mat_of(c)
    m.tube((x, y - r * 0.9, z), (x, y - r * 0.1, z), r * 0.55, c, r, 12, mt).tube((x, y - r * 0.1, z), (x, y + r * 0.45, z), r, c, seg=12, mat=mt, caps=False)
    m.tube((x, y + r * 0.45, z), (x, y + r * 0.46, z), r * 1.04, "framed", seg=12).tube((x, y + r * 0.46, z), (x, y + r * 0.5, z), r * 0.86, glass, seg=12)
    if cage:
        g, h = r + cage, r + cage
        for e in (-1, 1):
            wire(m, [(x + e * g, y - r, z - h), (x + e * g, y + r * 1.5, z - h), (x + e * g, y + r * 1.5, z + h), (x + e * g, y - r, z + h)], 0.011, c, 4)
        for zz in (-h, h):
            m.tube((x - g, y + r * 1.5, z + zz), (x + g, y + r * 1.5, z + zz), 0.011, c, seg=4, caps=False, mat=mt)
    return m


def searchlight(m, p, r, l, cover=True, c="plain"):
    """Drum-shaped infrared searchlight that looks ahead."""
    x, y, z = p
    mt = mat_of(c)
    m.tube((x, y - l * 0.5, z), (x, y - l * 0.2, z), r * 0.5, c, r * 0.96, 16, mt).tube((x, y - l * 0.2, z), (x, y + l * 0.42, z), r, c, seg=16, mat=mt, caps=False)
    m.tube((x, y + l * 0.42, z), (x, y + l * 0.5, z), r * 1.07, c, seg=16, mat=mt)
    if cover:
        m.tube((x, y + l * 0.5, z), (x, y + l * 0.5 + 0.02, z), r * 0.86, c, r * 0.8, 16, mt)
    else:
        m.tube((x, y + l * 0.5, z), (x, y + l * 0.5 + 0.004, z), r * 0.92, "black", seg=16)
    return m


def scope(m, x, y, z, rz=0.0, w=0.17, d=0.10, h=0.09):
    """Periscope in its housing: one dark window ahead."""
    old = m.push(x, y, z, rz)
    m.hull([(a * w / 2, b, k) for a in (-1, 1) for b, k in ((-d / 2, 0), (d / 2, 0), (d / 2 - 0.012, h), (-d / 2 + 0.03, h))], "plain", P, 0)
    m._face([(w * 0.4, d / 2 + 0.002, h * 0.25), (-w * 0.4, d / 2 + 0.002, h * 0.25), (-w * 0.4, d / 2 - 0.006, h * 0.85), (w * 0.4, d / 2 - 0.006, h * 0.85)], "black")
    return m.pop(old)


def hook(m, p, n, down, size=1.0):
    """Towing hook on a plate. n: out of the plate, down: along it."""
    p, n, d = Vector(p), Vector(n).normalized(), Vector(down).normalized()
    s = n.cross(d)
    q = [p + s * a * 0.055 * size + d * b * 0.13 * size for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    slab(m, q, n, 0.03 * size)
    wire(m, [p - d * 0.07 * size, p - d * 0.05 * size + n * 0.12 * size, p + d * 0.06 * size + n * 0.14 * size, p + d * 0.12 * size + n * 0.07 * size], 0.024 * size, "steel", 6)
    return m


def eye(m, p, r=0.05, t=0.014, c="plain"):
    """Lifting ring that stands upright across the vehicle."""
    x, y, z = p
    q = [Vector((x + math.cos(TAU * k / 8) * r, y, z + r + math.sin(TAU * k / 8) * r)) for k in range(9)]
    return wire(m, q, t, c, 4)


def smoke(m, p, n, count=1, l=0.28, r=0.045, gap=0.11, c="plain"):
    """Smoke launchers on a curved wall: tubes that look along n, set side by side."""
    p, n = Vector(p), Vector(n).normalized()
    side = n.cross(Vector((0, 0, 1))).normalized()
    for i in range(count):
        o = p + side * gap * (i - (count - 1) / 2)
        m.tube(o - n * l * 0.5, o + n * l * 0.5, r, c, r * 0.96, 8, mat_of(c), caps=False)
        m.tube(o + n * l * 0.42, o + n * l * 0.5, r * 1.2, c, seg=8, mat=mat_of(c))
        m.tube(o + n * l * 0.5, o + n * (l * 0.5 + 0.003), r * 0.85, "black", seg=8, caps=True)
    return m


def machine_gun(m, x, y, z, l=1.0, big=True, box=True):
    """Heavy machine gun that looks ahead, its breech at x, y, z."""
    m.cbox(x, y, z - 0.07, 0.11, 0.52, 0.14, "black", 0.012)
    k = 1.0 if big else 0.75
    m.tube((x, y + 0.26, z), (x, y + 0.26 + l, z), 0.026 * k, "black", 0.021 * k, 8)
    m.tube((x, y + 0.26, z), (x, y + 0.26 + l * 0.35, z), 0.038 * k, "black", seg=8).tube((x, y + 0.22 + l, z), (x, y + 0.36 + l, z), 0.036 * k, "black", 0.044 * k, 8)
    m.tube((x, y + 0.2, z - 0.06), (x, y + 0.5, z - 0.05), 0.02, "framed", seg=6)
    for e in (-1, 1):
        m.tube((x + e * 0.05, y - 0.26, z), (x + e * 0.09, y - 0.40, z - 0.02), 0.013, "black", seg=5)
    if box:
        m.cbox(x - 0.19, y + 0.06, z - 0.19, 0.17, 0.34, 0.26, "olive", 0.012)
    return m


def barrel(m, y0, y1, z, r0, r1, x=0.0, steps=(), evac=None, er=1.5, el=0.6, c="plain", seg=16):
    """Gun tube along y. steps: shares of the length with a ring of the thermal sleeve. evac: where the fume extractor
    sits, er how thick, el how long it is."""
    ln = y1 - y0

    def r(u):
        return r0 + (r1 - r0) * u
    cut = [0.0, 1.0]
    if evac is not None:
        cut = [0.0, evac - el / 2 / ln, evac + el / 2 / ln, 1.0]
    for a, b in zip(cut[0::2], cut[1::2]):
        m.tube((x, y0 + ln * a, z), (x, y0 + ln * b, z), r(a), c, r(b), seg, mat_of(c), caps=False)
    if evac is not None:
        a, b = y0 + ln * evac - el / 2, y0 + ln * evac + el / 2
        q = r(evac)
        m.tube((x, a, z), (x, a + el * 0.16, z), q, c, q * er, seg, mat_of(c), caps=False).tube((x, a + el * 0.16, z), (x, b - el * 0.16, z), q * er, c, seg=seg, mat=mat_of(c), caps=False)
        m.tube((x, b - el * 0.16, z), (x, b, z), q * er, c, q, seg, mat_of(c), caps=False)
    for u in steps:
        p = y0 + ln * u
        m.tube((x, p - 0.03, z), (x, p + 0.03, z), r(u) * 1.09, c, seg=seg, mat=mat_of(c))
    return m


def mouth(m, y, z, r, bore, x=0.0, c="plain", seg=16):
    """Muzzle: ring around a dark hole."""
    m.tube((x, y - 0.10, z), (x, y, z), r, c, r * 0.98, seg, mat_of(c))
    return m.tube((x, y, z), (x, y + 0.003, z), bore, "black", seg=seg)


def log(m, x0, x1, y, z, r=0.13):
    """Tree trunk that helps the vehicle out of the mud, with its straps."""
    m.tube((x0, y, z), (x1, y, z + 0.01), r, "trunk", r * 0.92, 10, caps=False)
    for x, s in ((x0, -1), (x1, 1)):
        m.tube((x, y, z), (x + s * 0.004, y, z), r * 0.97 if s < 0 else r * 0.9, "cfae7c", seg=10)
    for u in (0.2, 0.8):
        x = x0 + (x1 - x0) * u
        m.tube((x - 0.02, y, z), (x + 0.02, y, z), r * 1.06, "steel", seg=10)
    return m


def fuel_drum(m, x, y, z, r=0.28, l=0.86):
    """Fuel drum across the vehicle: pressed ribs and recessed ends."""
    for e in (-1, 1):
        lathe(m, x, y, z, [(0, r, "plain"), (l * 0.18, r), (l * 0.2, r * 1.035), (l * 0.23, r), (l * 0.47, r), (l / 2, r * 0.95), (l / 2, r * 0.86), (l / 2 - 0.03, r * 0.84), (l / 2 - 0.03, 0)], e, 16)
        m.tube((x + e * l * 0.34 - 0.02, y, z), (x + e * l * 0.34 + 0.02, y, z), r * 1.03, "steel", seg=16, caps=False)
    return m


def crate(m, x, y, z, w, l, h, rz=0.0, latch=1, c="plain", ch=0.02, ribs=1):
    """Pressed steel stowage box with a lid. Its outer side is +x of its own frame, the latches sit there."""
    old = m.push(x, y, z, rz)
    m.cbox(0, 0, 0, w, l, h, c, ch, mat_of(c))
    m.box(0, 0, h, w * 0.96, l * 0.97, 0.01, c, mat_of(c))
    for i in range(latch):
        yy = l * ((i + 0.5) / latch - 0.5)
        m.box(w / 2 + 0.012, yy, h - 0.09, 0.02, 0.05, 0.09, "steel", bottom=True)
    for i in range(ribs):
        zz = h * (i + 0.7) / (ribs + 0.6) * 0.8
        slab(m, [(w / 2, -l * 0.42, zz), (w / 2, l * 0.42, zz), (w / 2, l * 0.42, zz + 0.035), (w / 2, -l * 0.42, zz + 0.035)], (1, 0, 0), 0.012, c)
    return m.pop(old)


def antenna(m, x, y, z, h=1.9, lean=0.08):
    m.cyl(x, y, z, 0.055, 0.07, "plain", seg=8, mat=P).cyl(x, y, z + 0.07, 0.032, 0.12, "black", 0.02, 6)
    return m.tube((x, y, z + 0.18), (x - lean * 0.3, y - lean * h, z + h), 0.009, "black", 0.005, 4, caps=False)


def louvre(m, x, y, z, sx, sy, n=5, c="framed", along="x"):
    """Grille of slats on a deck, inside a frame."""
    m.box(x, y, z, sx, sy, 0.02, "black")
    for e in (-1, 1):
        m.box(x + e * sx / 2, y, z, 0.035, sy + 0.035, 0.04, "plain", P).box(x, y + e * sy / 2, z, sx, 0.035, 0.04, "plain", P)
    for i in range(n):
        u = (i + 0.5) / n - 0.5
        if along == "x":
            yy = y + u * sy
            facing(m, [(x - sx / 2, yy - 0.02, z + 0.02), (x + sx / 2, yy - 0.02, z + 0.02), (x + sx / 2, yy + 0.02, z + 0.042), (x - sx / 2, yy + 0.02, z + 0.042)], "plain", (x, yy, z - 1), P)
        else:
            xx = x + u * sx
            facing(m, [(xx - 0.02, y - sy / 2, z + 0.02), (xx + 0.02, y - sy / 2, z + 0.042), (xx + 0.02, y + sy / 2, z + 0.042), (xx - 0.02, y + sy / 2, z + 0.02)], "plain", (xx, y, z - 1), P)
    return m


def link(name, w, pitch, horn=0.085, lug=0.03, double=False):
    """One steel track link: z points to the wheels, the lugs to the ground, y along the run. double: two guide horns."""
    m = Model(name, ao_ground=False)
    h = pitch / 2
    m.box(0, 0, -0.014, w * 0.9, pitch * 0.74, 0.02, "track", bottom=True)
    n = max(4, round(w / 0.085))
    for i in range(n):     # knuckles of the hinge, every second one belongs to this link
        x = (i + 0.5) / n * w - w / 2
        e = 1 if i % 2 else -1
        m.tube((x - w / n * 0.48, e * h, -0.004), (x + w / n * 0.48, e * h, -0.004), 0.018, "steel", seg=5, caps=i in (0, n - 1))
    for e in (-1, 1):
        q = [(e * w * a, b, -0.014) for a, b in ((0.06, -0.016), (0.48, -0.03), (0.48, 0.0), (0.06, 0.014))]
        slab(m, q, (0, 0, -1), lug, "steel")
    for x in ((-0.075, 0.075) if double else (0,)):
        m.hull([(x + a * 0.024, b * 0.032, 0.004) for a in (-1, 1) for b in (-1, 1)] + [(x + a * 0.011, b * 0.011 + 0.004, horn) for a in (-1, 1) for b in (-1, 1)], "steel", "body", 0)
    return m
