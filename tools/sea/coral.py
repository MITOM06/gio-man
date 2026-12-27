"""Dựng san hô, bọt biển, hải quỳ, tảo, cỏ biển, sao biển, nhím biển, hà (ROADMAP AM3). Không có bản quét CC0 nên dựng lưới bằng trường
khoảng cách và ống; vân bề mặt lấy ở tools/sea/tex.py.
Dùng: python -I tools/sea/coral.py [tên ...] rồi chạy tools/sea/build_res.gd.
Màu đỉnh: R = độ hở (AO), G = đầu non / mép sáng, B = lệch sắc trong cây, A = trọng số đung đưa (0 gốc .. 1 ngọn) hoặc phát sáng.
Đơn vị mét; gốc cây ở y = 0, phần chân thò xuống dưới vài cm."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sdf import Field, Noise, Soup, save, smin, tris_ok

R = lambda s: np.random.default_rng(s)
unit = lambda v: np.asarray(v, float) / max(np.linalg.norm(v), 1e-9)


def finish(m, tip=None, hue=None, sway=None):
    n = len(m["v"])
    z = np.zeros(n)
    m["c"] = np.stack([m["ao"], z if tip is None else tip, np.full(n, 0.5) if hue is None else hue, z if sway is None else sway], 1)
    return tris_ok(m)


def rot(ax, a):
    ax = unit(ax)
    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


# ---------- San hô cứng ----------

def nao(seed, r=0.5, sq=0.72, lob=0.10):
    """San hô não: mái vòm lùn hơi méo, chân thắt lại."""
    ns = Noise(seed)
    F = Field([-r * 1.35, -0.12, -r * 1.35], [r * 1.35, r * 1.25, r * 1.35], r / 26)

    def f(p):
        q = p.copy()
        q[..., 1] = (q[..., 1] - 0.10 * r) / sq
        d = np.linalg.norm(q, axis=-1) - r * (1.0 + lob * 1.6 * ns(p / r, 1.7, 2))
        neck = np.maximum(np.linalg.norm(p[..., [0, 2]], axis=-1) - r * 0.80, p[..., 1] - r * 0.25)
        return np.minimum(np.maximum(d * 0.8, -(p[..., 1] - 0.02)), neck)
    F.add(f, [-r * 1.4, -0.12, -r * 1.4], [r * 1.4, r * 1.3, r * 1.4])
    m = F.build(1500, r * 0.5)
    return finish(m, np.clip(m["v"][:, 1] / (r * sq), 0, 1) * 0.35, 0.5 + 0.5 * ns(m["v"], 2.2))


def sao(seed, r=0.6):
    """San hô khối sao (Orbicella): cụm bướu tròn chen nhau trên một mô."""
    g = R(seed)
    ns = Noise(seed)
    F = Field([-r * 1.3, -0.12, -r * 1.3], [r * 1.3, r * 1.45, r * 1.3], r / 30)
    F.ball([0, 0.05, 0], r * 0.72, 0.0, (1, 0.8, 1))
    n = 26
    for i in range(n):
        y = 1 - (i + 0.5) / n
        a = i * 2.39996 + g.uniform(-0.3, 0.3)
        s = np.sqrt(1 - y * y)
        d = np.array([np.cos(a) * s, y * 0.95, np.sin(a) * s])
        rr = r * g.uniform(0.17, 0.27)
        c = d * r * g.uniform(0.70, 0.86) + [0, 0.05, 0]
        F.capsule(c * 0.6, c, rr * 0.8, rr, 0.03 * r / 0.6)
    m = F.build(2600, r * 0.35)
    v = m["v"]
    return finish(m, np.clip((np.linalg.norm(v, axis=1) / r - 0.75) * 2.2, 0, 1), 0.5 + 0.5 * ns(v, 2.5))


def sung_nai(seed, r=0.9):
    """San hô sừng nai (Acropora palmata): thân mập, cành dẹt như mái chèo toả ngang, ngọn sáng."""
    g = R(seed)
    F = Field([-r * 1.35, -0.15, -r * 1.35], [r * 1.35, r * 1.25, r * 1.35], r / 58)
    tips = []

    def grow(p, d, w, depth):
        ln = w * g.uniform(2.6, 3.6) * (1.25 if depth == 0 else 1.0)
        q = p + d * ln
        q[1] = max(q[1], 0.12)
        fl = np.clip(depth * 0.9, 0, 1.5)
        F.capsule(p, q, w * 0.62, w * (0.62 if depth < 3 else 0.55), 0.035 * r, (np.array([0.0, 1, 0]), 1.0 + fl) if fl > 0 else None)
        if depth >= 4 or w < 0.035 * r:
            tips.append(q)
            return
        k = 2 if g.random() < 0.72 or depth == 0 else 3
        for i in range(k):
            a = (i - (k - 1) / 2) * g.uniform(0.75, 1.15)
            e = rot([0, 1, 0], a + g.uniform(-0.15, 0.15)) @ d
            e[1] = e[1] * 0.45 + g.uniform(0.08, 0.34)
            grow(q, unit(e), w * g.uniform(0.74, 0.90), depth + 1)
    F.capsule([0, -0.12, 0], [0, 0.16 * r, 0], 0.17 * r, 0.12 * r, 0.02)
    k = 5
    for i in range(k):
        a = 2 * np.pi * i / k + g.uniform(-0.3, 0.3)
        grow(np.array([0, 0.12 * r, 0]), unit([np.cos(a), g.uniform(0.35, 0.9), np.sin(a)]), 0.125 * r, 0)
    m = F.build(5200, 0.22 * r)
    v = m["v"]
    from scipy.spatial import cKDTree
    d, _ = cKDTree(np.array(tips)).query(v)
    return finish(m, np.clip(1 - d / (0.24 * r), 0, 1) ** 1.3, np.clip(v[:, 1] / r, 0, 1))


def sung_huou(seed, r=0.6, thick=1.0):
    """San hô sừng hươu (Acropora cervicornis): bụi cành mảnh nhọn đầu."""
    g = R(seed)
    F = Field([-r * 1.25, -0.1, -r * 1.25], [r * 1.25, r * 1.5, r * 1.25], r / 62)
    tips = []

    def grow(p, d, w, depth):
        n = g.integers(2, 4)
        for i in range(n):
            q = p + d * r * g.uniform(0.13, 0.20)
            F.capsule(p, q, w, w * 0.93, 0.012 * r)
            p, w = q, w * 0.93
            d = unit(d + g.normal(0, 0.16, 3) + [0, 0.10, 0])
            if depth < 3 and g.random() < 0.78:
                b = unit(np.cross(d, g.normal(size=3)))
                grow(p, unit(d * 0.55 + b * 0.85 + [0, 0.12, 0]), w * 0.84, depth + 1)
        q = p + d * r * 0.07
        F.capsule(p, q, w * 0.9, w * 0.45, 0.008 * r)
        tips.append(q)
    for i in range(9):
        a = i * 2.39996
        s = 0.12 + 0.20 * np.sqrt(i / 9)
        grow(np.array([np.cos(a) * s * r, -0.06, np.sin(a) * s * r]), unit([np.cos(a) * 0.8, g.uniform(0.6, 1.4), np.sin(a) * 0.8]), 0.036 * r * thick, 0)
    m = F.build(6400, 0.16 * r, keep=0)
    from scipy.spatial import cKDTree
    d, _ = cKDTree(np.array(tips)).query(m["v"])
    return finish(m, np.clip(1 - d / (0.09 * r), 0, 1), np.clip(m["v"][:, 1] / r, 0, 1))


def la(seed, r=0.5):
    """San hô lá (Agaricia / Montipora): nhiều phiến cong gợn mép xếp như bắp cải."""
    g = R(seed)
    s = Soup()
    n = 11
    for i in range(n):
        a0 = i * 2.39996
        t = (i + 1) / n
        rad = r * (0.35 + 0.65 * t) * g.uniform(0.85, 1.1)
        lift = (1.15 - 0.75 * t) * r * 0.75
        span = g.uniform(1.6, 2.3)
        U, V = 7, 13
        u = np.linspace(0, 1, U)[:, None]
        v = np.linspace(-1, 1, V)[None, :]
        ang = a0 + v * span * 0.5
        rr = rad * u * (1 - 0.28 * np.abs(v) ** 3) * (1 + 0.06 * np.sin(v * 9 + i))
        y = 0.02 + lift * u ** 1.4 + 0.075 * r * np.sin(v * 7.5 + i * 1.3) * u ** 2
        P = np.stack([np.cos(ang) * (rr + 0.05 * r), np.broadcast_to(y, rr.shape), np.sin(ang) * (rr + 0.05 * r)], -1)
        th = (0.028 * r + 0.012 * (1 - u))[..., None] * np.array([0, 1, 0])
        uv = np.stack([rr * v * 2.4, rr * 2.4], -1)
        ao = np.clip(0.30 + 0.75 * u, 0, 1) * np.ones_like(v)
        tip = np.clip((u - 0.86) * 8, 0, 1) * np.ones_like(v)
        c = np.stack([ao, tip, np.full(rr.shape, 0.3 + 0.4 * (i % 3) / 2), np.zeros(rr.shape)], -1)
        cu = c.copy()
        cu[..., 0] *= 0.55
        s.grid(P + th, uv, c)
        s.grid(P - th, uv, cu, flip=True)
        # mép
        E = np.stack([(P + th)[-1], (P - th)[-1]])
        s.grid(E, np.stack([uv[-1], uv[-1] + 0.02]), np.stack([c[-1], c[-1]]))
    return s.merged()


def ban(seed, r=0.7):
    """San hô bàn: vài kệ mỏng toả ngang từ một cuống, mặt trên sần."""
    g = R(seed)
    ns = Noise(seed)
    s = Soup()
    lv = [(0.0, 0.0, 0.34, 1.0), (0.22, -0.12, 0.20, 0.62), (-0.26, 0.16, 0.13, 0.5)]
    for i, (x, z, y0, k) in enumerate(lv):
        U, V = 9, 29
        u = np.linspace(0, 1, U)[:, None]
        a = np.linspace(0, 2 * np.pi, V)[None, :]
        rim = 1 + 0.12 * np.sin(a * 3 + i) + 0.07 * np.sin(a * 7 + i * 2) + 0.03 * np.sin(a * 13)
        rr = r * k * u * rim
        y = y0 * r * 1.35 + 0.16 * r * k * u ** 1.6 + 0.03 * r * np.sin(a * 5 + i) * u
        P = np.stack([x * r + np.cos(a) * rr, y * np.ones_like(rr), z * r + np.sin(a) * rr], -1)
        P[..., 1] += 0.02 * r * ns(P, 9 / r, 2) * u
        th = (0.045 * r * (1 - 0.72 * u))[..., None] * np.array([0, 1, 0])
        uv = P[..., [0, 2]] * 2.2
        one = np.ones_like(rr)
        c = np.stack([one * 0.95, np.clip((u - 0.84) * 6, 0, 1) * one, one * (0.35 + 0.2 * i), one * 0], -1)
        cu = c.copy()
        cu[..., 0] = 0.30 + 0.25 * (u * one)
        s.grid(P + th * 0.3, uv, c, closed=True)
        s.grid(P - th, uv, cu, closed=True, flip=True)
        E = np.stack([(P + th * 0.3)[-1], (P - th)[-1]])
        s.grid(E, np.stack([uv[-1], uv[-1] + 0.02]), np.stack([c[-1], c[-1]]), closed=True)
        s.tube([[x * r * 0.4, -0.1, z * r * 0.4], [x * r * 0.7, y0 * r * 0.7, z * r * 0.7], [x * r, y0 * r * 1.36, z * r]], [0.13 * r * k + 0.03, 0.10 * r * k + 0.02, 0.20 * r * k], 9,
               (0.4, 0, 0.4, 0), (0.3, 0, 0.4, 0), 2.4, cap=False)
    return s.merged()


# ---------- Bọt biển ----------

def ong(seed, h=0.7, n=6):
    """Bọt biển ống: chùm ống rỗng miệng loe."""
    g = R(seed)
    s = Soup()
    for i in range(n):
        a = i * 2.39996
        b = np.array([np.cos(a), 0, np.sin(a)]) * 0.10 * np.sqrt(i) * h / 0.7
        L = h * g.uniform(0.55, 1.0)
        r = h * g.uniform(0.075, 0.105)
        d = unit([np.cos(a) * 0.28, 1, np.sin(a) * 0.28])
        side = unit(np.cross(d, [0.2, 0, 1]))
        up2 = np.cross(side, d)
        prof = [(-0.08, 0.72), (0.10, 0.88), (0.35, 1.0), (0.62, 1.06), (0.85, 1.12), (0.965, 1.16), (1.0, 1.04), (0.975, 0.86), (0.80, 0.74), (0.5, 0.62)]
        A = np.linspace(0, 2 * np.pi, 13)
        ph = g.uniform(0, 6)
        P, C, U = [], [], []
        for j, (t, k) in enumerate(prof):
            bend = side * np.sin(t * 2 + ph) * 0.05 * h
            rr = r * k * (1 + 0.07 * np.sin(A * 3 + ph + t * 5) + 0.05 * np.sin(A * 5 - t * 9))
            P.append(b + d * L * t + bend + np.cos(A)[:, None] * side * rr[:, None] + np.sin(A)[:, None] * up2 * rr[:, None])
            ins = j >= 7
            ao = [0.35, 0.6, 0.85, 0.95, 1, 1, 1, 0.6, 0.22, 0.05][j]
            C.append(np.tile([ao, 1.0 if j in (5, 6) else 0.0, 0.3 + 0.1 * (i % 4), 0.0], (13, 1)))
            U.append(np.stack([A / (2 * np.pi) * 2, np.full(13, t * L * 2.2)], -1))
        s.grid(np.stack(P), np.stack(U), np.stack(C), closed=True, flip=True)
    return s.merged()


def thung(seed, h=0.95):
    """Bọt biển thùng: thành dày có gờ dọc sâu, lòng rỗng."""
    ns = Noise(seed)
    s = Soup()
    prof = [(-0.08, 0.30), (0.08, 0.36), (0.25, 0.44), (0.45, 0.50), (0.65, 0.52), (0.82, 0.50), (0.94, 0.46), (1.0, 0.41), (0.97, 0.35), (0.85, 0.31), (0.65, 0.28), (0.42, 0.22), (0.36, 0.02)]
    A = np.linspace(0, 2 * np.pi, 61)
    P, C, U = [], [], []
    for j, (t, k) in enumerate(prof):
        ins = j >= 8
        w = 0 if ins else 1
        q = np.stack([np.cos(A) * 1.3, np.full(61, t * 1.4), np.sin(A) * 1.3], -1)
        q[-1] = q[0]
        rib = w * (0.055 * np.abs(np.sin(A * 10 + 1.2 * ns(q, 1.3))) + 0.03 * ns(q, 3.0))
        rr = h * (k + rib - 0.02)
        lip = 0.035 * h * np.sin(A * 5 + 1) * (t > 0.8)
        P.append(np.stack([np.cos(A) * rr, h * t + lip, np.sin(A) * rr], -1))
        ao = 0.4 + 0.55 * min(t * 1.6, 1) if not ins else [0.75, 0.42, 0.22, 0.08, 0.03][j - 8]
        g2 = np.clip(ao * (0.62 + 6.5 * rib) if not ins else np.full(61, ao), 0, 1)
        C.append(np.stack([g2, np.full(61, 1.0 if j in (6, 7) else 0.0), 0.5 + 0.4 * ns(q, 2.0), np.zeros(61)], -1))
        U.append(np.stack([A / (2 * np.pi) * 6, np.full(61, t * h * 2)], -1))
    s.grid(np.stack(P), np.stack(U), np.stack(C), closed=True, flip=True)
    return s.merged()


def ngon(seed, r=0.45):
    """Bọt biển ngón: nhánh mập sần sùi mọc lộn xộn."""
    g = R(seed)
    ns = Noise(seed)
    F = Field([-r * 1.4, -0.1, -r * 1.4], [r * 1.4, r * 1.9, r * 1.4], r / 38)
    for i in range(6):
        p = np.array([np.cos(i * 2.4) * 0.16 * r, -0.05, np.sin(i * 2.4) * 0.16 * r])
        d = unit([np.cos(i * 2.4) * 0.6, 1, np.sin(i * 2.4) * 0.6])
        w = 0.12 * r
        for k in range(g.integers(4, 7)):
            q = p + d * r * 0.26
            F.capsule(p, q, w, w * g.uniform(0.85, 1.15), 0.05 * r)
            p, w = q, w * 0.95
            d = unit(d + g.normal(0, 0.28, 3) + [0, 0.12, 0])
    F.d += 0.018 * r * ns(F.pts(), 9 / r, 2)
    m = F.build(2600, 0.2 * r, keep=1)
    return finish(m, np.clip(m["v"][:, 1] / (r * 1.6), 0, 1) * 0.4, 0.5 + 0.5 * ns(m["v"], 3 / r))


def mang(seed, r=0.35):
    """Mảng bọt biển / san hô bám dẹt trên đá, ván tàu."""
    g = R(seed)
    ns = Noise(seed)
    F = Field([-r * 1.4, -0.06, -r * 1.4], [r * 1.4, r * 0.7, r * 1.4], r / 26)
    for i in range(13):
        a = i * 2.39996
        q = r * np.sqrt(i / 13) * g.uniform(0.8, 1.1)
        F.ball([np.cos(a) * q, 0.0, np.sin(a) * q], r * g.uniform(0.20, 0.34), 0.09 * r, (1, g.uniform(0.35, 0.75), 1))
    F.d += 0.02 * r * ns(F.pts(), 7 / r, 2)
    m = F.build(700, 0.25 * r)
    return finish(m, np.clip(m["v"][:, 1] / (r * 0.3), 0, 1) * 0.5, 0.5 + 0.5 * ns(m["v"], 3 / r))


# ---------- San hô mềm, hải quỳ ----------

def roi(seed, h=1.1, n=9):
    """Roi biển phân nhánh kiểu giá nến (Eunicea / Plexaura): cành tròn đầu tù, có nốt."""
    g = R(seed)
    s = Soup()

    def stem(p, d, L, r, depth):
        k = max(5, int(L / 0.13))
        pts = [p]
        for i in range(k):
            d = unit(d + [0, 0.16, 0] + g.normal(0, 0.05, 3))
            pts.append(pts[-1] + d * L / k)
        pts = np.array(pts)
        t = pts[:, 1] / h
        s.tube(pts, np.linspace(r, r * 0.82, len(pts)), 6, (0.45 + 0.5 * min(t[0] * 2, 1), 0, 0.4, max(t[0], 0) ** 1.5), (1, 0.6, 0.6, min(t[-1], 1.2) ** 1.5 / 1.0), 3.0)
        return pts
    base = []
    for i in range(n):
        a = i * 2.39996
        d = unit([np.cos(a) * 0.9, g.uniform(0.35, 0.9), np.sin(a) * 0.55])
        L = h * g.uniform(0.75, 1.08)
        p = stem(np.array([np.cos(a) * 0.02, -0.05, np.sin(a) * 0.02]), d, L, 0.017 * h / 1.1, 0)
        for j in range(g.integers(1, 4)):
            q = p[g.integers(1, max(2, len(p) // 2))]
            b = unit(np.cross([0, 1, 0], d) * g.choice([-1, 1]) + d * 0.3 + [0, 0.35, 0])
            stem(q, b, (h - q[1]) * g.uniform(0.55, 0.9), 0.0145 * h / 1.1, 1)
    s.tube([[0, -0.08, 0], [0, 0.03, 0]], [0.06, 0.045], 8, (0.35, 0, 0.4, 0), None, 2, cap=True)
    return s.merged()


def hai_quy(seed, r=0.30, n=84):
    """Hải quỳ: thân lùn, vòng xúc tu dày uốn ra ngoài, miệng ở giữa."""
    g = R(seed)
    s = Soup()
    A = np.linspace(0, 2 * np.pi, 19)
    prof = [(-0.04, 0.62), (0.04, 0.60), (0.14, 0.52), (0.24, 0.60), (0.30, 0.74), (0.31, 0.60), (0.27, 0.30), (0.25, 0.10), (0.21, 0.01)]
    P = np.stack([np.stack([np.cos(A) * r * k * (1 + 0.04 * np.sin(A * 6)), np.full(19, t * r * 1.7), np.sin(A) * r * k * (1 + 0.04 * np.sin(A * 6))], -1) for t, k in prof])
    C = np.stack([np.tile([[0.4, 0.55, 0.6, 0.6, 0.8, 0.7, 0.6, 0.4, 0.15][j], 0, 0.75, 0.0], (19, 1)) for j in range(len(prof))])
    s.grid(P, np.stack([np.stack([A, np.full(19, j * 0.3)], -1) for j in range(len(prof))]), C, closed=True, flip=True)
    for i in range(n):
        t = np.sqrt((i + 0.5) / n)
        a = i * 2.39996
        d = np.array([np.cos(a), 0, np.sin(a)])
        p = d * r * (0.16 + 0.56 * t) + [0, r * 0.50, 0]
        L = r * g.uniform(0.95, 1.35) * (0.8 + 0.35 * t)
        e = unit(d * (0.25 + 1.3 * t ** 2) + [0, 1.25 - 0.65 * t, 0] + g.normal(0, 0.16, 3))
        pts = [p]
        k = 5
        for j in range(k):
            e = unit(e + d * 0.10 * t - np.array([0, 0.15 * j * t / k, 0]) + g.normal(0, 0.10, 3))
            pts.append(pts[-1] + e * L / k)
        ra = r * 0.040
        s.tube(pts, np.linspace(ra, ra * 0.62, k + 1), 5, (0.45, 0, 0.4, 0.1), (1, 1, 0.5, 1.0), 1.0)
    return s.merged()


# ---------- Tảo, cỏ biển ----------

def ribbon(s, pts, side, w, c, uvl=1.0, ruff=0.0, g=None, two=True):
    """Dải lá theo đường điểm: side = hướng bề ngang tại từng điểm; ruff = biên độ gợn mép. Hai tấm quay lưng (đổ sáng hai mặt trong shader)."""
    pts = np.asarray(pts, float)
    n = len(pts)
    w = np.asarray(w, float)[:, None]
    T = np.gradient(pts, axis=0)
    N = np.cross(side, T)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    ph = 0 if g is None else g.uniform(0, 6)
    i = np.arange(n)[:, None]
    L = pts - side * w + N * ruff * np.sin(i * 1.9 + ph) * (w > 1e-4)
    M = pts - N * (0.18 * w)
    Rr = pts + side * w + N * ruff * np.sin(i * 2.3 + ph + 2.0) * (w > 1e-4)
    P = np.stack([L, M, Rr], 1)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]) * uvl
    uv = np.stack([np.broadcast_to(np.array([0, 0.5, 1.0]), (n, 3)), np.broadcast_to(run[:, None], (n, 3))], -1)
    s.grid(P, uv, np.broadcast_to(np.asarray(c, float)[:, None, :], (n, 3, 4)))


def tao_be(seed, part):
    """Tảo bẹ khổng lồ, một đốt cao 4 m (ghép chồng lên nhau): "goc" có rễ bám, "than" lá quanh thân, "ngon" xoè tán.
    A = 0..1 trong đốt không dùng: shader tính đung đưa theo độ cao thật (đốt thứ mấy nằm ở kênh màu của MultiMesh)."""
    g = R(seed)
    s = Soup()
    H = 4.0
    stipes = 3
    for q in range(stipes):
        a0 = q * 2.1
        off = np.array([np.cos(a0), 0, np.sin(a0)]) * 0.09
        ys = np.linspace(0 if part != "goc" else -0.05, H, 13)
        # Đường thân lặp đúng chu kỳ 4 m để các đốt nối liền nhau.
        path = lambda y: np.stack([off[0] + 0.10 * np.sin(y * 2 * np.pi / H + a0), y, off[2] + 0.10 * np.sin(y * 4 * np.pi / H + a0 * 1.7) * 0.6], -1)
        s.tube(path(ys), 0.013, 5, (0.8, 0, 0.35, 0), None, 2.0, cap=False)
        nb = 17 if part != "goc" else 11
        for i in range(nb):
            t = (i + g.uniform(0, 0.6)) / nb
            y = H * t if part != "goc" else H * (0.22 + 0.78 * t)
            o = path(np.array([y]))[0]
            a = i * 2.39996 + q
            d = np.array([np.cos(a), 0, np.sin(a)])
            up = 0.75 if part != "ngon" else 0.55
            ln = g.uniform(0.55, 0.85) * (1.0 if part != "ngon" else 1.35)
            # phao khí ở cuống lá
            b0 = o + d * 0.03 + [0, 0.02, 0]
            b1 = o + d * 0.10 + [0, 0.10, 0]
            s.tube([o, b0, (b0 + b1) / 2, b1], [0.004, 0.014, 0.022, 0.012], 5, (0.9, 0.3, 0.8, 0), None, 1, cap=False)
            k = 7
            pts = [b1]
            e = unit(d * 0.8 + [0, up, 0])
            for j in range(k):
                e = unit(e + d * 0.10 - np.array([0, 0.17 * j / k * (1.6 if part == "ngon" else 1.0), 0]))
                pts.append(pts[-1] + e * ln / k)
            t2 = np.linspace(0, 1, k + 1)
            w = 0.078 * np.sin(np.pi * np.clip(0.06 + t2 * 0.94, 0, 1)) ** 0.7 * g.uniform(0.85, 1.2)
            side = np.tile(np.array([-d[2], 0, d[0]]), (k + 1, 1))
            c = np.stack([0.65 + 0.35 * t2, t2 * 0.5, np.full(k + 1, g.uniform(0.2, 0.8)), t2], -1)
            ribbon(s, pts, side, w, c, 1.6, 0.022, g)
    if part == "goc":
        for i in range(26):
            a = i * 2.39996
            d = np.array([np.cos(a), 0, np.sin(a)])
            L = g.uniform(0.16, 0.34)
            s.tube([[d[0] * 0.05, 0.20, d[2] * 0.05], d * L * 0.6 + [0, 0.10, 0], d * L + [0, -0.05, 0]], [0.016, 0.012, 0.007], 4, (0.5, 0, 0.2, 0), None, 2, cap=False)
    return s.merged()


def co_bien(seed, h=0.7, n=26, w0=0.0055, spread=0.36):
    """Khóm cỏ biển (Posidonia / Thalassia): lá dải mảnh dài, cong theo dòng."""
    g = R(seed)
    s = Soup()
    for i in range(n):
        a = i * 2.39996
        b = np.array([np.cos(a), 0, np.sin(a)]) * np.sqrt((i + 0.3) / n) * spread
        f = g.uniform(0, 2 * np.pi)
        side = np.array([np.cos(f), 0, np.sin(f)])
        bend = np.array([-side[2], 0, side[0]]) * g.uniform(0.15, 0.75)
        L = h * g.uniform(0.55, 1.05)
        t = np.linspace(0, 1, 5)
        pts = b + np.outer(t, [0, 1, 0]) * L * (1 - 0.18 * np.linalg.norm(bend) * t)[:, None] + np.outer(t ** 2, bend) * L * 0.75 - [0, 0.03, 0]
        w = w0 * g.uniform(0.8, 1.35) * np.array([0.8, 1, 1, 0.92, 0.35]) * 1.6
        c = np.stack([0.32 + 0.68 * t ** 0.7, np.clip(t * 1.5 - 0.75, 0, 1), np.full(5, g.uniform(0, 1)), t ** 1.6], -1)
        ribbon(s, pts, np.tile(side, (5, 1)), w, c, 3.0, 0.0)
    m = s.merged()
    # Pháp tuyến nghiêng lên trên: thảm cỏ bắt sáng như một mặt mềm, không lấp loá từng lá.
    m["n"] = m["n"] * 0.45 * np.sign(m["n"][:, 1:2] + 1e-6) + [0, 0.8, 0]
    m["n"] /= np.linalg.norm(m["n"], axis=1, keepdims=True)
    return m


def tham_co(seed, h=0.62, n=24, w0=0.011, spread=0.80):
    """Mảnh thảm cỏ biển rẻ tiền: lá dẹt hai cột đỉnh, trải rộng, dùng rải kín cả đồng cỏ."""
    g = R(seed)
    s = Soup()
    t = np.linspace(0, 1, 4)
    for i in range(n):
        a = i * 2.39996 + g.uniform(-0.4, 0.4)
        b = np.array([np.cos(a), 0, np.sin(a)]) * np.sqrt((i + 0.5) / n) * spread
        f = g.uniform(0, 2 * np.pi)
        side = np.array([np.cos(f), 0, np.sin(f)])
        bend = np.array([-side[2], 0, side[0]]) * g.uniform(0.2, 0.9)
        L = h * g.uniform(0.6, 1.1)
        pts = b + np.outer(t, [0, 1, 0]) * L * (1 - 0.18 * np.linalg.norm(bend) * t)[:, None] + np.outer(t ** 2, bend) * L * 0.7 - [0, 0.03, 0]
        w = (w0 * g.uniform(0.8, 1.3) * np.array([0.9, 1.0, 0.85, 0.15]))[:, None]
        c = np.stack([0.32 + 0.68 * t ** 0.7, np.clip(t * 1.5 - 0.75, 0, 1), np.full(4, g.uniform(0, 1)), t ** 1.6], -1)
        run = t * L * 3.0
        s.grid(np.stack([pts - side * w, pts + side * w], 1), np.stack([np.broadcast_to([0.0, 1.0], (4, 2)), np.broadcast_to(run[:, None], (4, 2))], -1), np.broadcast_to(c[:, None, :], (4, 2, 4)))
    m = s.merged()
    m["n"] = m["n"] * 0.45 * np.sign(m["n"][:, 1:2] + 1e-6) + [0, 0.8, 0]
    m["n"] /= np.linalg.norm(m["n"], axis=1, keepdims=True)
    return m


def tam(seed, cell, n=5, h=0.55, w=0.42, lean=0.5, twist=0.5, rows=6):
    """Bụi lá tấm: n tấm cong mang ảnh lá trong suốt (ô cell của la_c.webp 2 x 2) mọc toả từ một gốc."""
    g = R(seed)
    s = Soup()
    cx, cy = (cell % 2) * 0.5, (cell // 2) * 0.5
    for i in range(n):
        a = i * 2.39996 + g.uniform(-0.2, 0.2)
        d = np.array([np.cos(a), 0, np.sin(a)])
        side = np.array([-d[2], 0, d[0]])
        t = np.linspace(0, 1, rows)[:, None]
        u = np.linspace(-1, 1, 5)[None, :]
        k = g.uniform(0.75, 1.1)
        up = h * k * (t - 0.22 * lean * t ** 2)
        out = lean * h * k * t ** 1.6 + 0.03
        wd = w * k * u * np.ones_like(t)
        cup = 0.10 * w * (u ** 2) * np.sin(t * np.pi)
        tw = twist * (g.random() - 0.5) * t
        P = np.stack([d[0] * (out + cup + wd * tw) + side[0] * wd, np.broadcast_to(up, wd.shape) - 0.02, d[2] * (out + cup + wd * tw) + side[2] * wd], -1)
        uv = np.stack([cx + 0.008 + 0.484 * np.broadcast_to((u + 1) / 2, wd.shape), cy + 0.008 + 0.484 * np.broadcast_to(1 - t, wd.shape)], -1)
        c = np.stack([np.broadcast_to(0.45 + 0.55 * t, wd.shape), np.broadcast_to(t, wd.shape) * 0.5, np.full(wd.shape, g.uniform(0.2, 0.8)), np.broadcast_to(t ** 1.5, wd.shape)], -1)
        s.grid(P, uv, c)
    return s.merged()


def quat(seed, cell, h=0.9, curve=0.10):
    """Quạt biển: một tấm cong lượn mang ảnh mạng gân (ô cell của la_c.webp), thêm vài gân nổi ở gốc."""
    g = R(seed)
    s = Soup()
    cx, cy = (cell % 2) * 0.5, (cell // 2) * 0.5
    U, V = 9, 9
    t = np.linspace(0, 1, U)[:, None]
    u = np.linspace(-1, 1, V)[None, :]
    x = u * h * 0.5 * np.ones_like(t)
    z = curve * h * (np.sin(u * 2.4 + 0.6) * 0.8 + u ** 2 * 0.9) * (0.25 + t) + 0.05 * h * np.sin(t * 5 + u * 2)
    P = np.stack([x, np.broadcast_to(t * h, x.shape) - 0.03, z], -1)
    uv = np.stack([cx + 0.006 + 0.488 * np.broadcast_to((u + 1) / 2, x.shape), cy + 0.006 + 0.488 * np.broadcast_to(1 - t, x.shape)], -1)
    c = np.stack([np.broadcast_to(0.6 + 0.4 * t, x.shape), np.broadcast_to(t, x.shape) * 0.3, np.full(x.shape, 0.5), np.broadcast_to(t ** 1.6, x.shape)], -1)
    s.grid(P, uv, c)
    return s.merged()


# ---------- Vật nhỏ trên đáy ----------

def sao_bien(seed, r=0.16, slim=0.24):
    """Sao biển năm cánh, sống lưng nổi, cánh cong tự nhiên."""
    g = R(seed)
    F = Field([-r * 1.2, -0.03, -r * 1.2], [r * 1.2, r * 0.45, r * 1.2], r / 34)
    F.ball([0, 0.012, 0], r * slim * 1.25, 0.0, (1, 0.62, 1))
    for i in range(5):
        a = 2 * np.pi * i / 5 + g.uniform(-0.08, 0.08)
        p = np.array([0, 0.014, 0])
        k = 6
        turn = g.uniform(-0.10, 0.10)
        for j in range(k):
            a += turn
            q = p + np.array([np.cos(a), 0, np.sin(a)]) * r / k
            q[1] = 0.014 * (1 - (j + 1) / k * 0.6)
            w0, w1 = [r * slim * (1 - 0.78 * (x / k) ** 1.1) for x in (j, j + 1)]
            F.capsule(p, q, w0, w1, 0.012 * r / 0.16, (np.array([0.0, 1, 0]), 1.5))
            p = q
    m = F.build(900, 0.05)
    v = m["v"]
    return finish(m, np.clip(v[:, 1] / 0.03, 0, 1), np.clip(np.hypot(v[:, 0], v[:, 2]) / r, 0, 1))


def nhim(seed, r=0.075, n=150, L=1.6, w=0.03):
    """Nhím biển: cầu dẹt mang gai nhọn."""
    g = R(seed)
    s = Soup()
    A = np.linspace(0, 2 * np.pi, 13)
    T = np.linspace(-0.9, np.pi / 2, 7)
    P = np.stack([np.stack([np.cos(A) * np.cos(t) * r, np.full(13, r * 0.72 * (np.sin(t) + 0.75)), np.sin(A) * np.cos(t) * r], -1) for t in T])
    s.grid(P, np.stack([np.stack([A, np.full(13, t)], -1) for t in T]), np.tile([0.35, 0, 0.3, 0.0], (7, 13, 1)), closed=True, flip=True)
    for i in range(n):
        y = 1 - 1.35 * (i + 0.5) / n
        q = np.sqrt(max(1 - y * y, 0))
        a = i * 2.39996
        d = np.array([np.cos(a) * q, y, np.sin(a) * q])
        b = d * r * [1, 0.72, 1] * 0.95 + [0, r * 0.54, 0]
        e = b + unit(d + g.normal(0, 0.13, 3)) * r * L * g.uniform(0.7, 1.15)
        s.tube([b, e], [r * w, r * w * 0.12], 3, (0.45, 0, 0.5, 0), (1, 1, 0.5, 0.0), 1, cap=False)
    return s.merged()


def ha(seed, r=0.16, n=34):
    """Cụm hà bám: chóp cụt miệng hở, to nhỏ chen nhau."""
    g = R(seed)
    s = Soup()
    for i in range(n):
        a = i * 2.39996
        p = np.array([np.cos(a), 0, np.sin(a)]) * np.sqrt(i / n) * r * g.uniform(0.9, 1.1)
        k = r * g.uniform(0.09, 0.19)
        A = np.linspace(0, 2 * np.pi, 8)
        tilt = g.normal(0, 0.12, 2)
        rows = []
        for y, q in ((-0.2, 1.0), (0.5, 0.78), (1.0, 0.46), (0.9, 0.34), (0.45, 0.10)):
            rr = k * q * (1 + 0.10 * np.sin(A * 6 + i))
            rows.append(np.stack([p[0] + np.cos(A) * rr + tilt[0] * y * k, np.full(8, y * k * 1.05), p[2] + np.sin(A) * rr + tilt[1] * y * k], -1))
        c = np.stack([np.tile([[0.4, 0.8, 1.0, 0.5, 0.08][j], [0, 0.3, 1, 0.4, 0][j], g.uniform(0.2, 0.8), 0], (8, 1)) for j in range(5)])
        s.grid(np.stack(rows), np.stack([np.stack([A, np.full(8, j * 0.2)], -1) for j in range(5)]), c, closed=True, flip=True)
    return s.merged()


MAKE = {
    "nao_a": lambda: nao(3), "nao_b": lambda: nao(9, 0.5, 0.95, 0.16), "sao_a": lambda: sao(5), "sao_b": lambda: sao(14, 0.6),
    "sung_nai_a": lambda: sung_nai(2), "sung_nai_b": lambda: sung_nai(8), "sung_huou_a": lambda: sung_huou(4, 0.6, 1.2), "sung_huou_b": lambda: sung_huou(12, 0.6, 1.35),
    "la_a": lambda: la(6), "ban_a": lambda: ban(7), "ong_a": lambda: ong(3), "ong_b": lambda: ong(9, 0.55, 9), "thung_a": lambda: thung(4),
    "ngon_a": lambda: ngon(5), "ngon_b": lambda: ngon(17), "mang_a": lambda: mang(3), "mang_b": lambda: mang(8),
    "roi_a": lambda: roi(4), "roi_b": lambda: roi(15, 1.1, 6), "hai_quy_a": lambda: hai_quy(6),
    "tao_be_goc": lambda: tao_be(3, "goc"), "tao_be_than": lambda: tao_be(4, "than"), "tao_be_ngon": lambda: tao_be(5, "ngon"),
    "co_bien_a": lambda: co_bien(3), "co_bien_b": lambda: co_bien(9, 0.45, 20, 0.0040, 0.30),
    "co_bien_c": lambda: tham_co(21),
    "quat_a": lambda: quat(3, 0), "quat_b": lambda: quat(5, 1, 0.9, 0.14), "tao_nau_a": lambda: tam(4, 2, 6, 0.50, 0.24, 0.75), "tao_do_a": lambda: tam(8, 3, 6, 0.30, 0.17, 0.8, 0.8, 4),
    "sao_bien_a": lambda: sao_bien(3), "sao_bien_b": lambda: sao_bien(7, 0.16, 0.15), "nhim_a": lambda: nhim(4), "nhim_b": lambda: nhim(6, 0.085, 130, 0.62, 0.055), "ha_a": lambda: ha(5),
}

if __name__ == "__main__":
    for k in sys.argv[1:] or MAKE:
        save(k, MAKE[k]())
