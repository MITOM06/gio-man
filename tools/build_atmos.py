#!/usr/bin/env python3
"""Sinh ảnh nhiễu cho trời và biển (tự tính, không lấy của ai) vào assets/atmos/:
  may3d.png   128x128x128 xếp 8 x 16 lát: R = khối mây (Perlin-Worley), G = xơ viền mây (Worley nhỏ dần). Lặp được.
  troi.png    1024: R = mảng mây tích, G = lớp thứ hai (nhỏ hơn), B = mây ti kéo sợi, A = vệt gió / loang lớn. Lặp được.
  bot.png     1024: bọt biển. R = ngưỡng tan của ren bọt (mảng to), G = bọt vụn, B = vệt bọt kéo sợi theo gió. Lặp được.
Dùng: python3 tools/build_atmos.py   (cần numpy + pillow, chạy trong venv cũng được). Kết quả giống hệt mỗi lần chạy.
"""
import os
import sys
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "atmos")


def fade(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def perlin3(n, cells, rng):
    """Perlin 3D lặp được: n^3 điểm, cells ô mỗi chiều. Trả về -1..1."""
    g = rng.normal(size=(cells, cells, cells, 3)).astype(np.float32)
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    x = np.arange(n, dtype=np.float32) * cells / n
    i = x.astype(int)
    f = x - i
    u = fade(f)
    out = 0.0
    for dz in (0, 1):
        for dy in (0, 1):
            for dx in (0, 1):
                gg = g[np.ix_((i + dz) % cells, (i + dy) % cells, (i + dx) % cells)]
                d = (gg[..., 0] * (f - dx)[None, None, :] + gg[..., 1] * (f - dy)[None, :, None] + gg[..., 2] * (f - dz)[:, None, None])
                w = (u if dz else 1 - u)[:, None, None] * (u if dy else 1 - u)[None, :, None] * (u if dx else 1 - u)[None, None, :]
                out = out + d * w
    return out * 1.6


def worley3(n, cells, rng):
    """1 - khoảng cách tới điểm gần nhất (0..1), lặp được."""
    p = rng.random((cells, cells, cells, 3)).astype(np.float32)
    x = np.arange(n, dtype=np.float32) * cells / n
    i = x.astype(int)
    f = x - i
    best = np.full((n, n, n), 9.0, np.float32)
    for dz in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                q = p[np.ix_((i + dz) % cells, (i + dy) % cells, (i + dx) % cells)]
                d = ((q[..., 0] + dx - f[None, None, :]) ** 2 + (q[..., 1] + dy - f[None, :, None]) ** 2 + (q[..., 2] + dz - f[:, None, None]) ** 2)
                np.minimum(best, d, out=best)
    return 1.0 - np.clip(np.sqrt(best), 0, 1)


def perlin2(n, cx, cy, rng):
    a = rng.random((cy, cx)) * 2 * np.pi
    gx, gy = np.cos(a).astype(np.float32), np.sin(a).astype(np.float32)
    x = np.arange(n, dtype=np.float32) * cx / n
    y = np.arange(n, dtype=np.float32) * cy / n
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x - ix, y - iy
    ux, uy = fade(fx), fade(fy)
    out = 0.0
    for dy in (0, 1):
        for dx in (0, 1):
            k = np.ix_((iy + dy) % cy, (ix + dx) % cx)
            d = gx[k] * (fx - dx)[None, :] + gy[k] * (fy - dy)[:, None]
            out = out + d * (uy if dy else 1 - uy)[:, None] * (ux if dx else 1 - ux)[None, :]
    return out * 1.5


def fbm2(n, cx, cy, octaves, rng, gain=0.5):
    s, a, tot = 0.0, 1.0, 0.0
    for _ in range(octaves):
        s = s + a * perlin2(n, cx, cy, rng)
        tot += a
        a *= gain
        cx, cy = cx * 2, cy * 2
    return s / tot


def worley2(n, cells, rng, k=2, warp=None):
    """Khoảng cách tới 1..k điểm gần nhất (đơn vị ô), lặp được. warp = (dx, dy) theo ô để bẻ cong biên."""
    p = rng.random((cells, cells, 2)).astype(np.float32)
    gx, gy = np.meshgrid(np.arange(n, dtype=np.float32) * cells / n, np.arange(n, dtype=np.float32) * cells / n)
    if warp is not None:
        gx, gy = gx + warp[0], gy + warp[1]
    ix, iy = np.floor(gx).astype(int), np.floor(gy).astype(int)
    fx, fy = gx - ix, gy - iy
    ds = []
    for dy in (-2, -1, 0, 1, 2):
        for dx in (-2, -1, 0, 1, 2):
            q = p[(iy + dy) % cells, (ix + dx) % cells]
            ds.append((q[..., 0] + dx - fx) ** 2 + (q[..., 1] + dy - fy) ** 2)
    ds = np.sqrt(np.partition(np.stack(ds), k - 1, axis=0)[:k])
    return np.sort(ds, axis=0)


def remap(x, a, b, c, d):
    return c + (x - a) / np.maximum(b - a, 1e-5) * (d - c)


def norm01(x, lo=0.5, hi=99.5):
    a, b = np.percentile(x, [lo, hi])
    return np.clip((x - a) / (b - a), 0, 1)


def uniform(x):
    """Trải đều histogram: giá trị = thứ hạng, nên ngưỡng t cho đúng t phần diện tích."""
    r = np.empty(x.size, np.float32)
    r[np.argsort(x, axis=None, kind="stable")] = np.linspace(0, 1, x.size, dtype=np.float32)
    return r.reshape(x.shape)


def u8(x):
    return np.round(np.clip(x, 0, 1) * 255).astype(np.uint8)


def clouds3d():
    n = 128
    rng = np.random.default_rng(11)
    per = sum(a * perlin3(n, c, rng) for a, c in ((1.0, 4), (0.5, 8), (0.25, 16))) / 1.75
    per = np.clip(per * 0.5 + 0.5, 0, 1)
    w1, w2, w3 = (worley3(n, c, rng) for c in (4, 8, 16))
    wf = w1 * 0.625 + w2 * 0.25 + w3 * 0.125
    base = norm01(remap(per, 0.0, 1.0, wf, 1.0))
    d1, d2, d3 = worley3(n, 8, rng), worley3(n, 16, rng), worley3(n, 32, rng)
    det = norm01(d1 * 0.55 + d2 * 0.30 + d3 * 0.15)
    img = np.zeros((16 * n, 8 * n, 3), np.uint8)
    for z in range(n):
        y0, x0 = (z // 8) * n, (z % 8) * n
        img[y0:y0 + n, x0:x0 + n, 0] = u8(base[z])
        img[y0:y0 + n, x0:x0 + n, 1] = u8(det[z])
    Image.fromarray(img).save(os.path.join(OUT, "may3d.png"), optimize=True)


def sky2d():
    n = 1024
    rng = np.random.default_rng(23)
    # Mây tích: cụm lớn (perlin) nhân với bướu tròn (worley) để đáy rời thành từng đám.
    big = fbm2(n, 4, 4, 6, rng, 0.52)
    lump = 1.0 - worley2(n, 11, rng, 1)[0]
    r = uniform(big * 0.72 + (lump - 0.5) * 0.42)
    g = uniform(fbm2(n, 9, 9, 6, rng, 0.55) + (1.0 - worley2(n, 23, rng, 1)[0]) * 0.35)
    # Mây ti: nhiễu kéo dài theo x, bẻ cong nhẹ.
    wx = fbm2(n, 3, 3, 4, rng) * 90
    wy = fbm2(n, 3, 3, 4, rng) * 60
    yy, xx = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    streak = fbm2(n, 3, 24, 5, rng, 0.62)
    streak = streak[(yy + wy).astype(int) % n, (xx + wx).astype(int) % n]
    b = uniform(streak + fbm2(n, 3, 3, 3, rng) * 0.9)
    a = uniform(fbm2(n, 5, 5, 7, rng, 0.6))
    Image.fromarray(np.dstack([u8(r), u8(g), u8(b), u8(a)]), "RGBA").save(os.path.join(OUT, "troi.png"), optimize=True)


def foam():
    n = 1024
    rng = np.random.default_rng(37)
    # Ren bọt: vành quanh các lỗ tròn (F2 - F1) ở ba cỡ, biên bị bẻ cong; chỗ dày chỗ mỏng theo nhiễu lớn.
    w = 0.55
    warp = [fbm2(n, 8, 8, 4, rng) * 2.2 * w, fbm2(n, 8, 8, 4, rng) * 2.2 * w]
    def lace(cells, k):
        d = worley2(n, cells, rng, 2, [warp[0] * k, warp[1] * k])
        return 1.0 - np.clip((d[1] - d[0]) * 1.9, 0, 1)
    l1, l2, l3 = lace(14, 1.0), lace(31, 1.6), lace(67, 2.2)
    thick = fbm2(n, 6, 6, 5, rng, 0.55)
    r = uniform(l1 ** 1.6 * 0.95 + l2 ** 1.5 * 0.62 + l3 ** 1.4 * 0.34 + thick * 1.15)
    bub = 1.0 - worley2(n, 96, rng, 1)[0]
    g = uniform(lace(48, 2.0) * 0.8 + bub * 0.5 + fbm2(n, 12, 12, 4, rng) * 0.7)
    st = fbm2(n, 40, 5, 4, rng, 0.6)
    b = uniform(st + thick * 0.7 + l3 * 0.25)
    Image.fromarray(np.dstack([u8(r), u8(g), u8(b)])).save(os.path.join(OUT, "bot.png"), optimize=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for f in (clouds3d, sky2d, foam):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
            print(f.__name__)
