"""Đồ vật phố từ model quét Poly Haven (CC0): giảm lưới, dồn mọi ảnh vào MỘT tấm atlas để cả phố chung một vật liệu (ROADMAP AJ3).
  assets/town/do_c.webp = màu đã nhân bóng khe (RGB) + kim loại (A);  assets/town/do_n.jpg = pháp tuyến x, y + độ nhám
  build/town/<tên>.bin  = lưới thô, đổi sang assets/town/do/<tên>.res bằng tools/town/build_props.gd
Dùng: python3 -I tools/town/props.py   (cần numpy, scipy, pillow, meshoptimizer; model thô do tools/town/fetch.py tải)"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nature"))
from common import *

DST = os.path.join(ROOT, "assets", "town")
BIN = os.path.join(ROOT, "build", "town")
N = 4096
# tên -> (tài nguyên, cỡ ô atlas, số tam giác, nút bỏ qua (chuỗi con), nút giữ (chuỗi con, trống = hết), tăng bão hoà / sáng)
SETS = {
    "thung": ("wine_barrel_01", 1024, 900, ["base"], [], 1.0),
    "hom_dai": ("wooden_crate_02", 1024, 620, [], [], 1.0),
    "phao": ("cannon_01", 1024, 3400, ["ball_"], [], 1.0),
    "cua_thanh": ("large_castle_door", 1024, 2000, [], [], 1.0),
    "hom": ("wooden_crate_01", 512, 620, [], [], 1.0),
    "ban": ("WoodenTable_01", 512, 480, [], [], 1.0),
    "ban_cao": ("wooden_table_02", 512, 196, [], [], 1.0),
    "xo": ("wooden_bucket_01", 512, 520, [], [], 1.0),
    "chau_go": ("wooden_bucket_02", 512, 480, [], [], 1.0),
    "gio": ("wicker_basket_01", 512, 760, [], [], 1.0),
    "den": ("wooden_lantern_01", 512, 700, [], [], 1.0),
    "ghe": ("wooden_stool_01", 512, 420, [], [], 1.0),
    "ghe_thap": ("wooden_stool_02", 512, 320, [], [], 1.0),
    "ghe_dai": ("painted_wooden_bench", 512, 520, [], [], 1.0),
    "xeng": ("rusted_spade_01", 512, 380, [], [], 1.0),
    "cuoc_chim": ("picke_dirty_01", 512, 380, [], [], 1.0),
    "bep_lua": ("stone_fire_pit", 512, 1100, [], [], 1.0),
    "chum": ("ceramic_pot", 512, 520, [], [], 1.0),
    "chau_dat": ("planter_pot_clay", 256, 320, [], [], 1.0),
    "riu": ("hatchet", 256, 280, [], [], 1.0),
    "e_to": ("bench_vice_01", 256, 520, [], [], 1.0),
    "bua": ("cross_pein_hammer", 256, 160, [], [], 1.0),
    "cua_tay": ("handsaw_wood", 256, 220, [], [], 1.0),
    "tao": ("food_apple_01", 256, 80, [], [], 1.0),
    "chanh_xanh": ("food_lime_01", 256, 70, [], [], 1.0),
    "chanh": ("lemon", 256, 70, [], [], 1.0),
    "khoai": ("sweet_potato", 256, 64, [], [], 1.0),
    "hanh": ("yellow_onion", 256, 80, [], [], 1.0),
    "luu": ("food_pomegranate_01", 256, 90, [], [], 1.0),
    "chuoi": ("bananas", 256, 300, [], ["bunch"], 1.0),
}


def cells():
    """Xếp ô vuông to trước vào lưới atlas."""
    used = np.zeros((N // 256, N // 256), bool)
    out = {}
    for k, s in sorted(SETS.items(), key=lambda e: -e[1][1]):
        c = s[1] // 256
        done = False
        for y in range(0, used.shape[0] - c + 1, c):
            for x in range(0, used.shape[1] - c + 1, c):
                if not used[y:y + c, x:x + c].any():
                    used[y:y + c, x:x + c] = True
                    out[k] = (x * 256, y * 256, s[1])
                    done = True
                    break
            if done:
                break
        assert done, "atlas chật: " + k
    return out, used.any(1).sum() * 256


if __name__ == "__main__":
    place, hh = cells()
    H = 2048 if hh <= 2048 else (3072 if hh <= 3072 else N)
    C = np.full((H, N, 4), 0.3, np.float32)
    C[..., 3] = 0
    T = np.full((H, N, 3), 0.5, np.float32)
    for k, (src, size, tri, skip, keep, gain) in SETS.items():
        g = Gltf(src)
        V, NR, UV, F = [], [], [], []
        nv = 0
        mi = None
        for nm, parts in g.nodes():
            if any(s in nm for s in skip) or (keep and not any(s in nm for s in keep)):
                continue
            for m, v, n, uv, f in parts:
                if g.mat_info(m)["alpha"] == "BLEND":      # kính đèn: dựng bằng code
                    continue
                mi = g.mat_info(m) if mi is None else mi
                V.append(v); NR.append(n); UV.append(uv); F.append(f + nv)
                nv += len(v)
        v, n, uv, f = np.concatenate(V), np.concatenate(NR), np.concatenate(UV), np.concatenate(F)
        v, f, n, uv = weld(v, f, n, uv)
        if len(f) > tri:
            v, n, uv, f = simplify(v, f, uv, n, tri, uvw=0.25, nw=0.12, err=1.0)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        x, y, s = place[k]
        pad = 3.0
        a = np.clip(uv, 0, 1)
        auv = np.stack([(x + pad + a[:, 0] * (s - 2 * pad)) / N, (y + pad + a[:, 1] * (s - 2 * pad)) / H], 1).astype(np.float32)
        write_mesh(os.path.join(BIN, k + ".bin"), [{"name": "do", "v": v, "n": n, "uv": auv, "c": np.ones((len(v), 4), np.float32), "t": None, "f": f}])
        col = srgb_to_lin(load_img(mi["color"], "RGB", s))
        arm = load_img(mi["arm"], "RGB", s)
        nor = load_img(mi["normal"], "RGB", s)
        C[y:y + s, x:x + s, :3] = lin_to_srgb(col * gain * (0.35 + 0.65 * arm[..., :1]))
        C[y:y + s, x:x + s, 3] = arm[..., 2]
        T[y:y + s, x:x + s] = np.stack([nor[..., 0], nor[..., 1], arm[..., 1]], 2)
        print("%-10s %5d tam giac  cỡ %s  từ %s" % (k, len(f), (v.max(0) - v.min(0)).round(2), v.min(0).round(2)), flush=True)
    a = save_img(C, os.path.join(DST, "do_c.webp"), 90)
    b = save_img(T, os.path.join(DST, "do_n.jpg"), 90)
    print("atlas %d x %d: %d KB + %d KB" % (N, H, a // 1024, b // 1024))
