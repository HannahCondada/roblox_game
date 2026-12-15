"""JATOT - the Guard's anomalies, sculpted as distance fields (see entity_lib.py).

NO BLOOD, NO GORE anywhere (user rule, 2026-12-15). Where a horror design would normally bleed, these creatures leak
KRUDO: black crude oil from under the station, plus soot, ash, mud, roots and candle wax. Keep every colour away from red.

  Watcher      "Ang Nagmamasid"        burnt-black, far too long, round white eyes; the mouth only shows up close
  LampWoman    "Babae sa Ilalim ng Ilaw"  white duster, wet hair, milky eyes, a mouth that opens too far
  Manananggal  winged upper half; the waist ends in torn cloth and hanging balete roots
  Kapre        a tree-sized, hairy smoker with ember eyes and a lit tabako
  Tikbalang    horse head, backwards knees, hooves
  OtherGuard   only a head: the face the duplicate shows when it stops pretending
"""
import math

import numpy as np

from entity_lib import (F, V, box, chain, cone, ellipsoid, fbm, mirror, mix, noise, rgb, ridge, smax, smin, sphere, step)

OIL = rgb("0a0b09")


def rotx(deg):
    a = math.radians(deg)
    return np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]], F)


# ================================================================ face
class Face:
    """human-ish head in its own frame: origin between the ears, 0.25 tall at scale 1"""

    def __init__(self, c, s=1.0, pitch=0.0, open=0.6, mw=0.03, mh=0.04, smile=0.0, gaunt=1.0, socket=1.0, slit=0.006, eye=0.0150,
                 nose=1.0, wr=1.0, teeth=9, fang=0.0, brow=0.0, ears=True, lid=True, long=0.0):
        self.__dict__.update(locals())
        self.c = V(*c)
        self.R = rotx(pitch)
        self.zm = -0.068 - open * 0.022 - long * 0.5
        self.zc = -0.105 - open * 0.06 - long

    def local(self, P):
        return ((P - self.c) @ self.R) / F(self.s)

    def world(self, q):
        return tuple((np.array(q, F) * self.s) @ self.R.T + self.c)

    def eyes(self):
        return [self.world((x * 0.031, -0.0745, 0.012)) for x in (1, -1)]

    def jaw(self, q):
        z, y = q[:, 2], q[:, 1]
        zb = z - self.smile * q[:, 0] ** 2
        mid = step(self.zm + 0.004, self.zm - 0.016, zb)
        side = step(self.zm + 0.035, self.zm - 0.045, z)
        t = step(self.mw * 0.8, self.mw * 1.5, np.abs(q[:, 0]))
        return (mid * (1 - t) + side * t) * step(0.012, -0.035, y)

    def dist(self, P, detail):
        q = self.local(P)
        m = mirror(q)
        zm, zc, mw, mh, g = self.zm, self.zc, self.mw, self.mh, self.gaunt
        x, y, z = q.T
        d = ellipsoid(q, (0, 0.012, 0.045), (0.076, 0.097, 0.092))
        d = smin(d, ellipsoid(q, (0, -0.030, -0.02), (0.058, 0.062, 0.085)), 0.03)
        d = smin(d, cone(m, (0.05, 0.0, -0.045), (0.014, -0.073, zc), 0.020, 0.016), 0.03)
        d = smin(d, cone(q, (-0.014, -0.073, zc), (0.014, -0.073, zc), 0.016), 0.015)
        d = smin(d, cone(m, (0.051, -0.045, -0.01), (0.036, -0.056, zc + 0.02), 0.013, 0.012), 0.028)
        d = smin(d, ellipsoid(q, (0, -0.04, zm), (0.045, 0.05, 0.05)), 0.03)
        d = smin(d, ellipsoid(m, (0.046, -0.061, -0.004), (0.022, 0.020, 0.012)), 0.02)
        d = smin(d, cone(m, (0.011, -0.089, 0.033 - self.brow), (0.054, -0.066, 0.040), 0.0105, 0.010), 0.015)
        n = self.nose
        d = smin(d, cone(q, (0, -0.090, 0.026), (0, -0.094 - 0.022 * n, -0.020), 0.0075, 0.0115 * max(n, 0.5)), 0.013)
        if n > 0.5:
            d = smin(d, sphere(m, (0.0115, -0.100, -0.023), 0.0085), 0.008)
            d = smax(d, -ellipsoid(m, (0.0065, -0.108, -0.032), (0.0042, 0.007, 0.006)), 0.004)
        d = smax(d, -ellipsoid(m, (0.084, -0.040, 0.036), (0.013 * g, 0.03, 0.03)), 0.03)
        d = smax(d, -ellipsoid(m, (0.076, -0.050, -0.050), (0.021 * g, 0.030, 0.036)), 0.028)
        if self.ears:
            d = smin(d, ellipsoid(m, (0.080, 0.006, 0.002), (0.008, 0.020, 0.031)), 0.008)
        d = smax(d, -sphere(m, (0.031, -0.098, 0.012), 0.0215 * self.socket), 0.014)
        if self.lid:
            lid = sphere(m, (0.031, -0.0745, 0.012), self.eye + 0.0023)
            lid = smax(lid, self.slit - np.abs(z - 0.012 + (m[:, 0] - 0.031) * 0.15), 0.0025)
            d = smin(d, lid, 0.006)
        # mouth, bent into a smile when asked
        b = q.copy()
        b[:, 2] = z - self.smile * x * x
        mouth = ellipsoid(b, (0, -0.094, zm), (mw, 0.056, mh))
        pts, th = [], np.linspace(0, 2 * math.pi, 19)
        for a in th:
            px, pz = mw * 1.04 * math.cos(a), zm + mh * 1.04 * math.sin(a)
            pts.append((px, self.front(px, pz), pz))
        d = smin(d, chain(b, pts, [0.0058] * 19, 0.002), 0.010)
        d = smax(d, -mouth, 0.005)
        if detail:
            w = self.wr
            r = np.hypot(x * 0.9, (z - zm) * 0.75)
            front = step(0.0, -0.05, y)
            nz = noise(q, 34, 3)
            d = d + np.sin(r * 470 + nz * 7) * 0.0013 * w * step(0.030, 0.045, r) * step(0.090, 0.060, r) * front
            d = d + np.sin(z * 430 + nz * 6 + np.abs(x) * 60) * 0.0009 * w * step(0.046, 0.058, z) * step(0.105, 0.085, z) * front
            d = d + (fbm(q, 70, 4, 1) - 0.5) * 0.0034 + (noise(q, 420, 2) - 0.5) * 0.0005
        teeth = None
        if self.teeth:
            for top in (1, -1):
                for i in range(self.teeth):
                    k = (i + 0.5) / self.teeth * 2 - 1
                    px = k * mw * 0.86
                    h = mh * math.sqrt(max(1 - (px / mw) ** 2, 0.05)) * 0.95
                    long = 0.010 + 0.004 * math.sin(i * 12.9 + top) + self.fang * (1 if i % 3 == 1 else 0.35)
                    py = self.front(px, zm) + 0.011
                    c = cone(b, (px, py, zm + top * (h + 0.004)), (px * 0.96 + 0.001 * math.sin(i * 7), py - 0.002, zm + top * max(h - long, 0.001)),
                             mw * 0.80 / self.teeth, mw * (0.25 if self.fang else 0.62) / self.teeth)
                    teeth = c if teeth is None else np.minimum(teeth, c)
        s = F(self.s)
        out = {"skin": d * s, "mouth": mouth * s}
        if teeth is not None:
            out["teeth"] = teeth * s
        if self.eye > 0:
            out["eye"] = sphere(m, (0.031, -0.0745, 0.012), self.eye) * s
        return out

    def front(self, x, z):
        return -0.091 + 5.2 * x * x + 2.0 * max(0.0, abs(z + 0.07) - 0.02) * 0.25

    def drips(self, P, length=0.10, seed=0):
        """krudo running from the mouth down over the chin: 0..1"""
        q = self.local(P)
        x, y, z = q.T
        col = np.stack([x, np.zeros_like(x), np.zeros_like(x)], 1)
        n = noise(col, 150, seed) * 0.6 + noise(col, 420, seed + 1) * 0.4
        run = (self.zm - self.mh * 0.55) - z
        inside = step(self.mw * 1.25, self.mw * 0.9, np.abs(x)) * step(-0.02, -0.05, y)
        tail = step(n * length * 1.7, n * length * 1.7 - 0.012, run) * step(-0.012, 0.0, run) * step(0.36, 0.52, n)
        rim = step(0.011, 0.002, np.abs(self.lip(q)))
        return np.clip(np.maximum(tail * inside, rim * step(0.02, -0.05, y) * 0.9), 0, 1)

    def lip(self, q):
        b = q.copy()
        b[:, 2] = q[:, 2] - self.smile * q[:, 0] ** 2
        return ellipsoid(b, (0, -0.094, self.zm), (self.mw, 0.056, self.mh))

    def tears(self, P, length=0.05, seed=5):
        q = mirror(self.local(P))
        x, y, z = q.T
        col = np.stack([x, np.zeros_like(x), np.zeros_like(x)], 1)
        n = noise(col, 330, seed)
        run = 0.006 - z
        return step(0.015, 0.009, np.abs(x - 0.031)) * step(n * length * 1.6, n * length * 1.6 - 0.01, run) * step(-0.004, 0.002, run) * step(0.3, 0.55, n) * step(0, -0.04, y)


# ================================================================ body
def unit(v):
    v = np.array(v, float)
    return v / np.linalg.norm(v)


class Body:
    """joints (left side, +X), limb distance and the bone list"""

    def __init__(self, hip=0.95, hipw=0.09, knee=None, chest=0.36, lean=0.0, shw=0.17, neck=0.10, up=0.28, lo=0.26, hand=1.0, armdeg=24, armfwd=0.02,
                 r=1.0, legs=True, claw=0.03, headlen=0.25, muscle=0.0):
        self.__dict__.update(locals())
        a = math.radians(armdeg)
        out = unit((math.sin(a), -armfwd, -math.cos(a)))
        self.pelvis = (0, 0, hip)
        self.spine = (0, -lean * 0.15, hip + chest * 0.42)
        self.chestp = (0, -lean * 0.55, hip + chest)
        self.neckp = (0, -lean * 0.95, hip + chest + 0.13)
        self.headp = (0, -lean * 1.2 - 0.012, hip + chest + 0.13 + neck)
        self.sh = (shw, self.neckp[1] + 0.012, self.neckp[2] - 0.035)
        self.el = tuple(np.array(self.sh) + out * up)
        out2 = unit(out + np.array((-0.10, -0.18, 0)))
        self.wr = tuple(np.array(self.el) + out2 * lo)
        self.hd = out2
        hs = hand
        self.palm = tuple(np.array(self.wr) + out2 * 0.085 * hs)
        curl = unit(out2 + np.array((-0.35, 0, 0)))
        self.fing = []
        for i in range(4):
            off = np.array((0, (i - 1.5) * 0.0215 * hs, 0))
            ln = (0.92, 1.05, 1.0, 0.8)[i]
            b = np.array(self.palm) + off
            m = b + (out2 * 0.052 + off * 0.35) * hs * ln
            t = m + curl * 0.050 * hs * ln
            e = t + unit(curl + np.array((-0.3, 0, 0))) * claw * hs * ln
            self.fing.append((tuple(b), tuple(m), tuple(t), tuple(e)))
        tb = np.array(self.wr) + out2 * 0.03 * hs + np.array((-0.004, -0.024, 0)) * hs
        tm = tb + unit(out2 + np.array((-0.25, -0.9, 0))) * 0.05 * hs
        te = tm + unit(out2 + np.array((-0.4, -0.3, 0))) * 0.045 * hs
        self.thumb = (tuple(tb), tuple(tm), tuple(te), tuple(te + unit(te - tm) * claw * hs))
        self.hipj = (hipw, 0, hip - 0.02)
        self.kneej = knee or (hipw * 1.05, -0.012, hip * 0.53)
        self.ankle = (hipw * 1.05, 0.018, 0.075)
        self.toe = (hipw * 1.2, -0.125, 0.022)

    def arms(self, m, k=0.02):
        r, hs = self.r, self.hand
        d = cone(m, self.sh, self.el, 0.046 * r, 0.033 * r)
        d = smin(d, cone(m, self.el, self.wr, 0.036 * r, 0.023 * r), k)
        d = smin(d, sphere(m, self.sh, 0.052 * r), 0.03)
        if self.muscle:
            md = tuple((np.array(self.sh) * 0.55 + np.array(self.el) * 0.45) + np.array((0, -0.012, 0)))
            d = smin(d, sphere(m, md, 0.05 * r * self.muscle), 0.04)
            mf = tuple(np.array(self.el) * 0.7 + np.array(self.wr) * 0.3)
            d = smin(d, sphere(m, mf, 0.04 * r * self.muscle), 0.04)
        q = cone(m, tuple(np.array(self.wr) + np.array((0, 0.012 * hs, 0))), tuple(np.array(self.palm) + np.array((0, 0.022 * hs, 0))), 0.021 * hs, 0.018 * hs)
        q = smin(q, cone(m, tuple(np.array(self.wr) - np.array((0, 0.008 * hs, 0))), tuple(np.array(self.palm) - np.array((0, 0.024 * hs, 0))), 0.021 * hs, 0.018 * hs), 0.02)
        claws = None
        for fg in self.fing + [self.thumb]:
            f = cone(m, fg[0], fg[1], 0.0115 * hs, 0.0095 * hs)
            f = smin(f, cone(m, fg[1], fg[2], 0.0100 * hs, 0.0072 * hs), 0.004)
            f = smin(f, sphere(m, fg[1], 0.0115 * hs), 0.005)
            q = smin(q, f, 0.008)
            c = cone(m, tuple(np.array(fg[2]) * 0.8 + np.array(fg[1]) * 0.2), fg[3], 0.0072 * hs, 0.0012 * hs)
            claws = c if claws is None else np.minimum(claws, c)
        return smin(d, q, k), claws

    def torso(self, m, P, rib=0.0, belly=1.0, neckr=0.042):
        r = self.r
        cz, cy = self.chestp[2], self.chestp[1]
        d = ellipsoid(m, (0, cy + 0.01, cz - 0.01), (0.135 * r * self.shw / 0.17, 0.095 * r, 0.17))
        d = smin(d, cone(m, self.pelvis, self.spine, 0.078 * r * belly, 0.072 * r * belly), 0.06)
        d = smin(d, cone(m, self.spine, self.chestp, 0.07 * r * belly, 0.085 * r), 0.06)
        d = smin(d, ellipsoid(m, (0, 0.005, self.pelvis[2]), (0.125 * r * self.hipw / 0.09, 0.085 * r, 0.085)), 0.05)
        d = smin(d, cone(m, (0.015, self.neckp[1] - 0.045, self.sh[2] + 0.012), (self.sh[0] * 0.92, self.sh[1] - 0.012, self.sh[2] + 0.03), 0.013 * r, 0.016 * r), 0.025)
        d = smin(d, cone(m, (0.03, self.neckp[1] + 0.01, self.neckp[2] + 0.02), self.sh, 0.042 * r, 0.044 * r), 0.05)
        d = smin(d, cone(m, (0, self.neckp[1] + 0.005, self.neckp[2] - 0.05), (0, self.headp[1] + 0.02, self.headp[2] + 0.02), neckr * 1.15, neckr), 0.04)
        d = smin(d, cone(m, (0.010, self.neckp[1] - 0.035, self.sh[2] + 0.02), (0.036, self.headp[1] + 0.0, self.headp[2] + 0.01), 0.009, 0.011), 0.015)
        if self.muscle:
            d = smin(d, ellipsoid(m, (0.07 * r, cy - 0.075 * r, cz + 0.03), (0.075 * r, 0.035 * r, 0.06)), 0.04)
        if rib:
            x, y, z = P.T
            v = z - cz + np.abs(x) * 0.55 + np.where(y > 0, 0.03, 0)
            on = step(0.16, 0.10, np.abs(z - cz + 0.03)) * step(0.012, 0.045, np.abs(x)) * step(0.2 * r, 0.12 * r, np.abs(x))
            d = d + np.sin(v * 170) * 0.0055 * rib * on
            d = d + step(0.02, 0.0, np.abs(x)) * step(0.0, -0.05, y - cy) * 0.006 * rib * step(0.14, 0.08, np.abs(z - cz))
            back = np.abs(np.sin(z * 75)) * 0.009 * rib * step(0.016, 0.0, np.abs(x)) * step(0.0, 0.05, y - cy) * step(self.pelvis[2], self.pelvis[2] + 0.05, z)
            d = d - back
        return d

    def legsd(self, m):
        r = self.r
        d = cone(m, self.hipj, self.kneej, 0.070 * r, 0.043 * r)
        d = smin(d, cone(m, self.kneej, self.ankle, 0.044 * r, 0.027 * r), 0.02)
        d = smin(d, sphere(m, (self.kneej[0], self.kneej[1] - 0.012, self.kneej[2]), 0.043 * r), 0.02)
        d = smin(d, sphere(m, (self.ankle[0], self.ankle[1] + 0.02, self.kneej[2] - 0.10), 0.042 * r), 0.05)
        d = smin(d, cone(m, (self.ankle[0], 0.03, 0.035), self.toe, 0.031, 0.020), 0.03)
        for i in range(4):
            t = (self.toe[0] + (i - 1.5) * 0.017, self.toe[1] - 0.035 + abs(i - 1) * 0.008, 0.014)
            d = smin(d, cone(m, (t[0], self.toe[1], 0.018), t, 0.012, 0.009), 0.006)
        return d

    def bones(self):
        out = [("Root", None, (0, 0, 0), (0, 0, 0.12), 0), ("Hips", "Root", self.pelvis, self.spine, 0.10 * self.r), ("Spine", "Hips", self.spine, self.chestp, 0.095 * self.r),
               ("Chest", "Spine", self.chestp, self.neckp, 0.12 * self.r), ("Neck", "Chest", self.neckp, self.headp, 0.045), ]
        hp = np.array(self.headp)
        out.append(("Head", "Neck", self.headp, tuple(hp + (0, -0.01, self.headlen * 0.7)), 0.11))
        out.append(("Jaw", "Head", tuple(hp + (0, 0.0, 0.03)), tuple(hp + (0, -0.08, -0.02)), 0))
        for s, x in (("L", 1), ("R", -1)):
            def mx(p):
                return (p[0] * x, p[1], p[2])
            f = self.fing
            mid = [tuple((np.array(f[1][j]) + np.array(f[2][j])) / 2) for j in range(4)]
            out += [("UpperArm" + s, "Chest", mx(self.sh), mx(self.el), 0.045 * self.r), ("LowerArm" + s, "UpperArm" + s, mx(self.el), mx(self.wr), 0.036 * self.r),
                    ("Hand" + s, "LowerArm" + s, mx(self.wr), mx(self.palm), 0.034 * self.hand), ("FingA" + s, "Hand" + s, mx(mid[0]), mx(mid[1]), 0.03 * self.hand),
                    ("FingB" + s, "FingA" + s, mx(mid[1]), mx(mid[3]), 0.03 * self.hand)]
            if self.legs:
                out += [("UpperLeg" + s, "Hips", mx(self.hipj), mx(self.kneej), 0.065 * self.r), ("LowerLeg" + s, "UpperLeg" + s, mx(self.kneej), mx(self.ankle), 0.042 * self.r),
                        ("Foot" + s, "LowerLeg" + s, mx(self.ankle), mx(self.toe), 0.03)]
        return out


# ================================================================ common creature
class Spec:
    eps = 0.0013
    res = 1024
    vox = (0.0032, 0.0075)
    tris = (6800, 8200)
    headw = 2.1
    neckz = 1.5
    glow = ()

    def layers(self, P, detail):
        raise NotImplementedError

    def extra(self):
        return []  # [(points, faces, uv or None)] modelled directly, material slot 1

    def which(self, P):
        L = self.layers(P, False)
        D = np.stack([d for _, d in L], 1)
        i = D.argmin(1)
        names = [n for n, _ in L]
        return {n: i == j for j, n in enumerate(names)}, {n: D[:, j] for j, n in enumerate(names)}

    def weights(self, P, W, I):
        return self.headweights(P, W, I)

    def headweights(self, P, W, I, hair=None):
        """everything above the neck belongs to Head / Jaw"""
        f = self.face
        q = f.local(P)
        dh = np.minimum(ellipsoid(q, (0, 0, 0.01), (0.10, 0.125, 0.16)), ellipsoid(q, (0, -0.06, f.zm), (0.06, 0.06, 0.10)))
        t = step(0.03, -0.015, dh * 1.0) * step(f.zc - 0.02, f.zc + 0.03, q[:, 2] + step(0.0, 0.05, q[:, 1]) * -0.05)
        W = W * (1 - t[:, None])
        j = f.jaw(q)
        W[:, I["Head"]] += t * (1 - j)
        W[:, I["Jaw"]] += t * j
        return W


def skin_marks(c, P, f, seed, veins, dark, amount=0.8):
    c = mix(c, dark, step(0.45, 0.75, fbm(P, f, 4, seed)) * 0.45)
    c = mix(c, veins, np.clip(ridge(P, f * 1.3, seed + 4, 5), 0, 1) * amount)
    return c


# ================================================================ 1. the Watcher
class Watcher(Spec):
    def __init__(self):
        self.body = Body(hip=1.28, hipw=0.075, chest=0.50, lean=0.07, shw=0.155, neck=0.19, up=0.46, lo=0.47, hand=1.45, armdeg=14, r=0.78, claw=0.035)
        b = self.body
        h = np.array(b.headp)
        self.face = Face(h + (0, -0.015, 0.10), 1.02, 0, open=0.75, mw=0.021, mh=0.046, gaunt=1.5, socket=1.05, eye=0.0125, slit=0.02, nose=0.25, wr=0.7, teeth=7, fang=0.010,
                         lid=False, ears=False, long=0.018)
        self.neckz = float(h[2] - 0.075)
        self.lo, self.hi = (-0.62, -0.32, -0.01), (0.62, 0.26, 2.42)
        self.bones = b.bones()
        self.glow = [("Eye", self.face.eyes(), 0.013)]

    def layers(self, P, detail):
        b, m = self.body, mirror(P)
        t = b.torso(m, P, rib=1.0 if detail else 0.8, belly=0.72, neckr=0.033)
        a, claws = b.arms(m)
        d = smin(smin(t, a, 0.03), b.legsd(m), 0.03)
        f = self.face.dist(P, detail)
        d = smin(d, f["skin"], 0.02)
        d = smax(d, -f["mouth"], 0.005)
        if detail:
            d = d + (ridge(P, 11, 2, 2) * 0.004) + (fbm(P, 60, 3, 4) - 0.5) * 0.003
        return [("skin", d), ("claw", claws), ("teeth", f["teeth"]), ("eye", f["eye"])]

    def paint(self, P, N, ao, mat):
        on, D = self.which(P)
        c = np.tile(rgb("141216"), (len(P), 1))
        c = mix(c, rgb("2a2527"), fbm(P, 9, 4, 1))
        crack = ridge(P, 11, 2, 2)
        c = mix(c, rgb("5b5a5e"), np.clip(ridge(P, 26, 8, 5), 0, 1) * 0.35)  # ash in the cracks
        c = mix(c, rgb("040405"), np.clip(crack, 0, 1) * 0.9)
        ash = step(0.2, 0.8, N[:, 2]) * step(0.45, 0.7, fbm(P, 22, 3, 9))
        c = mix(c, rgb("77757a"), ash * 0.35)
        r = 0.62 - 0.25 * fbm(P, 14, 3, 5)
        inside = step(0.002, -0.006, self.face.dist(P, False)["mouth"])
        c = mix(c, rgb("020202"), inside)
        c = np.where(on["teeth"][:, None], mix(np.tile(rgb("9a958a"), (len(P), 1)), rgb("2a2824"), noise(P, 160, 1)), c)
        c = np.where(on["claw"][:, None], rgb("070708"), c)
        c = np.where(on["eye"][:, None], rgb("f4f6f4"), c)
        r = np.where(on["claw"] | on["teeth"], 0.25, np.where(on["eye"], 0.1, r))
        return c * (0.35 + 0.65 * ao[:, None]), r, N


# ================================================================ 2. the Woman Under the Lamp
class LampWoman(Spec):
    tris = (8200, 8200)

    def __init__(self):
        self.body = Body(hip=0.93, hipw=0.07, chest=0.33, lean=0.035, shw=0.145, neck=0.09, up=0.27, lo=0.26, hand=1.05, armdeg=15, r=0.80, legs=False, claw=0.022)
        b = self.body
        h = np.array(b.headp)
        self.face = Face(h + (0, -0.015, 0.095), 1.0, 0, open=1.15, mw=0.034, mh=0.050, gaunt=1.15, socket=1.12, slit=0.0085, eye=0.0158, nose=0.85, wr=1.35, teeth=9, brow=0.004)
        self.neckz = float(h[2] - 0.105)
        self.lo, self.hi = (-0.44, -0.30, 0.0), (0.44, 0.30, 1.80)
        top = np.array(self.face.c)
        rng = np.random.default_rng(12)
        self.hair = []
        for i in range(62):
            a = rng.uniform(-1, 1) * math.pi
            front = abs(a) < 0.62  # angle 0 = face
            if front and rng.random() < 0.72:
                continue
            ca, sa = math.cos(a), math.sin(a)
            L = rng.uniform(0.34, 0.62) if not front else rng.uniform(0.22, 0.40)
            pts = [top + (0.018 * sa, 0.012, 0.137), top + (0.074 * sa, 0.012 - 0.080 * ca, 0.095), top + (0.093 * sa, 0.010 - 0.104 * ca, 0.01)]
            z = -0.10
            p = pts[-1]
            while -z < L:
                p = np.array((top[0] + (0.094 + 0.012 * rng.random()) * sa + rng.normal(0, 0.007), top[1] + 0.012 - (0.108 if front else 0.10) * ca + rng.normal(0, 0.007), top[2] + z))
                pts.append(p)
                z -= 0.115
            n = len(pts)
            r0 = rng.uniform(0.0075, 0.0135) * (0.62 if front else 1)
            self.hair.append(([tuple(q) for q in pts], [r0 * 0.7] + [r0 * (1 - 0.86 * (j / (n - 1)) ** 1.6) for j in range(1, n)]))
        self.chin = float(top[2] - 0.12)
        cz = self.chin
        self.bones = b.bones() + [("Skirt1", "Hips", (0, 0, 0.86), (0, 0, 0.45), 0), ("Skirt2", "Skirt1", (0, 0, 0.45), (0, 0, 0.06), 0),
                                  ("HairB1", "Head", (0, 0.10, cz), (0, 0.10, cz - 0.22), 0), ("HairB2", "HairB1", (0, 0.10, cz - 0.22), (0, 0.10, cz - 0.5), 0),
                                  ("HairF1", "Head", (0, -0.08, cz), (0, -0.08, cz - 0.22), 0)]
        self.glow = [("Eye", self.face.eyes(), 0)]

    def dress(self, P, detail):
        x, y, z = P.T
        hem = 0.10
        t = np.clip((1.30 - z) / 1.2, 0, 1)
        rx = 0.125 + 0.035 * step(0.2, 0.36, t) + 0.10 * t * t
        ry = 0.090 + 0.028 * step(0.2, 0.36, t) + 0.085 * t * t
        a = np.arctan2(x, -y)
        fold = (np.sin(a * 9 + z * 3) * 0.011 + np.sin(a * 17 - z * 5 + 1) * 0.005) * step(0.15, 0.75, t)
        q = np.hypot(x / rx, y / ry)
        d = (q - 1) * np.minimum(rx, ry) - fold
        d = smax(d, (z - 1.295 - 0.035 * step(0.02, 0.10, np.abs(x))), 0.015)
        edge = hem + 0.05 * noise(np.stack([a * 2, a * 0, a * 0], 1).astype(F), 3, 2) + 0.03 * noise(np.stack([a * 2, a * 0, a * 0], 1).astype(F), 13, 5)
        d = smax(d, edge - z, 0.004)
        hollow = (q - 1) * np.minimum(rx, ry) - fold + 0.012
        d = smax(d, -np.maximum(hollow, z - 0.42), 0.004)
        m = mirror(P)
        b = self.body
        s2 = np.array(b.sh) * 0.35 + np.array(b.el) * 0.65
        sleeve = cone(m, b.sh, tuple(s2), 0.052, 0.054)
        top = b.torso(m, P, rib=0, belly=0.8, neckr=0.034) - 0.012 - np.sin(a * 13) * 0.0015
        top = smax(top, 1.05 - z, 0.01)
        top = smax(top, -ellipsoid(P, (0, b.neckp[1] - 0.045, b.sh[2] + 0.045), (0.088, 0.13, 0.105)), 0.004)
        top = smax(top, np.abs(x) - 0.155, 0.006)
        d = smin(d, top, 0.03)
        sleeve = smax(sleeve, -cone(m, tuple(np.array(b.sh) * 0.5 + s2 * 0.5), tuple(np.array(b.el)), 0.035, 0.046), 0.003)
        d = smin(d, sleeve, 0.02)
        if detail:
            d = d + (fbm(P, 26, 3, 6) - 0.5) * 0.005 + (noise(P, 600, 2) - 0.5) * 0.0004
        return d

    def layers(self, P, detail):
        b, m = self.body, mirror(P)
        t = b.torso(m, P, rib=0.35, belly=0.8, neckr=0.034)
        a, claws = b.arms(m)
        d = smin(t, a, 0.03)
        f = self.face.dist(P, detail)
        d = smin(d, f["skin"], 0.022)
        d = smax(d, -f["mouth"], 0.005)
        # bare feet, toes down: she does not stand on anything
        feet = cone(m, (0.055, 0.02, 0.42), (0.052, 0.015, 0.13), 0.036, 0.024)
        feet = smin(feet, cone(m, (0.052, 0.012, 0.12), (0.05, -0.035, 0.035), 0.026, 0.015), 0.02)
        d = np.minimum(d, feet)
        if detail:
            d = d + (fbm(P, 40, 3, 4) - 0.5) * 0.0015
        h = None
        for pts, r in self.hair:
            c = chain(P, pts, r, 0.004)
            h = c if h is None else smin(h, c, 0.005)
        q = self.face.local(P)
        cap = ellipsoid(q, (0, 0.020, 0.050), (0.085, 0.100, 0.096))
        cap = smax(cap, -ellipsoid(q, (0, -0.105, -0.005), (0.062, 0.07, 0.098)), 0.02)
        h = smin(h, cap, 0.012)
        if detail:
            x, y, z = P.T
            a2 = np.arctan2(x, -(y - self.face.c[1]))
            h = h + np.sin(a2 * 95 + noise(P, 12, 3) * 9) * 0.0011
        return [("skin", d), ("cloth", self.dress(P, detail)), ("hair", h), ("claw", claws), ("teeth", f["teeth"]), ("eye", f["eye"])]

    def weights(self, P, W, I):
        on, D = self.which(P)
        x, y, z = P.T
        # skirt and feet
        s = step(0.98, 0.84, z) * (np.abs(x) < 0.30) * (on["cloth"] | on["skin"]) * (z < self.body.palm[2] + 0.3)
        s = np.where(on["skin"] & (z > 0.5), 0, s)  # skin up here is an arm hanging next to the dress, not a leg
        arms = [I[n + q] for n in ("UpperArm", "LowerArm", "Hand", "FingA", "FingB") for q in "LR"]
        body = [i for n, i in I.items() if n in ("Hips", "Spine") or n.startswith(("UpperLeg", "LowerLeg", "Foot"))]
        limb = (on["skin"] | on["claw"]) & (np.abs(x) > 0.17) & (z > 0.5) & (z < self.chin)
        W[np.ix_(limb, body)] = 0
        W[np.ix_(on["cloth"] & (z < 1.02), arms)] = 0
        W /= W.sum(1, keepdims=True) + 1e-12
        k = step(0.60, 0.30, z)
        W = W * (1 - s[:, None])
        hip = step(0.80, 0.92, z)
        W[:, I["Hips"]] += s * hip
        W[:, I["Skirt1"]] += s * (1 - hip) * (1 - k)
        W[:, I["Skirt2"]] += s * (1 - hip) * k
        W = self.headweights(P, W, I)
        h = on["hair"]
        W[h] = 0
        c = self.chin
        lo = step(c + 0.05, c - 0.07, z)
        lo2 = step(c - 0.15, c - 0.30, z)
        fr = y < self.face.c[1] - 0.02
        W[:, I["Head"]] += h * (1 - lo)
        W[:, I["HairF1"]] += h * lo * fr
        W[:, I["HairB1"]] += h * lo * ~fr * (1 - lo2)
        W[:, I["HairB2"]] += h * lo * ~fr * lo2
        return W

    def paint(self, P, N, ao, mat):
        on, D = self.which(P)
        n = len(P)
        x, y, z = P.T
        c = np.tile(rgb("a9b0b4"), (n, 1))
        c = skin_marks(c, P, 13, 3, rgb("3d4a5c"), rgb("76828a"), 0.65)
        q = mirror(self.face.local(P))
        ring = step(0.034, 0.014, np.linalg.norm((q - V(0.031, -0.085, 0.010)) * V(1, 0.6, 1.1), axis=1))
        c = mix(c, rgb("23262c"), ring * 0.85)
        fold = np.sin(np.hypot(q[:, 0] * 0.9, (q[:, 2] - self.face.zm) * 0.75) * 470 + noise(self.face.local(P), 34, 3) * 7)
        c = mix(c, rgb("4a525a"), step(0.1, 1.0, fold) * 0.5 * step(0.10, 0.06, np.linalg.norm(q - V(0, -0.08, self.face.zm), axis=1)))
        r = np.full(n, 0.48, F)
        oil = np.clip(self.face.drips(P, 0.13, 2) + self.face.tears(P, 0.055), 0, 1) * on["skin"]
        c = mix(c, OIL, oil * 0.96)
        r = np.where(oil > 0.4, 0.12, r)
        inside = step(0.001, -0.007, self.face.dist(P, False)["mouth"])
        c = mix(c, rgb("030303"), inside)
        # hands: dirt to the wrist
        c = mix(c, rgb("2c2a26"), step(0.14, 0.02, D["claw"]) * 0.75 * on["skin"] * (0.5 + 0.5 * fbm(P, 30, 3, 3)))
        cl = np.tile(rgb("b4afa2"), (n, 1))
        cl = mix(cl, rgb("7d786a"), fbm(P, 7, 4, 2) * 0.9)
        cl = mix(cl, rgb("5a5648"), step(0.55, 0.75, fbm(P, 4, 4, 7)) * 0.6)
        mud = step(0.62, 0.12, z + (fbm(P, 12, 3, 5) - 0.5) * 0.5)
        cl = mix(cl, rgb("2a2218"), mud * 0.9)
        col = np.stack([x, y, 0 * z], 1)
        run = step(0.60, 0.75, noise(col, 34, 4)) * step(0.5, 1.1, z) * step(0.0, -0.04, y) * step(0.13, 0.05, np.abs(x))
        cl = mix(cl, rgb("14140f"), run * step(1.35 - noise(col, 70, 9) * 0.7, 1.30, z) * 0.75)  # krudo that ran down the front
        c = np.where(on["cloth"][:, None], cl, c)
        r = np.where(on["cloth"], 0.82, r)
        hr = mix(np.tile(rgb("0b0a0b"), (n, 1)), rgb("26232a"), noise(P * V(1, 1, 0.12), 190, 1))
        c = np.where(on["hair"][:, None], hr, c)
        r = np.where(on["hair"], 0.30, r)
        c = np.where(on["teeth"][:, None], mix(np.tile(rgb("a89f86"), (n, 1)), rgb("1a1813"), step(0.35, 0.8, noise(P, 130, 6)) * 0.9), c)
        c = np.where(on["claw"][:, None], rgb("16140f"), c)
        ey = np.tile(rgb("dfe4e6"), (n, 1))
        pup = step(0.0065, 0.0045, np.hypot(q[:, 0] - 0.031, q[:, 2] - 0.012))
        ey = mix(ey, rgb("9fb0b8"), pup * 0.7)
        ey = mix(ey, rgb("5d6a74"), np.clip(ridge(self.face.local(P), 120, 3, 4), 0, 1) * 0.6)
        c = np.where(on["eye"][:, None], ey, c)
        r = np.where(on["eye"] | on["teeth"], 0.12, r)
        return c * (0.30 + 0.70 * ao[:, None]), r, N


# ================================================================ 3. the Manananggal
class Manananggal(Spec):
    tris = (7600, 7400)
    headw = 1.9

    def __init__(self):
        # the waist is at z = 0.62; the roots hang below it
        self.body = Body(hip=0.66, hipw=0.07, chest=0.36, lean=0.06, shw=0.165, neck=0.10, up=0.36, lo=0.38, hand=1.55, armdeg=34, armfwd=0.25, r=0.86, legs=False, claw=0.05)
        b = self.body
        h = np.array(b.headp)
        self.face = Face(h + (0, -0.02, 0.095), 1.05, 0, open=1.3, mw=0.037, mh=0.054, gaunt=1.5, socket=1.15, slit=0.010, eye=0.0150, nose=0.45, wr=1.2, teeth=11, fang=0.016, brow=0.008)
        self.neckz = float(h[2] - 0.105)
        self.lo, self.hi = (-0.68, -0.52, 0.0), (0.68, 0.40, 1.66)
        rng = np.random.default_rng(5)
        self.roots = []
        for i in range(13):
            a = i / 13 * 2 * math.pi + rng.uniform(-0.2, 0.2)
            rr = 0.055 + 0.035 * (i % 2)
            p = np.array((math.sin(a) * rr, math.cos(a) * rr * 0.7, 0.66))
            pts, L = [tuple(p)], rng.uniform(0.28, 0.60)
            for j in range(5):
                p = p + (rng.normal(0, 0.022) + math.sin(a) * 0.008, rng.normal(0, 0.022) + math.cos(a) * 0.006, -L / 5)
                pts.append(tuple(p))
            r0 = rng.uniform(0.012, 0.024)
            self.roots.append((pts, [r0 * (1 - 0.17 * j) for j in range(6)]))
        top = np.array(self.face.c)
        self.hair = []
        for i in range(34):
            a = rng.uniform(0.75, 2 * math.pi - 0.75)
            ca, sa = math.cos(a), math.sin(a)
            L = rng.uniform(0.2, 0.5)
            pts = [top + (0.02 * sa, 0.02, 0.140), top + (0.078 * sa, 0.015 - 0.085 * ca, 0.098), top + (0.10 * sa, 0.02 - 0.105 * ca, 0.0)]
            z = -0.10
            while -z < L:
                f = 1 + (-z) * 0.9
                pts.append(np.array((top[0] + 0.105 * f * sa + rng.normal(0, 0.012), top[1] + 0.03 - 0.11 * f * ca + rng.normal(0, 0.012), top[2] + z)))
                z -= 0.11
            n = len(pts)
            r0 = rng.uniform(0.009, 0.016)
            self.hair.append(([tuple(q) for q in pts], [r0 * 0.7] + [r0 * (1 - 0.86 * (j / (n - 1)) ** 1.5) for j in range(1, n)]))
        fc = self.face
        self.tongue = [fc.world(p) for p in ((0, -0.05, fc.zm - 0.03), (0, -0.105, fc.zm - 0.040), (0.006, -0.135, fc.zm - 0.085), (-0.004, -0.140, fc.zm - 0.16), (0.004, -0.150, fc.zm - 0.23))]
        self.chin = float(top[2] - 0.12)
        cz = self.chin
        self.bones = b.bones()
        self.bones += [("HairB1", "Head", (0, 0.10, cz), (0, 0.12, cz - 0.22), 0), ("Root1", "Hips", (0, 0, 0.60), (0, 0, 0.35), 0), ("Root2", "Root1", (0, 0, 0.35), (0, 0, 0.05), 0),
                       ("Tongue1", "Jaw", self.tongue[1], self.tongue[2], 0), ("Tongue2", "Tongue1", self.tongue[2], self.tongue[4], 0)]
        # wings: left side; shoulder, elbow, wrist, then four fingers
        sy = b.neckp[1] + 0.09
        self.W0, self.W1, self.W2 = (0.06, sy, b.sh[2] - 0.02), (0.52, sy + 0.16, b.sh[2] + 0.42), (1.12, sy + 0.14, b.sh[2] + 0.30)
        self.tips = [(2.25, sy + 0.20, b.sh[2] + 0.22), (1.98, sy + 0.24, b.sh[2] - 0.46), (1.42, sy + 0.24, b.sh[2] - 0.80), (0.80, sy + 0.18, b.sh[2] - 0.74)]
        self.root = (0.07, sy - 0.01, b.sh[2] - 0.36)
        for s, x in (("L", 1), ("R", -1)):
            def mx(p):
                return (p[0] * x, p[1], p[2])
            self.bones += [("Wing1" + s, "Chest", mx(self.W0), mx(self.W1), 0), ("Wing2" + s, "Wing1" + s, mx(self.W1), mx(self.W2), 0), ("Wing3" + s, "Wing2" + s, mx(self.W2), mx(self.tips[0]), 0)]
        self.glow = [("Eye", self.face.eyes(), 0.0062)]

    def cloth(self, P, body, detail):
        x, y, z = P.T
        a = np.arctan2(x, -y)
        n = noise(np.stack([a * 3, a * 0, a * 0], 1).astype(F), 3, 1)
        d = body - 0.011 - np.sin(a * 11 + z * 9) * 0.004
        d = smax(d, (0.56 + 0.16 * n) - z, 0.005)
        d = smax(d, z - (self.body.sh[2] - 0.005 + 0.02 * n), 0.005)
        d = smax(d, np.abs(x) - 0.175, 0.01)
        tear = step(0.60, 0.68, fbm(P, 11, 3, 9))
        d = d + tear * 0.03
        if detail:
            d = d + (fbm(P, 60, 3, 2) - 0.5) * 0.003
        return d

    def layers(self, P, detail):
        b, m = self.body, mirror(P)
        t = b.torso(m, P, rib=1.25, belly=0.66, neckr=0.036)
        t = smax(t, 0.615 - P[:, 2], 0.02)
        a, claws = b.arms(m)
        base = t
        d = smin(t, a, 0.03)
        f = self.face.dist(P, detail)
        d = smin(d, f["skin"], 0.02)
        d = smax(d, -f["mouth"], 0.005)
        if detail:
            d = d + (fbm(P, 30, 4, 4) - 0.5) * 0.004 + np.clip(ridge(P, 14, 8, 3), 0, 1) * -0.002
        h = None
        for pts, r in self.hair:
            c = chain(P, pts, r, 0.004)
            h = c if h is None else smin(h, c, 0.006)
        q = self.face.local(P)
        cap = ellipsoid(q, (0, 0.024, 0.052), (0.084, 0.098, 0.094))
        cap = smax(cap, -ellipsoid(q, (0, -0.105, 0.0), (0.066, 0.08, 0.10)), 0.02)
        h = smin(h, cap, 0.012)
        if detail:
            h = h + np.sin(np.arctan2(P[:, 0], -(P[:, 1] - self.face.c[1])) * 90 + noise(P, 12, 3) * 9) * 0.0012
        ro = None
        for pts, r in self.roots:
            c = chain(P, pts, r, 0.006)
            ro = c if ro is None else smin(ro, c, 0.012)
        ro = smin(ro, ellipsoid(P, (0, 0, 0.64), (0.085, 0.062, 0.05)), 0.03)
        if detail:
            ro = ro + (fbm(P * V(1, 1, 0.3), 70, 3, 3) - 0.5) * 0.006
        tg = chain(P, self.tongue, [0.013, 0.011, 0.009, 0.0065, 0.002], 0.004)
        return [("skin", d), ("cloth", self.cloth(P, base, detail)), ("hair", h), ("root", ro), ("tongue", tg), ("claw", claws), ("teeth", f["teeth"]), ("eye", f["eye"])]

    # ---------------------------------------------------------------- wings, modelled directly
    def extra(self):
        out = []
        W0, W1, W2, tips, root = (np.array(v, float) for v in (self.W0, self.W1, self.W2, self.tips, self.root))
        rng = np.random.default_rng(3)
        for s in (1, -1):
            S = np.array((s, 1, 1))

            def tube(pts, radii, seg=6):
                P, Fc = [], []
                pts = [np.array(p) for p in pts]
                for i, p in enumerate(pts):
                    d = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
                    u = unit(np.cross(d, (0, 1, 0.01)))
                    v = np.cross(d, u)
                    for k in range(seg):
                        a = k / seg * 2 * math.pi
                        P.append((p + (u * math.cos(a) + v * math.sin(a)) * radii[i]) * S)
                for i in range(len(pts) - 1):
                    for k in range(seg):
                        a, b = i * seg + k, i * seg + (k + 1) % seg
                        Fc.append((a, b, b + seg, a + seg))
                return P, Fc

            def curve(a, b, sag, n=5):
                return [a + (b - a) * t + np.array(sag) * 4 * t * (1 - t) for t in np.linspace(0, 1, n)]
            fingers = [curve(W2, t, (0.03, 0.0, 0.05 - 0.02 * i)) for i, t in enumerate(tips)]
            out.append(tube([W0, (W0 + W1) / 2 + (0, 0.01, 0.02), W1], [0.034, 0.026, 0.028], 7))
            out.append(tube([W1, (W1 + W2) / 2 + (0, 0, 0.02), W2], [0.028, 0.02, 0.023], 7))
            for f in fingers:
                out.append(tube(f, [0.018, 0.014, 0.011, 0.008, 0.003], 5))
            out.append(tube([W1, W1 + (-0.03, -0.05, 0.10), W1 + (-0.07, -0.10, 0.14)], [0.016, 0.011, 0.002], 5))  # thumb claw
            # membrane panels between neighbouring spars, with a scalloped, torn outer edge
            inner = [W0 + (root - W0) * t for t in np.linspace(0, 1, 5)]
            arm = [W2 + (W1 - W2) * t for t in np.linspace(0, 1, 5)]
            spars = [fingers[0], fingers[1], fingers[2], fingers[3]]
            for i in range(4):
                A = spars[i]
                B = spars[i + 1] if i < 3 else None
                U = 9
                if B is None:  # from the last finger to the body
                    edgeA = [np.array(p) for p in arm][::-1] if False else None
                    A2 = [W2 + (W1 - W2) * 0.0, *A[1:]]
                    rows = []
                    for u in range(U):
                        t = u / (U - 1)
                        top = (W2 * (1 - t) + W1 * t) if t < 0.5 else (W1 * (1 - (t - 0.5) * 2) + W0 * (t - 0.5) * 2)
                        if t < 0.5:
                            top = W2 + (W1 - W2) * (t * 2)
                        bot = A2[-1] * (1 - t) + root * t
                        rows.append([top + (bot - top) * v for v in np.linspace(0, 1, 7)])
                    del edgeA
                else:
                    rows = []
                    for u in range(U):
                        t = u / (U - 1)
                        rows.append([np.array(A[0]) * (1 - v) + 0 for v in (0,)] + [
                            self._at(A, v) * (1 - t) + self._at(B, v) * t for v in np.linspace(0, 1, 7)[1:]])
                        rows[-1][0] = np.array(W2)
                P, Fc = [], []
                for side in (1, -1):
                    base = len(P)
                    for u, row in enumerate(rows):
                        t = u / (U - 1)
                        bow = 4 * t * (1 - t)
                        for j, p in enumerate(row):
                            v = j / 6
                            ctr = np.array(W2 if B is not None else (W1 + W0) / 2)
                            q = p + (ctr - p) * bow * (0.26 * v ** 3) + np.array((0, 0.07 * bow * v, 0))
                            if j == 6:
                                q = q + (ctr - q) * rng.uniform(0, 0.10) * (0 < u < U - 1) * (side == 1)
                            P.append((q + np.array((0, 0.0035 * side, 0))) * S)
                    for u in range(U - 1):
                        for j in range(6):
                            a = base + u * 7 + j
                            f = (a, a + 1, a + 8, a + 7)
                            Fc.append(f if side * s > 0 else f[::-1])
                out.append((P, Fc))
        return out

    @staticmethod
    def _at(pts, v):
        x = v * (len(pts) - 1)
        i = min(int(x), len(pts) - 2)
        return np.array(pts[i]) * (1 - (x - i)) + np.array(pts[i + 1]) * (x - i)

    def wingmask(self, P):
        return np.abs(P[:, 0])

    def weights(self, P, W, I, wing=None):
        on, D = self.which(P)
        x, y, z = P.T
        W = self.headweights(P, W, I)
        low = on["root"]
        W[low] = 0
        k1, k2 = step(0.66, 0.54, z), step(0.42, 0.28, z)
        W[:, I["Hips"]] += low * (1 - k1)
        W[:, I["Root1"]] += low * k1 * (1 - k2)
        W[:, I["Root2"]] += low * k1 * k2
        cl = on["cloth"] & (np.abs(x) < 0.2)
        W[np.ix_(cl, [I[n + s] for n in ("UpperArm", "LowerArm", "Hand", "FingA", "FingB") for s in "LR"])] *= 0.05
        h = on["hair"]
        W[h] = 0
        lo = step(self.chin + 0.05, self.chin - 0.10, z)
        W[:, I["Head"]] += h * (1 - lo)
        W[:, I["HairB1"]] += h * lo
        t = on["tongue"]
        W[t] = 0
        zz = [p[2] for p in self.tongue]
        a, b = step(zz[0], zz[1] - 0.01, z), step(zz[2] + 0.02, zz[3], z)
        W[:, I["Jaw"]] += t * (1 - a)
        W[:, I["Tongue1"]] += t * a * (1 - b)
        W[:, I["Tongue2"]] += t * a * b
        if wing is not None and wing.any():
            W[wing] = 0
            for s, sg in (("L", 1), ("R", -1)):
                w = wing & (x * sg > 0)
                ax = np.abs(x)
                k1 = step(self.W1[0] - 0.10, self.W1[0] + 0.22, ax)
                k2 = step(self.W2[0] - 0.12, self.W2[0] + 0.24, ax)
                body = step(0.14, 0.05, ax) * step(self.W0[2] + 0.02, self.W0[2] - 0.12, z)
                W[:, I["Chest"]] += w * body
                W[:, I["Wing1" + s]] += w * (1 - body) * (1 - k1)
                W[:, I["Wing2" + s]] += w * (1 - body) * k1 * (1 - k2)
                W[:, I["Wing3" + s]] += w * (1 - body) * k1 * k2
        return W

    def paint(self, P, N, ao, mat):
        on, D = self.which(P)
        n = len(P)
        x, y, z = P.T
        c = np.tile(rgb("6f675e"), (n, 1))
        c = skin_marks(c, P, 10, 2, rgb("241f24"), rgb("453d3a"), 0.85)
        q = mirror(self.face.local(P))
        ring = step(0.036, 0.014, np.linalg.norm((q - V(0.031, -0.085, 0.010)) * V(1, 0.6, 1.1), axis=1))
        c = mix(c, rgb("0f0d0f"), ring * 0.9)
        r = np.full(n, 0.5, F)
        oil = self.face.drips(P, 0.15, 7) * on["skin"]
        c = mix(c, OIL, oil * 0.97)
        r = np.where(oil > 0.4, 0.12, r)
        c = mix(c, rgb("030303"), step(0.001, -0.007, self.face.dist(P, False)["mouth"]))
        c = mix(c, rgb("171316"), step(0.24, 0.03, D["claw"]) * 0.85 * on["skin"])
        cl = mix(np.tile(rgb("1d1a1c"), (n, 1)), rgb("4a4038"), fbm(P, 16, 4, 3) * 0.9)
        c = np.where(on["cloth"][:, None], cl, c)
        hr = mix(np.tile(rgb("0d0b0b"), (n, 1)), rgb("2d2623"), noise(P * V(1, 1, 0.12), 190, 1))
        c = np.where(on["hair"][:, None], hr, c)
        ro = mix(np.tile(rgb("2a231b"), (n, 1)), rgb("6a5a46"), noise(P * V(1, 1, 0.15), 120, 2))
        ro = mix(ro, rgb("11120c"), step(0.5, 0.15, z) * 0.6)
        c = np.where(on["root"][:, None], ro, c)
        c = np.where(on["tongue"][:, None], mix(np.tile(rgb("15131a"), (n, 1)), rgb("3a3540"), noise(P, 90, 2)), c)
        c = np.where(on["teeth"][:, None], mix(np.tile(rgb("a3997c"), (n, 1)), rgb("1a1813"), step(0.3, 0.8, noise(P, 130, 6)) * 0.8), c)
        c = np.where(on["claw"][:, None], rgb("0d0c0c"), c)
        c = np.where(on["eye"][:, None], mix(np.tile(rgb("e2d8a8"), (n, 1)), rgb("0a0a08"), step(0.0042, 0.003, np.hypot((q[:, 0] - 0.031) * 2.2, q[:, 2] - 0.012))), c)
        r = np.where(on["cloth"] | on["root"], 0.85, np.where(on["hair"], 0.35, np.where(on["tongue"] | on["eye"] | on["teeth"], 0.12, r)))
        w = mat == 1
        if w.any():
            Q = P[w]
            m = mirror(Q)
            v = np.clip(ridge(Q * V(1, 0.2, 1), 5, 3, 4), 0, 1)
            cw = mix(np.tile(rgb("2c2220"), (len(Q), 1)), rgb("54423a"), fbm(Q, 7, 4, 4))
            cw = mix(cw, rgb("120d0f"), v * 0.8)
            spar = np.minimum.reduce([cone(m, self.W0, self.W1, 0.03), cone(m, self.W1, self.W2, 0.025)] + [cone(m, self.W2, t, 0.016, 0.004) for t in self.tips])
            cw = mix(cw, rgb("0f0c0d"), step(0.03, 0.0, spar) * 0.75)
            cw = mix(cw, rgb("0b090a"), step(0.5, 0.8, fbm(Q, 3, 3, 8)) * 0.6)
            c[w] = cw
            r[w] = 0.55
            b = N[w].copy()
            g = np.stack([ridge(Q * V(1, 0.2, 1) + V(*e) * 0.006, 5, 3, 4) for e in ((1, 0, 0), (0, 0, 1))], 1) - v[:, None]
            b[:, 0] -= g[:, 0] * 0.8
            b[:, 2] -= g[:, 1] * 0.8
            N = N.copy()
            N[w] = b / np.linalg.norm(b, axis=1, keepdims=True)
        return c * (0.32 + 0.68 * ao[:, None]), r, N


# ================================================================ 4. the Kapre
class Kapre(Spec):
    vox = (0.0062, 0.014)
    eps = 0.0025
    tris = (6400, 8800)
    headw = 1.7
    neckz = 2.7

    def __init__(self):
        k = 1.95  # built at a man's size, then scaled
        self.k = k
        self.body = Body(hip=0.83, hipw=0.115, chest=0.42, lean=0.17, shw=0.255, neck=0.045, up=0.37, lo=0.36, hand=1.95, armdeg=20, armfwd=0.10, r=1.42, claw=0.022, muscle=1.25)
        b = self.body
        h = np.array(b.headp)
        self.face = Face(h + (0, -0.045, 0.055), 1.15, 0, open=0.7, mw=0.040, mh=0.030, gaunt=0.6, socket=1.2, slit=0.007, eye=0.0140, nose=1.35, wr=1.0, teeth=8, fang=0.006, brow=0.010)
        self.neckz = float(h[2] - 0.09) * k
        self.lo, self.hi = (-0.80 * k, -0.48 * k, -0.01), (0.80 * k, 0.34 * k, 1.72 * k)
        self.bones = [(n, p, tuple(np.array(a) * k), tuple(np.array(c) * k), r * k) for n, p, a, c, r in b.bones()]
        self.glow = [("Eye", [tuple(np.array(e) * k) for e in self.face.eyes()], 0.0105 * k)]

    def layers(self, P, detail):
        P = P / F(self.k)
        b, m = self.body, mirror(P)
        t = b.torso(m, P, rib=0, belly=1.12, neckr=0.085)
        a, claws = b.arms(m, 0.03)
        d = smin(smin(t, a, 0.05), b.legsd(m), 0.04)
        f = self.face.dist(P, detail)
        x, y, z = P.T
        q = self.face.local(P)
        bare = np.maximum(step(0.03, 0.0, ellipsoid(q, (0, -0.10, -0.02), (0.065, 0.075, 0.075))), step(0.17, 0.09, claws))
        bare = np.maximum(bare, step(0.24, 0.07, z))
        bare = np.maximum(bare, 0.75 * step(0.0, -0.03, ellipsoid(P, (0, b.chestp[1] - 0.15, b.chestp[2] - 0.02), (0.15, 0.10, 0.17))))
        # hair: long tufts that hang down
        S = P * V(1, 1, 0.22)
        tuft = fbm(S + V(0, 0, 0), 20, 3, 5)
        fur = d - (0.012 + 0.034 * tuft) * (1 - bare)
        if detail:
            fur = fur - (noise(P * V(1, 1, 0.12), 130, 2) - 0.5) * 0.010 * (1 - bare)
        d = fur
        d = smin(d, f["skin"], 0.03)
        # beard and mane
        hang = P * V(1, 1, 0.10)
        bd = ellipsoid(q, (0, -0.048, self.face.zc - 0.045), (0.062, 0.040, 0.085 + 0.0)) - 0.020 * (noise(hang, 62, 1) - 0.4) - 0.010 * noise(hang, 190, 2)
        mane = ellipsoid(q, (0, 0.055, 0.02), (0.105, 0.095, 0.14)) - 0.022 * (noise(hang, 48, 4) - 0.4) - 0.010 * noise(hang, 170, 6)
        mane = smax(mane, -ellipsoid(q, (0, -0.115, -0.035), (0.066, 0.088, 0.088)), 0.015)
        hair = np.minimum(bd * 1.15, mane)
        d = smax(d, -f["mouth"] * 1.15, 0.005)
        hair = smax(hair, -(f["mouth"] - 0.008), 0.005)
        # bahag (loincloth)
        wrap = np.abs(t - 0.014) - 0.010
        wrap = smax(wrap, np.abs(z - (b.pelvis[2] - 0.005)) - 0.040, 0.01)
        flap = box(P, (0, -0.135, b.pelvis[2] - 0.20), (0.075, 0.012, 0.19), 0.008) - np.sin(x * 70) * 0.004
        cloth = np.minimum(wrap, flap)
        k = F(self.k)
        return [("skin", d * k * 0.9), ("hair", hair * k * 0.9), ("cloth", cloth * k * 0.9), ("claw", claws * k), ("teeth", f["teeth"] * k), ("eye", f["eye"] * k)]

    def headweights(self, P, W, I, hair=None):
        return super().headweights(P / F(self.k), W, I)

    def weights(self, P, W, I):
        on, _ = self.which(P)
        W = self.headweights(P, W, I)
        q = self.face.local(P / F(self.k))
        beard = on["hair"] & (q[:, 2] < self.face.zm) & (q[:, 1] < 0)
        W[beard] = 0
        W[beard, I["Jaw"]] = 1
        fl = on["cloth"]
        for s in "LR":
            W[fl, I["UpperLeg" + s]] *= 0.25
        return W

    def paint(self, P, N, ao, mat):
        on, D = self.which(P)
        n = len(P)
        Q = P / F(self.k)
        x, y, z = Q.T
        q = self.face.local(Q)
        m = mirror(q)
        strand = noise(Q * V(1, 1, 0.12), 130, 2)
        c = mix(np.tile(rgb("17120e"), (n, 1)), rgb("4a3a2a"), strand * fbm(Q, 6, 3, 2) * 1.5)
        moss = step(0.50, 0.68, fbm(Q, 5, 4, 6)) * step(-0.2, 0.6, N[:, 2] + 0.3)
        c = mix(c, rgb("2f3a1e"), moss * 0.75)
        bare = np.maximum(step(0.03, 0.0, ellipsoid(q, (0, -0.10, -0.02), (0.065, 0.075, 0.075))), step(0.17 * self.k, 0.09 * self.k, D["claw"]))
        sk = skin_marks(np.tile(rgb("40342b"), (n, 1)), Q, 14, 2, rgb("15100d"), rgb("2a211b"), 0.8)
        c = mix(c, sk, bare)
        ring = step(0.034, 0.016, np.linalg.norm((m - V(0.031, -0.085, 0.010)) * V(1, 0.6, 1.1), axis=1))
        c = mix(c, rgb("080605"), ring * 0.9)
        c = mix(c, rgb("040303"), step(0.001, -0.007, self.face.dist(Q, False)["mouth"]))
        r = 0.85 - 0.25 * bare
        hr = mix(np.tile(rgb("120e0b"), (n, 1)), rgb("3c3024"), strand)
        hr = mix(hr, rgb("2f3a1e"), moss * 0.5)
        c = np.where(on["hair"][:, None], hr, c)
        cl = mix(np.tile(rgb("5a4a30"), (n, 1)), rgb("2a2118"), fbm(Q, 14, 4, 3))
        cl = mix(cl, rgb("1f2a3a"), step(0.55, 0.9, np.sin(z * 120)) * 0.7)
        c = np.where(on["cloth"][:, None], cl, c)
        c = np.where(on["teeth"][:, None], mix(np.tile(rgb("8f7d52"), (n, 1)), rgb("201a10"), step(0.3, 0.8, noise(Q, 110, 6)) * 0.8), c)
        c = np.where(on["claw"][:, None], rgb("16120e"), c)
        c = np.where(on["eye"][:, None], rgb("ffb04a"), c)
        r = np.where(on["teeth"] | on["eye"], 0.2, r)
        return c * (0.30 + 0.70 * ao[:, None]), r, N


# ================================================================ 5. the Tikbalang
class Tikbalang(Spec):
    vox = (0.0048, 0.0095)
    eps = 0.0018
    tris = (6800, 9000)
    headw = 1.6

    def __init__(self):
        self.body = Body(hip=1.42, hipw=0.10, chest=0.50, lean=0.20, shw=0.205, neck=0.20, up=0.44, lo=0.46, hand=1.45, armdeg=17, armfwd=0.08, r=1.08, claw=0.022, muscle=1.0)
        b = self.body
        # horse legs: the knee forward, the hock far back
        b.kneej = (0.125, -0.15, 0.95)
        self.hock = (0.125, 0.17, 0.52)
        self.fet = (0.13, 0.03, 0.15)
        b.ankle = self.hock
        b.toe = self.fet
        h = np.array(b.headp)
        self.h = h
        self.poll = h + (0, -0.005, 0.09)
        self.muz = h + (0, -0.40, -0.12)
        self.neckz = float(h[2] - 0.15)
        self.lo, self.hi = (-0.62, -0.74, 0.0), (0.62, 0.50, 2.50)
        bl = b.bones()
        fixed = []
        for n, p, a, c, r in bl:
            if n == "Jaw":
                a, c = tuple(self.poll + (0, -0.07, -0.075)), tuple(self.muz + (0, 0.05, -0.07))
            if n == "Head":
                c = tuple(self.muz)
                r = 0.10
            fixed.append((n, p, a, c, r))
            if n.startswith("Foot"):
                s = 1 if n.endswith("L") else -1
                fixed.append(("Hoof" + n[-1], n, (self.fet[0] * s, self.fet[1], self.fet[2]), (self.fet[0] * s, self.fet[1] - 0.05, 0.02), 0.06))
        fixed += [("Tail1", "Hips", (0, 0.10, 1.46), (0, 0.22, 1.15), 0), ("Tail2", "Tail1", (0, 0.22, 1.15), (0, 0.24, 0.70), 0)]
        self.bones = fixed
        rng = np.random.default_rng(8)
        self.mane = []
        for i in range(46):
            t = i / 45
            p = self.poll * (1 - t) + np.array((0, b.neckp[1] + 0.12, b.neckp[2] + 0.0)) * t + (0, 0.062 + 0.045 * t, 0.07 * (1 - t))
            s = rng.choice((-1, 1))
            L = rng.uniform(0.18, 0.36)
            pts = [tuple(p)]
            for j in range(4):
                p = p + (s * (0.058, 0.044, 0.018, 0.004)[j] + rng.normal(0, 0.008), 0.012 + rng.normal(0, 0.01), -L / 4 + (0.03 if j == 0 else 0))
                pts.append(tuple(p))
            r0 = rng.uniform(0.012, 0.018)
            self.mane.append((pts, [r0, r0 * 0.95, r0 * 0.75, r0 * 0.45, 0.002]))
        for i in range(7):  # forelock
            p = self.poll + (rng.uniform(-0.03, 0.03), -0.02, 0.055)
            pts = [tuple(p)]
            for j in range(3):
                p = p + (rng.normal(0, 0.012), -0.045, -0.045)
                pts.append(tuple(p))
            self.mane.append((pts, [0.012, 0.010, 0.007, 0.002]))
        self.tail = []
        for i in range(12):
            p = np.array((rng.normal(0, 0.012), 0.10, 1.46))
            pts = [tuple(p)]
            for j in range(6):
                p = p + (rng.normal(0, 0.014), (0.07, 0.04, 0.02, 0.0, -0.01, -0.01)[j], (-0.05, -0.13, -0.16, -0.16, -0.14, -0.12)[j])
                pts.append(tuple(p))
            self.tail.append((pts, [0.018, 0.017, 0.016, 0.014, 0.011, 0.007, 0.002]))
        e = self.poll + (0.062, -0.115, -0.018)
        self.eyec = tuple(e)
        self.glow = [("Eye", [tuple(e), (-e[0], e[1], e[2])], 0.0165)]

    def head(self, P, m, detail):
        po, mu = self.poll, self.muz
        d = cone(m, tuple(po + (0, -0.03, 0)), tuple(po + (0, -0.16, -0.045)), 0.088, 0.070)
        d = smin(d, cone(m, tuple(po + (0, -0.15, -0.035)), tuple(mu + (0, 0.03, 0.0)), 0.060, 0.046), 0.04)
        d = smin(d, ellipsoid(m, tuple(mu), (0.050, 0.052, 0.044)), 0.03)
        d = smin(d, ellipsoid(m, tuple(po + (0.04, -0.09, -0.07)), (0.035, 0.075, 0.06)), 0.04)  # cheeks
        d = smin(d, cone(m, tuple(po + (0.030, -0.19, -0.06)), tuple(mu + (0.026, 0.09, 0.005)), 0.016, 0.010), 0.015)
        d = smin(d, cone(m, tuple(po + (0.055, -0.070, 0.026)), tuple(po + (0.058, -0.145, 0.006)), 0.018, 0.013), 0.015)  # brow
        d = smax(d, -ellipsoid(m, tuple((po + mu) / 2 + (0.074, 0.01, -0.022)), (0.026, 0.085, 0.030)), 0.025)  # sunken cheeks
        d = smax(d, -sphere(m, tuple(np.array(self.eyec) + (0.016, -0.004, 0)), 0.024), 0.012)
        lid = smax(sphere(m, self.eyec, 0.0215), 0.010 - np.abs(P[:, 2] - self.eyec[2]), 0.003)
        d = smin(d, lid, 0.006)
        d = smax(d, -ellipsoid(m, tuple(mu + (0.030, -0.042, 0.016)), (0.011, 0.018, 0.015)), 0.008)
        ear = cone(m, tuple(po + (0.045, 0.0, 0.07)), tuple(po + (0.075, 0.01, 0.21)), 0.024, 0.004)
        ear = smax(ear, -cone(m, tuple(po + (0.050, -0.022, 0.09)), tuple(po + (0.077, -0.008, 0.20)), 0.015, 0.002), 0.004)
        d = smin(d, ear, 0.015)
        # lower jaw, hanging open
        j0, j1 = po + (0, -0.075, -0.090), mu + (0, 0.030, -0.086)
        jw = cone(m, tuple(j0 + (0.030, 0, 0)), tuple(j1 + (0.012, 0, 0)), 0.044, 0.027)
        jw = smin(jw, ellipsoid(m, tuple(j1), (0.038, 0.036, 0.026)), 0.02)
        gap = cone(m, tuple(po + (0, -0.16, -0.085)), tuple(mu + (0, -0.05, -0.052)), 0.018, 0.036)
        gap = smax(gap, np.abs(P[:, 0]) - 0.034, 0.01)
        return smax(d, -gap, 0.008), smax(jw, -gap, 0.006), gap

    def layers(self, P, detail):
        b, m = self.body, mirror(P)
        t = b.torso(m, P, rib=0.7, belly=0.86, neckr=0.075)
        nk = cone(m, (0, b.neckp[1] + 0.03, b.neckp[2] - 0.06), tuple(self.poll + (0, 0.015, -0.03)), 0.105, 0.070)
        a, claws = b.arms(m)
        r = 1.0
        leg = cone(m, b.hipj, b.kneej, 0.098 * r, 0.060 * r)
        leg = smin(leg, cone(m, b.kneej, self.hock, 0.060 * r, 0.036 * r), 0.03)
        leg = smin(leg, sphere(m, (0.125, 0.02, 0.80), 0.062), 0.06)
        leg = smin(leg, cone(m, self.hock, self.fet, 0.038, 0.029), 0.02)
        leg = smin(leg, sphere(m, self.fet, 0.038), 0.02)
        leg = smin(leg, cone(m, (self.hock[0], self.hock[1] + 0.03, self.hock[2] + 0.03), self.hock, 0.018, 0.026), 0.02)
        hoof = cone(m, self.fet, (0.13, -0.035, 0.045), 0.036, 0.060)
        hoof = smax(hoof, 0.004 - P[:, 2], 0.004)
        hoof = smax(hoof, P[:, 2] - 0.132 + (P[:, 1]) * 0.3, 0.006)
        hd, jw, gap = self.head(P, m, detail)
        d = smin(smin(t, a, 0.04), leg, 0.04)
        d = smin(d, nk, 0.07)
        d = smin(d, hd, 0.03)
        d = np.minimum(d, jw)
        if detail:
            d = d + (fbm(P, 24, 4, 4) - 0.5) * 0.005 - np.clip(ridge(P, 8, 8, 3), 0, 1) * 0.003 + (noise(P * V(1, 1, 0.2), 300, 1) - 0.5) * 0.0012
        mn = None
        for pts, rr in self.mane + self.tail:
            c = chain(P, pts, rr, 0.005)
            mn = c if mn is None else smin(mn, c, 0.006)
        if detail:
            mn = mn + (noise(P * V(1, 1, 0.15), 240, 3) - 0.5) * 0.004
        te = None  # two long rows of horse teeth, bared round the front and along both sides
        for top in (1, -1):
            base = self.muz + (0, -0.026, -0.034) if top > 0 else self.muz + (0, 0.010, -0.074)
            for i in range(13):
                k = (i - 6) / 6
                p = base + np.array((math.sin(k * 1.45) * 0.0345, 0.030 * k * k + 0.072 * abs(k) ** 5, 0.012 * abs(k) ** 4 * top))
                ln = 0.021 - 0.009 * abs(k)
                c = cone(P, tuple(p + (0, 0.004, top * 0.010)), tuple(p + (0, -0.003, -top * ln)), 0.0060, 0.0048)
                te = c if te is None else np.minimum(te, c)
        return [("skin", d), ("hair", mn), ("hoof", hoof), ("claw", claws), ("teeth", te), ("eye", sphere(m, self.eyec, 0.0185))]

    def weights(self, P, W, I):
        on, _ = self.which(P)
        x, y, z = P.T
        po, mu = self.poll, self.muz
        hd = np.minimum(cone(P, tuple(po), tuple(mu), 0.12, 0.07), cone(P, tuple(po + (0, -0.06, -0.08)), tuple(mu + (0, 0.03, -0.09)), 0.05, 0.05))
        t = np.maximum(step(0.04, -0.01, hd) * step(0.10, -0.02, y - po[1]), step(0.10, 0.06, np.linalg.norm(P - (po + (0, 0, 0.14)).astype(F), axis=1)))
        W = W * (1 - t[:, None])
        # jaw: below the line from the jaw joint to the mouth
        line = (po[2] - 0.075) + (mu[2] - 0.058 - po[2] + 0.075) * np.clip((po[1] - 0.08 - y) / 0.32, 0, 1.2)
        j = step(0.008, -0.012, z - line) * step(po[1] - 0.05, po[1] - 0.12, y)
        W[:, I["Head"]] += t * (1 - j)
        W[:, I["Jaw"]] += t * j
        tl = on["hair"] & (z < 1.52) & (y > 0.04)
        W[tl] = 0
        k, k0 = step(1.25, 1.05, z), step(1.48, 1.40, z)
        W[:, I["Hips"]] += tl * (1 - k0)
        W[:, I["Tail1"]] += tl * k0 * (1 - k)
        W[:, I["Tail2"]] += tl * k0 * k
        return W

    def paint(self, P, N, ao, mat):
        on, D = self.which(P)
        n = len(P)
        x, y, z = P.T
        coat = noise(P * V(1, 1, 0.2), 300, 1)
        c = mix(np.tile(rgb("17120f"), (n, 1)), rgb("372a21"), fbm(P, 5, 4, 2) * 0.9 + (coat - 0.5) * 0.4)
        c = mix(c, rgb("0c0908"), step(1.0, 0.45, z) * 0.75)
        c = skin_marks(c, P, 7, 5, rgb("120d0b"), rgb("1f1713"), 0.6)
        blaze = step(0.026, 0.012, np.abs(x) + (noise(P, 40, 2) - 0.5) * 0.02) * step(self.poll[1] - 0.04, self.poll[1] - 0.12, y) * step(self.neckz, self.neckz + 0.05, z) * step(0.1, 0.5, N[:, 2])
        c = mix(c, mix(np.tile(rgb("8d8676"), (n, 1)), rgb("3a352d"), np.clip(ridge(P, 20, 3, 4), 0, 1)), blaze * 0.8)
        mz = step(0.085, 0.04, np.linalg.norm(P - self.muz.astype(F), axis=1))
        c = mix(c, rgb("1c1718"), mz * 0.7)
        r = np.full(n, 0.6, F)
        _, _, gap = self.head(P, mirror(P), False)
        wet = step(0.012, 0.0, gap)
        c = mix(c, OIL, wet * 0.9)
        col = np.stack([x, y * 0.5, 0 * z], 1)
        drip = step(0.5, 0.7, noise(col, 130, 3)) * step(0.14, 0.05, np.hypot(x, y - self.muz[1] - 0.05)) * step(self.muz[2] - 0.05, self.muz[2] - 0.075, z) * step(self.neckz - 0.25, self.neckz, z)
        c = mix(c, OIL, drip * 0.95)
        r = np.where((wet > 0.5) | (drip > 0.5), 0.13, r)
        ring = step(0.062, 0.022, np.linalg.norm(mirror(P) - V(*self.eyec), axis=1))
        c = mix(c, rgb("070506"), ring * 0.9)
        hr = mix(np.tile(rgb("0c0a09"), (n, 1)), rgb("2e2621"), noise(P * V(1, 1, 0.15), 240, 3))
        c = np.where(on["hair"][:, None], hr, c)
        c = np.where(on["hoof"][:, None], mix(np.tile(rgb("1a1613"), (n, 1)), rgb("4d443a"), noise(P * V(1, 1, 4), 30, 2)), c)
        c = np.where(on["teeth"][:, None], mix(np.tile(rgb("b0a27c"), (n, 1)), rgb("2a2212"), step(0.4, 0.85, noise(P, 90, 6)) * 0.8), c)
        c = np.where(on["claw"][:, None], rgb("100d0b"), c)
        c = np.where(on["eye"][:, None], rgb("f2ead0"), c)
        r = np.where(on["eye"] | on["teeth"], 0.15, np.where(on["hoof"], 0.4, np.where(on["hair"], 0.45, r)))
        return c * (0.32 + 0.68 * ao[:, None]), r, N


# ================================================================ 6. what the Other Guard has under the face
class OtherGuard(Spec):
    vox = (0.0030, 0.0050)
    tris = (9000, 1800)
    headw = 1.5

    def __init__(self):
        # origin = the middle of the player's head; the neck goes down into the collar
        self.face = Face((0, 0, 0.0), 1.12, 0, open=0.55, mw=0.056, mh=0.026, smile=11.0, gaunt=1.35, socket=1.30, eye=0.0, slit=0, nose=0.95, wr=1.1, teeth=15, lid=False, ears=False, brow=-0.006, long=0.012)
        self.neckz = -0.205
        self.lo, self.hi = (-0.16, -0.18, -0.36), (0.16, 0.17, 0.18)
        self.bones = [("Root", None, (0, 0.02, -0.34), (0, 0.02, -0.24), 0.06), ("Neck", "Root", (0, 0.02, -0.24), (0, 0.01, -0.12), 0.05),
                      ("Head", "Neck", (0, 0.01, -0.12), (0, 0, 0.10), 0.10), ("Jaw", "Head", (0, 0.0, -0.045), (0, -0.09, -0.13), 0)]
        self.glow = [("Eye", [self.face.world((sx * 0.031, -0.066, 0.012)) for sx in (1, -1)], 0.0035)]

    def layers(self, P, detail):
        f = self.face.dist(P, detail)
        nk = cone(P, (0, 0.025, -0.36), (0, 0.012, -0.08), 0.052, 0.044)
        m = mirror(P)
        nk = smin(nk, cone(m, (0.012, -0.030, -0.36), (0.045, 0.0, -0.10), 0.010, 0.011), 0.012)
        d = smin(f["skin"], nk, 0.02)
        # the eyes are simply not there
        q = mirror(self.face.local(P))
        d = smax(d, -ellipsoid(q, (0.031, -0.080, 0.012), (0.0185, 0.034, 0.0135)), 0.006)
        d = smax(d, -f["mouth"], 0.004)
        if detail:
            d = d + (fbm(P, 45, 3, 3) - 0.5) * 0.002
        return [("skin", d), ("teeth", f["teeth"])]

    def paint(self, P, N, ao, mat):
        on, _ = self.which(P)
        n = len(P)
        c = np.tile(rgb("d6d2c6"), (n, 1))
        c = mix(c, rgb("9c978b"), fbm(P, 12, 4, 2) * 0.8)
        c = mix(c, rgb("4c4a46"), np.clip(ridge(P, 22, 3, 6), 0, 1) * 0.7)  # cracked like old paint
        q = mirror(self.face.local(P))
        e = ellipsoid(q, (0.031, -0.086, 0.012), (0.020, 0.030, 0.015))
        c = mix(c, rgb("020202"), step(0.006, -0.001, e))
        c = mix(c, rgb("2b2926"), step(0.022, 0.004, e) * 0.6)
        inside = step(0.001, -0.005, self.face.dist(P, False)["mouth"])
        oil = np.clip(self.face.drips(P, 0.08, 4) * 0.9 + self.face.tears(P, 0.10, 6), 0, 1) * on["skin"]
        c = mix(c, OIL, oil * 0.95)
        c = mix(c, rgb("020202"), inside)
        c = mix(c, rgb("1a1917"), step(-0.20, -0.30, P[:, 2]) * 0.9)
        c = np.where(on["teeth"][:, None], mix(np.tile(rgb("d8d0b4"), (n, 1)), rgb("4a4434"), noise(P, 120, 6) * 0.6), c)
        r = np.where(oil > 0.4, 0.12, np.where(on["teeth"], 0.2, 0.55))
        return c * (0.28 + 0.72 * ao[:, None]), r, N


ALL = {"Watcher": Watcher, "LampWoman": LampWoman, "Manananggal": Manananggal, "Kapre": Kapre, "Tikbalang": Tikbalang, "OtherGuard": OtherGuard}
