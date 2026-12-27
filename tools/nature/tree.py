"""Dựng cây cho game từ mô hình quét của Poly Haven (vài triệu tam giác):
  - tấm lá: gom lá thành cụm, vẽ vài cụm tiêu biểu xuống tấm alpha (màu, pháp tuyến), rồi đặt tấm vào đúng chỗ từng cụm;
  - thân, cành lớn: giảm lưới; độ che trời nướng theo đỉnh;
  - ảnh thế xa (impostor): 8 hướng x 3 góc cao, màu + pháp tuyến.
Chạy: python -I tools/nature/tree.py <tên> ... (tên trong TREES). Ra: assets/nature/trees/<tên>_{leaf,bark}*.webp|jpg và build/nature/<tên>.bin
(tools/nature/build_res.gd đổi .bin thành .res)."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
from common import _p
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree

UNIT = 1.4          # chiều cao mọi cây trong game (đơn vị mô hình, như Kenney) để dùng lại vị trí, tỉ lệ cũ
AZ, ELEV = 8, [4.0, 30.0, 62.0]
CELL = 256
BIN = os.path.join(ROOT, "build", "nature")

# src: mã Poly Haven; node: tiền tố nút; trunk / branch / leaf: chỉ số vật liệu; alpha: phần ảnh trong suốt; k0, k1: số cụm lá hai mức;
# t0, b0: tam giác thân, cành ở mức gần; tint: chỉnh màu lá (tuyến tính)
TREES = {
    "la_rong": dict(src="island_tree_01", trunk=[0], branch=[2], leaf=[1], alpha="leaves", k0=520, k1=110, t0=2200, b0=2600),
    "la_nghieng": dict(src="island_tree_02", trunk=[0], branch=[2], leaf=[1], alpha="leaves", k0=420, k1=95, t0=2000, b0=2200),
    "la_tron": dict(src="tree_small_02", trunk=["trunk"], branch=["branch"], leaf=["leaves"], alpha="leaves", k0=520, k1=110, t0=2200, b0=2600),
    "phuong": dict(src="jacaranda_tree", trunk=[1], branch=[0], leaf=[2], alpha="leaves", k0=1300, k1=300, t0=2600, b0=3000, thin=0.34),
    "linh_sam_a": dict(src="fir_tree_01", node="fir_tree_01_a", trunk=[1], branch=[0, 3], leaf=[2], alpha="twig", k0=620, k1=130, t0=1200, b0=2400, conifer=True),
    "linh_sam_b": dict(src="fir_tree_01", node="fir_tree_01_b", trunk=[4], branch=[0, 3], leaf=[2], alpha="twig", k0=460, k1=110, t0=1200, b0=2000, conifer=True),
    "thong_a": dict(src="pine_sapling_medium", node="pine_sapling_medium_a", trunk=[0], branch=[2], leaf=[1], alpha="twig", k0=520, k1=120, t0=2400, b0=400, conifer=True),
    "thong_b": dict(src="pine_sapling_medium", node="pine_sapling_medium_b", trunk=[0], branch=[2], leaf=[1], alpha="twig", k0=440, k1=100, t0=2000, b0=400, conifer=True),
    "bui_a": dict(src="searsia_burchellii", node="searsia_burchellii_medium", trunk=[1], branch=[2], leaf=[0], alpha="all", k0=260, k1=60, t0=1600, b0=300, bush=True, cutbranch=True),
    "bui_b": dict(src="searsia_lucida", node="searsia_lucida_a", trunk=[0], branch=[2], leaf=[1], alpha="all", k0=220, k1=50, t0=1500, b0=200, bush=True, cutbranch=True),
    "bui_d": dict(src="othonna_cerarioides", node="othonna_cerarioides_a", trunk=[0], branch=[], leaf=[1], alpha="all", k0=200, k1=45, t0=1500, b0=0, bush=True),
}


def tris(v, n, uv, f):
    return v[f], n[f], uv[f]


def dens(C, A, lo, hi, N=56):
    s = (hi - lo) / N
    g = np.zeros((N, N, N), np.float32)
    ix = np.clip(((C - lo) / s).astype(int), 0, N - 1)
    np.add.at(g, (ix[:, 0], ix[:, 1], ix[:, 2]), A)
    return g / float(s[1] * s[1]), lo, s


def sky(D, pts, k):
    g, lo, s = D
    p = np.ascontiguousarray((pts - lo) / s, np.float32)
    out = np.zeros(len(p), np.float32)
    g = np.ascontiguousarray(g)
    lib().sky(_p(g), g.shape[0], g.shape[1], g.shape[2], len(p), _p(p), ctypes.c_float(k), _p(out))
    return out


def frame(c, axis, hmax, pts, conifer):
    """Hệ trục của một cụm: up = hướng mọc ra, nrm = phương mỏng nhất."""
    a = axis.copy()
    d = c - np.array([a[0], c[1], a[1]])
    hd = np.linalg.norm(d)
    up = d / max(hd, 1e-6) * hd + np.array([0, 0.55 * hd + 0.06 * hmax, 0]) if not conifer else d + np.array([0, 0.12 * hd + 0.02 * hmax, 0])
    up /= max(np.linalg.norm(up), 1e-9)
    q = pts - pts.mean(0)
    w, e = np.linalg.eigh(q.T @ q)
    n = e[:, 0]
    n = n - up * np.dot(n, up)
    if np.linalg.norm(n) < 0.2:
        n = np.cross(up, [0.3, 1.0, 0.2])
    n /= np.linalg.norm(n)
    if n[1] < 0:
        n = -n
    return np.stack([np.cross(up, n), up, n])      # hàng: phải, lên, pháp tuyến


def build(name):
    t0 = time.time()
    cf = TREES[name]
    g = Gltf(cf["src"])
    parts = {"trunk": [], "branch": [], "leaf": []}
    mats = {}
    for nm, ps in g.nodes():
        if not nm.startswith(cf.get("node", "")):
            continue
        for mi, v, n, uv, f in ps:
            for k in parts:
                for want in cf[k]:
                    if mi == want or (isinstance(want, str) and want in g.mat_info(mi)["name"]):
                        parts[k].append((v, n, uv, f))
                        mats[k] = g.mat_info(mi)

    def merge(ls):
        if not ls:
            return np.zeros((0, 3), np.float32), np.zeros((0, 3), np.float32), np.zeros((0, 2), np.float32), np.zeros((0, 3), np.uint32)
        off = np.cumsum([0] + [len(p[0]) for p in ls])
        return tuple(np.concatenate([p[i] for p in ls]) for i in range(3)) + (np.concatenate([p[3] + o for p, o in zip(ls, off)]),)

    P = {k: merge(parts[k]) for k in parts}
    allv = np.concatenate([P[k][0] for k in P])
    base = P["trunk"][0] if len(P["trunk"][0]) else allv
    y0 = 0.0
    low = base[base[:, 1] < allv[:, 1].min() + 0.06 * (allv[:, 1].max() - allv[:, 1].min())]
    ctr = np.array([low[:, 0].mean(), y0, low[:, 2].mean()], np.float32)
    sc = UNIT / float(allv[:, 1].max() - y0)
    if cf.get("bush"):
        # Bụi: cỡ theo bụi Kenney (rộng ~0,55, cao ~0,32 đơn vị)
        sc = 0.62 / float(max(np.ptp(allv[:, 0]), np.ptp(allv[:, 2])))
    for k in P:
        v, n, uv, f = P[k]
        P[k] = ((v - ctr) * sc, n, uv, f)
    lv, ln, luv, lf = P["leaf"]
    H = float(max(P[k][0][:, 1].max() for k in P if len(P[k][0])))
    axis = np.array([np.median(lv[:, 0]), np.median(lv[:, 2])]) * (0.0 if cf.get("conifer") else 0.6)
    al = os.path.join(g.dir, "alpha_%s.png" % cf["alpha"])
    ltex = tex8(mats["leaf"]["color"], al)
    print(name, "lá %d tam giác, cao %.2f, tỉ lệ %.3f" % (len(lf), H, sc), "%.0fs" % (time.time() - t0))

    # ---- Lá thành cụm ----
    lab = components(len(lv), lf)
    tl = lab[lf[:, 0]]
    tc = lv[lf].mean(1)
    nl = lab.max() + 1
    cnt = np.maximum(np.bincount(tl, minlength=nl), 1)
    lc = np.stack([np.bincount(tl, tc[:, i], nl) / cnt for i in range(3)], 1).astype(np.float32)
    area = np.linalg.norm(np.cross(lv[lf[:, 1]] - lv[lf[:, 0]], lv[lf[:, 2]] - lv[lf[:, 0]]), axis=1) * 0.5
    lo, hi = lv.min(0) - 1e-3, lv.max(0) + 1e-3
    D = dens(tc, area, lo, hi)
    kocc = 0.55
    rng = np.random.default_rng(7)

    # Cành con: tách từng nhánh rời, nhánh lớn thành lưới, nhánh nhỏ vẽ vào tấm lá.
    bv, bn, buv, bf = P["branch"]
    if cf.get("cutbranch"):
        btex = tex8(mats["branch"]["color"], al)
    elif len(bf):
        btex = tex8(mats["branch"]["color"])
    big = np.zeros(len(bf), bool)
    if len(bf):
        blab = components(len(bv), bf)[bf[:, 0]]
        nb = blab.max() + 1
        ba = np.linalg.norm(np.cross(bv[bf[:, 1]] - bv[bf[:, 0]], bv[bf[:, 2]] - bv[bf[:, 0]]), axis=1) * 0.5
        car = np.bincount(blab, ba, nb)
        order = np.argsort(-car)
        take = order[:max(12, min(140, int(nb)))]
        big = np.isin(blab, take)
        bc = bv[bf].mean(1)
    ttex = tex8(mats["trunk"]["color"]) if len(P["trunk"][3]) else None

    # Lá quá dày (phượng tím): khi vẽ tấm chỉ giữ một phần các chùm cho tấm còn khe hở, không thành miếng đặc.
    keep = np.ones(nl, bool)
    if cf.get("thin"):
        q3 = np.floor(lc / 0.012).astype(np.int64)
        hs = np.sin(q3 @ np.array([12.9898, 78.233, 37.719])) * 43758.5453
        keep = (hs - np.floor(hs)) < cf["thin"]

    def clusters(k):
        w = lc if len(lc) < 60000 else lc[rng.choice(len(lc), 60000, replace=False)]
        cen, _ = kmeans2(w, w[rng.choice(len(w), min(k, len(w)), replace=False)], iter=18, minit="matrix", seed=3)
        cen = cen[np.isfinite(cen).all(1)]
        tree = cKDTree(cen)
        own = tree.query(lc)[1]
        return cen, own, tree

    def gather(k, nrep, res):
        cen, own, tree = clusters(k)
        town = own[tl]
        order = np.argsort(town, kind="stable")
        st = np.searchsorted(town[order], np.arange(len(cen) + 1))
        twig = np.zeros(0, int)
        if len(bf):
            bo = tree.query(bc)[1]
        F, R = [], []
        for i in range(len(cen)):
            idx = order[st[i]:st[i + 1]]
            if len(idx) < 2:
                F.append(None); R.append(0.0); continue
            p = lv[lf[idx]].reshape(-1, 3)
            fr = frame(cen[i], axis, H, tc[idx], cf.get("conifer"))
            q = (p - cen[i]) @ fr.T
            F.append(fr)
            R.append(float(np.percentile(np.abs(q[:, :2]).max(1), 97)))
        R = np.array(R)
        sizes = st[1:] - st[:-1]
        ok = [i for i in range(len(cen)) if F[i] is not None]
        # Cụm tiêu biểu: dày hơn mức giữa, cỡ gần trung vị; chọn rải đều theo hướng quanh tán.
        med = np.median(R[ok])
        dn = sizes / np.maximum(R, 1e-6) ** 2
        q = sorted(ok, key=lambda i: abs(R[i] / med - 1.05) * 1.2 - 0.9 * min(dn[i] / np.median(dn[ok]), 1.7))
        rep = q[:nrep]
        cells = []
        for i in rep:
            idx = order[st[i]:st[i + 1]]
            r = R[i] * 1.06
            cv = Canvas(res, res, 3)
            m = lambda p: np.concatenate([((p - cen[i]) @ F[i].T)[..., :1] / r * 0.5 + 0.5, 0.5 - ((p - cen[i]) @ F[i].T)[..., 1:2] / r * 0.5, ((p - cen[i]) @ F[i].T)[..., 2:]], -1) * np.array([res, res, 1.0])
            idx = idx[keep[tl[idx]]]
            a, b, c = tris(lv, ln, luv, lf[idx])
            # Lá phía sau trong cụm tối dần cho tấm có chiều sâu.
            dz = ((a - cen[i]) @ F[i].T)[..., 2] / r
            # Kèm mỗi lá một độ sáng riêng, để nhìn xa (mip) tấm vẫn ra từng cụm sáng tối chứ không thành mảng phẳng.
            one = np.sin(tl[idx] * 12.9898) * 43758.5453
            one = 0.80 + 0.36 * (one - np.floor(one))
            cv.draw(m(a), b @ F[i].T, c, ltex, k=np.clip(0.84 + 0.66 * dz, 0.26, 1.18) * one[:, None], cut=0.4)
            if len(bf):
                bi = np.where((bo == i) & ~big)[0]
                a, b, c = tris(bv, bn, buv, bf[bi])
                cv.draw(m(a), b @ F[i].T, c, btex, k=np.full((len(bi), 3), 0.8), cut=0.4)
            cells.append(cv.result())
        return cen, F, R, rep, ok, cells

    L0 = gather(cf["k0"], 8, 512)
    L1 = gather(cf["k1"], 4, 512)
    AW, AH = 2048, 1536
    col, msk, nor = np.zeros((AH, AW, 3), np.float32), np.zeros((AH, AW, 1), np.float32), np.zeros((AH, AW, 3), np.float32)
    nor[..., 2] = 1
    for i, (c, m, n) in enumerate(L0[5] + L1[5]):
        x, y = (i % 4) * 512, (i // 4) * 512
        # Viền ngoài ô để trống 2 điểm cho mip không lem sang ô bên.
        m[:2] = m[-2:] = 0; m[:, :2] = m[:, -2:] = 0
        col[y:y + 512, x:x + 512], msk[y:y + 512, x:x + 512], nor[y:y + 512, x:x + 512] = c, m, n
    lm = float((col * msk).sum() / 3 / msk.sum())
    col = fill_holes(col, msk)
    nor = fill_holes(nor, msk)
    nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-6)
    d = os.path.join(OUT, "trees")
    save_img(np.concatenate([lin_to_srgb(col), np.clip(msk * 1.15, 0, 1)], 2), os.path.join(d, name + "_leaf.webp"), 92)
    save_img(nor * 0.5 + 0.5, os.path.join(d, name + "_leaf_n.jpg"), 90)
    print("  tấm lá xong, độ phủ %.2f, màu TB %.3f" % (msk.mean(), lm), "%.0fs" % (time.time() - t0))
    if os.environ.get("CHI_LA"):          # chỉ nướng lại tấm lá, giữ lưới và ảnh xa
        return

    crown = np.array([axis[0], np.median(tc[:, 1]), axis[1]])
    rh = float(np.percentile(np.linalg.norm(lv[:, [0, 2]] - axis, axis=1), 99))

    def cards(L, first, planes, seg, grow):
        cen, F, R, rep, ok, _ = L
        V, N, U, C, T, I = [], [], [], [], [], []
        nv = 0
        for i in ok:
            j = int(rng.integers(len(rep)))
            fr = F[i]
            r = float(np.clip(R[i], 0.6 * np.median(R[ok]), 1.5 * np.median(R[ok]))) * grow
            x0, y0c = (first + j) % 4, (first + j) // 4
            flip = rng.random() < 0.5
            a0 = rng.uniform(-0.3, 0.3)
            hue = rng.random()
            for pl in range(planes):
                a = a0 + pl * np.pi / planes
                rt = fr[0] * np.cos(a) + fr[2] * np.sin(a)
                nn = np.cross(rt, fr[1])
                rows = []
                for s in range(seg + 1):
                    t = s / seg
                    bend = -0.22 * r * (2 * t - 1) ** 2      # đầu và gốc tấm hơi rủ: nhìn nghiêng không thành tấm bìa phẳng
                    mid = cen[i] + fr[1] * (2 * t - 1) * r + nn * bend * (0.6 if nn[1] >= 0 else -0.6)
                    rows.append((mid - rt * r, mid + rt * r, t))
                for (p, q, t) in rows:
                    for (w, u) in ((p, 0.0), (q, 1.0)):
                        uu = (1 - u) if flip else u
                        V.append(w)
                        U.append(((x0 + 0.004 + uu * 0.992) / 4.0, (y0c + 0.004 + (1 - t) * 0.992) / 3.0))
                        o = w - crown
                        o = o / max(np.linalg.norm(o), 1e-6)
                        nm = o * 0.75 + np.array([0, 0.35, 0]) + nn * (0.35 if np.dot(nn, o) >= 0 else -0.35)
                        N.append(nm / np.linalg.norm(nm))
                        T.append(np.append(rt * (-1 if flip else 1), 1.0))
                        C.append((1.0, min(np.linalg.norm(w[[0, 2]] - axis) / max(rh, 1e-6), 1.0), 0.0, hue))
                for s in range(seg):
                    b = nv + s * 2
                    I += [(b, b + 1, b + 3), (b, b + 3, b + 2)]
                nv += (seg + 1) * 2
        V, N, U, C, T = (np.array(x, np.float32) for x in (V, N, U, C, T))
        C[:, 0] = sky(D, V, kocc)
        return dict(name="leaf", v=V, n=N, uv=U, c=C, t=T, f=np.array(I, np.uint32))

    def wood(nt, nb, far):
        out = []
        for key, tg, flag in (("trunk", nt, 0.0), ("branch", nb, 1.0)):
            v, n, uv, f = P[key]
            if key == "branch":
                f = f[big]
            if tg <= 0 or len(f) == 0 or (key == "branch" and cf.get("cutbranch")):
                continue
            v, n, uv, f = compact(v, n, uv, f)
            if key == "trunk" and not far:
                v, f, n, uv = weld(v, f, n, uv)
                if len(f) > tg:
                    v, n, uv, f = simplify(v, f, uv, n, tg, 0.15, 0.05, 1.0, True)
            else:
                # Cành và bản vừa: gộp theo vị trí (bỏ đường nối UV) để giảm được thật nhiều, rồi lấy UV của đỉnh gốc gần nhất.
                pv, pf = weld(v, f)
                z = np.zeros((len(pv), 3), np.float32)
                pv, _, _, pf = simplify(pv, pf, z[:, :2], z, tg, 0.0, 0.0, 1.0, False)
                fn = np.cross(pv[pf[:, 1]] - pv[pf[:, 0]], pv[pf[:, 2]] - pv[pf[:, 0]])
                pn = np.zeros_like(pv)
                for i in range(3):
                    np.add.at(pn, pf[:, i], fn)
                near = cKDTree(v).query(pv)[1]
                pn = np.where(np.linalg.norm(pn, axis=1, keepdims=True) > 1e-12, pn / np.maximum(np.linalg.norm(pn, axis=1, keepdims=True), 1e-12), n[near])
                v, n, uv, f = pv, pn.astype(np.float32), uv[near], pf
            col = np.zeros((len(v), 4), np.float32)
            col[:, 0] = sky(D, v + n * 0.02, kocc)
            col[:, 1] = np.minimum(np.linalg.norm(v[:, [0, 2]] - axis, axis=1) / rh, 1.0) * (1.0 if flag else np.minimum(v[:, 1] / H, 1) * 0.6)
            col[:, 2] = flag
            out.append((v, n, uv, col, f))
        if not out:
            return None
        off = np.cumsum([0] + [len(o[0]) for o in out])
        v, n, uv, c = (np.concatenate([o[i] for o in out]) for i in range(4))
        f = np.concatenate([o[4] + k for o, k in zip(out, off)])
        # Tiếp tuyến theo UV cho ảnh pháp tuyến vỏ cây
        e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]
        d1, d2 = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
        r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
        r = np.where(np.abs(r) < 1e-12, 0, 1 / np.where(np.abs(r) < 1e-12, 1, r))
        tt = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * r[:, None]
        tt /= np.maximum(np.linalg.norm(tt, axis=1, keepdims=True), 1e-9)
        T = np.zeros_like(v)
        for i in range(3):
            np.add.at(T, f[:, i], tt)
        T -= n * (T * n).sum(1, keepdims=True)
        ln_ = np.linalg.norm(T, axis=1, keepdims=True)
        T = np.where(ln_ > 1e-6, T / np.maximum(ln_, 1e-9), np.array([1.0, 0, 0]))
        return dict(name="wood", v=v, n=n, uv=uv, c=c, t=np.concatenate([T, np.ones((len(v), 1))], 1), f=f)

    s0 = [cards(L0, 0, 2, 2, 1.12)]
    s1 = [cards(L1, 8, 2, 1, 1.10)]
    w0, w1 = wood(cf["t0"], cf["b0"], False), wood(cf["t0"] // 6, cf["b0"] // 7, True)
    if w0:
        s0.insert(0, w0); s1.insert(0, w1)
    os.makedirs(BIN, exist_ok=True)
    write_mesh(os.path.join(BIN, name + "_0.bin"), s0)
    write_mesh(os.path.join(BIN, name + "_1.bin"), s1)
    print("  lưới:", [(s["name"], len(s["f"])) for s in s0], [(s["name"], len(s["f"])) for s in s1], "%.0fs" % (time.time() - t0))

    # ---- Vỏ cây ----
    for key, size in (("trunk", 1024), ("branch", 512)):
        if key in mats and not (key == "branch" and cf.get("cutbranch")):
            c = load_img(mats[key]["color"], size=size)
            save_img(c, os.path.join(d, "%s_%s.jpg" % (name, key)), 88)
            if key == "trunk":
                save_img(load_img(mats[key]["normal"], size=size), os.path.join(d, name + "_trunk_n.jpg"), 88)

    # ---- Ảnh thế xa ----
    Rh = float(np.percentile(np.linalg.norm(allv_n(P)[:, [0, 2]], axis=1), 99.9)) * 1.01
    col, msk, nor = np.zeros((CELL * 3, CELL * AZ, 3), np.float32), np.zeros((CELL * 3, CELL * AZ, 1), np.float32), np.zeros((CELL * 3, CELL * AZ, 3), np.float32)
    occ = lambda pts: 0.30 + 0.70 * sky(D, pts.reshape(-1, 3).astype(np.float32), kocc).reshape(pts.shape[0], -1)
    la, lb, lcu = tris(lv, ln, luv, lf)
    lk = np.repeat(occ(tc[:, None]), 3, 1)
    draws = [(la, lb, lcu, ltex, lk)]
    for key, tx in (("trunk", ttex), ("branch", btex if len(bf) else None)):
        if tx is not None and len(P[key][3]):
            a, b, c = tris(*P[key])
            draws.append((a, b, c, tx, np.repeat(occ(a.mean(1)[:, None]), 3, 1)))
    ctrp = np.array([0, H * 0.5, 0], np.float32)
    for e, el in enumerate(ELEV):
        er = np.radians(el)
        hh = H * 0.5 * np.cos(er) + Rh * np.sin(er)
        for a in range(AZ):
            ar = 2 * np.pi * a / AZ
            fw = np.array([np.sin(ar) * np.cos(er), np.sin(er), np.cos(ar) * np.cos(er)])        # từ cây tới mắt
            rt = np.array([np.cos(ar), 0, -np.sin(ar)])
            up = np.cross(fw, rt)
            M = np.stack([rt, up, fw]).astype(np.float32)
            cv = Canvas(CELL, CELL, 3)
            for (pa, nb_, uvs, tx, kk) in draws:
                q = (pa - ctrp) @ M.T
                q = np.stack([(q[..., 0] / Rh * 0.5 + 0.5) * CELL, (0.5 - q[..., 1] / hh * 0.5) * CELL, q[..., 2]], -1)
                cv.draw(q, nb_ @ M.T, uvs, tx, k=kk, cut=0.4)
            c, m, n = cv.result()
            n = n @ M                                                                              # về không gian cây
            m[:1] = m[-1:] = 0; m[:, :1] = m[:, -1:] = 0
            y, x = e * CELL, a * CELL
            col[y:y + CELL, x:x + CELL], msk[y:y + CELL, x:x + CELL], nor[y:y + CELL, x:x + CELL] = c, m, n
    # Pháp tuyến ngả về khối tán cho mềm, như tấm lá ở gần.
    col, nor = fill_holes(col, msk), fill_holes(nor, msk)
    nor /= np.maximum(np.linalg.norm(nor, axis=2, keepdims=True), 1e-6)
    save_img(np.concatenate([lin_to_srgb(col), np.clip(msk * 1.1, 0, 1)], 2), os.path.join(d, name + "_far.webp"), 92)
    save_img(nor * 0.5 + 0.5, os.path.join(d, name + "_far_n.jpg"), 90)
    json.dump({"h": round(H, 4), "r": round(Rh, 4), "crown_y": round(float(crown[1]), 4), "crown_r": round(rh, 4)}, open(os.path.join(BIN, name + ".json"), "w"))
    print("  ảnh xa xong  H=%.3f R=%.3f" % (H, Rh), "%.0fs" % (time.time() - t0))


def allv_n(P):
    return np.concatenate([P[k][0] for k in P])


if __name__ == "__main__":
    for n in sys.argv[1:] or TREES:
        build(n)
    # Một cụm lá dày cắt riêng cho các thẻ lá lẻ (giàn nho, scripts/tree_mesh.gd)
    d = os.path.join(OUT, "trees")
    if os.path.exists(os.path.join(d, "la_tron_leaf.webp")):
        a = np.asarray(Image.open(os.path.join(d, "la_tron_leaf.webp")).convert("RGBA"), np.float32) / 255.0
        save_img(a[0:512, 1536:2048], os.path.join(d, "cum_la.webp"), 92)
