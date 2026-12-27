#!/usr/bin/env python3
"""Tải đồ nội thất và vải, ván sàn (Poly Haven, CC0) cho ruột nhà dân (ROADMAP AM2).

Chạy:  python3 -I tools/fetch_house_assets.py
File thô nằm ở build/tai/house/<id>/ (không vào git); kiểm md5 theo danh mục của Poly Haven.
Xong thì chạy tools/house_models.gd (Godot, --script) để giảm lưới và ghi vào assets/house/.
"""
import hashlib
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "build", "tai", "house")
UA = "asset-fetch/1.0"

MODELS = """GothicBed_01 GothicCabinet_01 GothicCommode_01 ArmChair_01 GreenChair_01 ClassicConsole_01
ClassicNightstand_01 Sofa_01 vintage_grandfather_clock_01 vintage_cabinet_01 Rockingchair_01 gallinera_chair
gallinera_table fancy_picture_frame_01 fancy_picture_frame_02 ornate_mirror_01 round_wooden_table_01
painted_wooden_bench painted_wooden_cabinet painted_wooden_cabinet_02 painted_wooden_chair_02
painted_wooden_nightstand painted_wooden_shelves painted_wooden_stool painted_wooden_table wooden_stool_01
WoodenTable_01 wooden_bookshelf_worn side_table_tall_01 spinning_wheel_01 marble_bust_01 brass_candleholders
brass_goblets brass_pan_01 brass_pot_01 brass_pot_02 carved_wooden_plate ceramic_vase_01 ceramic_vase_02
antique_ceramic_vase_01 tea_set_01 treasure_chest wooden_crate_01 wine_barrel_01 wicker_basket_01 wicker_basket_02
wooden_bucket_01 wooden_bucket_02 wooden_candlestick wooden_lantern_01 wooden_spoon wooden_cutting_board
vintage_pocket_watch croissant food_apple_01 yellow_onion""".split()
TEXTURES = """worn_planks old_wooden_floor_02 herringbone_parquet terracotta_floor_tiles rough_linen
quatrefoil_jacquard_fabric floral_jacquard dark_paneled_wood beige_wall_001""".split()


def curl(url, path=None):
    cmd = ["curl", "-sf", "-A", UA, "--max-time", "180", "--retry", "3", url]
    if path:
        subprocess.run(cmd + ["-o", path], check=True)
        return None
    return subprocess.run(cmd, check=True, capture_output=True).stdout


def take(url, md5, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path) and hashlib.md5(open(path, "rb").read()).hexdigest() == md5:
        return
    curl(url, path)
    got = hashlib.md5(open(path, "rb").read()).hexdigest()
    if got != md5:
        sys.exit("md5 sai: " + path)


def safe(base, rel):
    """Tên file trong danh mục là dữ liệu bên ngoài: không cho trỏ ra khỏi thư mục của gói."""
    p = os.path.normpath(os.path.join(base, rel))
    if not p.startswith(base + os.sep):
        sys.exit("đường dẫn lạ: " + rel)
    return p


def main():
    for i in MODELS:
        d = json.loads(curl("https://api.polyhaven.com/files/" + i))
        g = d["gltf"]["1k"]["gltf"]
        base = os.path.join(OUT, i)
        take(g["url"], g["md5"], safe(base, i + ".gltf"))
        for rel, f in g["include"].items():
            take(f["url"], f["md5"], safe(base, rel))
        print("model", i, flush=True)
    for i in TEXTURES:
        d = json.loads(curl("https://api.polyhaven.com/files/" + i))
        base = os.path.join(OUT, "tex_" + i)
        for key, name in (("Diffuse", "albedo"), ("nor_gl", "normal"), ("arm", "orm")):
            f = d[key]["1k"]["jpg"]
            take(f["url"], f["md5"], safe(base, name + ".jpg"))
        print("tex", i, flush=True)


main()
