"""What makes a hall a working plant: loading places, power, compressed air, ventilation, cooling water, conveyors, stores.

Everything here belongs to a job that is done inside. Things on walls and roofs need no floor; what stands on the ground is
meant for the ends of a plot, the middle of the front stays free for the vehicles.
"""
import math

from mathutils import Vector

from stroy import face_out, gates, wins


# ================================================================== loading ==
def loading(m, axis, fixed, out, a0, a1, n, sign="", depth=4.4, z=5.0, c="roofl"):
    """Roofed loading places at ground level: a canopy hung from the wall, marked and numbered bays, buffers and lamps.
    There are no posts, so forklifts and lorries pass everywhere."""
    f = m._on_wall(axis, fixed, out)
    w = (a1 - a0) / n
    for i in range(n):   # one piece for each bay
        a = a0 + w * (i + 0.5)
        q = [f(a - w / 2, 0.05, z + 0.5), f(a + w / 2, 0.05, z + 0.5), f(a + w / 2, depth, z), f(a - w / 2, depth, z)]
        up = (Vector(q[1]) - Vector(q[0])).cross(Vector(q[2]) - Vector(q[0])).z > 0
        m.quad(*(q if up else q[::-1]), c, step=5)
        low = [(x, y, zz - 0.12) for x, y, zz in q]
        m.quad(*(low[::-1] if up else low), "steel", step=8)
        x, y, zz = f(a, depth * 0.55, z - 0.05)
        m.lampbox(x, y, zz, 0.7, 0.3, 0.08)
        for k in (a - w / 2 + 0.2, a + w / 2 - 0.2):
            m.mark(*f(k, 0.6, 0)[:2], *f(k, depth + 2.6, 0)[:2], 0.17, "frame", 0.12)
        text_on(m, str(i + 1), axis, fixed, out, a - w / 2 + 0.6, 3.1, 0.6)
    m.wbox(axis, fixed, out, (a0 + a1) / 2, depth - 0.1, z - 0.2, a1 - a0, 0.14, 0.34, "warn")
    for i in range(n + 1):   # brackets and the rods that hold them
        a = a0 + w * i
        m.tube(f(a, 0.0, z + 0.3), f(a, depth - 0.1, z - 0.06), 0.07, "steel", seg=5)
        m.tube(f(a, 0.0, z + 2.0), f(a, depth - 0.5, z + 0.05), 0.04, "steel", seg=5)
    if sign:
        text_on(m, sign, axis, fixed + out * (depth + 0.05), out, (a0 + a1) / 2, z - 0.17, 0.2)
    return m


def text_on(m, s, axis, fixed, out, a, z, size, c="frame"):
    from buildings import text
    return text(m, s, axis, fixed + out * 0.03, out, a, z, size, c)


def lane(m, pts, c="yellow", w=0.14, gap=1.6):
    """Dashed line on the yard that shows how the goods go."""
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        l = math.hypot(xb - xa, yb - ya)
        n = max(1, int(l / gap))
        for i in range(n):
            p, q = i / n, (i + 0.6) / n
            m.mark(xa + (xb - xa) * p, ya + (yb - ya) * p, xa + (xb - xa) * q, ya + (yb - ya) * q, 0.17, c, w)
    return m


def jib(m, x, y, h=5.4, r=4.2, rz=0, load="", tag="1 t"):
    """Swinging pillar crane for one loading place."""
    o = m.push(x, y, 0, rz)
    m.cyl(0, 0, 0.1, 0.5, 0.4, "concd", seg=14).cyl(0, 0, 0.5, 0.2, h - 0.4, "yellow", seg=12)
    m.box(r / 2, 0, h - 0.3, r, 0.16, 0.34, "yellow", bottom=True).tube((0, 0, h + 0.8), (r * 0.8, 0, h + 0.04), 0.05, "yellow", seg=5).cyl(0, 0, h, 0.12, 0.9, "yellow", seg=8)
    k = r * 0.78
    m.cbox(k, 0, h - 0.75, 0.5, 0.36, 0.42, "machineb", 0.04).tube((k, 0, h - 0.75), (k, 0, 2.3), 0.02, "black", seg=4)
    m.cbox(k, 0, 2.05, 0.18, 0.14, 0.3, "warn", 0.03)
    if load:
        for s in (-1, 1):
            m.tube((k, 0, 2.1), (k, s * 0.5, 1.5), 0.015, "black", seg=4)
        m.box(k, 0, 0.9, 0.9, 1.2, 0.6, load, bottom=True)
    text_on(m, tag, "x", -0.08, -1, r * 0.4, h - 0.24, 0.16, "black")
    return m.pop(o)


# ==================================================================== power ==
def kiosk(m, x, y, rz=0, name=""):
    """Transformer kiosk: brick house with louvred steel doors, bushings on the roof where the line arrives."""
    o = m.push(x, y, 0, rz)
    m.box(0, 0, 0.1, 4.2, 3.2, 3.5, "brickw").box(0, 0, 0.1, 4.36, 3.36, 0.4, "concd").box(0, 0, 3.6, 4.7, 3.7, 0.2, "concl", bottom=True)
    for k in (-1.0, 1.0):
        m.wbox("x", -1.6, -1, k, 0, 0.5, 1.5, 0.08, 2.3, "maching")
        for s in (-0.36, 0.36):
            m.wbox("x", -1.6, -1, k + s, 0.08, 0.7, 0.56, 0.03, 0.7, "grille").wbox("x", -1.6, -1, k + s, 0.08, 1.9, 0.56, 0.03, 0.5, "grille")
        m.wbox("x", -1.6, -1, k, 0.1, 1.5, 0.3, 0.02, 0.26, "yellow")
    for k in (-0.8, 0, 0.8):
        m.cyl(k, 0.8, 3.8, 0.07, 0.7, "brickl", seg=8, layer="plain")
        for j in range(3):
            m.cyl(k, 0.8, 3.9 + j * 0.18, 0.15, 0.06, "brickl", 0.09, seg=8, layer="plain")
    if name:
        text_on(m, name, "x", -1.6, -1, 0, 3.05, 0.3, "framed")
    return m.pop(o)


def cables(m, axis, fixed, out, a0, a1, z, n=3):
    """Cable tray along a wall."""
    m.wbox(axis, fixed, out, (a0 + a1) / 2, 0.06, z, abs(a1 - a0), 0.34, 0.05, "galv")
    f = m._on_wall(axis, fixed, out)
    for i in range(n):
        m.tube(f(a0, 0.12 + i * 0.1, z + 0.09), f(a1, 0.12 + i * 0.1, z + 0.09), 0.04, "black", seg=5)
    return m


# ====================================================== air, dust and water ==
def air_tanks(m, x, y, n=2, rz=0, h=3.4, c="maching"):
    """Standing tanks for compressed air with their safety valves."""
    o = m.push(x, y, 0, rz)
    m.box((n - 1) * 1.1, 0, 0.1, n * 2.2 + 0.2, 2.2, 0.3, "concd")
    for i in range(n):
        xx = i * 2.2
        for a in range(3):
            t = a * 2.094
            m.box(xx + math.cos(t) * 0.6, math.sin(t) * 0.6, 0.4, 0.12, 0.12, 0.6, c)
        m.ball(xx, 0, 1.0, 0.8, c, 18, 8, 0.45).cyl(xx, 0, 1.0, 0.8, h - 1.2, c, seg=20).ball(xx, 0, h - 0.2, 0.8, c, 18, 8, 0.45, half=True)
        m.cyl(xx, 0, h + 0.1, 0.06, 0.5, "brass", seg=6).tube((xx, -0.8, 2.0), (xx, -0.9, 2.0), 0.16, "frame", seg=12)
        m.cyl(xx, 0, 2.2, 0.81, 0.1, "yellow", seg=20)
    m.pipe([(0, 0.9, 0.9), ((n - 1) * 2.2, 0.9, 0.9)], 0.09, "steell", 8)
    return m.pop(o)


def compressor(m, x, y, rz=0):
    """Piston compressor with its motor and flywheel."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, 3.2, 1.6, 0.35, "concd").cbox(-0.7, 0, 0.35, 1.3, 1.0, 0.8, "maching", 0.06)
    for s in (-0.5, 0.5):
        m.tube((-0.7, 0, 1.0), (-0.7 + s, 0, 1.9), 0.26, "maching", seg=12)
        for k in range(4):
            m.tube((-0.7 + s * (0.45 + k * 0.13), 0, 1.4 + k * 0.12), (-0.7 + s * (0.49 + k * 0.13), 0, 1.44 + k * 0.12), 0.34, "maching", seg=12)
    m.tube((0.1, 0, 0.95), (0.25, 0, 0.95), 0.62, "steel", seg=20).tube((0.5, 0, 0.95), (1.4, 0, 0.95), 0.42, "machineb", seg=16)
    m.note("work", 0.4, -1.3, 0)
    return m.pop(o)


def fan(m, x, y, z, rz=0, s=1.0, up=3.0, c="galv"):
    """Radial fan with a motor: draws in on its side and blows up through a pipe."""
    o = m.push(x, y, z, rz)
    m.box(0, 0, 0, 1.9 * s, 1.1 * s, 0.16, "steel").tube((0, -0.34 * s, 0.95 * s), (0, 0.34 * s, 0.95 * s), 0.78 * s, c, seg=20)
    m.box(0.5 * s, 0, 0.95 * s, 0.56 * s, 0.6 * s, 0.9 * s, c, bottom=True).tube((0, 0.34 * s, 0.95 * s), (0, 0.8 * s, 0.95 * s), 0.3 * s, "machineb", seg=12)
    m.tube((0, -0.34 * s, 0.95 * s), (0, -0.6 * s, 0.95 * s), 0.42 * s, c, seg=14)
    if up:
        m.cyl(0.5 * s, 0, 1.8 * s, 0.3 * s, up, c, seg=12).cyl(0.5 * s, 0, 1.8 * s + up + 0.16, 0.5 * s, 0.22 * s, c, 0.05, seg=12)
        m.cyl(0.5 * s, 0, 1.8 * s + up, 0.03, 0.2, c, seg=4)
    return m.pop(o)


def ventilation(m, axis, fixed, out, a0, a1, z, drops=3, r=0.42):
    """Collecting duct along a wall or an eave, with the branches that come out of the hall under it."""
    f = m._on_wall(axis, fixed, out)
    o = r + 0.35
    m.tube(f(a0, o, z), f(a1, o, z), r, "galv", seg=14)
    n = max(2, int(abs(a1 - a0) / 2.4))
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        m.tube(f(a - 0.04, o, z), f(a + 0.04, o, z), r * 1.1, "galv", seg=14)
        m.wbox(axis, fixed, out, a, 0, z - r - 0.14, 0.1, o + r, 0.1, "steel")
    for i in range(drops):
        a = a0 + (a1 - a0) * (i + 0.5) / drops
        m.tube(f(a, -0.1, z - r * 2.4), f(a, o, z - r * 0.4), r * 0.62, "galv", seg=12)
    return m


def filter_house(m, x, y, rz=0, cells=2, z=0.15, c="siding"):
    """Bag filter on legs: hoppers below, dust bins under them, a walkway with a ladder at the top."""
    o = m.push(x, y, z, rz)
    l = cells * 2.4
    for i in range(cells):
        xx = -l / 2 + 1.2 + i * 2.4
        m.hull([(xx + a * w, b * d, zz) for a in (-1, 1) for b in (-1, 1) for w, d, zz in ((1.15, 1.15, 3.0), (0.22, 0.22, 1.3))], c)
        m.cbox(xx, 0, 0, 1.1, 1.1, 1.0, "rust", 0.04).cyl(xx, 0, 1.0, 0.2, 0.35, "black", seg=10)
        for s in (-1, 1):
            m.box(xx, s * 1.24, 3.3, 1.7, 0.08, 2.6, c)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * (l / 2 - 0.1), b * 1.1, 0, 0.18, 0.18, 3.0, "steel")
    m.box(0, 0, 3.0, l, 2.4, 3.6, c, bottom=True).box(0, 0, 6.6, l + 0.2, 2.6, 0.1, "galv", bottom=True)
    m.rail([(-l / 2, -1.25, 6.7), (l / 2, -1.25, 6.7), (l / 2, 1.25, 6.7), (-l / 2, 1.25, 6.7), (-l / 2, -1.25, 6.7)], 1.0, "yellow", posts=True)
    m.ladder(l / 2 + 0.14, 0, 0.1, 7.6, 1, 0)
    return m.pop(o)


def wet_cooler(m, x, y, rz=0, n=2, z=0.15):
    """Fan cooling towers over a basin, with the pipes to and from the furnaces or machines."""
    o = m.push(x, y, z, rz)
    l = n * 2.8
    m.box(0, 0, 0, l + 0.3, 3.0, 0.8, "conc").box(0, 0, 0.8, l, 2.7, 0.04, "blue")
    for i in range(n):
        xx = -l / 2 + 1.4 + i * 2.8
        m.box(xx, 0, 0.9, 2.5, 2.5, 1.1, "grille").box(xx, 0, 2.0, 2.6, 2.6, 1.7, "wood").box(xx, 0, 3.7, 2.7, 2.7, 0.12, "galv", bottom=True)
        m.cyl(xx, 0, 3.8, 1.05, 0.8, "galv", 0.98, seg=20).cyl(xx, 0, 4.55, 0.94, 0.03, "black", seg=18)
        for k in range(3):
            t = math.pi * k / 3
            m.tube((xx - math.cos(t) * 0.9, -math.sin(t) * 0.9, 4.6), (xx + math.cos(t) * 0.9, math.sin(t) * 0.9, 4.6), 0.05, "steell", seg=4)
        m.note("smoke", xx, 0, 4.8, r=1.3, steam=1)
    m.pipe([(-l / 2 - 0.5, 1.0, 0.3), (-l / 2 - 0.5, 1.0, 2.8), (-l / 2 + 0.2, 1.0, 2.8)], 0.16, "maching", 8)
    return m.pop(o)


def wall_pipes(m, axis, fixed, out, a0, a1, z, colours=("galv", "maching", "warn"), r=0.13):
    """Bundle of pipes on brackets along a wall."""
    f = m._on_wall(axis, fixed, out)
    for i, c in enumerate(colours):
        m.tube(f(a0, 0.3 + i * r * 2.6, z), f(a1, 0.3 + i * r * 2.6, z), r, c, seg=8)
    n = max(1, int(abs(a1 - a0) / 3))
    for i in range(n + 1):
        m.wbox(axis, fixed, out, a0 + (a1 - a0) * i / n, 0, z - r - 0.1, 0.1, 0.35 + len(colours) * r * 2.6, 0.1, "steel")
    return m


# =============================================================== bulk goods ==
def belt(m, a, b, w=1.9, h=2.2, c="siding", legs=3, foot=0.1):
    """Closed conveyor gallery that climbs from one place to another, with small windows and trestle legs."""
    a, b = Vector(a), Vector(b)
    d = Vector((b.x - a.x, b.y - a.y, 0)).normalized()
    s = Vector((-d.y, d.x, 0)) * w / 2
    up = Vector((0, 0, h))
    m.hull([tuple(p + k * s + t) for p in (a, b) for k in (-1, 1) for t in (Vector(), up)], c, bev=0)
    e = s * 1.12
    m.hull([tuple(p + k * e + up + Vector((0, 0, t))) for p in (a, b) for k in (-1, 1) for t in (0, 0.1)], "galv", bev=0)
    n = max(2, int((b - a).length / 3.4))
    for i in range(n):
        p0, p1 = a.lerp(b, (i + 0.3) / n), a.lerp(b, (i + 0.7) / n)
        for k in (-1, 1):
            q = [p0 + s * k * 1.015 + Vector((0, 0, h * 0.45)), p1 + s * k * 1.015 + Vector((0, 0, h * 0.45)), p1 + s * k * 1.015 + Vector((0, 0, h * 0.78)), p0 + s * k * 1.015 + Vector((0, 0, h * 0.78))]
            if (q[1] - q[0]).cross(q[2] - q[0]).dot(s * k) < 0:
                q = [q[1], q[0], q[3], q[2]]
            m._face([tuple(v) for v in q], "blue", "glass", glass=3 * 16 + 1)
    for i in range(legs):
        p = a.lerp(b, (i + 1) / (legs + 1))
        if p.z < 1.5:
            continue
        for k in (-1, 1):
            m.tube((p.x + s.x * k * 1.5, p.y + s.y * k * 1.5, foot), (p.x + s.x * k * 0.9, p.y + s.y * k * 0.9, p.z), 0.14, "steel", seg=6)
        for t in (0.35, 0.7):
            q = s * (1.5 - 0.6 * t)
            m.tube((p.x + q.x, p.y + q.y, foot + (p.z - foot) * t), (p.x - q.x, p.y - q.y, foot + (p.z - foot) * t), 0.08, "steel", seg=5)
    return m


def silo(m, x, y, r=1.6, h=9.0, c="steell", legs=2.6):
    """Bunker on legs with a cone, a ladder and a filter on top."""
    for a in range(4):
        t = math.pi / 4 + a * math.pi / 2
        m.box(x + math.cos(t) * r * 0.9, y + math.sin(t) * r * 0.9, 0.1, 0.22, 0.22, legs + r * 0.8, "steel")
    m.cyl(x, y, legs - 0.6, 0.22, r, c, r2=r, seg=20).cyl(x, y, legs - 0.6 + r, r, h - legs - r + 0.6, c, seg=22).cyl(x, y, h, r, r * 0.3, c, r2=0.3, seg=22)
    for k in range(1, 4):
        m.cyl(x, y, legs - 0.6 + r + (h - legs - r) * k / 4, r * 1.015, 0.08, "galv", seg=22)
    m.cbox(x, y, h + r * 0.2, 0.8, 0.8, 0.9, "siding", 0.04)
    return m.ladder(x, y - r - 0.14, 0.4, h + 0.6)


def scrap_bins(m, x, y, n=3, w=3.4, d=4.0, heap=None, rz=0):
    """Open concrete boxes, each with its own sort of scrap, chips or sand."""
    o = m.push(x, y, 0, rz)
    for i in range(n + 1):
        m.box((i - n / 2) * w, 0, 0.1, 0.35, d, 1.8, "conc")
    m.box(0, d / 2, 0.1, n * w + 0.35, 0.35, 1.8, "conc")
    kinds = ["rust rust steel", "steell steel", "rust dark steel", "copper brass rust"]
    for i in range(n):
        xx = (i + 0.5 - n / 2) * w
        (heap or _heap)(m, xx, 0.1, min(w, d) * 0.42, kinds[i % len(kinds)].split())
        text_on(m, str(i + 1), "x", -d / 2, -1, (i - n / 2) * w, 1.2, 0.3)
    return m.pop(o)


def _heap(m, x, y, r, colours, n=34):
    q = m.rnd
    m.cyl(x, y, 0.1, r, r * 0.55, colours[0], r2=r * 0.25, seg=10)
    for _ in range(n):
        a, d = q.uniform(0, 6.28), q.uniform(0, r)
        o = m.push(x + math.cos(a) * d, y + math.sin(a) * d, 0.1 + (r - d) * 0.6, q.uniform(0, 180))
        m.box(0, 0, 0, q.uniform(0.3, 0.9), q.uniform(0.08, 0.35), q.uniform(0.06, 0.3), q.choice(colours), bottom=True)
        m.pop(o)


def bar_store(m, x, y, l=9.0, rz=0, rows=4, c="steel"):
    """Cantilever rack for bars, tubes and sections as they come from the rolling mill."""
    o = m.push(x, y, 0.15, rz)
    n = max(3, round(l / 2.2))
    for i in range(n):
        xx = -l / 2 + 0.5 + i * (l - 1.0) / (n - 1)
        m.box(xx, 0, 0, 0.22, 0.3, rows * 0.85 + 0.5, "machineb").box(xx, 0, 0, 0.26, 2.4, 0.16, "machineb")
        for k in range(rows):
            m.box(xx, 0, 0.5 + k * 0.85, 0.14, 2.2, 0.12, "machineb", bottom=True)
    for k in range(rows):
        for s in (-1, 1):
            for j in range(4):
                e = m.rnd.uniform(0, 0.5)
                yy, zz = s * (0.3 + j * 0.22), 0.71 + k * 0.85
                if (k + (s > 0)) % 2:
                    m.tube((-l / 2 + e, yy, zz), (l / 2 - e, yy, zz), 0.09, c, seg=7)
                else:
                    m.box(0, yy, zz - 0.09, l - e * 2, 0.15, 0.15, "rust")
    return m.pop(o)


# ============================================================ small buildings ==
def gatehouse(m, x, y, rz=0):
    """Glazed checker's booth at a scale or a gate."""
    o = m.push(x, y, 0, rz)
    m.box(0, 0, 0.1, 2.6, 2.4, 1.0, "brickw").box(0, 0, 2.7, 3.2, 3.0, 0.2, "concl", bottom=True)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * 1.2, b * 1.1, 1.1, 0.2, 0.2, 1.6, "frame")
    for s in (-1, 1):
        m.pane("x", s * 1.18, s, 0, 1.15, 2.2, 1.5, 0.0, 3 * 16 + 2).pane("y", s * 1.28, s, 0, 1.15, 2.0, 1.5, 0.0, 3 * 16 + 2)
    return m.pop(o)


def scales(m, x, y, l=9.0, rz=0):
    """Weighbridge in the ground with its booth: every lorry is weighed on its way in and out."""
    o = m.push(x, y, 0, rz)
    m.box(0, 0, 0.1, l + 0.5, 3.5, 0.07, "conc").box(0, 0, 0.16, l, 3.0, 0.03, "diamond")
    for s in (-1, 1):
        m.mark(-l / 2, s * 1.65, l / 2, s * 1.65, 0.19)
    m.pop(o)
    o = m.push(x, y, 0, rz)
    gatehouse(m, 0, 3.4)
    return m.pop(o)


def fire_post(m, x, y, rz=0):
    """Red board with hooks, buckets and a sand box."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0.9, 1.7, 0.08, 1.1, "warn", bottom=True)
    for s in (-0.75, 0.75):
        m.box(s, 0, 0, 0.08, 0.08, 2.1, "warn")
    for k in (-0.45, 0.45):
        m.cyl(k, -0.15, 1.2, 0.1, 0.28, "warn", r2=0.15, seg=10)
    m.tube((-0.7, -0.08, 1.75), (0.7, -0.08, 1.75), 0.03, "wood", seg=5)
    m.hull([(a * 0.7, b * w, z) for a in (-1, 1) for b in (-1, 1) for w, z in ((0.35, 0), (0.35, 0.5), (0.1, 0.66))], "warn").pop(o)
    return m


def annex_gate(m, axis, fixed, out, at, w, h, sign="", c="maching"):
    """Gate with the painted frame and the sign that tells what goes through it."""
    for s in (-1, 1):
        for k in range(6):
            m.wbox(axis, fixed, out, at + s * (w / 2 + 0.36), 0, 0.2 + k * 0.4, 0.22, 0.05, 0.4, "yellow" if k % 2 else "black")
    gates(m, axis, fixed, at, w, h, c, out)
    if sign:
        m.wbox(axis, fixed, out, at, 0.0, h + 1.15, max(2.6, len(sign) * 0.42), 0.06, 0.62, "signal")
        text_on(m, sign, axis, fixed + out * 0.05, out, at, h + 1.3, 0.3)
    return m


__all__ = [n for n in dir() if not n.startswith("_") and n not in ("math", "Vector", "face_out", "gates", "wins")]
