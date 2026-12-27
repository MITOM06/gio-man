"""Vân bề mặt dưới biển (ROADMAP AM3): rãnh san hô não, lỗ polyp, nụ sừng hươu, bọt biển xốp (tự sinh, lặp liền mép), ảnh lá trong suốt
(quạt biển, tảo nâu, tảo đỏ) và lớp phủ đá chìm (tảo, tảo san hô hồng, đốm bọt biển) pha từ ảnh CC0 của Poly Haven.
Dùng: python -I tools/sea/tex.py [van|la|phu|cat ...]
van_*.png: R, G = pháp tuyến xy, B = độ cao. la_c.webp: 2 x 2 ô (0 quạt gân mảnh, 1 quạt thưa, 2 tảo nâu, 3 tảo đỏ)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
from scipy.spatial import cKDTree
from sdf import nc, OUT, RAW

W = "wrap"


def nor(h, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def van(name, h, k):
    h = (h - h.min()) / (h.max() - h.min())
    n = nor(h, k)
    nc.save_img(np.stack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, h], -1), os.path.join(OUT, "van_%s.png" % name))
    print("van", name, h.shape, "trung bình", round(float(h.mean()), 3))


def fbm(n, f, octs, seed):
    g = np.random.default_rng(seed)
    out = np.zeros((n, n), np.float32)
    a = 1.0
    for _ in range(octs):
        c = g.uniform(-1, 1, (f, f)).astype(np.float32)
        out += a * ndimage.zoom(np.pad(c, 2, "wrap"), n / f, order=3, mode="grid-wrap", grid_mode=True)[int(2 * n / f):int(2 * n / f) + n, int(2 * n / f):int(2 * n / f) + n]
        a *= 0.5
        f *= 2
    return out


def swift(n, waves, seed, steps=420, aniso=0.0):
    """Phương trình Swift–Hohenberg: ra hoa văn mê cung y như rãnh san hô não."""
    g = np.random.default_rng(seed)
    u = g.normal(0, 0.1, (n, n))
    k = np.fft.fftfreq(n) * n / waves
    k2 = k[:, None] ** 2 + k[None, :] ** 2
    L = 0.32 - (1 - k2) ** 2 - aniso * (k[None, :] ** 2)
    dt = 0.5
    for _ in range(steps):
        u = np.real(np.fft.ifft2((np.fft.fft2(u) + dt * np.fft.fft2(0.0 * u * u - u ** 3)) / (1 - dt * L)))
    return u


def dots(n, count, seed, relax=14):
    g = np.random.default_rng(seed)
    p = g.uniform(0, 1, (count, 2))
    for _ in range(relax):
        t = cKDTree(p, boxsize=1.0)
        d, i = t.query(p, 7)
        v = p[:, None] - p[i[:, 1:]]
        v -= np.round(v)
        p = (p + (v / np.maximum(d[:, 1:, None], 1e-6) ** 2).sum(1) * 0.22 / count) % 1.0
    y, x = np.meshgrid((np.arange(n) + 0.5) / n, (np.arange(n) + 0.5) / n, indexing="ij")
    q = np.stack([x, y], -1).reshape(-1, 2)
    d, i = cKDTree(p, boxsize=1.0).query(q, 2)
    v = q - p[i[:, 0]]
    v -= np.round(v)
    s = np.sqrt(1.0 / count)
    return (d[:, 0] / s).reshape(n, n), (d[:, 1] / s).reshape(n, n), np.arctan2(v[:, 1], v[:, 0]).reshape(n, n), g.uniform(0, 1, count)[i[:, 0]].reshape(n, n)


def make_van():
    n = 1024
    u = swift(n, 15, 3)
    ridge = 1 - np.exp(-np.clip(u + 0.15, 0, None) * 3.2)
    groove = np.clip(-u, 0, 1)
    # khía nhỏ hai bên sống
    fine = np.sin(ndimage.gaussian_filter(np.arctan2(*np.gradient(u)), 0.5) * 24) * np.exp(-((u) / 0.16) ** 2)
    van("nao", ridge - 0.25 * groove + 0.05 * fine + 0.02 * fbm(n, 64, 2, 1), 7.0)
    n = 512
    d, d2, a, r = dots(n, 170, 5)
    rim = np.exp(-((d - 0.34) / 0.10) ** 2)
    cup = np.clip(1 - d / 0.30, 0, 1)
    sept = 0.5 + 0.5 * np.cos(a * 12)
    van("sao", rim * (0.8 + 0.2 * r) * (0.8 + 0.2 * sept) - cup * 0.75 + 0.12 * sept * (d < 0.36) + 0.10 * fbm(n, 24, 3, 2) + 0.10 * np.clip(d2 - d, 0, 1), 6.0)
    d, d2, a, r = dots(n, 300, 9)
    bump = np.clip(1 - (d / 0.46) ** 2, 0, 1) ** 0.8
    hole = np.exp(-(d / 0.13) ** 2)
    van("gai", bump * (0.55 + 0.45 * r) - hole * 0.55 + 0.08 * fbm(n, 32, 3, 4), 5.0)
    d, d2, a, r = dots(n, 420, 11, 5)
    pore = np.clip(1 - d / (0.22 + 0.26 * r), 0, 1) ** 0.6
    van("xop", -pore + 0.45 * fbm(n, 10, 5, 6), 5.0)
    # Vân lá tảo bẹ: nếp nhăn dọc theo lá (v dọc lá)
    y, x = np.meshgrid(np.linspace(0, 1, n, False), np.linspace(0, 1, n, False), indexing="ij")
    ww = fbm(n, 6, 3, 8)
    wr = np.sin(2 * np.pi * (y * 22 + 1.6 * np.sin(2 * np.pi * x) + 0.8 * ww)) * (0.35 + 0.65 * np.sin(np.pi * x) ** 2)
    van("tao", 0.6 * wr + 0.35 * ww + 0.5 * np.exp(-((x - 0.5) / 0.05) ** 2), 2.6)


# ---------- Ảnh lá ----------

def colonize(n, inside, root, seed, count=2600, grow=6.0, kill=11.0, reach=70.0):
    """Mạng gân mọc kiểu tranh chỗ (space colonization): trả [(điểm, cha)]."""
    g = np.random.default_rng(seed)
    q = g.uniform(0, n, (count * 4, 2))
    q = q[inside(q)][:count]
    nodes = [np.array(root, float)]
    par = [-1]
    for _ in range(900):
        if len(q) == 0:
            break
        P = np.array(nodes)
        d, i = cKDTree(P).query(q)
        ok = d < reach
        if not ok.any():
            j = int(np.argmin(d))
            ok = np.zeros(len(q), bool)
            ok[j] = True
        acc = {}
        for a, b in zip(q[ok], i[ok]):
            v = a - P[b]
            acc.setdefault(int(b), []).append(v / max(np.linalg.norm(v), 1e-6))
        new = 0
        for b, vs in acc.items():
            v = np.sum(vs, 0)
            l = np.linalg.norm(v)
            if l < 1e-3:
                continue
            w = P[b] + v / l * grow
            nodes.append(w)
            par.append(b)
            new += 1
        d, _ = cKDTree(np.array(nodes)).query(q)
        q = q[d > kill]
        if new == 0:
            break
    return np.array(nodes), np.array(par)


def weight(par, n):
    w = np.zeros(n)
    kids = np.zeros(n, int)
    for i in range(n - 1, 0, -1):
        if kids[i] == 0:
            w[i] = 1
        w[par[i]] += w[i]
        kids[par[i]] += 1
    return np.maximum(w, 1)


def draw_net(n, nodes, par, wd, ss=2):
    im = Image.new("L", (n * ss, n * ss), 0)
    d = ImageDraw.Draw(im)
    for i in range(1, len(nodes)):
        a, b = nodes[i] * ss, nodes[par[i]] * ss
        w = wd[i] * ss
        d.line([tuple(a), tuple(b)], fill=255, width=max(1, int(round(w))))
        d.ellipse([a[0] - w / 2, a[1] - w / 2, a[0] + w / 2, a[1] + w / 2], fill=255)
    return np.asarray(im.resize((n, n), Image.LANCZOS), np.float32) / 255


def fan(n, seed, count, kill, thin, mesh):
    c = np.array([n * 0.5, n * 0.47])
    g = np.random.default_rng(seed)
    ph = g.uniform(0, 6, 4)

    def inside(q):
        v = (q - c) / (n * 0.46)
        a = np.arctan2(v[:, 1], v[:, 0])
        r = np.hypot(v[:, 0], v[:, 1] * 0.98)
        lim = 0.90 + 0.05 * np.sin(a * 3 + ph[0]) + 0.05 * np.sin(a * 7 + ph[1]) + 0.03 * np.sin(a * 13 + ph[2])
        cut = np.sin(a * 5 + ph[3]) > 0.96
        return (r < lim) & ~(cut & (r > 0.6))
    nodes, par = colonize(n, inside, [n * 0.5, n * 0.985], seed, count, n / 170, kill, n * 0.09)
    w = weight(par, len(nodes))
    wd = thin * (0.9 + 0.55 * np.log(w))
    a = draw_net(n, nodes, par, wd)
    if mesh:
        # Mắt lưới nhỏ nối các gân (cạnh Voronoi kéo dài theo hướng toả từ gốc), chỉ ở sát gân cho mép quạt tơi tự nhiên.
        yy, xx = np.meshgrid(np.arange(n) + 0.5, np.arange(n) + 0.5, indexing="ij")
        dx, dy = xx - n * 0.5, yy - n * 0.985
        rr, aa = np.hypot(dx, dy), np.arctan2(dx, -dy)
        U = np.stack([aa * n * 0.52, rr * 0.42], -1).reshape(-1, 2)
        q = np.random.default_rng(seed + 1).uniform([-n * 0.9, 0], [n * 0.9, n * 0.5], (int(n * 1.8 * n * 0.5 / 62), 2))
        for _ in range(6):
            d2, i2 = cKDTree(q).query(q, 6)
            v = (q[:, None] - q[i2[:, 1:]]) / np.maximum(d2[:, 1:, None], 1e-3) ** 2
            q = q + v.sum(1) * 6.0
        d2, _ = cKDTree(q).query(U, 2)
        edge = np.clip(1.75 - (d2[:, 1] - d2[:, 0]).reshape(n, n), 0, 1)
        near = ndimage.distance_transform_edt(a < 0.4)
        net = edge * np.clip((n * 0.026 - near) / 6, 0, 1) * inside(np.stack([xx, yy], -1).reshape(-1, 2)).reshape(n, n)
        a = np.maximum(a, net)
    return a


def fucus(n, seed, w0, split, ang, depth, blad):
    """Tảo nâu / tảo đỏ: phiến dẹt chẻ đôi nhiều lần, có phao khí."""
    g = np.random.default_rng(seed)
    ss = 2
    im = Image.new("L", (n * ss, n * ss), 0)
    rib = Image.new("L", (n * ss, n * ss), 0)
    d, dr = ImageDraw.Draw(im), ImageDraw.Draw(rib)

    def go(p, a, w, k):
        L = n * split * g.uniform(0.8, 1.2) * (0.92 ** k)
        for j in range(8):
            q = p + np.array([np.sin(a), -np.cos(a)]) * L / 8
            q = np.clip(q, w * 0.8, n - w * 0.8)
            d.line([tuple(p * ss), tuple(q * ss)], fill=255, width=int(w * ss))
            d.ellipse([(q[0] - w / 2) * ss, (q[1] - w / 2) * ss, (q[0] + w / 2) * ss, (q[1] + w / 2) * ss], fill=255)
            dr.line([tuple(p * ss), tuple(q * ss)], fill=255, width=max(2, int(w * 0.16 * ss)))
            p = q
            a += g.normal(0, 0.05) - a * 0.03
            if blad and k > 1 and j == 5 and g.random() < 0.55:
                for sx in (-1, 1):
                    c = p + np.array([np.cos(a), np.sin(a)]) * sx * w * 0.42
                    d.ellipse([(c[0] - w * 0.5) * ss, (c[1] - w * 0.62) * ss, (c[0] + w * 0.5) * ss, (c[1] + w * 0.62) * ss], fill=255)
        if k < depth:
            s = g.uniform(0.75, 1.15) * ang
            go(p, a - s, w * 0.88, k + 1)
            go(p, a + s, w * 0.88, k + 1)
        else:
            d.ellipse([(p[0] - w * 0.62) * ss, (p[1] - w * 0.95) * ss, (p[0] + w * 0.62) * ss, (p[1] + w * 0.5) * ss], fill=255)
    for i in range(3):
        go(np.array([n * 0.5, n * 0.99]), (i - 1) * 0.32 + g.normal(0, 0.05), w0 * n, 0)
    f = lambda x: np.asarray(x.resize((n, n), Image.LANCZOS), np.float32) / 255
    return f(im), f(rib)


def make_la():
    n = 1024
    C, N = np.zeros((2 * n, 2 * n, 4), np.float32), np.zeros((2 * n, 2 * n, 3), np.float32)
    cells = []
    a = fan(n, 3, 2600, 17, 1.5, True)
    cells.append((a, 0.62 + 0.30 * ndimage.gaussian_filter(a, 6) + 0.12 * fbm(n, 12, 3, 1)))
    a = fan(n, 8, 4200, 12.5, 2.3, False)
    cells.append((a, 0.66 + 0.25 * ndimage.gaussian_filter(a, 5) + 0.14 * fbm(n, 12, 3, 2)))
    for sd, w0, sp, an, dp, bl in ((5, 0.030, 0.20, 0.30, 4, True), (11, 0.024, 0.17, 0.42, 4, False)):
        a, rb = fucus(n, sd, w0, sp, an, dp, bl)
        dist = ndimage.distance_transform_edt(a > 0.5)
        cells.append((a, 0.60 + 0.20 * np.clip(dist / 10, 0, 1) + 0.16 * rb + 0.16 * fbm(n, 24, 3, sd)))
    for i, (al, lum) in enumerate(cells):
        x, y = (i % 2) * n, (i // 2) * n
        m = (al > 0.05)[..., None].astype(np.float32)
        lum = nc.fill_holes(np.repeat(lum[..., None], 3, 2).astype(np.float32), m)[..., 0]
        h = ndimage.gaussian_filter(np.sqrt(np.clip(ndimage.distance_transform_edt(al > 0.45), 0, 14)), 0.8)
        nn = nor(h, 0.55)
        C[y:y + n, x:x + n, :3] = np.clip(lum, 0, 1)[..., None]
        C[y:y + n, x:x + n, 3] = al
        N[y:y + n, x:x + n] = nn * 0.5 + 0.5
        print("lá", i, "phủ", round(float((al > 0.5).mean()), 3))
    nc.save_img(C, os.path.join(OUT, "la_c.webp"), 88)
    nc.save_img(N, os.path.join(OUT, "la_n.jpg"), 88)


# ---------- Lớp phủ đá chìm ----------

def tex(i, k, size):
    d = os.path.join(RAW, "tex_" + i)
    f = [x for x in os.listdir(d) if x.startswith(k + ".") and x[-4:] in (".jpg", ".png")][0]
    return nc.load_img(os.path.join(d, f), "RGB" if k in ("diff", "nor", "arm") else "L", size)


def make_phu():
    """Đá chìm lâu năm: nền rạn sần (coral_fort_wall_02), thảm tảo nâu xanh ở chỗ lồi, mảng tảo san hô hồng, đốm bọt biển."""
    n = 1024
    base = nc.srgb_to_lin(tex("coral_fort_wall_02", "diff", n))
    lum = base @ [0.3, 0.5, 0.2]
    lum = lum / ndimage.gaussian_filter(lum, 90, mode=W)
    h = tex("coral_fort_wall_02", "disp", n)
    h = (h - h.min()) / (h.max() - h.min())
    N = tex("coral_fort_wall_02", "nor", n) * 2 - 1
    moss = nc.srgb_to_lin(tex("mossy_rock", "diff", n))
    ml = moss @ [0.3, 0.5, 0.2]
    ml = ml / ndimage.gaussian_filter(ml, 90, mode=W)
    f1, f2, f3, f4 = fbm(n, 4, 5, 21), fbm(n, 5, 5, 22), fbm(n, 9, 4, 23), fbm(n, 40, 3, 24)
    st = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)
    col = np.array([0.155, 0.135, 0.100]) * lum[..., None]
    turf = np.array([0.085, 0.088, 0.036]) * (0.45 + 0.55 * ml[..., None]) * (0.8 + 0.4 * st(f4, -0.8, 0.8))[..., None]
    k = st(f1 + 0.35 * (h - 0.5) + 0.2 * f4, -0.15, 0.25)[..., None]
    col = col * (1 - 0.85 * k) + turf * 0.85 * k
    pink = np.array([0.190, 0.092, 0.100]) * (0.65 + 0.5 * lum[..., None])
    k = (st(f2 + 0.10 * f4, 0.28, 0.42) * (0.75 + 0.25 * st(h, 0.2, 0.6)))[..., None]
    col = col * (1 - 0.7 * k) + pink * 0.7 * k
    pale = np.array([0.30, 0.27, 0.21]) * lum[..., None]
    k = (st(f3, 0.62, 0.78))[..., None]
    col = col * (1 - 0.6 * k) + pale * 0.6 * k
    sp = st(fbm(n, 9, 3, 31) + 0.30 * f4 + 0.3 * (h - 0.5), 0.92, 1.12)
    pr = np.clip(dots(n, 5200, 33, 3)[0] / 0.5, 0.35, 1)
    col = col * (1 - sp[..., None] * 0.7) + np.array([0.27, 0.115, 0.050]) * (pr * (0.6 + 0.4 * lum))[..., None] * sp[..., None] * 0.7
    h2 = np.clip(0.8 * h + 0.16 * st(f1, -0.2, 0.3) + 0.10 * sp + 0.05 * f4, 0, 1)
    d, d2, a, r = dots(n, 900, 41, 3)
    bar = np.clip(1 - d / 0.42, 0, 1) * (r > 0.55) * st(f3, 0.15, 0.5)
    h2 = np.clip(h2 + bar * 0.14, 0, 1)
    col = col * (1 - 0.7 * (bar > 0.12)[..., None]) + np.array([0.34, 0.31, 0.26]) * (0.45 + bar * (d > 0.11) - 0.25 * (d < 0.11))[..., None] * 0.7 * (bar > 0.12)[..., None]
    e = nor(ndimage.gaussian_filter(0.16 * st(f1, -0.2, 0.3) + 0.12 * sp + 0.16 * bar + 0.05 * f4, 0.8, mode=W), 14.0)
    N = N + e * [1, 1, 0]
    N /= np.linalg.norm(N, axis=-1, keepdims=True)
    nc.save_img(np.concatenate([nc.lin_to_srgb(col), h2[..., None]], -1), os.path.join(OUT, "phu_c.webp"), 90)
    nc.save_img(np.concatenate([N[..., :2] * 0.5 + 0.5, np.full((n, n, 1), 0.92)], -1), os.path.join(OUT, "phu_n.jpg"), 90)
    print("phủ: màu trung bình", col.mean((0, 1)).round(3))


def make_cat():
    """Gân cát do sóng (R, G pháp tuyến, B độ cao) và nền vụn san hô (coral_mud_01)."""
    n = 1024
    # Gân cát: sọc tự sinh lặp liền mép (Swift–Hohenberg kéo một chiều), uốn lượn, đỉnh nhọn hơn đáy, có chỗ chẻ nhánh như thật.
    u = swift(n, 17, 5, 150, 0.42)
    u = ndimage.map_coordinates(u, [(np.arange(n)[:, None] + 26 * fbm(n, 3, 2, 51)) , (np.arange(n)[None, :] + 14 * fbm(n, 3, 2, 54))], order=1, mode="grid-wrap")
    r = np.clip(0.5 + 0.55 * u / np.percentile(u, 97), 0, 1)
    h = r ** 1.6 * (0.80 + 0.20 * fbm(n, 6, 2, 52)) + 0.04 * fbm(n, 90, 2, 53)
    van("gan_cat", ndimage.gaussian_filter(h, 1.2, mode=W), 6.5)
    c = nc.srgb_to_lin(tex("coral_mud_01", "diff", n))
    lum = c @ [0.3, 0.5, 0.2]
    avg = c.mean((0, 1))
    c = c * 0.35 + lum[..., None] * np.array([1.02, 1.0, 0.92]) * 0.65
    d = tex("coral_mud_01", "disp", n)
    d = (d - d.min()) / (d.max() - d.min())
    c = c / c.mean() * 0.30
    nc.save_img(np.concatenate([nc.lin_to_srgb(np.clip(c, 0, 1)), d[..., None]], -1), os.path.join(OUT, "vun_c.webp"), 88)
    N = tex("coral_mud_01", "nor", n)
    nc.save_img(np.concatenate([N[..., :2], np.full((n, n, 1), 0.95)], -1), os.path.join(OUT, "vun_n.jpg"), 88)


def make_nen():
    """Ảnh nền chiếu ba mặt cho đồ dựng bằng code: tường đá san hô của đồn, gỗ xác tàu (màu + độ cao, pháp tuyến + nhám)."""
    for name, src in (("tuong", "coral_stone_wall"), ("go", "moss_wood")):
        c = nc.srgb_to_lin(tex(src, "diff", 1024))
        d = tex(src, "disp", 1024)
        d = np.clip((d - np.percentile(d, 1)) / (np.percentile(d, 99) - np.percentile(d, 1)), 0, 1)
        nc.save_img(np.concatenate([nc.lin_to_srgb(np.clip(c, 0, 1)), d[..., None]], -1), os.path.join(OUT, name + "_c.webp"), 86)
        N = tex(src, "nor", 1024)
        A = tex(src, "arm", 1024)
        nc.save_img(np.concatenate([N[..., :2], A[..., 1:2]], -1), os.path.join(OUT, name + "_n.jpg"), 86)
        print(name, "màu trung bình tuyến tính", np.round(c.mean((0, 1)), 3))


def make_nang():
    """Vân nắng dưới đáy (caustic): bắn tia sáng qua một mặt nước gợn sóng lặp liền mép rồi đếm chỗ tia tụ.
    R = nét (nước nông 1–4 m), G = nhoè (sâu hơn)."""
    n = 512
    g = np.random.default_rng(77)
    m = 2048
    y, x = np.meshgrid((np.arange(m) + 0.5) / m, (np.arange(m) + 0.5) / m, indexing="ij")
    gx, gy = np.zeros((m, m)), np.zeros((m, m))
    for _ in range(46):
        k = np.array([g.integers(-9, 10), g.integers(-9, 10)], float)
        l = np.hypot(*k)
        if l < 2.0:
            continue
        a = g.uniform(0.5, 1.0) / l ** 1.75
        ph = 2 * np.pi * (k[0] * x + k[1] * y) + g.uniform(0, 6.28)
        gx += -a * k[0] * np.sin(ph) * l * 0.16
        gy += -a * k[1] * np.sin(ph) * l * 0.16
    s = np.sqrt((gx ** 2 + gy ** 2).mean())
    out = []
    for f, bl in ((0.020, 0.7), (0.034, 3.0)):
        px, py = (x + gx / s * f) % 1.0, (y + gy / s * f) % 1.0
        h = np.histogram2d((py * n).ravel(), (px * n).ravel(), bins=n, range=[[0, n], [0, n]])[0]
        h = ndimage.gaussian_filter(h, bl, mode=W)
        h = h / h.mean()
        out.append(np.clip((h - 0.55) / 3.4, 0, 1) ** 0.85)
        print("vân nắng: trung bình", round(float(out[-1].mean()), 3), "đỉnh", round(float(h.max()), 1))
    nc.save_img(np.stack([out[0], out[1], out[0] * 0], -1), os.path.join(OUT, "van_nang.png"))


if __name__ == "__main__":
    A = sys.argv[1:] or ["van", "la", "phu", "cat", "nen", "nang"]
    for a in A:
        globals()["make_" + a]()
