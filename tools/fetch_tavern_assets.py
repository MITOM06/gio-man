#!/usr/bin/env python3
"""Tải gỗ, gạch, vữa và mô hình cho quán rượu (Poly Haven, CC0; ROADMAP AN4).

Chạy:  python3 -I tools/fetch_tavern_assets.py
Mô hình thô: build/tai/house/<id>/ (không vào git): chạy tiếp tools/house_textures.py, --import, --import-flags, --import,
rồi tools/house_models.gd với ONLY=ship_model,stool_log.
Ảnh gỗ, gạch, vữa: bản thô ở build/tai/tavern/, nén lại vào assets/tavern/tex/ kèm .import (nén VRAM, có mipmap).
"""
import hashlib
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "build", "tai", "house")
TEX = os.path.join(ROOT, "assets", "tavern", "tex")
TMP = os.path.join(ROOT, "build", "tai", "tavern")
UA = "asset-fetch/1.0"
MODELS = ["dutch_ship_medium", "wooden_stool_02"]
TEXTURES = """wood_table_worn rough_wood medieval_red_brick red_brick_plaster_patch_02 rough_plaster_brick_04
plastered_wall_03 old_wood_floor weathered_brown_planks""".split()
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://%s"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=%d
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=0
"""


def curl(url, path=None):
    cmd = ["curl", "-sf", "-A", UA, "--max-time", "240", "--retry", "3", url]
    if path:
        subprocess.run(cmd + ["-o", path], check=True)
        return None
    return subprocess.run(cmd, check=True, capture_output=True).stdout


def take(url, md5, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path) and hashlib.md5(open(path, "rb").read()).hexdigest() == md5:
        return
    curl(url, path)
    if hashlib.md5(open(path, "rb").read()).hexdigest() != md5:
        sys.exit("md5 sai: " + path)


def safe(base, rel):
    """Tên file trong danh mục là dữ liệu bên ngoài: không cho trỏ ra khỏi thư mục của gói."""
    p = os.path.normpath(os.path.join(base, rel))
    if not p.startswith(base + os.sep):
        sys.exit("đường dẫn lạ: " + rel)
    return p


def note(path, normal):
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w") as f:
            f.write(IMPORT % (os.path.relpath(path, ROOT), 1 if normal else 0))


def main():
    for i in MODELS:
        d = json.loads(curl("https://api.polyhaven.com/files/" + i))
        g = d["gltf"]["1k"]["gltf"]
        base = os.path.join(RAW, i)
        take(g["url"], g["md5"], safe(base, i + ".gltf"))
        for rel, f in g["include"].items():
            take(f["url"], f["md5"], safe(base, rel))
        print("model", i, sorted(g["include"]), flush=True)
    for i in TEXTURES:
        d = json.loads(curl("https://api.polyhaven.com/files/" + i))
        for key, end in (("Diffuse", "a"), ("nor_gl", "n"), ("arm", "o")):
            f = d[key]["1k"]["jpg"]
            src = os.path.join(TMP, "%s_%s.jpg" % (i, end))
            take(f["url"], f["md5"], src)
            p = os.path.join(TEX, "%s_%s.jpg" % (i, end))
            os.makedirs(TEX, exist_ok=True)
            subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "82", "-Z", "512" if end == "o" else "1024", src, "--out", p],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            note(p, end == "n")
        print("tex", i, flush=True)


main()
