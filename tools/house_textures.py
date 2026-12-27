#!/usr/bin/env python3
"""Bước 1 của đồ nội thất (AM2): chép ảnh từ build/tai/house/ sang assets/house/tex/, thu nhỏ và nén lại bằng sips.

Chạy:  python3 -I tools/house_textures.py        (sau tools/fetch_house_assets.py)
Rồi:   Godot --import, python3 -I tools/house_textures.py --import-flags, Godot --import lần nữa,
       cuối cùng tools/house_models.gd dựng lưới đã giảm vào assets/house/.
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "build", "tai", "house")
OUT = os.path.join(ROOT, "assets", "house", "tex")
# Đồ nhỏ cầm tay: ảnh 512. Còn lại 1024.
SMALL = """brass_goblets brass_pan_01 brass_pot_02 carved_wooden_plate ceramic_vase_01 ceramic_vase_02
tea_set_01 wooden_candlestick wooden_spoon wooden_cutting_board vintage_pocket_watch croissant food_apple_01
yellow_onion wicker_basket_01 wicker_basket_02 wooden_lantern_01 wooden_stool_01 antique_ceramic_vase_01
brass_candleholders brass_pot_01 dutch_ship_medium wooden_stool_02""".split()
KIND = {"diff": "a", "nor_gl": "n", "arm": "o"}


def sips(src, dst, size, q):
    subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", str(q), "-Z", str(size), src, "--out", dst],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def copy():
    os.makedirs(OUT, exist_ok=True)
    for d in sorted(os.listdir(RAW)):
        base = os.path.join(RAW, d)
        if d.startswith("tex_"):
            for n, k in (("albedo", "a"), ("normal", "n"), ("orm", "o")):
                sips(os.path.join(base, n + ".jpg"), os.path.join(OUT, d + "_" + k + ".jpg"), 512 if k == "o" else 1024, 82)
            continue
        tdir = os.path.join(base, "textures")
        for f in sorted(os.listdir(tdir)):
            stem = f.rsplit(".", 1)[0]
            if stem.endswith("_1k"):
                stem = stem[:-3]
            for tail, k in KIND.items():
                if stem.endswith("_" + tail):
                    if "flame" in stem or "glass" in stem:
                        break
                    size = 512 if d in SMALL else 1024
                    if k == "o":
                        size = 512
                    sips(os.path.join(tdir, f), os.path.join(OUT, stem[: -len(tail) - 1] + "_" + k + ".jpg"), size, 82)
                    break
            else:
                print("bo qua", f)


def flags():
    n = 0
    for f in sorted(os.listdir(OUT)):
        if not f.endswith(".jpg.import"):
            continue
        p = os.path.join(OUT, f)
        s = open(p, encoding="utf-8").read()
        t = s.replace("compress/mode=0", "compress/mode=2").replace("mipmaps/generate=false", "mipmaps/generate=true")
        t = t.replace("detect_3d/compress_to=1", "detect_3d/compress_to=0")
        if f.endswith("_n.jpg.import"):
            t = t.replace("compress/normal_map=0", "compress/normal_map=1")
        if t != s:
            open(p, "w", encoding="utf-8").write(t)
            n += 1
    print("sua", n)


if "--import-flags" in sys.argv:
    flags()
else:
    copy()
