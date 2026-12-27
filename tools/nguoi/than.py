"""Dáng người và khuôn mặt: trộn đích biến dạng MakeHuman. Toạ độ mét, đế chân (kể cả đế giày) ở y = 0, mặt nhìn +Z."""
import functools
import numpy as np
import mh, xuong

GIAY = 0.022            # bề dày đế giày: cả người nhấc lên bấy nhiêu

C = {"caucasian": 1.0}
AF = {"african": 1.0}
LAI = {"caucasian": 0.55, "african": 0.45}

# ---- Dáng thân: tên → (giới, macro, đích thêm) ----
DANG = {
    "m_thuong": ("m", dict(age=0.56, muscle=0.55, weight=0.52, height=0.526), []),
    "m_gay": ("m", dict(age=0.52, muscle=0.42, weight=0.22, height=0.522), [("torso/measure-shoulder-dist-decr", 0.25)]),
    "m_vam": ("m", dict(age=0.60, muscle=0.80, weight=0.66, height=0.553), [("torso/torso-scale-depth-incr", 0.2)]),
    "m_bung": ("m", dict(age=0.72, muscle=0.45, weight=0.86, height=0.504), [("stomach/stomach-pregnant-incr", 0.42), ("stomach/stomach-tone-decr", 0.6)]),
    "m_gia": ("m", dict(age=0.90, muscle=0.36, weight=0.42, height=0.500), [("stomach/stomach-tone-decr", 0.5)]),
    "m_tre": ("m", dict(age=0.36, muscle=0.42, weight=0.36, height=0.518), []),
    "f_thuong": ("f", dict(male=0.0, age=0.54, muscle=0.45, weight=0.52, height=0.526, cup=0.48, firm=0.55), []),
    "f_gay": ("f", dict(male=0.0, age=0.50, muscle=0.42, weight=0.28, height=0.526, cup=0.38, firm=0.6), []),
    "f_day": ("f", dict(male=0.0, age=0.68, muscle=0.42, weight=0.82, height=0.513, cup=0.62, firm=0.45), [("stomach/stomach-tone-decr", 0.4)]),
    "f_gia": ("f", dict(male=0.0, age=0.88, muscle=0.36, weight=0.48, height=0.500, cup=0.45, firm=0.4), []),
}

L = "l-", "r-"


def _hai(t, w):
    a, b = t.split("/")
    return [(a + "/l-" + b, w), (a + "/r-" + b, w)]


# Đích cho khuôn mặt: mỗi hàng là một cặp đối nhau (tên khi giá trị âm, khi dương, biên độ, có hai bên không).
MAT = [
    ("nose/nose-hump-decr", "nose/nose-hump-incr", 0.9, 0), ("nose/nose-scale-vert-decr", "nose/nose-scale-vert-incr", 0.6, 0),
    ("nose/nose-scale-horiz-decr", "nose/nose-scale-horiz-incr", 0.7, 0), ("nose/nose-scale-depth-decr", "nose/nose-scale-depth-incr", 0.6, 0),
    ("nose/nose-point-down", "nose/nose-point-up", 0.7, 0), ("nose/nose-point-width-decr", "nose/nose-point-width-incr", 0.7, 0),
    ("nose/nose-width1-decr", "nose/nose-width1-incr", 0.6, 0), ("nose/nose-width2-decr", "nose/nose-width2-incr", 0.6, 0),
    ("nose/nose-nostrils-width-decr", "nose/nose-nostrils-width-incr", 0.6, 0), ("nose/nose-greek-decr", "nose/nose-greek-incr", 0.5, 0),
    ("nose/nose-curve-concave", "nose/nose-curve-convex", 0.6, 0),
    ("mouth/mouth-scale-horiz-decr", "mouth/mouth-scale-horiz-incr", 0.6, 0), ("mouth/mouth-upperlip-volume-decr", "mouth/mouth-upperlip-volume-incr", 0.7, 0),
    ("mouth/mouth-lowerlip-volume-decr", "mouth/mouth-lowerlip-volume-incr", 0.7, 0), ("mouth/mouth-angles-down", "mouth/mouth-angles-up", 0.5, 0),
    ("mouth/mouth-trans-down", "mouth/mouth-trans-up", 0.4, 0), ("mouth/mouth-cupidsbow-decr", "mouth/mouth-cupidsbow-incr", 0.6, 0),
    ("chin/chin-width-decr", "chin/chin-width-incr", 0.7, 0), ("chin/chin-height-decr", "chin/chin-height-incr", 0.6, 0),
    ("chin/chin-prominent-decr", "chin/chin-prominent-incr", 0.7, 0), ("chin/chin-bones-decr", "chin/chin-bones-incr", 0.8, 0),
    ("chin/chin-cleft-decr", "chin/chin-cleft-incr", 0.6, 0), ("chin/chin-jaw-drop-decr", "chin/chin-jaw-drop-incr", 0.5, 0),
    ("cheek/cheek-bones-decr", "cheek/cheek-bones-incr", 0.8, 1), ("cheek/cheek-volume-decr", "cheek/cheek-volume-incr", 0.7, 1),
    ("cheek/cheek-inner-decr", "cheek/cheek-inner-incr", 0.6, 1),
    ("eyes/eye-scale-decr", "eyes/eye-scale-incr", 0.35, 1), ("eyes/eye-trans-in", "eyes/eye-trans-out", 0.35, 1),
    ("eyes/eye-corner1-down", "eyes/eye-corner1-up", 0.5, 1), ("eyes/eye-corner2-down", "eyes/eye-corner2-up", 0.5, 1),
    ("eyes/eye-eyefold-down", "eyes/eye-eyefold-up", 0.6, 1), ("eyes/eye-bag-decr", "eyes/eye-bag-incr", 0.6, 1),
    ("eyes/eye-push1-in", "eyes/eye-push1-out", 0.4, 1),
    ("eyebrows/eyebrows-trans-down", "eyebrows/eyebrows-trans-up", 0.6, 0), ("eyebrows/eyebrows-angle-down", "eyebrows/eyebrows-angle-up", 0.6, 0),
    ("eyebrows/eyebrows-trans-backward", "eyebrows/eyebrows-trans-forward", 0.35, 0),
    ("forehead/forehead-trans-backward", "forehead/forehead-trans-forward", 0.2, 0), ("forehead/forehead-temple-decr", "forehead/forehead-temple-incr", 0.5, 0),
    ("ears/ear-scale-decr", "ears/ear-scale-incr", 0.5, 1), ("ears/ear-wing-decr", "ears/ear-wing-incr", 0.5, 1), ("ears/ear-lobe-decr", "ears/ear-lobe-incr", 0.6, 1),
    ("head/head-fat-decr", "head/head-fat-incr", 0.6, 0), ("head/head-age-decr", "head/head-age-incr", 0.5, 0),
]
LECH = ["asym/asym-brown-1", "asym/asym-cheek-1", "asym/asym-eye-1", "asym/asym-eye-3", "asym/asym-jaw-1", "asym/asym-jaw-3", "asym/asym-mouth-1",
        "asym/asym-nose-1", "asym/asym-nose-3", "asym/asym-ear-1"]
KHUON = ["head/head-square", "head/head-rectangular", "head/head-oval", "head/head-round", "head/head-triangular", "head/head-invertedtriangular", "head/head-diamond"]

# ---- Khuôn mặt: tên → dict(dang, seed, tuoi (macro age), chung, khuon, them) ----
# "manh" = độ đậm của các nét riêng.
def _m(dang, seed, tuoi, chung=C, khuon=None, manh=0.8, them=()):
    return dict(dang=dang, seed=seed, tuoi=tuoi, chung=chung, khuon=khuon, manh=manh, them=list(them))


KHUON_MAT = {
    # Nam. m00 là mặt nhân vật chính.
    "m00": _m("m_thuong", 5, 0.56, khuon=("head/head-rectangular", 0.35), manh=0.45, them=[("chin/chin-bones-incr", 0.4), ("nose/nose-hump-incr", 0.25)]),
    "m01": _m("m_thuong", 11, 0.62, khuon=("head/head-square", 0.5)),
    "m02": _m("m_thuong", 23, 0.53, khuon=("head/head-oval", 0.5)),
    "m03": _m("m_thuong", 37, 0.68, khuon=("head/head-diamond", 0.5), manh=1.0),
    "m04": _m("m_thuong", 41, 0.55, chung=AF, khuon=("head/head-oval", 0.3)),
    "m05": _m("m_thuong", 58, 0.60, chung=LAI, khuon=("head/head-square", 0.4)),
    "m06": _m("m_gay", 61, 0.54, khuon=("head/head-triangular", 0.5), manh=1.0),
    "m07": _m("m_gay", 73, 0.64, khuon=("head/head-rectangular", 0.7), manh=1.0),
    "m08": _m("m_gay", 88, 0.52, chung=AF, khuon=("head/head-diamond", 0.3)),
    "m09": _m("m_vam", 97, 0.60, khuon=("head/head-square", 0.7), them=[("chin/chin-jaw-drop-incr", 0.3)]),
    "m10": _m("m_vam", 103, 0.66, khuon=("head/head-rectangular", 0.5), manh=1.0),
    "m11": _m("m_vam", 110, 0.57, chung=AF, khuon=("head/head-square", 0.4)),
    "m12": _m("m_bung", 121, 0.72, khuon=("head/head-round", 0.7), them=[("neck/neck-double-incr", 0.6), ("head/head-fat-incr", 0.4)]),
    "m13": _m("m_bung", 134, 0.66, khuon=("head/head-round", 0.4), manh=1.0, them=[("neck/neck-double-incr", 0.3)]),
    "m14": _m("m_gia", 149, 0.92, khuon=("head/head-oval", 0.3)),
    "m15": _m("m_gia", 155, 0.86, khuon=("head/head-rectangular", 0.4), manh=1.0),
    "m16": _m("m_tre", 166, 0.36, khuon=("head/head-oval", 0.3), manh=0.6),
    "m17": _m("m_tre", 171, 0.39, khuon=("head/head-round", 0.3), manh=0.7),
    # Nữ
    "f00": _m("f_thuong", 211, 0.53, khuon=("head/head-oval", 0.4), manh=0.6),
    "f01": _m("f_thuong", 224, 0.58, khuon=("head/head-diamond", 0.3), manh=0.7),
    "f02": _m("f_thuong", 236, 0.55, chung=LAI, khuon=("head/head-oval", 0.3), manh=0.7),
    "f03": _m("f_gay", 247, 0.50, khuon=("head/head-triangular", 0.4), manh=0.6),
    "f04": _m("f_gay", 259, 0.52, chung=AF, khuon=("head/head-oval", 0.4), manh=0.6),
    "f05": _m("f_gay", 263, 0.60, khuon=("head/head-rectangular", 0.4), manh=0.8),
    "f06": _m("f_day", 271, 0.66, khuon=("head/head-round", 0.5), manh=0.8, them=[("neck/neck-double-incr", 0.4)]),
    "f07": _m("f_day", 288, 0.60, khuon=("head/head-round", 0.3), manh=0.8),
    "f08": _m("f_gia", 299, 0.90, khuon=("head/head-oval", 0.3), manh=0.8),
    "f09": _m("f_gia", 307, 0.84, khuon=("head/head-square", 0.3), manh=0.8),
}

NB = 13380          # số đỉnh da của lưới gốc


def _macro(g, kw, race=C):
    kw = dict(kw)
    kw.setdefault("male", 1.0 if g == "m" else 0.0)
    return mh.macro(race=race, **kw)


@functools.lru_cache(None)
def dang(ten):
    """dict(v (n,3) mét, J khớp, G buộc, H nghỉ lai, motion)."""
    g, kw, them = DANG[ten]
    v = mh.mix(_macro(g, kw) + [t for t in them if mh.has(t[0])]) / 10.0
    v[:, 1] += GIAY - v[:NB, 1].min()
    J = {k: (a.copy(), b.copy()) for k, (a, b) in mh.joints(v).items()}
    # Hông: đặt trục xoay so với khớp đùi đúng như bộ UAL (animation đặt vị trí hông tuyệt đối).
    N = xuong.NAMES
    u = lambda n: xuong.REST[N.index(n)][:3, 3]
    um = (u("DEF-thigh.L") + u("DEF-thigh.R")) / 2
    mm = (J["DEF-thigh.L"][0] + J["DEF-thigh.R"][0]) / 2
    s = mm[1] / um[1]
    J["DEF-hips"] = (mm + (u("DEF-hips") - um) * s, J["DEF-hips"][1])
    G, H, rot = xuong.bind(J)
    # Bàn chân chạm đất: nhấc / hạ cả bộ xương nghỉ (chân thẳng đứng lại nên cao hơn dáng gốc một chút).
    k = N.index("DEF-foot.L")
    dy = J["DEF-foot.L"][0][1] - H[k][1, 3]
    for i in range(1, len(H)):
        H[i][1, 3] += dy
    mo = H[N.index("DEF-hips")][1, 3] / u("DEF-hips")[1]
    # Dời ngang (trước sau) cho hông trùng chỗ animation đặt.
    dz = u("DEF-hips")[2] * mo - H[N.index("DEF-hips")][2, 3]
    for i in range(1, len(H)):
        H[i][2, 3] += dz
    return dict(ten=ten, g=g, v=v, J=J, G=G, H=H, motion=mo)


@functools.lru_cache(None)
def trong_so():
    """(n đỉnh lưới gốc, len(xuong.NAMES))."""
    nm, W0 = mh.weights()
    W = np.zeros((len(W0), len(xuong.NAMES)))
    for i, n in enumerate(nm):
        W[:, xuong.NAMES.index(n)] += W0[:, i]
    return W


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


@functools.lru_cache(None)
def so(g):
    """Hộp sọ chung theo giới (toạ độ so với khớp đầu): tóc và mũ dựng theo đây."""
    kw = dict(male=1.0 if g == "m" else 0.0, age=0.55, muscle=0.5, weight=0.5, height=0.52)
    v = mh.mix(_macro(g, kw)) / 10.0
    return v - mh.joints(v)["DEF-head"][0]


@functools.lru_cache(None)
def _ke():
    import luoi, ma
    return luoi.ke(ma.tam_giac()[0], NB)


@functools.lru_cache(None)
def mat(ten):
    """Khuôn mặt đã ghép lên cổ của dáng: v (n,3) mét cùng thứ tự đỉnh lưới gốc (chỉ phần đầu có nghĩa)."""
    f = KHUON_MAT[ten]
    g, kw, _ = DANG[f["dang"]]
    d = dang(f["dang"])
    kw = dict(kw)
    kw["age"] = f["tuoi"]
    kw["height"] = 0.52
    rng = np.random.default_rng(f["seed"])
    ts = _macro(g, kw, f["chung"])
    for a, b, bien, hai in MAT:
        x = float(np.clip(rng.normal(0, 0.75), -1.35, 1.35)) * bien * f["manh"]
        if g == "f":
            x *= 0.65
        t, w = (a, -x) if x < 0 else (b, x)
        lst = _hai(t, w) if hai else [(t, w)]
        if hai:       # hai bên lệch nhau chút ít
            lst = [(n, w * float(rng.uniform(0.85, 1.15))) for n, w in lst]
        ts += [q for q in lst if mh.has(q[0])]
    for t in LECH:
        n = t + ("-l" if rng.random() < 0.5 else "-r")
        if mh.has(n):
            ts.append((n, float(rng.uniform(0, 0.45)) * f["manh"]))
    if f["khuon"]:
        ts.append(f["khuon"])
    ts += f["them"]
    v = mh.mix(ts) / 10.0
    v = v - mh.joints(v)["DEF-head"][0]
    S = so(g)
    # Sọ (từ chân tóc trở lên và ra sau) lấy của hộp sọ chung để tóc, mũ vừa mọi người.
    y, z = S[:, 1], S[:, 2]
    top = S[:NB, 1].max()
    m = np.maximum(smooth(top - 0.062, top - 0.030, y), smooth(0.030, -0.015, z) * smooth(-0.03, 0.03, y))
    # Lan đều độ lệch từ sọ xuống mặt (nghiệm điều hoà) cho trán, thái dương khỏi gãy gờ.
    D = np.zeros((NB, 3)); co = m[:NB] > 0.97; D[co] = (S[:NB] - v[:NB])[co]
    khoa = co | (v[:NB, 1] < -0.085); A = _ke()
    vung = np.nonzero(~khoa & (v[:NB, 1] < 0.2))[0]; Av = A[vung]
    for _ in range(260):
        D[vung] = Av @ D
    v = v.copy(); v[:NB] += D
    v[NB:] += (S - v)[NB:] * m[NB:, None]
    head = d["J"]["DEF-head"][0]
    v = v + head
    # Hoà vào cổ của dáng thân.
    t = smooth(0.0, 0.055, do_cao_co(d))
    out = d["v"] + (v - d["v"]) * t[:, None]
    return out


def do_cao_co(d):
    """Độ cao (m) so với mặt cắt cổ, theo dáng thân d. 0 ở mặt cắt, dương phía đầu; ngoài vùng cổ vẫn đơn điệu."""
    a, b = d["J"]["DEF-neck"][0], d["J"]["DEF-head"][0]
    p = a + (b - a) * 0.52
    n = np.array([0, 0.90, 0.44])           # mặt cắt nghiêng: trước cổ thấp hơn sau gáy
    return (d["v"] - p) @ (n / np.linalg.norm(n))
