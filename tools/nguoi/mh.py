"""Đọc dữ liệu MakeHuman (CC0) và trộn thành thân người. Mã tự viết theo mô tả định dạng, không dùng mã của MPFB.

Đơn vị gốc: 1 = 1 dm, Y lên, mặt nhìn +Z (giống game). Hàm ở đây trả mét.
"""
import functools, gzip, json, os, re
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
RAW = os.path.join(ROOT, "build", "tai", "nguoi")
MH = os.path.join(RAW, "mpfb_data")
GOI = os.path.join(RAW, "goi")


@functools.lru_cache(None)
def base():
    """dict: v (n,3) dm, uv, quads (m,4) chỉ số đỉnh, quads_uv, grp (tên nhóm từng mặt), joints {tên: chỉ số đỉnh}."""
    v, vt, f, ft, g = [], [], [], [], []
    cur = ""
    for ln in open(os.path.join(MH, "3dobjs", "base.obj")):
        p = ln.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            cur = p[1]
        elif p[0] == "f":
            a = [q.split("/") for q in p[1:]]
            if len(a) == 3:
                a.append(a[2])
            f.append([int(q[0]) - 1 for q in a])
            ft.append([int(q[1]) - 1 if len(q) > 1 and q[1] else 0 for q in a])
            g.append(cur)
    f, ft, g = np.array(f), np.array(ft), np.array(g)
    joints = {n: np.unique(f[g == n]) for n in np.unique(g) if n.startswith("joint-")}
    return {"v": np.array(v), "uv": np.array(vt), "f": f, "ft": ft, "g": g, "joints": joints}


@functools.lru_cache(None)
def target(rel):
    """Đích biến dạng: (chỉ số, độ dời dm). rel không có đuôi, vd 'nose/nose-hump-incr'."""
    p = os.path.join(MH, "targets", rel + ".target.gz")
    idx, d = [], []
    for ln in gzip.open(p, "rt"):
        if ln.startswith("#") or not ln.strip():
            continue
        a = ln.split()
        idx.append(int(a[0]))
        d.append([float(a[1]), float(a[2]), float(a[3])])
    return np.array(idx, int), np.array(d, float).reshape(-1, 3)


def has(rel):
    return os.path.exists(os.path.join(MH, "targets", rel + ".target.gz"))


def _split(val, stops):
    """Giá trị 0..1 → trọng số tuyến tính giữa các mốc [(giá trị, tên)]."""
    out = {}
    for (a, na), (b, nb) in zip(stops, stops[1:]):
        if a <= val <= b:
            t = (val - a) / (b - a)
            if t < 1:
                out[na] = 1 - t
            if t > 0:
                out[nb] = t
            break
    return out


def macro(male=1.0, age=0.5, muscle=0.5, weight=0.5, height=0.5, prop=0.5, race=None, cup=0.5, firm=0.5):
    """Danh sách [(đích, trọng số)] cho dáng người tổng quát (age 0.5 ≈ 25 tuổi, 1 = 90 tuổi, 0.1875 = 12 tuổi)."""
    race = race or {"caucasian": 1.0}
    G = {k: w for k, w in (("male", male), ("female", 1 - male)) if w > 0}
    A = _split(age, [(0, "baby"), (0.1875, "child"), (0.5, "young"), (1, "old")])
    M = _split(muscle, [(0, "minmuscle"), (0.5, "averagemuscle"), (1, "maxmuscle")])
    W = _split(weight, [(0, "minweight"), (0.5, "averageweight"), (1, "maxweight")])
    H = _split(height, [(0, "minheight"), (0.5, ""), (1, "maxheight")])
    P = _split(prop, [(0, "uncommonproportions"), (0.5, ""), (1, "idealproportions")])
    C = _split(cup, [(0, "mincup"), (0.5, "averagecup"), (1, "maxcup")])
    F = _split(firm, [(0, "minfirmness"), (0.5, "averagefirmness"), (1, "maxfirmness")])
    out = []
    for g, wg in G.items():
        for a, wa in A.items():
            for r, wr in race.items():
                out.append((f"macrodetails/{r}-{g}-{a}", wg * wa * wr))
            for m, wm in M.items():
                for w, ww in W.items():
                    k = wg * wa * wm * ww
                    out.append((f"macrodetails/universal-{g}-{a}-{m}-{w}", k))
                    for h, wh in H.items():
                        if h:
                            out.append((f"macrodetails/height/{g}-{a}-{m}-{w}-{h}", k * wh))
                    for p, wp in P.items():
                        if p:
                            out.append((f"macrodetails/proportions/{g}-{a}-{m}-{w}-{p}", k * wp))
                    if g == "female":
                        for c, wc in C.items():
                            for fi, wf in F.items():
                                out.append((f"breast/{g}-{a}-{m}-{w}-{c}-{fi}", k * wc * wf))
    return [(t, w) for t, w in out if w > 1e-5 and has(t)]


def mix(targets, start=None):
    v = (base()["v"] if start is None else start).copy()
    for t, w in targets:
        i, d = target(t)
        np.add.at(v, i, d * w)
    return v


# ---------- Xương ----------
UE = {  # tên xương kiểu Unreal của rig game_engine → tên xương UAL (Rigify)
    "pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002", "spine_03": "DEF-spine.003",
    "neck_01": "DEF-neck", "head": "DEF-head"}
for _s, _S in (("l", "L"), ("r", "R")):
    UE.update({"clavicle_" + _s: "DEF-shoulder." + _S, "upperarm_" + _s: "DEF-upper_arm." + _S, "lowerarm_" + _s: "DEF-forearm." + _S,
               "hand_" + _s: "DEF-hand." + _S, "thigh_" + _s: "DEF-thigh." + _S, "calf_" + _s: "DEF-shin." + _S,
               "foot_" + _s: "DEF-foot." + _S, "ball_" + _s: "DEF-toe." + _S})
    for _k in (1, 2, 3):
        UE["thumb_0%d_%s" % (_k, _s)] = "DEF-thumb.0%d.%s" % (_k, _S)
        for _f in ("index", "middle", "ring", "pinky"):
            UE["%s_0%d_%s" % (_f, _k, _s)] = "DEF-f_%s.0%d.%s" % (_f, _k, _S)


@functools.lru_cache(None)
def rig():
    r = json.load(open(os.path.join(MH, "rigs", "standard", "rig.game_engine.json")))
    return r.get("bones", r)


def joints(v):
    """{tên UAL: (đầu xương, cuối xương)} theo thân v."""
    J = base()["joints"]

    def pt(e):
        if e["strategy"] == "CUBE":
            return v[J[e["cube_name"]]].mean(0)
        return v[e["vertex_indices"]].mean(0)
    return {UE[k]: (pt(b["head"]), pt(b["tail"])) for k, b in rig().items() if k in UE}


@functools.lru_cache(None)
def weights():
    """(tên xương UAL [list], ma trận (n đỉnh, n xương))."""
    w = json.load(open(os.path.join(MH, "rigs", "standard", "weights.game_engine.json")))["weights"]
    names = list(UE.values())
    W = np.zeros((len(base()["v"]), len(names)))
    for k, lst in w.items():
        b = names.index(UE[k]) if k in UE else 0
        for i, x in lst:
            W[i, b] += x
    s = W.sum(1)
    W[s > 0] /= s[s > 0, None]
    W[s == 0, 0] = 1
    return names, W


# ---------- Vật đính vào thân (mhclo) ----------
def mhclo(path):
    """Đọc .mhclo: dict(obj, verts (n,3) chỉ số đỉnh thân, w (n,3), off (n,3), scale, delete, mat)."""
    d = {"x": None, "y": None, "z": None, "delete": [], "dir": os.path.dirname(path), "name": os.path.basename(path)}
    V, W, O = [], [], []
    mode = ""
    for ln in open(path, errors="replace"):
        a = ln.split()
        if not a or a[0].startswith("#"):
            continue
        if a[0] == "verts":
            mode = "v"
            continue
        if a[0] == "delete_verts":
            mode = "d"
            continue
        if re.match(r"^[A-Za-z_]", a[0]) and not (mode == "d" and a[0] == "-"):
            if a[0] in ("obj_file", "material"):
                d[a[0]] = os.path.join(d["dir"], " ".join(a[1:]))
            elif a[0] in ("x_scale", "y_scale", "z_scale"):
                d[a[0][0]] = (int(a[1]), int(a[2]), float(a[3]))
            continue
        if mode == "v":
            if len(a) == 1:
                V.append([int(a[0])] * 3); W.append([1, 0, 0]); O.append([0, 0, 0])
            elif len(a) >= 9:
                V.append([int(x) for x in a[:3]]); W.append([float(x) for x in a[3:6]]); O.append([float(x) for x in a[6:9]])
        elif mode == "d":
            i = 0
            while i < len(a):
                if i + 2 < len(a) and a[i + 1] == "-":
                    d["delete"] += list(range(int(a[i]), int(a[i + 2]) + 1)); i += 3
                else:
                    if a[i].isdigit():
                        d["delete"].append(int(a[i]))
                    i += 1
    d["V"], d["W"], d["O"] = np.array(V, int), np.array(W, float), np.array(O, float)
    return d


def fit(c, v):
    """Vị trí đỉnh của vật đính khi thân có dáng v (dm)."""
    s = np.ones(3)
    for k, ax in enumerate("xyz"):
        if c[ax]:
            a, b, den = c[ax]
            s[k] = abs(v[a, k] - v[b, k]) / den
    return (v[c["V"]] * c["W"][:, :, None]).sum(1) + c["O"] * s


def obj(path):
    """Đọc obj đơn giản: v, uv, f (tam giác), ft."""
    v, vt, f, ft = [], [], [], []
    for ln in open(path, errors="replace"):
        p = ln.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "f":
            a = [q.split("/") for q in p[1:]]
            vi = [int(q[0]) - 1 for q in a]
            ti = [int(q[1]) - 1 if len(q) > 1 and q[1] else 0 for q in a]
            for k in range(1, len(a) - 1):
                f.append([vi[0], vi[k], vi[k + 1]]); ft.append([ti[0], ti[k], ti[k + 1]])
    return {"v": np.array(v), "uv": np.array(vt) if vt else np.zeros((1, 2)), "f": np.array(f), "ft": np.array(ft)}
