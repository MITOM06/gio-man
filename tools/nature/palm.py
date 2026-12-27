"""Dừa / cọ dựng bằng công thức, vật liệu lấy từ ảnh quét: vỏ palm_tree_bark, phiến lá chét cắt từ ảnh cỏ grass_medium_02.
Tàu lá là sống cong + từng lá chét rủ xuống, chỗ rách chỗ gãy; tàu già úa rũ sát thân. Ra cùng dạng với tree.py (dùng chung shader, mức chi tiết).
Chạy: python -I tools/nature/palm.py"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
from tree import AZ, ELEV, CELL, BIN, UNIT, dens, sky

VAR = {      # cao thân, cong, số tàu, dài tàu, bán kính thân
    "dua_a": dict(seed=3, h=1.08, bend=(0.20, 0.05), n=25, L=0.60, r=0.026),
    "dua_b": dict(seed=11, h=0.98, bend=(-0.34, 0.16), n=23, L=0.64, r=0.027),
    "dua_c": dict(seed=29, h=0.86, bend=(0.05, -0.10), n=27, L=0.62, r=0.030),
}
AT = 1024           # tập ảnh: cột trái 256 = 4 phiến lá chét, phần còn lại = 3 tàu lá nằm ngang (mức xa)


def blades():
    """Bốn phiến lá chét từ ảnh cỏ: cắt dải dọc, uốn thẳng theo mặt nạ, tô kín bề ngang."""
    d = os.path.join(RAW, "grass_medium_02")
    c = srgb_to_lin(load_img(os.path.join(d, "textures", "grass_medium_02_diff_2k.jpg")))
    a = load_img(os.path.join(d, "alpha_all.png"), "L")
    if a.shape[0] != c.shape[0]:
        a = load_img(os.path.join(d, "alpha_all.png"), "L", c.shape[0])
    out = np.zeros((AT, 256, 3), np.float32)
    S = c.shape[0]
    # hai phiến dài, rộng trong ảnh gốc (x0, x1 theo tỉ lệ; phần giữa thẳng)
    src = [(0.025, 0.105, 0.30, 0.90), (0.155, 0.215, 0.22, 0.62), (0.665, 0.725, 0.25, 0.85), (0.905, 0.985, 0.30, 0.90)]
    for k, (x0, x1, y0, y1) in enumerate(src):
        for y in range(AT):
            sy = int((y0 + (y1 - y0) * y / AT) * S)
            row = a[sy, int(x0 * S):int(x1 * S)]
            on = np.where(row > 0.5)[0]
            if len(on) < 4:
                out[y, k * 64:(k + 1) * 64] = out[y - 1, k * 64:(k + 1) * 64]
                continue
            xs = np.linspace(on[0] + 1.5, on[-1] - 1.5, 64) + int(x0 * S)
            xi = xs.astype(int)
            f = (xs - xi)[:, None]
            out[y, k * 64:(k + 1) * 64] = c[sy, xi] * (1 - f) + c[sy, np.minimum(xi + 1, S - 1)] * f
    # Về sắc lá dừa: xanh ô liu bóng, gân dọc giữ nguyên
    m = out.mean((0, 1))
    out = out / m
    tone = np.array([[0.060, 0.090, 0.022], [0.052, 0.082, 0.020], [0.085, 0.100, 0.028], [0.20, 0.145, 0.070]], np.float32)     # tươi, tươi, ngả vàng, khô
    for k in range(4):
        w = np.clip(out[:, k * 64:(k + 1) * 64], 0.35, 1.9)
        w = w ** 1.15
        out[:, k * 64:(k + 1) * 64] = w * tone[k]
    return out


class Buf:
    def __init__(s):
        s.v, s.n, s.uv, s.c, s.t, s.f, s.k = [], [], [], [], [], [], 0

    def add(s, v, n, uv, c, t, f):
        s.v.append(v); s.n.append(n); s.uv.append(uv); s.c.append(c); s.t.append(t); s.f.append(np.asarray(f, np.uint32) + s.k)
        s.k += len(v)

    def done(s, name):
        cat = lambda a: np.concatenate(a).astype(np.float32)
        return dict(name=name, v=cat(s.v), n=cat(s.n), uv=cat(s.uv), c=cat(s.c), t=np.concatenate([cat(s.t), np.ones((s.k, 1), np.float32)], 1), f=np.concatenate(s.f))


def norm(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def frond_curve(top, az, th0, L, droop, N=24, wob=0.0):
    """Sống lá: đi từ đọt theo góc th0 (0 = thẳng lên) rồi trĩu dần."""
    d = np.array([np.sin(az), 0, np.cos(az)])
    side = np.array([d[2], 0, -d[0]])
    p, th = top.copy(), th0
    pts, tan = [p.copy()], []
    for i in range(N):
        t = (i + 0.5) / N
        th = th0 + droop * t ** 1.35
        dr = d * np.sin(th) + np.array([0, np.cos(th), 0]) + side * wob * t
        dr /= np.linalg.norm(dr)
        tan.append(dr)
        p = p + dr * L / N
        pts.append(p.copy())
    tan.append(tan[-1])
    return np.array(pts), np.array(tan), side


def palm(name, cf, tex, hi):
    """Trả (gỗ, lá) lưới; hi: bản dày để nướng ảnh xa và ảnh tàu lá."""
    rng = np.random.default_rng(cf["seed"])
    W, L = Buf(), Buf()
    h = cf["h"]
    bx, bz = cf["bend"]
    ctr = lambda t: np.array([bx * t ** 1.7, h * t, bz * t ** 1.7])
    # ---- Thân ----
    seg, sides = (40, 14) if hi else (12, 9)
    ts = np.linspace(-0.06, 1.0, seg + 1)
    V, N_, U, C, T = [], [], [], [], []
    for t in ts:
        tt = max(t, 0.0)
        c = ctr(tt) + (np.array([0, h * t, 0]) if t < 0 else 0)
        tg = norm(ctr(min(tt + 0.01, 1.0)) - ctr(max(tt - 0.01, 0.0)))
        u = norm(np.cross(tg, [0, 0, 1.0])); w = np.cross(u, tg)
        r = cf["r"] * (1.0 + 0.95 * np.exp(-tt * 16) - 0.32 * tt) * (1.0 + 0.10 * np.exp(-((tt - 1.0) / 0.04) ** 2))
        for i in range(sides + 1):
            a = 2 * np.pi * i / sides
            o = u * np.cos(a) + w * np.sin(a)
            V.append(c + o * r); N_.append(o); U.append((i / sides * 1.0, tt * h * 4.6)); T.append(-u * np.sin(a) + w * np.cos(a))
            C.append((0.55 + 0.45 * min(1.0, (1.0 - tt) * 5.0), tt * 0.35, 0.0, 0.5))
    f = []
    for j in range(seg):
        for i in range(sides):
            a = j * (sides + 1) + i
            f += [(a, a + 1, a + sides + 2), (a, a + sides + 2, a + sides + 1)]
    f = np.array(f)[:, [0, 2, 1]]
    W.add(np.array(V), np.array(N_), np.array(U), np.array(C), np.array(T), f)
    top = ctr(1.0)
    # ---- Bẹ lá khô quấn đọt ----
    for i in range(10 if hi else 7):
        a = 2.4 * i
        d = np.array([np.sin(a), 0, np.cos(a)]); s = np.array([d[2], 0, -d[0]])
        b = top + d * cf["r"] * 0.55 + np.array([0, -0.045 + 0.004 * i, 0])
        tip = b + d * 0.035 + np.array([0, 0.075, 0])
        w = 0.020
        v = np.array([b - s * w, b + s * w, tip + s * w * 0.3, tip - s * w * 0.3])
        W.add(v, np.tile(norm(d + [0, 0.2, 0]), (4, 1)), np.array([[0, 0], [0.5, 0], [0.4, 0.5], [0.1, 0.5]]), np.tile([0.5, 0.35, 0, 0.5], (4, 1)), np.tile(s, (4, 1)), [(0, 1, 2), (0, 2, 3)])
    # ---- Quả ----
    for i in range(7):
        a = rng.uniform(0, 6.28); e = 0.030 + 0.012 * rng.random()
        c = top + np.array([np.sin(a) * e, -0.040 - 0.030 * rng.random(), np.cos(a) * e])
        rs, rr = (10, 6) if hi else (6, 4)
        v, n = [], []
        for j in range(rr + 1):
            for k in range(rs):
                p = np.array([np.sin(np.pi * j / rr) * np.cos(2 * np.pi * k / rs), np.cos(np.pi * j / rr) * 1.15, np.sin(np.pi * j / rr) * np.sin(2 * np.pi * k / rs)])
                v.append(c + p * 0.0165); n.append(norm(p))
        f = []
        for j in range(rr):
            for k in range(rs):
                a0, b0 = j * rs + k, j * rs + (k + 1) % rs
                f += [(a0, b0, b0 + rs), (a0, b0 + rs, a0 + rs)]
        W.add(np.array(v), np.array(n), np.tile([0.3, 0.1], (len(v), 1)), np.tile([0.55, 0.4, 0, 0.9], (len(v), 1)), np.tile([1.0, 0, 0], (len(v), 1)), f)
    # ---- Tàu lá ----
    info = []
    n = cf["n"]
    for i in range(n):
        q = i / (n - 1)                       # 0 = non, dựng đứng; 1 = già, rũ
        az = i * 2.39996 + rng.uniform(-0.2, 0.2)
        th0 = 0.10 + 1.55 * q ** 0.9 + rng.uniform(-0.08, 0.08)
        droop = (0.85 + 0.5 * rng.random()) * (1.0 - 0.45 * q) + 0.10
        dead = i >= n - 3
        if dead:
            th0, droop = 2.05 + rng.uniform(-0.1, 0.25), 0.55
        ln = cf["L"] * (0.62 + 0.38 * min(1.0, q * 4 + 0.15)) * rng.uniform(0.9, 1.06) * (0.8 if dead else 1.0)
        info.append((az, th0, ln, droop, rng.uniform(-0.12, 0.12), dead, int(rng.integers(1 << 30)), q))
    nl = 58 if hi else 30
    crown = top + np.array([0, 0.02, 0])
    for (az, th0, ln, droop, wob, dead, sd, q) in info:
        P, Tn, side0 = frond_curve(top + np.array([np.sin(az), 0, np.cos(az)]) * cf["r"] * 0.4, az, th0, ln, droop, wob=wob)
        r2 = np.random.default_rng(sd)
        at = lambda t: (np.array([np.interp(t * 24, np.arange(25), P[:, k]) for k in range(3)]), norm(np.array([np.interp(t * 24, np.arange(25), Tn[:, k]) for k in range(3)])))
        # sống lá
        sg = 10 if hi else 6
        v, nn, uu, cc, tt = [], [], [], [], []
        for j in range(sg + 1):
            t = j / sg
            p, tg = at(t)
            s = norm(np.cross(tg, np.cross(side0, tg)) * 0 + side0 - tg * np.dot(side0, tg))
            up = norm(np.cross(s, tg)); up = up if up[1] >= 0 else -up
            w = 0.0085 * (1 - t * 0.86) + (0.012 * np.exp(-t * 14))
            for o in (-1, 0, 1):
                v.append(p + s * w * o + up * (0.4 * w if o == 0 else 0)); nn.append(norm(up + s * o * 0.8)); uu.append((0.125 + 0.05 + o * 0.03 if not dead else 0.21 + o * 0.02, 0.3 + 0.4 * t)); tt.append(s)
                cc.append((0.75 + 0.25 * t, 0.3 + 0.7 * t, 0.0, 0.45))
        f = []
        for j in range(sg):
            for o in range(2):
                a = j * 3 + o
                f += [(a, a + 3, a + 4), (a, a + 4, a + 1)]
        L.add(np.array(v), np.array(nn), np.array(uu), np.array(cc), np.array(tt), f)
        # lá chét
        for sgn in (-1.0, 1.0):
            broke = r2.uniform(0.25, 0.8, 2)
            for j in range(nl):
                t = 0.13 + 0.87 * (j + 0.5) / nl
                if r2.random() < (0.10 if not dead else 0.35):
                    continue
                p, tg = at(t)
                s = norm(side0 - tg * np.dot(side0, tg)) * sgn
                up = np.cross(s, tg) * sgn; up = up if up[1] >= 0 else -up
                l = ln * 0.40 * np.sin(np.pi * min(1.0, 0.16 + t * 0.80)) ** 0.75 * r2.uniform(0.86, 1.1)
                fwd = 0.35 + 0.75 * t                                  # càng ra ngọn lá chét càng chụm về trước
                d0 = norm(s + tg * fwd + up * (0.28 - 0.2 * q) + r2.normal(0, 0.06, 3))
                hang = (0.85 + 0.75 * q) * r2.uniform(0.7, 1.35) + (1.4 if dead else 0)
                if abs(t - broke[0]) < 0.03:
                    hang += 1.3                                        # vài lá chét gãy gập
                ns = 4 if hi else 2
                c = p + d0 * 0
                wd = 0.0125 * (1.0 if hi else 1.55) * (1 - 0.35 * t) * r2.uniform(0.85, 1.15)
                col = 3 if dead else int(r2.choice([0, 1, 2], p=[0.45, 0.42, 0.13]) if q < 0.8 else r2.choice([0, 2, 3], p=[0.4, 0.45, 0.15]))
                v, nn, uu, cc, tt, f = [], [], [], [], [], []
                dd = d0
                for m in range(ns + 1):
                    e = m / ns
                    w = wd * (0.55 + 0.9 * e if e < 0.35 else 0.865 * (1 - (e - 0.35) / 0.65) ** 0.8 + 0.02)
                    ws = norm(np.cross(dd, up))
                    nrm = norm(np.cross(ws, dd)); nrm = nrm if np.dot(nrm, up) >= 0 else -nrm
                    for o in (-1, 1):
                        v.append(c + ws * w * o * 0.5)
                        nn.append(norm(nrm * 0.75 + np.array([0, 0.30, 0]) + norm(c - crown) * 0.25))
                        uu.append((0.0625 * col + 0.004 + 0.0545 * (o * 0.5 + 0.5), 0.02 + 0.96 * (1 - e))); tt.append(ws)
                        cc.append((min(1.0, 0.62 + 0.38 * t), 0.35 + 0.65 * max(t, e * 0.8), 0.0, r2.random()))
                    c = c + dd * l / ns
                    dd = norm(dd + np.array([0, -1.0, 0]) * hang / ns * 0.8)
                for m in range(ns):
                    a = m * 2
                    f += [(a, a + 1, a + 3), (a, a + 3, a + 2)]
                L.add(np.array(v), np.array(nn), np.array(uu), np.array(cc), np.array(tt), f)
    return W.done("wood"), L.done("leaf"), info, top, crown


def main():
    d = os.path.join(OUT, "trees")
    atlas = np.zeros((AT, AT, 3), np.float32)
    mask = np.zeros((AT, AT, 1), np.float32)
    nor = np.zeros((AT, AT, 3), np.float32); nor[..., 2] = 1
    bl = blades()
    atlas[:, :256], mask[:, :256] = bl, 1
    btex = np.full((AT, AT, 4), 255, np.uint8)
    btex[..., :3] = (lin_to_srgb(atlas) * 255).astype(np.uint8)
    btex = np.ascontiguousarray(btex)
    # ---- Ba ảnh tàu lá (tươi, ngả vàng, khô) nhìn từ trên, sống lá nằm dọc trục x ----
    for k in range(3):
        cf = dict(seed=50 + k, h=0.5, bend=(0, 0), n=1, L=0.6, r=0.02)
        rng = np.random.default_rng(90 + k)
        cw, ch = 768, 340
        cv = Canvas(cw, ch, 3)
        nl = 62
        P = []
        for sgn in (-1, 1):
            for j in range(nl):
                t = 0.10 + 0.90 * (j + 0.5) / nl
                if rng.random() < (0.06, 0.10, 0.25)[k]:
                    continue
                l = 158 * np.sin(np.pi * min(1.0, 0.18 + t * 0.78)) ** 0.7 * rng.uniform(0.85, 1.08)
                a = np.arctan2(1.0, 0.45 + 0.9 * t + rng.normal(0, 0.07)) * sgn
                x, y = 6 + t * 640, ch / 2.0
                w = 9.5 * (1 - 0.35 * t)
                col = (int(rng.integers(0, 2)), int(rng.integers(0, 3)), 3)[k]
                pts = []
                for m in range(7):
                    e = m / 6
                    ww = w * (0.6 + 1.2 * e if e < 0.33 else (1 - (e - 0.33) / 0.67) ** 0.8)
                    pts.append((x, y, ww, e, a))
                    x += np.cos(a) * l / 6; y -= np.sin(a) * l / 6
                    a *= 0.965
                z = rng.random()
                for m in range(6):
                    (x0, y0, w0, e0, a0), (x1, y1, w1, e1, a1) = pts[m], pts[m + 1]
                    px, py = np.sin(a0), np.cos(a0)
                    q = [(x0 - px * w0 / 2, y0 - py * w0 / 2, z), (x0 + px * w0 / 2, y0 + py * w0 / 2, z), (x1 + px * w1 / 2, y1 + py * w1 / 2, z), (x1 - px * w1 / 2, y1 - py * w1 / 2, z)]
                    u = [(0.0625 * col + 0.004, 0.98 - 0.96 * e0), (0.0625 * col + 0.058, 0.98 - 0.96 * e0), (0.0625 * col + 0.058, 0.98 - 0.96 * e1), (0.0625 * col + 0.004, 0.98 - 0.96 * e1)]
                    P += [([q[0], q[1], q[2]], [u[0], u[1], u[2]]), ([q[0], q[2], q[3]], [u[0], u[2], u[3]])]
        ys = ch / 2.0
        P += [([(0, ys - 7, 2), (0, ys + 7, 2), (650, ys + 1, 2)], [(0.13, 0.3), (0.18, 0.3), (0.16, 0.7)]), ([(0, ys - 7, 2), (650, ys + 1, 2), (650, ys - 1, 2)], [(0.13, 0.3), (0.16, 0.7), (0.15, 0.7)])]
        tp = np.array([p[0] for p in P], np.float32); tu = np.array([p[1] for p in P], np.float32)
        cv.draw(tp, np.tile(np.array([0, 0, 1], np.float32), (len(tp), 3, 1)), tu, btex, k=np.repeat(0.75 + 0.3 * (tp[..., 2].clip(0, 1)), 1, 1), cut=0.0)
        c, m, _ = cv.result()
        y = k * 341
        atlas[y:y + ch, 256:1024], mask[y:y + ch, 256:1024] = c, m
    fc = atlas.copy()
    fc[:, 256:] = fill_holes(atlas[:, 256:], mask[:, 256:])
    save_img(np.concatenate([lin_to_srgb(fc), np.clip(mask * 1.2, 0, 1)], 2), os.path.join(d, "dua_leaf.webp"), 93)
    # Gợn dọc phiến lá: pháp tuyến nghiêng hai bên gân giữa
    xx = (np.arange(256) % 64 + 0.5) / 64 * 2 - 1
    nor[:, :256, 0] = np.tile(xx * 0.55, (AT, 1)); nor /= np.linalg.norm(nor, axis=2, keepdims=True)
    save_img(nor * 0.5 + 0.5, os.path.join(d, "dua_leaf_n.jpg"), 90)
    td = os.path.join(RAW, "tex_palm_tree_bark")
    fs = {k: [f for f in os.listdir(td) if k in f][0] for k in ("diff", "nor")}
    save_img(load_img(os.path.join(td, fs["diff"]), size=1024), os.path.join(d, "dua_trunk.jpg"), 88)
    save_img(load_img(os.path.join(td, fs["nor"]), size=1024), os.path.join(d, "dua_trunk_n.jpg"), 88)
    ttex = tex8(os.path.join(td, fs["diff"]), size=1024)
    ltex = np.full((AT, AT, 4), 255, np.uint8)
    ltex[..., :3] = (lin_to_srgb(fc) * 255).astype(np.uint8); ltex[..., 3] = (np.clip(mask[..., 0], 0, 1) * 255).astype(np.uint8)
    ltex = np.ascontiguousarray(ltex)

    for name, cf in VAR.items():
        t0 = time.time()
        w0, l0, info, top, crown = palm(name, cf, None, False)
        # ---- Mức vừa: mỗi tàu là hai dải ảnh gập chữ V ngược ----
        B = Buf()
        for (az, th0, ln, droop, wob, dead, sd, q) in info:
            P, Tn, side0 = frond_curve(top, az, th0, ln * 1.02, droop, wob=wob)
            k = 2 if dead else (1 if q > 0.72 else 0)
            sg = 4
            v, nn, uu, cc, tt, f = [], [], [], [], [], []
            for j in range(sg + 1):
                t = j / sg
                p = np.array([np.interp(t * 24, np.arange(25), P[:, i]) for i in range(3)])
                tg = norm(np.array([np.interp(t * 24, np.arange(25), Tn[:, i]) for i in range(3)]))
                s = norm(side0 - tg * np.dot(side0, tg)); up = np.cross(s, tg); up = up if up[1] >= 0 else -up
                hw = ln * 0.27
                fold = (0.55 + 0.75 * q) + (0.9 if dead else 0)
                for o in (-1, 0, 1):
                    off = norm(s * o - up * fold * abs(o)) * hw if o else np.zeros(3)
                    v.append(p + off); nn.append(norm(up * 0.8 + [0, 0.3, 0] + s * o * 0.35)); tt.append(tg)
                    uu.append((0.252 + 0.745 * t, (k * 341 + 170 + o * 166) / AT)); cc.append((0.62 + 0.38 * t, 0.35 + 0.65 * t, 0, 0.5))
            for j in range(sg):
                for o in range(2):
                    a = j * 3 + o
                    f += [(a, a + 3, a + 4), (a, a + 4, a + 1)]
            B.add(np.array(v), np.array(nn), np.array(uu), np.array(cc), np.array(tt), f)
        l1 = B.done("leaf")
        # thân thưa cho mức vừa
        w1 = dict(w0)
        v, n, uv, f = simplify(w0["v"], w0["f"], w0["uv"], w0["n"], 150, 0.05, 0.02, 1.0, True)
        w1 = dict(name="wood", v=v, n=norm(n), uv=uv, f=f, c=np.tile(np.array([0.85, 0.2, 0, 0.5], np.float32), (len(v), 1)), t=np.tile(np.array([1.0, 0, 0, 1.0], np.float32), (len(v), 1)))
        w1["c"][:, 1] = v[:, 1] / cf["h"] * 0.35
        for m in (w0, l0, w1, l1):
            m["v"] = m["v"].astype(np.float32)
        write_mesh(os.path.join(BIN, name + "_0.bin"), [w0, l0])
        write_mesh(os.path.join(BIN, name + "_1.bin"), [w1, l1])
        # ---- Ảnh xa ----
        wh, lh, _, _, _ = palm(name, cf, None, True)
        allv = np.concatenate([wh["v"], lh["v"]])
        H = float(allv[:, 1].max()); Rh = float(np.linalg.norm(allv[:, [0, 2]], axis=1).max()) * 1.01
        tcn = lh["v"][lh["f"]].mean(1)
        ar_ = np.linalg.norm(np.cross(lh["v"][lh["f"][:, 1]] - lh["v"][lh["f"][:, 0]], lh["v"][lh["f"][:, 2]] - lh["v"][lh["f"][:, 0]]), axis=1) * 0.5
        D = dens(tcn, ar_, allv.min(0) - 1e-3, allv.max(0) + 1e-3)
        col, msk, no = np.zeros((CELL * 3, CELL * AZ, 3), np.float32), np.zeros((CELL * 3, CELL * AZ, 1), np.float32), np.zeros((CELL * 3, CELL * AZ, 3), np.float32)
        ctrp = np.array([0, H * 0.5, 0], np.float32)
        for e, el in enumerate(ELEV):
            er = np.radians(el); hh = H * 0.5 * np.cos(er) + Rh * np.sin(er)
            for a in range(AZ):
                ar = 2 * np.pi * a / AZ
                fw = np.array([np.sin(ar) * np.cos(er), np.sin(er), np.cos(ar) * np.cos(er)]); rt = np.array([np.cos(ar), 0, -np.sin(ar)])
                M = np.stack([rt, np.cross(fw, rt), fw]).astype(np.float32)
                cv = Canvas(CELL, CELL, 4)
                for m_, tx in ((wh, ttex), (lh, ltex)):
                    pa, nb, uvs = m_["v"][m_["f"]], m_["n"][m_["f"]], m_["uv"][m_["f"]]
                    kk = 0.30 + 0.70 * m_["c"][m_["f"]][..., 0]
                    q = (pa - ctrp) @ M.T
                    q = np.stack([(q[..., 0] / Rh * 0.5 + 0.5) * CELL, (0.5 - q[..., 1] / hh * 0.5) * CELL, q[..., 2]], -1)
                    cv.draw(q, nb @ M.T, uvs, tx, k=kk, cut=0.3, flip=False)
                c, m, n = cv.result(); n = n @ M
                m[:1] = m[-1:] = 0; m[:, :1] = m[:, -1:] = 0
                y, x = e * CELL, a * CELL
                col[y:y + CELL, x:x + CELL], msk[y:y + CELL, x:x + CELL], no[y:y + CELL, x:x + CELL] = c, m, n
        col, no = fill_holes(col, msk), fill_holes(no, msk)
        no /= np.maximum(np.linalg.norm(no, axis=2, keepdims=True), 1e-6)
        save_img(np.concatenate([lin_to_srgb(col), np.clip(msk * 1.25, 0, 1)], 2), os.path.join(d, name + "_far.webp"), 92)
        save_img(no * 0.5 + 0.5, os.path.join(d, name + "_far_n.jpg"), 90)
        json.dump({"h": round(H, 4), "r": round(Rh, 4), "crown_y": round(float(top[1]), 4), "crown_r": round(cf["L"], 4)}, open(os.path.join(BIN, name + ".json"), "w"))
        print(name, "gần", len(w0["f"]), "+", len(l0["f"]), " vừa", len(w1["f"]), "+", len(l1["f"]), "H=%.2f R=%.2f" % (H, Rh), "%.0fs" % (time.time() - t0), flush=True)


if __name__ == "__main__":
    main()
