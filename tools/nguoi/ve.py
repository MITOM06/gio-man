"""Vẽ nhanh bằng CPU để soát lưới (không cần mở Godot)."""
import numpy as np
from numba import njit
from PIL import Image


@njit(cache=True)
def _ras(P, F, UV, FT, N, C, tex, hastex, W, H, zb, img, L, amb, FM):
    for t in range(F.shape[0]):
        a, b, c = P[F[t, 0]], P[F[t, 1]], P[F[t, 2]]
        if a[2] <= 0.01 or b[2] <= 0.01 or c[2] <= 0.01:
            continue
        ar = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(ar) < 1e-9:
            continue
        x0 = max(0, int(min(a[0], b[0], c[0]))); x1 = min(W - 1, int(max(a[0], b[0], c[0])) + 1)
        y0 = max(0, int(min(a[1], b[1], c[1]))); y1 = min(H - 1, int(max(a[1], b[1], c[1])) + 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + 0.5, y + 0.5
                w0 = ((b[0] - px) * (c[1] - py) - (b[1] - py) * (c[0] - px)) / ar
                w1 = ((c[0] - px) * (a[1] - py) - (c[1] - py) * (a[0] - px)) / ar
                w2 = 1 - w0 - w1
                if w0 < 0 or w1 < 0 or w2 < 0:
                    continue
                iz = w0 / a[2] + w1 / b[2] + w2 / c[2]
                z = 1 / iz
                if z >= zb[y, x]:
                    continue
                w0 *= z / a[2]; w1 *= z / b[2]; w2 *= z / c[2]
                n0 = w0 * N[F[t, 0]] + w1 * N[F[t, 1]] + w2 * N[F[t, 2]]
                n0 = n0 / (np.sqrt((n0 * n0).sum()) + 1e-9)
                col = w0 * C[F[t, 0]] + w1 * C[F[t, 1]] + w2 * C[F[t, 2]]
                if hastex and FM[t]:
                    u = w0 * UV[FT[t, 0], 0] + w1 * UV[FT[t, 1], 0] + w2 * UV[FT[t, 2], 0]
                    v = w0 * UV[FT[t, 0], 1] + w1 * UV[FT[t, 1], 1] + w2 * UV[FT[t, 2], 1]
                    tx = int((u % 1.0) * tex.shape[1]) % tex.shape[1]
                    ty = int(((1 - v) % 1.0) * tex.shape[0]) % tex.shape[0]
                    if tex.shape[2] == 4 and tex[ty, tx, 3] < 0.45:
                        continue
                    col = col * tex[ty, tx, :3]
                d = n0[0] * L[0] + n0[1] * L[1] + n0[2] * L[2]
                s = amb + (1 - amb) * max(d, 0.0) + 0.12 * max(-d, 0.0)
                zb[y, x] = z
                img[y, x] = col * s


def normals(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


class Ve:
    def __init__(s, w=700, h=1000, eye=(0, 1.0, 4), at=(0, 0.95, 0), fov=28, bg=(0.62, 0.68, 0.74)):
        s.W, s.H = w * 2, h * 2
        s.zb = np.full((s.H, s.W), 1e9); s.img = np.ones((s.H, s.W, 3)) * np.array(bg)
        eye, at = np.array(eye, float), np.array(at, float)
        z = eye - at; z /= np.linalg.norm(z)
        x = np.cross([0, 1, 0], z); x /= np.linalg.norm(x)
        s.R = np.stack([x, np.cross(z, x), z]); s.eye = eye
        s.k = s.H / 2 / np.tan(np.radians(fov) / 2)
        l = np.array([0.45, 0.75, 0.62]) @ np.stack([x, np.cross(z, x), z]); s.L = l / np.linalg.norm(l)

    def mesh(s, v, f, col=(0.8, 0.8, 0.8), uv=None, ft=None, tex=None, n=None, amb=0.35):
        v = np.asarray(v, float); f = np.asarray(f, np.int64)
        q = (v - s.eye) @ s.R.T
        z = -q[:, 2]
        zz = np.where(z > 0.01, z, 1.0)
        P = np.stack([s.W / 2 + q[:, 0] / zz * s.k, s.H / 2 - q[:, 1] / zz * s.k, z], 1)
        n = normals(v, f) if n is None else n
        c = np.asarray(col, float)
        c = np.broadcast_to(c, (len(v), 3)).copy()
        has = tex is not None
        T = tex if has else np.ones((1, 1, 3))
        U = np.asarray(uv, float) if uv is not None else np.zeros((1, 2))
        FT = np.asarray(ft, np.int64) if ft is not None else (f if uv is not None else np.zeros_like(f))
        _ras(P, f, U, FT, np.asarray(n, float), c, np.asarray(T, float), has, s.W, s.H, s.zb, s.img, s.L, amb, np.ones(len(f), np.bool_))
        return s

    def save(s, p):
        im = np.clip(s.img, 0, 1).reshape(s.H // 2, 2, s.W // 2, 2, 3).mean((1, 3))
        a = Image.fromarray((im * 255).astype(np.uint8))
        if p:
            a.save(p)
        return a


def hang(ims, p, cols=0):
    cols = cols or len(ims)
    rows = (len(ims) + cols - 1) // cols
    w, h = ims[0].size
    o = Image.new("RGB", (w * cols, h * rows))
    for i, m in enumerate(ims):
        o.paste(m, (i % cols * w, i // cols * h))
    o.save(p)


def tex(p, size=1024):
    im = Image.open(p)
    im = im.convert("RGBA" if im.mode in ("RGBA", "LA", "P") else "RGB").resize((size, size), Image.LANCZOS)
    return np.asarray(im, float) / 255
