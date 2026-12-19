"""Soviet building parts: arched brick fronts, precast panels with ribbon windows, shell vaults, high naves with low
aisles, roof lanterns, chimneys, cooling towers, pipe trestles and the small things around a works."""
import math

from mathutils import Vector

from interior import CUT

PI = math.pi


def face_out(m, pts, axis, out, c, mat="body", layer=None, glass=None):
    """Polygon on a wall, whichever way its corners run."""
    n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[0]))
    want = Vector((0, out, 0)) if axis == "x" else Vector((out, 0, 0))
    if n.dot(want) < 0:
        pts = [pts[1], pts[0], pts[3], pts[2]] if len(pts) == 4 else pts[::-1]
    return m._face(pts, c, mat, layer, glass=glass)


# ================================================================= openings ==
def wins(m, axis, fixed, out, a0, a1, z, h, n, w=None, c="frame", bars=None, sill=True, skip=()):
    """Row of simple windows: a frame, the glass and a sill. w: width of one, else they stand close together."""
    step = (a1 - a0) / n
    w = w or step - 0.3
    bars = bars or max(2, min(12, round(w / 0.75))) * 16 + max(2, min(9, round(h / 0.95)))
    for i in range(n):
        if i in skip:
            continue
        a = a0 + step * (i + 0.5)
        m.wbox(axis, fixed, out, a, -0.03, z - 0.07, w + 0.14, 0.07, h + 0.14, c)
        m.pane(axis, fixed, out, a, z, w, h, 0.05, bars)
        if sill:
            m.wbox(axis, fixed, out, a, 0, z - 0.15, w + 0.24, 0.15, 0.08, "galv")
    return m


def ribbon(m, axis, fixed, out, a0, a1, z, h, bay=6.0, c="framed"):
    """Strip of steel windows between the columns, the way large works are glazed."""
    n = max(1, round((a1 - a0) / bay))
    w = (a1 - a0) / n
    m.wbox(axis, fixed, out, (a0 + a1) / 2, -0.02, z - 0.12, a1 - a0 + 0.2, 0.2, 0.12, "concl")
    m.wbox(axis, fixed, out, (a0 + a1) / 2, -0.02, z + h, a1 - a0 + 0.2, 0.14, 0.1, "concl")
    for i in range(n):
        m.pane(axis, fixed, out, a0 + w * (i + 0.5), z, w - 0.16, h, 0.03, max(2, min(8, round(w / 0.95))) * 16 + max(1, min(9, round(h / 0.9))))
    for i in range(n + 1):
        m.wbox(axis, fixed, out, a0 + w * i, -0.02, z, 0.18, 0.12, h, c, bottom=False)
    return m


def arches(m, axis, fixed, out, a0, a1, z, h, n, w, c="brick", ring="brickd", key="concl", skip=()):
    """Row of windows with round heads. h: from the sill to the crown."""
    f = m._on_wall(axis, fixed, out)
    step, r, k_ = (a1 - a0) / n, w / 2, 8
    for i in range(n):
        if i in skip:
            continue
        a = a0 + step * (i + 0.5)
        m.pane(axis, fixed, out, a, z, w, h, 0.02, max(2, round(w / 0.65)) * 16 + max(3, min(12, round(h / 0.75))))
        s = z + h - r
        arc = [(a - r * math.cos(PI * k / k_), s + r * math.sin(PI * k / k_)) for k in range(k_ + 1)]
        far = [(a - (r + 0.3) * math.cos(PI * k / k_), s + (r + 0.3) * math.sin(PI * k / k_)) for k in range(k_ + 1)]
        for k in range(k_):
            e = a - r - 0.02 if k < k_ / 2 else a + r + 0.02
            face_out(m, [f(e, 0.045, z + h + 0.02), f(arc[k][0], 0.045, arc[k][1]), f(arc[k + 1][0], 0.045, arc[k + 1][1])], axis, out, c)
            face_out(m, [f(*q) for q in ((arc[k][0], 0.09, arc[k][1]), (arc[k + 1][0], 0.09, arc[k + 1][1]), (far[k + 1][0], 0.09, far[k + 1][1]), (far[k][0], 0.09, far[k][1]))], axis, out, ring)
            q = [Vector(f(far[k][0], 0, far[k][1])), Vector(f(far[k + 1][0], 0, far[k + 1][1])), Vector(f(far[k + 1][0], 0.09, far[k + 1][1])), Vector(f(far[k][0], 0.09, far[k][1]))]
            up = (q[1] - q[0]).cross(q[2] - q[0])
            m._face(q if up.z >= 0 else q[::-1], ring)
        for s_ in (-1, 1):
            m.wbox(axis, fixed, out, a + s_ * (r + 0.1), 0, z, 0.2, 0.09, s - z, ring, bottom=False)
        m.wbox(axis, fixed, out, a, 0, z - 0.16, w + 0.5, 0.2, 0.16, key)
        if key:
            m.wbox(axis, fixed, out, a, 0, z + h - 0.05, 0.3, 0.16, 0.45, key)
    return m


def pilasters(m, axis, fixed, out, a0, a1, n, z0, h, c, cap="concl", w=0.62, d=0.22, skip=()):
    for i in range(n + 1):
        if i in skip:
            continue
        a = a0 + (a1 - a0) * i / n
        m.wbox(axis, fixed, out, a, 0, z0, w, d, h, c, bottom=False)
        m.wbox(axis, fixed, out, a, 0, z0 + h - 0.4, w + 0.18, d + 0.1, 0.16, cap).wbox(axis, fixed, out, a, 0, z0, w + 0.14, d + 0.08, 0.35, cap)
    return m


def crown(m, x, y, sx, sy, z, c="concl", teeth=True, sides="s"):
    """Classical cornice in three steps, with teeth on the given sides."""
    for dz, o, h in ((0, 0.12, 0.2), (0.36, 0.34, 0.14), (0.5, 0.46, 0.12)):
        m.box(x, y, z + dz, sx + o * 2, sy + o * 2, h, c, bottom=True, step=6)
    m.box(x, y, z + 0.2, sx + 0.16, sy + 0.16, 0.16, c, step=6)
    if teeth:
        for s in sides:
            axis, fixed, out, a, l = {"s": ("x", y - sy / 2, -1, x, sx), "n": ("x", y + sy / 2, 1, x, sx), "w": ("y", x - sx / 2, -1, y, sy), "e": ("y", x + sx / 2, 1, y, sy)}[s]
            n = int(l / 0.75)
            for i in range(n):
                m.wbox(axis, fixed, out, a - l / 2 + (i + 0.5) * l / n, 0.06, z + 0.2, 0.3, 0.2, 0.16, c)
    return m


def gates(m, axis, fixed, at, w, h, c="maching", out=-1, z=0.15, frame="framed", lamp=True):
    """Steel gate with two leaves, braces, a row of panes and a wicket door."""
    c = {"maching": "gate", "green": "gate", "rollerg": "gate", "ting": "gate", "plankg": "woodd", "plankb": "woodd"}.get(c, c)   # no green gates (user, 2026-12-17)
    def wb(a, o, zz, ww, d, hh, col):
        return m.wbox(axis, fixed, out, a, o, zz, ww, d, hh, col)
    f = m._on_wall(axis, fixed, out)
    for s in (-1, 1):
        wb(at + s * (w / 2 + 0.12), -0.02, z, 0.24, 0.16, h + 0.2, frame)
        a = at + s * w / 4
        wb(a, 0, z + 0.06, w / 2 - 0.03, 0.07, h - 0.06, c)
        for zz in (z + 0.1, z + h * 0.45, z + h - 0.2):
            wb(a, 0.07, zz, w / 2 - 0.1, 0.04, 0.12, c)
        for k in (-1, 1):
            wb(a + k * (w / 4 - 0.1), 0.07, z + 0.1, 0.12, 0.04, h - 0.2, c)
        face_out(m, [f(*q) for q in ((a - w / 4 + 0.1, 0.105, z + 0.2), (a - w / 4 + 0.24, 0.105, z + 0.2), (a + w / 4 - 0.1, 0.105, z + h * 0.45), (a + w / 4 - 0.24, 0.105, z + h * 0.45))], axis, out, c)
        m.pane(axis, fixed, out, a, z + h * 0.62, w / 2 - 0.7, h * 0.24, 0.085, max(2, round(w / 2 / 0.6)) * 16 + 2)
    if w > 3.8:
        wb(at - w / 4, 0.075, z + 0.1, 0.86, 0.05, 1.95, frame).wbox(axis, fixed, out, at - w / 4, 0.1, z + 0.14, 0.78, 0.04, 1.87, c)
        wb(at - w / 4 + 0.3, 0.14, z + 1.0, 0.05, 0.06, 0.18, "steell")
    wb(at, 0.0, z + h, w + 0.5, 0.2, 0.26, frame).wbox(axis, fixed, out, at, 0.02, z - 0.02, w + 0.1, 0.9, 0.035, "concd")
    return m.lamp(axis, fixed, out, at, z + h + 0.62) if lamp else m


def canopy(m, axis, fixed, out, at, w, d, z, posts=True, c="concl"):
    """Concrete slab over an entrance."""
    f = m._on_wall(axis, fixed, out)
    m.wbox(axis, fixed, out, at, 0, z, w, d, 0.2, c).wbox(axis, fixed, out, at, 0, z + 0.2, w - 0.2, d - 0.1, 0.04, "felt")
    if posts:
        for s in (-1, 1):
            x, y, _ = f(at + s * (w / 2 - 0.25), d - 0.3, 0)
            m.cyl(x, y, 0.15, 0.11, z - 0.15, "galv", seg=10)
    return m


def steps(m, axis, fixed, out, at, w, n=4, rise=0.15, run=0.32, top=1.2, c="concl"):
    """Flight of steps up to a door, with a landing."""
    for k in range(n):
        m.wbox(axis, fixed, out, at, 0, 0.15 + (n - 1 - k) * rise, w, top + k * run, rise, c)
    return m


def entrance(m, axis, fixed, out, at, w=2.2, h=2.6, z=0.15, c="woodd"):
    """Wooden double door with panes above it."""
    if axis == "x" and out == -1:
        m.note("door", at, fixed, 0, w=round(w, 2))
    m.wbox(axis, fixed, out, at, -0.02, z, w + 0.3, 0.12, h + 0.8, "frame")
    for s in (-1, 1):
        m.wbox(axis, fixed, out, at + s * w / 4, 0.06, z, w / 2 - 0.03, 0.08, h, c).pane(axis, fixed, out, at + s * w / 4, z + 1.1, w / 2 - 0.36, h - 1.35, 0.15, 16 + 2)
        m.wbox(axis, fixed, out, at + s * 0.1, 0.14, z + 0.95, 0.04, 0.07, 0.3, "brass")
    return m.pane(axis, fixed, out, at, z + h + 0.08, w, 0.6, 0.11, 4 * 16 + 1)


# =================================================================== blocks ==
def block(m, x, y, sx, sy, h, c, floors=2, sides="snwe", bay=3.0, win=1.5, high=1.7, plinth="concd", units=2, style="win",
          roof=True, frame="frame", z0=None, skip=None, band=None):
    """A solid building for offices, stores and plant rooms. style: win, arch or ribbon. skip: {side: [windows left out below]}."""
    if not hasattr(m, "main"):   # the first block is the house, see Core.trim
        m.main = (x, y, sx, sy)
    m.box(x, y, 0.15, sx, sy, h, c, step=4)
    if plinth:
        m.box(x, y, 0.15, sx + 0.14, sy + 0.14, 0.75, plinth, step=5).box(x, y, 0.9, sx + 0.2, sy + 0.2, 0.06, "galv", step=8)
    fh = h / floors
    if band:
        for k in range(1, floors):
            m.box(x, y, 0.15 + k * fh - 0.1, sx + 0.12, sy + 0.12, 0.22, band, bottom=True, step=8)
    for s in sides:
        axis, fixed, out, a, l = {"s": ("x", y - sy / 2, -1, x, sx), "n": ("x", y + sy / 2, 1, x, sx), "w": ("y", x - sx / 2, -1, y, sy), "e": ("y", x + sx / 2, 1, y, sy)}[s]
        n = max(1, int((l - 1.0) / bay))
        for k in range(floors):
            zz = 0.15 + k * fh + (z0 or min(1.15, fh - high - 0.45))
            off = (skip or {}).get(s, ()) if k == 0 else ()
            if style == "ribbon" and not off:
                ribbon(m, axis, fixed, out, a - l / 2 + 0.5, a + l / 2 - 0.5, zz, high, bay)
            elif style == "arch":
                arches(m, axis, fixed, out, a - l / 2 + 0.5, a + l / 2 - 0.5, zz, high, n, win, c, "concl", "concl", skip=off)
            else:
                wins(m, axis, fixed, out, a - l / 2 + 0.5, a + l / 2 - 0.5, zz, high, n, win, frame, skip=off)
    return m.rooftop(x, y, 0.15 + h, sx + 0.1, sy + 0.1, units) if roof else m


def slate(m, x, y, z, sx, sy, h, c="roofl", wall="brick", over=0.6, along="x"):
    """Pitched roof of corrugated sheets, the ridge along x or y."""
    if along == "x":
        return m.gable(x, y, z, sx, sy, h, c, wall, over)
    o = m.push(x, y, 0, 90)
    m.gable(0, 0, z, sy, sx, h, c, wall, over)
    return m.pop(o)


def hipped(m, x, y, z, sx, sy, h, c="roofr", over=0.5):
    """Roof that slopes to all four sides."""
    a, b = sx / 2 + over, sy / 2 + over
    r = max(0.0, a - b)
    s = max(0.0, b - a)
    p = [(x - a, y - b, z), (x + a, y - b, z), (x + a, y + b, z), (x - a, y + b, z)]
    u, v = (x - r, y - s, z + h), (x + r, y + s, z + h)
    if r >= s:
        m._face([p[0], p[1], v, u], c)
        m._face([p[2], p[3], u, v], c)
        m._face([p[1], p[2], v], c)
        m._face([p[3], p[0], u], c)
    else:
        m._face([p[0], p[1], u], c)
        m._face([p[2], p[3], v], c)
        m._face([p[1], p[2], v, u], c)
        m._face([p[3], p[0], u, v], c)
    m.box(x, y, z - 0.16, a * 2, b * 2, 0.16, "ledge", bottom=True, step=8)
    m.tube(u, v, 0.12, c, seg=6, layer="plain") if (Vector(u) - Vector(v)).length > 0.2 else None
    return m


def lantern(m, x, y, z, l, w=6.0, h=2.2, along="x", c="framed", roof="felt"):
    """Glazed lantern on a roof that gives light and lets the hot air out."""
    o = m.push(x, y, 0, 0 if along == "x" else 90)
    m.box(0, 0, z, l, w, 0.5, "concl", step=6)
    n = max(1, round(l / 3.0))
    for s in (-1, 1):
        for i in range(n):
            xx, d = -l / 2 + (i + 0.5) * l / n, l / n / 2 - 0.06
            q = [(xx - d, s * (w / 2 - 0.05), z + 0.5), (xx + d, s * (w / 2 - 0.05), z + 0.5), (xx + d, s * (w / 2 - 0.45), z + h), (xx - d, s * (w / 2 - 0.45), z + h)]
            m.seed = m.rnd.random()
            m.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=4 * 16 + 2)
            m.seed = 0.5
            m.tube((xx - d, s * (w / 2 - 0.03), z + 0.5), (xx - d, s * (w / 2 - 0.43), z + h), 0.06, c, seg=4, smooth=False)
    for s in (-1, 1):
        q = [(s * (l / 2 - 0.02), -w / 2 + 0.05, z + 0.5), (s * (l / 2 - 0.02), w / 2 - 0.05, z + 0.5), (s * (l / 2 - 0.02), w / 2 - 0.45, z + h), (s * (l / 2 - 0.02), -w / 2 + 0.45, z + h)]
        m._face(q if s > 0 else q[::-1], "siding")
    m.box(0, 0, z + h, l + 0.5, w - 0.3, 0.16, "galv", bottom=True, step=6).box(0, 0, z + h + 0.16, l + 0.4, w - 0.4, 0.06, roof, step=5)
    return m.pop(o)


def shells(m, x0, x1, y0, y1, z, n, rise=2.6, c="roofl", glaze=True, rim="concl", lights=True):
    """Row of thin concrete vaults, glazed at both ends."""
    w = (x1 - x0) / n
    half, seg = w / 2, 12
    r = (half * half + rise * rise) / (2 * rise)
    t0 = math.asin(min(1.0, half / r))
    for i in range(n):
        x = x0 + (i + 0.5) * w
        pts = [(x + r * math.sin(t), z + rise - r + r * math.cos(t)) for t in (-t0 + 2 * t0 * k / seg for k in range(seg + 1))]
        nrm = [Vector((math.sin(t), 0, math.cos(t))) for t in (-t0 + 2 * t0 * k / seg for k in range(seg + 1))]
        k_ = max(1, math.ceil((y1 - y0) / 6))
        for k in range(seg):
            (xa, za), (xb, zb) = pts[k], pts[k + 1]
            for j in range(k_):
                a, b = y0 + (y1 - y0) * j / k_, y0 + (y1 - y0) * (j + 1) / k_
                m._face([(xa, a, za), (xb, a, zb), (xb, b, zb), (xa, b, za)], c, nrm=[nrm[k], nrm[k + 1], nrm[k + 1], nrm[k]])
            for yy, out in ((y0, -1), (y1, 1)):
                f = [(xa, yy, z), (xb, yy, z), (xb, yy, zb), (xa, yy, za)]
                if glaze and 0 < k < seg - 1:
                    f = [(xa + 0.05, yy, z + 0.12), (xb - 0.05, yy, z + 0.12), (xb - 0.05, yy, zb - 0.1), (xa + 0.05, yy, za - 0.1)]
                    m._face(f if out < 0 else [f[1], f[0], f[3], f[2]], "blue", "glass", glass=16 + 3)
                else:
                    m._face(f if out < 0 else [f[1], f[0], f[3], f[2]], rim)
        for yy in (y0 - 0.06, y1 + 0.06):
            for a, b in zip(pts, pts[1:]):
                m.hull([(q[0], yy + e, q[1] + d) for q in (a, b) for e in (-0.14, 0.14) for d in (-0.22, 0.1)], rim, bev=0)
        if lights:   # round skylights
            for j in range(int((y1 - y0 - 3) / 5)):
                yy = y0 + 4 + j * 5
                m.cyl(x, yy, z + rise - 0.1, 0.95, 0.45, "concl", seg=16).ball(x, yy, z + rise + 0.33, 0.86, "blue", 16, 6, 0.4, mat="glass", half=True)
    for i in range(n + 1):
        m.box(x0 + i * w, (y0 + y1) / 2, z - 0.1, 0.5, y1 - y0, 0.35, "galv", bottom=True, step=6)
    return m


def nave(m, X, W, y0, y1, ya, yb, low, high, rise, c, roof="roofl", aisle="felt", clear=2.6, bay=6.0):
    """The shell over the walls of a hall (see interior.walls, as high as low) with a high middle part from ya to yb."""
    m.part("shell")
    x0, x1 = X - W / 2, X + W / 2
    z = 0.15 + low
    for yy, e, s in ((ya, y0, -1), (yb, y1, 1)):
        if abs(yy - e) < 0.3:
            m.box(X, yy - s * 0.15, z, W, 0.3, high - low, c, step=4)
            continue
        m.box(X, yy - s * 0.15, z, W, 0.3, high - low, c, step=4)
        q = [(x0 - 0.2, e + s * 0.5, z), (x1 + 0.2, e + s * 0.5, z), (x1 + 0.2, yy, z + 1.2), (x0 - 0.2, yy, z + 1.2)]
        m.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), aisle, step=4)
        m.box(X, e + s * 0.5, z - 0.22, W + 0.4, 0.12, 0.24, "galv", bottom=True, step=6)
        for xx, k in ((x0, -1), (x1, 1)):
            t = [(xx, e, z), (xx, yy, z), (xx, yy, z + 1.2)]
            if (Vector(t[1]) - Vector(t[0])).cross(Vector(t[2]) - Vector(t[0])).x * k < 0:
                t = t[::-1]
            m._face(t, c)
    for xx, s in ((x0, 1), (x1, -1)):
        m.box(xx + s * 0.15, (ya + yb) / 2, z, 0.3, yb - ya - 0.6, high - low, c, step=4)
    zz = 0.15 + high
    m.gable(X, (ya + yb) / 2, zz, W, yb - ya, rise, roof, c, over=0.5)
    for yy, s in ((ya, -1), (yb, 1)):
        a = z + 1.6 if abs(yy - (y0 if s < 0 else y1)) > 0.3 else z + 0.4
        ribbon(m, "x", yy, s, x0 + 0.8, x1 - 0.8, a, min(clear, zz - a - 0.6), bay)
    return m


# ==================================================================== roofs ==
def coal_heap(m, x, y, w, d, h):
    """Coal tipped against the back wall of a store (towards +y), with lumps that rolled down."""
    nx, ny, r = max(6, int(w / 0.8)), max(6, int(d / 0.8)), m.rnd
    z = {}
    for i in range(nx + 1):
        for j in range(ny + 1):
            u, v = -1 + 2 * i / nx, j / ny
            e = max(0.0, 1 - u ** 4 * 0.75) * min(1.0, v * 1.5) ** 0.8
            e *= 0.8 + 0.2 * math.cos(u * 5.1 + 1)
            z[i, j] = (x + u * w / 2, y + (v - 0.5) * d, 0.12 + e * h * r.uniform(0.9, 1.0) if v else 0.11)
    for i in range(nx):
        for j in range(ny):
            m._face([Vector(z[k]) for k in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))], "coal")
    for _ in range(int(w * 5)):
        i, j, a = r.randrange(nx), r.randrange(ny), r.uniform(0.08, 0.2)
        c = z[i, j]
        m.hull([(c[0] + r.uniform(-a, a), c[1] + r.uniform(-a, a), c[2] + 0.04 + r.uniform(-a, a)) for _ in range(7)], "coal")
    return m


def deflector(m, x, y, z, r=0.4, h=1.2):
    """Round ventilator with a wind ring and a cap."""
    m.cyl(x, y, z, r * 1.5, 0.2, "concl", seg=12).cyl(x, y, z, r, h, "galv", seg=14)
    m.cyl(x, y, z + h * 0.72, r * 1.5, r * 1.1, "galv", seg=16).cyl(x, y, z + h * 0.72 + r * 1.1, r * 0.95, 0.04, "black", seg=12)
    return m.cyl(x, y, z + h * 0.72 + r * 1.35, r * 1.3, r * 0.45, "galv", 0.05, seg=16)


def row(m, fn, x0, y0, x1, y1, n, *a, **k):
    for i in range(n):
        t = (i + 0.5) / n
        fn(m, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, *a, **k)
    return m


# ================================================================ surroundings ==
def chimney(m, x, y, r, h, striped=True, c="conc", z=0.1):
    """Tall concrete chimney, red and white at the top, with platforms, warning lights and a ladder. Smoke rises from it."""
    top = r * 0.58
    m.cyl(x, y, z, r * 1.5, 0.7, "concd", seg=24)
    n = 12
    for k in range(n):
        a, b = k / n, (k + 1) / n
        col = c if not striped or k < n - 5 else ("warn", "frame")[(n - 1 - k) % 2]
        m.cyl(x, y, z + h * a, r + (top - r) * a, h / n, col, r2=r + (top - r) * b, seg=24, layer="conc")
    m.cyl(x, y, z + h, top * 1.06, 0.2, "concd", seg=24).cyl(x, y, z + h + 0.16, top * 0.84, 0.06, "black", seg=20)
    for k in (0.5, 0.75, 0.97):
        rr, zz = r + (top - r) * k, z + h * k
        m.cyl(x, y, zz, rr + 0.9, 0.08, "steel", seg=18)
        m.rail([(x + math.cos(t) * (rr + 0.84), y + math.sin(t) * (rr + 0.84), zz) for t in (2 * PI * i / 12 for i in range(13))], 1.0, "steell", posts=True)
        for t in (0.8, 3.9):
            m.ball(x + math.cos(t) * (rr + 0.9), y + math.sin(t) * (rr + 0.9), zz + 1.2, 0.14, "warn", 8, 6, mat="hot")
    m.ladder(x, y - r - 0.14, z + 0.6, z + h * 0.97, 0, -1, lean=-(r - top) * 0.97)
    return m.note("smoke", x, y, z + h + 0.5, r=round(top * 2.4, 1))


def brickstack(m, x, y, r, h, c="brick", smoke=2.4):
    """Old works chimney: square base, round shaft, iron hoops and a stepped head."""
    m.box(x, y, 0.1, r * 2.9, r * 2.9, h * 0.16, c).box(x, y, 0.1 + h * 0.16, r * 3.1, r * 3.1, 0.3, "concl", bottom=True)
    b, top = 0.4 + h * 0.16, r * 0.72
    m.cyl(x, y, b, r * 1.16, 0.5, "brickd", seg=20).cyl(x, y, b, r, h - b, c, r2=top, seg=22)
    for k in range(1, int(h / 2.6)):
        zz = b + (h - b) * k / int(h / 2.6)
        m.cyl(x, y, zz, r + (top - r) * (zz - b) / (h - b) + 0.03, 0.09, "steel", seg=22)
    for d, o in ((1.5, 0.1), (1.0, 0.2), (0.5, 0.12)):
        m.cyl(x, y, h - d + 0.1, top + o, 0.4, "brickd", seg=22)
    m.cyl(x, y, h + 0.1, top * 0.8, 0.07, "black", seg=16).ladder(x, y - r - 0.16, b, h, 0, -1, lean=-(r - top))
    for k in (-1, 1):
        m.cyl(x + k * top, y, h, 0.025, 1.6, "steell", seg=4)
    return m.note("smoke", x, y, h + 0.5, r=smoke) if smoke else m


def cooling_tower(m, x, y, r, h):
    """Hyperbolic tower on slanted legs. Vapour rises from it."""
    foot, n, seg = 2.6, 12, 36
    neck, zn = r * 0.6, h * 0.78
    b = (zn - foot) / math.sqrt((r / neck) ** 2 - 1)

    def rad(zz):
        return neck * math.sqrt(1 + ((zz - zn) / b) ** 2)
    m.cyl(x, y, 0.1, r * 1.16, 0.7, "concd", seg=36).cyl(x, y, 0.8, r * 1.1, 0.03, "blue", seg=36, mat="glass")
    for i in range(seg):
        t0, t1, t2 = 2 * PI * (i - 0.5) / seg, 2 * PI * i / seg, 2 * PI * (i + 0.5) / seg
        q = (x + math.cos(t1) * rad(foot), y + math.sin(t1) * rad(foot), foot + 0.1)
        for t in (t0, t2):
            m.tube((x + math.cos(t) * r * 1.08, y + math.sin(t) * r * 1.08, 0.6), q, 0.16, "conc", seg=5, caps=False)
    for k in range(n):
        za, zb = foot + (h - foot) * k / n, foot + (h - foot) * (k + 1) / n
        for i in range(seg):
            t0, t1 = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
            for ins in (0, 1):
                if ins and k < n - 5:
                    continue
                o = -0.35 if ins else 0
                co = [(x + math.cos(t) * (rad(zz) + o), y + math.sin(t) * (rad(zz) + o), zz) for t, zz in ((t0, za), (t1, za), (t1, zb), (t0, zb))]
                nn = [Vector((math.cos(t), math.sin(t), 0)) * (-1 if ins else 1) for t in (t0, t1, t1, t0)]
                uv = [(t * r, zz) for t, zz in ((t0, za), (t1, za), (t1, zb), (t0, zb))]
                if ins:
                    co, nn, uv = co[::-1], nn[::-1], uv[::-1]
                m._face(co, "concd" if ins else "conc", nrm=nn, uv=uv)
    m.cyl(x, y, foot + (h - foot) * (n - 5) / n, rad(foot + (h - foot) * (n - 5) / n) - 0.3, 0.05, "black", seg=36)
    m.tube((x, y, h), (x, y, h + 0.25), rad(h) + 0.12, "concl", seg=36, caps=False)
    for i in range(seg):
        t0, t1 = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
        a, b_ = rad(h) + 0.12, rad(h) - 0.35
        m._face([(x + math.cos(t0) * b_, y + math.sin(t0) * b_, h + 0.25), (x + math.cos(t0) * a, y + math.sin(t0) * a, h + 0.25), (x + math.cos(t1) * a, y + math.sin(t1) * a, h + 0.25), (x + math.cos(t1) * b_, y + math.sin(t1) * b_, h + 0.25)], "concl")
    m._solid([(x - r, y - r, 0), (x + r, y + r, h)])
    return m.note("smoke", x, y, h - 1.0, r=round(r * 0.9, 1), steam=1)


def trestle(m, pts, z=4.2, pipes=((-0.45, 0.34, "galv"), (0.4, 0.26, "galv")), gap=7.0, loop=True, posts="conc"):
    """Pipes with tin jackets on portal posts along a way."""
    for a, b in zip(pts, pts[1:]):
        a, b = Vector((*a, 0)), Vector((*b, 0))
        l, d = (b - a).length, (b - a).normalized()
        s = Vector((-d.y, d.x, 0))
        n = max(1, round(l / gap))
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            m.box(p.x, p.y, 0.1, 0.35, 0.35, z - 0.1, posts)
            e0, e1 = p + s * 0.95, p - s * 0.95
            m.box(p.x, p.y, z - 0.05, abs(e0.x - e1.x) + 0.25, abs(e0.y - e1.y) + 0.25, 0.22, posts, bottom=True)
    for o, r, c in pipes:
        way = []
        for i, p in enumerate(pts):
            p = Vector((*p, 0))
            d0 = (p - Vector((*pts[i - 1], 0))).normalized() if i else None
            d1 = (Vector((*pts[i + 1], 0)) - p).normalized() if i < len(pts) - 1 else None
            u, v = d0 or d1, d1 or d0
            k = Vector((-u.y, u.x, 0)) + Vector((-v.y, v.x, 0))
            k = k / max(0.5, k.length_squared) * 2
            way.append(p + k * o + Vector((0, 0, z + 0.2 + r)))
        m.pipe([tuple(p) for p in way], r, c, 10, flange=3.2)
    return m


def cyclone(m, x, y, s=1.0, h=4.6, c="maching"):
    """Dust separator: a cylinder over a long cone on four legs."""
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * 0.8 * s, y + b * 0.8 * s, 0.15, 0.14, 0.14, h, "steel")
    m.box(x, y, h * 0.62, 1.9 * s, 1.9 * s, 0.12, "steel", bottom=True)
    m.cyl(x, y, h * 0.34, 0.18 * s, h * 0.4, c, r2=0.75 * s, seg=18).cyl(x, y, h * 0.74, 0.75 * s, h * 0.3, c, seg=18).cyl(x, y, h * 1.04, 0.3 * s, 0.8, c, seg=14)
    return m.cbox(x, y, 0.15, 1.1 * s, 1.1 * s, 0.9 * s, "rust", 0.04)


def pad(m, name, x, y, sx, sy):
    """Lawn with a high kerb where the modernisation name can be built. Its bushes are notes with bare=<name>, the foundation
    belongs to refit_<name>: the game shows one or the other. Nobody drives here, with or without it."""
    m.part("body")
    for a in (-1, 1):
        m.box(x, y + a * (sy / 2 - 0.1), 0.1, sx, 0.2, 0.4, "concl", step=6).box(x + a * (sx / 2 - 0.1), y, 0.1, 0.2, sy - 0.4, 0.4, "concl", step=6)
    m.box(x, y, 0.1, sx - 0.4, sy - 0.4, 0.3, "grass", step=3)
    r = m.rnd
    for _ in range(max(2, int(sx * sy / 8))):
        m.note("plant", x + r.uniform(-0.5, 0.5) * (sx - 2.0), y + r.uniform(-0.5, 0.5) * (sy - 2.0), 0.36,
               id=r.choice(("bush", "dense bush", "scrub", "scrub")), s=round(r.uniform(0.5, 0.85), 2), bare=name)
    m.part("refit_" + name).box(x, y, 0.1, sx + 0.1, sy + 0.1, 0.42, "concd", step=5)
    return m.part("body")


def lean_to(m, x, y, sx, sy, h, c="siding", roof="roofl", open_=False, rise=0.9):
    """Shed with a single slope that falls towards -y."""
    x0, x1, y0, y1 = x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2
    if open_:
        for a in range(max(2, round(sx / 4)) + 1):
            xx = x0 + 0.15 + a * (sx - 0.3) / max(2, round(sx / 4))
            m.box(xx, y0 + 0.15, 0.15, 0.2, 0.2, h, "steel").box(xx, y1 - 0.15, 0.15, 0.2, 0.2, h + rise - 0.1, "steel")
    else:
        m.box(x, y, 0.15, sx, sy, h, c, step=4)
        for xx, s in ((x0, -1), (x1, 1)):
            t = [(xx, y0, 0.15 + h), (xx, y1, 0.15 + h), (xx, y1, 0.15 + h + rise)]
            m._face(t if s > 0 else t[::-1], c)
        m._face([(x1, y1, 0.15 + h), (x0, y1, 0.15 + h), (x0, y1, 0.15 + h + rise), (x1, y1, 0.15 + h + rise)], c)
    q = [(x0 - 0.3, y0 - 0.4, 0.12 + h), (x1 + 0.3, y0 - 0.4, 0.12 + h), (x1 + 0.3, y1 + 0.2, 0.2 + h + rise), (x0 - 0.3, y1 + 0.2, 0.2 + h + rise)]
    m.quad(*q, roof, step=4)
    return m.quad(*[(a, b, c_ - 0.1) for a, b, c_ in (q[1], q[0], q[3], q[2])], roof, step=6)


def board(m, x, y, w=3.2, h=1.8, rz=0, c="maching"):
    """Notice board on two posts."""
    o = m.push(x, y, 0.15, rz)
    for s in (-1, 1):
        m.box(s * w * 0.42, 0, 0, 0.08, 0.08, 1.0 + h, "framed")
    m.box(0, 0, 0.9, w, 0.1, h, c, bottom=True).box(0, -0.06, 1.0, w - 0.2, 0.03, h - 0.2, "frame", bottom=True)
    for i in range(4):
        m.box(-w * 0.34 + i * w * 0.23, -0.08, 1.2 + (i % 2) * 0.15, w * 0.17, 0.02, h * 0.45, ("cream", "signal", "cream", "warn")[i], bottom=True)
    return m.pop(o)


def car(m, x, y, rz=0, c="cream", z=0.15):
    """Small saloon car of the time, for the parking places."""
    o = m.push(x, y, z, rz)
    m.hull([(a * 0.78, b, zz) for a in (-1, 1) for b, zz in ((-2.0, 0.3), (2.0, 0.3), (-2.05, 0.72), (2.02, 0.7), (-1.95, 0.86), (1.9, 0.82))], c, bev=0.06)
    m.hull([(a * w, b, zz) for a in (-1, 1) for b, zz, w in ((-1.5, 0.84, 0.74), (1.0, 0.84, 0.74), (-1.0, 1.4, 0.6), (0.35, 1.4, 0.6))], "black", bev=0.04)
    m.box(0, -0.33, 1.39, 1.16, 1.36, 0.045, c)
    for a in (-1, 1):
        for b in (-1.25, 1.3):
            m.wheel(a * 0.7, b, 0.3, 0.3, 0.18, hub="galv")
        m.tube((a * 0.55, 2.0, 0.6), (a * 0.55, 2.04, 0.6), 0.1, "frame", seg=10).box(a * 0.6, -2.06, 0.55, 0.2, 0.03, 0.14, "warn")
        m.tube((a * 0.74, 0.98, 0.86), (a * 0.6, 0.36, 1.4), 0.03, c, seg=4).tube((a * 0.74, -1.48, 0.86), (a * 0.6, -1.0, 1.4), 0.03, c, seg=4).box(a * 0.68, -0.3, 0.86, 0.05, 0.08, 0.54, c)
    for b in (-2.08, 2.06):
        m.box(0, b, 0.36, 1.5, 0.07, 0.12, "galv")
    return m.pop(o)


def fence(m, pts, h=2.2, c="concl"):
    """Precast concrete fence with a pattern of ribs."""
    for a, b in zip(pts, pts[1:]):
        a, b = Vector((*a, 0)), Vector((*b, 0))
        n = max(1, round((b - a).length / 3.0))
        rz = math.degrees(math.atan2(b.y - a.y, b.x - a.x))
        for i in range(n):
            p = a.lerp(b, (i + 0.5) / n)
            o = m.push(p.x, p.y, 0.1, rz)
            l = (b - a).length / n
            m.box(0, 0, 0, l - 0.06, 0.1, h, c).box(-l / 2, 0, 0, 0.2, 0.22, h + 0.1, "conc")
            for k in range(1, 4):
                for s in (-1, 1):
                    m.box(0, s * 0.06, h * k / 4, l - 0.3, 0.03, 0.1, c, bottom=True)
            m.pop(o)
    return m


def grow(m, x0, y0, x1, y1, n=3, c="grass"):
    """Strip of lawn with a kerb."""
    return m.box((x0 + x1) / 2, (y0 + y1) / 2, 0.1, abs(x1 - x0), abs(y1 - y0), 0.16, "concl").box((x0 + x1) / 2, (y0 + y1) / 2, 0.2, abs(x1 - x0) - 0.3, abs(y1 - y0) - 0.3, 0.1, c)
