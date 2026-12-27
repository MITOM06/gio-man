#!/usr/bin/env python3
"""Tải dữ liệu thô để dựng người (AK1): MakeHuman (CC0) và vải của Poly Haven (CC0) về build/tai/nguoi/.

Dùng: python3 -I tools/nguoi/tai.py [mh] [goi] [vai]     (không tham số = tất cả)
- mh:  src/mpfb/data của makehumancommunity/mpfb2 (chỉ DỮ LIỆU CC0, không lấy code GPL)
- goi: các gói "asset pack" ghi CC0 của static.makehumancommunity.org (da, mắt, tóc, râu, giày, áo)
- vai: texture vải / da thuộc 1K của Poly Haven
Mỗi gói một thư mục riêng; đã có thì bỏ qua.
"""
import io, json, os, sys, tarfile, urllib.request, zipfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "build", "tai", "nguoi")
UA = {"User-Agent": "asset-fetch/1.0"}
MPFB = "https://codeload.github.com/makehumancommunity/mpfb2/tar.gz/refs/heads/master"
PACK = "https://files.makehumancommunity.org/asset_packs/%s/%s_cc0.zip"
PACKS = ["makehuman_system_assets", "skins01", "skins02", "bodyparts05", "eyebrows01", "eyelashes01", "shoes01",
         "suits01", "dress01", "shirts01", "pants01", "skirts01", "hats01", "hair01", "underwear04"]
VAI = ["rough_linen", "hessian_230", "denim_fabric", "denim_fabric_03", "caban", "brown_leather", "fabric_leather_01",
       "fabric_leather_02", "velour_velvet", "poly_wool_herringbone", "cotton_jersey", "wool_boucle", "curly_teddy_natural",
       "leather_white", "fabric_pattern_07", "book_pattern", "dirty_carpet", "quatrefoil_jacquard_fabric", "gingham_check"]


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=600) as r:
        return r.read()


def mh():
    d = os.path.join(OUT, "mpfb_data")
    if os.path.isdir(d):
        return
    tar = tarfile.open(fileobj=io.BytesIO(get(MPFB)), mode="r:gz")
    n = 0
    for m in tar.getmembers():
        k = m.name.find("/src/mpfb/data/")
        if k < 0 or not m.isfile() or ".." in m.name:
            continue
        rel = m.name[k + len("/src/mpfb/data/"):]
        if not rel.startswith(("3dobjs/", "targets/", "rigs/standard/", "mesh_metadata/")) or rel.endswith(".png"):
            continue
        p = os.path.join(d, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "wb").write(tar.extractfile(m).read())
        n += 1
    print("mpfb_data", n, "file")


def goi():
    for p in PACKS:
        d = os.path.join(OUT, "goi", p)
        if os.path.isdir(d):
            continue
        z = zipfile.ZipFile(io.BytesIO(get(PACK % (p, p))))
        os.makedirs(d)
        for m in z.infolist():
            if m.is_dir() or ".." in m.filename or m.filename.startswith("/"):
                continue
            q = os.path.join(d, m.filename)
            os.makedirs(os.path.dirname(q), exist_ok=True)
            open(q, "wb").write(z.read(m))
        print(p, len(z.infolist()), "file", flush=True)


def vai():
    have = json.loads(get("https://api.polyhaven.com/assets?t=textures"))
    for a in VAI:
        d = os.path.join(OUT, "vai", a)
        if os.path.isdir(d):
            continue
        if a not in have:
            print("không có", a)
            continue
        f = json.loads(get("https://api.polyhaven.com/files/" + a))
        os.makedirs(d)
        for k in ("Diffuse", "nor_gl", "Rough", "Displacement", "AO"):
            try:
                u = f[k]["1k"]["jpg"]["url"]
            except KeyError:
                continue
            open(os.path.join(d, k + ".jpg"), "wb").write(get(u))
        print("vải", a, flush=True)


if __name__ == "__main__":
    what = sys.argv[1:] or ["mh", "goi", "vai"]
    for w in what:
        {"mh": mh, "goi": goi, "vai": vai}[w]()
