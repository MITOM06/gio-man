"""Ruộng: khóm ngô (4 cây, lá là dải cong lấy ảnh phiến lá thật) và đám lúa mì (tấm ảnh dựng từ cọng + bông hạt).
Cỡ theo model Kenney cũ (nhân ~3 lúc đặt): ngô cao ~0,75, lúa ~0,36 đơn vị. Ra assets/nature/cover/tham_ngo|tham_lua.
Chạy: python -I tools/nature/crop.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
from palm import blades, norm

D = os.path.join(OUT, "cover")
BIN = os.path.join(ROOT, "build", "nature")
rng = np.random.default_rng(5)


def strip(pts, side, wid, u0, u1, v0, v1):
    """Dải theo đường pts (k,3), bề ngang side * wid(t)."""
    k = len(pts)
    t = np.linspace(0, 1, k)[:, None]
    w = wid(t)
    a, b = pts - side * w, pts + side * w
    v = np.stack([a, b], 1).reshape(-1, 3)
    tan = norm(np.gradient(pts, axis=0))
    n = norm(np.cross(np.broadcast_to(side, tan.shape), tan))
    n = np.where(n[:, 1:2] < 0, -n, n)
    n = np.repeat(norm(n * 0.7 + np.array([0, 0.6, 0])), 2, 0)
    uv = np.stack([np.tile([u0, u1], k), np.repeat(v0 + (v1 - v0) * t[:, 0], 2)], 1)
    f = np.array([[(i * 2, i * 2 + 1, i * 2 + 3), (i * 2, i * 2 + 3, i * 2 + 2)] for i in range(k - 1)]).reshape(-1, 3)
    return v, n, uv, f


def corn():
    B = blades()                      # 1024 x 256: bốn phiến
    B = np.concatenate([B[:, :64], B[:, 64:128], B[:, 128:192], B[:, 192:]], 1)
    lum = B.mean((0, 1))
    img = B * np.array([1.15, 1.25, 1.0]) * 1.15
    # cột cuối (phiến khô) giữ cho lá gốc, cờ ngô
    save_img(np.concatenate([lin_to_srgb(img[::2]), np.ones((512, 256, 1), np.float32)], 2), os.path.join(D, "tham_ngo.webp"), 92)
    V, N, U, C, F = [], [], [], [], []
    off = 0

    def add(p, c0):
        nonlocal off
        v, n, uv, f = p
        c = np.ones((len(v), 4), np.float32)
        c[:, 0] = np.clip(0.45 + 0.65 * v[:, 1] / 0.75, 0, 1)
        c[:, 1] = c0
        c[:, 3] = rng.random()
        V.append(v); N.append(n); U.append(uv); C.append(c); F.append(f + off)
        off += len(v)

    for (x, z) in [(-0.22, -0.18), (0.24, -0.14), (-0.12, 0.24), (0.20, 0.22)]:
        h = rng.uniform(0.62, 0.76)
        lean = np.array([rng.uniform(-0.03, 0.03), 0, rng.uniform(-0.03, 0.03)])
        o = np.array([x, 0, z])
        t = np.linspace(0, 1, 4)[:, None]
        sp = o + np.array([0, h, 0]) * t + lean * t * t
        for a in (0.3, 0.3 + np.pi / 2):          # thân: hai dải bắt chéo
            s = np.array([np.cos(a), 0, np.sin(a)])
            add(strip(sp, s, lambda t: 0.0075 * (1 - 0.5 * t), 0.30, 0.45, 0.1, 0.9), 0.15)
        nl = 11
        a0 = rng.uniform(0, 6.28)
        for i in range(nl):
            y = 0.06 + (h - 0.12) * i / (nl - 1)
            a = a0 + np.pi * i + rng.uniform(-0.5, 0.5)
            d = np.array([np.cos(a), 0, np.sin(a)])
            L = 0.27 * np.sin(np.pi * (0.22 + 0.62 * i / nl)) * rng.uniform(0.9, 1.15)
            k = np.linspace(0, 1, 6)[:, None]
            up = rng.uniform(0.55, 0.9)
            p = o + np.array([0, y, 0]) + lean * (y / h) ** 2 + d * L * (k * 0.9) + np.array([0, 1.0, 0]) * L * (up * k - 1.25 * k ** 2.2)
            col = 3 if (i < 2 and rng.random() < 0.8) else rng.integers(0, 3)
            add(strip(p, np.array([-d[2], 0, d[0]]), lambda t: 0.017 * np.sin(np.pi * np.clip(0.18 + 0.82 * t, 0, 0.995)) ** 0.7, (col + 0.06) / 4, (col + 0.94) / 4, 0.98, 0.02), 0.7)
        if rng.random() < 0.9:                    # bắp
            a = rng.uniform(0, 6.28)
            d = np.array([np.cos(a), 0, np.sin(a)])
            k = np.linspace(0, 1, 4)[:, None]
            p = o + np.array([0, h * 0.45, 0]) + (d * 0.03 + np.array([0, 0.085, 0])) * k + d * 0.008
            for s in (np.array([-d[2], 0, d[0]]), d):
                add(strip(p, s, lambda t: 0.013 * np.sin(np.pi * np.clip(0.2 + 0.75 * t, 0, 1)) ** 0.6, 0.52, 0.72, 0.8, 0.2), 0.2)
        for i in range(6):                        # cờ ngô
            a = i * 1.05
            d = np.array([np.cos(a), 0, np.sin(a)])
            k = np.linspace(0, 1, 3)[:, None]
            p = o + np.array([0, h, 0]) + lean + d * 0.05 * k + np.array([0, 0.085, 0]) * k * (1 - 0.35 * k)
            add(strip(p, np.array([-d[2], 0, d[0]]), lambda t: 0.0028 * (1 - 0.5 * t), 0.78, 0.97, 0.9, 0.1), 0.8)
    v, n, uv, c = (np.concatenate(q).astype(np.float32) for q in (V, N, U, C))
    f = np.concatenate(F).astype(np.uint32)
    t = np.tile(np.array([1, 0, 0, 1], np.float32), (len(v), 1))
    write_mesh(os.path.join(BIN, "tham_ngo_0.bin"), [dict(name="leaf", v=v, n=n, uv=uv, c=c, t=t, f=f)])
    print("ngô", len(f), "tam giác, cao", v[:, 1].max())


def wheat():
    """Tấm 1024 x 512 (rộng 0,72 x cao 0,36): cọng, lá, bông lúa có râu."""
    W, H = 1024, 512
    cv = Canvas(W, H, 3)
    B = blades()
    straw = np.ones((64, 64, 4), np.uint8) * 255
    dry = B[:, 192:256]
    dry = dry / dry.mean((0, 1)) * np.array([0.36, 0.255, 0.105])
    straw[..., :3] = (lin_to_srgb(np.asarray(dry[::16]))[:64, :64] * 255).astype(np.uint8)
    straw = np.ascontiguousarray(straw)
    P, K = [], []

    def tri(a, b, c, k):
        P.append([a, b, c]); K.append(k)

    def quad(a, b, w0, w1, z, k):
        d = np.array(b) - np.array(a); d = d / max(np.linalg.norm(d), 1e-6); s = np.array([-d[1], d[0]])
        a0, a1, b0, b1 = np.array(a) - s * w0, np.array(a) + s * w0, np.array(b) - s * w1, np.array(b) + s * w1
        tri([*a0, z], [*a1, z], [*b1, z], k); tri([*a0, z], [*b1, z], [*b0, z], k)

    for i in range(150):
        z = rng.uniform(-1, 1)
        x = rng.uniform(0.03, 0.97) * W
        h = rng.uniform(0.62, 0.86) * H
        dk = (0.72 + 0.28 * (z + 1) / 2) * rng.uniform(0.85, 1.12)
        lean = rng.normal(0, 26)
        green = rng.random() * 0.25
        cst = np.array([1 - 0.35 * green, 1.0, 1 - 0.2 * green]) * dk
        q = [(x + lean * t * t, H - h * t) for t in np.linspace(0, 1, 7)]
        for a, b in zip(q[:-1], q[1:]):
            shade = 0.42 + 0.58 * (H - a[1]) / (H * 0.8)
            quad(a, b, 1.5, 1.3, z, cst * shade)
        if rng.random() < 0.8:                     # một lá khô gập
            t0 = rng.uniform(0.25, 0.6)
            s = rng.choice([-1, 1])
            bx, by = x + lean * t0 * t0, H - h * t0
            pp = [(bx, by), (bx + s * 22, by - 26), (bx + s * 48, by - 20), (bx + s * 66, by + 12)]
            for j, (a, b) in enumerate(zip(pp[:-1], pp[1:])):
                quad(a, b, 3.0 - j, 2.2 - j * 0.9, z + 0.01, cst * 0.72)
        # bông: hai hàng hạt so le, râu dài
        e0 = np.array(q[-1]); d = np.array(q[-1]) - np.array(q[-2]); d = d / np.linalg.norm(d)
        d = d + np.array([np.sign(lean) * 0.25, 0.10]); d /= np.linalg.norm(d); s = np.array([-d[1], d[0]])
        L = rng.uniform(54, 76)
        for j in range(16):
            u = j / 15
            sg = 1 if j % 2 else -1
            c = e0 + d * L * u + s * sg * 3.6 * (1 - 0.35 * u)
            kk = cst * rng.uniform(0.95, 1.30)
            m = c + d * 7 + s * sg * 3.4
            tri([*(c - d * 4), z + 0.02], [*(c + s * sg * 5.0 + d * 2), z + 0.02], [*m, z + 0.02], kk)
            tri([*(c - d * 4), z + 0.02], [*m, z + 0.02], [*(c - s * sg * 2.5 + d * 3), z + 0.02], kk * 0.82)
            if j % 2 == 0 or u > 0.6:
                tip = m + d * rng.uniform(26, 44) + s * sg * rng.uniform(4, 13)
                quad(m, tip, 0.65, 0.35, z + 0.015, cst * 1.05)
    P2 = np.array(P, np.float32)
    n = np.zeros_like(P2); n[..., 2] = 1
    uv = np.random.default_rng(1).random((len(P2), 1, 2)).astype(np.float32) * 0.6 + np.array([[[0, 0], [0.3, 0], [0.3, 0.3]]], np.float32)
    cv.draw(P2, n, uv, straw, k=np.array(K, np.float32), cut=0.1)
    c, m, _ = cv.result()
    m[:2] = 0; m[:, :3] = m[:, -3:] = 0
    c = fill_holes(c, m)
    save_img(np.concatenate([lin_to_srgb(c), np.clip(m * 1.3, 0, 1)], 2), os.path.join(D, "tham_lua.webp"), 92)
    V, N, U, C, F = [], [], [], [], []
    for i in range(7):
        a = np.pi * i / 7 + rng.uniform(-0.15, 0.15)
        r = np.array([np.cos(a), 0, np.sin(a)]); o = np.array([-r[2], 0, r[0]])
        at = o * (0.30 * ((i % 3) - 1)) + r * rng.uniform(-0.05, 0.05)
        b = len(V)
        for y in (0.0, 0.5, 1.0):
            for e in (-0.5, 0.5):
                V.append(at + r * e * 0.76 + np.array([0, y * 0.37, 0]) + o * 0.05 * y * (1 if i % 2 else -1))
                N.append(norm(o * 0.25 + np.array([0, 1.0, 0])))
                U.append(((e + 0.5) if i % 2 else (0.5 - e), 1 - y))
                C.append((0.55 + 0.45 * y, y, 0, 0.1 + 0.13 * i))
        for s in (0, 2):
            F += [(b + s, b + s + 1, b + s + 3), (b + s, b + s + 3, b + s + 2)]
    v = np.array(V, np.float32)
    write_mesh(os.path.join(BIN, "tham_lua_0.bin"), [dict(name="leaf", v=v, n=np.array(N, np.float32), uv=np.array(U, np.float32), c=np.array(C, np.float32),
               t=np.tile(np.array([1, 0, 0, 1], np.float32), (len(v), 1)), f=np.array(F, np.uint32))])
    print("lúa", len(F), "tam giác, phủ %.2f" % m.mean())


corn()
wheat()
