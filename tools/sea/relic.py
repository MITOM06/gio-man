"""Vật chìm dấu vết con người (ROADMAP AM3): giảm lưới mô hình CC0 của Poly Haven + dựng cột, tường đồn, tháp canh, ống đá, chuông lặn,
sườn tàu, neo, cột buồm gãy bằng khối SDF / ống.
Dùng: python -I tools/sea/relic.py [tên ...] rồi chạy tools/sea/build_res.gd.
Vật quét: <tên>.bin + <tên>_c.webp (màu, alpha = AO) + <tên>_n.jpg (pháp tuyến xy, nhám). Vật dựng: phủ ảnh ba mặt trong shader, màu đỉnh R = AO,
G = bùn cát đọng, B = lệch sắc, A = chất liệu phụ (1 = gỗ / kim loại khác, tuỳ vật). Vật nào cần va chạm thì kèm <tên>_col + <tên>_so (cầu đặc)."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sdf import BIN, OUT, Field, Noise, Soup, nc, save, tris_ok
from rockform import spheres, spots, rough
from coral import rot, unit

R = lambda s: np.random.default_rng(s)

# tên -> (mô hình, chọn nút, số tam giác, cỡ ảnh, hệ số cỡ)
SCAN = {
    "v_phao": ("cannon_01", lambda n: "ball" not in n, 4200, 1024, 1.15), "v_nong": ("cannon_01", lambda n: "barrel" in n, 1300, 1024, 1.25),
    "v_thung": ("wine_barrel_01", None, 1500, 1024, 1.0), "v_hom_a": ("wooden_crate_01", None, 1500, 1024, 1.15), "v_hom_b": ("wooden_crate_02", None, 1500, 1024, 1.0),
    "v_thung_vo": ("wooden_barrels_01", lambda n: "piece" in n, 2600, 1024, 1.0), "v_ban": ("marble_bust_01", None, 3000, 1024, 3.3),
    "v_ngua": ("horse_statue_01", None, 4200, 1024, 13.0), "v_vua": ("gothic_statue", None, 4200, 1024, 1.55),
    "v_chum": ("ceramic_pot", None, 1200, 512, 1.5), "v_binh": ("planter_pot_clay", None, 900, 512, 2.0), "v_oc": ("lambis_shell", None, 1100, 512, 1.5),
    "v_ruong": ("treasure_chest", None, 4200, 1024, 1.0), "v_ruong_mo": ("treasure_chest", None, 4200, 1024, 1.0),
}


def scan(name):
    mid, pick, tris, size, k = SCAN[name]
    g = nc.Gltf(mid)
    V, N, U, F, M = [], [], [], [], []
    o = 0
    for nm, parts in g.nodes():
        if pick and not pick(nm):
            continue
        for m, v, n, uv, f in parts:
            v, n = v.astype(np.float64), n.astype(np.float64)
            if name == "v_ruong_mo" and "lid" in nm:
                h = np.array([0, 0.42, -0.25])
                q = rot([1, 0, 0], -1.75)
                v, n = (v - h) @ q.T + h, n @ q.T
            V.append(v); N.append(n); U.append(uv % 1.0001); F.append(f.astype(np.int64) + o)
            M.append(np.full(len(f), m))
            o += len(v)
    v, n, uv, f = np.concatenate(V), np.concatenate(N), np.concatenate(U), np.concatenate(F)
    if name == "v_nong":       # nòng rời: tâm về gốc, nằm ngang theo z
        v = v - [0, 0.60, 0.5]
    c = (v.min(0) + v.max(0)) / 2
    v = (v - ([0, 0, 0] if name == "v_nong" else [c[0], v[:, 1].min(), c[2]])) * k
    ms = sorted(set(np.concatenate(M)))
    v2, f2, n2, uv2 = nc.weld(v.astype(np.float32), f, n.astype(np.float32), uv.astype(np.float32))
    a = nc.simplify(v2, f2, uv2, n2, tris, 0.6, 0.25)
    v, n, uv, f = a
    save(name, tris_ok({"v": v, "n": n, "uv": uv, "f": f, "c": np.tile([1.0, 0, 0.5, 0], (len(v), 1)).astype(np.float32)}))
    if name in ("v_nong", "v_ruong_mo"):
        return                 # dùng chung ảnh với v_phao / v_ruong
    info = g.mat_info(ms[0])
    col = nc.load_img(info["color"], "RGB", size)
    ao = np.ones(col.shape[:2] + (1,), np.float32)
    ro = np.full(col.shape[:2] + (1,), 0.8, np.float32)
    if info["arm"]:
        arm = nc.load_img(info["arm"], "RGB", size)
        ro = arm[..., 1:2]
        ao = arm[..., :1] if arm[..., 0].mean() > 0.3 else ao
    nr = nc.load_img(info["normal"], "RGB", size) if info["normal"] else np.tile(np.array([0.5, 0.5, 1.0], np.float32), col.shape[:2] + (1,))
    nc.save_img(np.concatenate([col, ao], -1), os.path.join(OUT, name + "_c.webp"), 86)
    nc.save_img(np.concatenate([nr[..., :2], ro], -1), os.path.join(OUT, name + "_n.jpg"), 86)


def put(name, F, tris, col, seed, reach=0.6, spot=0.45, keep=0, hue=None, balls=20):
    m = F.build(tris, reach, keep=keep, nw=0.5)
    v, n = m["v"], m["n"]
    ns = Noise(seed + 1)
    m["c"] = np.stack([m["ao"], np.clip((n[:, 1] - 0.55) * 2.4, 0, 1), 0.5 + 0.5 * ns(v, 0.9, 2), np.zeros(len(v)) if hue is None else hue(v)], 1)
    save(name, tris_ok(m))
    solid(name, F, col, seed, reach, spot, keep, m, balls)


def solid(name, F, col, seed, reach, spot, keep, m, balls=20):
    c = F.build(col, reach, keep=keep, nw=0.05)
    c["c"] = np.zeros((len(c["v"]), 4), np.float32)
    save(name + "_col", tris_ok(c))
    sp, ba = spots(m, seed, spot), spheres(F, balls, 0.22)
    with open(os.path.join(BIN, name + "_so.dat"), "wb") as o:
        o.write(struct.pack("<II", len(sp), len(ba)))
        o.write(sp.astype("<f4").tobytes())
        o.write(ba.astype("<f4").tobytes())
    print("   chỗ mọc", len(sp), "cầu", len(ba))


def box(F, c, h, k=0.0, q=None, bev=0.04):
    """Hộp tâm c, nửa cạnh h, xoay q, cạnh bo bev."""
    c, h = np.array(c, float), np.array(h, float)
    q = np.eye(3) if q is None else q
    e = np.abs(q) @ h

    def f(p):
        a = np.abs((p - c) @ q) - h + bev
        return np.linalg.norm(np.maximum(a, 0), axis=-1) + np.minimum(a.max(-1), 0) - bev
    F.add(f, c - e - F.step * 3, c + e + F.step * 3, k)


def drum(F, a, b, r0, r1, flutes=0, k=0.0):
    """Trống cột a -> b, có rãnh dọc."""
    a, b = np.array(a, float), np.array(b, float)
    L = np.linalg.norm(b - a)
    d = (b - a) / L
    u = unit(np.cross(d, [0.31, 0.2, 0.9]))
    w = np.cross(d, u)

    def f(p):
        q = p - a
        t = q @ d
        x, y = q @ u, q @ w
        r = np.hypot(x, y)
        rr = r0 + (r1 - r0) * np.clip(t / L, 0, 1)
        if flutes:
            rr = rr - 0.055 * r0 * (0.5 + 0.5 * np.cos(np.arctan2(y, x) * flutes)) ** 0.7
        return np.maximum((r - rr) * 0.9, np.abs(t - L / 2) - L / 2)
    m = max(r0, r1) + 0.1
    F.add(f, np.minimum(a, b) - m, np.maximum(a, b) + m, k)


def chip(F, seed, a=0.05, f=2.2, broke=None):
    """Mẻ cạnh, mòn; broke(p) = mặt gãy lởm chởm."""
    ns = Noise(seed)
    p = F.pts()
    F.d += (a * np.clip(ns(p, f, 3), -0.4, 1) + a * 0.7 * np.clip(np.abs(ns(p, f * 0.45, 2)) - 0.25, 0, 1)).astype(np.float32)
    if broke is not None:
        F.d = np.maximum(F.d, broke(p, ns).astype(np.float32))


def v_cot(name, seed, h):
    """Cột đá có rãnh còn đứng, gãy ngang; bệ vuông."""
    F = Field([-1.0, -0.4, -1.0], [1.0, h + 0.3, 1.0], 0.045)
    box(F, [0, -0.1, 0], [0.78, 0.26, 0.78])
    drum(F, [0, 0.14, 0], [0, 0.36, 0], 0.66, 0.60)
    y = 0.36
    g = R(seed)
    while y < h:
        e = min(y + 1.05, h + 0.3)
        o = g.normal(0, 0.025, 2)
        drum(F, [o[0], y, o[1]], [o[0], e - 0.02, o[1]], 0.52 - 0.02 * y, 0.52 - 0.02 * e, 18)
        y = e
    chip(F, seed, 0.05, 2.0, lambda p, ns: (p[..., 1] - h + 0.45 + 0.5 * p[..., 0] + 0.35 * ns(p, 1.6, 2)) * 0.7)
    put(name, F, 3200, 260, seed, 0.5)


def v_cot_nga(name, seed):
    """Cột đổ: ba trống cột nằm lệch nhau và đầu cột."""
    F = Field([-3.2, -0.7, -1.3], [3.6, 1.2, 1.4], 0.05)
    g = R(seed)
    x = -2.9
    for i, L in enumerate((1.5, 1.2, 1.35)):
        a = g.uniform(-0.18, 0.18)
        d = np.array([np.cos(a), g.uniform(-0.05, 0.03), np.sin(a)])
        c = np.array([x, 0.32, g.uniform(-0.25, 0.25)])
        drum(F, c, c + d * L, 0.50 - i * 0.02, 0.49 - i * 0.02, 18)
        x += L + g.uniform(0.15, 0.32)
    q = rot([0, 0, 1], 1.25) @ rot([0, 1, 0], 0.4)
    box(F, [2.35, 0.38, 0.35], [0.62, 0.13, 0.62], 0, q)
    drum(F, np.array([2.35, 0.38, 0.35]) + q @ [0, -0.42, 0], np.array([2.35, 0.38, 0.35]) + q @ [0, -0.1, 0], 0.46, 0.62)
    chip(F, seed, 0.05, 2.0)
    put(name, F, 3400, 420, seed, 0.5)


def v_tuong(name, seed, L=6.4, H=3.4, T=1.15, port=True):
    """Đoạn tường đồn đá: đỉnh gãy bậc, một lỗ châu mai loe, chân tường chìm cát."""
    F = Field([-L / 2 - 0.4, -0.8, -T], [L / 2 + 0.4, H + 0.5, T], 0.07)
    box(F, [0, H / 2 - 0.3, 0], [L / 2, H / 2 + 0.3, T / 2])
    # Vỏ ngoài lồi lõm theo từng viên
    p = F.pts()
    ns = Noise(seed + 3)
    row = np.floor(p[..., 1] / 0.42)
    sh = (row % 2) * 0.35
    cx = np.floor((p[..., 0] + sh) / 0.7)
    fx = np.abs(((p[..., 0] + sh) / 0.7) % 1 - 0.5) * 2
    fy = np.abs((p[..., 1] / 0.42) % 1 - 0.5) * 2
    rnd = ns(np.stack([cx * 3.7, row * 5.3, np.sign(p[..., 2]) * 2.0], -1), 1.0)
    F.d += (0.05 * np.maximum(fx ** 8, fy ** 8) + 0.05 * rnd).astype(np.float32)
    if port:
        F.cut(lambda p: np.maximum(np.abs(p[..., 0] - 0.4) - 0.42 - 0.35 * np.clip(p[..., 2] / T + 0.5, 0, 1), np.abs(p[..., 1] - 1.55) - 0.40), [-1.6, 0.7, -T], [2.2, 2.4, T])
    chip(F, seed, 0.06, 1.6, lambda p, ns: (p[..., 1] - H + 0.25 + 1.5 * np.clip(np.abs(p[..., 0]) / (L / 2) - 0.35, 0, 1) ** 1.3 * (1.3 + 0.9 * np.sign(p[..., 0])) + 0.45 * ns(p * [1, 0.2, 0.3], 1.1, 2)) * 0.6)
    put(name, F, 4200, 420, seed, 0.7, 0.6)


def v_thap_canh(name, seed):
    """Tháp canh góc đồn (garita): trụ rỗng tròn, cửa vòm, khe bắn, mái chóp mẻ một mảng. Chui lọt người."""
    F = Field([-1.9, -0.9, -1.9], [1.9, 5.0, 1.9], 0.06)
    drum(F, [0, -0.7, 0], [0, 0.25, 0], 1.62, 1.62)
    drum(F, [0, 0.2, 0], [0, 3.05, 0], 1.42, 1.40)
    drum(F, [0, 2.95, 0], [0, 3.25, 0], 1.62, 1.62)
    F.add(lambda p: (np.hypot(p[..., 0], p[..., 2]) - 1.45 * np.clip(1 - (p[..., 1] - 3.2) / 1.5, 0, 1) ** 0.62) * 0.6 + np.maximum(3.2 - p[..., 1], 0), [-1.8, 3.1, -1.8], [1.8, 4.9, 1.8])
    F.ball([0, 4.72, 0], 0.17)
    F.cut(lambda p: np.maximum(np.hypot(p[..., 0], p[..., 2]) - 1.06, np.abs(p[..., 1] - 1.75) - 1.5), [-1.2, 0.2, -1.2], [1.2, 3.3, 1.2])
    F.cut(lambda p: np.minimum(np.maximum(np.maximum(np.abs(p[..., 0]) - 0.52, np.abs(p[..., 1] - 1.0) - 0.85), -p[..., 2]), np.maximum(np.hypot(p[..., 0], p[..., 1] - 1.85) - 0.52, -p[..., 2])), [-0.6, 0.1, 0], [0.6, 2.5, 1.9])
    for a in (1.9, 3.14, 4.38):
        d = np.array([np.sin(a), 0, np.cos(a)])
        s = np.array([d[2], 0, -d[0]])
        F.cut(lambda p, d=d, s=s: np.maximum(np.maximum(np.abs(p @ s) - 0.10, np.abs(p[..., 1] - 1.7) - 0.42), 0.6 - p @ d), [-1.9, 1.2, -1.9], [1.9, 2.2, 1.9])
    chip(F, seed, 0.06, 1.8, lambda p, ns: -(np.linalg.norm(p - np.array([-1.25, 3.7, 0.9]), axis=-1) - 0.95 - 0.25 * ns(p, 1.8, 2)))
    put(name, F, 5200, 900, seed, 0.6, 0.5)


def v_cong(name, seed):
    """Cổng vòm đá còn đứng, vai gãy."""
    F = Field([-3.4, -0.7, -0.9], [3.4, 5.2, 0.9], 0.07)
    for sx in (-1, 1):
        box(F, [sx * 1.95, 1.0, 0], [0.62, 1.75, 0.55])
        box(F, [sx * 1.95, 2.72, 0], [0.74, 0.12, 0.66])
    F.add(lambda p: np.maximum(np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1] - 2.75) - 1.72) - 0.40, 2.7 - p[..., 1]), np.abs(p[..., 2]) - 0.5), [-2.4, 2.6, -0.7], [2.4, 5.0, 0.7])
    box(F, [-2.3, 3.5, 0], [0.5, 0.75, 0.45])
    p = F.pts()
    a = np.arctan2(p[..., 1] - 2.75, p[..., 0])
    F.d += (0.045 * (np.abs(((a / 0.29) % 1) - 0.5) * 2) ** 10 * (p[..., 1] > 2.8) + 0.045 * (np.abs((p[..., 1] / 0.55) % 1 - 0.5) * 2) ** 10 * (p[..., 1] <= 2.8)).astype(np.float32)
    chip(F, seed, 0.06, 1.8)
    put(name, F, 3600, 520, seed, 0.6, 0.5)


def v_ong(name, seed):
    """Đường ống đá dẫn nước: năm đốt loe đầu nối nhau trên bệ kê, một đốt trật khớp, lòng rỗng."""
    g = R(seed)
    F = Field([-4.4, -0.6, -1.0], [4.4, 1.35, 1.0], 0.055)
    G = Field(F.lo, F.lo + (F.n - 1) * F.step, F.step)
    x = -4.2
    for i in range(5):
        o = np.array([0, 0.45, 0.0]) + (np.array([0, -0.18, 0.38]) if i == 3 else g.normal(0, 0.025, 3))
        a, b = np.array([x, 0, 0]) + o, np.array([x + 1.58, 0, 0]) + o
        if i == 3:
            b = b + [0, -0.08, 0.22]
        drum(F, a, b, 0.40, 0.40)
        drum(F, a, a + (b - a) * 0.13, 0.49, 0.49)
        d = b - a
        G.capsule(a - d * 0.05, b + d * 0.05, 0.285, 0.285, 0.0)
        if i != 3:
            box(F, [x + 0.8, -0.12, 0], [0.24, 0.30, 0.52])
        x += 1.72
    F.d = np.maximum(F.d, -G.d)
    chip(F, seed, 0.045, 2.2)
    put(name, F, 4200, 520, seed, 0.45)


def beam(s, pts, w, h, c, up=(0, 1, 0), uvk=1.0, tilt=None):
    """Thanh gỗ tiết diện w x h uốn theo đường điểm."""
    pts = np.asarray(pts, float)
    T = np.gradient(pts, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    up = np.broadcast_to(np.asarray(up, float), pts.shape)
    S = np.cross(T, up)
    S /= np.maximum(np.linalg.norm(S, axis=1, keepdims=True), 1e-9)
    U = np.cross(S, T)
    w = np.broadcast_to(w, (len(pts),))[:, None]
    h = np.broadcast_to(h, (len(pts),))[:, None]
    cor = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]) * uvk
    c = np.broadcast_to(np.asarray(c, float), (len(pts), 4))
    for i in range(4):
        a, b = cor[i], cor[(i + 1) % 4]
        P = np.stack([pts + S * w / 2 * a[0] + U * h / 2 * a[1], pts + S * w / 2 * b[0] + U * h / 2 * b[1]], 1)
        s.grid(P, np.stack([np.stack([np.full(len(pts), i * 0.3), run], -1), np.stack([np.full(len(pts), i * 0.3 + 0.2), run], -1)], 1), np.stack([c, c], 1), flip=True)
    for e, sg in ((0, -1), (-1, 1)):
        q = [pts[e] + S[e] * w[e] / 2 * a[0] + U[e] * h[e] / 2 * a[1] for a in cor]
        f = [[0, 2, 1], [0, 3, 2]] if sg > 0 else [[0, 1, 2], [0, 2, 3]]
        s.add(q, np.tile(T[e] * sg, (4, 1)), np.array([[0, 0], [0.2, 0], [0.2, 0.2], [0, 0.2]]), np.stack([c[e]] * 4), f)


def hull_curve(z, L, B, D):
    """Sườn tàu tại z (-1..1): nửa rộng, độ cong đáy."""
    b = B / 2 * (1 - abs(z) ** 2.6) ** 0.8 * (0.92 if z < 0 else 1.0)
    a = np.linspace(0, 1, 11)
    x = b * np.sin(np.clip(a * 1.18, 0, 1) * np.pi / 2) ** 0.75
    y = D * a ** 1.55 + 0.55 * D * abs(z) ** 4 * (1 - a)
    return x, y


def v_suon(name, seed, L=15.0, B=4.6, D=2.9, planks=0.35):
    """Bộ sườn tàu trơ: sống tàu, sống mũi cong, sườn hai bên cao thấp gãy lởm chởm, còn dính vài dải ván."""
    g = R(seed)
    s = Soup()
    ns = Noise(seed)
    cc = lambda k=1.0: np.array([0.85, 0.2, g.uniform(0.2, 0.8), 0]) * [k, 1, 1, 1]
    zs = np.linspace(-1, 1, 19)
    beam(s, [[0, 0.05 + 0.5 * D * max(abs(z) - 0.86, 0) * 4 * 0.4, z * L / 2] for z in zs], 0.30, 0.42, cc())
    beam(s, [[0, 0.05 + D * 1.35 * t ** 1.3, L / 2 * (0.97 + 0.17 * np.sin(t * 1.9))] for t in np.linspace(0, 1, 8)], 0.28, 0.36, cc(), (0, 0, 1))
    beam(s, [[0, 0.05 + D * 0.72 * t, -L / 2 * (0.97 + 0.05 * t)] for t in np.linspace(0, 1, 5)], 0.26, 0.40, cc(), (0, 0, 1))
    n = 17
    keep = {}
    balls = []
    for i in range(n):
        z = -0.88 + 1.76 * i / (n - 1)
        x, y = hull_curve(z, L, B, D)
        for sx in (-1, 1):
            cut = np.clip(0.62 + 0.55 * ns(np.array([[z * 3.0, sx * 5.0, 1.0]]), 1.0)[0] + (0.15 if sx > 0 else -0.12), 0.22, 1.0)
            k = max(3, int(round(cut * 10)) + 1)
            keep[(i, sx)] = k
            P = np.stack([x[:k] * sx, y[:k] + 0.12, np.full(k, z * L / 2) + 0.06 * np.arange(k) * g.normal(0, 0.12)], 1)
            w = np.linspace(0.20, 0.13, k)
            beam(s, P, w, w * 1.15, cc(), (0, 0, 1))
            for q in P[2::2]:
                balls.append([*q, 0.28])
    for z in np.linspace(-0.95, 0.95, 9):
        balls.append([0, 0.1, z * L / 2, 0.35])
    # Dải ván còn bám ngoài sườn
    for sx in (-1, 1):
        for r in np.arange(1, 9):
            i = 0
            while i < n - 1:
                j = i
                while j < n - 1 and keep[(j, sx)] > r + 1 and keep[(j + 1, sx)] > r + 1 and g.random() < planks + 0.45:
                    j += 1
                if j - i >= 2 and g.random() < planks + 0.35 + (0.3 if r < 3 else 0):
                    P = []
                    for q in range(i, j + 1):
                        x, y = hull_curve(-0.88 + 1.76 * q / (n - 1), L, B, D)
                        t = r + 0.5
                        a = int(t)
                        P.append([sx * (x[a] + (x[min(a + 1, 10)] - x[a]) * (t - a) + 0.11), y[a] + (y[min(a + 1, 10)] - y[a]) * (t - a) + 0.10, (-0.88 + 1.76 * q / (n - 1)) * L / 2])
                    P = np.array(P)
                    e = unit(np.array([hull_curve(0, L, B, D)[0][r + 1] - hull_curve(0, L, B, D)[0][r], hull_curve(0, L, B, D)[1][r + 1] - hull_curve(0, L, B, D)[1][r], 0]) * [sx, 1, 1])
                    P[0, 2] -= g.uniform(0.1, 0.5)
                    P[-1, 2] += g.uniform(0.1, 0.5)
                    beam(s, P, 0.055, 0.27, cc(0.9), e)
                i = j + 1
    # Xà boong gãy, ván rơi trong lòng
    for i in range(7):
        a = g.uniform(-1, 1)
        c = np.array([g.uniform(-0.9, 0.9), 0.35, g.uniform(-0.4, 0.4) * L])
        d = np.array([np.cos(a), g.uniform(-0.1, 0.35), np.sin(a)]) * g.uniform(0.8, 1.6)
        beam(s, [c - d, c, c + d], 0.24 if i % 2 else 0.14, 0.05 if i % 2 else 0.14, cc())
    m = s.merged()
    save(name, tris_ok(m))
    # Va chạm: chính lưới sườn (thưa sẵn)
    save(name + "_col", tris_ok({"v": m["v"], "n": m["n"], "uv": m["uv"], "f": m["f"], "c": m["c"] * 0}))
    m["ao"] = np.ones(len(m["v"]))
    sp = spots(m, seed, 0.75)
    ba = np.array(balls, np.float32)
    with open(os.path.join(BIN, name + "_so.dat"), "wb") as o:
        o.write(struct.pack("<II", len(sp), len(ba)))
        o.write(sp.astype("<f4").tobytes())
        o.write(ba.astype("<f4").tobytes())
    print("   chỗ mọc", len(sp), "cầu", len(ba))


def small(name, s, balls, seed=1, spot=0.5):
    """Vật dựng bằng ống / thanh: lưới hình dùng luôn làm va chạm."""
    m = s.merged()
    save(name, tris_ok(m))
    save(name + "_col", tris_ok({"v": m["v"], "n": m["n"], "uv": m["uv"], "f": m["f"], "c": m["c"] * 0}))
    m["ao"] = np.ones(len(m["v"]))
    sp = spots(m, seed, spot)
    ba = np.array(balls, np.float32).reshape(-1, 4)
    with open(os.path.join(BIN, name + "_so.dat"), "wb") as o:
        o.write(struct.pack("<II", len(sp), len(ba)))
        o.write(sp.astype("<f4").tobytes())
        o.write(ba.astype("<f4").tobytes())


def v_chuong(name, seed):
    """Chuông lặn cũ (thế kỷ 17–18): thùng gỗ chóp cụt bọc đai sắt, vành chì, ghế trong, xích và móc treo, nằm nghiêng trên cát. A = 1: kim loại."""
    s = Soup()
    q = rot([1, 0, 0.3], 0.42)
    o = np.array([0, 0.45, 0])
    A = np.linspace(0, 2 * np.pi, 33)
    stave = 1 + 0.012 * np.sign(np.sin(A * 8))
    prof = [(-0.30, 1.16, 0.7), (0.0, 1.14, 0.9), (0.7, 1.04, 1), (1.4, 0.92, 1), (1.95, 0.80, 1), (2.02, 0.72, 0.9), (2.05, 0.02, 0.8)]
    ins = [(2.0, 0.02, 0.05), (1.95, 0.70, 0.08), (1.0, 0.90, 0.2), (0.0, 1.04, 0.45), (-0.30, 1.07, 0.7)]
    mk = lambda pr: np.stack([(np.stack([np.cos(A) * r * stave, np.full(33, y), np.sin(A) * r * stave], -1)) @ q.T + o for y, r, _ in pr])
    P = mk(prof)
    s.grid(P, np.stack([np.stack([A / 6.28 * 7, np.full(33, y)], -1) for y, r, a in prof]), np.stack([np.tile([a, 0.2, 0.5, 0], (33, 1)) for y, r, a in prof]), closed=True, flip=True)
    P = mk(ins)
    s.grid(P, np.stack([np.stack([A / 6.28 * 7, np.full(33, y)], -1) for y, r, a in ins]), np.stack([np.tile([a, 0, 0.5, 0], (33, 1)) for y, r, a in ins]), closed=True, flip=True)
    rim = [(-0.30, 1.16), (-0.36, 1.115), (-0.30, 1.07)]
    s.grid(np.stack([(np.stack([np.cos(A) * r, np.full(33, y), np.sin(A) * r], -1)) @ q.T + o for y, r in rim]), np.zeros((3, 33, 2)), np.tile([0.8, 0, 0.5, 1.0], (3, 33, 1)), closed=True)
    for y, r in ((-0.22, 1.18), (0.45, 1.10), (1.15, 0.985), (1.8, 0.855)):
        hoop = [(y - 0.06, r), (y - 0.06, r + 0.03), (y + 0.06, r + 0.022), (y + 0.06, r - 0.02)]
        s.grid(np.stack([(np.stack([np.cos(A) * rr, np.full(33, yy), np.sin(A) * rr], -1)) @ q.T + o for yy, rr in hoop]), np.zeros((4, 33, 2)), np.tile([0.9, 0, 0.5, 1.0], (4, 33, 1)), closed=True, flip=True)
    ring = [np.array([np.cos(a) * 0.17, 2.24 + np.sin(a) * 0.17, 0]) @ q.T + o for a in np.linspace(0, 2 * np.pi, 13)]
    s.tube(ring, 0.032, 6, (0.9, 0, 0.5, 1), cap=False)
    # Ba quả tạ chì treo quanh vành, xích rơi xuống cát
    for a in (0.6, 2.7, 4.8):
        c = np.array([np.cos(a) * 1.28, -0.12, np.sin(a) * 1.28]) @ q.T + o
        c[1] = max(c[1], 0.12)
        s.tube([c - [0, 0.16, 0], c - [0, 0.15, 0], c + [0, 0.10, 0], c + [0, 0.17, 0]], [0.02, 0.15, 0.13, 0.03], 9, (0.8, 0.3, 0.5, 1), cap=False)
    tip = np.array([0, 2.4, 0]) @ q.T + o
    g = R(seed)
    ch = [tip, tip + [0.1, -0.5, 0.5], tip + [0.2, -1.4, 0.9]]
    p = ch[-1].copy()
    p[1] = 0.05
    ch.append(p)
    for i in range(9):
        p = p + [0.32 * np.cos(i * 0.7), 0, 0.34 * np.sin(i * 0.5 + 0.6)]
        ch.append([p[0], 0.05, p[2]])
    ch = np.array(ch)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ch, axis=0), axis=1))])
    for i, t in enumerate(np.arange(0.1, L[-1], 0.17)):
        k = np.array([np.interp(t, L, ch[:, j]) for j in range(3)])
        d = unit(np.array([np.interp(t + 0.08, L, ch[:, j]) for j in range(3)]) - k)
        u = unit(np.cross(d, [0.2, 1, 0.1])) if i % 2 else unit(np.cross(d, np.cross(d, [0.2, 1, 0.1])))
        s.tube([k + d * 0.11 * np.cos(a) + u * 0.055 * np.sin(a) for a in np.linspace(0, 2 * np.pi, 9)], 0.017, 4, (0.8, 0, 0.5, 1), cap=False)
    ax = q @ np.array([0, 1.0, 0])
    small(name, s, [[*(o + ax * t), r] for t, r in ((0.1, 1.05), (0.7, 1.0), (1.3, 0.9), (1.8, 0.75))], seed, 0.4)


def v_neo(name, seed):
    """Neo sắt kiểu hải quân, thanh ngang gỗ (A = 0) còn lại sắt (A = 1); cắm nghiêng."""
    s = Soup()
    q = rot([0, 0, 1], 0.95)
    T = lambda p: q @ np.array(p, float) + [0, 0.45, 0]
    fe = (0.9, 0.1, 0.5, 1)
    s.tube([T([0, -0.55, 0]), T([0, 0.8, 0]), T([0, 2.5, 0])], [0.125, 0.10, 0.085], 9, fe, None, 1)
    arc = [T([np.sin(a) * 1.25, 0.72 - np.cos(a) * 1.27, 0]) for a in np.linspace(-1.12, 1.12, 13)]
    s.tube(arc, 0.055 + 0.07 * np.sin(np.linspace(0, np.pi, 13)), 8, fe, None, 1)
    for sx in (-1, 1):
        a = 1.02 * sx
        c = np.array([np.sin(a) * 1.18, 0.72 - np.cos(a) * 1.18, 0])
        d = np.array([np.sin(a), -np.cos(a), 0])
        t = np.array([np.cos(a) * sx, np.sin(a) * sx, 0])
        tri = [c + t * 0.36, c - t * 0.24 + [0, 0, 0.30], c - t * 0.24 - [0, 0, 0.30]]
        up = [T(x - d * 0.02) for x in tri]
        dn = [T(x + d * 0.05) for x in tri]
        n = unit(np.cross(up[1] - up[0], up[2] - up[0]))
        V = np.array(up + dn)
        F = [[0, 1, 2], [0, 2, 1], [3, 4, 5], [3, 5, 4]]
        s.add(np.concatenate([V, V]), np.concatenate([np.tile(n, (6, 1)), np.tile(-n, (6, 1))]), np.zeros((12, 2)), np.tile(fe, (12, 1)), [[0, 1, 2], [6, 8, 7], [3, 4, 5], [9, 11, 10]])
    wd = (0.9, 0.1, 0.5, 0)
    beam(s, [T([0, 2.25, z]) for z in (-1.35, -0.6, 0, 0.6, 1.35)], [0.12, 0.17, 0.2, 0.17, 0.12], [0.12, 0.17, 0.2, 0.17, 0.12], wd, q @ np.array([0, 1.0, 0]))
    for z in (-0.75, -0.25, 0.25, 0.75):
        beam(s, [T([0, 2.25, z - 0.03]), T([0, 2.25, z + 0.03])], 0.21, 0.21, fe, q @ np.array([0, 1.0, 0]))
    s.tube([T([0, 2.66 + 0.2 * np.cos(a), 0.2 * np.sin(a)]) for a in np.linspace(0, 2 * np.pi, 13)], 0.034, 6, fe, cap=False)
    small(name, s, [[*T([0, y, 0]), 0.3] for y in (-0.4, 0.3, 1.0, 1.7, 2.3)] + [[*T([x, 0.0, 0]), 0.3] for x in (-0.95, 0.95)], seed, 0.45)


def v_buom(name, seed):
    """Cột buồm gãy nằm trên cát: thân gỗ thuôn, chòi canh vỡ, xà ngang, dây chằng rủ (A = 1: dây, sắt)."""
    g = R(seed)
    s = Soup()
    wd = (0.9, 0.2, 0.5, 0)
    ax = lambda t: np.array([0.0, 0.32 + 0.75 * t, -4.4 + 9.0 * t])
    s.tube([ax(t) for t in np.linspace(0, 1, 9)], np.linspace(0.27, 0.17, 9), 12, wd, None, 1, cap=False)
    for i in range(9):
        a = i * 0.7
        c = ax(0) + np.array([np.cos(a), np.sin(a), 0]) * 0.19
        s.tube([c, c - [0, -0.02, g.uniform(0.15, 0.55)]], [0.07, 0.012], 4, wd, cap=False)
    m = ax(0.66)
    A = np.linspace(0, 4.4, 12)
    s.grid(np.stack([np.stack([m[0] + np.cos(A) * r, m[1] + np.sin(A) * r, np.full(12, m[2] + z)], -1) for r, z in ((0.2, 0.0), (0.85, 0.02), (0.85, 0.09), (0.2, 0.09))]), np.zeros((4, 12, 2)), np.tile(wd, (4, 12, 1)))
    beam(s, [[-2.6, 0.25, 1.4], [-0.4, 0.75, 1.0], [1.9, 0.42, 0.7]], [0.13, 0.19, 0.13], [0.13, 0.19, 0.13], wd)
    for i in range(6):
        t = 0.62 + 0.01 * i
        a = ax(t)
        e = np.array([(1 if i % 2 else -1) * g.uniform(0.9, 2.2), 0.04, a[2] + g.uniform(-2.6, 0.8)])
        k = (a + e) / 2 - [0, 0.35, 0]
        k[1] = max(k[1], 0.05)
        s.tube([a, (a + k) / 2 + [0, 0.02, 0], k, (k + e) / 2, e], 0.018, 4, (0.7, 0, 0.5, 1), cap=False)
    small(name, s, [[*ax(t), 0.32] for t in np.linspace(0, 1, 9)], seed, 0.6)


def v_binh_dai(name, seed):
    """Vò hai quai đáy nhọn (amphora)."""
    s = Soup()
    A = np.linspace(0, 2 * np.pi, 19)
    prof = [(0, 0.02), (0.05, 0.045), (0.14, 0.075), (0.34, 0.155), (0.55, 0.20), (0.70, 0.195), (0.79, 0.14), (0.84, 0.085), (0.98, 0.068), (1.04, 0.078), (1.06, 0.098), (1.10, 0.095), (1.10, 0.068), (0.95, 0.055), (0.80, 0.03)]
    ao = [0.6, 0.7, 0.8, 0.9, 1, 1, 0.95, 0.8, 0.9, 1, 1, 1, 0.5, 0.15, 0.04]
    s.grid(np.stack([np.stack([np.cos(A) * r, np.full(19, y), np.sin(A) * r], -1) for y, r in prof]), np.stack([np.stack([A / 6.28 * 2, np.full(19, y * 2)], -1) for y, r in prof]),
           np.stack([np.tile([a, 0, 0.5, 0], (19, 1)) for a in ao]), closed=True, flip=True)
    for sx in (-1, 1):
        s.tube([[sx * 0.06, 1.0, 0], [sx * 0.16, 1.02, 0], [sx * 0.21, 0.94, 0], [sx * 0.19, 0.82, 0], [sx * 0.15, 0.74, 0]], 0.02, 6, (0.9, 0, 0.5, 0), cap=False)
    save(name, tris_ok(s.merged()))


BUILD = {
    "v_cot_a": lambda n: v_cot(n, 3, 3.7), "v_cot_b": lambda n: v_cot(n, 9, 1.9), "v_cot_nga": lambda n: v_cot_nga(n, 5),
    "v_tuong_a": lambda n: v_tuong(n, 4), "v_tuong_b": lambda n: v_tuong(n, 13, 4.2, 2.2, 1.0, False), "v_thap_canh": lambda n: v_thap_canh(n, 6),
    "v_cong": lambda n: v_cong(n, 8), "v_ong": lambda n: v_ong(n, 7), "v_suon": lambda n: v_suon(n, 5), "v_suon_b": lambda n: v_suon(n, 12, 10.5, 3.4, 2.1, 0.15),
    "v_chuong": lambda n: v_chuong(n, 3), "v_neo": lambda n: v_neo(n, 4), "v_buom": lambda n: v_buom(n, 6), "v_binh_dai": lambda n: v_binh_dai(n, 1),
}

if __name__ == "__main__":
    for k in sys.argv[1:] or list(SCAN) + list(BUILD):
        scan(k) if k in SCAN else BUILD[k](k)
