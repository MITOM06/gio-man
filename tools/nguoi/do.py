#!/usr/bin/env python3
"""May quần áo thế kỷ 18 lên ma-nơ-canh bằng mô phỏng vải (mã tự viết, không lấy mẫu của ai).

Mỗi món trả danh sách mảnh (Manh): lưới dày + kênh màu + lớp vải. Kết quả lưu build/nguoi/do/<g>_<tên>.npz.
Dùng: python tools/nguoi/do.py [tên...]            GM_XEM=<thư mục> để lưu ảnh xem thử.
"""
import os, sys, time
import numpy as np
from scipy.spatial import cKDTree, ConvexHull
import luoi, ma, mh, than, ve, xuong
from luoi import Luoi, cat, chia, loops, border, muot, normals
from than import smooth

OUT = os.path.join(mh.ROOT, "build", "nguoi", "do")
N = xuong.NAMES
REF = {"m": "m_thuong", "f": "f_thuong"}

# Kênh màu (cột trong bảng màu của từng người, xem scripts/human_look.gd).
K = {n: i for i, n in enumerate(["da", "so_mi", "ghi_le", "khoac", "ve", "quan", "tat", "giay", "day", "khan", "mu", "vien", "toc", "kim", "lot", "mat"])}
# Lớp vải trong mảng texture (thứ tự cố định, xem tools/nguoi/anh.py).
V = {n: i for i, n in enumerate(["lanh", "len", "da_bong", "da_san", "bo", "nhung", "xuong_ca", "gam", "ni", "long", "rom", "kim", "caro", "soc"])}


class Manh:
    def __init__(s, m, kenh, vai, lop=0, tris=600, mep=True, day=0.0025, hai=True, ten=""):
        s.m, s.kenh, s.vai, s.lop, s.tris, s.mep, s.day, s.hai, s.ten = m, K[kenh], V[vai], lop, tris, mep, day, hai, ten


class May:
    """Đồ nghề cho một giới."""

    def __init__(s, g):
        s.g = g; s.ten = REF[g]; s.d = than.dang(s.ten); s.mc = ma.moc(s.ten); s.J = {k: a for k, (a, _) in s.d["J"].items()}
        s.eo = s.mc["eo"] - (0.075 if g == "m" else 0.0)          # đường thắt lưng

    def than(s, lan):
        m = ma.ma(s.ten, lan).copy()
        m.a["nghi"] = m.v.copy(); m.a["goc"] = m.v.copy(); m.a["n"] = m.n()
        return m

    def sdf(s):
        return ma.sdf(s.ten)

    def duong_co(s, R, ha=0.0, rong=0.0):
        """Đường chân cổ: > 0 là phía dưới (thuộc áo)."""
        x, y, z = R.T
        zc = z - s.J["DEF-neck"][2]
        return (s.mc["co"] + 0.004 - ha - np.maximum(zc, 0) * 0.42 + np.maximum(-zc, 0) * 0.28) - y + rong * 0

    def w_vay(s, p, truoc=0.8, sau=0.62, goi=0.0):
        """Trọng số xương cho vạt buông dưới hông."""
        W = np.zeros((len(p), len(N)))
        h = s.mc["hong"]
        ben = smooth(-0.06, 0.06, p[:, 0])
        L = smooth(h + 0.03, h - 0.14, p[:, 1]) * np.where(p[:, 2] > 0, truoc, sau + (truoc - sau) * smooth(-0.08, 0.0, p[:, 2]))
        kg = smooth(s.mc["goi"] + 0.05, s.mc["goi"] - 0.25, p[:, 1]) * goi
        for S, b in (("L", ben), ("R", 1 - ben)):
            W[:, N.index("DEF-thigh." + S)] = L * b * (1 - kg); W[:, N.index("DEF-shin." + S)] = L * b * kg
        W[:, N.index("DEF-hips")] = 1 - L
        return W


def pn(m, it=8):
    n = muot(m.n(), m.f, it)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)


def phong(m, sd, day, it=0, mask=None, kc=None):
    """Đẩy mặt ra khỏi da `day` (theo đỉnh), làm mượt bớt khối cơ, không để chui vào da."""
    n = pn(m)
    v = m.v + n * day[:, None]
    if it:
        v = muot(v, m.f, it, 0.5, mask)
    kc = day * 0.75 if kc is None else kc
    for _ in range(3):
        d, g = sd.grad(v)
        v = v + g * np.maximum(kc - d, 0)[:, None]
    m.v = v
    m.a["nghi"] = v.copy()
    return m


def keo(m, lp, vt, w, **dac):
    """Kéo dài từ vòng biên lp: vt = danh sách vị trí từng hàng [(k,3)...], w = trọng số từng hàng."""
    k = len(lp); n0 = len(m.v)
    f = [m.f]
    prev = lp
    vs = [m.v]; ats = {q: [x] for q, x in m.a.items()}
    for r, p in enumerate(vt):
        cur = np.arange(k) + n0 + r * k
        i, j = np.arange(k), (np.arange(k) + 1) % k
        f.append(np.stack([prev[j], prev[i], cur[i]], 1)); f.append(np.stack([prev[j], cur[i], cur[j]], 1))
        vs.append(p)
        for q in ats:
            if q == "W":
                ats[q].append(w[r])
            elif q in ("R", "nghi", "goc"):
                ats[q].append(p)
            elif q == "truc":
                ats[q].append(np.zeros((k, 3)))
            elif q == "n":
                z = p - p.mean(0); z[:, 1] = 0; ats[q].append(z / (np.linalg.norm(z, axis=1, keepdims=True) + 1e-9))
            elif q in dac:
                ats[q].append(np.full(k, dac[q][r] if hasattr(dac[q], "__len__") else dac[q]))
            else:
                ats[q].append(m.a[q][lp])
        prev = cur
    return Luoi(np.concatenate(vs), np.concatenate(f), **{q: np.concatenate(x) for q, x in ats.items()})


def tha2(m, sd, ghim, off=0.006, gian=1.03, buoc=(1400, 700), tu=0.005, uon=(0.06, 0.05), min_lan=1, grav=5.0, its=2, keo_=0.95, xao=0.002, fric=0.25, damp=0.994, giu=None):
    """Thả vải hai độ phân giải. ghim(m) → (đỉnh, đích, độ cứng)."""
    fn = lambda x, mm: x(mm) if callable(x) else x
    if giu is not None:         # đồ may đo: giữ nhẹ mọi đỉnh gần dáng may
        gh0 = ghim

        def ghim(q):
            P, T, k = gh0(q); g = giu(q); i = np.setdiff1d(np.nonzero(g > 0)[0], P)
            return np.concatenate([P, i]), np.concatenate([T, q.a["nghi"][i]]), np.concatenate([np.asarray(k, float), g[i]])
    P, T, k = ghim(m)

    def trong(q):
        """Trọng lực: thân rủ xuống đất, tay áo rủ dọc cánh tay (trong game tay thường buông)."""
        g_ = np.tile([0.0, -grav, 0.0], (len(q.v), 1))
        if "truc" in q.a:
            a = smooth(0.2, 0.7, q.a["aw"])[:, None]
            g_ = g_ * (1 - 0.85 * a) + q.a["truc"] * grav * 0.9 * a
        return g_
    kw = dict(dt=1 / 240, its=its, damp=damp, keo=keo_, fric=fric)
    m.v = luoi.tha(m, sd, off=fn(off, m), gian=fn(gian, m), steps=buoc[0], grav=trong(m), pin=P, tgt=T, kp=k, uon=uon[0], xao=xao, nghi=m.a["nghi"], **kw)
    for i in range(min_lan):
        m = chia(m)
        P, T, k = ghim(m)
        m.v = luoi.tha(m, sd, off=fn(off, m), gian=fn(gian, m), steps=buoc[1], grav=trong(m), pin=P, tgt=T, kp=k, uon=uon[1], xao=0.0003, nghi=m.a["nghi"], tu=tu, **kw)
    m.v = muot(m.v, m.f, 2, 0.4, taubin=True)
    return m


def va(m, dk, day, vien=0.008, kenh="ve", vai="len", tris=200, day_vao=0.001, **kw):
    """Miếng đắp trên mặt áo: cắt theo các hàm dk (> 0 giữ) rồi nâng lên `day`, mép cong xuống."""
    x = m
    for s in dk:
        x = cat(x, s(x))
        if len(x.f) == 0:
            return None
    d = luoi.kc_bien(x.v, x.f, vien)
    n = pn(x, 3)
    x = x.copy()
    x.v = x.v + n * (day_vao + (day - day_vao) * np.sqrt(np.clip(d / vien, 0, 1)))[:, None]
    return Manh(x, kenh, vai, tris=tris, **kw)


def nut(c, n, w, r=0.0085, kenh="kim", up=(0, 1, 0)):
    """Một cúc tròn: chỏm cầu 8 cạnh. c tâm, n hướng ra, w trọng số."""
    n = n / np.linalg.norm(n)
    t = np.cross(up, n); t /= np.linalg.norm(t); b = np.cross(n, t)
    v = [c + n * r * 0.62]
    for rr, h in ((0.72, 0.45), (1.0, 0.0)):
        for i in range(8):
            a = np.pi * 2 * i / 8
            v.append(c + (t * np.cos(a) + b * np.sin(a)) * r * rr + n * r * h)
    f = []
    for i in range(8):
        j = (i + 1) % 8
        f += [(0, 1 + i, 1 + j), (1 + i, 9 + i, 9 + j), (1 + i, 9 + j, 1 + j)]
    v = np.array(v)
    return v, np.array(f), np.repeat(w[None], len(v), 0)


def cac_nut(m, ps, r=0.0085, kenh="kim", ten="nut"):
    """Cúc tại các điểm ps (chiếu lên mặt m)."""
    t = cKDTree(m.v); n = pn(m, 6)
    vs, fs, ws, o = [], [], [], 0
    for p in ps:
        _, i = t.query(p)
        v, f, w = nut(m.v[i] + n[i] * 0.001, n[i], m.a["W"][i], r)
        vs.append(v); fs.append(f + o); ws.append(w); o += len(v)
    v = np.concatenate(vs)
    return Manh(Luoi(v, np.concatenate(fs), R=v, W=np.concatenate(ws)), kenh, "kim", tris=0, mep=False, hai=False, ten=ten)


def vong_quanh(pts, y0, y1, hang, cot, ra, lum=None):
    """Đai vòng quanh người giữa hai độ cao: lấy bao lồi mặt cắt của đám điểm pts. ra(θ, t) → độ dôi (m)."""
    rows = []
    th = np.linspace(0, 2 * np.pi, cot, endpoint=False)
    for t in np.linspace(0, 1, hang):
        y = y0 + (y1 - y0) * t
        q = pts[np.abs(pts[:, 1] - y) < 0.012][:, [0, 2]]
        h = q[ConvexHull(q).vertices]; c = h.mean(0)
        ro = bao(h - c, th) + ra(th, t)
        rows.append(np.stack([c[0] + np.sin(th) * ro, np.full(cot, y) + (0 if lum is None else lum(th, t)), c[1] + np.cos(th) * ro], 1))
    return rows


def bao(h, th):
    """Bán kính bao lồi h (quanh gốc) theo góc th (0 = +z)."""
    d = np.stack([np.sin(th), np.cos(th)], 1)
    a, b = h, np.roll(h, -1, 0)
    e = b - a
    out = np.full(len(th), 0.0)
    for k in range(len(h)):
        den = d[:, 0] * e[k, 1] - d[:, 1] * e[k, 0]
        with np.errstate(divide="ignore", invalid="ignore"):
            t = (a[k, 0] * e[k, 1] - a[k, 1] * e[k, 0]) / den
            u = (a[k, 0] * d[:, 1] - a[k, 1] * d[:, 0]) / den
        ok = (np.abs(den) > 1e-12) & (t > 0) & (u >= -1e-9) & (u <= 1 + 1e-9)
        out = np.where(ok, np.maximum(out, np.nan_to_num(t)), out)
    # mượt theo góc
    for _ in range(3):
        out = (np.roll(out, 1) + 2 * out + np.roll(out, -1)) / 4
    return out


def ong(rows, W, kin=True, day=0.0, dong=False):
    """Lưới từ các hàng điểm (mỗi hàng là vòng kín nếu kin)."""
    R = np.stack(rows); h, k = R.shape[:2]
    v = R.reshape(-1, 3)
    f = []
    for r in range(h - 1):
        i = np.arange(k if kin else k - 1); j = (i + 1) % k
        a, b, c, d = r * k + i, r * k + j, (r + 1) * k + j, (r + 1) * k + i
        f += [np.stack([a, b, c], 1), np.stack([a, c, d], 1)]
    return Luoi(v, np.concatenate(f), R=v.copy(), W=W(v) if callable(W) else W)


def w_gan(src, W, p, k=6):
    """Trọng số lấy trung bình của k đỉnh gần nhất."""
    d, i = cKDTree(src).query(p, k=k)
    w = 1 / (d + 0.004) ** 2; w /= w.sum(1, keepdims=True)
    return (W[i] * w[:, :, None]).sum(1)


# ====================== Các món ======================
def _ao(g, lan, y_duoi, tay, ha_co=0.0, them=None):
    """Vùng thân trên + tay. y_duoi: hàm R → >0 giữ (gấu); tay: toạ độ dọc tay nơi hết áo."""
    s = May(g); M = s.than(lan)
    m = cat(M, s.duong_co(M.a["R"], ha_co))
    m = cat(m, m.a["R"][:, 1] - y_duoi)
    m = cat(m, np.where(m.a["tay"] > 0, tay - m.a["tay"], 1.0))
    for f in them or []:
        m = cat(m, f(m))
    return s, m


def ru_thang(s, m, eo):
    """Thân áo rộng: từ chỗ nhô nhất của ngực / bả vai vải rủ gần thẳng xuống lưng quần, không ôm theo người."""
    v = m.v.copy(); th = np.arctan2(v[:, 0], v[:, 2]); than_ = m.a["aw"] < 0.45; nc = s.mc["vai"]
    ng = np.linspace(-np.pi, np.pi, 73); r = np.hypot(v[:, 0], v[:, 2]); tren = than_ & (v[:, 1] < nc - 0.04) & (v[:, 1] > eo + 0.10)
    i = np.clip(((th + np.pi) / (2 * np.pi) * 72).astype(int), 0, 71); R = np.zeros(72); Y = np.full(72, eo + 0.2)
    for k in range(72):
        q = np.nonzero(tren & (i == k))[0]
        if len(q):
            j = q[np.argmax(r[q])]; R[k] = r[j]; Y[k] = v[j, 1]
    for _ in range(4):
        R = (np.roll(R, 1) + 2 * R + np.roll(R, -1)) / 4; Y = (np.roll(Y, 1) + 2 * Y + np.roll(Y, -1)) / 4
    c = np.append(R, R[0]); yc = np.append(Y, Y[0]); goc = np.append(np.arange(72), 72) / 72 * 2 * np.pi - np.pi + np.pi / 72
    rt = np.interp(th, goc, c); yt = np.interp(th, goc, yc); t = np.clip((yt - v[:, 1]) / np.maximum(yt - eo, 0.05), 0, 1)
    dich = rt * (1 - 0.13 * t ** 1.5); k = smooth(0.0, 0.25, t) * smooth(eo - 0.015, eo + 0.05, v[:, 1]) * smooth(0.45, 0.10, m.a["aw"])
    nd = np.maximum(r, dich); f = 1 + (nd / np.maximum(r, 1e-4) - 1) * k
    v[:, 0] *= f; v[:, 2] *= f
    v = muot(v, m.f, 60, 0.5, smooth(0.30, 0.10, m.a["aw"]) * smooth(eo - 0.01, eo + 0.03, v[:, 1]) * smooth(nc + 0.01, nc - 0.05, v[:, 1]))      # xoá vết núm vú, rốn
    # Nếp rút: túm ở lưng quần, nhạt dần lên ngực; thưa và lệch để không đều như lò xo.
    len_ = 0.35 + 0.65 * (0.5 + 0.5 * np.sin(th * 5 + 0.7)) * (0.5 + 0.5 * np.sin(th * 3 - 1.1))
    y = (v[:, 1] - eo) / 0.30
    a = 0.0085 * smooth(0.40, 0.10, m.a["aw"]) * smooth(-0.06, 0.12, y) * np.clip(1 - y / (0.35 + 0.75 * len_), 0, 1) ** 0.8
    f = 1 + a * (np.sin(th * 19 + 1.6 * np.sin(th * 3 + 0.4) + y * 1.2) + 0.55 * np.sin(th * 31 + 2.0 * np.sin(th * 2) - y * 1.8)) / np.maximum(np.hypot(v[:, 0], v[:, 2]), 0.05)
    v[:, 0] *= f; v[:, 2] *= f
    return v


def so_mi(g, xan=False, ho=0.0, rong=1.0):
    """Sơ mi vải lanh: thân rộng nhét trong quần, tay phồng túm cổ tay (xan: xắn lên quá khuỷu). ho: xẻ ngực (m)."""
    tay = 1.02 if xan else 1.90
    s = May(g)
    s, m = _ao(g, 1, s.eo - 0.06, tay)
    sd = s.sdf(); eo = s.eo; co = s.mc["co"]
    if ho > 0:
        x, y, z = m.a["R"].T
        day_xe = co - 0.045 - ho
        m = cat(m, np.where((z > 0) & (y > day_xe - 0.02), np.abs(x) - np.maximum(0.0, (y - day_xe)) * 0.36 + 0.0, np.where(z > 0, 0.02, 1.0)))
    t = np.clip(m.a["tay"], 0, 2); a = np.clip(m.a["aw"], 0, 1)
    dai = t / tay
    day = 0.018 * rong * (1 - a) + a * (0.012 + 0.016 * rong * np.sin(np.clip(dai, 0, 1) * np.pi * 0.78 + 0.25))
    day *= np.clip((co - m.a["R"][:, 1] + 0.02) / 0.09, 0.2, 1)
    m = phong(m, sd, day, it=6)
    m.v = ru_thang(s, m, eo); m.a["nghi"] = m.v.copy()

    def ghim(q):
        R, n, goc = q.a["R"], q.a["n"], q.a["goc"]
        b = np.unique(border(q.f)); t = q.a["tay"]
        nk = b[(R[b, 1] > s.mc["vai"] - 0.03) & (t[b] < 0.9)]
        if ho > 0:
            nk = nk[np.abs(s.duong_co(R[nk])) < 0.004]
        cu = b[t[b] > tay - 0.06]
        e = np.nonzero((np.abs(R[:, 1] - (eo - 0.03)) < 0.012) & (q.a["aw"] < 0.3))[0]
        return (np.concatenate([nk, cu, e]), np.concatenate([goc[nk] + n[nk] * 0.005, goc[cu] + n[cu] * (0.010 if xan else 0.005), goc[e] + n[e] * 0.008]),
                np.concatenate([np.ones(len(nk)), np.ones(len(cu)), np.full(len(e), 0.3)]))
    gi = lambda q: np.where(q.a["aw"] > 0.4, 1.03 if xan else 1.04, 1.02)
    m = tha2(m, sd, ghim, gian=gi, its=4, grav=4.0, uon=(0.05, 0.035), giu=lambda q: 0.022 * smooth(0.35, 0.05, q.a["aw"]))
    m = cat(m, m.v[:, 1] - (eo - 0.045))
    out = [Manh(m, "so_mi", "lanh", lop=1, tris=2600, ten="so_mi")]
    # Cổ tay / vạt xắn: dải vải quấn quanh.
    for S in "LR":
        out.append(_co_tay(s, m, S, tay, 0.055 if xan else 0.030, 0.007 if xan else 0.004, "so_mi", "lanh", phong_=0.010 if xan else 0.003))
    # Bâu áo: nẹp cổ gập.
    if ho > 0:
        out.append(_bau(s, m, "so_mi", "lanh", cao=0.028, ra=0.045, ho=0.05))
    else:
        out.append(_bau(s, m, "so_mi", "lanh", cao=0.030, ra=0.032, ho=0.012))
    return out


def _co_tay(s, m, S, tay, rong, day, kenh, vai, phong_=0.003, loe=0.0, lop=1, tris=110):
    """Ống ngắn ôm quanh tay ở toạ độ dọc `tay` (cổ tay áo, vạt xắn, tay lật)."""
    a, b = s.J["DEF-upper_arm." + S], s.J["DEF-forearm." + S]; c = s.J["DEF-hand." + S]
    if tay > 1:
        o = b + (c - b) * (tay - 1); ax = (c - b) / np.linalg.norm(c - b)
    else:
        o = a + (b - a) * tay; ax = (b - a) / np.linalg.norm(b - a)
    M = ma.ma(s.ten, 1)
    u = np.cross(ax, [0, 0, 1.0]); u /= np.linalg.norm(u); w = np.cross(ax, u)
    th = np.linspace(0, 2 * np.pi, 28, endpoint=False)
    rows = []
    sg = 1 if S == "L" else -1
    lay = (M.v[:, 0] * sg > 0) & (M.a["aw"] > 0.5)
    src = np.concatenate([M.v[lay], m.v[(m.v[:, 0] * sg > 0) & (m.a["aw"] > 0.5)]]) if m is not None else M.v[lay]
    prof = [(-0.5, 0.0), (-0.5, 1.0), (-0.25, 1.15), (0.0, 1.2), (0.25, 1.15), (0.5, 1.0), (0.5, -0.4)]
    for t, dd in prof:
        oo = o + ax * (t * rong)
        q = M.v[lay] - oo; h = q @ ax; k = (np.abs(h) < 0.008) & (np.linalg.norm(q, axis=1) < (0.085 if tay < 1.5 else 0.058)) & (M.a["tay"][lay] < 2.02)
        P = np.stack([q[k] @ u, q[k] @ w], 1)
        hh = P[ConvexHull(P).vertices]; cc = hh.mean(0)
        r = bao(hh - cc, th) + 0.003 + phong_ + day * dd + loe * (0.5 - t)
        r = r + 0.0012 * np.sin(th * 7 + t * 5) * (day > 0.005)
        rows.append(oo + u * (cc[0] + np.sin(th) * r)[:, None] + w * (cc[1] + np.cos(th) * r)[:, None])
    if S == "R":
        rows = [r[::-1] for r in rows]
    W = lambda p: w_gan(M.v[lay], M.a["W"][lay], p)
    x = ong(rows, W)
    n = x.n(); cen = x.v.mean(0)
    if ((x.v - cen) * n).sum() < 0:
        x.f = x.f[:, ::-1]
    return Manh(x, kenh, vai, lop=lop, tris=tris, ten="co_tay" + S)


def _bau(s, m, kenh, vai, cao=0.03, ra=0.035, ho=0.02, lop=1, tris=260, cung=0.0, day=0.004):
    """Cổ áo: từ đường chân cổ dựng lên `cao` rồi gập xuống `ra`. ho: hở trước (nửa bề ngang)."""
    M = ma.ma(s.ten, 1)
    x = cat(M, s.duong_co(M.a["R"], -0.03)); x = cat(x, -s.duong_co(x.a["R"], 0.10))
    x = x.sub(np.abs(x.v[x.f].mean(1)[:, 0]) < s.mc["vai_x"] * 0.8)
    cen = np.array([0, 0, s.J["DEF-neck"][2] + 0.012])
    th = np.linspace(0, 2 * np.pi, 56, endpoint=False)
    # Chân cổ: đường duong_co = 0 trên da.
    q = M.v[np.abs(s.duong_co(M.a["R"], 0.0)) < 0.005]
    q = q[np.abs(q[:, 0]) < 0.12]
    ang = np.arctan2(q[:, 0], q[:, 2] - cen[2]); rad = np.hypot(q[:, 0], q[:, 2] - cen[2])

    def lay(gia):
        o = np.zeros(len(th)); w = 0.16
        for i, a in enumerate(th):
            d = np.angle(np.exp(1j * (ang - a))); k = np.exp(-(d / w) ** 2)
            o[i] = (gia * k).sum() / k.sum()
        return o
    r0, y0 = lay(rad), lay(q[:, 1])
    truoc = np.abs(np.angle(np.exp(1j * th)))                       # góc tính từ chính diện
    mo = smooth(ho / 0.075, ho / 0.075 + 0.35, truoc)             # 0 ở khe trước → 1
    rows = []
    prof = [(0.0, 0.0, 0.002), (0.45, 0.0, 0.004), (0.85, 0.0, 0.007), (1.0, 0.0, 0.011), (0.96, 0.0, 0.016), (0.70, 0.18, 0.021), (0.2, 0.6, 0.026), (-0.2, 1.0, 0.030)]
    if cung:       # cổ đứng, không gập
        prof = [(0.0, 0, 0.002), (0.5, 0, 0.004), (1.0, 0, 0.005), (1.0, 0, 0.005 + day), (0.5, 0, 0.005 + day), (0.0, 0, 0.004 + day)]
    for h, xg, dd in prof:
        up = h * cao * (0.55 + 0.45 * mo) if h > 0 else h * 0.02
        r = r0 + dd * (0.75 + 0.25 * mo) + xg * ra * 0.55
        yy = y0 + up - xg * ra * 0.55
        rows.append(np.stack([cen[0] + np.sin(th) * r, yy, cen[2] + np.cos(th) * r], 1))
    W = lambda p: w_gan(M.v, M.a["W"], p, 10)
    y = ong(rows, W)
    y.a["tr"] = np.tile(truoc, len(rows))
    y.f = y.f[:, ::-1] if ((y.v - y.v.mean(0)) * y.n()).sum() < 0 else y.f
    hang = np.repeat(np.linspace(0, 1, len(rows)), len(th))
    y = cat(y, y.a["tr"] - (ho / 0.075) * (1 + 0.9 * hang * (0 if cung else 1)))
    return Manh(y, kenh, vai, lop=lop, tris=tris, ten="bau")


def quan_tum(g, rong=1.0, dai=1.17, loe=0.0, kenh="quan", vai="len", ten="quan"):
    """Quần túm gối (dai < 1.3) hoặc quần thuỷ thủ ống rộng (loe > 0)."""
    s = May(g); M = s.than(1); sd = s.sdf(); eo = s.eo
    R = M.a["R"]
    m = cat(M, (eo + 0.012) - R[:, 1])
    m = m.sub(m.a["aw"][m.f].max(1) < 0.3)
    m = cat(m, np.where(m.a["chan"] > 0, dai - m.a["chan"], 1.0))
    c = np.clip(m.a["chan"], 0, 2); R = m.a["R"]
    k = smooth(eo, s.mc["hang"] + 0.02, R[:, 1])
    day = 0.006 + k * 0.020 * rong
    if loe:
        day += loe * smooth(0.25, dai, c)
    else:
        day *= 1 - 0.72 * smooth(0.75, dai, c)
        day += (R[:, 2] < 0) * 0.010 * smooth(0.10, 0.0, np.abs(R[:, 1] - s.mc["hong"]))       # đũng sau rộng
    # Mặt trong đùi: hai ống không lấn nhau.
    n = pn(m)
    trong = smooth(0.2, 0.8, -n[:, 0] * np.sign(R[:, 0])) * (c > 0) * (R[:, 1] < s.mc["hang"])
    tran = np.maximum(np.abs(R[:, 0]) - 0.006, 0.004)
    day = np.where(trong > 0, np.minimum(day, day * (1 - trong) + np.minimum(day, tran * 0.8) * trong), day)
    giua = smooth(0.075, 0.03, np.abs(R[:, 0])) * smooth(s.mc["hang"] - 0.03, s.mc["hang"] + 0.01, R[:, 1]) * smooth(eo + 0.0, eo - 0.05, R[:, 1])
    m = phong(m, sd, day, it=60, mask=giua, kc=day * 0.6)          # vải bắc cầu qua khe mông, đũng trước
    m = phong(m, sd, day * 0.0, it=8, kc=day * 0.6)

    def ghim(q):
        R, n, goc = q.a["R"], q.a["n"], q.a["goc"]
        b = np.unique(border(q.f))
        w = b[R[b, 1] > eo - 0.02]
        o = [w]; t = [goc[w] + n[w] * 0.009]
        if not loe:
            g_ = b[q.a["chan"][b] > dai - 0.06]; o.append(g_); t.append(goc[g_] + n[g_] * 0.007)
        return np.concatenate(o), np.concatenate(t), np.ones(sum(map(len, o)))
    off = lambda q: 0.006 + 0.002 * (q.a["R"][:, 1] > s.mc["hang"])
    m = tha2(m, sd, ghim, off=off, gian=1.035 if not loe else 1.02, its=3, uon=(0.10, 0.08))
    out = [Manh(m, kenh, vai, lop=2, tris=2000, ten=ten)]
    # Cạp quần.
    pts = np.concatenate([m.v[m.v[:, 1] > eo - 0.05], M.v[M.a["aw"] < 0.2]])
    rows = vong_quanh(pts, eo - 0.030, eo + 0.014, 5, 44, lambda th, t: 0.0035 + 0.002 * np.sin(np.pi * t))
    rows = [rows[0] * 1.0] + rows
    out.append(Manh(ong(rows[1:], lambda p: w_gan(M.v, M.a["W"], p, 10)), kenh, vai, lop=2, tris=150, ten="cap"))
    if not loe and dai < 1.4:
        for S in "LR":
            out.append(_ong_chan(s, S, dai - 0.02, 0.030, 0.0030, kenh, vai, lop=2, m=m))
    return out


def _ong_chan(s, S, c, rong, day, kenh, vai, lop=2, tris=100, loe=0.0, m=None):
    M = ma.ma(s.ten, 1); sg = 1 if S == "L" else -1
    a, b, e = s.J["DEF-thigh." + S], s.J["DEF-shin." + S], s.J["DEF-foot." + S]
    o, ax = (b + (e - b) * (c - 1), e - b) if c > 1 else (a + (b - a) * c, b - a)
    ax = ax / np.linalg.norm(ax)
    u = np.cross(ax, [0, 0, 1.0]); u /= np.linalg.norm(u); w = np.cross(ax, u)
    lay = (M.v[:, 0] * sg > 0) & (M.a["lw"] > 0.5)
    th = np.linspace(0, 2 * np.pi, 28, endpoint=False); rows = []
    for t, dd in [(-0.5, 0.2), (-0.5, 1.0), (0.0, 1.15), (0.5, 1.0), (0.5, 0.2)]:
        oo = o + ax * t * rong; q = (M.v[lay] if m is None else np.concatenate([M.v[lay], m.v[m.v[:, 0] * sg > 0]])) - oo; k = (np.abs(q @ ax) < 0.008) & (np.linalg.norm(q, axis=1) < 0.13)
        P = np.stack([q[k] @ u, q[k] @ w], 1); hh = P[ConvexHull(P).vertices]; cc = hh.mean(0)
        r = bao(hh - cc, th) + day * dd + loe * t
        rows.append(oo + u * (cc[0] + np.sin(th) * r)[:, None] + w * (cc[1] + np.cos(th) * r)[:, None])
    x = ong(rows, lambda p: w_gan(M.v[lay], M.a["W"][lay], p))
    if ((x.v - x.v.mean(0)) * x.n()).sum() < 0:
        x.f = x.f[:, ::-1]
    return Manh(x, kenh, vai, lop=lop, tris=tris, ten="ong" + S)


def tat(g):
    """Tất dài ôm bắp chân, chùng nhẹ ở cổ chân."""
    s = May(g); M = s.than(1)
    m = cat(M, np.where(M.a["chan"] > 0, M.a["chan"] - 1.02, -1.0))
    v0 = m.v.copy()
    m.v = muot(m.v, m.f, 10, 0.5, 0.4 * (m.v[:, 1] > s.mc["mat_ca"] + 0.02))
    n = pn(m, 3); c = m.a["chan"]; y = m.v[:, 1]
    nhan = smooth(1.60, 1.86, c) * (y > 0.05)
    th = np.arctan2(m.v[:, 0] - np.sign(m.v[:, 0]) * 0.13, m.v[:, 2])
    m.v = m.v + n * (0.003 + nhan * 0.0022 * (1 + np.sin(y * 420 + 1.6 * np.sin(th * 2 + y * 60))))[:, None]
    return [Manh(m, "tat", "lanh", lop=1, tris=520, ten="tat")]


def ghi_le(g, mo=False, vai="len", kenh="ghi_le", dai=0.10, nuts=True):
    """Ghi-lê. mo: mở phanh, không cài (kiểu cướp biển)."""
    s = May(g); eo = s.eo; co = s.mc["co"]; sd = s.sdf()
    s, m = _ao(g, 1, eo - dai - 0.06, 9.0)
    vx = s.mc["vai_x"]
    def nach(q):
        x, y, z = q.a["R"].T
        # Vòng nách: trong vai 1,5 cm, khoét xuống 5 cm dưới nách.
        r = np.hypot((np.abs(x) - (vx + 0.030)) / 0.055, (y - (s.mc["vai"] - 0.035)) / 0.115)
        return np.where(np.abs(x) > vx + 0.03, -1.0, r - 1.0)
    m = cat(m, nach(m)); m = m.sub(np.abs(m.v[m.f].mean(1)[:, 0]) < vx + 0.05)
    lab = _to_nhat(m); m = lab
    def co_v(q):
        x, y, z = q.a["R"].T
        day_v = co - (0.24 if not mo else 0.40)
        w = np.maximum(y - day_v, 0) * (0.30 if not mo else 0.16) + (0.045 if mo else -0.02)
        if mo:
            w = 0.042 + 0.030 * smooth(eo + 0.05, eo - 0.15, y) + 0.028 * smooth(co - 0.18, co, y)
        return np.where(z > 0, np.abs(x) - w, 1.0)
    m = cat(m, co_v(m))
    # Vạt: hai mũi nhọn phía trước.
    x, y, z = m.a["R"].T
    m = cat(m, y - (eo - dai + np.where(z > 0, -0.035 * (1 - np.abs(np.abs(x) - 0.07) / 0.07), 0.02) + 0.0))
    R = m.a["R"]
    m = phong(m, sd, np.full(len(m.v), 0.016) + 0.006 * smooth(eo + 0.02, eo - 0.12, R[:, 1]), it=26 if g == "m" else 70, kc=np.full(len(m.v), 0.013))

    def ghim(q):
        R, n = q.a["R"], q.a["n"]; b = np.unique(border(q.f))
        nk = b[R[b, 1] > s.mc["vai"] - 0.01]
        return nk, q.a["nghi"][nk], np.full(len(nk), 0.5)
    m = tha2(m, sd, ghim, off=0.013, gian=1.004, buoc=(500, 350), uon=(0.45, 0.40), its=4, tu=0.0, xao=0.0008, giu=lambda q: np.full(len(q.v), 0.03) * smooth(eo - 0.10, eo, q.a["R"][:, 1]) + 0.006)
    out = [Manh(m, kenh, vai, lop=3, tris=1300, ten="ghi_le")]
    if nuts:
        ys = np.linspace(co - 0.20, eo - 0.05, 9) if not mo else np.linspace(co - 0.12, eo - 0.02, 8)
        f = pn(m)
        ps = []
        for yy in ys:
            xx = 0.012 if not mo else -0.062
            k = np.nonzero((np.abs(m.v[:, 1] - yy) < 0.01) & (m.v[:, 2] > 0))[0]
            if len(k):
                ps.append(m.v[k[np.argmin(np.abs(m.v[k, 0] - xx))]])
        out.append(cac_nut(m, ps, r=0.0068))
        if not mo:
            # Nẹp cài: gờ dọc giữa ngực.
            out.append(va(m, [lambda q: 0.017 - np.abs(q.v[:, 0]), lambda q: q.v[:, 2], lambda q: co - 0.17 - q.v[:, 1]], 0.0022, 0.004, kenh, vai, tris=90, ten="nep", lop=3))
    return [o for o in out if o]


def _to_nhat(m):
    """Giữ mảnh liền lớn nhất."""
    from scipy import sparse
    n = len(m.v); f = m.f
    A = sparse.coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n, n))
    k, l = sparse.csgraph.connected_components(A, directed=False)
    c = np.bincount(l[f[:, 0]], minlength=k)
    return m.sub(l[f[:, 0]] == np.argmax(c))


def _to_nhat2(m):
    """Mảnh liền lớn nhất mỗi bên trái / phải."""
    from scipy import sparse
    n = len(m.v); f = m.f
    A = sparse.coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n, n))
    k, l = sparse.csgraph.connected_components(A, directed=False)
    c = np.bincount(l[f[:, 0]], minlength=k)
    return m.sub(np.isin(l[f[:, 0]], np.argsort(-c)[:2]))


def ao_khoac(g, dai=0.60, tay=1.80, kieu="si_quan"):
    """Áo khoác dài: thân ôm, vạt xoè tới trên gối, tay lật lớn, ve áo, nắp túi, cúc. kieu: si_quan | linh | dan."""
    s = May(g); eo = s.eo; co = s.mc["co"]; sd = s.sdf(); hong = s.mc["hong"]
    y_cat = hong + 0.02
    s, m = _ao(g, 1, y_cat, tay)
    R = m.a["R"]; t = np.clip(m.a["tay"], 0, 2); a = np.clip(m.a["aw"], 0, 1)
    day = 0.022 * (1 - a) + a * (0.020 + 0.006 * np.sin(t / tay * np.pi))
    day *= np.clip((co - R[:, 1] + 0.03) / 0.08, 0.55, 1)
    m = phong(m, sd, day, it=22, kc=day * 0.8)
    # Vạt áo.
    lp = [l for l in loops(m.f) if np.ptp(m.a["R"][l][:, 1]) < 0.02 and abs(m.a["R"][l][:, 1].mean() - y_cat) < 0.01][0]
    p0 = m.v[lp]; c0 = np.array([0, 0, p0[:, 2].mean()])
    rad = p0 - c0; rad[:, 1] = 0; rn = rad / np.linalg.norm(rad, axis=1, keepdims=True)
    hang = 26; vt, ws = [], []
    ben = np.abs(rn[:, 0]) ** 2
    for r in range(1, hang + 1):
        u = r / hang; yy = y_cat + (dai - y_cat) * u
        loe = 0.085 * u + 0.055 * u * ben + 0.05 * u * np.maximum(-rn[:, 2], 0)
        xep = 0.012 * u * np.sin(np.arctan2(rn[:, 0], rn[:, 2]) * 14) * (0.35 + ben)
        p = p0 + rn * (loe + xep)[:, None]; p[:, 1] = yy
        vt.append(p); ws.append(s.w_vay(p, 0.94, 0.92))
    m = keo(m, lp, vt, ws, tay=-1.0, chan=-1.0, aw=0.0, lw=1.0)
    # Hông: trọng số chuyển dần sang vạt.
    k = smooth(y_cat + 0.10, y_cat, m.a["R"][:, 1]) * (m.a["aw"] < 0.3)
    m.a["W"] = m.a["W"] * (1 - k[:, None]) + s.w_vay(m.a["R"], 0.94, 0.92) * k[:, None]

    def mep(y):
        """Mép trước: nửa khoảng hở theo độ cao."""
        w = np.interp(y, [dai - 0.05, eo - 0.12, eo + 0.03, co - 0.16, co - 0.04, co + 0.05], [0.135, 0.075, 0.048, 0.050, 0.052, 0.045])
        return w
    m = cat(m, np.where(m.a["R"][:, 2] > 0.0, np.abs(m.a["R"][:, 0]) - mep(m.a["R"][:, 1]), 1.0))
    # Xẻ sau lưng từ eo xuống.
    m = cat(m, np.where((m.a["R"][:, 2] < 0) & (m.a["R"][:, 1] < eo - 0.10), np.abs(m.a["R"][:, 0]) - 0.004 * smooth(eo - 0.10, eo - 0.2, m.a["R"][:, 1]), 1.0))
    m.a["n"] = pn(m)

    def ghim(q):
        R = q.a["R"]; b = np.unique(border(q.f))
        nk = b[(R[b, 1] > s.mc["vai"] + 0.02) & (q.a["tay"][b] < 0.8)]
        cu = b[q.a["tay"][b] > tay - 0.05]
        tr = b[(R[b, 2] > 0) & (R[b, 1] > eo - 0.04) & (R[b, 1] <= s.mc["vai"] + 0.02) & (q.a["tay"][b] < 0.5)]
        i = np.concatenate([nk, cu, tr])
        return i, q.a["nghi"][i], np.concatenate([np.ones(len(nk)), np.full(len(cu), 0.4), np.full(len(tr), 0.20)])
    off = lambda q: np.where(q.a["R"][:, 1] < eo - 0.02, 0.024, 0.017) * np.where(q.a["aw"] > 0.4, 0.95, 1)
    m = tha2(m, sd, ghim, off=off, gian=lambda q: np.where(q.a["aw"] > 0.4, 1.02, 1.004), buoc=(900, 500), uon=(0.35, 0.28), its=4, tu=0.006, xao=0.001,
             giu=lambda q: np.where(q.a["aw"] > 0.4, 0.0, 0.035 * smooth(eo - 0.08, eo + 0.03, q.a["R"][:, 1])))
    out = [Manh(m, "khoac", "len", lop=4, tris=3400, ten="khoac")]
    # Tay lật.
    ve_ = "ve" if kieu != "dan" else "khoac"
    for S in "LR":
        out.append(_co_tay(s, m, S, tay - 0.17, 0.115, 0.010, ve_, "len", phong_=0.020, loe=0.016, lop=5, tris=170))
    x = lambda q: np.abs(q.a["R"][:, 0]) - mep(q.a["R"][:, 1])
    tru = lambda q: q.a["R"][:, 2]
    if kieu in ("si_quan", "linh"):
        rong = 0.052 if kieu == "si_quan" else 0.044
        for sg in (1, -1):
            out.append(va(m, [lambda q: q.a["R"][:, 0] * sg, tru, lambda q: rong - x(q) + 0.030 * smooth(co - 0.20, co - 0.05, q.a["R"][:, 1]), lambda q: q.a["R"][:, 1] - (eo - 0.01), lambda q: s.mc["vai"] + 0.045 - q.a["R"][:, 1],
                              lambda q: 0.35 - q.a["tay"]], 0.0042, 0.006, "ve", "len", tris=170, ten="ve", lop=5))
    # Nắp túi hai bên hông.
    for sg in (1, -1):
        g_ = lambda q: np.degrees(np.arctan2(q.a["R"][:, 0] * sg, q.a["R"][:, 2]))
        out.append(va(m, [lambda q: 21 - np.abs(g_(q) - 62), lambda q: q.a["R"][:, 1] - (eo - 0.165 + 0.014 * np.cos(np.radians((g_(q) - 62) * 8))), lambda q: (eo - 0.105) - q.a["R"][:, 1]],
                      0.0045, 0.006, "khoac", "len", tris=60, ten="tui", lop=5))
    if kieu == "linh":       # vạt lật lộ lót: góc dưới vạt trước và sau
        for sg in (1, -1):
            for tr in (1, -1):
                if tr > 0:
                    dk = [lambda q: q.a["R"][:, 0] * sg, tru, lambda q: 0.02 + 0.115 * (hong - 0.02 - q.a["R"][:, 1]) / 0.36 - x(q), lambda q: hong - 0.03 - q.a["R"][:, 1]]
                else:
                    dk = [lambda q: q.a["R"][:, 0] * sg, lambda q: -q.a["R"][:, 2], lambda q: 0.105 * (hong - 0.05 - q.a["R"][:, 1]) / 0.33 - np.abs(q.a["R"][:, 0]), lambda q: hong - 0.06 - q.a["R"][:, 1]]
                out.append(va(m, dk, 0.004, 0.006, "ve", "len", tris=90, ten="vat_lat", lop=5))
    out = [o for o in out if o]
    # Cúc: dọc hai ve, trên tay lật, nắp túi, sau eo.
    f = pn(m); ps = []
    R = m.a["R"]; X = np.abs(R[:, 0]) - mep(R[:, 1])
    for sg in (1, -1):
        for yy in np.linspace(co - 0.10, eo - 0.03 if kieu != "dan" else eo - 0.20, 8 if kieu != "dan" else 10):
            k = np.nonzero((np.abs(R[:, 1] - yy) < 0.010) & (R[:, 2] > 0) & (R[:, 0] * sg > 0))[0]
            if len(k):
                ps.append(m.v[k[np.argmin(np.abs(X[k] - (0.036 if kieu != "dan" else 0.014)))]] + np.array([0, 0, 0.004]))
        k = np.nonzero((np.abs(R[:, 1] - (eo - 0.03)) < 0.01) & (R[:, 2] < 0) & (R[:, 0] * sg > 0))[0]
        ps.append(m.v[k[np.argmin(np.abs(np.abs(R[k, 0]) - 0.055))]])
    nn = cac_nut(m, ps, r=0.0095)
    nn.m.v = nn.m.v + 0.0
    nn.lop = 6
    out.append(nn)
    out.append(_bau(s, m, "ve" if kieu != "dan" else "khoac", "len", cao=0.040, ra=0.050 if kieu != "linh" else 0.040, ho=0.030, lop=5, tris=260))
    # dời cổ áo ra ngoài lớp sơ mi / khăn
    b = out[-1].m; n_ = b.v - np.array([0, 0, s.J["DEF-neck"][2] + 0.01]); n_[:, 1] = 0
    b.v = b.v + n_ / np.linalg.norm(n_, axis=1, keepdims=True) * 0.017 + np.array([0, -0.006, 0])
    return out


def ao_ngan(g):
    """Áo khoác ngắn của lính thuỷ: tới dưới eo, hai hàng cúc, tay túm."""
    s = May(g); eo = s.eo; co = s.mc["co"]; sd = s.sdf(); tay = 1.86
    s, m = _ao(g, 1, eo - 0.085, tay)
    R = m.a["R"]; t = np.clip(m.a["tay"], 0, 2); a = np.clip(m.a["aw"], 0, 1)
    day = 0.020 * (1 - a) + a * (0.018 + 0.006 * np.sin(t / tay * np.pi))
    day *= np.clip((co - R[:, 1] + 0.03) / 0.08, 0.55, 1)
    m = phong(m, sd, day, it=20, kc=day * 0.8)
    mep = lambda y: np.interp(y, [eo - 0.1, eo + 0.05, co - 0.18, co - 0.05, co + 0.05], [0.055, 0.030, 0.026, 0.048, 0.050])
    m = cat(m, np.where(m.a["R"][:, 2] > 0, np.abs(m.a["R"][:, 0]) - mep(m.a["R"][:, 1]), 1.0))

    def ghim(q):
        R = q.a["R"]; b = np.unique(border(q.f))
        nk = b[(R[b, 1] > s.mc["vai"] + 0.02) & (q.a["tay"][b] < 0.8)]; cu = b[q.a["tay"][b] > tay - 0.05]
        tr = b[(R[b, 2] > 0) & (R[b, 1] <= s.mc["vai"] + 0.02) & (q.a["tay"][b] < 0.5)]
        i = np.concatenate([nk, cu, tr])
        return i, q.a["nghi"][i], np.concatenate([np.ones(len(nk)), np.full(len(cu), 0.5), np.full(len(tr), 0.10)])
    m = tha2(m, sd, ghim, off=0.015, gian=lambda q: np.where(q.a["aw"] > 0.4, 1.025, 1.01), buoc=(900, 500), uon=(0.25, 0.20), its=4, xao=0.001,
             giu=lambda q: np.where(q.a["aw"] > 0.4, 0.0, 0.025))
    out = [Manh(m, "khoac", "len", lop=4, tris=2700, ten="ao_ngan")]
    for S in "LR":
        out.append(_co_tay(s, m, S, tay - 0.09, 0.050, 0.005, "ve", "len", phong_=0.014, lop=5, tris=110))
    R = m.a["R"]; X = np.abs(R[:, 0]) - mep(R[:, 1]); ps = []
    for sg in (1, -1):
        for yy in np.linspace(co - 0.13, eo - 0.02, 7):
            k = np.nonzero((np.abs(R[:, 1] - yy) < 0.010) & (R[:, 2] > 0) & (R[:, 0] * sg > 0))[0]
            if len(k):
                ps.append(m.v[k[np.argmin(np.abs(X[k] - 0.022))]])
    out.append(cac_nut(m, ps, r=0.0075))
    out[-1].lop = 5
    b = _bau(s, m, "ve", "len", cao=0.032, ra=0.050, ho=0.032, lop=5, tris=240)
    n_ = b.m.v - np.array([0, 0, s.J["DEF-neck"][2] + 0.01]); n_[:, 1] = 0
    b.m.v = b.m.v + n_ / np.linalg.norm(n_, axis=1, keepdims=True) * 0.012 + np.array([0, -0.004, 0])
    out.append(b)
    return out


def _luu(g, ten, ms):
    os.makedirs(OUT, exist_ok=True)
    d = {}
    for i, q in enumerate(ms):
        d.update({f"v{i}": q.m.v.astype(np.float32), f"f{i}": q.m.f.astype(np.int32), f"W{i}": q.m.a["W"].astype(np.float32),
                  f"i{i}": np.array([q.kenh, q.vai, q.lop, q.tris, q.mep, q.hai], float), f"t{i}": q.ten})
    np.savez_compressed(os.path.join(OUT, f"{g}_{ten}.npz"), n=len(ms), **d)


def doc(g, ten):
    z = np.load(os.path.join(OUT, f"{g}_{ten}.npz"))
    out = []
    for i in range(int(z["n"])):
        a = z[f"i{i}"]
        q = Manh.__new__(Manh)
        q.m = Luoi(z[f"v{i}"], z[f"f{i}"], W=z[f"W{i}"]); q.kenh, q.vai, q.lop, q.tris = (int(x) for x in a[:4]); q.mep, q.hai = bool(a[4]), bool(a[5]); q.ten = str(z[f"t{i}"])
        out.append(q)
    return out


MAU = {"so_mi": (.92, .90, .84), "ghi_le": (.62, .30, .22), "khoac": (.20, .27, .42), "ve": (.80, .72, .50), "quan": (.55, .47, .36), "tat": (.88, .86, .80), "giay": (.20, .13, .09),
       "day": (.30, .19, .11), "khan": (.70, .16, .12), "kim": (.85, .68, .30), "vien": (.85, .7, .3), "lot": (.75, .25, .2), "da": (.8, .62, .5), "mu": (.12, .11, .11)}
TEN_K = list(K)


def xem(g, bo, p, dang=None, goc=((1.0, 1.25, 3.4), (-1.9, 1.35, -2.8)), at=(0, 0.92, 0.03), fov=31, size=(520, 860)):
    f, _ = ma.tam_giac(); ten = REF[g]; bv = than.dang(ten)["v"]; ims = []
    for e in goc:
        V_ = ve.Ve(*size, eye=e, at=at, fov=fov).mesh(bv, f, (.8, .62, .5))
        for q in bo:
            V_.mesh(q.m.v, q.m.f, MAU.get(TEN_K[q.kenh], (.7, .7, .7)))
        ims.append(V_.save(None))
    ve.hang(ims, p)


def ao_lot(g="f"):
    """Áo lót lanh nữ: cổ rộng, tay phồng tới khuỷu."""
    s = May(g); eo = s.eo; co = s.mc["co"]; sd = s.sdf(); tay = 1.10
    s, m = _ao(g, 1, eo - 0.03, tay)
    def co_rong(q):
        x, y, z = q.a["R"].T
        r = np.hypot(x / 0.115, (y - (co + 0.01)) / np.where(z > 0, 0.165, 0.075))
        return np.where(y > co - 0.20, r - 1.0, 1.0)
    m = cat(m, co_rong(m)); m = _to_nhat(m)
    t = np.clip(m.a["tay"], 0, 2); a = np.clip(m.a["aw"], 0, 1)
    day = 0.010 * (1 - a) + a * (0.016 + 0.026 * np.sin(np.clip(t / tay, 0, 1) * np.pi * 0.8 + 0.2))
    m = phong(m, sd, day, it=8)

    def ghim(q):
        R, n, goc = q.a["R"], q.a["n"], q.a["goc"]; b = np.unique(border(q.f)); t = q.a["tay"]
        nk = b[(R[b, 1] > co - 0.22) & (t[b] < 0.7)]; cu = b[t[b] > tay - 0.06]
        return np.concatenate([nk, cu]), np.concatenate([goc[nk] + n[nk] * 0.006, goc[cu] + n[cu] * 0.007]), np.ones(len(nk) + len(cu))
    m = tha2(m, sd, ghim, gian=lambda q: np.where(q.a["aw"] > 0.4, 1.05, 1.02), its=4, grav=4.0)
    out = [Manh(m, "so_mi", "lanh", lop=1, tris=1700, ten="ao_lot")]
    for S in "LR":
        out.append(_co_tay(s, m, S, tay, 0.045, 0.004, "so_mi", "lanh", phong_=0.006, loe=0.030))
    return out


def yem(g="f"):
    """Áo chẽn thắt dây trước ngực, cổ khoét, mũi nhọn dưới eo."""
    s = May(g); eo = s.eo; co = s.mc["co"]; sd = s.sdf()
    s, m = _ao(g, 1, eo - 0.09, 9.0); vx = s.mc["vai_x"]
    x, y, z = m.a["R"].T
    r = np.hypot((np.abs(x) - (vx + 0.026)) / 0.050, (y - (s.mc["vai"] - 0.035)) / 0.092)
    m = cat(m, np.where(np.abs(x) > vx + 0.022, -1.0, r - 1.0)); m = _to_nhat(m)
    x, y, z = m.a["R"].T
    r = np.hypot(x / 0.098, (y - (co + 0.0)) / np.where(z > 0, 0.180, 0.110))
    m = cat(m, np.where(y > co - 0.24, r - 1.0, 1.0)); m = _to_nhat(m)
    x, y, z = m.a["R"].T
    m = cat(m, y - (eo - 0.030 - 0.055 * np.maximum(0, 1 - np.abs(x) / 0.09) * (z > 0)))
    m = phong(m, sd, np.full(len(m.v), 0.013), it=40, kc=np.full(len(m.v), 0.011))
    m = tha2(m, sd, lambda q: (np.zeros(0, int), np.zeros((0, 3)), np.zeros(0)), off=0.011, gian=1.0, buoc=(200, 150), uon=(0.5, 0.5), its=4, tu=0.0, xao=0.0004, giu=lambda q: np.full(len(q.v), 0.10), grav=1.0)
    out = [Manh(m, "ghi_le", "len", lop=3, tris=1000, ten="yem")]
    # Dây thắt chữ X trước ngực.
    f = m.v[(m.v[:, 2] > 0)]; t = cKDTree(m.v[:, [0, 1]] + (m.v[:, 2:3] < 0) * 9); n = pn(m, 6)
    ps = []
    ys = np.linspace(co - 0.198, eo - 0.045, 8)
    lay = lambda px, py: (lambda i: m.v[i] + n[i] * 0.003)(t.query([px, py])[1])
    vs, fs, ws, o = [], [], [], 0
    for i in range(7):
        for a, b in ((-1, 1), (1, -1)):
            p = np.stack([lay(0.026 * (a + (b - a) * u), ys[i] + (ys[i + 1] - ys[i]) * u) for u in np.linspace(0, 1, 5)])
            up = np.array([0, 0.0024, 0]); nn = np.array([0, 0, 0.0022])
            v = np.concatenate([p + up, p + nn, p - up]); k = 5
            for j in range(4):
                for r0 in (0, 1):
                    q = [r0 * k + j, r0 * k + j + 1, (r0 + 1) * k + j + 1, (r0 + 1) * k + j]
                    fs += [[o + q[0], o + q[2], o + q[1]], [o + q[0], o + q[3], o + q[2]]]
            vs.append(v); o += len(v)
    v = np.concatenate(vs); fs = np.array(fs)
    L = Luoi(v, fs, R=v.copy(), W=w_gan(m.v, m.a["W"], v))
    if L.n()[:, 2].sum() < 0:
        L.f = L.f[:, ::-1]
    out.append(Manh(L, "so_mi", "lanh", lop=4, tris=0, mep=False, hai=False, ten="day_that"))
    out.append(va(m, [lambda q: 0.036 - np.abs(q.v[:, 0]) - 0.0 * q.v[:, 1], lambda q: q.v[:, 2]], 0.0016, 0.003, "ghi_le", "len", tris=80, ten="nep", lop=3, day_vao=0.0002))
    return [q for q in out if q]


def vay(g="f", dai=0.075, rong=0.30, vai="len", nep=26):
    """Váy dài nhiều nếp gấp, thả từ eo."""
    s = May(g); eo = s.eo; M = ma.ma(s.ten, 1); d = s.d
    P = M.v[M.a["aw"] < 0.2]
    cot, hang = 168, 44
    base = vong_quanh(P, eo - 0.012, eo + 0.012, 3, cot, lambda th, t: 0.010 + 0 * th)[1]
    c = base.mean(0); rn = base - c; rn[:, 1] = 0; ln = np.linalg.norm(rn, axis=1, keepdims=True); rn /= ln
    th = np.arctan2(rn[:, 0], rn[:, 2]); rows = []; rest = []
    hq = vong_quanh(P, s.mc["hong"] - 0.03, s.mc["hong"] + 0.0, 2, cot, lambda th, t: 0.02 + 0 * th)[0]
    for i in range(hang):
        u = i / (hang - 1); y = eo + 0.012 + (dai - eo - 0.012) * u
        to = 0.055 * smooth(0, 0.16, u) + rong * u * 0.80
        g_ = np.sin(th * nep + 0.8 * np.sin(th * 5)) * (0.006 + 0.022 * smooth(0, 1, u))
        p = base + rn * (to + g_ + np.maximum(-rn[:, 2], 0) * 0.03 * smooth(0, 0.2, u))[:, None]; p[:, 1] = y
        rows.append(p)
    m = ong(rows, np.zeros((cot * hang, len(N)))); _x = m
    if ((m.v - m.v.mean(0)) * [1, 0, 1] * m.n()).sum() < 0:
        m.f = m.f[:, ::-1]
    m.a["nghi"] = m.v.copy(); m.a["goc"] = m.v.copy(); m.a["n"] = m.n(); m.a["hg"] = np.repeat(np.arange(hang) / (hang - 1), cot)
    ghim = lambda q: (np.nonzero(q.a["hg"] < 0.012)[0], q.a["nghi"][q.a["hg"] < 0.012], np.ones((q.a["hg"] < 0.012).sum()))
    m = tha2(m, s.sdf(), ghim, off=lambda q: 0.012 + 0.03 * smooth(0.03, 0.25, q.a["hg"]), gian=1.0, buoc=(700, 350), uon=(0.10, 0.08), its=5, grav=6.0, tu=0.006, xao=0.0015)
    m.v[:, 1] = np.maximum(m.v[:, 1], 0.03)
    # Trọng số: thân váy theo hông, từ giữa đùi trở xuống theo hai chân, chuyển mềm trái phải.
    p = m.v; W = np.zeros((len(p), len(N)))
    # Quanh đùi theo vừa phải (nặng hơn thì đùi xoay là váy thắt lại); xuống gấu theo cẳng chân, phía sau nhiều hơn để gót đá không xuyên vải.
    ben = smooth(-0.20, 0.20, p[:, 0]); duoi = smooth(s.mc["goi"] + 0.16, 0.10, p[:, 1]); lui = smooth(0.06, -0.10, p[:, 2])
    L = smooth(s.mc["hong"] + 0.02, s.mc["hang"] - 0.18, p[:, 1]) * (0.66 + (0.14 + 0.16 * lui) * duoi)
    kg = duoi * (0.60 + 0.30 * lui)
    for S, b in (("L", ben), ("R", 1 - ben)):
        W[:, N.index("DEF-thigh." + S)] = L * b * (1 - kg); W[:, N.index("DEF-shin." + S)] = L * b * kg
    W[:, N.index("DEF-hips")] = 1 - L
    m.a["W"] = W
    cap = vong_quanh(np.concatenate([P, m.v[m.v[:, 1] > eo - 0.02]]), eo - 0.012, eo + 0.022, 5, 48, lambda th, t: 0.003 + 0.002 * np.sin(np.pi * t))
    return [Manh(m, "quan", vai, lop=2, tris=2600, ten="vay"), Manh(ong(cap, lambda q: w_gan(M.v, M.a["W"], q, 10)), "quan", vai, lop=2, tris=140, ten="cap")]


def khan_choang(g="f"):
    """Khăn vuông gấp chéo quàng vai, hai mũi giắt trước ngực."""
    s = May(g); co = s.mc["co"]; sd = s.sdf(); vx = s.mc["vai_x"]
    M = s.than(1); m = cat(M, s.duong_co(M.a["R"], 0.012)); m = cat(m, m.a["R"][:, 1] - (co - 0.42)); m = cat(m, np.where(m.a["tay"] > 0, 0.42 - m.a["tay"], 1.0)); m = _to_nhat(m)
    x, y, z = m.a["R"].T
    # trước: hai dải chéo xuống giữa ngực; sau: tam giác.
    tr = np.minimum(np.abs(x) - np.interp(y, [co - 0.30, co - 0.06, co + 0.02], [0.004, 0.052, 0.060]), y - (co - 0.31 + 1.25 * np.abs(np.abs(x) - 0.01)))
    sa = y - (co - 0.34 + 1.05 * np.abs(x))
    k = smooth(-0.03, 0.03, z)
    m = cat(m, tr * k + sa * (1 - k)); m = _to_nhat(m)
    m = phong(m, sd, np.full(len(m.v), 0.024), it=26, kc=np.full(len(m.v), 0.020))

    def ghim(q):
        R = q.a["R"]; b = np.unique(border(q.f)); nk = b[(R[b, 1] > co - 0.10) & (np.abs(R[b, 0]) < 0.085)]; tr = b[(R[b, 2] > 0) & (R[b, 1] < co - 0.26)]
        i = np.concatenate([nk, tr]); return i, q.a["nghi"][i], np.ones(len(i)) * 0.8
    m = tha2(m, sd, ghim, off=0.019, gian=1.03, buoc=(700, 400), uon=(0.10, 0.07), its=4, xao=0.002, giu=lambda q: np.full(len(q.v), 0.006))
    return [Manh(m, "khan", "lanh", lop=5, tris=900, ten="khan_choang")]


def ao_long(g):
    """Áo da lông của bộ tộc phương bắc: rộng, dài giữa đùi, viền lông."""
    s = May(g); eo = s.eo; co = s.mc["co"]; sd = s.sdf(); tay = 1.88; hong = s.mc["hong"]
    y_cat = hong + 0.02; dai = s.mc["hang"] - 0.20
    s, m = _ao(g, 1, y_cat, tay, ha_co=-0.02)
    R = m.a["R"]; t = np.clip(m.a["tay"], 0, 2); a = np.clip(m.a["aw"], 0, 1)
    day = 0.040 * (1 - a) + a * (0.034 + 0.012 * np.sin(t / tay * np.pi)); day *= np.clip((co - R[:, 1] + 0.06) / 0.10, 0.6, 1)
    m = phong(m, sd, day, it=30, kc=day * 0.85)
    lp = [l for l in loops(m.f) if np.ptp(m.a["R"][l][:, 1]) < 0.02 and abs(m.a["R"][l][:, 1].mean() - y_cat) < 0.01][0]
    p0 = m.v[lp]; c0 = np.array([0, 0, p0[:, 2].mean()]); rad = p0 - c0; rad[:, 1] = 0; rn = rad / np.linalg.norm(rad, axis=1, keepdims=True); vt, ws = [], []
    for r in range(1, 17):
        u = r / 16; p = p0 + rn * (0.055 * u + 0.006 * u * np.sin(np.arctan2(rn[:, 0], rn[:, 2]) * 9))[:, None]; p[:, 1] = y_cat + (dai - y_cat) * u; vt.append(p); ws.append(s.w_vay(p, 0.62, 0.55))
    m = keo(m, lp, vt, ws, tay=-1.0, chan=-1.0, aw=0.0, lw=1.0)
    k = smooth(y_cat + 0.10, y_cat, m.a["R"][:, 1]) * (m.a["aw"] < 0.3)
    m.a["W"] = m.a["W"] * (1 - k[:, None]) + s.w_vay(m.a["R"], 0.62, 0.55) * k[:, None]; m.a["n"] = pn(m)

    def ghim(q):
        R = q.a["R"]; b = np.unique(border(q.f)); i = b[(R[b, 1] > s.mc["vai"]) | (q.a["tay"][b] > tay - 0.05)]
        return i, q.a["nghi"][i], np.full(len(i), 0.7)
    m = tha2(m, sd, ghim, off=0.016, gian=1.01, buoc=(800, 400), uon=(0.35, 0.30), its=4, xao=0.001,
             giu=lambda q: np.where(q.a["aw"] > 0.4, 0.0, 0.02 * smooth(eo - 0.08, eo + 0.05, q.a["R"][:, 1])))
    out = [Manh(m, "khoac", "da_san", lop=4, tris=2600, ten="khoac")]
    for S in "LR":
        out.append(_co_tay(s, m, S, tay - 0.03, 0.060, 0.012, "vien", "long", phong_=0.012, lop=5, tris=150))
    m.v[:, 1] = np.maximum(m.v[:, 1], dai)
    P = m.v[(m.v[:, 1] < dai + 0.09)]
    rows = vong_quanh(P, dai + 0.005, dai + 0.060, 7, 60, lambda th, t: 0.002 + 0.012 * np.sin(np.pi * t))
    out.append(Manh(ong(rows, lambda q: s.w_vay(q, 0.62, 0.55)), "vien", "long", lop=5, tris=300, mep=False, ten="vien_gau"))
    return out


def quan_long(g):
    o = quan_tum(g, rong=1.4, dai=1.62, kenh="quan", vai="da_san", ten="quan_long")
    return [q for q in o if not q.ten.startswith("ong")]


MON = {
    "m_so_mi": lambda: so_mi("m"), "m_so_mi_xan": lambda: so_mi("m", xan=True), "m_so_mi_ho": lambda: so_mi("m", xan=False, ho=0.11, rong=1.15), "m_so_mi_ho_xan": lambda: so_mi("m", xan=True, ho=0.12),
    "m_quan_tum": lambda: quan_tum("m", rong=1.35), "m_quan_hep": lambda: quan_tum("m", rong=0.7, ten="quan_hep"), "m_quan_ong": lambda: quan_tum("m", rong=1.9, dai=1.60, loe=0.045, vai="bo", ten="quan_ong"),
    "m_quan_dai": lambda: quan_tum("m", rong=1.6, dai=1.80, loe=0.018, vai="bo", ten="quan_dai"),
    "m_tat": lambda: tat("m"), "f_tat": lambda: tat("f"),
    "m_ghi_le": lambda: ghi_le("m"), "m_ghi_le_mo": lambda: ghi_le("m", mo=True, vai="da_san", dai=0.12),
    "m_khoac_sq": lambda: ao_khoac("m", kieu="si_quan"), "m_khoac_linh": lambda: ao_khoac("m", kieu="linh", dai=0.62), "m_khoac_dan": lambda: ao_khoac("m", kieu="dan", dai=0.58),
    "m_ao_ngan": lambda: ao_ngan("m"),
    "f_ao_lot": ao_lot, "f_yem": yem, "f_vay": vay, "f_vay_rong": lambda: vay(rong=0.40, dai=0.05, vai="gam", nep=22), "f_khan_choang": khan_choang, "f_ao_ngan": lambda: ao_ngan("f"),
    "f_so_mi_ho": lambda: so_mi("f", ho=0.07), "f_quan_tum": lambda: quan_tum("f"), "f_ghi_le_mo": lambda: ghi_le("f", mo=True, vai="da_san", dai=0.10), "f_ghi_le": lambda: ghi_le("f"),
    "m_ao_long": lambda: ao_long("m"), "f_ao_long": lambda: ao_long("f"), "m_quan_long": lambda: quan_long("m"), "f_quan_long": lambda: quan_long("f"),
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(MON)
    for n in names:
        t0 = time.time(); g, ten = n.split("_", 1)
        ms = MON[n]()
        _luu(g, ten, ms)
        print(n, round(time.time() - t0, 1), "s", [(q.ten, len(q.m.v)) for q in ms][:12], flush=True)
        if os.environ.get("GM_XEM"):
            xem(g, ms, os.path.join(os.environ["GM_XEM"], n + ".png"))
