"""Bộ xương + animation UAL1 (glTF của Quaternius) và cách buộc thân MakeHuman vào đó.

Animation UAL chỉ đặt góc xoay, nên: hướng xương lúc nghỉ giữ của UAL, vị trí khớp lấy theo thân MakeHuman.
Mesh KHÔNG kéo sang tư thế chữ T: ma trận buộc (bind) là hướng xương ngay trong dáng gốc của MakeHuman (tay chếch
45°), nên khi tay buông xuống vai không bị vặn.
"""
import json, os
import numpy as np
import mh

UAL = os.path.join(mh.ROOT, "assets", "ual", "AnimationLibrary_Godot_Standard")
_G = json.load(open(UAL + ".gltf"))
_buf = open(UAL + ".bin", "rb").read()
_CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
_NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def _acc(i):
    a = _G["accessors"][i]
    bv = _G["bufferViews"][a["bufferView"]]
    n = _NC[a["type"]]
    return np.frombuffer(_buf, _CT[a["componentType"]], a["count"] * n, bv.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], n)


def quat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


_par = {c: i for i, n in enumerate(_G["nodes"]) for c in n.get("children", [])}
_J = _G["skins"][0]["joints"]
NAMES = [_G["nodes"][j]["name"] for j in _J]                 # thứ tự khớp trong skin glTF
PARENT = [NAMES.index(_G["nodes"][_par[j]]["name"]) if _par.get(j) in _J else -1 for j in _J]


def _loc(j):
    n = _G["nodes"][j]
    M = np.eye(4)
    M[:3, :3] = quat(n.get("rotation", [0, 0, 0, 1]))
    M[:3, 3] = n.get("translation", [0, 0, 0])
    return M


def rest_ual():
    out = []
    for k, j in enumerate(_J):
        out.append(_loc(j) if PARENT[k] < 0 else out[PARENT[k]] @ _loc(j))
    return out


def order_ok():
    return all(p < k for k, p in enumerate(PARENT))


REST = rest_ual()


def swing(a, b):
    """Phép xoay ngắn nhất đưa hướng a về hướng b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    c, v = a @ b, np.cross(a, b)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def frame(d, s):
    d = d / np.linalg.norm(d)
    s = s - d * (s @ d)
    s /= np.linalg.norm(s)
    return np.stack([d, s, np.cross(d, s)], 1)


def bind(J):
    """J: {tên: (đầu, cuối)} mét, trong dáng MakeHuman. Trả (G_mh [4x4] theo NAMES, REST lai [4x4])."""
    n = len(NAMES)
    R = [np.eye(3)] * n
    U = {k: REST[NAMES.index(k)] for k in NAMES}

    def dirU(a, b):
        return U[b][:3, 3] - U[a][:3, 3]

    def dirM(a, b):
        return J[b][0] - J[a][0]
    rot = {}
    for S in "LR":
        ua, fa, ha = "DEF-upper_arm." + S, "DEF-forearm." + S, "DEF-hand." + S
        idx, pk, mid = "DEF-f_index.01." + S, "DEF-f_pinky.01." + S, "DEF-f_middle.01." + S
        ru = swing(dirU(ua, fa), dirM(ua, fa))
        rf0 = swing(ru @ dirU(fa, ha), dirM(fa, ha)) @ ru
        # Bàn tay: trục dọc tới khớp giữa, trục ngang từ ngón út sang ngón trỏ.
        rh = frame(dirM(ha, mid), J[idx][0] - J[pk][0]) @ frame(dirU(ha, mid), U[idx][:3, 3] - U[pk][:3, 3]).T
        # Phần xoắn cổ tay lệch giữa hai bộ: cẳng tay gánh một nửa.
        ax = dirM(fa, ha) / np.linalg.norm(dirM(fa, ha))
        rel = rh @ rf0.T
        tw = 2 * np.arctan2(np.array([rel[2, 1] - rel[1, 2], rel[0, 2] - rel[2, 0], rel[1, 0] - rel[0, 1]]) @ ax, 1 + np.trace(rel))
        c, s_ = np.cos(tw * 0.5), np.sin(tw * 0.5)
        K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
        rf = (np.eye(3) + s_ * K + (1 - c) * K @ K) @ rf0
        rot[ua], rot[fa], rot[ha] = ru, rf, rh
        rot["tw" + S] = np.degrees(tw)
        for f in ("f_index", "f_middle", "f_ring", "f_pinky", "thumb"):
            prev = rh
            for k in (1, 2, 3):
                b = "DEF-%s.0%d.%s" % (f, k, S)
                du = U["DEF-%s.0%d.%s" % (f, k + 1, S)][:3, 3] - U[b][:3, 3] if k < 3 else U[b][:3, 1]
                dm = J[b][1] - J[b][0]
                prev = swing(prev @ du, dm) @ prev
                rot[b] = prev
        th, sh, ft, to = ("DEF-%s.%s" % (x, S) for x in ("thigh", "shin", "foot", "toe"))
        rot[th] = swing(dirU(th, sh), dirM(th, sh))
        rot[sh] = swing(rot[th] @ dirU(sh, ft), dirM(sh, ft)) @ rot[th]
        # Bàn chân: chỉ xoay quanh trục đứng, đế giữ phẳng như lúc nghỉ.
        d = dirM(ft, to)
        a = np.arctan2(d[0], d[2])
        rot[ft] = rot[to] = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    G, H = [], []
    for k, nm in enumerate(NAMES):
        M = np.eye(4)
        r = rot.get(nm, np.eye(3))
        M[:3, :3] = r @ REST[k][:3, :3]
        M[:3, 3] = J[nm][0] if nm in J else [0, 0, 0]
        G.append(M)
        L = np.eye(4)
        if PARENT[k] < 0:
            H.append(REST[k].copy())
            continue
        p = PARENT[k]
        L[:3, 3] = G[p][:3, :3].T @ (M[:3, 3] - G[p][:3, 3])
        L[:3, :3] = REST[p][:3, :3].T @ REST[k][:3, :3]
        H.append(H[p] @ L)
    return G, H, rot


# ---------- Animation ----------
ANIMS = {a["name"]: a for a in _G["animations"]}


def pose(name, t, H, motion):
    """Ma trận toàn cục từng xương khi phát animation `name` ở thời điểm t trên bộ xương nghỉ H."""
    loc = []
    for k in range(len(NAMES)):
        loc.append(H[k] if PARENT[k] < 0 else np.linalg.inv(H[PARENT[k]]) @ H[k])
    loc = [m.copy() for m in loc]
    a = ANIMS[name]
    for ch in a["channels"]:
        nd = ch["target"]["node"]
        if nd not in _J:
            continue
        k = _J.index(nd)
        s = a["samplers"][ch["sampler"]]
        T, V = _acc(s["input"])[:, 0], _acc(s["output"])
        i = int(np.clip(np.searchsorted(T, t) - 1, 0, len(T) - 2)) if len(T) > 1 else 0
        w = np.clip((t - T[i]) / (T[i + 1] - T[i]), 0, 1) if len(T) > 1 else 0
        v0, v1 = V[i].astype(float), V[min(i + 1, len(T) - 1)].astype(float)
        if ch["target"]["path"] == "rotation":
            if v0 @ v1 < 0:
                v1 = -v1
            q = v0 * (1 - w) + v1 * w
            loc[k][:3, :3] = quat(q / np.linalg.norm(q))
        elif ch["target"]["path"] == "translation" and NAMES[k] in ("DEF-hips", "root"):
            loc[k][:3, 3] = (v0 * (1 - w) + v1 * w) * (motion if NAMES[k] == "DEF-hips" else 1)
    out = []
    for k in range(len(NAMES)):
        out.append(loc[k] if PARENT[k] < 0 else out[PARENT[k]] @ loc[k])
    return out


def skin(v, W, G, P):
    """LBS: v (n,3) dáng gốc, W (n, len(NAMES)), G buộc, P tư thế."""
    M = np.stack([p @ np.linalg.inv(g) for p, g in zip(P, G)])
    X = np.einsum("nb,bij->nij", W, M)
    return np.einsum("nij,nj->ni", X[:, :3, :3], v) + X[:, :3, 3]
