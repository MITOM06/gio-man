"""Ma-nơ-canh: thân tham chiếu (nam / nữ trung bình) chia nhỏ, kèm toạ độ dọc tay / chân và mốc cơ thể để cắt rập."""
import functools
import numpy as np
import luoi, mh, than, xuong
from luoi import Luoi


@functools.lru_cache(None)
def tam_giac():
    """Mặt da của lưới gốc: (tam giác, tam giác uv)."""
    B = mh.base(); k = B["g"] == "body"
    f, t = B["f"][k], B["ft"][k]
    return np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]]), np.concatenate([t[:, [0, 1, 2]], t[:, [0, 2, 3]]])


@functools.lru_cache(None)
def ma(ten, lan=2):
    """Thân chia nhỏ `lan` lần. Thuộc tính: R (toạ độ gốc), W, tay (0 vai → 1 khuỷu → 2 cổ tay; <0 không phải tay), chan."""
    d = than.dang(ten)
    f, _ = tam_giac()
    W = than.trong_so()
    v = d["v"]
    J = d["J"]; N = xuong.NAMES
    seg = lambda a, b: (J[a][0], J[b][0])
    tay = np.full(len(v), -1.0); chan = np.full(len(v), -1.0)
    aW = sum(W[:, i] for i, n in enumerate(N) if any(q in n for q in ("upper_arm", "forearm", "hand", "f_", "thumb")))
    lW = sum(W[:, i] for i, n in enumerate(N) if any(q in n for q in ("thigh", "shin", "foot", "toe")))

    def doc(p, pts):
        """Toạ độ dọc gấp khúc pts: phần nguyên = khúc, liên tục, kéo dài hai đầu."""
        best = np.full(len(p), 1e9); out = np.zeros(len(p)); rad = np.zeros(len(p))
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            ab = b - a; L2 = ab @ ab
            t = ((p - a) @ ab) / L2
            tc = np.clip(t, -9 if i == 0 else 0, 9 if i == len(pts) - 2 else 1)
            dd = np.linalg.norm(p - (a + tc[:, None] * ab), axis=1)
            m = dd < best
            best[m] = dd[m]; out[m] = i + tc[m]; rad[m] = dd[m]
        return out, rad
    for S, sg in (("L", 1), ("R", -1)):
        side = v[:, 0] * sg > 0
        t, r = doc(v, [J["DEF-upper_arm." + S][0], J["DEF-forearm." + S][0], J["DEF-hand." + S][0]])
        k = side & (aW > 0.02) & ((r < 0.085) | (aW > 0.6))
        tay[k] = t[k]
        t, _ = doc(v, [J["DEF-thigh." + S][0], J["DEF-shin." + S][0], J["DEF-foot." + S][0]])
        k = side & (lW > 0.02)
        chan[k] = t[k]
    vm = v.copy(); vm[:than.NB] = tron(ten)[0]
    m = Luoi(vm, f, R=v, W=W, tay=tay, chan=chan, aw=aW, lw=lW)
    truc = np.zeros((len(v), 3))         # hướng dọc cánh tay (để vải tay áo rủ về phía bàn tay)
    for S, sg in (("L", 1), ("R", -1)):
        a, b = J["DEF-upper_arm." + S][0], J["DEF-hand." + S][0]
        truc[(v[:, 0] * sg > 0) & (aW > 0.02)] = (b - a) / np.linalg.norm(b - a)
    m.a["truc"] = truc
    for i in range(lan):
        n = len(m.v)
        m = luoi.chia(m)
    m.v = luoi.muot(m.v, m.f, 6, 0.45, taubin=True)
    m.a["R"] = m.v.copy()
    m.a["W"] /= m.a["W"].sum(1, keepdims=True)
    return m


@functools.lru_cache(None)
def moc(ten):
    """Mốc cao độ (m) của dáng."""
    d = than.dang(ten); J = d["J"]; v = d["v"][:than.NB]
    c = v[(np.abs(v[:, 0]) < 0.012) & (v[:, 1] > 0.6) & (v[:, 1] < 1.1) & (np.abs(v[:, 2]) < 0.05)]
    W = than.trong_so()[:than.NB]
    return dict(hang=float(c[:, 1].min()), hong=float(J["DEF-thigh.L"][0][1]), eo=float(J["DEF-spine.002"][0][1]), vai=float(J["DEF-upper_arm.L"][0][1]),
                vai_x=float(J["DEF-upper_arm.L"][0][0]), co=float(J["DEF-neck"][0][1]), dau=float(J["DEF-head"][0][1]), goi=float(J["DEF-shin.L"][0][1]),
                mat_ca=float(J["DEF-foot.L"][0][1]), dinh=float(v[:, 1].max()), nguc=float(J["DEF-spine.003"][0][1]))


@functools.lru_cache(None)
def sdf(ten):
    f, _ = tam_giac(); x, k = tron(ten)
    return luoi.SDF(x + luoi.normals(x, f) * (0.0025 * k)[:, None], f, h=0.008)


@functools.lru_cache(None)
def tron(ten):
    """Thân để may áo: ngực, bụng, lưng làm phẳng bớt (núm vú, rốn, khe mông không in lên vải). (v, mặt nạ)."""
    d = than.dang(ten); f, _ = tam_giac(); m = moc(ten); v = d["v"][:than.NB]
    W = than.trong_so()[:than.NB]
    tay = sum(W[:, i] for i, n in enumerate(xuong.NAMES) if any(q in n for q in ("upper_arm", "forearm", "hand", "f_", "thumb")))
    k = than.smooth(m["hang"] - 0.02, m["hang"] + 0.06, v[:, 1]) * than.smooth(m["co"] - 0.02, m["co"] - 0.08, v[:, 1]) * than.smooth(0.6, 0.2, tay)
    x = luoi.muot(v, f, 40, 0.5, k)
    for _ in range(3):          # nở lại cho ôm trọn thân thật
        n = luoi.normals(x, f); d = np.maximum(((v - x) * n).sum(1), 0) * (k > 0.01)
        x = x + n * (np.maximum(luoi.muot(d, f, 6), d * 0.6))[:, None]
    return x, k
