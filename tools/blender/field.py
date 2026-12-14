"""Models for the playable proving ground: the soldier in movable parts, his rifle, targets and the driving course."""
import math

from kit import Model

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


@model
def trooper():
    """Every limb is a part of its own with the origin in the joint. Faces +y."""
    m = Model("trooper", ao_ground=False)
    cl, ve, he = "sandbag", "tarp", "tarp"
    m.hull([(a * w, b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((0.15, 0.1, 0.84), (0.165, 0.115, 0.95), (0.155, 0.11, 1.03))], cl, bev=0.03)
    m.box(0, 0, 0.965, 0.345, 0.245, 0.045, "black").cbox(0, 0.125, 0.96, 0.06, 0.02, 0.055, "steel", 0.006)
    for s in (-1, 1):
        m.cbox(s * 0.165, -0.02, 0.83, 0.06, 0.15, 0.15, ve, 0.02)
    m.part("torso", (0, 0, 1.0))
    m.hull([(a * w, b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((0.15, 0.105, 1.0), (0.185, 0.125, 1.2), (0.215, 0.125, 1.38), (0.11, 0.08, 1.5))], cl, bev=0.04)
    m.hull([(a * w, b * d, z) for a in (-1, 1) for b in (-1, 1) for w, d, z in ((0.17, 0.14, 1.04), (0.19, 0.16, 1.2), (0.175, 0.155, 1.4), (0.12, 0.11, 1.47))], ve, bev=0.03)
    for x in (-0.11, 0, 0.11):
        m.cbox(x, 0.175, 1.06, 0.09, 0.05, 0.16, ve, 0.012).box(x, 0.203, 1.15, 0.07, 0.006, 0.05, "tarp")
    m.cbox(0.11, 0.165, 1.28, 0.07, 0.04, 0.11, "black", 0.01).tube((0.13, 0.165, 1.38), (0.14, 0.15, 1.62), 0.005, "black", seg=5)
    m.cbox(-0.1, 0.165, 1.28, 0.1, 0.035, 0.09, "tarp", 0.012)
    m.cbox(0, -0.235, 1.06, 0.33, 0.2, 0.36, "olive", 0.05).cbox(0, -0.35, 1.08, 0.24, 0.07, 0.2, "olive", 0.03)
    m.tube((-0.17, -0.24, 1.46), (0.17, -0.24, 1.46), 0.065, "sandbag", seg=10)
    for s in (-1, 1):
        m.cbox(s * 0.19, -0.02, 1.4, 0.1, 0.17, 0.07, ve, 0.025)
    m.part("head", (0, 0, 1.47))
    m.cyl(0, 0, 1.44, 0.055, 0.1, "skin", seg=10).ball(0, 0.015, 1.63, 0.1, "skin", 14, 10, 1.2).cbox(0, 0.115, 1.6, 0.025, 0.03, 0.045, "skin", 0.008)
    m.ball(0, -0.005, 1.655, 0.142, he, 18, 10, 0.95, half=True).hull([(a * 0.142, y, z) for a in (-1, 1) for y, z in ((-0.14, 1.6), (0.06, 1.6), (0.06, 1.66), (-0.14, 1.66))] + [(a * 0.1, 0.15, 1.655) for a in (-1, 1)], he, bev=0.02)
    m.cbox(0, 0.115, 1.7, 0.2, 0.05, 0.05, "black", 0.015).box(0, 0.142, 1.71, 0.16, 0.006, 0.03, "signal")
    for s in (-1, 1):
        m.tube((s * 0.112, 0.03, 1.62), (s * 0.06, 0.075, 1.535), 0.007, "black", seg=5).cbox(s * 0.13, -0.01, 1.58, 0.03, 0.07, 0.07, "black", 0.012)
    for side, s in (("l", -1), ("r", 1)):
        x = s * 0.235
        m.part("uarm_" + side, (x, 0, 1.4))
        m.ball(x, 0, 1.4, 0.07, cl, 10, 8).tube((x, 0, 1.4), (x, 0, 1.12), 0.066, cl, 0.05, 12).cbox(x + s * 0.052, 0, 1.22, 0.012, 0.07, 0.09, "tarp", 0.004)
        m.part("farm_" + side, (x, 0, 1.12))
        m.ball(x, 0, 1.12, 0.053, ve, 10, 8).tube((x, 0, 1.12), (x, 0, 0.88), 0.05, cl, 0.038, 12)
        m.cbox(x, 0.0, 0.775, 0.05, 0.085, 0.11, "black", 0.02).cbox(x - s * 0.02, 0.045, 0.8, 0.03, 0.04, 0.05, "black", 0.01)
        x = s * 0.1
        m.part("thigh_" + side, (x, 0, 0.9))
        m.ball(x, 0, 0.9, 0.095, cl, 10, 8).tube((x, 0, 0.9), (x, 0, 0.47), 0.098, cl, 0.07, 12).cbox(x + s * 0.085, 0, 0.62, 0.05, 0.14, 0.17, ve, 0.02)
        m.part("shin_" + side, (x, 0, 0.47))
        m.ball(x, 0, 0.47, 0.07, cl, 10, 8).tube((x, 0, 0.47), (x, 0, 0.2), 0.068, cl, 0.055, 12).cbox(x, 0.055, 0.41, 0.11, 0.05, 0.14, "black", 0.025)
        m.tube((x, 0, 0.07), (x, 0, 0.26), 0.052, "black", 0.06, 12).cbox(x, 0.045, 0.0, 0.1, 0.29, 0.1, "black", 0.03)
    return m


@model
def gun_rifle():
    """Origin at the grip, muzzle towards +y."""
    m = Model("gun_rifle", ao_ground=False)
    m.cbox(0, 0.07, 0.03, 0.045, 0.34, 0.065, "black", 0.01)
    m.hull([(x, y, z) for x in (-0.024, 0.024) for y, z in ((0.23, 0.03), (0.23, 0.095), (0.48, 0.04), (0.48, 0.09))], "framed", bev=0.01)
    m.tube((0, 0.47, 0.068), (0, 0.66, 0.068), 0.0095, "steel", seg=8).tube((0, 0.62, 0.068), (0, 0.69, 0.068), 0.014, "black", seg=10)
    m.tube((0, -0.1, 0.065), (0, -0.2, 0.065), 0.014, "steel", seg=8)
    m.hull([(x, y, z) for x in (-0.018, 0.018) for y, z in ((-0.18, 0.09), (-0.18, 0.045), (-0.33, 0.09), (-0.33, -0.04), (-0.27, -0.03))], "framed", bev=0.008)
    m.hull([(x, y, z) for x in (-0.016, 0.016) for y, z in ((-0.03, 0.03), (0.025, 0.03), (-0.06, -0.09), (-0.015, -0.1))], "black", bev=0.006)
    m.box(0, 0.16, 0.095, 0.022, 0.4, 0.01, "black").tube((0, 0.0, 0.135), (0, 0.13, 0.135), 0.02, "black", seg=12).cbox(0, 0.06, 0.1, 0.03, 0.06, 0.025, "black", 0.004)
    m.part("mag", (0, 0.13, 0.03))
    m.hull([(x, y, z) for x in (-0.012, 0.012) for y, z in ((0.1, 0.03), (0.16, 0.03), (0.125, -0.15), (0.185, -0.14))], "dark", bev=0.005)
    return m


@model
def target_pop():
    """Steel silhouette that falls back when it is hit."""
    m = Model("target_pop")
    m.cbox(0, 0.12, 0, 0.9, 0.3, 0.34, "concd", 0.03).box(0, -0.16, 0, 0.7, 0.28, 0.16, "steel")
    m.part("plate", (0, -0.1, 0.2))
    m.hull([(x, y, z) for y in (-0.115, -0.085) for x, z in ((-0.23, 0.2), (0.23, 0.2), (-0.25, 1.1), (0.25, 1.1), (-0.2, 1.26), (0.2, 1.26))], "olive")
    m.hull([(x, y, z) for y in (-0.115, -0.085) for x, z in ((-0.08, 1.24), (0.08, 1.24), (-0.13, 1.42), (0.13, 1.42), (-0.1, 1.62), (0.1, 1.62))], "olive")
    for r, c in ((0.17, "frame"), (0.11, "black"), (0.05, "warn")):
        m.tube((0, -0.085, 0.92), (0, -0.079 + (0.17 - r) * 0.03, 0.92), r, c, seg=16)
    return m


@model
def track_link():
    m = Model("track_link", ao_ground=False)
    m.cbox(0, 0, -0.02, 0.54, 0.125, 0.04, "track", 0.008)
    for x in (-0.16, 0.16):
        m.box(x, 0, -0.04, 0.2, 0.05, 0.02, "black", bottom=True)
    m.hull([(0.03 * a, 0.03 * b, 0.02) for a in (-1, 1) for b in (-1, 1)] + [(0.015 * a, 0.0, 0.09) for a in (-1, 1)], "steel")
    for x in (-0.28, 0.28):
        m.tube((x, 0.06, 0), (x, -0.06, 0), 0.018, "steel", seg=6)
    return m


def course_profile(x, side):
    """Height of the driving course at x for the left (-1) or right (1) wheel track."""
    def ramp(a, b, h0, h1):
        return h0 + (h1 - h0) * (x - a) / (b - a)
    if -28 <= x < -22:
        return ramp(-28, -22, 0.05, 1.7)
    if -22 <= x < -18.5:
        return 1.7
    if -18.5 <= x < -13.5:
        return ramp(-18.5, -13.5, 1.7, 0.05)
    if -12 <= x < -3:  # alternating humps twist the suspension
        return 0.05 + 0.19 * (1 - math.cos((x + 12) / 9 * math.pi * 2 * 3 + (math.pi if side > 0 else 0))) * min(1, (x + 12) / 1.0, (-3 - x) / 1.0)
    if 7 <= x < 10.5:
        return ramp(7, 10.5, 0.05, 1.15)
    if 10.5 <= x < 13 or 14.3 <= x < 19:
        return 1.15
    if 13 <= x < 14.3:  # trench
        return 0.15
    if 19 <= x < 21.5:  # one step down, then a slope
        return ramp(19, 21.5, 0.7, 0.05)
    if 23.5 <= x < 24.7:
        return ramp(23.5, 24.7, 0.05, 0.5)
    if 24.7 <= x < 25.7:
        return ramp(24.7, 25.7, 0.5, 0.06)
    if 29.3 <= x < 30.3:
        return ramp(29.3, 30.3, 0.06, 0.5)
    if 30.3 <= x < 31.5:
        return ramp(30.3, 31.5, 0.5, 0.05)
    return 0.05


@model
def obstacle_course():
    m = Model("obstacle_course")
    w = 4.4
    xs = sorted({-32, -28, -22, -18.5, -13.5, -12, -3, 7, 10.5, 13, 14.3, 19, 21.5, 23.5, 24.7, 25.7, 29.3, 30.3, 31.5, 32} | {-12 + i * 0.375 for i in range(25)} | {-32 + i * 2 for i in range(33)})
    edge = 1e-4
    rows = (-w, -2.2, -0.25, 0.25, 2.2, w)

    def h(x, y):
        a, b = course_profile(x, -1), course_profile(x, 1)
        return a if y < -0.2 else b if y > 0.2 else (a + b) / 2
    for x0, x1 in zip(xs, xs[1:]):
        hard = 7 <= x0 < 21.5 or -32 <= x0 < -28
        col = "concd" if hard else "conc" if 23.5 <= x0 < 31.5 else "dirt"
        for y0, y1 in zip(rows, rows[1:]):
            m._face([(x0, y0, h(x0 + edge, y0)), (x1, y0, h(x1 - edge, y0)), (x1, y1, h(x1 - edge, y1)), (x0, y1, h(x0 + edge, y1))], col)
        for y in (-w, w):  # sides of the embankment
            s = 1 if y > 0 else -1
            a, b = h(x0 + edge, y), h(x1 - edge, y)
            q = [(x0, y, a), (x1, y, b), (x1, y + s * b * 0.8, 0), (x0, y + s * a * 0.8, 0)]
            m._face(q[::-1] if s < 0 else q, col)
    for x in xs[1:-1]:  # walls of the trench and the step
        for y0, y1 in zip(rows, rows[1:]):
            a, b = h(x - edge, y0), h(x + edge, y0)
            if abs(a - b) > 0.1:
                q = [(x, y0, min(a, b)), (x, y1, min(a, b)), (x, y1, max(a, b)), (x, y0, max(a, b))]
                m._face(q if a > b else q[::-1], "concd")
                m.box(x + (-0.12 if a > b else 0.12), (y0 + y1) / 2, max(a, b) - 0.02, 0.24, y1 - y0, 0.03, "steel")
    r = m.rnd
    for i in range(6):  # logs
        x = -1.6 + i * 1.35
        m.tube((x, -w + 0.1, 0.13 + (i % 2) * 0.03), (x + r.uniform(-0.1, 0.1), w - 0.1, 0.13 + (i % 2) * 0.03), 0.24, "trunk", seg=12)
    m.quad((24.9, -w, 0.36), (30.1, -w, 0.36), (30.1, w, 0.36), (24.9, w, 0.36), "framed", "glass", panes=17)
    for y in (-w, w):
        m.box(27.5, y, 0, 6, 0.22, 0.62, "conc")
    for i in range(17):  # marker posts
        x = -32 + i * 4
        for s in (-1, 1):
            m.cyl(x, s * 6.2, 0, 0.05, 1.1, "frame", seg=8).cyl(x, s * 6.2, 0.75, 0.055, 0.2, "warn", seg=8)
    for x, t in ((-31.5, 1), (31.8, -1)):
        for s in (-1, 1):
            m.box(x, s * 5.2, 0, 0.14, 0.14, 5.2, "galv")
        m.box(x, 0, 4.9, 0.06, 10.4, 0.5, "frame", bottom=True)
        for i in range(10):
            m.box(x, -4.68 + i * 1.04, 4.92, 0.08, 0.52, 0.46, "black", bottom=True)
    for i in range(44):
        x, s = r.uniform(-28, 6), r.choice((-1, 1))
        y = s * r.uniform(4.9, 6.0)
        m.hull([(x + r.uniform(-0.3, 0.3), y + r.uniform(-0.3, 0.3), r.uniform(0, 0.2)) for _ in range(8)], r.choice(("dirt", "grass")))
    return m
