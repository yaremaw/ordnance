"""Building pieces and dressing on top of kit_core: walls, windows, doors, roofs, yard clutter."""
import math

from mathutils import Vector

from kit_core import BUILDING, C, Core, delete, export, reset  # noqa: F401


class Model(Core):
    # -- ground and roofs ----------------------------------------------------
    def slab(self, w, d, c="slab", h=0.15):
        """Concrete yard with a kerb, drains and manholes."""
        w, d = w - 0.3, d - 0.3
        self.box(0, 0, 0, w, d, h, c, step=1.6)
        for s in (-1, 1):
            self.box(0, s * (d / 2 - 0.09), h, w, 0.18, 0.05, "concl")
            self.box(s * (w / 2 - 0.09), 0, h, 0.18, d - 0.36, 0.05, "concl")
        for _ in range(3):
            x, y = self.rnd.uniform(-w / 2 + 1, w / 2 - 1), -d / 2 + self.rnd.uniform(0.6, 1.5)
            if self.rnd.random() < 0.6:
                self.box(x, y, h, 0.7, 0.45, 0.012, "grilled")
            else:
                self.cyl(x, y, h, 0.38, 0.012, "steel", seg=16)
        return self

    def gable(self, x, y, z, sx, sy, h, c, wall, over=0.35):
        """Gable roof with the ridge along X, ridge cap, verge trims, gutters and downpipes."""
        x0, x1 = x - sx / 2 - over, x + sx / 2 + over
        y0, y1 = y - sy / 2 - over, y + sy / 2 + over
        dz = -h * over / (sy / 2)
        self.quad((x0, y0, z + dz), (x1, y0, z + dz), (x1, y, z + h), (x0, y, z + h), c)
        self.quad((x1, y1, z + dz), (x0, y1, z + dz), (x0, y, z + h), (x1, y, z + h), c)
        pitched, big = h > 0.05, sx > 5
        if pitched:
            for xx, s in ((x - sx / 2, -1), (x + sx / 2, 1)):
                tri = [(xx, y - sy / 2, z), (xx, y + sy / 2, z), (xx, y, z + h)]
                self._face(tri if s > 0 else tri[::-1], wall)
            self.tube((x0, y, z + h + 0.01), (x1, y, z + h + 0.01), 0.13, c, seg=6, layer="plain")
            for xx in (x0, x1):
                for yy in (y0, y1):
                    self.tube((xx, yy, z + dz), (xx, y, z + h), 0.07, "ledge", seg=4, smooth=False)
        for yy, s in ((y0, -1), (y1, 1)):
            self.box(x, yy, z + dz - 0.18, sx + over * 2, 0.12, 0.2, "ledge", bottom=True)
            if pitched and big:
                g = z + dz - 0.02
                self.tube((x0, yy + s * 0.1, g), (x1, yy + s * 0.1, g), 0.09, "galv", seg=8)
                wy = y + s * (sy / 2 + 0.09)
                for xx in (x - sx / 2 + 0.25, x + sx / 2 - 0.25):
                    self.pipe([(xx, yy + s * 0.1, g), (xx, wy, g - 0.45), (xx, wy, 0.2)], 0.06, "galv", 6)
        return self

    def sawtooth(self, x, y, z, sx, sy, h, n, c, wall):
        """North light factory roof, teeth repeated along X."""
        w = sx / n
        y0, y1 = y - sy / 2, y + sy / 2
        for i in range(n):
            a = x - sx / 2 + i * w
            b = a + w
            self.quad((a, y1, z + h), (a, y0, z + h), (b, y0, z + 0.05), (b, y1, z + 0.05), c)
            self._face([(a, y0, z), (b, y0, z), (b, y0, z + 0.05), (a, y0, z + h)], wall)
            self._face([(b, y1, z), (a, y1, z), (a, y1, z + h), (b, y1, z + 0.05)], wall)
            self.quad((a, y1, z), (a, y0, z), (a, y0, z + h), (a, y1, z + h), "ledge")
            self.quad((a - 0.04, y1 - 0.4, z + 0.3), (a - 0.04, y0 + 0.4, z + 0.3),
                      (a - 0.04, y0 + 0.4, z + h - 0.25), (a - 0.04, y1 - 0.4, z + h - 0.25), "blue", "glass")
            self.box(a, y, z + h - 0.04, 0.22, sy + 0.2, 0.12, "ledge", bottom=True)
            for yy in (y0, y1):
                self.tube((a, yy, z + h), (b, yy, z + 0.05), 0.06, "ledge", seg=4, smooth=False)
            self.box(b - 0.22, y, z + 0.06, 0.4, sy, 0.05, "galv")
        return self

    def rooftop(self, x, y, z, sx, sy, units=2, c="felt"):
        """Flat roof with a parapet, felt, plant and vents. z = top of the walls."""
        for s in (-1, 1):
            yy, xx = y + s * (sy / 2 - 0.12), x + s * (sx / 2 - 0.12)
            self.box(x, yy, z, sx + 0.1, 0.3, 0.6, "concl").box(x, yy, z + 0.6, sx + 0.24, 0.44, 0.07, "galv", bottom=True)
            self.box(xx, y, z, 0.3, sy - 0.5, 0.6, "concl").box(xx, y, z + 0.6, 0.44, sy - 0.64, 0.07, "galv", bottom=True)
        self.box(x, y, z, sx - 0.4, sy - 0.4, 0.12, c, step=1.8)
        r, spots = self.rnd, []
        for _ in range(60):
            p = (x + r.uniform(-1, 1) * max(0.1, sx / 2 - 1.5), y + r.uniform(-1, 1) * max(0.1, sy / 2 - 1.2))
            if all(math.hypot(p[0] - q[0], p[1] - q[1]) > 2.1 for q in spots):
                spots.append(p)
        z += 0.12
        for i, p in enumerate(spots[:units + 4]):
            if i < units:   # brick shaft with a concrete lid, or a round ventilator
                if i % 2:
                    self.turbine(p[0], p[1], z + 0.5, 0.36)
                else:
                    self.box(p[0], p[1], z, 1.5, 0.75, 1.15, "brick").box(p[0], p[1], z + 1.15, 1.75, 1.0, 0.1, "concl", bottom=True)
            elif i == units:
                self.box(p[0], p[1], z, 1.0, 1.0, 0.35, "galv").box(p[0], p[1], z + 0.35, 1.1, 1.1, 0.06, "steel")
            elif i % 2:
                self.goose(p[0], p[1], z)
            else:
                self.turbine(p[0], p[1], z + 0.3)
        yy = y + sy / 2 - 0.7
        return self.pipe([(x - sx / 2 + 0.7, yy, z + 0.14), (x + sx / 2 - 0.7, yy, z + 0.14)], 0.07, "galv", 6, flange=2.4)

    def turbine(self, x, y, z, r=0.32):
        """Roof ventilator with a wind ring and a cap."""
        self.cyl(x, y, z - 0.5, r * 0.75, 0.5 + r * 1.7, "galv", seg=12).cyl(x, y, z + r * 0.5, r * 1.15, r * 0.95, "galv", seg=14)
        return self.cyl(x, y, z + r * 1.75, r * 1.05, r * 0.4, "galv", 0.04, seg=14)

    def goose(self, x, y, z, r=0.1, h=0.7):
        return self.pipe([(x, y, z), (x, y, z + h), (x + r * 2.6, y, z + h + r * 1.5), (x + r * 4, y, z + h - r)], r, "galv", 8)

    def hvac(self, x, y, z, s=1.0):
        """Roof air handler: plinth, louvred case, two fans, duct."""
        top = z + 0.12 + 0.95 * s
        self.box(x, y, z, 1.8 * s, 1.35 * s, 0.12, "concl")
        self.box(x, y, z + 0.12, 1.6 * s, 1.2 * s, 0.95 * s, "grille", top="galv")
        for k in (-1, 1):
            self.box(x + k * 0.78 * s, y, z + 0.12, 0.08, 1.24 * s, 0.98 * s, "galv")
            fx = x + k * 0.38 * s
            self.cyl(fx, y, top, 0.33 * s, 0.14 * s, "steell", seg=14)
            self.cyl(fx, y, top + 0.14 * s, 0.28 * s, 0.012, "black", seg=14)
            for i in range(3):
                t = math.pi * i / 3 + k
                dx, dy = math.cos(t) * 0.27 * s, math.sin(t) * 0.27 * s
                self.tube((fx - dx, y - dy, top + 0.15 * s), (fx + dx, y + dy, top + 0.15 * s), 0.025 * s, "steell", seg=4)
        dx, dy, dz = x + 0.8 * s, y + 0.3 * s, z + 0.5 * s
        return self.pipe([(dx, dy, dz), (dx + 0.45 * s, dy, dz), (dx + 0.45 * s, dy, z)], 0.09 * s, "galv", 6)

    def stack(self, x, y, z, r, h, c="brick", bands=False):
        """Chimney with rings, service platforms, ladder and lightning rods."""
        top = r * 0.72
        self.cyl(x, y, z, r * 1.25, 0.5, "concd", seg=20)
        self.cyl(x, y, z, r, h, c, r2=top, seg=20)
        self.cyl(x, y, z + h, top * 1.08, 0.25, "concd", seg=20).cyl(x, y, z + h + 0.2, top * 0.8, 0.07, "black", seg=14)
        n = max(2, int(h / 2.2))
        for k in range(1, n):
            self.cyl(x, y, z + h * k / n, r * (1 - 0.28 * k / n) * 1.015, 0.09, "steel", seg=20)
        if bands:
            for k in (0.82, 0.66):
                self.cyl(x, y, z + h * k, r * (1 - 0.28 * k) * 1.02, h * 0.07, "warn", seg=20, layer="conc")
        if h > 8:
            for k in (0.55, 0.92):
                rr, zz = r * (1 - 0.28 * k), z + h * k
                self.cyl(x, y, zz, rr + 0.75, 0.06, "steel", seg=16)
                self.rail([(x + math.cos(t) * (rr + 0.7), y + math.sin(t) * (rr + 0.7), zz)
                           for t in (2 * math.pi * i / 10 for i in range(11))], 1.0, "steell", posts=True)
            self.ladder(x, y - r - 0.12, z + 0.4, z + h * 0.92, 0, -1, lean=r * 0.25)
        for k in (-1, 1):
            self.cyl(x + k * top * 0.9, y, z + h, 0.025, 1.1, "steell", seg=4)
        return self

    # -- walls ---------------------------------------------------------------
    @staticmethod
    def _on_wall(axis, fixed, out):
        """Maps (along, out from the wall, up) to model space."""
        if axis == "x":
            return lambda a, o, z: (a, fixed + o * out, z)
        return lambda a, o, z: (fixed + o * out, a, z)

    def wbox(self, axis, fixed, out, a, o, z, w, d, h, c, mat="body", bottom=True):
        """Box on a wall: centre a along it, o = gap to the wall, w x d x h with d standing out."""
        p = self._on_wall(axis, fixed, out)(a, o + d / 2, z)
        s = (w, d) if axis == "x" else (d, w)
        return self.box(*p, *s, h, c, mat, bottom=bottom)

    def pane(self, axis, fixed, out, a, z, w, h, o=0.025, panes=None):
        f = self._on_wall(axis, fixed, out)
        q = [f(a - w / 2, o, z), f(a + w / 2, o, z), f(a + w / 2, o, z + h), f(a - w / 2, o, z + h)]
        if (axis == "x") == (out > 0):  # keep the winding facing outwards
            q = [q[1], q[0], q[3], q[2]]
        self.seed = self.rnd.random()
        self.quad(*q, "blue", "glass", panes=panes)
        self.seed = 0.5
        if BUILDING[0] and panes != 0 and w > 0.35 and h > 0.35:
            self.sash(axis, fixed, out, a, z, w, h, o, panes)
        return self

    reveal = "concl"   # the wall around a window: it stands forward, so the glass sits back in it

    def sash(self, axis, fixed, out, a, z, w, h, o, panes=None):
        """Frame and glazing bars in front of the glass, where the glass shader draws them, and the reveal around."""
        if panes is None:
            panes = max(1, min(15, round(w / 1.1))) * 16 + max(1, min(15, round(h / 1.1)))
        cols, rows = max(1, panes // 16), max(1, panes % 16)
        steel = w > 2.2 or cols * rows >= 12 or getattr(self, "steel", False)   # steel: a model of steel windows only
        c, fw, bar = ("framed", 0.05, 0.03) if steel else ("frame", 0.07, 0.04)
        def wb(aa, oo, zz, ww, dd, hh, col):
            self.wbox(axis, fixed, out, aa, oo, zz, ww, dd, hh, col)
        e = o - 0.012
        wb(a - w / 2 + fw / 2, e, z, fw, 0.06, h, c)
        wb(a + w / 2 - fw / 2, e, z, fw, 0.06, h, c)
        wb(a, e, z + h - fw, w - 2 * fw, 0.06, fw, c)
        wb(a, e, z, w - 2 * fw, 0.06, fw * 1.4, c)
        for i in range(1, cols):
            wb(a - w / 2 + w * i / cols, e, z + fw, bar, 0.04, h - 2 * fw, c)
        for j in range(1, rows):
            wb(a, e, z + h * j / rows - bar / 2, w - 2 * fw, 0.04, bar, c)
        r, d = 0.1, o + 0.14
        if o < 0.2:
            wb(a - w / 2 - r / 2, -0.02, z - 0.02, r, d, h + r + 0.02, self.reveal)
            wb(a + w / 2 + r / 2, -0.02, z - 0.02, r, d, h + r + 0.02, self.reveal)
            wb(a, -0.02, z + h, w, d, r, self.reveal)
            wb(a, -0.02, z - 0.07, w + 2 * r + 0.06, d + 0.06, 0.06, "galv")
            if self.reveal == "plankw" and not steel:   # carved boards of a timber house: a gable over, a skirt under
                f = self._on_wall(axis, fixed, out)
                t = [f(a - w / 2 - r - 0.08, d - 0.01, z + h + r), f(a + w / 2 + r + 0.08, d - 0.01, z + h + r), f(a, d - 0.01, z + h + r + 0.3)]
                self._face(t[::-1] if (axis == "x") == (out > 0) else t, "plankw")
                wb(a, -0.02, z + h + r, w + 2 * r + 0.2, d + 0.03, 0.05, "plankw")
                wb(a, -0.02, z - 0.32, w + 2 * r - 0.05, d - 0.02, 0.25, "plankw")
        return self

    brickwork = None   # (colour, dark colour, top of the walls) while the walls of a hall are of brick, see interior.walls

    def windows(self, axis, fixed, a0, a1, z, h, n, gap=0.35, out=1, frame=True, c="framed"):
        """Row of framed windows with sills. axis 'x': wall at y=fixed. axis 'y': wall at x=fixed."""
        step = (a1 - a0) / n
        brick = self.brickwork if self.cur.name == "shell" else None
        if brick:
            gap = max(gap, min(0.8, step * 0.34))
            if z < 3.2:   # pillars between the windows carry the roof
                for i in range(n + 1):
                    self.wbox(axis, fixed, out, a0 + step * i, 0, 1.35, 0.44, 0.15, brick[2] - 1.75, brick[0], bottom=False)
        for i in range(n):
            m, w = a0 + step * (i + 0.5), step - gap
            self.pane(axis, fixed, out, m, z, w, h)
            if not frame:
                continue
            for k in (-1, 1):
                self.wbox(axis, fixed, out, m + k * (w / 2 + 0.03), -0.02, z - 0.06, 0.09, 0.1, h + 0.12, c, bottom=False)
            self.wbox(axis, fixed, out, m, -0.02, z + h, w + 0.14, 0.12, 0.09, c)
            if brick:
                self.wbox(axis, fixed, out, m, 0, z + h + 0.09, w + 0.2, 0.07, 0.26, brick[1])
            self.wbox(axis, fixed, out, m, -0.02, z - 0.12, w + 0.3, 0.2, 0.08, "concl")
        return self

    def lamp(self, axis, fixed, out, a, z):
        """Wall lamp that shines at night."""
        self.wbox(axis, fixed, out, a, 0, z, 0.1, 0.35, 0.06, "framed")
        self.wbox(axis, fixed, out, a, 0.22, z - 0.06, 0.42, 0.26, 0.12, "framed")
        x, y, zz = self._on_wall(axis, fixed, out)(a, 0.35, z - 0.14)
        return self.lampbox(x, y, zz, 0.3, 0.3, 0.1)

    def lampbox(self, x, y, z, sx, sy, sz):
        x0, x1, y0, y1 = x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2
        for q in (((x0, y0), (x1, y0)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0)), ((x1, y0), (x1, y1))):
            (a, b), (c, d) = q
            self.quad((a, b, z), (c, d, z), (c, d, z + sz), (a, b, z + sz), "cream", "glass", panes=0)
        self.quad((x0, y1, z), (x1, y1, z), (x1, y0, z), (x0, y0, z), "cream", "glass", panes=0)
        return self

    def door(self, axis, fixed, at, w, h, c="dark", out=1, z=0.15):
        """Roller shutter with guides, hood, bollards and a lamp, or a plain door when it is narrow."""
        def wb(a, o, zz, ww, d, hh, col):
            return self.wbox(axis, fixed, out, a, o, zz, ww, d, hh, col)
        if w < 2.05:
            for s in (-1, 1):
                wb(at + s * (w / 2 + 0.06), -0.02, z, 0.12, 0.14, h + 0.1, "framed")
            wb(at, -0.02, z + h, w + 0.24, 0.14, 0.12, "framed")
            wb(at, 0, z, w, 0.05, h, "warn" if c == "warn" else "signal" if c == "blue" else "grey")
            wb(at + w * 0.36, 0.05, z + h * 0.45, 0.05, 0.08, 0.16, "steell")
            wb(at, 0, z + h + 0.35, w + 0.7, 0.9, 0.07, "framed")
            wb(at, 0, z, w + 0.5, 0.7, 0.06, "concl")
            return self.lamp(axis, fixed, out, at + w / 2 + 0.5, z + h * 0.95)
        roll = {"dark": "rollerd", "green": "roller", "blue": "rollerb", "warn": "rollerd"}.get(c, "roller")   # no green gates (user, 2026-12-17)
        for s in (-1, 1):
            wb(at + s * (w / 2 + 0.1), -0.02, z, 0.22, 0.2, h + 0.15, "framed")
            x, y, zz = self._on_wall(axis, fixed, out)(at + s * (w / 2 + 0.5), 0.75, z)
            self.cyl(x, y, zz, 0.09, 1.0, "yellow", seg=8).cyl(x, y, zz + 0.55, 0.095, 0.16, "black", seg=8)
        wb(at, 0, z, w, 0.06, h, roll)
        wb(at, 0, z, w, 0.1, 0.14, "black")
        wb(at, -0.02, z + h, w + 0.5, 0.42, 0.42, "framed")
        wb(at, 0.02, z - 0.02, w + 0.1, 0.9, 0.035, "concd")
        wb(at + w / 2 + 0.55, 0, z + 1.2, 0.25, 0.12, 0.35, "grey")
        return self.lamp(axis, fixed, out, at, z + h + 0.75)

    def ladder(self, x, y, z0, z1, nx=0, ny=-1, lean=0.0):
        """Ladder in front of a wall whose outward direction is (nx, ny)."""
        tx, ty = -ny * 0.22, nx * 0.22
        ex, ey = x - nx * lean, y - ny * lean
        for s in (-1, 1):
            self.tube((x + tx * s, y + ty * s, z0), (ex + tx * s, ey + ty * s, z1), 0.03, "steell", seg=4, caps=False)
        n = int((z1 - z0) / 0.45)
        for i in range(n):
            k = (i + 0.5) / n
            cx, cy, cz = x + (ex - x) * k, y + (ey - y) * k, z0 + (z1 - z0) * k
            self.tube((cx + tx, cy + ty, cz), (cx - tx, cy - ty, cz), 0.018, "steell", seg=3, caps=False)
        return self

    # -- yard objects --------------------------------------------------------
    def cabinet(self, x, y, z=0.15, s=1.0, rz=0):
        """Electrical cabinet with louvred doors."""
        old = self.push(x, y, z, rz)
        self.box(0, 0, 0, 1.2 * s, 0.6 * s, 0.1, "concd").box(0, 0, 0.1, 1.1 * s, 0.5 * s, 1.6 * s, "grey")
        for k in (-0.27, 0.27):
            self.box(k * s, -0.26 * s, 0.2, 0.5 * s, 0.03, 1.4 * s, "smooth").box(k * s, -0.28 * s, 0.3, 0.34 * s, 0.02, 0.3 * s, "grille")
        self.box(-0.27 * s, -0.285 * s, 1.1 * s, 0.2 * s, 0.01, 0.2 * s, "yellow")
        return self.pop(old)

    def drum(self, x, y, z=0.15, c=None):
        c = c or self.rnd.choice(["signal", "warn", "grey", "dark"])
        self.cyl(x, y, z, 0.24, 0.8, c, seg=12)
        for k in (0.0, 0.26, 0.53, 0.77):
            self.cyl(x, y, z + k, 0.252, 0.035, c, seg=12)
        return self

    def pallet(self, x, y, z=0.15, load="wood", h=0.8, rz=0):
        old = self.push(x, y, z, rz)
        for k in (-0.5, 0, 0.5):
            self.box(k, 0, 0, 0.1, 1.0, 0.1, "woodd")
        self.box(0, 0, 0.1, 1.2, 1.0, 0.04, "wood")
        if load == "drums":
            for a in (-0.28, 0.28):
                for b in (-0.25, 0.25):
                    self.drum(a, b, 0.14)
        elif load == "sacks":
            for k in range(3):
                for a in (-0.28, 0.28):
                    self.cbox(a, 0, 0.14 + k * 0.2, 0.54, 0.9, 0.2, "sandbag", 0.07)
        elif load == "ibc":
            self.cbox(0, 0, 0.16, 1.0, 0.86, 0.85, "cream", 0.06)
            for k in range(4):
                self.box(0, 0, 0.22 + k * 0.24, 1.1, 0.96, 0.025, "galv")
            for a in (-0.54, 0, 0.54):
                for b in (-0.47, 0.47):
                    self.box(a, b, 0.14, 0.03, 0.03, 0.95, "galv")
        elif load:
            self.box(0, 0, 0.14, 1.1, 0.9, h, load)
            for k in (-0.3, 0.3):
                self.box(k, 0, 0.14, 0.05, 0.92, h + 0.01, "black")
        return self.pop(old)

    def container(self, x, y, z=0.15, c="signal", rz=0, l=6.0):
        """Shipping container with ribs, corner castings and door bars."""
        old = self.push(x, y, z, rz)
        h = C[c][0] if c in C else c
        self.box(0, 0, 0.12, l - 0.1, 2.3, 2.35, h)
        for a in (-1, 1):
            for b in (-1, 1):
                self.box(a * (l / 2 - 0.08), b * 1.14, 0, 0.16, 0.16, 2.6, h)
            for zz in (0, 2.45):
                self.box(0, a * 1.16, zz, l, 0.12, 0.15, h, bottom=True).box(a * (l / 2 - 0.06), 0, zz, 0.12, 2.3, 0.15, h, bottom=True)
        for b in (-0.8, -0.35, 0.35, 0.8):
            self.tube((l / 2 + 0.03, b, 0.15), (l / 2 + 0.03, b, 2.5), 0.025, "galv", seg=5)
        n = int(l / 0.3)
        for i in range(n):
            for b in (-1, 1):
                self.box(-l / 2 + (i + 0.5) * l / n, b * 1.15, 0.16, 0.13, 0.05, 2.28, h)
        return self.pop(old)

    def dumpster(self, x, y, z=0.15, c="rollerg", rz=0):
        old = self.push(x, y, z, rz)
        h = C[c][0]
        self.hull([(a, b, k) for k, w, d in ((0.1, 0.8, 0.5), (1.2, 1.0, 0.7)) for a in (-w, w) for b in (-d, d)], h)
        self.box(0, 0, 1.2, 2.1, 1.5, 0.06, "black")
        for a in (-0.7, 0, 0.7):
            self.box(a, 0, 0.3, 0.07, 1.36, 0.8, h)
        return self.pop(old)

    def forklift(self, x, y, z=0.15, rz=0):
        old = self.push(x, y, z, rz)
        self.cbox(0, -0.3, 0.25, 1.0, 1.7, 0.6, "yellow", 0.08).cbox(0, -0.85, 0.6, 0.95, 0.55, 0.55, "framed", 0.1)
        for a in (-0.45, 0.45):
            self.tube((a, -0.75, 0.9), (a * 0.9, -0.5, 2.05), 0.035, "framed", seg=5).tube((a, 0.4, 0.8), (a * 0.9, 0.2, 2.05), 0.035, "framed", seg=5)
            self.box(a * 0.6, 0.66, 0.1, 0.1, 0.14, 2.1, "steel").box(a * 0.6, 1.2, 0.12, 0.12, 1.0, 0.05, "steel")
            for b, r in ((0.3, 0.3), (-0.8, 0.24)):
                self.wheel(a * 1.05, b, r, r, 0.2, hub="yellow")
        self.box(0, -0.15, 2.03, 0.95, 0.85, 0.05, "framed").box(0, -0.3, 0.85, 0.45, 0.45, 0.12, "black").box(0, -0.5, 0.95, 0.45, 0.1, 0.45, "black")
        return self.pop(old)

    def clutter(self, x0, y0, x1, y1, n, kinds="pallet drum cabinet sacks crate ibc", z=0.15):
        """Scatters yard clutter in a rectangle without overlaps."""
        r, done, kinds = self.rnd, [], kinds.split()
        for _ in range(n * 12):
            if len(done) >= n:
                break
            x, y = r.uniform(min(x0, x1), max(x0, x1)), r.uniform(min(y0, y1), max(y0, y1))
            if any(math.hypot(x - a, y - b) < 1.75 for a, b in done):
                continue
            done.append((x, y))
            k, a = r.choice(kinds), r.choice((0, 90)) + r.uniform(-7, 7)
            if k == "cabinet":
                self.cabinet(x, y, z, 0.9)
            elif k == "drum":
                for i in range(3):
                    self.drum(x + (i % 2) * 0.55, y + (i // 2) * 0.55, z)
            elif k == "crate":
                self.pallet(x, y, z, "wood", 0.5 + r.random() * 0.6, a)
            elif k == "pallet":
                for i in range(r.randint(2, 6)):
                    self.box(x, y, z + i * 0.15, 1.2, 1.0, 0.05, "wood").box(x, y, z + i * 0.15 + 0.05, 1.1, 0.8, 0.07, "woodd")
            else:
                self.pallet(x, y, z, k, 0.7, a)
        return self

    def mark(self, x0, y0, x1, y1, z=0.158, c="yellow", w=0.1):
        """Painted line on the yard."""
        a, b = Vector((x0, y0, z)), Vector((x1, y1, z))
        d = (b - a).normalized()
        s = Vector((-d.y, d.x, 0)) * w / 2
        self._face([a - s, b - s, b + s, a + s], c)
        return self

    # -- steelwork -----------------------------------------------------------
    def rail(self, pts, h=1.0, c="yellow", posts=False):
        """Handrail along a polyline. posts: one post per corner only."""
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b)
            up = Vector((0, 0, h))
            self.tube(a + up, b + up, 0.035, c, seg=5, caps=False)
            self.tube(a + up / 2, b + up / 2, 0.025, c, seg=4, caps=False)
            n = 1 if posts else max(1, int((b - a).length / 1.6))
            for i in range(n if posts else n + 1):
                p = a.lerp(b, i / n)
                self.tube(p, p + up, 0.035, c, seg=4, caps=False)
        return self

    def truss(self, a, b, s, c="yellow", n=None):
        """Square lattice beam between two points."""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.orthogonal().normalized()
        if abs(d.z) < 0.5:
            u = Vector((0, 0, 1))
        v = d.cross(u)
        off = [(u + v) * s / 2, (u - v) * s / 2, (-u - v) * s / 2, (-u + v) * s / 2]
        for o in off:
            self.tube(a + o, b + o, s * 0.09, c, seg=4, caps=False, smooth=False)
        n = n or max(2, int((b - a).length / (s * 1.3)))
        for i in range(n):
            p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
            for k in range(4):
                o1, o2 = off[k], off[(k + 1) % 4]
                if i % 2:
                    o1, o2 = o2, o1
                self.tube(p + o1, q + o2, s * 0.055, c, seg=3, caps=False, smooth=False)
        return self

    def sandbags(self, x0, y0, x1, y1, rows=3, z=0.0):
        d = math.hypot(x1 - x0, y1 - y0)
        n = max(1, int(d / 0.85))
        ang = math.atan2(y1 - y0, x1 - x0)
        ux, uy = math.cos(ang), math.sin(ang)
        for r in range(rows):
            for i in range(n - (r % 2)):
                t = (i + 0.5 + 0.5 * (r % 2)) * d / n
                px, py = x0 + ux * t, y0 + uy * t
                w, l, h = 0.45, d / n * self.rnd.uniform(0.92, 1.02), 0.3
                pts = []
                for a in (-1, 1):
                    for b in (-1, 1):
                        for zz, k in ((0, 0.8), (h / 2, 1), (h, 0.8)):
                            lx, ly = a * l / 2 * k, b * w / 2 * k
                            pts.append((px + lx * ux - ly * uy, py + lx * uy + ly * ux, z + r * 0.28 + zz))
                self.hull(pts, "sandbag", bev=0.07)
        return self

    def wheel(self, x, y, z, r, w, c="rubber", hub="olive", mat="body", lugs=0):
        """Tyre with shoulders, rim, hub and optional tread blocks. The sign of x decides which side faces out."""
        s = 1 if x > 0 else -1
        b = w * 0.16
        self.spinning(y, z)
        self.tube((x - w / 2 + b, y, z), (x + w / 2 - b, y, z), r, c, seg=18, caps=False)
        self.tube((x + w / 2 - b, y, z), (x + w / 2, y, z), r, c, r2=r * 0.86, seg=18)
        self.tube((x - w / 2 + b, y, z), (x - w / 2, y, z), r, c, r2=r * 0.86, seg=18)
        f = x + s * w / 2
        self.tube((x, y, z), (f + s * 0.015, y, z), r * 0.60, hub, seg=14, mat=mat)
        self.tube((x, y, z), (f + s * 0.03, y, z), r * 0.42, "black", seg=12)
        self.tube((x, y, z), (f + s * 0.07, y, z), r * 0.22, hub, seg=10, mat=mat)
        for i in range(lugs):
            t = 2 * math.pi * i / lugs
            cy, cz = y + math.cos(t) * (r + 0.004), z + math.sin(t) * (r + 0.004)
            ty, tz = -math.sin(t) * 0.04, math.cos(t) * 0.04
            q = [(x - w * 0.45, cy - ty, cz - tz), (x + w * 0.45, cy - ty, cz - tz), (x + w * 0.45, cy + ty, cz + tz), (x - w * 0.45, cy + ty, cz + tz)]
            self._face(q, "grilled", layer="plain")
        return self.spinning(None, 0)
