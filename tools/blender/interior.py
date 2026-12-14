"""What is inside the halls: steel frames, cranes, machine tools, furnaces, conveyors, racks.

A hall is made of parts the game can handle on their own:
  body    floor, walls up to the cut height, everything outdoors
  inside  frame and machines, hidden while the hall is closed
  shell   upper walls and roof, taken away when the player looks inside
  anything else (crane_*, arm_*, ram_*, spin_*) moves.
"""
import math

from buildings import text  # noqa: F401

CUT = 1.35   # height of the walls that stay


# =================================================================== halls ==
def walls(m, x, y, sx, sy, h, c, gaps=(), plinth="concd", trim="ledge", cut=CUT):
    """Low wall into body, upper wall into shell. gaps: (side, centre, width) with side in n s e w."""
    t = 0.3
    x0, x1, y0, y1 = x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2
    m.part("body")
    for side in "snwe":
        a0, a1 = (x0, x1) if side in "sn" else (y0 + t, y1 - t)
        cur = a0
        for at, w in sorted((g[1], g[2]) for g in gaps if g[0] == side) + [(a1 + 0.0, 0.0)]:
            e = min(a1, at - w / 2)
            if e - cur > 0.05:
                mid, l = (cur + e) / 2, e - cur
                p = {"s": (mid, y0 + t / 2, l, t), "n": (mid, y1 - t / 2, l, t), "w": (x0 + t / 2, mid, t, l), "e": (x1 - t / 2, mid, t, l)}[side]
                m.box(p[0], p[1], 0.15, p[2], p[3], cut - 0.2, plinth).box(p[0], p[1], cut - 0.05, p[2] + 0.08, p[3] + 0.08, 0.06, trim)
            cur = at + w / 2
    m.part("shell")
    z, hh = cut, h + 0.15 - cut
    m.box(x, y0 + t / 2, z, sx, t, hh, c, step=4).box(x, y1 - t / 2, z, sx, t, hh, c, step=4)
    m.box(x0 + t / 2, y, z, t, sy - 2 * t, hh, c, step=4).box(x1 - t / 2, y, z, t, sy - 2 * t, hh, c, step=4)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * sx / 2, y + b * sy / 2, z, 0.26, 0.26, hh, trim)
    m.box(x, y, 0.15 + h - 0.3, sx + 0.16, sy + 0.16, 0.3, trim)
    return m


def skylights(m, x, y, z, sx, sy, rise, n, w=1.6):
    """Glass strips on both slopes of a gable roof with the ridge along x."""
    for i in range(n):
        xx = x - sx / 2 + (i + 0.5) * sx / n
        for s in (-1, 1):
            for k in range(3):
                a, b = sy / 2 * (0.18 + k * 0.25), sy / 2 * (0.4 + k * 0.25)
                za, zb = (z + rise - rise * q / (sy / 2) + 0.07 for q in (a, b))
                q = [(xx - w / 2, y + s * b, zb), (xx + w / 2, y + s * b, zb), (xx + w / 2, y + s * a, za), (xx - w / 2, y + s * a, za)]
                m.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=17)
    return m


def monitor(m, x, y, z, l, w=2.2, h=1.1, c="framed"):
    """Raised ridge vent with glass sides."""
    m.box(x, y, z, l, w, h, c)
    n = max(2, int(l / 2.2))
    for s in (-1, 1):
        for i in range(n):
            m.pane("x", y + s * w / 2, s, x - l / 2 + (i + 0.5) * l / n, z + 0.15, l / n - 0.2, h - 0.35, 0.02, 2 * 16 + 1)
    return m.gable(x, y, z + h, l, w, 0.35, "roof", c, over=0.25)


def frame(m, x, y, sx, sy, h, step=6.5, rail=True, c="steel", part="inside"):
    """Steel columns along both long sides with brackets and crane rails."""
    m.part(part)
    n = max(1, round((sx - 1.2) / step))
    for s in (-1, 1):
        yy = y + s * (sy / 2 - 0.62)
        for i in range(n + 1):
            xx = x - sx / 2 + 0.75 + i * (sx - 1.5) / n
            m.box(xx, yy - 0.14, 0.15, 0.3, 0.04, h, c).box(xx, yy + 0.14, 0.15, 0.3, 0.04, h, c).box(xx, yy, 0.15, 0.04, 0.26, h, c)
            m.box(xx, yy, 0.15, 0.55, 0.55, 0.05, c)
            if rail:
                m.box(xx, yy - s * 0.32, h - 1.35, 0.2, 0.5, 0.3, c, bottom=True)
        if rail:
            m.box(x, yy - s * 0.42, h - 1.05, sx - 1.0, 0.26, 0.06, c, bottom=True).box(x, yy - s * 0.42, h - 0.99, sx - 1.0, 0.06, 0.36, c)
            m.box(x, yy - s * 0.42, h - 0.63, sx - 1.0, 0.26, 0.06, c, bottom=True).box(x, yy - s * 0.42, h - 0.57, sx - 1.0, 0.08, 0.08, "steell")
    return m


def crane(m, name, x, y, sy, h, c="yellow", load=None, tag="10 t", run=None):
    """Overhead travelling crane, its own part. Runs on the rails made by frame(). run: how far it may go along x."""
    m.note("crane", x, y, 0, part=name, run=run or [-6, 6])
    z = h - 0.45
    half = sy / 2 - 1.04
    m.part(name, (x, y, z))
    for dx in (-0.75, 0.75):
        m.box(x + dx, y, z + 0.18, 0.34, half * 2, 0.62, c, bottom=True)
    for s in (-1, 1):
        m.box(x, y + s * half, z - 0.02, 2.9, 0.3, 0.36, c, bottom=True)
        for dx in (-1.1, 1.1):
            m.tube((x + dx, y + s * half - 0.1, z + 0.02), (x + dx, y + s * half + 0.1, z + 0.02), 0.15, "steel", seg=10)
    m.rail([(x + 1.0, y - half, z + 0.8), (x + 1.0, y + half, z + 0.8)], 0.8, "steell")
    ty = y + half * 0.15
    m.cbox(x, ty, z + 0.8, 1.8, 1.4, 0.45, "grey", 0.05).tube((x - 0.6, ty, z + 1.35), (x + 0.6, ty, z + 1.35), 0.24, "steel", seg=12)
    drop = 2.1 if load else 1.3
    for dx in (-0.1, 0.1):
        m.tube((x + dx, ty, z + 0.8), (x + dx, ty, z - drop), 0.018, "black", seg=4)
    m.cbox(x, ty, z - drop - 0.45, 0.34, 0.24, 0.45, c, 0.04)
    if load == "ladle":
        ladle(m, x, ty, z - drop - 2.0)
    elif load == "barrel":
        for s in (-1, 1):
            m.tube((x, ty, z - drop - 0.45), (x, ty + s * 1.6, z - drop - 1.35), 0.02, "black", seg=4)
        m.tube((x, ty - 3.0, z - drop - 1.5), (x, ty + 3.0, z - drop - 1.5), 0.17, "steell", 0.11, 14)
    elif load == "beam":
        for s in (-1, 1):
            m.tube((x, ty, z - drop - 0.45), (x + s * 1.2, ty, z - drop - 1.2), 0.02, "black", seg=4)
            m.tube((x + s * 1.2, ty, z - drop - 1.3), (x + s * 1.2, ty, z - drop - 2.0), 0.02, "black", seg=4)
        m.box(x, ty, z - drop - 1.34, 2.8, 0.16, 0.2, c, bottom=True)
    text(m, tag, "y", x + 0.92, 1, y, z + 0.28, 0.36, "black")
    return m.part("inside")


def ladle(m, x, y, z):
    m.cyl(x, y, z, 0.5, 1.1, "rust", 0.66, seg=18).cyl(x, y, z + 1.06, 0.58, 0.02, "orange", seg=18, mat="hot")
    for s in (-1, 1):
        m.box(x + s * 0.74, y, z + 0.5, 0.08, 0.16, 1.1, "steel", bottom=True)
    return m.box(x, y, z + 1.55, 1.6, 0.16, 0.16, "steel", bottom=True)


# ================================================================ machines ==
def cnc(m, x, y, rz=0, c="smooth"):
    """Machining centre, 3.4 x 2.3 m, operator side at -y."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, 3.4, 2.2, 0.18, "framed").cbox(0, 0.1, 0.18, 3.3, 2.0, 2.05, c, 0.08)
    m.box(-0.35, -0.95, 0.75, 1.9, 0.08, 1.25, "framed").box(-0.35, -1.0, 0.95, 1.5, 0.03, 0.85, "black")
    m.box(0, -0.93, 0.3, 3.28, 0.05, 0.16, "signal").box(0.95, 0.35, 2.2, 1.0, 1.1, 0.5, "grey")
    m.box(1.25, -1.15, 1.1, 0.5, 0.16, 0.7, "framed").box(1.25, -1.24, 1.3, 0.38, 0.02, 0.34, "blue").tube((1.25, -0.95, 1.95), (1.25, -1.15, 1.85), 0.03, "framed", seg=4)
    m.tube((1.45, -0.7, 2.2), (1.45, -0.7, 2.75), 0.04, "green", seg=6)
    m.note("work", 0.5, -1.75).note("spark", -0.35, -0.8, 1.2, c="cool")
    m.box(-1.95, 0.2, 0.1, 0.5, 0.7, 0.9, "grey").box(-2.1, 0.2, 0.0, 0.7, 0.6, 0.35, "rollerb")   # chip conveyor and bin
    return m.pop(o)


def lathe(m, x, y, rz=0, l=4.2, work=0.16):
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, l, 0.9, 0.55, "rollerg").box(0, -0.12, 0.55, l * 0.92, 0.5, 0.28, "steel")
    m.cbox(-l / 2 + 0.55, 0, 0.55, 1.1, 0.95, 0.95, "rollerg", 0.05).tube((-l / 2 + 1.1, 0, 1.1), (-l / 2 + 1.32, 0, 1.1), 0.34, "steell", seg=16)
    m.tube((-l / 2 + 1.3, 0, 1.1), (l / 2 - 0.5, 0, 1.1), work, "steell", seg=12)
    m.cbox(l / 2 - 0.35, 0, 0.8, 0.5, 0.45, 0.55, "rollerg", 0.04).cbox(0.1, -0.1, 0.83, 0.7, 0.8, 0.18, "steel", 0.03).box(0.1, -0.5, 0.35, 0.5, 0.2, 0.5, "grey")
    m.box(0, 0.5, 0.55, l * 0.9, 0.05, 0.9, "grey")
    m.note("work", 0.1, -1.0).note("spark", 0.1, -0.1, 1.15, c="chips")
    return m.pop(o)


def press(m, name, x, y, rz=0, s=1.0, c="rollerb"):
    """Hydraulic press. Its ram is the part ram_<name>."""
    o = m.push(x, y, 0.15, rz)
    w = 1.15 * s
    m.box(0, 0, 0, 3.0 * s, 2.0 * s, 0.35, "concd").box(0, 0, 0.35, 2.7 * s, 1.5 * s, 0.6 * s, c)
    for k in (-1, 1):
        m.box(k * w, 0, 0.35, 0.36 * s, 1.1 * s, 3.5 * s, c)
        m.box(k * (w + 0.2 * s), 0, 1.6 * s, 0.05, 0.6 * s, 0.9 * s, "yellow")
    m.cbox(0, 0, 0.3 + 3.2 * s, 2.9 * s, 1.5 * s, 1.0 * s, c, 0.06).tube((0, 0, 0.3 + 4.2 * s), (0, 0, 0.3 + 4.8 * s), 0.34 * s, "steel", seg=14)
    m.note("work", 0.5 * s, -1.45 * s)
    m.box(1.9 * s, -0.3, 0, 0.6, 0.7, 1.5, "grey").box(1.9 * s, -0.66, 0.9, 0.4, 0.02, 0.3, "framed")
    keep = m.cur
    p = m.xf @ __import__("mathutils").Vector((0, 0, 2.2 * s))
    m.part("ram_" + name, tuple(p))
    m.box(0, 0, 1.95 * s, 1.7 * s, 1.0 * s, 0.4 * s, "steel", bottom=True).tube((0, 0, 2.3 * s), (0, 0, 3.6 * s), 0.2 * s, "steell", seg=12)
    m.cur = keep
    return m.pop(o)


def bench(m, x, y, rz=0, l=2.6, stuff=True):
    o = m.push(x, y, 0.15, rz)
    m.note("work", m.rnd.uniform(-l / 4, l / 4), -0.78)
    m.box(0, 0, 0.82, l, 0.8, 0.07, "wood", bottom=True)
    for a in (-1, 1):
        m.box(a * (l / 2 - 0.08), 0, 0, 0.07, 0.7, 0.82, "framed")
    m.box(-l / 4, 0.02, 0.35, l * 0.4, 0.66, 0.46, "rollerb").box(0, 0.38, 0.89, l, 0.04, 0.75, "grey")
    if stuff:
        r = m.rnd
        m.cbox(l / 2 - 0.4, -0.2, 0.89, 0.25, 0.3, 0.24, "warn", 0.03)
        for _ in range(4):
            m.box(r.uniform(-l / 2 + 0.2, l / 2 - 0.6), r.uniform(-0.25, 0.2), 0.89, r.uniform(0.1, 0.4), r.uniform(0.06, 0.2), r.uniform(0.04, 0.16), r.choice(("steel", "grey", "olive", "dark")))
        m.tube((0, 0.36, 1.6), (0, -0.05, 1.75), 0.02, "framed", seg=4).box(0, -0.1, 1.72, 0.7, 0.14, 0.05, "frame", bottom=True)
    return m.pop(o)


def robot(m, name, x, y, rz=0, s=1.0, c="orange"):
    """Six-axis arm on a plinth. The arm is the part arm_<name>, it turns around the plinth."""
    o = m.push(x, y, 0.15, rz)
    m.note("arm", 0, 0, 0, part="arm_" + name, tip=[0, round(1.45 * s, 2), round(-1.62 * s, 2)])
    m.cyl(0, 0, 0, 0.55 * s, 0.25, "concd", seg=16).cyl(0, 0, 0.25, 0.4 * s, 0.35 * s, "framed", seg=16)
    keep = m.cur
    m.part("arm_" + name, tuple(m.xf @ __import__("mathutils").Vector((0, 0, 0.6))))
    m.cyl(0, 0, 0.55 * s, 0.36 * s, 0.4 * s, c, seg=16).cbox(0, 0.05, 0.9 * s, 0.5 * s, 0.6 * s, 0.4 * s, c, 0.07)
    a, b, d = (0, 0.1 * s, 1.2 * s), (0, -0.35 * s, 2.35 * s), (0, -1.5 * s, 2.05 * s)
    m.tube(a, b, 0.17 * s, c, 0.14 * s, 10).tube((-0.25 * s, b[1], b[2]), (0.25 * s, b[1], b[2]), 0.21 * s, "framed", seg=12).tube(b, d, 0.15 * s, c, 0.1 * s, 10)
    m.tube((-0.14 * s, d[1], d[2]), (0.14 * s, d[1], d[2]), 0.13 * s, "framed", seg=10).tube(d, (0, d[1] - 0.12 * s, d[2] - 0.55 * s), 0.06 * s, "steel", 0.04 * s, 8)
    m.pipe([(0.15 * s, 0.2 * s, 0.9 * s), (0.2 * s, -0.2 * s, 2.6 * s), (0.1 * s, -1.2 * s, 2.45 * s), (0, d[1], d[2] - 0.1)], 0.035 * s, "black", 5)
    m.cur = keep
    return m.pop(o)


def rollers(m, x0, y0, x1, y1, w=0.9, z=0.72, c="galv"):
    """Roller conveyor between two points."""
    l = math.hypot(x1 - x0, y1 - y0)
    o = m.push((x0 + x1) / 2, (y0 + y1) / 2, 0.15, math.degrees(math.atan2(y1 - y0, x1 - x0)))
    for s in (-1, 1):
        m.box(0, s * w / 2, z - 0.16, l, 0.05, 0.2, c, bottom=True)
    m.note("line", -l / 2, 0, z + 0.02, l=round(l, 2), w=w)
    n = int(l / 0.34)
    for i in range(n):
        xx = -l / 2 + (i + 0.5) * l / n
        m.tube((xx, -w / 2, z - 0.04), (xx, w / 2, z - 0.04), 0.055, "steell", seg=5, caps=False)
    for i in range(max(2, int(l / 2.2) + 1)):
        xx = -l / 2 + 0.2 + i * (l - 0.4) / max(1, int(l / 2.2))
        for s in (-1, 1):
            m.box(xx, s * w * 0.46, 0, 0.07, 0.07, z - 0.14, "framed")
        m.box(xx, 0, 0.2, 0.05, w, 0.05, "framed")
    return m.pop(o)


def rack(m, x, y, l, levels=3, h=1.6, d=1.1, rz=0, loads="wood olive sandbag grey rollerb", fill=0.8):
    """Pallet racking, loads sit on three pallets per bay."""
    o = m.push(x, y, 0.15, rz)
    bays = max(1, round(l / 2.7))
    w = l / bays
    r, loads = m.rnd, loads.split()
    top = (levels - 1) * h + 0.9
    for i in range(bays + 1):
        for s in (-1, 1):
            m.box(-l / 2 + i * w, s * d / 2, 0, 0.09, 0.07, top + 0.4, "rollerb")
        for k in range(levels):
            m.box(-l / 2 + i * w, 0, 0.3 + k * h, 0.04, d, 0.04, "rollerb")
    for k in range(levels):
        z = k * h
        if k:
            for s in (-1, 1):
                m.box(0, s * d / 2, z - 0.12, l, 0.05, 0.12, "rust", bottom=True)
        for i in range(bays * 2):
            if r.random() > fill:
                continue
            xx = -l / 2 + (i + 0.5) * w / 2
            m.box(xx, 0, z, 1.1, d * 0.95, 0.12, "woodd").box(xx, 0, z + 0.12, 1.0, d * 0.85, r.uniform(0.45, 1.15), r.choice(loads))
    return m.pop(o)


def furnace(m, x, y, s=1.0, rz=0):
    """Tilting induction furnace on a platform, the melt glows on top."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0.9 * s, 0, 5.2 * s, 5.0 * s, 1.5 * s, "concd", top="grilled")
    m.cyl(0, 0, 0.5 * s, 1.35 * s, 2.0 * s, "rust", seg=24).cyl(0, 0, 2.5 * s, 1.45 * s, 0.22 * s, "steel", seg=24)
    m.cyl(0, 0, 2.66 * s, 1.0 * s, 0.08 * s, "orange", seg=24, mat="hot")
    m.note("melt", 0, 0, 2.8 * s).note("work", -1.2 * s, -2.6 * s, 0).note("work", 1.8 * s, 1.6 * s, 1.5 * s, 180)
    m.hull([(-0.35 * s, -1.2 * s, 2.35 * s), (0.35 * s, -1.2 * s, 2.35 * s), (-0.2 * s, -2.0 * s, 2.5 * s), (0.2 * s, -2.0 * s, 2.5 * s), (-0.35 * s, -1.2 * s, 2.7 * s), (0.35 * s, -1.2 * s, 2.7 * s)], "rust")
    for k in (-1, 1):
        m.box(k * 1.75 * s, 0, 1.5 * s, 0.4 * s, 1.2 * s, 1.3 * s, "steel").tube((k * 1.9 * s, -0.8 * s, 0.4 * s), (k * 1.6 * s, -0.9 * s, 2.2 * s), 0.12 * s, "steell", seg=10)
    m.box(1.7 * s, 2.6 * s, 1.5 * s, 1.2 * s, 0.8 * s, 1.5 * s, "grey").box(-1.6 * s, 2.7 * s, 1.5 * s, 1.5 * s, 0.6 * s, 1.1 * s, "grey")
    m.rail([(-2.55 * s, -1.4 * s, 1.5 * s), (-2.55 * s, 3.3 * s, 1.5 * s), (2.55 * s, 3.3 * s, 1.5 * s), (2.55 * s, -1.4 * s, 1.5 * s)], 1.0, "yellow", posts=True)
    for i in range(5):
        m.box(-3.0 * s, 2.9 * s - i * 0.3, 0.0, 0.8, 0.3, 1.5 * s - i * 0.28, "concd")
    return m.pop(o)


def oven(m, x, y, rz=0, w=3.6, d=4.6, h=3.0, c="grey"):
    """Chamber furnace with a glowing door gap."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, w, d, h, c)
    for k in range(5):
        m.box(0, -d / 2 + d * (k + 0.5) / 5, 0, w + 0.16, 0.12, h + 0.08, "framed")
    m.box(0, -d / 2 - 0.06, 0.35, w * 0.66, 0.1, h * 0.55, "orange", "hot").box(0, -d / 2 - 0.14, 0.95, w * 0.8, 0.16, h * 0.62, "rust", bottom=True)
    m.pipe([(0, d * 0.2, h), (0, d * 0.2, h + 1.6)], 0.28, "galv", 12)
    m.note("work", -w / 2 - 0.4, -d / 2 - 1.6, 0, -50)
    m.box(w / 2 + 0.5, -d / 2 + 0.6, 0, 0.6, 0.5, 1.7, "grey").box(0, -d / 2 - 1.8, 0, w * 0.7, 3.0, 0.3, "steel")
    return m.pop(o)


def hopper(m, x, y, rz=0, c="steell"):
    """Filling machine: hopper over a turntable."""
    o = m.push(x, y, 0.15, rz)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * 0.75, b * 0.6, 0, 0.09, 0.09, 2.5, "framed")
    m.cyl(0, 0, 0, 0.8, 0.8, "grey", seg=18).cyl(0, 0, 0.8, 0.75, 0.06, "steell", seg=18)
    for k in range(8):
        t = k * math.pi / 4
        m.cyl(math.cos(t) * 0.58, math.sin(t) * 0.58, 0.86, 0.08, 0.3, "brass", seg=8)
    m.cyl(0, 0, 1.3, 0.1, 0.6, c, seg=8).cyl(0, 0, 1.85, 0.12, 0.7, c, 0.75, seg=18).cyl(0, 0, 2.55, 0.75, 0.7, c, seg=18)
    m.note("work", 1.1, -1.0)
    m.box(1.15, -0.2, 0, 0.5, 0.6, 1.5, "grey").box(1.15, -0.52, 0.95, 0.36, 0.02, 0.3, "blue")
    return m.pop(o)


def engine(m, x, y, z, rz=0, s=1.0):
    """V engine."""
    o = m.push(x, y, z, rz)
    m.cbox(0, 0, 0.15 * s, 0.75 * s, 1.3 * s, 0.55 * s, "grey", 0.06)
    for k in (-1, 1):
        m.hull([(k * a * s, b * s, zz * s) for b in (-0.6, 0.6) for a, zz in ((0.08, 0.6), (0.42, 0.45), (0.62, 0.85), (0.3, 1.0))], "rollerg")
        for i in range(5):
            m.tube((k * 0.55 * s, (-0.5 + i * 0.25) * s, 0.65 * s), (k * 0.72 * s, (-0.5 + i * 0.25) * s, 0.5 * s), 0.05 * s, "rust", seg=6)
        m.tube((k * 0.74 * s, -0.6 * s, 0.48 * s), (k * 0.74 * s, 0.7 * s, 0.48 * s), 0.08 * s, "rust", seg=8)
    m.tube((0, -0.65 * s, 0.45 * s), (0, -0.78 * s, 0.45 * s), 0.32 * s, "steel", seg=16).box(0, 0, 0.95 * s, 0.35 * s, 1.0 * s, 0.14 * s, "steell")
    m.tube((0, 0.65 * s, 0.4 * s), (0, 0.85 * s, 0.4 * s), 0.4 * s, "steel", seg=18)
    return m.pop(o)


def stand(m, x, y, rz=0, eng=True):
    """Engine on an assembly trolley."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0.25, 1.1, 1.5, 0.1, "signal", bottom=True)
    for a in (-1, 1):
        for b in (-1, 1):
            m.wheel(a * 0.45, b * 0.6, 0.12, 0.12, 0.08, hub="grey").box(a * 0.4, b * 0.4, 0.35, 0.08, 0.08, 0.35, "signal")
    m.note("work", 0.95, 0.1, 0, 90)
    if eng:
        engine(m, 0, 0, 0.6, 0)
    return m.pop(o)


def turbine_set(m, x, y, name, s=1.0):
    """Turbine and generator on a foundation. The shaft coupling is the part spin_<name>."""
    m.box(x, y, 0.15, 13.5 * s, 3.6 * s, 1.0, "concd")
    z = 2.5 * s + 0.4
    m.tube((x - 6.2 * s, y, z), (x - 4.6 * s, y, z), 0.9 * s, "cream", 1.35 * s, 22).tube((x - 4.6 * s, y, z), (x - 2.6 * s, y, z), 1.35 * s, "cream", 1.35 * s, 22).tube((x - 2.6 * s, y, z), (x - 1.4 * s, y, z), 1.35 * s, "cream", 0.8 * s, 22)
    for k in (-4.6, -3.6, -2.6):
        m.tube((x + (k - 0.06) * s, y, z), (x + (k + 0.06) * s, y, z), 1.45 * s, "steel", seg=22)
    m.tube((x + 0.3 * s, y, z), (x + 5.0 * s, y, z), 1.3 * s, "rollerg", seg=22)
    for k in range(7):
        m.tube((x + (0.7 + k * 0.65) * s, y, z), (x + (0.8 + k * 0.65) * s, y, z), 1.38 * s, "rollerg", seg=22)
    m.tube((x + 5.0 * s, y, z), (x + 6.2 * s, y, z), 0.7 * s, "grey", seg=16).box(x + 2.6 * s, y, 1.15, 5.2 * s, 2.4 * s, 0.8 * s, "rollerg").box(x - 3.6 * s, y, 1.15, 2.6 * s, 2.2 * s, 0.7 * s, "steel")
    for k in (-5.4, -3.2):
        m.pipe([(x + k * s, y, z + 1.0 * s), (x + k * s, y, z + 2.4 * s), (x + k * s, y + 2.6 * s, z + 2.4 * s), (x + k * s, y + 2.6 * s, 1.0)], 0.3 * s, "galv", 12, flange=1.5)
    m.part("spin_" + name, (x - 0.55 * s, y, z)).tube((x - 1.4 * s, y, z), (x + 0.3 * s, y, z), 0.24 * s, "steell", seg=10)
    for k in range(4):
        t = k * math.pi / 2
        m.box(x - 0.55 * s, y + math.cos(t) * 0.36 * s, z + math.sin(t) * 0.36 * s - 0.09, 0.5 * s, 0.18 * s, 0.18 * s, "warn", bottom=True)
    return m.part("inside")


def walkway(m, x0, y0, x1, y1, w=1.4):
    """Painted walkway on the hall floor."""
    m.note("walk", x0 + math.copysign(0.8, x1 - x0) * (x1 != x0), (y0 + y1) / 2, 0.16, to=[round(x1 - math.copysign(0.8, x1 - x0), 2), round(-(y0 + y1) / 2, 2)])
    cx, cy, sx, sy = (x0 + x1) / 2, (y0 + y1) / 2, abs(x1 - x0) or w, abs(y1 - y0) or w
    m.quad((cx - sx / 2, cy - sy / 2, 0.16), (cx + sx / 2, cy - sy / 2, 0.16), (cx + sx / 2, cy + sy / 2, 0.16), (cx - sx / 2, cy + sy / 2, 0.16), "rollerg")
    for s in (-1, 1):
        if sx > sy:
            m.mark(cx - sx / 2, cy + s * sy / 2, cx + sx / 2, cy + s * sy / 2, 0.165, "frame")
        else:
            m.mark(cx + s * sx / 2, cy - sy / 2, cx + s * sx / 2, cy + sy / 2, 0.165, "frame")
    return m


def cabin(m, x, y, sx, sy, h=2.6, rz=0, c="white"):
    """Glazed foreman's office inside a hall."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0, sx, sy, 1.0, c)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * (sx / 2 - 0.06), b * (sy / 2 - 0.06), 1.0, 0.12, 0.12, h - 1.0, "framed")
    m.box(0, 0, h, sx + 0.1, sy + 0.1, 0.12, "framed", bottom=True)
    m.pop(o)
    o = m.push(x, y, 0, rz)
    for s in (-1, 1):
        m.pane("x", s * sy / 2, s, 0, 1.2, sx - 0.3, h - 1.15, 0.0, int(sx) * 16 + 1).pane("y", s * sx / 2, s, 0, 1.2, sy - 0.3, h - 1.15, 0.0, max(1, int(sy)) * 16 + 1)
    return m.pop(o)


def stillage(m, x, y, rz=0, c="steel"):
    """Open steel box full of parts."""
    o = m.push(x, y, 0.15, rz)
    m.box(0, 0, 0.12, 1.3, 1.0, 0.06, "rollerb", bottom=True)
    for s in (-1, 1):
        m.box(0, s * 0.48, 0.18, 1.3, 0.04, 0.6, "rollerb").box(s * 0.63, 0, 0.18, 0.04, 0.96, 0.6, "rollerb")
        for t in (-1, 1):
            m.box(s * 0.6, t * 0.45, 0, 0.08, 0.08, 0.9, "rollerb")
    r = m.rnd
    for _ in range(9):
        m.tube((r.uniform(-0.45, 0.45), r.uniform(-0.3, 0.3), 0.55), (r.uniform(-0.45, 0.45), r.uniform(-0.3, 0.3), 0.75), 0.11, c, seg=8)
    return m.pop(o)


def duct(m, pts, r=0.3):
    return m.pipe(pts, r, "galv", 12, flange=2.4)
