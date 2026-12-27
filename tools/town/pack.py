"""Gói ảnh Poly Haven (CC0) thành chất liệu nhà cửa, mặt phố trong assets/town/ (ROADMAP AJ3). Hai ảnh mỗi chất liệu:
  <tên>_c.webp = màu đã nhân bóng khe (RGB) + độ cao, hoặc mặt nạ lớp sơn / lớp vôi (A, chất liệu "son")
  <tên>_n.jpg  = pháp tuyến x, y (R, G) + độ nhám (B)
Chất liệu "son": chỗ còn sơn đưa về xám 0,5 (nhân 2 x màu nhà trong shader), chỗ bong giữ màu thật.
Dùng: python3 -I tools/town/pack.py [tên ...]   (cần numpy, scipy, pillow; ảnh thô do tools/town/fetch.py tải)"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nature"))
from common import *
from PIL import ImageFile
from scipy import ndimage as ndi

ImageFile.MAXBLOCK = 1 << 25      # ảnh pháp tuyến nhiều chi tiết: bộ đệm mặc định của JPEG không đủ

DST = os.path.join(ROOT, "assets", "town")
LUM = np.array([0.2126, 0.7152, 0.0722], np.float32)

# tên -> (tài nguyên, cỡ ảnh, bão hoà, độ sáng, xoay 90 độ cho thớ gỗ chạy theo U, cách chế biến)
SETS = {
    "voi": ("painted_plaster_wall", 1024, 0.6, 1.0, 0, "phang"),
    "voi_nut": ("peeling_painted_wall", 2048, 1.0, 1.0, 0, "son_do"),
    "voi_troc": ("white_rough_plaster", 2048, 0.9, 1.0, 0, "son_trang"),
    "gach": ("church_bricks_03", 2048, 0.85, 1.0, 0, ""),
    "gach_cu": ("red_brick_plaster_patch_02", 1024, 0.7, 0.95, 0, ""),
    "da_ran": ("coral_stone_wall", 2048, 0.9, 1.0, 0, ""),
    "da_khoi": ("medieval_blocks_05", 2048, 0.62, 0.92, 0, ""),
    "da_cu": ("castle_wall_slates", 2048, 0.8, 1.0, 0, ""),
    "da_deo": ("sandstone_blocks_05", 2048, 0.8, 1.0, 0, ""),
    "ngoi_ong": ("clay_roof_tiles_02", 2048, 0.62, 1.05, 0, "ngoi"),
    "ngoi_am": ("roof_09", 2048, 0.9, 1.1, 0, ""),
    "ngoi_go": ("roof_slates_02", 1024, 0.8, 1.0, 0, ""),
    "go_tho": ("rough_wood", 1024, 0.85, 1.0, 1, "xam"),
    "go_van": ("wood_planks_grey", 1024, 0.7, 1.0, 1, "phang"),
    "go_son": ("distressed_painted_planks", 2048, 1.0, 1.0, 1, "son_xam"),
    "go_op": ("brown_planks_05", 1024, 0.6, 1.0, 0, "xam"),
    "lat_tron": ("cobblestone_floor_08", 2048, 0.75, 1.0, 0, ""),
    "lat_reu": ("cobblestone_floor_04", 2048, 0.8, 1.0, 0, ""),
    "lat_da": ("rock_tile_floor", 2048, 0.8, 1.0, 0, ""),
    "dat_soi": ("rocky_trail", 1024, 0.85, 0.95, 0, ""),
    "vai": ("rough_linen", 512, 0.5, 1.0, 0, "phang"),
    "bao": ("hessian_230", 512, 0.9, 1.0, 0, ""),
    "rom": ("thatch_roof_angled", 1024, 0.9, 1.0, 0, "xam"),
    "vo_cay": ("bark_brown_02", 1024, 0.85, 1.0, 0, "xam"),
    "dat_bun": ("brown_mud_dry", 1024, 0.75, 1.1, 0, ""),
}


def find(d, k):
    for e in (".jpg", ".png"):
        p = os.path.join(d, k + e)
        if os.path.exists(p):
            return p
    return None


def blur(a, s):
    return ndi.gaussian_filter(a, (s, s) + (0,) * (a.ndim - 2), mode="wrap")


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def paint(lin, mask):
    """Chỗ còn sơn (mask 1) về xám 0,5 giữ vân sáng tối; chỗ bong giữ nguyên. mask (h, w)."""
    m = mask[..., None]
    y = (lin @ LUM)[..., None]
    y = y / ((y * m).sum() / m.sum())
    k = lin / ((lin * m).sum((0, 1)) / m.sum())
    return lin * (1 - m) + np.clip((y * 0.85 + k * 0.15) * 0.5, 0, 1) * m      # gần như xám hẳn: mép bong khỏi viền hồng


if __name__ == "__main__":
    for name in sys.argv[1:] or SETS:
        src, size, sat, gain, turn, how = SETS[name]
        d = os.path.join(RAW, "tex_" + src)
        lin = srgb_to_lin(load_img(find(d, "diff"), "RGB", size))
        nor = load_img(find(d, "nor"), "RGB", size)
        arm = load_img(find(d, "arm"), "RGB", size)
        y = lin @ LUM
        hgt = load_img(find(d, "disp"), "L", size)[..., None] if find(d, "disp") else y[..., None]
        lo, hi = np.percentile(hgt, [1, 99])
        hgt = np.clip((hgt - lo) / max(hi - lo, 1e-4), 0, 1)
        a = hgt[..., 0]
        s = srgb_to_lin(0) + lin
        mx, mn = s.max(2), s.min(2)
        if how == "phang":          # bỏ loang lớn, đưa về xám 0,5 cho dễ nhuộm; loang do shader làm theo toạ độ thế giới
            low = blur(lin, size / 10)
            lin = np.clip(lin / np.maximum(low, 1e-3) * 0.5 * (0.6 + 0.4 * low / low.mean((0, 1))), 0, 1)
        elif how == "xam":          # gỗ: sáng trung bình về 0,35 để nhuộm, còn giữ sẫm nhạt từng thớ
            lin = np.clip(lin * (0.35 / y.mean()), 0, 1)
        elif how == "son_do":       # sơn hồng: tỉ lệ đỏ / lục
            r = s[..., 0] / np.maximum(s[..., 1], 1e-3)
            a = smooth(ndi.gaussian_filter(r, 0.8, mode="wrap"), 1.55, 2.0)
            lin = paint(lin, a)
        elif how == "son_trang":    # vôi trắng: chỗ sáng và ít màu
            a = smooth(ndi.gaussian_filter(y, 1.0, mode="wrap"), 0.30, 0.46)
            lin = paint(lin, a)
        elif how == "son_xam":      # ván sơn xám: chỗ gỗ hồng lộ ra
            r = s[..., 0] / np.maximum(s[..., 1], 1e-3)
            a = 1.0 - smooth(ndi.gaussian_filter(r, 0.8, mode="wrap"), 1.25, 1.6)
            lin = paint(lin, a)
        elif how == "ngoi":         # ngói quá cam: kéo sắc từng viên về nâu đất, vài viên xỉn hẳn
            hue = lin / np.maximum(y[..., None], 1e-3)
            lin = y[..., None] * (hue * 0.8 + np.array([1.55, 0.86, 0.62], np.float32) * 0.2)
        g = lin @ LUM
        if not how.startswith("son"):
            lin = (g[..., None] + (lin - g[..., None]) * sat) * gain
        lin = lin * (0.35 + 0.65 * arm[..., 0:1])
        col = np.concatenate([lin_to_srgb(lin), a[..., None]], 2)
        n = np.concatenate([nor[..., :2], arm[..., 1:2]], 2)
        if turn:                    # xoay ngược chiều kim đồng hồ: thớ dọc thành ngang; véc-tơ pháp tuyến xoay theo
            col = np.rot90(col).copy()
            x, z = np.rot90(n[..., 0]) - 0.5, np.rot90(n[..., 1]) - 0.5
            n = np.stack([0.5 - z, 0.5 + x, np.rot90(n[..., 2])], 2)
        k1 = save_img(col, os.path.join(DST, name + "_c.webp"), 88)
        k2 = save_img(n, os.path.join(DST, name + "_n.jpg"), 90)
        print("%-9s %5d KB + %5d KB  TB tuyến tính %s  alpha TB %.2f" % (name, k1 // 1024, k2 // 1024, lin.reshape(-1, 3).mean(0).round(3), a.mean()), flush=True)
