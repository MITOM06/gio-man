"""Khối đá lớn dưới biển (ROADMAP AM3): vòm bơi qua được, hang nông, mái đá, cột đá, mô rạn, vách, và hang buôn lậu.
Dùng: python -I tools/sea/rockform.py [tên ...] rồi chạy tools/sea/build_res.gd.
Mỗi khối ghi: <tên>.bin (hình), <tên>_col.bin (va chạm thưa), <tên>_so.npz.bin (chỗ san hô mọc được + các cầu đặc cho cá né).
Màu đỉnh: R = độ hở (AO), G = mặt ngửa phủ cát, B = nhiễu, A = trong hang (tối, ít rong)."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sdf import BIN, Field, Noise, nc, save, tris_ok

R = lambda s: np.random.default_rng(s)
unit = lambda v: np.asarray(v, float) / max(np.linalg.norm(v), 1e-9)


def rough(F, seed, big=0.5, strata=0.22, chip=0.16, f0=0.32, keep=None):
    """Mặt đá: gồ ghề lớn, thớ nằm ngang nghiêng nhẹ, mẻ cạnh. keep(p) = 0..1 giảm bớt ở chỗ cần phẳng."""
    ns = Noise(seed)
    p = F.pts()
    n1 = ns(p, f0, 3)
    # Thớ đá dày mỏng không đều, chỗ rõ chỗ mờ (đều quá thì ra vòng như lốp xe).
    y = p[..., 1] + 0.22 * p[..., 0] - 0.10 * p[..., 2] + 1.5 * ns(p, 0.13)
    s = y * 0.85 + 0.55 * ns(p * [0.12, 1.0, 0.12], 0.9) + 0.30 * ns(p, 0.55)
    tri = np.abs((s % 1.0) - 0.5) * 2
    vis = np.clip(0.55 + 0.9 * ns(p + 40.0, 0.24, 2), 0.05, 1.2)
    n3 = np.abs(ns(p, 1.15, 2))
    n4 = 1 - np.abs(ns(p + 9.0, 0.62, 2)) * 2
    d = big * n1 + strata * vis * (tri ** 3 - 0.35) + chip * (n3 - 0.35) - chip * 0.9 * np.clip(n4, 0, 1) ** 4
    if keep is not None:
        d = d * keep(p)
    F.d += d.astype(np.float32)


def spheres(F, most=26, rmin=0.35):
    """Phủ phần đặc bằng các cầu (cho cá và người máy né)."""
    st = max(1, int(round(0.3 / F.step)))
    d = F.d[::st, ::st, ::st]
    p = F.pts()[::st, ::st, ::st].reshape(-1, 3)
    r = -d.reshape(-1)
    ok = r > rmin
    p, r = p[ok], r[ok]
    out = []
    while len(p) and len(out) < most:
        i = int(np.argmax(r))
        if r[i] < rmin:
            break
        c, q = p[i], r[i]
        out.append([*c, q])
        far = np.linalg.norm(p - c, axis=1) > q * 0.95
        p, r = p[far], r[far]
    return np.array(out, np.float32)


def spots(m, seed, step=0.55, inside=None):
    """Chỗ mọc: [x, y, z, nx, ny, nz, loại] rải đều trên mặt lưới (loại 0 mặt ngửa sáng, 1 sườn đứng, 2 dưới mái / trong hang)."""
    g = R(seed)
    v, f, n = m["v"], m["f"], m["n"]
    a = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) / 2
    k = int(a.sum() / (step * step) * 3)
    t = g.choice(len(f), k, p=a / a.sum())
    b = g.dirichlet([1, 1, 1], k)
    P = (v[f[t]] * b[..., None]).sum(1)
    N = (n[f[t]] * b[..., None]).sum(1)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    ao = (m["ao"][f[t]] * b).sum(1)
    out = []
    grid = {}
    for i in range(k):
        q = tuple(np.floor(P[i] / step).astype(int))
        if any((q[0] + x, q[1] + y, q[2] + z) in grid and np.linalg.norm(grid[(q[0] + x, q[1] + y, q[2] + z)] - P[i]) < step for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1)):
            continue
        grid[q] = P[i]
        kd = 0 if N[i, 1] > 0.45 and ao[i] > 0.5 else (1 if N[i, 1] > -0.35 and ao[i] > 0.35 else 2)
        if inside is not None and inside(P[i]):
            kd = 2
        out.append([*P[i], *N[i], kd])
    return np.array(out, np.float32)


def write(name, F, tris, col, seed, reach=1.2, ins=None, spot=0.55, keep=1, balls=26):
    m = F.build(tris, reach, keep=keep, nw=0.5)
    v, n = m["v"], m["n"]
    ns = Noise(seed + 1)
    t = np.zeros(len(v)) if ins is None else ins(v)
    m["c"] = np.stack([m["ao"], np.clip((n[:, 1] - 0.55) * 2.6, 0, 1) * np.clip(m["ao"] * 1.3, 0, 1), 0.5 + 0.5 * ns(v, 0.6, 2), t], 1)
    save(name, tris_ok(m))
    c = F.build(col, reach, keep=keep, nw=0.05)
    c["c"] = np.zeros((len(c["v"]), 4), np.float32)
    save(name + "_col", tris_ok(c))
    sp = spots(m, seed, spot, None if ins is None else (lambda p: ins(p[None])[0] > 0.5))
    ba = spheres(F, balls)
    with open(os.path.join(BIN, name + "_so.dat"), "wb") as o:
        o.write(struct.pack("<II", len(sp), len(ba)))
        o.write(sp.astype("<f4").tobytes())
        o.write(ba.astype("<f4").tobytes())
    print("   chỗ mọc", len(sp), "cầu", len(ba), flush=True)
    return m


# ---------- Khối rời ----------

def vom(name, seed, span=5.6, high=4.4, th=1.35, step=0.12):
    """Vòm đá: hai chân mập, mái cong; lòng rộng span, cao high."""
    g = R(seed)
    X = span / 2 + th * 2.6
    F = Field([-X - 0.8, -1.6, -2.9], [X + 0.8, high + th * 2.2 + 0.8, 2.9], step)
    n = 15
    pts = []
    for i in range(n):
        t = np.pi * i / (n - 1)
        w = th * (1.0 + 0.75 * abs(np.cos(t)) ** 2) * g.uniform(0.92, 1.1)
        c = np.array([np.cos(t) * (span / 2 + th * 1.05), np.sin(t) ** 0.85 * (high + th * 0.95) - (1.2 if i in (0, n - 1) else 0), 0.35 * np.sin(t * 2 + seed)])
        pts.append((c, w))
    for (a, r0), (b, r1) in zip(pts[:-1], pts[1:]):
        F.capsule(a, b, r0, r1, 0.5)
    for sx in (-1, 1):
        for k in range(3):
            F.ball([sx * (span / 2 + th * g.uniform(1.2, 2.2)), g.uniform(-0.8, 0.5), g.uniform(-1.3, 1.3)], g.uniform(0.9, 1.5), 0.5)
    rough(F, seed, 0.42, 0.30, 0.22)
    # Giữ lòng vòm thông: khoét lại đúng chỗ người bơi.
    F.cut(lambda p: np.linalg.norm(p[..., [0, 1]] * [1 / (span * 0.40), 1 / (high * 0.80)] , axis=-1) * 1.6 - 1.6, [-span * 0.42, -2, -4], [span * 0.42, high * 0.84, 4], 0.25)
    write(name, F, 4200, 900, seed, 1.4)


def hang(name, seed, step=0.15):
    """Hang nông bơi xuyên qua: mô đá dài 13 m có đường hầm cong hai cửa và giếng trời."""
    g = R(seed)
    F = Field([-7.6, -1.8, -6.2], [7.6, 7.2, 6.2], step)
    for i in range(16):
        a = i * 2.39996
        q = np.sqrt(i / 16)
        F.ball([np.cos(a) * q * 4.9, 0.6 + 2.0 * (1 - q) + g.uniform(-0.3, 0.6), np.sin(a) * q * 3.6], g.uniform(1.7, 2.7), 0.9, (1, 0.95, 1))
    rough(F, seed, 0.55, 0.34, 0.24)
    path = [np.array([-8.5, 1.5, 2.2]), np.array([-4.5, 1.55, 1.3]), np.array([-1.0, 1.75, 0.0]), np.array([2.4, 1.7, 0.3]), np.array([5.2, 1.6, -1.2]), np.array([8.6, 1.5, -2.6])]
    G = Field(F.lo, F.lo + (F.n - 1) * F.step, step)
    for i, (a, b) in enumerate(zip(path[:-1], path[1:])):
        w = [1.45, 1.55, 1.75, 1.6, 1.45, 1.4]
        G.capsule(a, b, w[i], w[i + 1], 0.6)
    G.ball([-0.6, 1.9, 0.0], 2.15, 0.7, (1.25, 0.9, 1.05))
    G.capsule([-0.8, 2.5, 0.0], [-0.4, 8.5, 0.4], 1.05, 1.35, 0.5)
    ns = Noise(seed + 5)
    G.d += 0.20 * ns(G.pts(), 0.7, 2)
    F.d = np.maximum(F.d, -G.d)
    ins = lambda v: np.clip((0.55 - G.sample(np.asarray(v))) / 0.5, 0, 1) * (np.asarray(v)[:, 1] < 3.6)
    write(name, F, 6800, 1500, seed, 1.5, ins)


def mai(name, seed, step=0.12):
    """Mái đá chìa: phiến dày nhô ra khỏi khối chân, dưới gầm tối."""
    g = R(seed)
    F = Field([-7.4, -1.5, -4.6], [7.4, 4.9, 4.2], step)
    for i in range(7):
        F.ball([(i - 3) * 1.35, g.uniform(0.2, 1.0), -1.6 + g.uniform(-0.3, 0.3)], g.uniform(1.25, 1.8), 0.6)
    for i in range(9):
        F.ball([(i - 4) * 1.05, 2.35 + 0.25 * np.sin(i), -0.4 + g.uniform(-0.2, 0.2)], g.uniform(1.5, 1.95), 0.5, (1.1, 0.42, 1.35))
    for i in range(5):
        F.ball([(i - 2) * 1.7, 2.9, -1.6], g.uniform(0.9, 1.4), 0.5, (1, 0.7, 1))
    rough(F, seed, 0.34, 0.36, 0.20)
    write(name, F, 3600, 800, seed, 1.2)


def cot(name, seed, h=7.0, r=1.5, step=0.12):
    """Cột đá đứng, thân thắt, chân có tảng."""
    g = R(seed)
    F = Field([-r * 2.9, -1.6, -r * 2.9], [r * 2.9, h + 1.2, r * 2.9], step)
    p = np.array([0, -1.2, 0.0])
    k = 7
    for i in range(k):
        q = p + [g.uniform(-0.35, 0.35), (h + 0.6) / k, g.uniform(-0.35, 0.35)]
        t = i / (k - 1)
        w0 = r * (1.25 - 0.75 * t + 0.22 * np.sin(t * 7 + seed))
        t = (i + 1) / (k - 1)
        w1 = r * (1.25 - 0.75 * t + 0.22 * np.sin(t * 7 + seed))
        F.capsule(p, q, w0, max(w1, 0.3), 0.4)
        p = q
    for i in range(5):
        a = i * 2.4
        F.ball([np.cos(a) * r * 1.5, g.uniform(-0.5, 0.3), np.sin(a) * r * 1.5], g.uniform(0.7, 1.15), 0.35)
    rough(F, seed, 0.40, 0.30, 0.20, 0.42)
    write(name, F, 3000, 700, seed, 1.1)


def mo(name, seed, r=3.2, h=2.0, step=0.12):
    """Mô rạn: gò đá vôi lổn nhổn, khoét hõm quanh chân, đỉnh thoải cho san hô mọc."""
    g = R(seed)
    F = Field([-r * 1.35, -1.2, -r * 1.35], [r * 1.35, h * 1.5 + 0.6, r * 1.35], step)
    for i in range(18):
        a = i * 2.39996
        q = np.sqrt(i / 18) * r * 0.85
        k = 1 - (q / r) ** 2
        F.ball([np.cos(a) * q, h * 0.45 * k + g.uniform(-0.2, 0.15), np.sin(a) * q], g.uniform(0.75, 1.15) * h * 0.55, 0.45, (1.15, 0.9, 1.15))
    rough(F, seed, 0.36, 0.20, 0.30, 0.55)
    for i in range(7):
        a = i * 2 * np.pi / 7 + g.uniform(-0.3, 0.3)
        F.cut(lambda p, a=a: np.linalg.norm(p - np.array([np.cos(a) * r * 1.02, 0.15, np.sin(a) * r * 1.02]), axis=-1) - 0.62, [-r * 1.4, -0.6, -r * 1.4], [r * 1.4, 1.0, r * 1.4], 0.2)
    write(name, F, 3000, 700, seed, 0.9)


def vach(name, seed, w=13.0, h=8.5, step=0.15):
    """Vách rạn dựng cho sườn dốc: mặt trước (+z) nhiều kệ, hõm và khe đứng; lưng (-z) chìm trong sườn."""
    g = R(seed)
    F = Field([-w / 2 - 0.6, -2.0, -3.4], [w / 2 + 0.6, h + 1.4, 3.6], step)
    ns = Noise(seed)

    def f(p):
        t = np.clip(p[..., 1] / h, 0, 1)
        front = 1.5 * (1 - t) ** 1.2 + 0.8 * ns(p * [1, 0.45, 0], 0.35, 2) + 0.75 * np.maximum(np.sin(p[..., 1] * 1.9 + 1.4 * ns(p, 0.22)), 0) ** 2
        crack = 0.9 * np.exp(-((ns(p * [1, 0.18, 0.3], 0.42)) / 0.10) ** 2)
        d = p[..., 2] - front + crack
        e = np.maximum(np.abs(p[..., 0]) - w / 2 + 0.7 + 0.8 * np.abs(ns(p, 0.5)), p[..., 1] - h - 0.4 * ns(p, 0.6) + 0.5)
        return np.maximum(np.maximum(d * 0.7, e * 0.8), -(p[..., 2] + 3.0))
    F.add(f, F.lo, F.lo + F.n * step)
    rough(F, seed + 2, 0.25, 0.26, 0.24, 0.5)
    F.d = np.maximum(F.d, -(F.pts()[..., 2] + 3.0))
    write(name, F, 5600, 1100, seed, 1.3)


# ---------- Hang buôn lậu ----------

def lau(name, seed, step=0.25):
    """Mỏm đá rỗng nhô khỏi mặt biển: hầm vào chính ở độ sâu ~7 m, hầm phụ hẹp hơn ở ~5 m, buồng khí trên mặt nước, bãi cát dốc lên
    nền kho cao +2,7 m. y = 0 là mực nước biển. Ghi thêm lưới nền / trần / mặt ngoài (bước 0,5 m) cho world.land_height."""
    g = R(seed)
    lo, hi = [-27, -21, -23], [27, 17, 23]
    F = Field(lo, hi, step)
    for i in range(30):
        a = i * 2.39996
        q = np.sqrt((i + 0.5) / 30)
        top = 10.5 * (1 - q ** 2.2) + g.uniform(-1.5, 2.0)
        x, z = np.cos(a) * q * 17.5, np.sin(a) * q * 14.0
        r = g.uniform(4.2, 6.2)
        F.capsule([x * 1.12, -22, z * 1.12], [x, top - r * 0.75, z], r * 1.25, r, 2.2)
    rough(F, seed, 1.25, 0.55, 0.42, 0.16)
    # Lòng hang
    G = Field(lo, hi, step)
    G.ball([0, 1.6, -0.5], 1.0, 0.0, (13.2, 7.0, 10.0))
    G.d *= 1.0
    s1 = [np.array(q, float) for q in ([1.0, -2.2, 4.0], [1.5, -5.0, 9.0], [1.0, -6.8, 14.0], [-1.0, -7.2, 19.0], [-2.5, -7.4, 27.0])]
    for a, b in zip(s1[:-1], s1[1:]):
        G.capsule(a, b, 2.35, 2.35, 1.2)
    s2 = [np.array(q, float) for q in ([-8.5, -1.8, 3.0], [-13.0, -3.8, 4.5], [-17.5, -4.9, 5.5], [-23.0, -5.4, 7.5], [-29.0, -5.6, 9.0])]
    for a, b in zip(s2[:-1], s2[1:]):
        G.capsule(a, b, 1.75, 1.75, 0.9)
    # Túi khí nhỏ giữa hầm chính: vòm trần nhô lên (mặt nước -4,3)
    G.ball([0.2, -4.6, 15.2], 1.7, 0.6, (1.25, 0.85, 1.25))
    ns = Noise(seed + 5)
    p = G.pts()
    G.d += (0.45 * ns(p, 0.28, 3) + 0.18 * (np.abs(ns(p, 0.8, 2)) - 0.3)).astype(np.float32)
    # Nền: ao nước sâu tới -5 phía cửa hầm (z > 1), bãi dốc lên nền kho +2,7 phía trong (z < -2)
    z = p[..., 2]
    x = p[..., 0]
    ramp = np.clip((2.6 - z) / 7.0, 0, 1)
    fl = -5.2 + 7.9 * ramp + 0.10 * ns(p, 0.5, 2) * (1 - 0.6 * (ramp > 0.98))
    fl = np.minimum(fl, 2.72)
    hall = np.linalg.norm((p - [0, 1.6, -0.5]) / [15.5, 9.5, 12.0], axis=-1) < 1
    floor = np.where(hall & ~((z > 1.5) & (np.minimum(np.abs(x - 1.2), 99) < 3.4) & (p[..., 1] < -2)), fl - p[..., 1], -9.0)
    # hầm phụ mở vào hông ao: đừng lấp cửa
    side = (x < -6.0) & (z > 0.5) & (p[..., 1] < -0.2)
    floor = np.where(side, -9.0, floor)
    G.d = np.maximum(G.d, floor * 0.9).astype(np.float32)
    F.d = np.maximum(F.d, -G.d)
    ins = lambda v: np.clip((0.7 - G.sample(np.asarray(v))) / 0.6, 0, 1)
    m = write(name, F, 26000, 7000, seed, 3.0, ins, 1.4, 1, 60)
    # Lưới cao độ
    st = 0.5
    X = np.arange(lo[0], hi[0] + 0.01, st)
    Z = np.arange(lo[2], hi[2] + 0.01, st)
    Y = np.arange(lo[1], hi[1], 0.125)
    gx, gz = np.meshgrid(X, Z, indexing="ij")
    col = np.stack([F.sample(np.stack([gx.ravel(), np.full(gx.size, y), gz.ravel()], 1)) for y in Y], 1) < 0      # đặc?
    inn = np.stack([G.sample(np.stack([gx.ravel(), np.full(gx.size, y), gz.ravel()], 1)) for y in Y], 1) < 0       # trong lòng hang?
    top = np.full(gx.size, -99.0)
    san = np.full(gx.size, 99.0)
    tran = np.full(gx.size, -99.0)
    for i in range(gx.size):
        s = np.where(col[i])[0]
        if len(s):
            top[i] = Y[s[-1]] + 0.06
        q = np.where(inn[i])[0]
        # chỉ kể là trong hang khi phía trên còn đá che
        if len(q) and len(s) and s[-1] > q[-1]:
            san[i] = Y[q[0]] - 0.06
            tran[i] = Y[q[-1]]
    with open(os.path.join(BIN, name + "_cao.dat"), "wb") as o:
        o.write(struct.pack("<IIfff", len(X), len(Z), lo[0], lo[2], st))
        for a in (top, san, tran):
            o.write(a.reshape(len(X), len(Z)).T.astype("<f4").tobytes())        # hàng theo z, cột theo x
    k = san.reshape(len(X), len(Z))
    dry = (k > 1.2) & (k < 5)
    print("   nền khô", round(float(dry.sum()) * st * st, 1), "m2; ao", round(float(((k < -1.2) & (tran.reshape(k.shape) > 0.5)).sum()) * st * st, 1), "m2; đỉnh", round(float(top.max()), 1))


MAKE = {
    "vom_a": lambda: vom("vom_a", 3), "vom_b": lambda: vom("vom_b", 11, 4.2, 3.4, 1.0),
    "hang_a": lambda: hang("hang_a", 5), "mai_a": lambda: mai("mai_a", 7),
    "cot_a": lambda: cot("cot_a", 4), "cot_b": lambda: cot("cot_b", 9, 4.8, 1.15),
    "mo_a": lambda: mo("mo_a", 6), "mo_b": lambda: mo("mo_b", 13, 2.3, 1.6), "mo_c": lambda: mo("mo_c", 21, 4.3, 2.3),
    "vach_a": lambda: vach("vach_a", 8), "vach_b": lambda: vach("vach_b", 17, 9.0, 6.0),
    "hang_lau_a": lambda: lau("hang_lau_a", 12), "hang_lau_b": lambda: lau("hang_lau_b", 31),
}

if __name__ == "__main__":
    for k in sys.argv[1:] or MAKE:
        MAKE[k]()
