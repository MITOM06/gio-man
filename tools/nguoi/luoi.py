"""Phép toán lưới tam giác dùng chung: chia nhỏ, cắt theo hàm, làm mượt, rút gọn, trải UV, bake."""
import ctypes
import numpy as np
from numba import njit
from scipy import sparse
from scipy.spatial import cKDTree
import meshoptimizer as mo
from meshoptimizer import simplifier as _mos

# Gói Python không khai báo kiểu tham số, trên arm64 gọi thẳng sẽ lệch ngăn xếp: tự khai báo.
_P, _F, _Z = ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_float), ctypes.c_size_t
_mos.lib.meshopt_simplifyWithAttributes.argtypes = [_P, _P, _Z, _F, _Z, _Z, _F, _Z, _F, _Z, ctypes.POINTER(ctypes.c_ubyte), _Z, ctypes.c_float, ctypes.c_uint, _F]
_mos.lib.meshopt_simplifyWithAttributes.restype = _Z


class Luoi:
    """Lưới: v (n,3), f (m,3), a = dict thuộc tính theo đỉnh (n,...) tự nội suy khi cắt / chia."""

    def __init__(s, v, f, **a):
        s.v = np.asarray(v, float); s.f = np.asarray(f, np.int64); s.a = {k: np.asarray(x, float) for k, x in a.items()}

    def copy(s):
        return Luoi(s.v.copy(), s.f.copy(), **{k: x.copy() for k, x in s.a.items()})

    def n(s):
        return normals(s.v, s.f)

    def sub(s, fm):
        """Giữ các mặt fm, bỏ đỉnh thừa."""
        f = s.f[fm]
        u, inv = np.unique(f, return_inverse=True)
        o = Luoi(s.v[u], inv.reshape(-1, 3), **{k: x[u] for k, x in s.a.items()})
        o.goc = u
        return o


def normals(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        n += np.stack([np.bincount(f[:, k], fn[:, c], len(v)) for c in range(3)], 1)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


def edges(f):
    """(cạnh duy nhất (k,2), số mặt mỗi cạnh, chỉ số cạnh của từng mặt (m,3))."""
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    u, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    return u, cnt, inv.reshape(3, -1).T


def border(f):
    u, c, _ = edges(f)
    return u[c == 1]


def loops(f):
    """Các vòng biên có thứ tự (theo chiều mặt)."""
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    key = set(map(tuple, e))
    nx = {a: b for a, b in map(tuple, e) if (b, a) not in key}
    out = []
    while nx:
        a = next(iter(nx)); lp = [a]
        b = nx.pop(a)
        while b != a and b in nx:
            lp.append(b); b = nx.pop(b)
        out.append(np.array(lp))
    return sorted(out, key=len, reverse=True)


def chia(m):
    """Chia mỗi tam giác làm bốn."""
    u, _, fe = edges(m.f)
    n = len(m.v)
    mid = lambda x: np.concatenate([x, (x[u[:, 0]] + x[u[:, 1]]) / 2])
    e0, e1, e2 = fe[:, 0] + n, fe[:, 1] + n, fe[:, 2] + n
    a, b, c = m.f.T
    f = np.concatenate([np.stack(x, 1) for x in ((a, e0, e2), (b, e1, e0), (c, e2, e1), (e0, e1, e2))])
    return Luoi(mid(m.v), f, **{k: mid(x) for k, x in m.a.items()})


def cat(m, s, hut=0.32):
    """Cắt lưới theo hàm s ở đỉnh, giữ phần s > 0. Đỉnh sát đường cắt được hút vào đường cắt cho tam giác khỏi quá mảnh."""
    s = np.asarray(s, float).copy()
    v = m.v.copy(); at = {k: x.copy() for k, x in m.a.items()}
    s[np.abs(s) < 1e-9] = 0.0
    if hut > 0:
        u, _, _ = edges(m.f)
        k = s[u[:, 0]] * s[u[:, 1]] < 0
        a, b = u[k].T
        t = s[a] / (s[a] - s[b])
        src = np.concatenate([a, b]); dst = np.concatenate([b, a]); tt = np.concatenate([t, 1 - t])
        ln = np.concatenate([np.linalg.norm(m.v[a] - m.v[b], axis=1)] * 2) * tt
        ok = tt < hut
        src, dst, tt, ln = src[ok], dst[ok], tt[ok], ln[ok]
        o = np.argsort(ln)
        _, i = np.unique(src[o], return_index=True)
        i = o[i]
        # Hai đầu một cạnh không cùng bị hút.
        q, r, w = src[i], dst[i], tt[i]
        v[q] = m.v[q] + (m.v[r] - m.v[q]) * w[:, None]
        for k_, x in m.a.items():
            at[k_][q] = x[q] + (x[r] - x[q]) * (w[:, None] if x.ndim > 1 else w)
        s[q] = 0.0
    sf = s[m.f]
    neg = (sf < 0).any(1); po = (sf > 0).any(1)
    full = m.f[~neg & po]
    part = m.f[neg & po]
    if len(part) == 0:
        o = Luoi(v, m.f, **at)
        return o.sub(~neg & po)
    al = np.sort(np.concatenate([part[:, [0, 1]], part[:, [1, 2]], part[:, [2, 0]]]), 1)
    u, inv = np.unique(al, axis=0, return_inverse=True)
    inv = inv.reshape(3, -1).T
    cross = s[u[:, 0]] * s[u[:, 1]] < 0
    nid = np.full(len(u), -1); nid[cross] = np.arange(cross.sum()) + len(v)
    a, b = u[cross].T
    t = s[a] / (s[a] - s[b])
    ip = lambda x: np.concatenate([x, x[a] + (x[b] - x[a]) * (t[:, None] if x.ndim > 1 else t)])
    out = []
    for q in range(len(part)):
        poly = []
        for i in range(3):
            if s[part[q, i]] >= 0:
                poly.append(part[q, i])
            if nid[inv[q, i]] >= 0:
                poly.append(nid[inv[q, i]])
        for i in range(1, len(poly) - 1):
            out.append((poly[0], poly[i], poly[i + 1]))
    o = Luoi(ip(v), np.concatenate([full, np.array(out).reshape(-1, 3)]), **{k_: ip(x) for k_, x in at.items()})
    return o.sub(np.ones(len(o.f), bool))


def ke(f, n):
    """Ma trận kề (chuẩn hoá theo hàng)."""
    u, _, _ = edges(f)
    A = sparse.coo_matrix((np.ones(2 * len(u)), (np.concatenate([u[:, 0], u[:, 1]]), np.concatenate([u[:, 1], u[:, 0]]))), (n, n)).tocsr()
    d = np.asarray(A.sum(1)).ravel()
    return sparse.diags(1 / np.maximum(d, 1)) @ A


def muot(x, f, n_it, lam=0.5, mask=None, taubin=False):
    A = ke(f, len(x))
    x = x.copy()
    m = 1.0 if mask is None else (mask[:, None] if x.ndim > 1 else mask)
    for i in range(n_it):
        x = x + (A @ x - x) * lam * m
        if taubin:
            x = x - (A @ x - x) * (lam * 1.04) * m
    return x


def gop(ms):
    """Gộp nhiều lưới (thuộc tính chung)."""
    ms = [m for m in ms if m is not None and len(m.f)]
    ks = set.intersection(*[set(m.a) for m in ms])
    o, f = 0, []
    for m in ms:
        f.append(m.f + o); o += len(m.v)
    return Luoi(np.concatenate([m.v for m in ms]), np.concatenate(f), **{k: np.concatenate([m.a[k] for m in ms]) for k in ks})


def rut(v, f, n_tri, attrs=None, w=None, lock=None, err=0.05, opt=0):
    """Rút gọn bằng meshoptimizer: trả danh sách mặt mới (vẫn chỉ vào các đỉnh cũ) và sai số (m)."""
    v32 = np.ascontiguousarray(v, np.float32); i32 = np.ascontiguousarray(f.reshape(-1), np.uint32)
    dst = np.zeros(len(i32), np.uint32); re = np.zeros(1, np.float32)
    if attrs is None:
        attrs = normals(np.asarray(v, float), f); w = [0.4] * 3
    A = np.ascontiguousarray(attrs, np.float32)
    k = mo.simplify_with_attributes(dst, i32, v32, A, np.asarray(w, np.float32), vertex_lock=None if lock is None else np.ascontiguousarray(lock, np.uint8),
                                    target_index_count=int(n_tri) * 3, target_error=ctypes.c_float(err), options=opt, result_error=re)
    return dst[:k].reshape(-1, 3).astype(np.int64), float(re[0]) * float((v32.max(0) - v32.min(0)).max())


def kc_bien(v, f, tran=0.12):
    """Khoảng cách trên mặt lưới từ mỗi đỉnh tới mép gần nhất."""
    b = np.unique(border(f))
    if len(b) == 0:
        return np.full(len(v), tran)
    u, _, _ = edges(f)
    w = np.linalg.norm(v[u[:, 0]] - v[u[:, 1]], axis=1)
    A = sparse.coo_matrix((np.concatenate([w, w]), (np.concatenate([u[:, 0], u[:, 1]]), np.concatenate([u[:, 1], u[:, 0]]))), (len(v),) * 2).tocsr()
    d = sparse.csgraph.dijkstra(A, indices=b, min_only=True, limit=tran)
    return np.minimum(d, tran)


# ---------- Trường khoảng cách ----------
class SDF:
    """Khoảng cách có dấu tới mặt (v, f), lưới ô h; ngoài dải band thì kẹp."""

    def __init__(s, v, f, h=0.008, band=0.07, pad=0.10):
        m = Luoi(v, f)
        while np.linalg.norm(m.v[m.f[:, 0]] - m.v[m.f[:, 1]], axis=1).max() > h * 1.6 and len(m.f) < 600000:
            m = chia(m)
        n = m.n()
        s.h = h; s.o = v.min(0) - pad
        s.d = np.ceil((v.max(0) + pad - s.o) / h).astype(int) + 1
        t = cKDTree(m.v)
        g = np.stack(np.meshgrid(*[np.arange(k) for k in s.d], indexing="ij"), -1).reshape(-1, 3) * h + s.o
        dist, i = t.query(g, distance_upper_bound=band, workers=-1)
        ok = np.isfinite(dist)
        out = np.full(len(g), band)
        d = g[ok] - m.v[i[ok]]
        sg = (d * n[i[ok]]).sum(1)
        out[ok] = np.where(np.abs(sg) > 0.35 * dist[ok], np.sign(sg) * np.minimum(dist[ok], np.maximum(np.abs(sg), dist[ok] * 0.75)), sg)
        s.g = out.reshape(s.d)
        # Trong lòng khối (ngoài dải): điền âm bằng tô loang từ ngoài.
        from scipy import ndimage
        lab, k = ndimage.label(s.g > 0)
        big = lab[0, 0, 0]
        s.g[(lab != big) & (s.g >= band * 0.999)] = -band

    def __call__(s, p):
        return _tri(s.g, s.o, s.h, np.asarray(p, float))[0]

    def grad(s, p):
        return _tri(s.g, s.o, s.h, np.asarray(p, float))


@njit(cache=True)
def _sam(g, o, h, x, y, z):
    fx, fy, fz = (x - o[0]) / h, (y - o[1]) / h, (z - o[2]) / h
    i, j, k = int(np.floor(fx)), int(np.floor(fy)), int(np.floor(fz))
    if i < 0 or j < 0 or k < 0 or i >= g.shape[0] - 1 or j >= g.shape[1] - 1 or k >= g.shape[2] - 1:
        return 1.0, 0.0, 0.0, 0.0
    a, b, c = fx - i, fy - j, fz - k
    v000, v100, v010, v110 = g[i, j, k], g[i + 1, j, k], g[i, j + 1, k], g[i + 1, j + 1, k]
    v001, v101, v011, v111 = g[i, j, k + 1], g[i + 1, j, k + 1], g[i, j + 1, k + 1], g[i + 1, j + 1, k + 1]
    x00, x10, x01, x11 = v000 + a * (v100 - v000), v010 + a * (v110 - v010), v001 + a * (v101 - v001), v011 + a * (v111 - v011)
    y0, y1 = x00 + b * (x10 - x00), x01 + b * (x11 - x01)
    d = y0 + c * (y1 - y0)
    gx = ((v100 - v000) * (1 - b) + (v110 - v010) * b) * (1 - c) + ((v101 - v001) * (1 - b) + (v111 - v011) * b) * c
    gy = (x10 - x00) * (1 - c) + (x11 - x01) * c
    gz = y1 - y0
    l = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-12
    return d, gx / l, gy / l, gz / l


@njit(cache=True)
def _tri(g, o, h, p):
    d = np.empty(len(p)); n = np.empty((len(p), 3))
    for q in range(len(p)):
        d[q], n[q, 0], n[q, 1], n[q, 2] = _sam(g, o, h, p[q, 0], p[q, 1], p[q, 2])
    return d, n


# ---------- Mô phỏng vải ----------
@njit(cache=True)
def _sim(x, v, w, E, L, ks, B, LB, kb, g, o, h, off, pin, kp, tgt, steps, its, dt, damp, grav, fric, sc, nb_off, nb):
    n = len(x)
    p = x.copy()
    cell = sc * 1.05
    for st in range(steps):
        for i in range(n):
            if w[i] == 0:
                p[i] = x[i]
                continue
            for c in range(3):
                v[i, c] *= damp
            for c in range(3):
                v[i, c] += grav[i, c] * dt
            for c in range(3):
                p[i, c] = x[i, c] + v[i, c] * dt
        # Tự va chạm (đỉnh với đỉnh, bỏ hàng xóm gần).
        if sc > 0 and st % 2 == 0:
            H = 1 << 17
            head = np.full(H, -1, np.int64); nxt = np.full(n, -1, np.int64)
            for i in range(n):
                a, b, c_ = int(np.floor(p[i, 0] / cell)), int(np.floor(p[i, 1] / cell)), int(np.floor(p[i, 2] / cell))
                k = ((a * 73856093) ^ (b * 19349663) ^ (c_ * 83492791)) & (H - 1)
                nxt[i] = head[k]; head[k] = i
            for i in range(n):
                a, b, c_ = int(np.floor(p[i, 0] / cell)), int(np.floor(p[i, 1] / cell)), int(np.floor(p[i, 2] / cell))
                for da in range(-1, 2):
                    for db in range(-1, 2):
                        for dc in range(-1, 2):
                            k = (((a + da) * 73856093) ^ ((b + db) * 19349663) ^ ((c_ + dc) * 83492791)) & (H - 1)
                            j = head[k]
                            while j >= 0:
                                if j > i:
                                    dx, dy, dz = p[i, 0] - p[j, 0], p[i, 1] - p[j, 1], p[i, 2] - p[j, 2]
                                    d2 = dx * dx + dy * dy + dz * dz
                                    if 1e-14 < d2 < sc * sc:
                                        near = False
                                        for q in range(nb_off[i], nb_off[i + 1]):
                                            if nb[q] == j:
                                                near = True
                                                break
                                        if not near:
                                            d = np.sqrt(d2); ww = w[i] + w[j]
                                            if ww > 0:
                                                s = 0.5 * (sc - d) / d / ww
                                                p[i, 0] += dx * s * w[i]; p[i, 1] += dy * s * w[i]; p[i, 2] += dz * s * w[i]
                                                p[j, 0] -= dx * s * w[j]; p[j, 1] -= dy * s * w[j]; p[j, 2] -= dz * s * w[j]
                                j = nxt[j]
        for it in range(its):
            for q in range(len(B)):
                i, j = B[q, 0], B[q, 1]
                dx, dy, dz = p[i, 0] - p[j, 0], p[i, 1] - p[j, 1], p[i, 2] - p[j, 2]
                d = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-12; ww = w[i] + w[j]
                if ww == 0:
                    continue
                s = (d - LB[q]) / d / ww * kb[q]
                p[i, 0] -= dx * s * w[i]; p[i, 1] -= dy * s * w[i]; p[i, 2] -= dz * s * w[i]
                p[j, 0] += dx * s * w[j]; p[j, 1] += dy * s * w[j]; p[j, 2] += dz * s * w[j]
            for q in range(len(E)):
                i, j = E[q, 0], E[q, 1]
                dx, dy, dz = p[i, 0] - p[j, 0], p[i, 1] - p[j, 1], p[i, 2] - p[j, 2]
                d = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-12; ww = w[i] + w[j]
                if ww == 0:
                    continue
                k = ks if d > L[q] else ks * 0.35        # vải chịu kéo, nén thì gấp nếp
                s = (d - L[q]) / d / ww * k
                p[i, 0] -= dx * s * w[i]; p[i, 1] -= dy * s * w[i]; p[i, 2] -= dz * s * w[i]
                p[j, 0] += dx * s * w[j]; p[j, 1] += dy * s * w[j]; p[j, 2] += dz * s * w[j]
            for q in range(len(pin)):
                i = pin[q]
                for c in range(3):
                    p[i, c] += (tgt[q, c] - p[i, c]) * kp[q]
        for i in range(n):
            if w[i] == 0:
                continue
            d, a, b, c_ = _sam(g, o, h, p[i, 0], p[i, 1], p[i, 2])
            if d < off[i]:
                s = off[i] - d
                p[i, 0] += a * s; p[i, 1] += b * s; p[i, 2] += c_ * s
                # Ma sát: bớt trượt dọc mặt.
                mx, my, mz = p[i, 0] - x[i, 0], p[i, 1] - x[i, 1], p[i, 2] - x[i, 2]
                nn = mx * a + my * b + mz * c_
                p[i, 0] -= (mx - nn * a) * fric; p[i, 1] -= (my - nn * b) * fric; p[i, 2] -= (mz - nn * c_) * fric
        for i in range(n):
            for c in range(3):
                v[i, c] = (p[i, c] - x[i, c]) / dt
                x[i, c] = p[i, c]
    return x


def bend_pairs(f):
    u, c, fe = edges(f)
    order = np.argsort(fe.reshape(-1), kind="stable")
    ee = fe.reshape(-1)[order]; fi = np.repeat(np.arange(len(f)), 3)[order]; lo = np.tile(np.arange(3), len(f))[order]
    same = ee[1:] == ee[:-1]
    i = np.nonzero(same)[0]
    opp = lambda t, k: f[t, (k + 2) % 3]
    return np.stack([opp(fi[i], lo[i]), opp(fi[i + 1], lo[i + 1])], 1)


def tha(m, sdf, off=0.004, L=None, gian=1.0, steps=360, its=5, uon=0.12, keo=0.9, pin=None, tgt=None, kp=1.0, damp=0.985, grav=9.8, fric=0.25, tu=0.0, dt=1 / 90, xao=0.0015, seed=1, nghi=None):
    """Thả vải lên thân. nghi: vị trí "rập" (để tính độ dài nghỉ), mặc định là vị trí hiện tại. gian: dài hơn rập bấy nhiêu lần."""
    f = m.f
    E, _, _ = edges(f)
    r = m.v if nghi is None else nghi
    rng = np.random.default_rng(seed)
    perm = rng.permutation(len(E)); E = E[perm]
    LE = np.linalg.norm(r[E[:, 0]] - r[E[:, 1]], axis=1) * (gian if np.isscalar(gian) else (gian[E[:, 0]] + gian[E[:, 1]]) / 2)
    B = bend_pairs(f); B = B[rng.permutation(len(B))]
    LB = np.linalg.norm(r[B[:, 0]] - r[B[:, 1]], axis=1) * (gian if np.isscalar(gian) else (gian[B[:, 0]] + gian[B[:, 1]]) / 2)
    kb = np.full(len(B), uon) if np.isscalar(uon) else (uon[B[:, 0]] + uon[B[:, 1]]) / 2
    n = len(m.v)
    x = m.v + rng.normal(0, xao, m.v.shape)
    pin = np.zeros(0, np.int64) if pin is None else np.asarray(pin, np.int64)
    tgt = (m.v[pin] if tgt is None else np.asarray(tgt, float)).reshape(-1, 3)
    kp = np.full(len(pin), kp, float) if np.isscalar(kp) else np.asarray(kp, float)
    # Hàng xóm hai vòng (không tự va chạm).
    u, _, _ = edges(f)
    A = sparse.coo_matrix((np.ones(2 * len(u)), (np.concatenate([u[:, 0], u[:, 1]]), np.concatenate([u[:, 1], u[:, 0]]))), (n, n)).tocsr()
    A2 = (A @ A + A).tocsr()
    if tu > 0:          # chỗ lưới gốc dày hơn tầm tự va chạm (núm vú, rốn): lúc may đã gần nhau thì không đẩy nhau
        q = cKDTree(r).query_pairs(tu * 1.8, output_type="ndarray")
        A2 = (A2 + sparse.coo_matrix((np.ones(2 * len(q)), (np.concatenate([q[:, 0], q[:, 1]]), np.concatenate([q[:, 1], q[:, 0]]))), (n, n)).tocsr()).tocsr()
    gv = np.tile([0.0, -grav, 0.0], (n, 1)) if np.isscalar(grav) else np.asarray(grav, float)
    offs = np.full(n, off, float) if np.isscalar(off) else np.asarray(off, float)
    return _sim(x, np.zeros_like(x), np.ones(n), E.astype(np.int64), LE, keo, B.astype(np.int64), LB, kb, sdf.g, sdf.o, sdf.h, offs, pin, kp, tgt,
                steps, its, dt, damp, gv, fric, tu, A2.indptr.astype(np.int64), A2.indices.astype(np.int64))
