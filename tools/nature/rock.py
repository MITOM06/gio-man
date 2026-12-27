"""Đá, vách, đá bờ biển từ mô hình quét của Poly Haven: giảm lưới, trải lại UV cho vừa ô, nướng màu (kèm AO) và pháp tuyến
không gian vật từ lưới gốc. Ra assets/nature/rocks/da_*.webp|jpg và build/nature/da_*.bin (build_res.gd đổi thành .res kèm mức chi tiết).
Các tảng da_lon_*, da_cao_*, da_nho_* được nắn theo cỡ tảng đá cũ cùng tên nên va chạm, chỗ leo đã đặt vẫn khớp.
Chạy: python -I tools/nature/rock.py [tên ...]"""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
from common import _p

D = os.path.join(OUT, "rocks")
BIN = os.path.join(ROOT, "build", "nature")
M1, M2 = "rock_moss_set_01", "rock_moss_set_02"
# tên: nguồn, nút, (nửa rộng x, nửa dài z, cao trên mặt đất) hoặc None = giữ cỡ thật (mét), số tam giác, cỡ ảnh, dựng đứng?
R = {
    "da_lon_a": (M1, "rock02", (0.40, 0.51, 0.27), 1500, 1024, 0),
    "da_lon_b": (M1, "rock05", (0.38, 0.52, 0.43), 1500, 1024, 0),
    "da_lon_c": ("namaqualand_boulder_03", "", (0.52, 0.53, 0.34), 1600, 1024, 0),
    "da_lon_d": ("namaqualand_boulder_04", "", (0.53, 0.52, 0.56), 1600, 1024, 0),
    "da_lon_e": (M1, "rock03", (0.54, 0.47, 0.30), 1500, 1024, 0),
    "da_lon_f": (M1, "rock06", (0.54, 0.46, 0.48), 1500, 1024, 0),
    "da_cao_a": (M1, "rock01", (0.47, 0.34, 0.98), 1600, 1024, 1),
    "da_cao_b": (M1, "rock04", (0.39, 0.39, 0.87), 1500, 1024, 0),
    "da_cao_c": (M1, "rock05", (0.25, 0.23, 0.78), 1300, 1024, 1),
    "da_cao_d": (M1, "rock06", (0.24, 0.24, 0.77), 1300, 1024, 1),
    "da_nho_a": (M2, "rock08", (0.18, 0.18, 0.16), 380, 512, 0),
    "da_nho_b": (M2, "rock12", (0.18, 0.18, 0.15), 380, 512, 0),
    "da_nho_c": (M2, "rock10", (0.19, 0.17, 0.12), 380, 512, 0),
    "da_vach_a": ("coastal_cliff_02", "", None, 9000, 2048, 0),
    "da_vach_b": ("namaqualand_cliff_02", "", None, 7000, 2048, 0),
    "da_vach_c": ("namaqualand_cliff_01", "", None, 4500, 1024, 0),
    "da_bo_a": ("coast_land_rocks_02", "", None, 6000, 2048, 0),
    "da_bo_b": ("coast_rocks_05", "", None, 4000, 1024, 0),
    "da_goc_a": ("tree_stump_01", "", (0.21, 0.20, 0.20), 1400, 1024, 0),
    "da_goc_b": ("tree_stump_02", "", (0.20, 0.20, 0.17), 1400, 1024, 0),
    "da_khuc": ("dead_tree_trunk_02", "", (0.12, 0.44, 0.17), 1500, 1024, 0),
}
THO = [(M1, "rock02"), (M1, "rock03"), (M1, "rock04"), (M1, "rock05"), (M1, "rock06"), (M2, "rock11"), (M2, "rock13"), ("namaqualand_boulder_04", "")]
_g = {}


def get(src, node):
    if src not in _g:
        g = Gltf(src)
        _g[src] = (g, g.nodes())
    g, ns = _g[src]
    ps = [(p, g.mat_info(p[0])) for nm, l in ns if node in nm for p in l]
    off = np.cumsum([0] + [len(p[1]) for p, _ in ps])
    v, n, uv = (np.concatenate([p[i] for p, _ in ps]) for i in (1, 2, 3))
    f = np.concatenate([p[4] + o for (p, _), o in zip(ps, off)])
    v, f, n, uv = weld(v, f, n, uv)
    return v, n, uv, f, ps[0][1]


def fit(v, n, dims, stand):
    """Đưa về giữa chân, nắn theo cỡ dims (nửa x, nửa z, cao trên đất); phần dưới đất giữ cho chân chìm."""
    if stand:
        # Dựng cạnh dài nhất lên
        v = v[:, [0, 2, 1]] * np.array([1, 1, -1], np.float32)
        n = n[:, [0, 2, 1]] * np.array([1, 1, -1], np.float32)
    lo, hi = v.min(0), v.max(0)
    c = (lo + hi) / 2
    if dims is None:
        s = np.ones(3, np.float32)
        base = 0.0
    else:
        base = lo[1] + (hi[1] - lo[1]) * (0.14 if not stand else 0.10) if stand or lo[1] > -0.1 else 0.0
        if dims[0] < dims[1] and (hi[0] - lo[0]) > (hi[2] - lo[2]):
            v = v[:, [2, 1, 0]] * np.array([1, 1, -1], np.float32); n = n[:, [2, 1, 0]] * np.array([1, 1, -1], np.float32)
            lo, hi = v.min(0), v.max(0); c = (lo + hi) / 2
        s = np.array([dims[0] * 2 / (hi[0] - lo[0]), dims[2] / (hi[1] - base), dims[1] * 2 / (hi[2] - lo[2])], np.float32)
    v = (v - np.array([c[0], base, c[2]], np.float32)) * s
    n = n / s
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    return v.astype(np.float32), n.astype(np.float32)


def build(name):
    t0 = time.time()
    src, node, dims, tg, res, stand = R[name]
    v, n, uv, f, mi = get(src, node)
    v, n = fit(v, n, dims, stand)
    lo, hi = uv.min(0), uv.max(0)
    one = src in (M1, M2)            # bộ nhiều tảng chung một ảnh: cắt phần của tảng này ra đầy ô
    nuv = (uv - lo) / np.maximum(hi - lo, 1e-6) * 0.99 + 0.005 if one else uv - np.floor(lo)
    ctex = tex8(mi["color"])
    # AO nằm ở kênh đỏ ảnh arm
    if mi["arm"]:
        ao = np.asarray(Image.open(mi["arm"]).convert("RGB").resize((ctex.shape[1], ctex.shape[0]), Image.BILINEAR), np.float32)[..., 0:1] / 255
        ctex = ctex.copy()
        ctex[..., :3] = np.clip(ctex[..., :3] * (0.45 + 0.55 * ao) ** 0.55, 0, 255).astype(np.uint8)
    ntex = tex8(mi["normal"])
    W = res * 2
    col, nor, msk = np.zeros(W * W * 3, np.float32), np.zeros(W * W * 3, np.float32), np.zeros(W * W, np.float32)
    # bake_uv đọc ảnh gốc theo đúng UV đích, nên nướng ở UV gốc rồi cắt: đổi ảnh nguồn thay vì đổi hàm.
    if one:
        x0, x1 = int(lo[0] * ctex.shape[1]), int(np.ceil(hi[0] * ctex.shape[1]))
        y0, y1 = int(lo[1] * ctex.shape[0]), int(np.ceil(hi[1] * ctex.shape[0]))
        lo2, hi2 = np.array([x0 / ctex.shape[1], y0 / ctex.shape[0]]), np.array([x1 / ctex.shape[1], y1 / ctex.shape[0]])
        k = ntex.shape[0] / ctex.shape[0]
        ctex = np.ascontiguousarray(ctex[y0:y1, x0:x1])
        ntex = np.ascontiguousarray(ntex[int(y0 * k):int(y1 * k), int(x0 * k):int(x1 * k)])
        nuv = ((uv - lo2) / (hi2 - lo2)).astype(np.float32)
    P, N, U = (np.ascontiguousarray(a, np.float32) for a in tris(v, n, nuv, f))
    lib().bake_uv(len(f), _p(P), _p(N), _p(U), _p(ctex), ctex.shape[1], ctex.shape[0], _p(ntex), ntex.shape[1], ntex.shape[0], ctypes.c_float(1.0),
                  W, W, _p(col), _p(nor), _p(msk))
    m = msk.reshape(W, W, 1)
    c = fill_holes(col.reshape(W, W, 3), m)
    q = fill_holes(nor.reshape(W, W, 3), m)
    half = lambda a: a.reshape(res, 2, res, 2, 3).mean((1, 3))
    c, q = half(c), half(q)
    q /= np.maximum(np.linalg.norm(q, axis=2, keepdims=True), 1e-6)
    save_img(lin_to_srgb(c), os.path.join(D, name + "_c.webp"), 90)
    save_img(q * 0.5 + 0.5, os.path.join(D, name + "_n.jpg"), 90)
    sv, sn, suv, sf = simplify(v, f, nuv.astype(np.float32), n, tg, 0.35 / 1.0, 0.02, 1.0, True) if len(f) > tg else (v, n, nuv, f)
    cc = np.ones((len(sv), 4), np.float32)
    write_mesh(os.path.join(BIN, name + ".bin"), [dict(name="rock", v=sv, n=sn, uv=suv, c=cc, f=sf)])
    # Lưới va chạm thô (vách, đá bờ): gộp theo vị trí rồi giảm mạnh
    if dims is None:
        pv, pf = weld(v, f, eps=1e-3)
        z = np.zeros((len(pv), 3), np.float32)
        kv, _, _, kf = simplify(pv, pf, z[:, :2], z, 420, 0, 0, 1.0, True)
        write_mesh(os.path.join(BIN, name + "_col.bin"), [dict(name="col", v=kv, n=np.tile([0, 1, 0], (len(kv), 1)).astype(np.float32), uv=np.zeros((len(kv), 2), np.float32), c=np.ones((len(kv), 4), np.float32), f=kf)])
    lum = float((col.reshape(-1, 3) * msk[:, None]).sum() / 3 / msk.sum())
    print(name, len(f), "->", len(sf), "phủ UV %.2f, màu TB %.3f" % (msk.mean(), lum), "cỡ", np.round(sv.min(0), 2), np.round(sv.max(0), 2), "%.0fs" % (time.time() - t0), flush=True)


def tris(v, n, uv, f):
    return v[f], n[f], uv[f]


def tho():
    """Tám tảng thô (dáng thật, dùng vật liệu đá triplanar): thay cho GeoKit.rock_mesh dựng bằng nhiễu."""
    for i, (src, node) in enumerate(THO):
        v, n, uv, f, _ = get(src, node)
        v, n = fit(v, n, (1.05, 0.95, 0.72), 0)
        pv, pf = weld(v, f, eps=1e-4)
        z = np.zeros((len(pv), 3), np.float32)
        for tag, tg in (("", 260), ("_s", 84)):
            kv, _, _, kf = simplify(pv, pf, z[:, :2], z, tg, 0, 0, 1.0, True)
            kv = kv.copy()
            kv[:, 1] = np.maximum(kv[:, 1], -0.40)
            fn = np.cross(kv[kf[:, 1]] - kv[kf[:, 0]], kv[kf[:, 2]] - kv[kf[:, 0]])
            pn = np.zeros_like(kv)
            for k in range(3):
                np.add.at(pn, kf[:, k], fn)
            # Cạnh gắt một nửa: trộn pháp tuyến đỉnh với pháp tuyến mặt, đá có góc mà không lộ từng tam giác
            a = kv[kf].reshape(-1, 3)
            fu = np.repeat(fn / np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9), 3, 0)
            vn = (pn / np.maximum(np.linalg.norm(pn, axis=1, keepdims=True), 1e-9))[kf].reshape(-1, 3)
            nn = vn * 0.7 + fu * 0.3
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
            write_mesh(os.path.join(BIN, "da_tho_%d%s.bin" % (i, tag)), [dict(name="cpu", v=a, n=nn, uv=np.stack([a[:, 0] + a[:, 2], a[:, 1]], 1) * 0.5,
                       c=np.ones((len(a), 4), np.float32), f=np.arange(len(a), dtype=np.uint32).reshape(-1, 3))])
            print("da_tho", i, tag, len(kf), np.round(a.min(0), 2), np.round(a.max(0), 2))


names = sys.argv[1:] or list(R) + ["tho"]
for nm in names:
    tho() if nm == "tho" else build(nm)
