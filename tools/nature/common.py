"""Dùng chung cho các script dựng cây / đá / đất (AJ2): đọc glTF, ghi ảnh kèm tuỳ chọn nhập của Godot, ghi mesh .bin."""
import json, os, struct
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
RAW = os.path.join(ROOT, "build", "tai")
OUT = os.path.join(ROOT, "assets", "nature")
Image.MAX_IMAGE_PIXELS = None


def srgb_to_lin(x):
    x = np.asarray(x, np.float32)
    return np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)


def lin_to_srgb(x):
    x = np.clip(np.asarray(x, np.float32), 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - 0.055)


def write_import(path, hq=True, normal=0, limit=0):
    """Tạo sẵn file .import để Godot nén VRAM + mipmap ngay lần nhập đầu (Godot tự điền uid và phần còn lại)."""
    p = path + ".import"
    if os.path.exists(p):
        return
    with open(p, "w") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n[params]\n\n'
                "compress/mode=2\ncompress/high_quality=%s\ncompress/normal_map=%d\nmipmaps/generate=true\n"
                "process/fix_alpha_border=true\nprocess/size_limit=%d\ndetect_3d/compress_to=0\n" % ("true" if hq else "false", normal, limit))


def save_img(arr, path, q=90, hq=True):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a = (np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)
    im = Image.fromarray(a, "RGBA" if a.shape[2] == 4 else "RGB")
    if path.endswith(".webp"):
        im.save(path, quality=q, method=6, exact=True)
    elif path.endswith(".jpg"):
        im.save(path, quality=q, subsampling=0, optimize=True)
    else:
        im.save(path, optimize=True)
    write_import(path, hq)
    return os.path.getsize(path)


def load_img(path, mode="RGB", size=None):
    im = Image.open(path)
    if im.mode.startswith("I"):
        a = np.asarray(im, np.float32)
        a = (a - a.min()) / max(a.max() - a.min(), 1.0)
        im = Image.fromarray((a * 255).astype(np.uint8))
    im = im.convert(mode)
    if size and im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255.0


COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NUM = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Gltf:
    """Bộ đọc glTF tối thiểu (tệp Poly Haven): gom mọi nút thành danh sách mảnh có vật liệu."""

    def __init__(self, name):
        self.dir = os.path.join(RAW, name)
        self.name = name
        self.j = json.load(open(os.path.join(self.dir, name + ".gltf")))
        self.bufs = [np.memmap(self._safe(b["uri"]), np.uint8, "r") for b in self.j["buffers"]]

    def _safe(self, uri):
        p = os.path.realpath(os.path.join(self.dir, uri))
        assert p.startswith(os.path.realpath(self.dir)), uri
        return p

    def acc(self, i):
        a = self.j["accessors"][i]
        bv = self.j["bufferViews"][a["bufferView"]]
        t = COMP[a["componentType"]]
        n = NUM[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        sz = np.dtype(t).itemsize * n
        raw = self.bufs[bv["buffer"]]
        if stride and stride != sz:
            r = np.lib.stride_tricks.as_strided(raw[off:], (a["count"], sz), (stride, 1))
            r = np.ascontiguousarray(r).view(t).reshape(a["count"], n)
        else:
            r = np.frombuffer(raw[off:off + a["count"] * sz].tobytes(), t).reshape(a["count"], n)
        if a.get("normalized"):
            r = r.astype(np.float32) / np.iinfo(t).max
        return r

    def mat_info(self, i):
        m = self.j["materials"][i]
        tex = lambda t: self._safe(self.j["images"][self.j["textures"][t["index"]]["source"]]["uri"]) if t else None
        pbr = m.get("pbrMetallicRoughness", {})
        return {"name": m.get("name", str(i)), "color": tex(pbr.get("baseColorTexture")), "arm": tex(pbr.get("metallicRoughnessTexture")),
                "normal": tex(m.get("normalTexture")), "alpha": m.get("alphaMode", "OPAQUE")}

    def nodes(self):
        """[(tên nút, [(chỉ số vật liệu, verts, normals, uv, faces)])] trong hệ toạ độ cảnh."""
        out = []

        def mat(n):
            if "matrix" in n:
                return np.array(n["matrix"], np.float64).reshape(4, 4).T
            m = np.eye(4)
            if "scale" in n:
                m = np.diag(list(n["scale"]) + [1.0])
            if "rotation" in n:
                x, y, z, w = n["rotation"]
                r = np.eye(4)
                r[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                             [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                             [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
                m = r @ m
            if "translation" in n:
                t = np.eye(4)
                t[:3, 3] = n["translation"]
                m = t @ m
            return m

        def walk(i, xf):
            n = self.j["nodes"][i]
            m = xf @ mat(n)
            if "mesh" in n:
                parts = []
                for p in self.j["meshes"][n["mesh"]]["primitives"]:
                    at = p["attributes"]
                    v = self.acc(at["POSITION"]).astype(np.float32)
                    v = (v @ m[:3, :3].T + m[:3, 3]).astype(np.float32)
                    nr = self.acc(at["NORMAL"]).astype(np.float32) @ np.linalg.inv(m[:3, :3]).astype(np.float32)
                    nr /= np.maximum(np.linalg.norm(nr, axis=1, keepdims=True), 1e-9)
                    uv = self.acc(at["TEXCOORD_0"]).astype(np.float32) if "TEXCOORD_0" in at else np.zeros((len(v), 2), np.float32)
                    f = self.acc(p["indices"]).astype(np.uint32).reshape(-1, 3) if "indices" in p else np.arange(len(v), dtype=np.uint32).reshape(-1, 3)
                    parts.append((p.get("material", 0), v, nr, uv, f))
                out.append((n.get("name", str(i)), parts))
            for c in n.get("children", []):
                walk(c, m)

        for r in self.j["scenes"][self.j.get("scene", 0)]["nodes"]:
            walk(r, np.eye(4))
        return out


# ---------- Bộ vẽ C ----------
import ctypes, subprocess, tempfile

_lib = None


def lib():
    global _lib
    if _lib is None:
        so = os.path.join(tempfile.mkdtemp(prefix="nature_"), "raster.dylib")
        subprocess.check_call(["cc", "-O3", "-ffast-math", "-shared", "-fPIC", "-o", so, os.path.join(HERE, "raster.c"), "-lm"])
        _lib = ctypes.CDLL(so)
    return _lib


def _p(a):
    return a.ctypes.data_as(ctypes.c_void_p)


def tex8(path, alpha=None, size=None):
    """Ảnh RGBA 8 bit (sRGB) cho bộ vẽ; alpha = đường dẫn ảnh độ trong suốt."""
    im = Image.open(path).convert("RGB")
    if size and max(im.size) > size:
        im = im.resize((size, size), Image.LANCZOS)
    a = np.full((im.size[1], im.size[0], 4), 255, np.uint8)
    a[..., :3] = np.asarray(im)
    if alpha:
        a[..., 3] = (load_img(alpha, "L") * 255 if Image.open(alpha).size == im.size else np.asarray(Image.open(alpha).convert("L").resize(im.size, Image.LANCZOS)))
    return np.ascontiguousarray(a)


class Canvas:
    """Ảnh vẽ trực giao có khử răng cưa bằng cách vẽ to gấp ss lần rồi thu lại."""

    def __init__(self, w, h, ss=4):
        self.w, self.h, self.ss = w * ss, h * ss, ss
        n = self.w * self.h
        self.z = np.full(n, -1e30, np.float32)
        self.c = np.zeros(n * 3, np.float32)
        self.n = np.zeros(n * 3, np.float32)
        self.m = np.zeros(n, np.float32)

    def draw(self, tri_p, tri_n, tri_uv, tex, k=None, cut=0.5, flip=True):
        """tri_p (nf,3,3): x, y theo điểm ảnh gốc (chưa nhân ss), z lớn = gần."""
        nf = len(tri_p)
        if nf == 0:
            return
        P = np.ascontiguousarray(tri_p * np.array([self.ss, self.ss, 1.0], np.float32), np.float32)
        N = np.ascontiguousarray(tri_n, np.float32)
        U = np.ascontiguousarray(tri_uv, np.float32)
        K = np.ones((nf, 3), np.float32) if k is None else np.ascontiguousarray(k, np.float32)
        lib().raster(nf, _p(P), _p(N), _p(U), _p(K), _p(tex), tex.shape[1], tex.shape[0], ctypes.c_float(cut), int(flip),
                     self.w, self.h, _p(self.z), _p(self.c), _p(self.n), _p(self.m))

    def result(self):
        """(màu tuyến tính, độ phủ, pháp tuyến) đã thu nhỏ; màu chia cho độ phủ."""
        s, w, h = self.ss, self.w // self.ss, self.h // self.ss
        box = lambda a, c: a.reshape(h, s, w, s, c).mean((1, 3))
        m = box(self.m, 1)
        d = np.maximum(m, 1e-6)
        return box(self.c, 3) / d, m, box(self.n, 3) / d


def fill_holes(img, mask):
    """Loang màu ra vùng trống (kim tự tháp kéo - đẩy) để mipmap không lem viền đen."""
    pyr = [(img * mask, mask)]
    while min(pyr[-1][0].shape[:2]) > 1:
        a, m = pyr[-1]
        h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
        f = lambda x: x[:h, :w].reshape(h // 2, 2, w // 2, 2, x.shape[2]).sum((1, 3))
        a2, m2 = f(a), f(m)
        k = np.maximum(m2, 1.0)
        pyr.append((a2 / k, np.minimum(m2 / k, 1.0)))
    cur = pyr[-1][0] / np.maximum(pyr[-1][1], 1e-6)
    for a, m in reversed(pyr[:-1]):
        up = np.repeat(np.repeat(cur, 2, 0), 2, 1)
        up = np.pad(up, ((0, max(0, a.shape[0] - up.shape[0])), (0, max(0, a.shape[1] - up.shape[1])), (0, 0)), "edge")[:a.shape[0], :a.shape[1]]
        cur = np.where(m > 1e-3, a / np.maximum(m, 1e-6), up)
        cur = cur * np.minimum(m * 4, 1) + up * (1 - np.minimum(m * 4, 1))
    return cur


# ---------- Lưới ----------

def weld(v, f, *attrs, eps=1e-5):
    """Gộp đỉnh trùng (theo vị trí + thuộc tính)."""
    key = np.concatenate([np.round(v / eps)] + [np.round(a / 1e-4) for a in attrs], 1).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    f = inv.reshape(-1)[f]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    return (v[first], f.astype(np.uint32)) + tuple(a[first] for a in attrs)


def components(nv, f):
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    g = coo_matrix((np.ones(len(f) * 2, np.uint8), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(nv, nv))
    return connected_components(g, directed=False)[1]


def simplify(v, f, uv, n, target, uvw=0.5, nw=0.3, err=1.0, prune=False):
    """Giảm lưới bằng meshoptimizer, giữ đường nối UV. Trả (v, n, uv, f) đã nén đỉnh."""
    import meshoptimizer as mo
    from meshoptimizer._loader import lib as ml
    fn = ml.meshopt_simplifyWithAttributes
    P, S, F = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_float
    fn.argtypes, fn.restype = [P, P, S, P, S, S, P, S, P, S, P, S, F, ctypes.c_uint, P], S
    idx = np.ascontiguousarray(f.reshape(-1), np.uint32)
    vv = np.ascontiguousarray(v, np.float32)
    at = np.ascontiguousarray(np.concatenate([uv, n], 1), np.float32)
    w = np.array([uvw, uvw, nw, nw, nw], np.float32)
    dst = np.zeros_like(idx)
    c = fn(_p(dst), _p(idx), len(idx), _p(vv), len(vv), 12, _p(at), 20, _p(w), 5, None, int(target) * 3, err, mo.SIMPLIFY_PRUNE if prune else 0, None)
    return compact(v, n, uv, dst[:c].reshape(-1, 3))


def compact(v, n, uv, g, *more):
    used, inv = np.unique(g.reshape(-1), return_inverse=True)
    return (v[used], n[used], uv[used], inv.reshape(-1, 3).astype(np.uint32)) + tuple(a[used] for a in more)


def write_mesh(path, surfaces):
    """Mesh thô cho tools/nature/build_res.gd: mỗi mặt {v, n, uv, c (RGBA 0..1), t (xyzw hoặc None), f}."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as o:
        o.write(struct.pack("<II", 0x4D4E4731, len(surfaces)))
        for s in surfaces:
            nv, ni = len(s["v"]), len(s["f"]) * 3
            name = s["name"].encode()
            o.write(struct.pack("<IIII", nv, ni, 1 if s.get("t") is not None else 0, len(name)))
            o.write(name + b"\0" * (-len(name) % 4))
            for k, c in (("v", 3), ("n", 3), ("uv", 2), ("c", 4)):
                a = np.ascontiguousarray(s[k], np.float32)
                assert a.shape == (nv, c), (k, a.shape)
                o.write(a.tobytes())
            if s.get("t") is not None:
                o.write(np.ascontiguousarray(s["t"], np.float32).tobytes())
            # Godot: mặt trước theo chiều kim đồng hồ -> đảo chiều so với glTF
            o.write(np.ascontiguousarray(s["f"][:, [0, 2, 1]], np.int32).tobytes())
