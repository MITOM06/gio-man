"""Lớp mặt đất (shaders/terrain_material.gdshader): gói ảnh Poly Haven thành 2 ảnh mỗi lớp.
  <lớp>_c.webp = màu (RGB) + độ cao (A, để trộn theo chiều cao)
  <lớp>_n.jpg  = pháp tuyến x, y (R, G) + độ nhám (B)
Dùng: python3 -I tools/nature/ground.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

# lớp -> (tài nguyên, cỡ ảnh, bão hoà, độ sáng)
LAYERS = {
    "sand": ("sandy_gravel", 2048, 0.95, 1.0),
    "pebble": ("ganges_river_pebbles", 1024, 0.7, 1.0),
    "grass": ("forrest_ground_01", 2048, 0.9, 1.0),
    "litter": ("forest_leaves_04", 2048, 0.75, 0.85),
    "rock": ("rock_face_03", 2048, 0.55, 1.0),
    "mossrock": ("aerial_rocks_04", 2048, 0.8, 1.0),
    "scree": ("rocks_ground_02", 1024, 0.7, 1.0),
    "dirt": ("dirt_floor", 1024, 0.8, 0.9),
    "snow": ("snow_02", 1024, 0.6, 1.0),
    "lava": ("dark_rock", 1024, 0.7, 1.0),
}


def find(d, k):
    for e in (".jpg", ".png"):
        p = os.path.join(d, k + e)
        if os.path.exists(p):
            return p
    return None


if __name__ == "__main__":
    for name, (src, size, sat, gain) in LAYERS.items():
        d = os.path.join(RAW, "tex_" + src)
        col = load_img(find(d, "diff"), "RGB", size)
        lin = srgb_to_lin(col)
        y = lin @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        lin = (y[..., None] + (lin - y[..., None]) * sat) * gain
        hgt = load_img(find(d, "disp"), "L", size)[..., None] if find(d, "disp") else y[..., None]
        lo, hi = np.percentile(hgt, [1, 99])
        hgt = np.clip((hgt - lo) / max(hi - lo, 1e-4), 0, 1)
        nor = load_img(find(d, "nor"), "RGB", size)
        if find(d, "arm"):
            arm = load_img(find(d, "arm"), "RGB", size)
            ao, rough = arm[..., 0:1], arm[..., 1:2]
        else:
            ao = load_img(find(d, "ao"), "L", size)[..., None] if find(d, "ao") else np.ones_like(hgt)
            rough = load_img(find(d, "rough"), "L", size)[..., None] if find(d, "rough") else np.full_like(hgt, 0.9)
        col = lin_to_srgb(lin * (0.35 + 0.65 * ao))
        a = save_img(np.concatenate([col, hgt], 2), os.path.join(OUT, "ground", name + "_c.webp"), 88)
        b = save_img(np.concatenate([nor[..., :2], rough], 2), os.path.join(OUT, "ground", name + "_n.jpg"), 88)
        m = lin.reshape(-1, 3).mean(0)
        print("%-9s %5d KB + %5d KB  màu TB (tuyến tính) %s" % (name, a // 1024, b // 1024, m.round(3)))
