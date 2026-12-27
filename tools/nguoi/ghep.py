"""Ghép một kiểu: xếp lớp (lớp trong lún vào dưới lớp ngoài), bỏ mặt khuất, AO, LOD, chuyển sang từng dáng người."""
import os, json
import numpy as np
from scipy.spatial import cKDTree
from scipy import sparse
import do, dung, kieu, luoi, ma, mh, phu, than, xuong
from do import K, V, Manh, May, pn
from dung import Tia, MON, LUOI, cau, khung
from luoi import Luoi
from than import smooth

N = xuong.NAMES
GIAY_MON = [g + "_" + t for g in "mf" for t in ("giay", "bot", "bot_tron")]
TANG = ["_phang"] + sorted(do.MON) + GIAY_MON           # thứ tự lớp trong mảng ảnh nếp (0 = phẳng)
THU_TU = {"quan": 0, "quan_ong": 0, "quan_dai": 0, "quan_long": 0}


class Bo:
    """Tập mảnh thấp đa giác: v, f, W, uv + thuộc tính mỗi đỉnh."""
    pass


def _da(ten):
    """Da thân (đã cắt ở cổ) của một dáng: v, f, uv, W; đỉnh tách theo uv."""
    d = than.dang(ten); B = mh.base(); f, t = ma.tam_giac()
    W = than.trong_so()[:than.NB].copy(); h = than.do_cao_co(d)[:than.NB]
    # Sát mặt cắt: bám hẳn xương đầu (đầu là vật cứng gắn vào xương này).
    k = smooth(-0.040, -0.006, h) * (np.abs(d["v"][:than.NB, 0]) < 0.12) * (d["v"][:than.NB, 1] > d["J"]["DEF-neck"][0][1] - 0.02)
    W = W * (1 - k[:, None]); W[:, N.index("DEF-head")] += k
    return d["v"][:than.NB], f, W, h


def _tach_uv(m, f, t, uv):
    """Đỉnh duy nhất theo (vị trí, uv)."""
    key = f.reshape(-1).astype(np.int64) * 100000 + t.reshape(-1)
    u, i, inv = np.unique(key, return_index=True, return_inverse=True)
    return f.reshape(-1)[i], uv[t.reshape(-1)[i]], inv.reshape(-1, 3)


def da_cat(dg):
    """Lưới da đã cắt cổ, uv MakeHuman. Cách cắt giống nhau mọi dáng (tính trên dáng tham chiếu cùng giới)."""
    ref = do.REF[than.DANG[dg][0]]
    B = mh.base(); f, t = ma.tam_giac(); _, _, _, h = _da(ref)
    gi, uv, fn = _tach_uv(None, f, t, B["uv"])
    v, _, W, _ = _da(dg)
    m = Luoi(v[gi], fn, uv=uv, W=W[gi], h=h[gi], gi=gi.astype(float), n=luoi.normals(v, f)[gi])
    return luoi.cat(m, -m.a["h"], hut=0)


def rut_da(m, tri):
    """Rút gọn da: mặt cắt cổ khoá cứng."""
    b = np.zeros(len(m.v), np.uint8); key = np.round(m.v, 6)
    b[np.abs(m.a["h"]) < 1e-6] = 1
    A = np.concatenate([m.a["n"] * 0.02, m.a["uv"] * 0.06], 1)
    f, e = luoi.rut(m.v, m.f, tri, attrs=A, w=[1.0] * 5, lock=b, err=0.05)
    return f


def han(v):
    """Chỉ số hàn đỉnh trùng vị trí."""
    _, inv = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    return inv.reshape(-1)


def phap(v, f, h):
    n = luoi.normals(v, f); s = np.zeros((h.max() + 1, 3)); np.add.at(s, h, n * 1.0)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    s[:] = 0
    for k in range(3):
        np.add.at(s, h[f[:, k]], fn)
    s /= np.linalg.norm(s, axis=1, keepdims=True) + 1e-12
    return s[h]


CO_DINH = ("co_tayL", "co_tayR", "bau", "khan_co", "diem", "nut", "nut_co", "khoa", "khoaL", "khoaR", "quaiL", "quaiR", "giay", "bot", "bien", "tui_dan", "nap", "huy", "cau_vai", "dai_vai", "tua", "day_that", "duoi", "nut_khan", "ongL", "ongR")


def xep_lop(v, f, lop, h, lan=3, kin=0.0035, tran=0.055, cd=None):
    """Đẩy lớp trong vào dưới lớp ngoài. lop theo đỉnh."""
    v = v.copy(); lf = lop[f[:, 0]]; ds = sorted(set(lop))
    A = luoi.ke(np.stack([h[f[:, k]] for k in range(3)], 1), h.max() + 1)
    hv = np.zeros(h.max() + 1, int); hv[h] = np.arange(len(h))
    for L in reversed(ds[:-1]):
        ngoai = lf > L; trong = lf == L
        if cd is not None:
            ngoai &= ~cd[f[:, 0]]; trong &= ~cd[f[:, 0]]
        if not ngoai.any() or not trong.any():
            continue
        fo, fi = f[ngoai], f[trong]; iv = np.unique(fi)
        for it in range(lan):
            n = phap(v, f, h); to = Tia(v, fo); nfo = np.cross(v[fo[:, 1]] - v[fo[:, 0]], v[fo[:, 2]] - v[fo[:, 0]]); nfo /= np.linalg.norm(nfo, axis=1, keepdims=True) + 1e-12
            dl = np.zeros(h.max() + 1)

            def do_(p, nn, vs):
                # mặt ngoài nằm sau lưng p (p lòi ra) hoặc quá sát phía trước
                r = to.ban(p + nn * kin, -nn, tran + kin); ok = (r["primID"] >= 0)
                cg = (nfo[np.maximum(r["primID"], 0)] * nn).sum(1) > 0.15
                s = np.where(ok & cg, r["tfar"], 0.0)
                for k in range(vs.shape[1]):
                    np.maximum.at(dl, h[vs[:, k]], s)
            do_(v[iv], n[iv], iv[:, None])
            c = v[fi].mean(1); nc = n[fi].mean(1); nc /= np.linalg.norm(nc, axis=1, keepdims=True) + 1e-9
            do_(c, nc, fi)
            for a, b in ((0, 1), (1, 2), (2, 0)):
                c = (v[fi[:, a]] + v[fi[:, b]]) / 2; nc = n[fi[:, a]] + n[fi[:, b]]; nc /= np.linalg.norm(nc, axis=1, keepdims=True) + 1e-9
                do_(c, nc, fi[:, [a, b]])
            if dl.max() < 1e-4:
                break
            for _ in range(2):
                dl = np.maximum(dl, (A @ dl) * 0.75)
            nw = np.zeros((h.max() + 1, 3)); nw[h] = n
            v[iv] = v[iv] - nw[h[iv]] * dl[h[iv]][:, None]
    return v


def thay(v, f, n, hai, them=None, so=72, xa=1.2, chan=None):
    """Mặt nhìn thấy được từ ngoài: bắn tia từ tâm và gần ba góc mỗi mặt."""
    tia = Tia(v if them is None else np.concatenate([v, them[0]]), f if them is None else np.concatenate([f, them[1] + len(v)]))
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
    H = cau(so); vis = np.zeros(len(f), int)
    for b in ((1 / 3, 1 / 3, 1 / 3), (0.8, 0.1, 0.1), (0.1, 0.8, 0.1), (0.1, 0.1, 0.8)):
        c = v[f[:, 0]] * b[0] + v[f[:, 1]] * b[1] + v[f[:, 2]] * b[2]
        for sg in (1, -1):
            k = np.arange(len(f)) if sg == 1 else np.nonzero(hai)[0]
            nn = fn[k] * sg; t, bb = khung(nn)
            for h in H:
                d = t * h[0] + bb * h[1] + nn * h[2]
                r = tia.ban(c[k] + nn * 0.0012, d, xa)
                vis[k] += r["primID"] < 0
    return vis


K_TEN = lambda t: 0.0


def ep(s, A, khoac, gile, chan):
    """Ép lớp trong sát người ở chỗ có lớp ngoài (sơ mi trong áo khoác, quần nhét vào bốt)."""
    v = A["v"].copy(); sd = ma.sdf(s.ten); d, g = sd.grad(v); W = A["W"]; t = A["ten"]
    aw = sum(W[:, i] for i, n in enumerate(N) if any(q in n for q in ("upper_arm", "forearm", "hand", "f_", "thumb")))
    tay = np.minimum(np.linalg.norm(v - s.J["DEF-hand.L"], axis=1), np.linalg.norm(v - s.J["DEF-hand.R"], axis=1)); xa_tay = smooth(0.075, 0.13, tay)
    dich = np.full(len(v), 9.0); k = np.zeros(len(v))
    sm = np.isin(t, ("so_mi", "ao_lot")); gl = np.isin(t, ("ghi_le", "yem", "nep"))
    if khoac:
        dich[sm] = 0.0065; k[sm] = xa_tay[sm]
        dich[gl] = 0.0125; k[gl] = 1.0
        q = np.isin(t, ("quan", "quan_ong", "quan_dai")); dich[q] = 0.016; k[q] = smooth(s.mc["goi"] + 0.10, s.mc["hong"] - 0.10, v[q, 1])
    elif gile:
        dich[sm] = 0.0085; k[sm] = 1 - smooth(0.10, 0.45, aw[sm])
    v = v - g * (np.maximum(d - dich, 0) * k)[:, None]
    if chan.startswith("bot"):
        b = np.isin(t, ("bot",)); top = v[b][:, 1].max(); q = np.isin(t, ("quan", "ongL", "ongR", "quan_long", "tat", "quan_dai"))
        d, g = sd.grad(v); w = smooth(top + 0.075, top - 0.004, v[:, 1]) * q; v = v - g * (np.maximum(d - 0.0055, 0) * w)[:, None]
    return v


def khuat(s, A, khoac):
    """Phần chắc chắn nằm kín dưới áo khoác: bỏ hẳn cho nhẹ và khỏi lòi."""
    v, W, t = A["v"], A["W"], A["ten"]; k = np.zeros(len(v), bool)
    if not khoac:
        return k
    aw = sum(W[:, i] for i, n in enumerate(N) if any(q in n for q in ("upper_arm", "forearm", "hand", "f_", "thumb")))
    sm = np.isin(t, ("so_mi", "ao_lot")); gl = np.isin(t, ("ghi_le", "yem")); x, z = np.abs(v[:, 0]), v[:, 2]
    k |= sm & ((aw > 0.30) | (z < 0.02) | (x > 0.115)); k |= gl & ((z < 0.0) | (x > 0.15))
    if gl.any() and not (v[gl & (z > 0.05)][:, 1].size and np.abs(v[gl & (z > 0.05)][:, 0]).min() > 0.02):       # ghi-lê cài kín
        k |= sm & (v[:, 1] < s.mc["co"] - 0.27)
    return k & (v[:, 1] < s.mc["co"] - 0.03)


def cung(v, A, f):
    """Vật cứng nhỏ (cúc, khoá, biển): dời nguyên khối theo vải bên dưới."""
    r = np.isin(A["ten"], ("nut", "day_that")); d = v - A["v"]
    if not r.any():
        return v
    from scipy.sparse import csgraph, coo_matrix
    n = len(v); k, l = csgraph.connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n, n)), directed=False)
    out = v.copy()
    # cúc cứng cạnh đã tách đỉnh theo uv: gom theo vị trí gần
    for lp in np.unique(A["lop"][r]):
        q = np.nonzero(r & (A["lop"] == lp))[0]; nen = np.nonzero(~r & (A["lop"] <= lp) & (A["lop"] >= lp - 2) & np.isin(A["ten"], ("ghi_le", "yem", "nep", "khoac", "ao_ngan", "ve")))[0]
        if len(nen) == 0:
            continue
        _, i = cKDTree(A["v"][nen]).query(A["v"][q], k=4); out[q] = A["v"][q] + d[nen[i]].mean(1)
    return out


def da_trong_tay(s, v, f, W, la_da, vis):
    """Da nằm sâu trong ống tay (tia nhìn lọt qua cổ tay áo nên chưa bị bỏ): gập khuỷu là đâm ra ngoài vải."""
    c = v[f].mean(1); bo = np.zeros(len(f), bool)
    for S_ in "LR":
        co, kh, va_ = (np.asarray(s.J[f"DEF-{q}.{S_}"]).reshape(-1)[:3] for q in ("hand", "forearm", "upper_arm"))
        w = sum(W[:, i] for i, n in enumerate(N) if n.endswith("." + S_) and any(q in n for q in ("upper_arm", "forearm", "hand", "f_", "thumb")))[f].mean(1)
        L = np.linalg.norm(kh - co); x = (c - co) @ (kh - co) / L; x = np.where(x > L, L + np.maximum((c - kh) @ (va_ - kh) / np.linalg.norm(va_ - kh), 0), x)
        vai = ~la_da & (w > 0.6)
        if vai.sum() > 60:
            bo |= la_da & (w > 0.6) & (x > np.percentile(x[vai], 1) + 0.05) & (vis < 40)
    return bo


def ghep_ref(ten):
    """Ghép trên dáng tham chiếu: dict tĩnh (dùng chung mọi dáng)."""
    g, mon, pk, chan, ds = kieu.KIEU[ten]; s = May(g); ref = do.REF[g]
    P = []          # (v, f, W, uv, lop, kenh, vai, hai, tang, met, ten)
    day_du = []
    for t in mon + ([] if chan == "tran" else [chan]):
        z = np.load(os.path.join(MON, f"{g}_{t}.npz")); mi = z["manh"]
        P.append(dict(v=z["v"], f=z["f"], W=z["W"], uv=z["uv"], lop=z["lop"][mi], kenh=z["kenh"][mi], vai=z["vai"][mi], hai=z["hai"][mi], tang=np.full(len(mi), TANG.index(f"{g}_{t}")), met=np.full(len(mi), float(z["met"])), ten=z["ten"][mi], mep=z["mep"][mi]))
        day_du += do.doc(g, t) if t in mon else {"giay": phu.giay, "bot": phu.bot, "bot_tron": lambda x: phu.bot(x, "tron")}[t](g)
    for q in kieu.phu_kien(s, day_du, pk):
        f = q.m.f; v = q.m.v
        if q.tris and len(f) > q.tris:
            f, _ = luoi.rut(v, f, q.tris, attrs=pn(q.m, 1), w=[0.02] * 3, err=0.2)
        u, inv = np.unique(f, return_inverse=True); m = Luoi(v[u], inv.reshape(-1, 3))
        vm, uv, f2, met = dung.trai(m); W = q.m.a["W"][u][vm]; k = len(vm)
        P.append(dict(v=m.v[vm], f=f2, W=W, uv=uv, lop=np.full(k, q.lop), kenh=np.full(k, q.kenh), vai=np.full(k, q.vai), hai=np.full(k, q.hai), tang=np.zeros(k, int), met=np.full(k, met), ten=np.full(k, q.ten), mep=np.full(k, q.mep)))
    o = np.cumsum([0] + [len(p["v"]) for p in P])
    A = {k: np.concatenate([p[k] for p in P]) for k in P[0] if k != "f"}; f = np.concatenate([p["f"] + o[i] for i, p in enumerate(P)])
    # Khăn thắt lưng đi cùng dây da chéo thì sang kênh khăn (khác màu dây da).
    if (A["ten"] == "day_cheo").any() and not (A["kenh"] == do.K["khan"]).any():
        A["kenh"] = np.where(np.isin(A["ten"], ("khan_that", "nut_khan", "duoi")), do.K["khan"], A["kenh"])
    # Bỏ cổ sơ mi khi đã có khăn cổ hoặc áo khoác phủ ngoài.
    co_khoac = np.isin(A["ten"], ("khoac", "ao_ngan")).any(); co_gile = np.isin(A["ten"], ("ghi_le", "yem")).any()
    if co_khoac or (A["ten"] == "khan_co").any():
        f = f[~((A["ten"] == "bau") & (A["lop"] == 1))[f[:, 0]]]
    f = f[~khuat(s, A, co_khoac)[f].all(1)]
    A["v"] = ep(s, A, co_khoac, co_gile, chan)
    h = han(A["v"] + A["lop"][:, None] * 10.0 + np.array([K_TEN(t) for t in A["ten"]])[:, None] * 0.0)
    cd = np.isin(A["ten"], CO_DINH)
    v = xep_lop(A["v"], f, A["lop"].astype(int), h, cd=cd)
    v = cung(v, A, f)
    # Da: độ chi tiết vừa.
    D = da_cat(ref); nd = len(D.v)
    fd = rut_da(D, 9000)
    # Đầu tạm để che: dáng tham chiếu.
    B = mh.base(); ft, _ = ma.tam_giac(); dv = than.dang(ref)["v"][:than.NB]; hh = than.do_cao_co(than.dang(ref))[:than.NB]
    dau = ft[(hh[ft] > 0).all(1)]
    va = np.concatenate([D.v, v]); fa = np.concatenate([fd, f + nd]); hai = np.concatenate([np.zeros(nd, bool), A["hai"].astype(bool)])
    nn = None
    # Da lún nhẹ dưới vải để khỏi lòi khi cử động.
    lop_a = np.concatenate([np.zeros(nd, int), A["lop"].astype(int)]); ha = np.concatenate([han(D.v), h + han(D.v).max() + 1])
    cda = np.concatenate([np.zeros(nd, bool), np.isin(A["ten"], ("khoa", "khoaL", "khoaR", "nut", "bien", "day_that", "tua"))])
    va = xep_lop(va, fa, np.minimum(lop_a, 1), ha, lan=2, kin=0.005, tran=0.03, cd=cda)
    vis = thay(va, fa, None, hai[fa[:, 0]], (dv, dau))
    giu = vis > 0
    y = va[fa][:, :, 1].mean(1); la_da = fa[:, 0] < nd
    if any(t.startswith("vay") for t in mon):
        giu &= ~(la_da & (y > 0.16) & (y < s.eo + 0.02) & (np.abs(va[fa][:, :, 0].mean(1)) < 0.30))
    if chan != "tran":
        giu &= ~(la_da & (y < 0.10)); giu &= ~((np.concatenate([np.full(nd, "da"), A["ten"]])[fa[:, 0]] == "tat") & (y < 0.088))
    if chan.startswith("bot"):          # phần khuất trong bốt
        top = va[nd:][A["ten"] == "bot"][:, 1].max(); tn = np.concatenate([np.full(nd, "da"), A["ten"]])[fa[:, 0]]
        giu &= ~(np.isin(tn, ("da", "tat", "quan", "ongL", "ongR", "quan_long", "quan_dai")) & (y < top - 0.045))
        vis[np.isin(tn, ("da", "tat", "quan", "ongL", "ongR", "quan_long", "quan_dai")) & (y < top - 0.045)] = -1
    # Nới một vòng cho da và lớp trong khỏi hở khi cử động.
    mk = np.zeros(ha.max() + 1, bool); mk[ha[fa[giu]].reshape(-1)] = True
    noi = mk[ha[fa]].any(1) & (vis >= 0)
    if chan != "tran":
        noi &= ~(la_da & (y < 0.10))
    giu |= noi & ~(la_da & (vis == 0) & False)
    giu &= ~da_trong_tay(s, va, fa, np.concatenate([D.a["W"], A["W"]]), la_da, vis)
    fa = fa[giu]; u, inv = np.unique(fa, return_inverse=True); fa = inv.reshape(-1, 3)
    R = dict(v=va[u], f=fa, h=np.unique(ha[u], return_inverse=True)[1], W=np.concatenate([D.a["W"], A["W"]])[u], uv=np.concatenate([D.a["uv"], A["uv"]])[u],
             kenh=np.concatenate([np.zeros(nd), A["kenh"]])[u].astype(int), vai=np.concatenate([np.zeros(nd), A["vai"]])[u].astype(int), tang=np.concatenate([np.zeros(nd), A["tang"]])[u].astype(int),
             met=np.concatenate([np.ones(nd), A["met"]])[u], lop=lop_a[u], hai=hai[u], gi=np.concatenate([D.a["gi"], np.full(len(v), -1)])[u], khoa=np.concatenate([np.abs(D.a["h"]) < 1e-6, np.zeros(len(v), bool)])[u],
             ten=np.concatenate([np.full(nd, "da"), A["ten"]])[u], goc=u, nd=nd)
    n = phap(R["v"], R["f"], R["h"])
    # AO giữa các lớp.
    tia = Tia(np.concatenate([R["v"], dv]), np.concatenate([R["f"], dau + len(R["v"])]))
    a = dung.ao(tia, R["v"], n, 96, 0.35, 0.004); a2 = dung.ao(tia, R["v"], -n, 48, 0.35, 0.004) * 0
    aw = np.zeros(R["h"].max() + 1); cn = np.bincount(R["h"]); aw = np.bincount(R["h"], a) / cn
    Ak = luoi.ke(np.stack([R["h"][R["f"][:, k]] for k in range(3)], 1), len(aw)); aw = 0.5 * aw + 0.5 * (Ak @ aw)
    R["ao"] = aw[R["h"]]
    # Độ lay theo gió: vạt áo, đuôi khăn, váy.
    y = R["v"][:, 1]; lay = np.zeros(len(y))
    for t, a_, b_, w in (("khoac", s.mc["hong"] - 0.05, 0.55, 1.0), ("ve", s.mc["hong"] - 0.05, 0.55, 1.0), ("vat_lat", s.mc["hong"] - 0.05, 0.55, 1.0), ("vay", s.mc["hong"] - 0.10, 0.08, 0.8), ("duoi", s.eo - 0.02, s.eo - 0.32, 1.0), ("tap_de", s.mc["hong"], 0.3, 0.8),
                         ("diem", s.mc["co"] - 0.10, s.mc["co"] - 0.26, 0.35), ("quan_ong", s.mc["goi"], 0.15, 0.35), ("quan_dai", s.mc["goi"], 0.12, 0.15)):
        k = R["ten"] == t; lay[k] = w * smooth(a_, b_, y[k])
    R["lay"] = lay
    R["n"] = n; R["cd"] = np.isin(R["ten"], CO_DINH)
    return R


def lod(R):
    """LOD bằng meshoptimizer trên cả lưới; [(sai số m, f)]."""
    v, f, n = R["v"], R["f"], R["n"]
    A = np.concatenate([n * 0.012, R["uv"] * R["met"][:, None] * 0.02 * (R["kenh"] > 0)[:, None], R["W"][:, [N.index("DEF-thigh.L"), N.index("DEF-thigh.R")]] * 0.02], 1)
    out = []
    for r in (0.5, 0.22, 0.09):
        f2, e = luoi.rut(v, f, len(f) * r, attrs=A, w=[1.0] * A.shape[1], lock=R["khoa"].astype(np.uint8) if r > 0.3 else None, err=0.08, opt=0)
        if len(f2) < len(f) * 0.95:
            out.append((e, f2))
    return out


def xa(R):
    """Lưới xa: hàn theo (vị trí, kênh màu), bỏ uv, rút mạnh. Trả (chỉ số đỉnh gốc, f, [(sai số, f)])."""
    f = R["f"]; bo_ = np.isin(R["ten"], ("nut", "day_that", "khoa", "khoaL", "khoaR", "nep", "tua")); f = f[~bo_[f[:, 0]]]
    key = R["h"].astype(np.int64) * 32 + R["kenh"]; u, i, inv = np.unique(key, return_index=True, return_inverse=True); inv = inv.reshape(-1); fw = inv[f]
    v, n = R["v"][i], R["n"][i]; lay = np.eye(16)[R["kenh"][i]] * 0.02
    A = np.concatenate([n * 0.006, lay], 1); out = []
    for t in (900, 340):
        q, e = luoi.rut(v, fw, t, attrs=A, w=[1.0] * A.shape[1], err=0.6, opt=0); out.append((e, q))
    od = np.unique(out[0][1]); mp = np.full(len(v), -1); mp[od] = np.arange(len(od))
    return i[od], [(e, mp[q]) for e, q in out if (mp[q] >= 0).all()]


def chuyen(R, dg, g):
    """Chuyển đỉnh ghép ở dáng tham chiếu sang dáng dg."""
    ref = do.REF[g]
    if dg == ref:
        return R["v"].copy()
    a, _ = ma.tron(ref); b, _ = ma.tron(dg); W = than.trong_so()[:than.NB]
    t = cKDTree(a); v = R["v"].copy(); da = R["gi"] >= 0
    d, i = t.query(v, k=32); s = np.maximum(d[:, :1] * 0.8, 0.018); w = np.exp(-(d - d[:, :1]) ** 2 / (2 * s ** 2)) * 1.0; w /= w.sum(1, keepdims=True)
    o = v + ((b - a)[i] * w[:, :, None]).sum(1)
    # Da: đúng vị trí thật của dáng (kể cả phần lún).
    D0, D1 = than.dang(ref)["v"], than.dang(dg)["v"]
    k = da; nd = R["goc"][k]
    M0 = da_cat(ref); M1 = da_cat(dg)
    o[k] = M1.v[nd] + (v[k] - M0.v[nd])
    # Vải: giữ khoảng cách tới da như ở dáng tham chiếu.
    s0, s1 = ma.sdf(ref), ma.sdf(dg); q = ~da
    d0 = s0(v[q]); p = o[q]
    for _ in range(4):
        d1, gr = s1.grad(p); can = np.minimum(d0, 0.012) * 0.85
        p = p + gr * np.maximum(can - d1, 0)[:, None]
    o[q] = p
    return o


def ghi(p, meta, arrs):
    """Tệp trung gian đọc được trong Godot: dòng JSON + các mảng thô."""
    ds, o, bl = {}, 0, []
    for k, a in arrs.items():
        a = np.ascontiguousarray(a); b = a.tobytes(); ds[k] = [o, len(b), a.dtype.str[1:], list(a.shape)]; bl.append(b); o += len(b)
    meta = dict(meta, mang=ds); j = json.dumps(meta).encode()
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "wb") as fh:
        fh.write(len(j).to_bytes(4, "little")); fh.write(j)
        for b in bl:
            fh.write(b)


def bon(W):
    i = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, i, 1); w = np.where(w < 0.01, 0, w); w /= w.sum(1, keepdims=True)
    return i.astype(np.int32), w.astype(np.float32)


def xep_dinh(f):
    """Thứ tự đỉnh theo lần dùng đầu (tốt cho bộ nhớ đệm)."""
    u, i = np.unique(f.reshape(-1), return_index=True); od = u[np.argsort(i)]; m = np.full(f.max() + 1, -1); m[od] = np.arange(len(od))
    return od, m


def hang_lop(R):
    """Thứ tự lớp cho shader (0 da .. 15 ngoài cùng): lớp ngoài được kéo về phía máy ảnh vài mm nên không bị lớp trong lòi ra khi lưới rút bớt."""
    r = R["lop"].astype(float).copy(); t = R["ten"]
    r[np.isin(t, ("nut", "khoaL", "khoaR", "quaiL", "quaiR")) & (r < 1)] = 4.0
    tay = sum(R["W"][:, i] for i, n in enumerate(N) if any(q in n for q in ("hand", "f_", "thumb")))
    r = np.where(t == "da", 4.0 * smooth(0.97, 1.0, tay), r)
    return np.clip(np.round(r), 0, 15).astype(int)


def xuat_kieu(ten):
    g, mon, pk, chan, ds = kieu.KIEU[ten]
    R = ghep_ref(ten); L = lod(R); ox, LX = xa(R)
    od, mp = xep_dinh(R["f"])
    bi, bw = bon(R["W"]); hl = hang_lop(R)
    for dg in ds:
        v = chuyen(R, dg, g)
        if dg != do.REF[g]:
            v0 = v; v = xep_lop(v, R["f"], R["lop"].astype(int), R["h"], lan=1, tran=0.02, cd=R["cd"] | (R["kenh"] == 0)); v = cung(v, dict(v=v0, ten=R["ten"], lop=R["lop"]), R["f"])
        n = phap(v, R["f"], R["h"])
        q = R["gi"] >= 0; nd = da_cat(dg).a["n"][R["goc"][q]]; n[q] = nd / np.linalg.norm(nd, axis=1, keepdims=True)      # da: pháp tuyến của cả người (liền cổ)
        col = lambda q: np.stack([R["kenh"][q], R["vai"][q] + 16 * hl[q], np.clip(R["ao"][q] * 255, 0, 255), R["lay"][q] * 255], 1).astype(np.uint8)
        a = dict(v=v[od].astype("f4"), n=n[od].astype("f4"), uv=R["uv"][od].astype("f4"), uv2=np.stack([R["tang"][od], R["met"][od]], 1).astype("f4"), c=col(od), b=bi[od], w=bw[od], f0=mp[R["f"]].astype("i4"),
                 vx=v[ox].astype("f4"), nx=n[ox].astype("f4"), uvx=R["uv"][ox].astype("f4"), uv2x=np.stack([R["tang"][ox] * (R["kenh"][ox] == 0), R["met"][ox]], 1).astype("f4"), cx=col(ox), bx=bi[ox], wx=bw[ox])
        meta = dict(ten=ten, dang=dg, g=g, lod=[], lodx=[float(e) for e, _ in LX[1:]])
        for i, (e, f2) in enumerate(LX):
            a[f"x{i}"] = f2.astype("i4")
        for i, (e, f2) in enumerate(L):
            a[f"f{i + 1}"] = mp[f2].astype("i4"); meta["lod"].append(float(e))
        ghi(os.path.join(LUOI, f"{ten}-{dg}.bin"), meta, a)
    print(ten, "đỉnh", len(od), "mặt", len(R["f"]), "LOD", [(round(e, 4), len(x)) for e, x in L], "xa", len(ox), [(round(e, 3), len(x)) for e, x in LX], flush=True)
    return R


MAU = {k: v for k, v in do.MAU.items()}


def xem(R, p, v=None, goc=((0.9, 1.2, 3.4), (-2.2, 1.3, -2.6)), f=None, size=(420, 780), dg=None, at=(0, 0.92, 0.03), fov=30):
    import ve
    v = R["v"] if v is None else v; f = R["f"] if f is None else f; ims = []
    ref = dg or do.REF["f" if R["g"] == "f" else "m"]; dv = than.dang(ref)["v"][:than.NB]; hh = than.do_cao_co(than.dang(ref))[:than.NB]; ft, _ = ma.tam_giac(); dau = ft[(hh[ft] > 0).all(1)]
    n = phap(v, f, R["h"])
    for e in goc:
        q = ve.Ve(*size, eye=e, at=at, fov=fov); q.mesh(dv, dau, (.8, .62, .5))
        for k in range(16):
            m = R["kenh"][f[:, 0]] == k
            if m.any():
                q.mesh(v, f[m], do.MAU.get(do.TEN_K[k], (.7, .7, .7)))
        ims.append(q.save(None))
    if p:
        ve.hang(ims, p)
    return ims


def xuat_dang():
    """Bộ xương từng dáng cho Godot: nghỉ (H), buộc (G), tỉ lệ bước; toạ độ Basis theo cột."""
    o = {}; t12 = lambda M: [round(float(x), 6) for x in M[:3, :4].T.reshape(-1)]
    for d in than.DANG:
        D = than.dang(d); o[d] = dict(g=D["g"], motion=float(D["motion"]), H=[t12(np.asarray(M)) for M in D["H"]], G=[t12(np.asarray(M)) for M in D["G"]])
    m = {k: dict(dang=F["dang"], tuoi=F["tuoi"], chung="den" if "african" in F["chung"] and "caucasian" not in F["chung"] else ("lai" if len(F["chung"]) > 1 and "african" in F["chung"] else "trang")) for k, F in than.KHUON_MAT.items()}
    p = os.path.join(mh.ROOT, "assets", "nguoi", "dang.json"); os.makedirs(os.path.dirname(p), exist_ok=True); json.dump(dict(xuong=N, dang=o, mat=m, kieu={k: dict(g=e[0], dang=list(e[4]), chan=e[3]) for k, e in kieu.KIEU.items()}), open(p, "w"), separators=(",", ":")); print("dang.json", {k: v["chung"] for k, v in m.items()})


def main(names):
    if names == ["dang"]:
        return xuat_dang()
    for t in names or list(kieu.KIEU):
        xuat_kieu(t)
