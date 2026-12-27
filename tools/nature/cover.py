"""Thảm thực vật mặt đất từ mô hình quét của Poly Haven:
  - assets/nature/cover/tham_c.webp: tấm ảnh 4x4 ô: 4 dải cỏ (rộng 2 ô), 8 cây thấp / hoa nhìn ngang;
  - tham_<cây>_{0,1}.bin: dương xỉ, cây lá to, cành khô giữ hình khối (giảm lưới), ảnh riêng.
Chạy: python -I tools/nature/cover.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

D = os.path.join(OUT, "cover")
BIN = os.path.join(ROOT, "build", "nature")
C = 512


def load(src, size=None):
    g = Gltf(src)
    al = os.path.join(g.dir, "alpha_all.png")
    tex = tex8(g.mat_info(0)["color"], al if os.path.exists(al) else None, size)
    out = {}
    for nm, ps in g.nodes():
        v = np.concatenate([p[1] for p in ps]); n = np.concatenate([p[2] for p in ps]); uv = np.concatenate([p[3] for p in ps])
        off = np.cumsum([0] + [len(p[1]) for p in ps])
        f = np.concatenate([p[4] + o for p, o in zip(ps, off)])
        lo, hi = v.min(0), v.max(0)
        v = v - np.array([(lo[0] + hi[0]) / 2, 0, (lo[2] + hi[2]) / 2], np.float32)
        out[nm] = (v, n, uv, f)
    return g, tex, out


def rot(a):
    return np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]], np.float32)


def card(w_cells, items, width, height, elev, rng):
    """Vẽ các bụi [(tex, (v,n,uv,f), x, z, góc, cỡ)] nhìn ngang (hơi chếch xuống elev độ) lên khung width x height mét."""
    W, H = C * w_cells, C
    cv = Canvas(W, H, 3)
    e = np.radians(elev)
    for tex, (v, n, uv, f), x, z, a, s in items:
        R = rot(a)
        p = v @ R.T * s + np.array([x, 0, z], np.float32)
        nn = n @ R.T
        # nhìn từ +z, chếch xuống e: màn hình y = y cos e - z sin e ; sâu = y sin e + z cos e
        sx = (p[:, 0] / width + 0.5) * W
        sy = (1 - (p[:, 1] * np.cos(e) - p[:, 2] * np.sin(e) + 0.02) / height) * H
        dz = p[:, 1] * np.sin(e) + p[:, 2] * np.cos(e)
        q = np.stack([sx, sy, dz], 1).astype(np.float32)
        k = np.clip(0.55 + 0.55 * p[f][:, :, 1] / (height * 0.55), 0.45, 1.08) * rng.uniform(0.88, 1.10)
        cv.draw(q[f], nn[f], uv[f], tex, k=k, cut=0.4)
    return cv.result()


def spread(rng, metas, n, width, depth, smin, smax, hump=0.0):
    """Rải n bụi trong dải, chừa mép để tấm không bị cắt cụt."""
    out = []
    for i in range(n):
        tex, m = metas[rng.integers(len(metas))]
        s = rng.uniform(smin, smax)
        r = float(np.abs(m[0][:, [0, 2]]).max()) * s
        x = (i + rng.uniform(0.1, 0.9)) / n * 2 - 1
        x = np.sign(x) * abs(x) * max(width / 2 - r - 0.004, 0.0)
        s *= 1.0 - hump * abs(x / (width / 2)) ** 2
        out.append((tex, m, x, rng.uniform(-depth, depth), rng.uniform(0, 6.283), s))
    return out


def main():
    rng = np.random.default_rng(11)
    _, t1, g1 = load("grass_medium_01")
    _, t2, g2 = load("grass_medium_02")
    _, tb, gb = load("grass_bermuda_01")
    G = lambda t, g, *names: [(t, g[k]) for k in g if any(n in k for n in names)]
    cells = []
    # Hàng 0-1: bốn dải cỏ 0,8 x 0,4 m: tươi thấp, đồng cỏ lẫn, úa, cao thưa (bãi, bờ đất)
    lush = G(t2, g2, "_b", "_c", "_d") + G(t1, g1, "mid_a", "mid_b", "large_b")
    mead = G(t1, g1, "mid", "large", "tall") + G(t2, g2, "_c", "_d", "_e")
    tall = G(t1, g1, "tall") + G(t2, g2, "_e", "_d")
    berm = G(tb, gb, "seedling", "tall", "single", "medium")
    cells.append((2, card(2, spread(rng, lush, 26, 0.8, 0.07, 0.95, 1.45, 0.35), 0.8, 0.4, 10, rng)))
    cells.append((2, card(2, spread(rng, mead, 26, 0.8, 0.07, 0.95, 1.35, 0.35), 0.8, 0.4, 10, rng)))
    cells.append((2, card(2, spread(rng, mead + tall, 20, 0.8, 0.06, 0.9, 1.3, 0.35) + spread(rng, berm, 70, 0.8, 0.07, 1.3, 2.2, 0.3), 0.8, 0.4, 8, rng)))
    cells.append((2, card(2, spread(rng, tall, 30, 0.8, 0.06, 0.95, 1.30, 0.45), 0.8, 0.4, 6, rng)))
    # Hàng 2-3: cây thấp và hoa, mỗi ô 0,5 x 0,5 m
    def plants(src, n, smin, smax, elev, w=0.5, names=("",), grass=6):
        _, t, g = load(src)
        it = spread(rng, G(t, g, *names), n, w, 0.08, smin, smax, 0.2)
        it += spread(rng, G(t1, g1, "mid", "small"), grass, w, 0.08, 0.8, 1.2, 0.3)
        cells.append((1, card(1, it, w, w, elev, rng)))
    plants("fern_02", 1, 1.0, 1.0, 12, 1.05, ("_b",), 0)
    plants("calathea_orbifolia_01", 1, 1.0, 1.0, 12, 0.68, ("_a",), 0)
    plants("celandine_01", 5, 1.2, 1.7, 18)
    plants("periwinkle_plant", 4, 0.9, 1.15, 12, 0.5, ("_01", "_02", "_03"))
    plants("flower_gazania", 4, 1.0, 1.4, 24, 0.5, ("_d", "_e", "_g", "_f"))
    plants("dandelion_01", 4, 1.2, 1.7, 24, 0.5, ("_a", "_b", "_c"))
    plants("nettle_plant", 8, 1.3, 1.9, 10, 0.5, ("tall", "medium"), 4)
    plants("weed_plant_02", 4, 1.2, 1.6, 26, 0.5, ("_a", "_b", "_c"), 7)
    A = 2048
    col, msk = np.zeros((A, A, 3), np.float32), np.zeros((A, A, 1), np.float32)
    x = y = 0
    stat = []
    for w, (c, m, n) in cells:
        m[:2] = 0; m[:, :3] = m[:, -3:] = 0
        if w == 2:
            # Cỏ: đưa về màu trung bình chung, sắc thật lấy theo mặt đất trong shader (chỉ giữ khác biệt giữa các lá).
            lum = float((c * m).sum(axis=(0, 1)).dot([0.3, 0.5, 0.2]) / m.sum())
            stat.append((np.round((c * m).sum(axis=(0, 1)) / m.sum(), 3), round(float(m.mean()), 3)))
        else:
            stat.append((np.round((c * m).sum(axis=(0, 1)) / m.sum(), 3), round(float(m.mean()), 3)))
        col[y:y + C, x:x + C * w], msk[y:y + C, x:x + C * w] = c, m
        x += C * w
        if x >= A:
            x, y = 0, y + C
    for s in stat:
        print("  ô", s)
    col = fill_holes(col, msk)
    sz = save_img(np.concatenate([lin_to_srgb(col), np.clip(msk * 1.2, 0, 1)], 2), os.path.join(D, "tham_c.webp"), 92)
    print("tham_c", sz // 1024, "KB")

    # ---- Cây giữ hình khối ----
    def solid(name, src, key, t0, t1_, size, scale=1.0, flat=False):
        g, t, ms = load(src)
        for k, tg in ((0, t0), (1, t1_)):
            v, n, uv, f = ms[[q for q in ms if key in q][0]]
            v = v * scale
            if len(f) > tg:
                v, f, n, uv = weld(v, f, n, uv)
                v, n, uv, f = simplify(v, f, uv, n, tg, 0.25, 0.05, 1.0, not flat)
            h = float(v[:, 1].max())
            r = np.linalg.norm(v[:, [0, 2]], axis=1)
            c = np.ones((len(v), 4), np.float32)
            c[:, 0] = np.clip(0.45 + 0.55 * v[:, 1] / h, 0, 1)            # gốc tối
            c[:, 1] = np.clip(r / max(r.max(), 1e-6), 0, 1)              # độ mềm
            nn = n * 0.6 + np.array([0, 0.75, 0]) if not flat else n     # lá nhận sáng mềm như cả bụi
            nn = nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-6)
            write_mesh(os.path.join(BIN, "tham_%s_%d.bin" % (name, k)), [dict(name="leaf", v=v, n=nn, uv=uv, c=c, f=f)])
            print("  ", name, k, len(f), "tam giác, cao %.2f, rộng %.2f" % (h, r.max() * 2))
        im = np.asarray(Image.fromarray(t).resize((size, size), Image.LANCZOS), np.float32) / 255
        lin = srgb_to_lin(im[..., :3])
        a = im[..., 3:]
        lin = fill_holes(lin, (a > 0.5).astype(np.float32))
        save_img(np.concatenate([lin_to_srgb(lin), a], 2) if a.min() < 0.9 else lin_to_srgb(lin), os.path.join(D, "tham_%s.webp" % name), 90)

    solid("duong_xi_a", "fern_02", "_b", 900, 260, 1024)
    solid("duong_xi_b", "fern_02", "_d", 500, 160, 1024)
    solid("la_to", "calathea_orbifolia_01", "_a", 900, 260, 1024, 1.25)
    solid("mon", "anthurium_botany_01", "_01_a", 1100, 300, 1024, 1.05)
    solid("canh_a", "dry_branches_medium_01", "_a", 420, 90, 512, 1.0, True)
    solid("canh_b", "dry_branches_medium_01", "_c", 260, 60, 512, 1.0, True)


main()
