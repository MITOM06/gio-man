#!/usr/bin/env python3
"""Mảng ảnh cho người: da, mặt nạ mặt (lông mày, râu lún phún, sẹo, chân tóc), vải, nếp gấp, tóc, mắt. Ghi vào assets/nguoi/anh/."""
import os, sys, glob, json
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
import dau, do, dung, ghep, luoi, ma, mh, than
from do import V

RA = os.path.join(mh.ROOT, "assets", "nguoi", "anh"); VAI = os.path.join(mh.ROOT, "build", "tai", "nguoi", "vai")
SK = mh.GOI + "/makehuman_system_assets/skins/"
DA = [SK + "young_caucasian_male/young_lightskinned_male_diffuse.png", SK + "middleage_caucasian_male/middleage_lightskinned_male_diffuse.png", SK + "old_caucasian_male/old_lightskinned_male_diffuse.png",
      mh.GOI + "/skins02/skins/toigo_light_skin_male_freckles", mh.GOI + "/skins02/skins/mindfront_skin_male_african_middleage/skin_male_african_middleage.png",
      SK + "young_caucasian_female2", SK + "middleage_caucasian_female/middleage_lightskinned_female_diffuse.png", SK + "old_caucasian_female/old_lightskinned_female_diffuse.png",
      SK + "young_african_female", mh.GOI + "/skins01/skins/callharvey3d_midtoned_female", mh.GOI + "/skins01/skins/toigo_light_skin_female_freckles"]


def _tep(p):
    if os.path.isdir(p):
        p = [x for x in sorted(glob.glob(p + "/*")) if x.lower().endswith((".png", ".jpg")) and not any(k in x for k in ("NRM", "SPEC", "ormal", "pec"))][0]
    return p


def cot(ims, p, **k):
    w, h = ims[0].size; o = Image.new(ims[0].mode, (w, h * len(ims)))
    for i, m in enumerate(ims):
        o.paste(m, (0, i * h))
    os.makedirs(os.path.dirname(p), exist_ok=True); o.save(p, **k); print(os.path.basename(p), o.size, len(ims), "lớp", round(os.path.getsize(p) / 1e6, 1), "MB", flush=True)


def da():
    B = mh.base(); f, t = ma.tam_giac(); F, _ = dung.ve_uv(np.stack([B["uv"][:, 0], 1 - B["uv"][:, 1]], 1), t, 1024); co = np.asarray(Image.fromarray((F >= 0)).resize((2048, 2048), Image.NEAREST))
    out = []
    for p in DA:
        a = np.asarray(Image.open(_tep(p)).convert("RGB").resize((2048, 2048), Image.LANCZOS))
        out.append(Image.fromarray(dung.loang(a, co)))
    cot(out, os.path.join(RA, "da.jpg"), quality=93, subsampling=0)
    n = Image.open(glob.glob(mh.GOI + "/skins02/skins/mindfront_skin_male_african_middleage/*NRM.png")[0]).convert("RGB").resize((2048, 2048), Image.LANCZOS)
    n.save(os.path.join(RA, "da_nm.png"))


# Cửa sổ uv chứa khuôn mặt (để mặt nạ đủ mịn).
def cua_so():
    """(a, s, mặt tam giác của đảo da đầu): cửa sổ uv không vuông ôm đúng đảo da đầu."""
    from scipy.sparse import csgraph, coo_matrix
    B = mh.base(); f, t = ma.tam_giac(); S = than.so("m")[:than.NB]; n = len(B["uv"])
    _, l = csgraph.connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (n, n)), directed=False)
    mui = np.argmax(S[:, 2] * (np.abs(S[:, 0]) < 0.01)); k = l[t[:, 0]] == l[t[np.nonzero((f == mui).any(1))[0][0], 0]]
    q = B["uv"][t[k]].reshape(-1, 2); a, b = q.min(0) - 0.002, q.max(0) + 0.002
    return a, b - a, k


def mat_na():
    B = mh.base(); f, t = ma.tam_giac(); a, s, kk = cua_so(); CO = 1024
    print("cửa sổ mặt", a, s); ls = []
    kq = {}
    for g in "mf":
        S = than.so(g)[:than.NB]; uv = (B["uv"] - a) / s; uv = np.stack([uv[:, 0], 1 - uv[:, 1]], 1)
        F, Ba = dung.ve_uv(uv, t[kk], CO); co = F >= 0; tr = f[kk][F[co]]; n = luoi.normals(S, f); P = (S[tr] * Ba[co][:, :, None]).sum(1); N_ = (n[tr] * Ba[co][:, :, None]).sum(1); N_ /= np.linalg.norm(N_, axis=1, keepdims=True)

        def chieu(path, xa=0.02, tex=True, P=P, N_=N_, co=co, g=g):
            c = mh.mhclo(glob.glob(path + "/*.mhclo")[0]); o = mh.obj(c["obj_file"]); v = mh.fit(c, than.so(g) * 10) / 10; tia = dung.Tia(v, o["f"]); val = np.zeros(len(P))
            im = [l.split(None, 1)[1].strip() for l in open(c["material"], errors="replace") if l.startswith("diffuseTexture")][0]; T = np.asarray(Image.open(os.path.join(os.path.dirname(c["material"]), im)).convert("RGBA"), float)[..., 3] / 255
            for sg in (1, -1):
                r = tia.ban(P - N_ * sg * 0.002, N_ * sg, xa); ok = r["primID"] >= 0; pi = np.maximum(r["primID"], 0); w = np.stack([1 - r["u"] - r["v"], r["u"], r["v"]], 1); q = (o["uv"][o["ft"][pi]] * w[:, :, None]).sum(1)
                x = np.clip((q[:, 0] % 1) * T.shape[1], 0, T.shape[1] - 1).astype(int); y = np.clip(((1 - q[:, 1]) % 1) * T.shape[0], 0, T.shape[0] - 1).astype(int); val = np.maximum(val, np.where(ok, T[y, x] if tex else 1.0, 0))
            img = np.zeros((CO, CO)); img[co] = val; return dung.loang(img, co)
        kq[g] = dict(chieu=chieu, co=co, P=P)
    E = mh.GOI + "/makehuman_system_assets/eyebrows/"
    rng = np.random.default_rng(4); nh = ndimage.gaussian_filter(rng.random((1024, 1024)), 0.6); nh = np.clip((nh - np.percentile(nh, 45)) / (np.percentile(nh, 97) - np.percentile(nh, 45)), 0, 1)
    chan = ndimage.gaussian_filter(kq["m"]["chieu"](dau.AS + "hair/short02", 0.05, False), 12)
    P = np.zeros((1024, 1024, 3)); P[kq["m"]["co"]] = kq["m"]["P"]; P = dung.loang(P, kq["m"]["co"])

    sm = than.smooth; X, Y, Z = np.abs(P[..., 0]), P[..., 1], P[..., 2]      # râu theo mốc mặt: ria, cằm, quai hàm, tóc mai
    tren = np.interp(Z, [0.0, 0.03, 0.06, 0.085, 0.10], [0.030, 0.018, -0.012, -0.026, -0.014]); moi = np.hypot(X / 0.027, (Y + 0.0345) / 0.0125)
    rau = sm(0.0, 0.014, tren - Y) * sm(-0.108, -0.084, Y) * sm(0.85, 1.25, moi) * sm(0.004, 0.018, Z) * (1 - 0.45 * np.exp(-((X - 0.036) / 0.008) ** 2 - ((Y + 0.045) / 0.013) ** 2)) * sm(0.0015, 0.005, X + np.maximum(-0.026 - Y, 0))

    # Chân tóc: đường từ trán (cao) xuống thái dương, vòng sau tai tới gáy; mép lởm chởm theo sợi.
    bien = np.interp(Z, [-0.11, -0.07, -0.03, 0.0, 0.020, 0.045, 0.075, 0.095, 0.115], [-0.055, -0.040, -0.012, 0.020, 0.034, 0.062, 0.084, 0.092, 0.096]) + 0.012 * np.exp(-((X - 0.045) / 0.014) ** 2) * sm(0.05, 0.08, Z)
    chan = np.maximum(chan * sm(-0.004, 0.012, Y - bien), sm(-0.007, 0.010, Y - bien + (nh - 0.35) * 0.010)) * (0.80 + 0.20 * nh)

    def seo(a_, b_, r):          # sẹo: đoạn thẳng hơi cong trên mặt (hệ khớp đầu)
        a_, b_ = np.array(a_), np.array(b_); u = np.clip(((P - a_) @ (b_ - a_)) / ((b_ - a_) @ (b_ - a_)), 0, 1); c = a_ + (b_ - a_) * u[..., None]; d = np.linalg.norm(P - c, axis=2) + 0.0012 * np.sin(u * 9)
        return np.clip(1 - d / (r * (0.4 + 0.6 * np.sin(np.pi * np.clip(u, 0.06, 0.94)))), 0, 1)
    SEO = [None, ((0.030, 0.012, 0.108), (0.052, -0.022, 0.090), 0.0030), ((-0.030, 0.062, 0.113), (-0.040, 0.022, 0.105), 0.0026), ((0.012, -0.028, 0.120), (0.020, -0.060, 0.105), 0.0024), None, None, None]
    for i, (g, b) in enumerate((("m", "eyebrow001"), ("m", "eyebrow003"), ("m", "eyebrow009"), ("m", "eyebrow012"), ("f", "eyebrow002"), ("f", "eyebrow010"))):
        r = kq[g]["chieu"](E + b, 0.015); sc = seo(*SEO[i]) if SEO[i] else np.zeros((1024, 1024))
        ls.append(Image.fromarray((np.clip(np.stack([r, rau * (0.35 + 0.65 * nh), sc, chan], 2), 0, 1) * 255).astype(np.uint8), "RGBA"))
    cot(ls, os.path.join(RA, "mat_na.png"))
    return a, s


def _doc(n, k):
    p = glob.glob(os.path.join(VAI, n, k + ".*")); return Image.open(p[0]).convert("RGB").resize((1024, 1024), Image.LANCZOS) if p else None


def _goi(nx, ny, L, R):
    return Image.fromarray((np.clip(np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, L * 0.5, R], 2), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def _tu_cao(H, m, manh):
    """Pháp tuyến từ bản đồ cao (m = mét cả ô)."""
    dx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)); dy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)); return np.clip(-dx * manh, -1, 1), np.clip(dy * manh, -1, 1)


def vai():
    src = {"lanh": "rough_linen", "len": "caban", "da_bong": "brown_leather", "da_san": "brown_leather", "bo": "hessian_230", "nhung": "velour_velvet", "xuong_ca": "poly_wool_herringbone", "gam": "quatrefoil_jacquard_fabric", "ni": "leather_white", "long": "curly_teddy_natural", "caro": "gingham_check"}
    ls = []; y, x = np.mgrid[0:1024, 0:1024] / 1024.0; rng = np.random.default_rng(1)
    on = lambda s: (lambda q: (q - q.mean()) / q.std())(ndimage.gaussian_filter(rng.random((1024, 1024)), s, mode="wrap"))
    for ten in V:
        if ten in src:
            d = np.asarray(_doc(src[ten], "Diffuse"), float) / 255; n = np.asarray(_doc(src[ten], "nor_gl"), float) / 127.5 - 1; r = np.asarray(_doc(src[ten], "Rough"), float)[..., 0] / 255
            l = (d ** 2.2) @ [0.3, 0.55, 0.15]
            if ten == "caro":
                l = l / np.percentile(l, 95)
            else:
                bl = ndimage.gaussian_filter(l, 90, mode="wrap") ; l = l / bl
                k = {"len": 1.0, "ni": 0.7, "gam": 1.6, "da_san": 1.7, "nhung": 1.5}.get(ten, 1.0); l = 1 + (l - 1) * k
            ls.append(_goi(n[..., 0], n[..., 1], l, r))
        elif ten == "rom":           # rơm tết: dải bện chéo
            u, w = x * 16, y * 16; hang = np.floor(w); s = np.where(hang % 2 == 0, 1, -1); ph = (u * 2 + s * (w % 1) * 1.0) % 1.0; H = np.sin(np.pi * ph) ** 0.6 * np.sin(np.pi * (w % 1)) ** 0.4; nx, ny = _tu_cao(H, 1, 1.6)
            l = 0.72 + 0.34 * H + 0.06 * on(3) * 0.6; ls.append(_goi(nx, ny, l, np.full_like(H, 0.72)))
        elif ten == "kim":
            a = on(14); b = np.abs(on(1.2)); l = 1 + 0.10 * a - 0.05 * b; ls.append(_goi(0.05 * on(5), 0.05 * on(6), l, np.clip(0.38 + 0.08 * a + 0.03 * b, 0, 1)))
        elif ten == "soc":           # sọc dệt trên nền lanh
            d = np.asarray(_doc("rough_linen", "Diffuse"), float) / 255; n = np.asarray(_doc("rough_linen", "nor_gl"), float) / 127.5 - 1; l = (d ** 2.2) @ [0.3, 0.55, 0.15]; l = l / ndimage.gaussian_filter(l, 90, mode="wrap"); st = than.smooth(0.30, 0.36, np.abs((x * 8) % 1 - 0.5) * 1.0)
            ls.append(_goi(n[..., 0], n[..., 1], l * (0.30 + 0.70 * st), np.full_like(l, 0.85)))
    cot(ls, os.path.join(RA, "vai.png"))


def nep():
    phang = Image.new("RGBA", (1024, 1024), (128, 128, 255, 255)); cot([phang] + [Image.open(os.path.join(dung.MON, t + ".png")) for t in ghep.TANG[1:]], os.path.join(RA, "nep.png"))


def toc():
    ls = []
    for p in json.load(open(os.path.join(dau.RA, "anh_toc.json"))):
        im = Image.open(os.path.join(mh.ROOT, p)).convert("RGBA").resize((1024, 1024), Image.LANCZOS); a = np.asarray(im, float) / 255; l = a[..., :3] @ [0.33, 0.45, 0.22]; w = a[..., 3] > 0.5
        # Chuẩn hoá độ sáng: mọi mảng tóc cùng trung bình, cùng tương phản (tóc đen gốc rất tối, tóc vàng rất sáng).
        z = (l - l[w].mean()) / max(l[w].std(), 1e-3); q = np.where(a[..., 3] > 0.02, 1 + 0.36 * np.tanh(z * 0.75), 1.0)
        # nền trong suốt: loang màu
        q = dung.loang(q, a[..., 3] > 0.3) if w.any() else q
        G = ndimage.gaussian_filter(q, 1); nx, _ = _tu_cao(G, 1, 1.5); L = np.clip(q * 0.5, 0, 1); ls.append(Image.fromarray((np.clip(np.stack([L, nx * 0.5 + 0.5, L, a[..., 3]], 2), 0, 1) * 255).astype(np.uint8), "RGBA"))
    # lông mi
    c = [open(glob.glob(dau.AS + f"eyelashes/eyelashes0{i}/*.mhmat")[0], errors="replace").read() for i in (4, 1)]
    for i, tx in zip((4, 1), c):
        n = [l.split(None, 1)[1].strip() for l in tx.splitlines() if l.startswith("diffuseTexture")][0]; a = np.asarray(Image.open(os.path.join(dau.AS, f"eyelashes/eyelashes0{i}", n)).convert("RGBA").resize((1024, 1024), Image.LANCZOS), float) / 255
        ls.append(Image.fromarray((np.stack([np.full((1024, 1024), .10), np.full((1024, 1024), .5), np.full((1024, 1024), .10), a[..., 3]], 2) * 255).astype(np.uint8), "RGBA"))
    cot(ls, os.path.join(RA, "toc.png"))


def mat():
    E = mh.GOI + "/makehuman_system_assets/eyes/materials/"
    cot([Image.open(E + n + "_eye.png").convert("RGB").resize((512, 512), Image.LANCZOS) for n in ("brown", "brownlight", "blue", "grey", "green", "deepblue")], os.path.join(RA, "mat.png"))


def nhap():
    """Ghi tệp .import (mảng ảnh nén VRAM chất lượng cao, có mipmap); Godot tự điền phần còn lại."""
    for f, n in (("da.jpg", len(DA)), ("mat_na.png", 6), ("vai.png", len(V)), ("nep.png", len(ghep.TANG)), ("toc.png", 20), ("mat.png", 6)):
        p = os.path.join(RA, f); w, h = Image.open(p).size; k = h // w; assert k * w == h, (f, w, h)
        open(p + ".import", "w").write(f"""[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://assets/nguoi/anh/{f}"

[params]

compress/mode=2
compress/high_quality=true
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=1
slices/vertical={k}
"""); print(f, k, "lớp")
    open(os.path.join(RA, "da_nm.png.import"), "w").write("""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/nguoi/anh/da_nm.png"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map=1
mipmaps/generate=true
detect_3d/compress_to=1
""")


if __name__ == "__main__":
    for a in sys.argv[1:] or ["da", "mat_na", "vai", "nep", "toc", "mat", "nhap"]:
        globals()[a]()
