#!/usr/bin/env python3
"""Đầu: khuôn mặt (chớp mắt, nói), mắt, lông mi, tóc, râu, mũ. Tất cả ở hệ toạ độ của xương đầu, chung một hộp sọ nên lắp lẫn được."""
import os, sys, glob
import numpy as np
from scipy.spatial import cKDTree, ConvexHull
from PIL import Image
import do, dung, ghep, luoi, ma, mh, phu, than, xuong
from do import Manh, K, V, ong, bao, pn
from luoi import Luoi, cat
from than import smooth

RA = os.path.join(mh.ROOT, "build", "nguoi", "dau")
RH = than.dang("m_thuong")["G"][xuong.NAMES.index("DEF-head")][:3, :3]
AS = mh.GOI + "/makehuman_system_assets/"; H1 = mh.GOI + "/hair01/hair/"; BP = mh.GOI + "/bodyparts05/clothes/"
loc = lambda v: v @ RH                       # hệ MH (gốc khớp đầu) → hệ xương đầu


# ---------- Khuôn mặt ----------
def _bieu(ten, race="caucasian"):
    """Độ dời của một đích biểu cảm (m), cả lưới gốc."""
    b = mh.mix([]) if False else None
    v0 = mh.base()["v"]
    return (mh.mix([(f"expression/units/{race}/{ten}", 1.0)]) - mh.mix([])) / 10.0


def lam_mat():
    f, t = ma.tam_giac(); B = mh.base()
    chop = _bieu("eye-left-closure") + _bieu("eye-right-closure")
    noi = _bieu("mouth-open") * 0.55 + _bieu("mouth-part-later") * 0.25
    for g in "mf":
        ref = do.REF[g]; h = than.do_cao_co(than.dang(ref))[:than.NB]; gi, uv, fn = ghep._tach_uv(None, f, t, B["uv"])
        S = than.so(g)[:than.NB]; n0 = luoi.normals(S, f)
        cp, nm = chop[:than.NB] * 1.0, noi[:than.NB]
        # Phần nói / chớp tắt dần trước mặt cắt cổ.
        k = smooth(0.0, 0.05, h)[:, None]
        base = lambda v, n: luoi.cat(Luoi(v[gi], fn, uv=uv, h=h[gi], n=n[gi], cp=(cp * k)[gi], nm=(nm * k)[gi], S=S[gi]), h[gi], hut=0)
        m0 = base(S + 0, n0)
        # Bỏ mặt trong khoang miệng / mũi sâu: không thấy từ ngoài.
        vis = ghep.thay(m0.v, m0.f, None, np.zeros(len(m0.f), bool), so=64, xa=0.5)
        m0f = m0.f[vis > 0]
        A = np.concatenate([m0.a["n"] * 0.028, m0.a["uv"] * 0.05, m0.a["cp"] * 2, m0.a["nm"] * 2], 1); lock = (np.abs(m0.a["h"]) < 1e-6).astype(np.uint8)
        # Mép môi, mí mắt là mép hở (đã bỏ khoang miệng): khoá lại, kẻo rút lưới xong môi hé ra thấy lòng đầu.
        _, han = np.unique(np.round(m0.v, 6), axis=0, return_inverse=True); han = han.reshape(-1); eb = np.sort(np.concatenate([han[m0f[:, [0, 1]]], han[m0f[:, [1, 2]]], han[m0f[:, [2, 0]]]]), 1)
        eu, ec_ = np.unique(eb, axis=0, return_counts=True); hb = np.zeros(han.max() + 1, bool); hb[eu[ec_ == 1].reshape(-1)] = True
        x, y, z = m0.v.T; mieng = hb[han] & (z > 0.03) & (m0.a["h"] > 0.03); print("đỉnh mép mặt", int(mieng.sum())); lock[mieng] = 1; lock_xa = mieng.astype(np.uint8)
        W = [1.0] * A.shape[1]; fs = []; e0 = 0
        for n_t in (6200, 2800, 1000, 340):
            q, e = luoi.rut(m0.v, m0f, n_t, attrs=A, w=W, lock=lock if n_t > 400 else lock_xa, err=0.2); fs.append((e if n_t > 6000 else max(e, {2800: 0.0016, 1000: 0.0058, 340: 0.016}[n_t]), q))
        od, mp = ghep.xep_dinh(np.concatenate([q for _, q in fs])); lv = [(e, mp[q]) for e, q in fs]
        # Mắt: cầu thấp đa giác của MakeHuman.
        ec = mh.mhclo(AS + "eyes/low-poly/low-poly.mhclo"); eo = mh.obj(ec["obj_file"])
        key = eo["f"].reshape(-1) * 100000 + eo["ft"].reshape(-1); u, i, inv = np.unique(key, return_index=True, return_inverse=True); ei = eo["f"].reshape(-1)[i]; euv = eo["uv"][eo["ft"].reshape(-1)[i]]; ef = inv.reshape(-1, 3)
        # Lông mi.
        lc = mh.mhclo(glob.glob(AS + "eyelashes/eyelashes01/*.mhclo")[0]); lo = mh.obj(lc["obj_file"])
        key = lo["f"].reshape(-1) * 100000 + lo["ft"].reshape(-1); u, i, inv = np.unique(key, return_index=True, return_inverse=True); li = lo["f"].reshape(-1)[i]; luv = lo["uv"][lo["ft"].reshape(-1)[i]]; lf = inv.reshape(-1, 3)
        for ten, F in than.KHUON_MAT.items():
            if ten[0] != g:
                continue
            vv = than.mat(ten); J = than.dang(F["dang"])["J"]["DEF-head"][0]; hd = than.do_cao_co(than.dang(F["dang"]))[:than.NB]
            fv = vv[:than.NB] - J; nn = luoi.normals(np.concatenate([fv]), f)
            # pháp tuyến ở mặt cắt lấy của thân (liền da)
            dn = luoi.normals(than.dang(F["dang"])["v"][:than.NB], f); kk = smooth(0.012, 0.0, h)[:, None]; nn = nn * (1 - kk) + dn * kk; nn /= np.linalg.norm(nn, axis=1, keepdims=True)
            m = base(fv, nn); v, n = m.v[od], m.a["n"][od]
            ev = mh.fit(ec, vv * 10) / 10 - J; en = luoi.normals(ev, eo["f"]); lv_ = mh.fit(lc, vv * 10) / 10 - J
            nv = len(od)
            # Bỏ hàng lông mi dưới: nhìn thường gần như không thấy, dựng ra lại thành mắt búp bê.
            tl = np.where(lv_[:, 0:1] > 0, ev[ev[:, 0] > 0].mean(0), ev[ev[:, 0] < 0].mean(0)); lf_ = lf[lv_[li][lf][:, :, 1].mean(1) > tl[li][lf][:, 0, 1] + 0.001]
            # Lông mi khép theo mí: lấy độ dời của da gần nhất.
            _, ni = cKDTree(vv[:than.NB] - J).query(lv_)
            if g == "m":          # nam: mi ngắn hơn
                lv_ = lv_ + (vv[ni] - J - lv_) * 0.45
            tam = np.where(ev[:, 0:1] > 0, ev[ev[:, 0] > 0].mean(0), ev[ev[:, 0] < 0].mean(0))
            a = dict(v=np.concatenate([loc(v), loc(ev[ei])]), n=np.concatenate([loc(n), loc(en[ei])]), uv=np.concatenate([m.a["uv"][od], euv]),
                     c1=np.concatenate([np.concatenate([loc(m.a["cp"][od]), np.zeros((nv, 1))], 1), np.concatenate([loc(tam[ei]), np.ones((len(ei), 1))], 1)]), c2=np.concatenate([np.concatenate([loc(m.a["nm"][od]), np.zeros((nv, 1))], 1), np.zeros((len(ei), 4))]),
                     c=np.concatenate([np.tile([0, 0, 255, 0], (nv, 1)), np.tile([K["mat"], 0, 255, 0], (len(ei), 1))]).astype("u1"),
                     lv=loc(lv_[li]), ln=np.tile(loc(np.array([[0, 0.2, 1.0]])), (len(li), 1)), luv=luv, lc=loc((cp * k)[ni][li]), lf=lf_.astype("i4"))
            # AO mặt: hốc mắt, dưới cằm, sau tai.
            tia = dung.Tia(fv, f[(h[f] > 0).all(1)]); ao = dung.ao(tia, m.v[od], m.a["n"][od], 80, 0.12, 0.002); a["c"][:nv, 2] = np.clip(ao * 255 * 1.08, 0, 255); a["c"][nv:, 2] = 200
            meta = dict(ten=ten, g=g, dang=F["dang"], tuoi=F["tuoi"], toi="african" in F["chung"], lod=[e for e, _ in lv[1:]])
            for j, (e, q) in enumerate(lv):
                a[f"f{j}"] = (np.concatenate([q, ef + nv]) if j < 3 else q).astype("i4")
            ghep.ghi(os.path.join(RA, ten + ".bin"), meta, {k_: (x.astype("f4") if x.dtype.kind == "f" else x) for k_, x in a.items()})
        print("mat", g, nv, [(round(e, 4), len(q)) for e, q in lv], "mắt", len(ei), len(ef), "mi", len(li), len(lf), flush=True)


# ---------- Tóc, râu ----------
TOC = {  # tên → (thư mục, giới, biến đổi)
    "ngan1": (AS + "hair/short01", "m", None), "ngan2": (AS + "hair/short02", "m", None), "chai": (AS + "hair/short04", "m", None), "ngan3": (H1 + "culturalibre_hair_02", "m", None),
    "roi": (H1 + "cortu_short_messy_hair", "m", None), "xoan": (AS + "hair/afro01", "m", None), "buoc": (AS + "hair/ponytail01", "m", "ga"), "dai": (H1 + "sonntag78_junglebook_hair", "m", None),
    "lon": (H1 + "cortu_shaggy_green_hair", "m", None), "gia": (AS + "hair/ponytail01", "m", "gia"),
    "nu_bui": (H1 + "rehmanpolanski_hair_bun_brown", "f", None), "nu_bim": (H1 + "elvs_french_braid_variation", "f", None), "nu_bim2": (H1 + "elvs_unkempt_french_braid", "f", None), "nu_vong": (H1 + "elvs_reverse_french_braid_bun", "f", None),
    "nu_dai": (AS + "hair/long01", "f", None), "nu_buoc": (AS + "hair/ponytail01", "f", "ga"), "nu_xoan": (AS + "hair/afro01", "f", None),
}
RAU = {"ngan": BP + "grinsegold_beard_sigmund_wip", "dai": BP + "rehmanpolanski_beard_viking", "ria": BP + "rehmanpolanski_moustache_viking", "xom": BP + "wdg_scruffy_beard"}
ANH_TOC = []                # đường dẫn ảnh theo thứ tự lớp


def _anh(c):
    p = [l.split(None, 1)[1].strip() for l in open(c["material"], errors="replace") if l.startswith("diffuseTexture")][0]
    p = os.path.join(os.path.dirname(c["material"]), p)
    if p not in ANH_TOC:
        ANH_TOC.append(p)
    return ANH_TOC.index(p)


def _the(p, vb, tris, n_cau=0.65, sua=None):
    """Thẻ tóc từ tệp mhclo, mặc lên lưới gốc vb (m)."""
    c = mh.mhclo(glob.glob(p + "/*.mhclo")[0]); o = mh.obj(c["obj_file"]); v = mh.fit(c, vb * 10) / 10
    key = o["f"].reshape(-1) * 200000 + o["ft"].reshape(-1); u, i, inv = np.unique(key, return_index=True, return_inverse=True)
    vi = o["f"].reshape(-1)[i]; uv = o["uv"][o["ft"].reshape(-1)[i]]; f = inv.reshape(-1, 3)
    if sua is not None:
        v = sua(v)
    n = luoi.normals(v, o["f"]); return v[vi], uv, f, n[vi], _anh(c), vi


def _duoi_ga(v):
    """Tóc đuôi ngựa thế kỷ 18: hạ chỗ buộc xuống gáy."""
    z, y = v[:, 2], v[:, 1]; duoi = smooth(-0.090, -0.118, z)
    ha = np.array([0, -0.100, 0.020])
    x = v + ha * duoi[:, None]
    # Đuôi thon lại và ngắn bớt.
    k = duoi * smooth(0.02, -0.25, x[:, 1]); x[:, 0] *= 1 - 0.45 * duoi; x[:, 1] = np.where(k > 0, x[:, 1] * (1 - 0.22 * k), x[:, 1])
    return x


def lam_toc():
    for ten, (p, g, sua) in TOC.items():
        S = than.so(g)
        fn = {None: None, "ga": _duoi_ga, "gia": _duoi_ga}[sua]
        v, uv, f, n, a, vi = _the(p, S, 0, sua=fn)
        cau_ = np.array([0, 0.045, 0.0]); sp = v - cau_; sp /= np.linalg.norm(sp, axis=1, keepdims=True)
        n = np.where(((n * sp).sum(1) < 0)[:, None], -n, n); n = n * 0.45 + sp * 0.55; n /= np.linalg.norm(n, axis=1, keepdims=True)
        # Bóng trong: điểm nằm sâu tối hơn; dưới gáy tối hơn.
        r = np.linalg.norm(v - cau_, axis=1); t = cKDTree(sp); _, nb = t.query(sp, k=24); sau = (r[nb].max(1) - r); o = 1 - 0.6 * smooth(0.0, 0.03, sau) - 0.12 * smooth(0.02, -0.08, v[:, 1])
        parts = [(v, uv, f, n, np.full(len(v), a), o)]
        if ten == "gia":            # hai lọn cuộn ngang trên tai
            for sg in (1, -1):
                for j, (yy, rr) in enumerate(((0.030, 0.016), (0.000, 0.0145))):
                    th = np.linspace(0, 2 * np.pi, 14, endpoint=False); rw = []; zz = np.linspace(-0.055, 0.030, 8)
                    for z in zz:
                        e = 1 - 0.25 * abs((z + 0.0125) / 0.0425) ** 3; rw.append(np.stack([sg * (0.088 + 0.004 * j) + np.cos(th) * rr * e, yy + 0.012 + np.sin(th) * rr * e, np.full(14, z)], 1))
                    m = ong(rw, np.zeros((14 * 8, 1))); phu._huong(m); uu = np.stack([0.30 + 0.10 * np.tile(np.arange(14) / 14, 8), np.repeat(np.linspace(0.62, 0.72, 8), 14)], 1)
                    parts.append((m.v, uu, m.f, m.n(), np.full(112, a), np.full(112, 0.95)))
        of = np.cumsum([0] + [len(q[0]) for q in parts]); v = np.concatenate([q[0] for q in parts]); uv = np.concatenate([q[1] for q in parts]); f = np.concatenate([q[2] + of[i] for i, q in enumerate(parts)]); n = np.concatenate([q[3] for q in parts]); la = np.concatenate([q[4] for q in parts]); o = np.concatenate([q[5] for q in parts])
        _ghi_toc("toc_" + ten, v, uv, f, n, la, o, g)
    for ten, p in RAU.items():          # râu theo từng khuôn mặt nam
        F0 = None
        for mt, F in than.KHUON_MAT.items():
            if mt[0] != "m":
                continue
            vv = than.mat(mt) - than.dang(F["dang"])["J"]["DEF-head"][0]
            v, uv, f, n, a, vi = _the(p, vv, 0)
            sp = v - np.array([0, 0.0, 0.03]); sp /= np.linalg.norm(sp, axis=1, keepdims=True)
            n = np.where(((n * sp).sum(1) < 0)[:, None], -n, n); n = n * 0.6 + sp * 0.4; n /= np.linalg.norm(n, axis=1, keepdims=True)
            _ghi_toc(f"rau_{ten}-{mt}", v, uv, f, n, np.full(len(v), a), np.full(len(v), 0.92), "m", noi=0.6 if ten != "ria" else 0.0)


def _ghi_toc(ten, v, uv, f, n, la, o, g, noi=0.0):
    A = np.concatenate([n * 0.01, uv * 0.05], 1); fs = [(0.0, f)]
    mx = 3600
    if len(f) > mx:
        q, e = luoi.rut(v, f, mx, attrs=A, w=[1.0] * 5, err=0.3); fs = [(0.0, q)]
    for r in (0.45, 0.16):
        q, e = luoi.rut(v, f, max(len(fs[0][1]) * r, 120), attrs=A, w=[1.0] * 5, err=0.5)
        if len(q) < len(fs[-1][1]) * 0.9:
            fs.append((max(e, fs[-1][0] + 1e-4), q))
    od, mp = ghep.xep_dinh(np.concatenate([q for _, q in fs])); d = dict(v=loc(v[od]).astype("f4"), n=loc(n[od]).astype("f4"), uv=uv[od].astype("f4"), la=la[od].astype("f4"),
             c=np.stack([np.full(len(od), K["toc"]), np.zeros(len(od)), np.clip(o[od] * 255, 0, 255), smooth(0.0, -0.22, v[od, 1]) * 200], 1).astype("u1"))
    # Độ dời khi nói cho râu cằm.
    if noi:
        S = than.so(g); nm = (_bieu("mouth-open") * 0.55)[:than.NB]; _, i = cKDTree(S[:than.NB]).query(v[od]); d["c2"] = np.concatenate([loc(nm[i]) * noi, np.zeros((len(od), 1))], 1).astype("f4")
    # Phần còn lại dưới vành mũ.
    for j, (e, q) in enumerate(fs):
        q = mp[q]; d[f"f{j}"] = q.astype("i4")
        cm = v[od][q].mean(1); d[f"m{j}"] = q[_duoi_mu(cm)].astype("i4")
    ghep.ghi(os.path.join(RA, ten + ".bin"), dict(ten=ten, g=g, lod=[float(e) for e, _ in fs[1:]]), d)
    if "-m0" not in ten or "-m00" in ten:
        print(ten, len(od), [(round(e, 4), len(q)) for e, q in fs], flush=True)


Y_VANH = 0.060                               # cao độ vành mũ trên trục khớp đầu (mắt ở 0,039; đỉnh đầu 0,149)
VMU = lambda x, z: Y_VANH + 0.27 * z            # mặt phẳng vành mũ


def _duoi_mu(p):
    return p[:, 1] < VMU(p[:, 0], p[:, 2]) + 0.004


# ---------- Mũ ----------
def _so():
    S = than.so("m")[:than.NB]; T = than.so("f")[:than.NB]
    P = np.concatenate([S, T]); return P[(P[:, 1] > 0.0)]


def vanh(cot, doi=0.012, h=0.0):
    """Vòng quanh đầu ở mặt phẳng vành mũ + h; trả (tâm, hướng (cot,3), bán kính)."""
    P = _so(); y = P[:, 1] - VMU(P[:, 0], P[:, 2]) - h; q = P[np.abs(y) < 0.006]; q = q[np.abs(q[:, 0]) < 0.082]
    hh = q[ConvexHull(q[:, [0, 2]]).vertices][:, [0, 2]]; c = np.array([0.0, 0.008]); th = np.linspace(0, 2 * np.pi, cot, endpoint=False); r = bao(hh - c, th) + doi
    return c, th, r


UP = np.array([0, 1.0, -0.27]); UP /= np.linalg.norm(UP)


def diem(c, th, r, h):
    """Điểm ở bán kính r, độ cao h trên mặt phẳng vành."""
    x, z = c[0] + np.sin(th) * r, c[1] + np.cos(th) * r
    return np.stack([x, VMU(x, z), z], 1) + UP * np.broadcast_to(np.asarray(h, float), th.shape)[:, None]


def _chom(c, th, r, cao, vuong=2.6, hang=9, lom=0.0, rong=1.0):
    """Chỏm mũ: các hàng từ vành lên đỉnh."""
    rw = []
    for t in np.linspace(0, 1, hang):
        a = t * np.pi / 2; k = np.cos(a) ** (2 / vuong); hh = np.sin(a) ** (2 / vuong)
        rw.append(diem(c, th, r * max(k, 0.002) * (1 + (rong - 1) * hh), cao * hh - lom * smooth(0.7, 1.0, t)))
    return rw


def _m(rw, kenh, vai, tris=0, kin=True, ra=None, ten="mu"):
    m = ong(rw, np.zeros((sum(map(len, rw)), 1)), kin=kin); c = np.array([0, 0.09, 0.0]) if ra is None else ra
    if kin and ((m.v - m.v.mean(0)) * m.n()).sum() < 0:
        m.f = m.f[:, ::-1]
    # đỉnh chập: bỏ tam giác suy biến
    a = np.linalg.norm(np.cross(m.v[m.f[:, 1]] - m.v[m.f[:, 0]], m.v[m.f[:, 2]] - m.v[m.f[:, 0]]), axis=1); m.f = m.f[a > 1e-10]
    return Manh(m, kenh, vai, tris=tris, ten=ten, mep=True)


def ba_goc(cot=72, cao=0.106, rong=0.130, dung_=1.0, hai=False):
    """Mũ ba góc (hoặc hai góc): vành rộng bẻ dựng ba phía."""
    c, th, r = vanh(cot, 0.013); o = [_m(_chom(c, th, r, cao, 2.8), "mu", "ni", ten="chom")]
    if hai:
        g_ = np.abs(np.cos(th)) ** 0.8; w = 0.085 + 0.085 * np.abs(np.cos(th)) ** 1.5 - 0.02 * (np.cos(th) < 0) * 0 + 0.10 * np.abs(np.sin(th)) ** 6; F = smooth(0.12, 0.55, np.abs(np.cos(th)))
    else:
        s3 = 0.5 - 0.5 * np.cos(3 * th)                         # 0 ở ba mũi (trước, hai bên sau), 1 ở giữa cạnh
        F = smooth(0.02, 0.62, s3); w = rong * (1.10 - 0.30 * s3) * (1 + 0.10 * (np.cos(th) > 0.9))
    hang = 14; rows = []
    al = np.linspace(0, 1, hang)
    for u in al:
        # cong dần: phần đầu đi ngang, sau đó dựng lên; góc dựng tối đa ~ 100°.
        N_ = 12; s = np.linspace(0, u, N_); ph = (F[:, None] * 1.72 * smooth(0.10, 0.42, s)[None]) * dung_ + (1 - F[:, None]) * 0.42 * smooth(0.1, 1.0, s)[None]
        dr = np.trapezoid(np.cos(ph), s, axis=1) * w; dh = np.trapezoid(np.sin(ph), s, axis=1) * w
        rows.append(diem(c, th, r + dr, dh - 0.004 * (1 - F) * u))
    o.append(_m(rows, "mu", "ni", ra=None, ten="vanh"))
    # Viền mép: dải ôm hai mặt.
    P = np.stack(rows); e = P[-1] - P[-2]; e /= np.linalg.norm(e, axis=1, keepdims=True); t = np.roll(P[-1], -1, 0) - np.roll(P[-1], 1, 0); t /= np.linalg.norm(t, axis=1, keepdims=True); nn = np.cross(e, t)
    b = P[-1] - e * 0.011; o.append(_m([b + nn * 0.0016, P[-1] + nn * 0.0018, P[-1] + e * 0.0016, P[-1] - nn * 0.0018, b - nn * 0.0016], "vien", "kim", ten="vien"))
    # Dải băng + nơ bên trái.
    k = int(cot * (0.165 if not hai else 0.06)); p = P[hang * 2 // 3, k]; n_ = nn[k] * (1 if (nn[k] @ (p * [1, 0, 1])) > 0 else -1)
    q = np.cross(n_, UP); q /= np.linalg.norm(q); uu = np.cross(q, n_)
    ph = np.linspace(0, 2 * np.pi, 16, endpoint=False); rw = [p + n_ * h + np.outer(np.cos(ph) * a, q) + np.outer(np.sin(ph) * a, uu) for a, h in ((0.019 * 1.0, 0.002), (0.0195, 0.0045), (0.012, 0.0055), (0.006, 0.0075), (0.0005, 0.0078))]
    x = _m(rw, "ve", "lanh", ten="no"); o.append(x)
    return o


def rom(rong=0.115, cao=0.104, vai="rom", kenh="mu", ru=0.10):
    c, th, r = vanh(64, 0.012); o = [_m(_chom(c, th, r, cao, 5.0, 9), kenh, vai, ten="chom")]; rows = []
    for u in np.linspace(0, 1, 7):
        rows.append(diem(c, th, r + rong * u, -0.012 * u - ru * rong * u * u + 0.010 * u * np.sin(th * 2 + 0.6) + 0.004 * u * np.sin(th * 5)))
    rows += [rows[-1] - UP * 0.003, rows[-2] - UP * 0.003]
    o.append(_m(rows, kenh, vai, ten="vanh")); o.append(_m([diem(c, th, r + 0.0025, h) for h in (0.002, 0.004, 0.026, 0.028)], "vien", "lanh", ten="bang"))
    return o


def _om(cot, day, y_tren=None, hang=10, nhau=None):
    """Vỏ ôm hộp sọ từ vành lên đỉnh, dày `day`."""
    P = _so(); rw = []; c = np.array([0.0, 0.006]); th = np.linspace(0, 2 * np.pi, cot, endpoint=False)
    top = (P @ UP).max(); b0 = Y_VANH * UP[1]
    for t in np.linspace(0, 1, hang):
        h = (top - b0) * np.sin(t * np.pi / 2) * 0.985
        q = P[np.abs(P[:, 1] - VMU(P[:, 0], P[:, 2]) - h / UP[1]) < 0.007]; q = q[np.abs(q[:, 0]) < 0.082]; hh = q[ConvexHull(q[:, [0, 2]]).vertices][:, [0, 2]] if len(q) > 4 else np.array([[0, .002], [.002, 0], [-.002, 0], [0, -.002]]) + c
        cc = hh.mean(0); r = bao(hh - cc, th) + day * (1 if t < 0.99 else 0)
        if t >= 0.99:
            r = r * 0 + 0.001
        rw.append(diem(cc, th, r + (0 if nhau is None else nhau(th, t)), h / UP[1] * 1.0 + day * 0.8 * np.sin(t * np.pi / 2)))
    return rw


def khan_dau():
    n = lambda th, t: 0.0022 * np.sin(th * 6 + t * 7 + np.sin(th * 2) * 2) * (t < 0.95) + 0.0015 * np.sin(th * 13 + t * 3) * (t < 0.9)
    rw = _om(64, 0.013, hang=13, nhau=n); rw = [rw[0] - UP * 0.010, *rw]; o = [_m(rw, "mu", "lanh", ten="khan")]
    s = type("S", (), {})(); p = np.array([0.0, VMU(0, -0.10) + 0.004, -0.112]); nn = np.array([0, -0.1, -1.0]); nn /= np.linalg.norm(nn); t = np.array([1.0, 0, 0])
    th = np.linspace(0, 2 * np.pi, 12, endpoint=False)
    o.append(_m([p + t * a * 0.020 + np.outer(np.sin(th) * 0.013 * np.sqrt(1 - (a * .95) ** 2), [0, 1, 0]) + np.outer(np.cos(th) * 0.012 * np.sqrt(1 - (a * .95) ** 2), nn) for a in np.linspace(-1, 1, 7)], "mu", "lanh", ten="nut"))
    for dx, L, ng in ((-0.012, 0.15, -0.28), (0.012, 0.12, 0.30)):
        x = np.linspace(-1, 1, 7); q = []
        for u in np.linspace(0, 1, 10):
            r = 0.032 * (0.3 + 0.7 * smooth(0, 0.5, u)); q.append(p + np.outer(dx + x * r + ng * u * L, t) + nn * (0.008 + 0.004 * np.sin(u * 6))  + np.outer(0.005 * np.sin(x * 4 + dx * 90) * u, nn) + np.outer(u * L - 0.02 * np.abs(x) * (u > .99), [0, -1.0, 0]))
        o.append(_m(q, "mu", "lanh", kin=False, ten="duoi"))
    return o


def mu_len():
    n = lambda th, t: 0.0012 * np.sin(th * 28) * (t < 0.9) + 0.012 * smooth(0.2, 0.8, t) * (t < 0.95) * (np.cos(th) < 0) * np.abs(np.cos(th))
    rw = _om(84, 0.015, hang=11, nhau=n); o = [_m(rw, "mu", "ni", ten="mu_len")]; c, th, r = vanh(84, 0.012)
    o.append(_m([diem(c, th, r + a, h) for a, h in ((0.002, -0.012), (0.009, -0.013), (0.011, 0.002), (0.010, 0.020), (0.004, 0.024))], "mu", "ni", ten="gap")); return o


def mu_chop():
    """Mũ lính ném lựu đạn: tấm trước cao nhọn, thêu huy hiệu."""
    c, th, r = vanh(48, 0.010); o = []; rw = []
    for t in np.linspace(0, 1, 9):          # túi sau
        k = 1 - 0.55 * t ** 1.6; rw.append(diem(c, th, r * k, 0.235 * t * (1 - 0.0 * np.cos(th))) + np.outer(np.full(48, 0.030 * t), [0, 0, 1.0]))
    o.append(_m(rw, "mu", "len", ten="tui"))
    al = np.linspace(-1.25, 1.25, 25); rw = []
    for t in np.linspace(0, 1, 12):
        w = np.sqrt(np.clip(1 - t ** 2.4, 0.0004, 1)); a = al * w; rr = np.interp(np.mod(a, 2 * np.pi), np.append(th, 2 * np.pi), np.append(r, r[0])) + 0.006
        rw.append(diem(c, a, rr * (1 - 0.05 * t), 0.270 * t - 0.004) + np.outer(np.full(25, 0.018 * t), [0, 0, 1.0]))
    o.append(_m(rw, "ve", "len", kin=False, ten="tam"))
    P = np.stack(rw); o.append(_vien_mep(P)); 
    q = P[4:8, 9:16].copy(); q[..., 2] += 0.004; o.append(_m([x for x in q], "kim", "kim", kin=False, ten="huy"))
    q = [diem(c, al * 0.99, np.interp(np.mod(al * 0.99, 2 * np.pi), np.append(th, 2 * np.pi), np.append(r, r[0])) + 0.010, h) for h in (-0.004, 0.0, 0.040, 0.045)]; o.append(_m(q, "mu", "len", kin=False, ten="lat"))
    for x in o:
        if x.ten in ("tam", "huy", "lat") and x.m.n()[:, 2].sum() < 0:
            x.m.f = x.m.f[:, ::-1]
    return o


def _vien_mep(P, w=0.007):
    b = np.concatenate([P[:, 0], P[-1, 1:-1], P[::-1, -1]]); c = P.mean((0, 1)); d = b - c; d /= np.linalg.norm(d, axis=1, keepdims=True); f = np.array([0, 0, 0.003])
    return _m([b - d * w + f, b + d * 0.001 + f, b + d * 0.001 - f, b - d * w - f], "vien", "kim", kin=False, ten="vien")


def mu_long():
    """Mũ lông cao của ngự lâm."""
    c, th, r = vanh(48, 0.016); rw = []
    for t in np.linspace(0, 1, 13):
        a = t * np.pi / 2; k = np.cos(a) ** 0.42; hh = np.sin(a) ** 0.75; bump = 0.0030 * np.sin(th * 9 + t * 11) + 0.0025 * np.sin(th * 5 - t * 17)
        rw.append(diem(c, th, (r + 0.020 * np.sin(np.pi * min(t * 1.2, 1)) + bump * (t < 0.95)) * max(k, 0.003), 0.215 * hh - 0.012 * (np.cos(th) > 0) * np.cos(th) * (t < .05)))
    o = [_m(rw, "mu", "long", ten="mu_long")]
    p = diem(c, np.array([0.0]), np.array([r[0] + 0.030]), 0.062)[0]; x, z = np.array([1.0, 0, 0]), np.array([0, 0, 1.0]); m = phu.hop(p, x, UP, z, 0.034, 0.028, 0.002, np.zeros(1), vat=0.15)
    o.append(Manh(m, "kim", "kim", tris=0, ten="huy", mep=False)); return o


def mu_vai():
    """Mũ vải phồng có diềm của phụ nữ."""
    n = lambda th, t: 0.020 * np.sin(np.pi * np.clip(t * 1.05, 0, 1)) + 0.004 * np.sin(th * 14 + 3 * t) * smooth(0.0, 0.3, t) * (t < 0.95)
    rw = _om(84, 0.012, hang=11, nhau=n); o = [_m(rw, "mu", "lanh", ten="mu_vai")]; c, th, r = vanh(84, 0.012)
    o.append(_m([diem(c, th, r + a + 0.0045 * np.sin(th * 21) * b, h) for a, h, b in ((0.001, 0.003, 0), (0.010, -0.004, .6), (0.021, -0.012, 1))], "mu", "lanh", ten="diem"))
    o.append(_m([diem(c, th, r + 0.004, h) for h in (-0.001, 0.0, 0.011, 0.012)], "vien", "lanh", ten="bang")); return o


def mu_tru():
    """Mũ lông phủ tai của bộ tộc phương bắc."""
    n = lambda th, t: 0.0025 * np.sin(th * 9 + t * 9) * (t < 0.95); rw = _om(56, 0.020, hang=10, nhau=n); o = [_m(rw, "mu", "da_san", ten="chom")]; c, th, r = vanh(56, 0.012); rw = []
    for a in np.linspace(0, 2 * np.pi, 9)[:-1]:
        ta = 0.030 * smooth(0.55, 0.95, np.abs(np.sin(th))) * (np.cos(th) < 0.45); rw.append(diem(c, th, r + 0.012 + 0.014 * np.cos(a), 0.004 - ta + (0.022 + ta) * np.sin(a)))
    rw.append(rw[0]); o.append(_m(rw, "vien", "long", ten="vien_long")); return o


MU = {"ba_goc": ba_goc, "hai_goc": lambda: ba_goc(hai=True, cao=0.104), "rom": rom, "tron": lambda: rom(0.058, 0.106, "da_bong", "mu", -0.15), "khan_dau": khan_dau, "mu_len": mu_len, "mu_chop": mu_chop, "mu_long": mu_long, "mu_vai": mu_vai, "mu_tru": mu_tru}


def lam_mu():
    for ten, fn in MU.items():
        ms = fn(); vs, fs, us, cs, u2, o = [], [], [], [], [], 0; ns = []
        tia = None
        for q in ms:
            m = q.m; vm, uv, f, met = dung.trai(Luoi(m.v, m.f)); n = luoi.normals(m.v, m.f)[vm]
            d = luoi.kc_bien(m.v, m.f, 0.06)[vm]
            vs.append(m.v[vm]); fs.append(f + o); us.append(uv); ns.append(n); u2.append(np.tile([0, met], (len(vm), 1))); cs.append(np.tile([q.kenh, q.vai, 255, 0], (len(vm), 1))); o += len(vm)
        v, f, uv, n, u2_, c = np.concatenate(vs), np.concatenate(fs), np.concatenate(us), np.concatenate(ns), np.concatenate(u2), np.concatenate(cs)
        t = dung.Tia(v, f); a = np.maximum(dung.ao(t, v, n, 48, 0.12, 0.002), 0.0) * 0.75 + 0.25; c[:, 2] = np.clip(a * 255, 0, 255)
        A = np.concatenate([n * 0.012, (c[:, :1] == np.arange(16)) * 0.02], 1); lv = [(0.0, f)]
        for r_ in (0.45, 0.14):
            q, e = luoi.rut(v, f, len(f) * r_, attrs=A, w=[1.0] * A.shape[1], err=0.3)
            if len(q) < len(lv[-1][1]) * 0.9:
                lv.append((max(e, lv[-1][0] + 1e-4), q))
        d = dict(v=loc(v).astype("f4"), n=loc(n).astype("f4"), uv=uv.astype("f4"), uv2=u2_.astype("f4"), c=c.astype("u1"))
        for j, (e, q) in enumerate(lv):
            d[f"f{j}"] = q.astype("i4")
        ghep.ghi(os.path.join(RA, "mu_" + ten + ".bin"), dict(ten=ten, lod=[float(e) for e, _ in lv[1:]]), d); print("mu", ten, len(v), [(round(e, 4), len(q)) for e, q in lv], flush=True)


def xem_mu(p):
    import ve
    f, t = ma.tam_giac(); ims = []; S = than.so("m"); keep = S[f][:, :, 1].min(1) > -0.12
    for ten, fn in MU.items():
        ms = fn()
        for e in ((0.25, 0.16, 0.95), (-0.75, 0.22, -0.45)):
            q = ve.Ve(260, 340, eye=e, at=(0, 0.05, 0), fov=30); q.mesh(S, f[keep], (.8, .62, .5))
            for x in ms:
                q.mesh(x.m.v, x.m.f, do.MAU.get(do.TEN_K[x.kenh], (.6, .6, .6)) if x.kenh != K["mu"] else {"rom": (.8, .68, .4), "lanh": (.7, .3, .25), "ni": (.25, .24, .24)}.get([k for k, i in V.items() if i == x.vai][0], (.4, .35, .3)))
            ims.append(q.save(None))
    ve.hang(ims, p, 10)


if __name__ == "__main__":
    a = sys.argv[1:] or ["mat", "toc", "mu"]
    if a[0] == "xem_mu":
        xem_mu(a[1])
    if "toc" in a:
        lam_toc()
        import json
        json.dump([os.path.relpath(p, mh.ROOT) for p in ANH_TOC], open(os.path.join(RA, "anh_toc.json"), "w"))
    if "mu" in a:
        lam_mu()
    if "mat" in a:
        lam_mat()
