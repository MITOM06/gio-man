"""Phụ kiện dựng theo cả bộ (nằm ngoài lớp áo đã mặc): giày, bốt, thắt lưng, khăn thắt, dây chéo, khăn cổ, cầu vai, tạp dề, khăn choàng."""
import glob, os
import numpy as np
from scipy.spatial import cKDTree, ConvexHull
import do, luoi, ma, mh, than, xuong
from do import Manh, May, ong, w_gan, bao, vong_quanh, pn, K, V
from luoi import Luoi, cat, muot
from than import smooth

N = xuong.NAMES


def _vat(goi, ten, d):
    """Vật đính CC0 của MakeHuman mặc lên dáng d: (v mét, f)."""
    c = mh.mhclo(glob.glob(os.path.join(mh.GOI, goi, "clothes", ten, "*.mhclo"))[0])
    o = mh.obj(c["obj_file"])
    return mh.fit(c, d["v"] * 10) / 10, o["f"]


def _lien(f, n):
    from scipy import sparse
    A = sparse.coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n, n))
    return sparse.csgraph.connected_components(A, directed=False)


def hop(c, x, y, z, a, b, d, W, vat=0.0):
    """Hộp tâm c, trục x y z (đơn vị), nửa cạnh a b d."""
    v = np.array([c + x * a * i * (1 - vat * (k > 0)) + y * b * j * (1 - vat * (k > 0)) + z * d * k for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)])
    f = np.array([(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
    # Tách đỉnh cho cạnh sắc.
    v = v[f.reshape(-1)]; f = np.arange(36).reshape(-1, 3)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (n * (v[f].mean(1) - c)).sum() < 0:
        f = f[:, ::-1]
    return Luoi(v, f, R=v.copy(), W=np.repeat(W[None], len(v), 0))


def khoa(c, x, y, z, a, b, day, W, r=0.0035):
    """Khoá: khung chữ nhật rỗng."""
    o = []
    for sx, sy, la, lb in ((0, 1, a, r), (0, -1, a, r), (1, 0, r, b), (-1, 0, r, b)):
        o.append(hop(c + x * sx * a + y * sy * b, x, y, z, la + (r if sx == 0 else 0), lb, day, W))
    return luoi.gop(o)


def giay(g, d=None):
    """Giày da mũi tròn có khoá, đế và gót."""
    s = May(g); d = d or s.d
    v, f = _vat("makehuman_system_assets", "shoes01", d)
    k, l = _lien(f, len(v))
    out = np.zeros(len(f), bool)
    # Bỏ ống tất: mảnh liền cao nhất.
    for i in range(k):
        m = l == i
        if v[m][:, 1].max() < 0.135:
            out |= m[f[:, 0]]
    m = Luoi(v, f, R=v.copy(), W=np.zeros((len(v), len(N)))).sub(out)
    m = _de(m)
    n = pn(m, 1); m.v = m.v + n * 0.0015
    m.a["W"] = _w_chan(s, m.v)
    o = [Manh(m, "giay", "da_bong", lop=3, tris=900, mep=False, ten="giay")]
    for S, sg in (("L", 1), ("R", -1)):
        q = m.v[(m.v[:, 0] * sg > 0)]
        ft = d["J"]["DEF-foot." + S][0]; to = d["J"]["DEF-toe." + S][0]
        c = ft + (to - ft) * 0.56
        i = np.argmax(q[:, 1] - 9 * np.abs(q[:, 2] - c[2]) - 3 * np.abs(q[:, 0] - c[0])); p = q[i]
        ax = (to - ft); ax[1] = 0; ax /= np.linalg.norm(ax)
        doc = q[(np.abs(q[:, 0] - p[0]) < 0.02) & (np.abs(q[:, 2] - p[2]) < 0.03)]
        sl = np.polyfit((doc - p) @ ax, doc[:, 1], 1)[0] if len(doc) > 5 else -0.5
        ax = ax + np.array([0, np.clip(sl, -0.9, -0.2), 0]); ax /= np.linalg.norm(ax)
        xx = np.cross(np.array([0, 1.0, 0]), ax); xx /= np.linalg.norm(xx); zz = np.cross(ax, xx)
        w = _w_chan(s, p[None])[0]
        o.append(Manh(khoa(p + zz * 0.004, xx, ax, zz, 0.019, 0.015, 0.002, w), "kim", "kim", tris=0, mep=False, hai=False, ten="khoa" + S))
        # quai da dưới khoá
        o.append(Manh(hop(p + zz * 0.0005, xx, ax, zz, 0.033, 0.0115, 0.002, w, vat=0.1), "giay", "da_bong", tris=0, mep=False, hai=False, ten="quai" + S))
    return o


def _de(m):
    """Kéo đế xuống sát đất (y = 0)."""
    y = m.v[:, 1]
    m.v = m.v.copy(); m.v[:, 1] = y - y.min() * smooth(0.065, 0.028, y)
    return m


def _w_chan(s, p):
    M = ma.ma(s.ten, 1)
    k = (M.a["lw"] > 0.5) & (M.v[:, 1] < 0.6)
    return w_gan(M.v[k], M.a["W"][k], p, 12)


def bot(g, kieu="lat", d=None):
    """Bốt cao. lat: cổ lật; tron: cổ trơn dưới gối."""
    s = May(g); d = d or s.d
    v, f = _vat("shoes01", "culturalibre_male_boots", d)
    m = _de(Luoi(v, f, R=v.copy(), W=np.zeros((len(v), len(N)))))
    if kieu == "tron":
        # Bỏ vạt lật, nối thêm ống trơn lên dưới gối.
        y0 = m.v[:, 1].max(); m = cat(m, (y0 - 0.150) - m.v[:, 1], 0.1); m = do._to_nhat2(m)
        for lp in [l for l in luoi.loops(m.f) if m.v[l][:, 1].min() > y0 - 0.16 and len(l) > 20][:2]:
            c = m.v[lp].mean(0); n0 = len(m.v); prev = lp; k = len(lp); vs, fs = [m.v], [m.f]
            for r, (h, e) in enumerate(((0.03, 1.02), (0.06, 1.05), (0.09, 1.07), (0.112, 1.085), (0.116, 1.05), (0.09, 1.02))):
                p = c + (m.v[lp] - c) * [e, 1, e] + np.array([0, h, 0]); cur = np.arange(k) + n0 + r * k; a, b = np.arange(k), (np.arange(k) + 1) % k
                fs += [np.stack([prev[b], prev[a], cur[a]], 1), np.stack([prev[b], cur[a], cur[b]], 1)]; vs.append(p); prev = cur
            v2 = np.concatenate(vs); m = Luoi(v2, np.concatenate(fs), R=v2.copy(), W=np.zeros((len(v2), len(N))))
    m.v = m.v + pn(m, 1) * 0.002
    m.a["W"] = _w_chan(s, m.v)
    return [Manh(m, "giay", "da_bong", lop=5, tris=1700, mep=False, ten="bot")]


# ---------- Vòng quanh người ----------
def _diem(bo, lop=99):
    return np.concatenate([q.m.v for q in bo if q.lop <= lop and q.tris != 0] )


def _nguon(s, bo):
    """Đám điểm + trọng số để dây, khăn bám theo."""
    M = ma.ma(s.ten, 1); k = M.a["aw"] < 0.25
    return np.concatenate([M.v[k]] + [q.m.v for q in bo if q.lop <= 6]), np.concatenate([M.a["W"][k]] + [q.m.a["W"] for q in bo if q.lop <= 6])


def dai_lung(s, bo, cao=0.046, kenh="day", y=None, co_khoa=True, lop=7):
    """Thắt lưng da + khoá."""
    P, W = _nguon(s, bo); y = (s.eo - 0.005) if y is None else y
    P2 = P[np.abs(P[:, 0]) < s.mc["vai_x"] + 0.06]
    rows = vong_quanh(P2, y - cao / 2, y + cao / 2, 3, 48, lambda th, t: 0.0045 + 0 * th)
    c = np.stack(rows).mean((0, 1))
    inn = lambda r: c * [1, 0, 1] + (r - c * [1, 0, 1]) * [0.985, 1, 0.985]
    rows = [inn(rows[0])] + rows + [inn(rows[-1])]
    m = ong(rows, lambda p: w_gan(P, W, p, 12))
    o = [Manh(m, kenh, "da_san", lop=lop, tris=220, mep=False, ten="dai")]
    if co_khoa:
        r = np.stack(rows[1:-1]); p = r[1, 0]; z = np.array([0, 0, 1.0])
        o.append(Manh(khoa(p + z * 0.004, np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), z, 0.030, cao / 2 + 0.006, 0.003, w_gan(P, W, p[None], 12)[0], r=0.0045), "kim", "kim", tris=0, mep=False, hai=False, ten="khoa"))
    return o


def khan_that(s, bo, cao=0.115, kenh="day", lop=7):
    """Khăn thắt lưng nhiều nếp, nút buộc và hai đuôi buông bên trái."""
    P, W = _nguon(s, bo); y = s.eo - 0.012
    P2 = P[np.abs(P[:, 0]) < s.mc["vai_x"] + 0.06]
    nep = lambda th, t: 0.006 + 0.0040 * np.abs(np.sin(t * np.pi * 3.5 + 0.7 * np.sin(th * 3 + 1) + 0.3 * np.sin(th * 7))) * smooth(0, 0.12, t) * smooth(1, 0.88, t) + 0.005 * np.sin(np.pi * t)
    rows = vong_quanh(P2, y - cao / 2, y + cao / 2, 22, 80, nep, lum=lambda th, t: 0.006 * np.sin(th * 2 + t * 2) + 0.004 * np.sin(th * 5 + 3 * t))
    m = ong(rows, lambda p: w_gan(P, W, p, 12))
    o = [Manh(m, kenh, "lanh", lop=lop, tris=700, ten="khan_that")]
    R = np.stack(rows)
    j = int(80 * 0.115); p = R[11, j]; c = R.mean((0, 1)); n = p - c; n[1] = 0; n /= np.linalg.norm(n); t = np.cross([0, 1.0, 0], n)
    w = w_gan(P, W, p[None], 12)[0]
    # nút
    th = np.linspace(0, 2 * np.pi, 14, endpoint=False); rw = []
    for a in np.linspace(-1, 1, 9):
        r = 0.026 * np.sqrt(1 - (a * 0.96) ** 2) * (1 + 0.16 * np.sin(th * 3 + a * 4))
        rw.append(p + n * 0.012 + t * (a * 0.030) + np.outer(np.sin(th) * r, [0, 1.0, 0]) + np.outer(np.cos(th) * r * 0.8, n))
    k = ong(rw, np.repeat(w[None], 9 * 14, 0)); _huong(k)
    o.append(Manh(k, kenh, "lanh", lop=lop + 1, tris=110, ten="nut_khan"))
    # hai đuôi
    for i, (dx, dai, ng) in enumerate(((-0.020, 0.30, -0.10), (0.022, 0.24, 0.12))):
        o.append(_duoi(s, p + n * 0.014 + t * dx, n, t, dai, 0.085, ng, kenh, W=lambda q: s.w_vay(q, 0.62, 0.55), lop=lop + 1))
    return o


def _huong(m):
    if ((m.v - m.v.mean(0)) * m.n()).sum() < 0:
        m.f = m.f[:, ::-1]


def _duoi(s, p, n, t, dai, rong, nghieng, kenh, W, lop, vai="lanh", k=9, h=18):
    """Dải vải buông từ p xuống, xoè dần, có nếp dọc."""
    rw = []
    x = np.linspace(-1, 1, k)
    for i, u in enumerate(np.linspace(0, 1, h)):
        r = rong * (0.20 + 0.80 * smooth(0, 0.7, u)) / 2
        f = 0.012 * np.sin(x * 5 + 1.2) * smooth(0, 0.5, u) + 0.006 * np.sin(u * 9 + x * 2)
        out = 0.010 + 0.030 * u
        rw.append(p + np.outer(x * r + nghieng * u * dai, t) + n * (out + f)[:, None] + np.outer(u * dai - 0.012 * np.abs(x) * (u > 0.98), [0, -1.0, 0]))
    m = ong(rw, np.zeros((k * h, len(N))), kin=False)
    m.a["W"] = W(m.v)
    if (m.n() @ n).sum() < 0:
        m.f = m.f[:, ::-1]
    return Manh(m, kenh, vai, lop=lop, tris=130, ten="duoi")


def day_cheo(s, bo, sg=1, rong=0.052, kenh="day", vai="da_san", lop=8, y_vai=None, y_hong=None, doi=0.0065, ben=0.62):
    """Dây đeo chéo: vai (phía sg) sang hông bên kia."""
    P, W = _nguon(s, bo); R = P
    a = np.array([sg * s.mc["vai_x"] * ben, s.mc["vai"] + 0.02, 0.0]); b = np.array([-sg * 0.155, (s.eo - 0.13) if y_hong is None else y_hong, 0.0])
    d = b - a; L = np.linalg.norm(d); d = d / L; n = np.array([d[1], -d[0], 0]) * 1.0       # vuông góc với dây trong mặt phẳng trước
    k = (np.abs(P[:, 0]) < s.mc["vai_x"] + 0.03) & (P[:, 1] < s.mc["co"] - 0.0)
    Q, Wq = P[k], W[k]
    rows = []; th = np.linspace(0, 2 * np.pi, 56, endpoint=False)
    for u in (-0.5, -0.5, 0.0, 0.5, 0.5):
        c = a + n * u * rong
        q = Q - c; h = np.abs(q @ n) < 0.010
        pl = np.stack([q[h] @ d, q[h][:, 2]], 1)
        pl = pl[(pl[:, 0] > -0.09) & (pl[:, 0] < L + 0.06)]
        hh = pl[ConvexHull(pl).vertices]; cc = hh.mean(0); r = bao(hh - cc, th) + doi
        rows.append(c + np.outer(cc[0] + np.sin(th) * r, d) + np.outer(cc[1] + np.cos(th) * r, [0, 0, 1.0]))
    for i, e in ((0, 0.980), (4, 0.980)):
        c = rows[i].mean(0); rows[i] = c + (rows[i] - c) * e
    m = ong(rows, lambda p: w_gan(Q, Wq, p, 14)); _huong(m)
    return [Manh(m, kenh, vai, lop=lop, tris=230, mep=False, ten="day_cheo")]


def tui_dan(s, bo, sg=-1, kenh="day"):
    """Hộp đạn da đen ở sau hông."""
    P, W = _nguon(s, bo); y = s.eo - 0.13
    q = P[(np.abs(P[:, 1] - y) < 0.02)]; h = q[ConvexHull(q[:, [0, 2]]).vertices]; c = h.mean(0)
    a = np.radians(sg * 128); r = bao(h[:, [0, 2]] - c[[0, 2]], np.array([a - 0.01, a, a + 0.01]))[1]
    n = np.array([np.sin(a), 0, np.cos(a)]); p = np.array([c[0], y, c[2]]) + n * (r + 0.030); t = np.cross([0, 1.0, 0], n)
    w = s.w_vay(p[None])[0] * 0.5 + w_gan(P, W, p[None], 16)[0] * 0.5
    up = np.array([0, 1.0, 0])
    return [Manh(hop(p, t, up, n, 0.085, 0.055, 0.026, w), kenh, "da_bong", tris=0, mep=False, hai=False, ten="tui_dan"),
            Manh(hop(p + up * 0.008 + n * 0.029, t, up, n, 0.089, 0.052, 0.004, w, vat=0.05), kenh, "da_bong", tris=0, mep=False, hai=False, ten="nap"),
            Manh(hop(p + up * -0.012 + n * 0.0345, t, up, n, 0.022, 0.022, 0.002, w, vat=0.3), "kim", "kim", tris=0, mep=False, hai=False, ten="huy")]


def bien_nguc(s, bo):
    """Biển đồng nơi hai dây chéo gặp nhau."""
    v = np.concatenate([q.m.v for q in bo if q.ten == "day_cheo"]); k = (np.abs(v[:, 0]) < 0.03) & (v[:, 2] > 0) & (v[:, 1] > s.eo) & (v[:, 1] < s.mc["vai"])
    p = v[k].mean(0); p[2] = v[k][:, 2].max(); P, W = _nguon(s, bo)
    return [Manh(hop(p + [0, 0, 0.003], np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, 1.0]), 0.024, 0.030, 0.0025, w_gan(P, W, p[None], 12)[0], vat=0.2), "kim", "kim", tris=0, mep=False, hai=False, ten="bien")]


# ---------- Cổ ----------
def _vong_co(s, bo, dy, ra, hang=9, cot=48, cao=0.05, nep=None, xuoi=0.40):
    """Các hàng vòng quanh cổ theo mặt cắt nghiêng."""
    M = ma.ma(s.ten, 1); P = M.v[M.a["aw"] < 0.05]
    J0, J1 = s.J["DEF-neck"], s.J["DEF-head"]
    th = np.linspace(0, 2 * np.pi, cot, endpoint=False); rows = []
    n = np.array([0, np.cos(xuoi), np.sin(xuoi)]); u = np.array([1.0, 0, 0]); w = np.cross(u, n)
    for t in np.linspace(0, 1, hang):
        c = J0 + (J1 - J0) * 0.0 + np.array([0, dy + cao * t, 0])
        q = P - c; k = (np.abs(q @ n) < 0.006) & (np.abs(q[:, 0]) < 0.095)
        pl = np.stack([q[k] @ u, -(q[k] @ w)], 1); hh = pl[ConvexHull(pl).vertices]; cc = hh.mean(0)
        r = bao(hh - cc, th) + ra(th, t)
        rows.append(c + np.outer(cc[0] + np.sin(th) * r, u) - np.outer(cc[1] + np.cos(th) * r, w))
    return rows


def khan_co(s, bo, kenh="khan", kieu="nut", lop=6):
    """nut: khăn vuông cuộn buộc trước cổ; ca_vat: khăn trắng quấn có diềm rủ."""
    P, W = _nguon(s, bo); o = []
    if kieu == "nut":
        rows = _vong_co(s, bo, -0.012, lambda th, t: 0.004 + 0.017 * np.sin(np.pi * t) ** 0.7 + 0.0028 * np.sin(t * 13 + 2.0 * np.sin(th * 2) + th * 3), 13, 56, 0.050)
    else:
        rows = _vong_co(s, bo, 0.004, lambda th, t: 0.004 + 0.006 * np.sin(np.pi * t) ** 0.5 + 0.0020 * np.sin(t * 16 + 0.6 * np.sin(th * 2)), 13, 48, 0.058)
    m = ong(rows, lambda p: w_gan(P, W, p, 14)); _huong(m)
    o.append(Manh(m, kenh, "lanh", lop=lop, tris=420, ten="khan_co"))
    R = np.stack(rows); p = R[4, 0]; z = np.array([0, 0.18, 1.0]); z /= np.linalg.norm(z); t = np.array([1.0, 0, 0]); w = w_gan(P, W, p[None], 14)[0]
    th = np.linspace(0, 2 * np.pi, 12, endpoint=False); rw = []
    for a in np.linspace(-1, 1, 7):
        r = 0.016 * np.sqrt(1 - (a * 0.95) ** 2) * (1 + 0.14 * np.sin(th * 3 + a * 3))
        rw.append(p + z * 0.006 + np.array([0, 1.0, 0]) * a * 0.018 + np.outer(np.sin(th) * r * 1.1, t) + np.outer(np.cos(th) * r * 0.8, z))
    k = ong(rw, np.repeat(w[None], 7 * 12, 0)); _huong(k)
    o.append(Manh(k, kenh, "lanh", lop=lop + 1, tris=90, ten="nut_co"))
    # đuôi / diềm nằm trên ngực
    env = np.concatenate([P]); f = env[(np.abs(env[:, 0]) < 0.07) & (env[:, 2] > 0)]
    dsc = ((0.0, 0.17, 0.085, 0.0), (0.004, 0.13, 0.10, 0.0)) if kieu == "ca_vat" else ((-0.012, 0.12, 0.055, -0.28), (0.014, 0.10, 0.050, 0.34))
    for i, (dx, dai, rong, ng) in enumerate(dsc):
        h, kx = 14, 11; x = np.linspace(-1, 1, kx); rw = []
        for u in np.linspace(0, 1, h):
            r = rong * (0.25 + 0.75 * smooth(0, 0.6, u)) / 2
            y = p[1] - 0.008 - u * dai
            near = f[np.abs(f[:, 1] - y) < 0.012]
            zf = near[:, 2].max() if len(near) else p[2]
            zz = max(zf + 0.009, 0) if u > 0.15 else p[2] + 0.010 + (zf + 0.009 - p[2] - 0.010) * u / 0.15
            wv = (0.0075 if kieu == "ca_vat" else 0.004) * np.sin(x * (8 if kieu == "ca_vat" else 4) + i * 1.3) * smooth(0, 0.35, u)
            rw.append(np.stack([p[0] + dx + x * r + ng * u * dai, np.full(kx, y) - 0.010 * (1 - np.abs(x)) * (u > 0.99), zz + wv + 0.006 * (1 - i) - 0.008 * x * x * u], 1))
        q = ong(rw, np.zeros((h * kx, len(N))), kin=False); q.a["W"] = w_gan(P, W, q.v, 14)
        if q.n()[:, 2].sum() < 0:
            q.f = q.f[:, ::-1]
        o.append(Manh(q, kenh, "lanh", lop=lop + 1, tris=120, ten="diem"))
    return o


def cau_vai(s, bo, ben="LR", tua=True, kenh="vien"):
    """Cầu vai có tua."""
    o = []; A = [q for q in bo if q.ten in ("khoac", "ao_ngan")][0].m
    for S in ben:
        sg = 1 if S == "L" else -1
        k = (A.v[:, 0] * sg > s.mc["vai_x"] * 0.62) & (A.v[:, 0] * sg < s.mc["vai_x"] * 1.16) & (A.v[:, 1] > s.mc["vai"] - 0.01) & (np.abs(A.v[:, 2]) < 0.055)
        P = A.v[k]
        i = np.argmax(P[:, 1] - 0.3 * np.abs(P[:, 0] * sg - s.mc["vai_x"] * 0.98)); c = P[np.argmin(np.abs(P[:, 0] * sg - s.mc["vai_x"] * 1.00) + np.abs(P[:, 2] - P[:, 2].mean()))]
        X = np.stack([np.ones(len(P)), P[:, 0], P[:, 2]], 1); co = np.linalg.lstsq(X, P[:, 1], rcond=None)[0]
        n = np.array([-co[1], 1.0, -co[2]]); n /= np.linalg.norm(n)
        t = np.array([sg, 0, 0]) - n * n[0] * sg; t /= np.linalg.norm(t); b = np.cross(n, t)
        w = w_gan(A.v, A.a["W"], c[None], 60)[0]
        th = np.linspace(0, 2 * np.pi, 28, endpoint=False); rw = []
        # dải nối vào cổ + đĩa ngoài
        ov = lambda r: np.stack([np.sin(th) * r * 0.050, np.cos(th) * (0.062 * r) - 0.0], 1)
        for r, h in ((0.05, 0.014), (0.5, 0.0135), (0.85, 0.011), (0.93, 0.0145), (1.0, 0.012), (1.0, 0.004)):
            q = ov(r); rw.append(c + np.outer(q[:, 0], b) + np.outer(q[:, 1], t) + n * (h + 0.004))
        m = ong(rw, np.repeat(w[None], len(rw) * 28, 0)); _huong(m)
        if (m.n() @ n).sum() < 0:
            m.f = m.f[:, ::-1]
        o.append(Manh(m, kenh, "kim", lop=9, tris=130, mep=False, hai=False, ten="cau_vai"))
        x = np.linspace(-1, 1, 5); q = [c - t * u * 0.115 + t * 0.0 + np.outer(x * 0.021, b) + n * (0.0085 + 0.004 * smooth(0, .4, u)) for u in np.linspace(0.2, 1, 7)]
        q = [r_ - np.array([0, 1.0, 0]) * 0.0 for r_ in q]
        tA = cKDTree(A.v); q = [_noi(A, tA, r_, 0.006) for r_ in q]
        d = ong(q, np.repeat(w[None], 35, 0), kin=False)
        if (d.n() @ n).sum() < 0:
            d.f = d.f[:, ::-1]
        o.append(Manh(d, kenh, "kim", lop=9, tris=40, mep=False, ten="dai_vai"))
        if tua:
            th2 = np.linspace(-1.75, 1.75, 57); rw = []
            for u in np.linspace(0, 1, 5):
                rr = 1.0 + 0.10 * u; z = np.stack([np.sin(th2) * rr * 0.050, np.cos(th2) * rr * 0.062], 1)
                gai = 0.0022 * np.where(np.arange(57) % 2 == 0, 1, -1) * smooth(0, 0.3, u)
                rw.append(c + np.outer(z[:, 0] + np.sin(th2) * gai, b) + np.outer(z[:, 1] + np.cos(th2) * gai, t) + n * 0.012 - np.array([0, 1.0, 0]) * u * 0.055)
            m = ong(rw, np.repeat(w[None], 57 * 5, 0), kin=False)
            if ((m.v - c) * m.n()).sum() < 0:
                m.f = m.f[:, ::-1]
            o.append(Manh(m, kenh, "kim", lop=9, tris=0, mep=False, ten="tua"))
    return o


def _noi(A, t, p, h):
    """Đưa các điểm lên cách mặt A đúng h."""
    d, i = t.query(p, k=6); n = A.n()
    q = A.v[i].mean(1); nn = n[i].mean(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    return p + nn * (h - ((p - q) * nn).sum(1))[:, None]


def tap_de(s, bo, tren=None, duoi=None, rong=68, kenh="khan", vai="lanh", lop=8, no_=True):
    """Tạp dề buông trước. tren / duoi: độ cao hai mép."""
    P, W = _nguon(s, bo); tren = s.eo + 0.0 if tren is None else tren; duoi = s.mc["goi"] - 0.05 if duoi is None else duoi
    P2 = P[np.abs(P[:, 0]) < 0.40]
    h, k = 30, 41; al = np.radians(np.linspace(-rong, rong, k)); rw = []; last = None
    for u in np.linspace(0, 1, h):
        y = tren + (duoi - tren) * u
        q = P2[np.abs(P2[:, 1] - y) < 0.012][:, [0, 2]]
        hh = q[ConvexHull(q).vertices]; c = np.array([0, 0.0]); r = bao(hh - c, np.linspace(0, 2 * np.pi, 121)); ra = np.interp(np.mod(al, 2 * np.pi), np.linspace(0, 2 * np.pi, 121), r)
        a2 = al * (0.72 + 0.28 * smooth(0, 0.35, u)) if tren > s.eo + 0.05 else al * (0.85 + 0.15 * smooth(0, 0.3, u))
        ra = np.interp(np.mod(a2, 2 * np.pi), np.linspace(0, 2 * np.pi, 121), r)
        nep = 0.006 * np.sin(a2 * 17 + 1.0) * smooth(0.03, 0.5, u)
        if last is not None:
            ra = np.maximum(ra, last * 0.995)
        last = ra
        rr = ra + 0.008 + nep
        rw.append(np.stack([c[0] + np.sin(a2) * rr, np.full(k, y), c[1] + np.cos(a2) * rr], 1))
    m = ong(rw, np.zeros((h * k, len(N))), kin=False); m.a["W"] = w_gan(P, W, m.v, 16)
    if m.n()[:, 2].sum() < 0:
        m.f = m.f[:, ::-1]
    m.v = muot(m.v, m.f, 2, 0.4)
    o = [Manh(m, kenh, vai, lop=lop, tris=520, ten="tap_de")]
    if no_:
        o += [Manh(x.m, kenh, vai, lop=lop, tris=130, mep=False, ten="day_tap_de") for x in dai_lung(s, bo + o, cao=0.022, co_khoa=False, y=s.eo + 0.0)]
    return o


def ket(s, bo, ys=(0.16,), mau="kim"):
    return []


MON_PHU = {
    "dai": dai_lung, "khan_that": khan_that, "day_cheo": day_cheo,
    "hai_day": lambda s, bo: (lambda a: a + bien_nguc(s, a))(day_cheo(s, bo, 1, kenh="lot") + day_cheo(s, bo, -1, kenh="lot", doi=0.0095)) + tui_dan(s, bo),
    "mot_day": lambda s, bo: day_cheo(s, bo, 1, kenh="lot") + tui_dan(s, bo),
    "day_kiem": lambda s, bo: day_cheo(s, bo, -1, rong=0.065),
    "khan_co": khan_co, "ca_vat": lambda s, bo: khan_co(s, bo, kenh="so_mi", kieu="ca_vat"),
    "cau_vai": cau_vai, "ngu_vai": lambda s, bo: cau_vai(s, bo, tua=False),
    "tap_de": tap_de, "yem_da": lambda s, bo: tap_de(s, bo, tren=s.mc["vai"] - 0.13, duoi=s.mc["goi"] + 0.02, rong=52, kenh="day", vai="da_san"),
}
