#!/usr/bin/env python3
"""Dựng lưới trong game từ món đồ: rút gọn + trải UV + bake nếp gấp từng món (dùng chung), rồi ghép từng kiểu × dáng người.

  dung.py mon            rút gọn, UV, bake mọi món → build/nguoi/mon/*.npz, *.png
  dung.py kieu [tên...]  ghép kiểu × dáng → build/nguoi/luoi/<kiểu>_<dáng>.npz
"""
import os, sys, glob, time, json
import numpy as np
from scipy.spatial import cKDTree
import xatlas
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh
from PIL import Image
import do, kieu, luoi, ma, mh, phu, than, ve, xuong
from do import K, V, Manh, May, pn
from luoi import Luoi
from than import smooth

GOC = os.path.join(mh.ROOT, "build", "nguoi")
MON = os.path.join(GOC, "mon"); LUOI = os.path.join(GOC, "luoi")
CO = 1024
N = xuong.NAMES


class Tia:
    def __init__(s, v, f):
        s.sc = rtcs.EmbreeScene(); s.m = TriangleMesh(s.sc, np.ascontiguousarray(v[f], np.float32)); s.f = f

    def ban(s, o, d, xa=None):
        r = s.sc.run(np.ascontiguousarray(o, np.float32), np.ascontiguousarray(d, np.float32), query="INTERSECT", dists=None if xa is None else np.full(len(o), xa, np.float32), output=1)
        return r      # primID, tfar, u, v

    def che(s, o, d, xa):
        r = s.sc.run(np.ascontiguousarray(o, np.float32), np.ascontiguousarray(d, np.float32), query="OCCLUDED", dists=np.full(len(o), xa, np.float32))
        return r


def cau(n, seed=0):
    """n hướng đều trên bán cầu quanh +z, trọng số cos."""
    i = np.arange(n) + 0.5; r = np.sqrt(i / n); a = np.pi * (1 + 5 ** 0.5) * i
    return np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)


def khung(n):
    a = np.where(np.abs(n[:, 1:2]) < 0.9, [[0, 1.0, 0]], [[1.0, 0, 0]])
    t = np.cross(a, n); t /= np.linalg.norm(t, axis=1, keepdims=True)
    return t, np.cross(n, t)


def ao(tia, p, n, so=48, xa=0.25, lech=0.002):
    """Độ thoáng (0 kín … 1 thoáng) của điểm p nhìn theo n."""
    H = cau(so); t, b = khung(n); mo = np.zeros(len(p))
    for h in H:
        d = t * h[0] + b * h[1] + n * h[2]
        r = np.asarray(tia.che(p + n * lech + d * lech, d, xa))
        mo += (r < 0) if r.dtype != bool else ~r
    return mo / so


# ---------- Trải UV ----------
def trai(m, goc_doc=None, texel=None):
    """xatlas; xoay từng mảng cho hướng "xuống" trùng trục V (sợi vải thẳng). Trả (chỉ số đỉnh cũ, uv, f mới, mét / đơn vị uv)."""
    at = xatlas.Atlas(); at.add_mesh(m.v.astype(np.float32), m.f.astype(np.uint32))
    co = xatlas.ChartOptions(); co.max_iterations = 4; co.normal_deviation_weight = 1.2; co.max_cost = 3.0
    at.generate(co, xatlas.PackOptions())
    vm, idx, uv = at[0]
    vm = vm.astype(int); idx = idx.astype(int).reshape(-1, 3)
    # Mảng = thành phần liền trong idx.
    from scipy import sparse
    k, lab = sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(idx) * 2), (np.r_[idx[:, 0], idx[:, 1]], np.r_[idx[:, 1], idx[:, 2]])), (len(vm), len(vm))), directed=False)
    P = m.v[vm]; uv = uv.astype(float) * [at.width, at.height]
    xuongd = np.tile([0, -1.0, 0], (len(P), 1)) if goc_doc is None else goc_doc[vm]
    out = np.zeros_like(uv)
    fl = lab[idx[:, 0]]
    for c in range(k):
        F = idx[fl == c]; vi = lab == c
        if len(F) == 0:
            continue
        e1, e2 = P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]; u1, u2 = uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]]
        det = u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]; A3 = np.linalg.norm(np.cross(e1, e2), axis=1); ok = np.abs(det) > 1e-9
        if not ok.any():
            out[vi] = uv[vi] * 1e-4; continue
        r = 1 / det[ok, None]
        T = (e1[ok] * u2[ok, 1:2] - e2[ok] * u1[ok, 1:2]) * r; B = (e2[ok] * u1[ok, 0:1] - e1[ok] * u2[ok, 0:1]) * r
        w = A3[ok]; dn = xuongd[F[ok, 0]]
        # hướng xuống trong không gian uv
        T2, B2 = T / (T ** 2).sum(1, keepdims=True), B / (B ** 2).sum(1, keepdims=True)
        g = np.array([((dn * T2).sum(1) * w).sum(), ((dn * B2).sum(1) * w).sum()])
        a = np.arctan2(g[0], g[1]) if np.linalg.norm(g) > 1e-9 else 0.0
        sc = np.sqrt(A3.sum() / np.abs(det).sum())          # mét / đơn vị
        R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])
        out[vi] = (uv[vi] @ R.T) * sc
    # Xếp lại không xoay.
    a2 = xatlas.Atlas(); a2.add_uv_mesh((out * 1000).astype(np.float32), idx.astype(np.uint32), lab[idx[:, 0]].astype(np.uint32)) if _co_mat(a2) else a2.add_uv_mesh((out * 1000).astype(np.float32), idx.astype(np.uint32))
    po = xatlas.PackOptions(); po.rotate_charts = False; po.rotate_charts_to_axis = False; po.padding = 5; po.resolution = CO; po.bilinear = True; po.bruteForce = False
    a2.pack_charts(xatlas.ChartOptions(), po) if hasattr(a2, "pack_charts") else a2.generate(xatlas.ChartOptions(), po)
    v2, i2, uv2 = a2[0]
    v2 = v2.astype(int); i2 = i2.astype(int).reshape(-1, 3); uv2 = uv2.astype(float)
    s = max(a2.width, a2.height)
    UV = uv2 * [a2.width, a2.height] / s
    # Mét mỗi đơn vị uv.
    V3 = P[v2]; A3 = np.linalg.norm(np.cross(V3[i2[:, 1]] - V3[i2[:, 0]], V3[i2[:, 2]] - V3[i2[:, 0]]), axis=1).sum()
    q1, q2 = UV[i2[:, 1]] - UV[i2[:, 0]], UV[i2[:, 2]] - UV[i2[:, 0]]
    A2 = np.abs(q1[:, 0] * q2[:, 1] - q1[:, 1] * q2[:, 0]).sum()
    return vm[v2], UV, i2, float(np.sqrt(A3 / A2))


def _co_mat(a):
    return False


def khung_uv(v, f, uv):
    """(T, B) mỗi mặt theo uv."""
    e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]; u1, u2 = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
    det = u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]; det = np.where(np.abs(det) < 1e-14, 1e-14, det)[:, None]
    return (e1 * u2[:, 1:2] - e2 * u1[:, 1:2]) / det, (e2 * u1[:, 0:1] - e1 * u2[:, 0:1]) / det


def ve_uv(uv, f, co=CO):
    """Raster tam giác trong uv: (mặt (co,co) hoặc -1, bary (co,co,3))."""
    F = np.full((co, co), -1); B = np.zeros((co, co, 3)); _rv(uv * co - 0.5, f, F, B, co)
    return F, B


from numba import njit


@njit(cache=True)
def _rv(p, f, F, B, co):
    for q in range(len(f)):
        a, b, c = p[f[q, 0]], p[f[q, 1]], p[f[q, 2]]
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-12:
            continue
        x0, x1 = int(max(0, np.floor(min(a[0], b[0], c[0])))), int(min(co - 1, np.ceil(max(a[0], b[0], c[0]))))
        y0, y1 = int(max(0, np.floor(min(a[1], b[1], c[1])))), int(min(co - 1, np.ceil(max(a[1], b[1], c[1]))))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                w1 = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / d
                w2 = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / d
                w0 = 1 - w1 - w2
                if w0 >= -0.02 and w1 >= -0.02 and w2 >= -0.02:
                    if F[y, x] < 0 or min(w0, w1, w2) > B[y, x].min():
                        F[y, x] = q; B[y, x, 0] = w0; B[y, x, 1] = w1; B[y, x, 2] = w2


def loang(img, co, lan=6):
    """Loang màu ra ngoài mảng cho mipmap không lem."""
    from scipy import ndimage
    _, (iy, ix) = ndimage.distance_transform_edt(~co, return_indices=True)
    return img[iy, ix]


# ---------- Một món ----------
def lam_mon(ten, ms=None):
    g, t = ten.split("_", 1); ms = ms or do.doc(g, t)
    LV, LF, LW, Lk, Lv, Lm = [], [], [], [], [], []; o = 0
    for i, q in enumerate(ms):
        v, f = q.m.v, q.m.f
        if q.tris and len(f) > q.tris:
            n = pn(q.m, 1)
            f2, e = luoi.rut(v, f, q.tris, attrs=n, w=[0.02] * 3, err=0.2)
        else:
            f2 = f
        u, inv = np.unique(f2, return_inverse=True)
        LV.append(v[u]); LF.append(inv.reshape(-1, 3) + o); LW.append(q.m.a["W"][u]); Lk.append(np.full(len(u), i)); o += len(u)
    L = Luoi(np.concatenate(LV), np.concatenate(LF), W=np.concatenate(LW), manh=np.concatenate(Lk))
    vm, uv, f, met = trai(L)
    v = L.v[vm]; W = L.a["W"][vm]; mi = L.a["manh"][vm].astype(int)
    n = luoi.normals(L.v, L.f)[vm]
    # Bake.
    F, B = ve_uv(uv, f); co_ = F >= 0; fi = F[co_]; b = B[co_]; tri = f[fi]
    P = (v[tri] * b[:, :, None]).sum(1); Nn = (n[tri] * b[:, :, None]).sum(1); Nn /= np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9
    T, _ = khung_uv(v, f, uv); T = T[fi]; T = T - Nn * (T * Nn).sum(1, keepdims=True); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-12
    Bi = np.cross(Nn, T); _, B0 = khung_uv(v, f, uv); sg = np.sign((Bi * B0[fi]).sum(1)); sg[sg == 0] = 1; Bi = Bi * sg[:, None]
    dN = Nn.copy(); A = np.ones(len(P)); D = np.ones(len(P)) * 0.06
    mt = mi[f[:, 0]][fi]
    tat_ca = [(q.m.v, q.m.f) for q in ms if q.tris != 0 or len(ms) == 1]
    ov = np.cumsum([0] + [len(x) for x, _ in tat_ca]); TC = Tia(np.concatenate([x for x, _ in tat_ca]), np.concatenate([y + ov[i] for i, (_, y) in enumerate(tat_ca)]))
    for i, q in enumerate(ms):
        k = mt == i
        if not k.any() or (q.tris == 0):
            continue
        hv, hf = q.m.v, q.m.f; hn = pn(q.m, 1); tia = Tia(hv, hf)
        d_b = luoi.kc_bien(hv, hf, 0.06) if q.mep else np.full(len(hv), 0.06)
        va_ = ao(TC, hv, hn, 40, 0.09, 0.0015); va_ = luoi.muot(va_, hf, 2)
        best = np.full(k.sum(), 1e9); pid = np.full(k.sum(), -1); bu = np.zeros((k.sum(), 2))
        for s in (1, -1):
            r = tia.ban(P[k] - Nn[k] * 0.02 * s, Nn[k] * s, 0.04); ok = r["primID"] >= 0; dd = np.abs(r["tfar"] - 0.02)
            # chỉ nhận mặt cùng chiều
            fnn = (hn[hf[np.maximum(r["primID"], 0), 0]] * Nn[k]).sum(1) > 0.0; m_ = ok & fnn & (dd < best)
            best[m_] = dd[m_]; pid[m_] = r["primID"][m_]; bu[m_, 0] = r["u"][m_]; bu[m_, 1] = r["v"][m_]
        miss = pid < 0
        w = np.stack([1 - bu[:, 0] - bu[:, 1], bu[:, 0], bu[:, 1]], 1); th = hf[np.maximum(pid, 0)]
        if miss.any():
            _, nn_ = cKDTree(hv).query(P[k][miss]); th[miss] = nn_[:, None]; w[miss] = [1, 0, 0]
        dN[k] = (hn[th] * w[:, :, None]).sum(1); A[k] = (va_[th] * w).sum(1); D[k] = (d_b[th] * w).sum(1)
    dN /= np.linalg.norm(dN, axis=1, keepdims=True) + 1e-9
    tn = np.stack([(dN * T).sum(1), (dN * Bi).sum(1), np.maximum((dN * Nn).sum(1), 0.15)], 1); tn /= np.linalg.norm(tn, axis=1, keepdims=True)
    img = np.zeros((CO, CO, 4)); img[..., :2] = 0.5; img[..., 2:] = 1
    img[co_] = np.stack([tn[:, 0] * 0.5 + 0.5, tn[:, 1] * 0.5 + 0.5, A, np.clip(D / 0.06, 0, 1)], 1)
    img = loang(img, co_)
    os.makedirs(MON, exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(MON, ten + ".png"))
    np.savez_compressed(os.path.join(MON, ten + ".npz"), v=v, f=f, uv=uv, W=W, manh=mi, met=met, n=n, kenh=np.array([q.kenh for q in ms]), vai=np.array([q.vai for q in ms]), lop=np.array([q.lop for q in ms]),
                        hai=np.array([q.hai for q in ms]), mep=np.array([q.mep for q in ms]), ten=np.array([q.ten for q in ms]), tris=np.array([q.tris for q in ms]))
    print(ten, len(v), len(f), "m/uv %.2f" % met, "phủ %.2f" % co_.mean(), flush=True)


if __name__ == "__main__":
    if sys.argv[1] == "mon":
        G = {g + "_" + t: (lambda g=g, t=t: phu.giay(g) if t == "giay" else phu.bot(g, "tron" if t == "bot_tron" else "lat")) for g in "mf" for t in ("giay", "bot", "bot_tron")}
        for t in sys.argv[2:] or list(do.MON) + list(G):
            lam_mon(t, G[t]() if t in G else None)
    if sys.argv[1] == "kieu":
        import ghep
        ghep.main(sys.argv[2:])
