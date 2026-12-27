"""Khối dựng bằng trường khoảng cách (SDF) -> lưới tam giác, dùng cho san hô, đá, vòm, hang (ROADMAP AM3). Chỉ cần numpy + scipy."""
import importlib.util, os, sys
import numpy as np
from scipy import ndimage

_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nature", "common.py")
_s = importlib.util.spec_from_file_location("nature_common", _p)
nc = importlib.util.module_from_spec(_s)
_s.loader.exec_module(nc)

OUT = os.path.join(nc.ROOT, "assets", "sea")
BIN = os.path.join(nc.ROOT, "build", "sea")
RAW = nc.RAW


class Noise:
    """Nhiễu ba chiều trơn, lặp vô hạn theo ô 32."""

    def __init__(self, seed):
        self.g = np.random.default_rng(seed).uniform(-1, 1, (32, 32, 32)).astype(np.float32)

    def __call__(self, p, f=1.0, octs=1, gain=0.5):
        p = np.asarray(p, np.float32)
        out = np.zeros(p.shape[:-1], np.float32)
        amp = 1.0
        for o in range(octs):
            q = p * f + o * 11.37
            i = np.floor(q).astype(np.int32)
            t = q - i
            t = t * t * (3 - 2 * t)
            i &= 31
            j = (i + 1) & 31
            g = self.g
            x0, y0, z0 = i[..., 0], i[..., 1], i[..., 2]
            x1, y1, z1 = j[..., 0], j[..., 1], j[..., 2]
            tx, ty, tz = t[..., 0], t[..., 1], t[..., 2]
            a = (g[x0, y0, z0] * (1 - tx) + g[x1, y0, z0] * tx) * (1 - ty) + (g[x0, y1, z0] * (1 - tx) + g[x1, y1, z0] * tx) * ty
            b = (g[x0, y0, z1] * (1 - tx) + g[x1, y0, z1] * tx) * (1 - ty) + (g[x0, y1, z1] * (1 - tx) + g[x1, y1, z1] * tx) * ty
            out += (a * (1 - tz) + b * tz) * amp
            amp *= gain
            f *= 2.03
        return out


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


class Field:
    """Lưới SDF đều; phép gộp chỉ tính trong hộp quanh khối cho nhanh."""

    def __init__(self, lo, hi, step):
        self.lo = np.array(lo, np.float32)
        self.step = step
        self.n = np.ceil((np.array(hi) - self.lo) / step).astype(int) + 1
        self.d = np.full(self.n, 1e3, np.float32)

    def pts(self, sl=None):
        sl = sl or tuple(slice(0, n) for n in self.n)
        ax = [self.lo[i] + self.step * np.arange(sl[i].start, sl[i].stop, dtype=np.float32) for i in range(3)]
        return np.stack(np.meshgrid(*ax, indexing="ij"), -1)

    def box(self, lo, hi):
        a = np.clip(np.floor((np.minimum(lo, hi) - self.lo) / self.step).astype(int), 0, self.n)
        b = np.clip(np.ceil((np.maximum(lo, hi) - self.lo) / self.step).astype(int) + 1, 0, self.n)
        return tuple(slice(int(a[i]), int(b[i])) for i in range(3))

    def add(self, fn, lo, hi, k=0.0, pad=0.0):
        """Gộp khối fn(p) trong hộp lo..hi; k = độ bo chỗ nối."""
        sl = self.box(np.array(lo) - pad - k * 2, np.array(hi) + pad + k * 2)
        if any(s.stop <= s.start for s in sl):
            return
        v = fn(self.pts(sl)).astype(np.float32)
        self.d[sl] = smin(self.d[sl], v, k) if k > 0 else np.minimum(self.d[sl], v)

    def cut(self, fn, lo, hi, k=0.0):
        sl = self.box(np.array(lo) - k * 2, np.array(hi) + k * 2)
        if any(s.stop <= s.start for s in sl):
            return
        v = -fn(self.pts(sl)).astype(np.float32)
        self.d[sl] = -smin(-self.d[sl], -v, k) if k > 0 else np.maximum(self.d[sl], v)

    def capsule(self, a, b, r0, r1, k=0.01, flat=None):
        """Khúc nhánh a -> b; flat = (trục ép, hệ số) để thành bản dẹt."""
        a, b = np.array(a, np.float32), np.array(b, np.float32)
        ab = b - a
        l2 = max(float(ab @ ab), 1e-9)

        def f(p):
            t = np.clip(((p - a) @ ab) / l2, 0, 1)
            q = p - a - t[..., None] * ab
            r = r0 + (r1 - r0) * t
            if flat is not None:
                ax, m = flat
                q = q + (q @ ax)[..., None] * ax * (m - 1.0)
                return (np.linalg.norm(q, axis=-1) - r) * (0.6 if m > 1.6 else 0.85)
            return np.linalg.norm(q, axis=-1) - r
        R = max(r0, r1) + self.step * 3
        self.add(f, np.minimum(a, b) - R, np.maximum(a, b) + R, k)

    def ball(self, c, r, k=0.01, sq=(1, 1, 1)):
        c = np.array(c, np.float32)
        s = np.array(sq, np.float32)
        self.add(lambda p: (np.linalg.norm((p - c) / s, axis=-1) - r) * s.min(), c - r * s - self.step * 3, c + r * s + self.step * 3, k)

    def sample(self, p):
        q = (p - self.lo) / self.step
        return ndimage.map_coordinates(self.d, q.T, order=1, mode="nearest")

    def grad(self, p, e=None):
        e = e or self.step
        g = np.stack([self.sample(p + np.eye(3)[i] * e) - self.sample(p - np.eye(3)[i] * e) for i in range(3)], -1)
        return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

    def mesh(self):
        """Surface nets: (đỉnh, mặt), mặt ngược chiều kim đồng hồ nhìn từ ngoài (như glTF)."""
        d = self.d
        s = d < 0
        cells = np.zeros(tuple(np.array(d.shape) - 1), np.int8)
        cor = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
        nx, ny, nz = cells.shape
        for i, j, k in cor:
            cells += s[i:nx + i, j:ny + j, k:nz + k]
        act = (cells > 0) & (cells < 8)
        idx = np.full(act.shape, -1, np.int64)
        c = np.argwhere(act)
        idx[act] = np.arange(len(c))
        acc = np.zeros((len(c), 3))
        cnt = np.zeros(len(c))
        for a in cor:
            for ax in range(3):
                if a[ax] == 1:
                    continue
                b = list(a)
                b[ax] = 1
                da = d[c[:, 0] + a[0], c[:, 1] + a[1], c[:, 2] + a[2]]
                db = d[c[:, 0] + b[0], c[:, 1] + b[1], c[:, 2] + b[2]]
                m = (da < 0) != (db < 0)
                t = np.where(m, da / np.where(m, da - db, 1), 0)
                p = np.tile(np.array(a, float), (len(c), 1))
                p[:, ax] = t
                acc[m] += p[m]
                cnt[m] += 1
        v = (c + acc / np.maximum(cnt, 1)[:, None]) * self.step + self.lo
        F = []
        for ax in range(3):
            u, w = (ax + 1) % 3, (ax + 2) % 3
            sl0 = [slice(None)] * 3
            sl1 = [slice(None)] * 3
            sl0[ax] = slice(0, d.shape[ax] - 1)
            sl1[ax] = slice(1, d.shape[ax])
            a, b = s[tuple(sl0)], s[tuple(sl1)]
            for flip, m in ((False, a & ~b), (True, ~a & b)):
                e = np.argwhere(m)
                e = e[(e[:, u] > 0) & (e[:, w] > 0) & (e[:, u] < d.shape[u] - 1) & (e[:, w] < d.shape[w] - 1)]
                q = []
                for du, dw in ((0, 0), (-1, 0), (-1, -1), (0, -1)):
                    t = e.copy()
                    t[:, u] += du
                    t[:, w] += dw
                    q.append(idx[t[:, 0], t[:, 1], t[:, 2]])
                q = np.stack(q, 1)
                q = q[(q >= 0).all(1)]
                if flip:
                    q = q[:, ::-1]
                F.append(np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))
        return v.astype(np.float32), np.concatenate(F).astype(np.uint32)

    def ao(self, p, n, reach):
        """Độ hở quanh đỉnh: dò trường khoảng cách dọc pháp tuyến."""
        o = np.zeros(len(p))
        ws = 0.0
        for i, t in enumerate((0.12, 0.3, 0.6, 1.0)):
            h = reach * t
            o += np.clip(self.sample(p + n * h) / h, 0, 1)
            ws += 1
        return np.clip(o / ws * 1.25, 0, 1)

    def build(self, target, reach=0.25, keep=1, nw=0.35):
        """Lưới đã giảm: dict v, n, f, ao. keep = số mảnh rời lớn nhất giữ lại (0 = tất cả)."""
        v, f = self.mesh()
        if keep:
            lab = nc.components(len(v), f)
            cnt = np.bincount(lab)
            ok = np.isin(lab, np.argsort(-cnt)[:keep])
            f = f[ok[f].all(1)]
        n = self.grad(v)
        if len(f) > target:
            v, n, _, f = nc.simplify(v, f, np.zeros((len(v), 2), np.float32), n.astype(np.float32), target, 0.0, nw)
        n = self.grad(v, self.step * 1.2)
        return {"v": v.astype(np.float32), "n": n.astype(np.float32), "f": f, "ao": self.ao(v, n, reach)}


def tris_ok(m):
    """Bỏ tam giác suy biến."""
    v, f = m["v"], m["f"]
    a = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
    m["f"] = f[a > 1e-9]
    return m


class Soup:
    """Gom nhiều mảnh lưới (ống, tấm, khối SDF) thành một mặt."""

    def __init__(self):
        self.p = []

    def add(self, v, n, uv, c, f):
        self.p.append((np.asarray(v, np.float32), np.asarray(n, np.float32), np.asarray(uv, np.float32), np.asarray(c, np.float32), np.asarray(f, np.int64)))

    def grid(self, P, uv, c, closed=False, flip=False):
        """Lưới tham số P[i, j] (i dọc, j ngang)."""
        P = np.asarray(P, np.float64)
        ni, nj = P.shape[:2]
        i, j = np.meshgrid(np.arange(ni - 1), np.arange(nj - 1), indexing="ij")
        a = (i * nj + j).ravel()
        f = np.concatenate([np.stack([a, a + 1, a + nj + 1], 1), np.stack([a, a + nj + 1, a + nj], 1)])
        if flip:
            f = f[:, ::-1]
        di = np.gradient(P, axis=0)
        dj = np.gradient(P, axis=1)
        if closed:
            dj[:, 0] = dj[:, -1] = (P[:, 1] - P[:, -2]) * 0.5
        n = np.cross(dj, di)
        if flip:
            n = -n
        ln = np.linalg.norm(n, axis=-1, keepdims=True)
        n = np.where(ln > 1e-12, n / np.maximum(ln, 1e-12), np.array([0, 1.0, 0]))
        self.add(P.reshape(-1, 3), n.reshape(-1, 3), np.asarray(uv).reshape(-1, 2), np.asarray(c).reshape(-1, 4), f)

    def tube(self, pts, r, seg=6, c0=(1, 1, 1, 1), c1=None, uvk=1.0, cap=True, wob=None):
        """Ống theo đường điểm, bán kính từng điểm; đầu bo tròn."""
        pts = np.asarray(pts, np.float64)
        r = np.broadcast_to(np.asarray(r, np.float64), (len(pts),)).copy()
        if cap:
            d = pts[-1] - pts[-2]
            d /= max(np.linalg.norm(d), 1e-9)
            pts = np.concatenate([pts, [pts[-1] + d * r[-1] * 0.7, pts[-1] + d * r[-1] * 0.95]])
            r = np.concatenate([r, [r[-1] * 0.66, r[-1] * 0.02]])
        n = len(pts)
        T = np.gradient(pts, axis=0)
        T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
        u = np.cross(T[0], [0.3, 0.1, 0.9])
        u /= np.linalg.norm(u)
        rows = []
        for i in range(n):
            u = u - T[i] * (u @ T[i])
            u /= max(np.linalg.norm(u), 1e-9)
            w = np.cross(T[i], u)
            a = np.linspace(0, 2 * np.pi, seg + 1)
            rr = r[i] * (1 if wob is None else wob(i, a))
            rows.append(pts[i] + (np.cos(a) * rr)[:, None] * u + (np.sin(a) * rr)[:, None] * w)
        P = np.stack(rows)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        per = 2 * np.pi * max(r.max(), 1e-4)
        uv = np.stack(np.broadcast_arrays(np.linspace(0, max(1, round(per * uvk)), seg + 1)[None, :], (run * uvk)[:, None]), -1)
        c0 = np.array(c0, float)
        c1 = c0 if c1 is None else np.array(c1, float)
        t = (run / max(run[-1], 1e-9))[:, None, None]
        self.grid(P, uv, np.broadcast_to(c0 * (1 - t) + c1 * t, (n, seg + 1, 4)), closed=True)

    def merged(self):
        o = 0
        V, N, U, C, F = [], [], [], [], []
        for v, n, u, c, f in self.p:
            V.append(v); N.append(n); U.append(u); C.append(c); F.append(f + o)
            o += len(v)
        return {"v": np.concatenate(V), "n": np.concatenate(N), "uv": np.concatenate(U), "c": np.concatenate(C), "f": np.concatenate(F)}


def save(name, surfs):
    """surfs: danh sách dict v, n, f, (uv), c RGBA; ghi build/sea/<tên>.bin cho build_res.gd."""
    out = []
    for s in surfs if isinstance(surfs, list) else [surfs]:
        a, b, c = (s["v"][s["f"][:, k]] for k in range(3))
        g = (np.cross(b - a, c - a) * s["n"][s["f"]].mean(1)).sum(1)
        if (g > 0).mean() < 0.9:
            print("   CẢNH BÁO", name, "mặt quay ngược", round(float((g > 0).mean()), 2))
    for i, s in enumerate(surfs if isinstance(surfs, list) else [surfs]):
        nv = len(s["v"])
        out.append({"name": s.get("name", "s%d" % i), "v": s["v"], "n": s["n"], "uv": s.get("uv", np.zeros((nv, 2), np.float32)),
                    "c": np.clip(s["c"], 0, 1).astype(np.float32), "t": s.get("t"), "f": np.asarray(s["f"], np.uint32)})
    nc.write_mesh(os.path.join(BIN, name + ".bin"), out)
    lo = np.min([s["v"].min(0) for s in out], 0)
    hi = np.max([s["v"].max(0) for s in out], 0)
    print("%-14s %6d tam giác  %5d đỉnh  hộp %s .. %s" % (name, sum(len(s["f"]) for s in out), sum(len(s["v"]) for s in out), np.round(lo, 2), np.round(hi, 2)), flush=True)
