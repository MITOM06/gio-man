#!/usr/bin/env python3
"""Tải nguyên liệu CC0 của Poly Haven cho tàu (AJ4): ảnh gỗ, vải, gỉ và đồ vật trên boong.
Dùng: python3 -I tools/ship_assets.py   (chỉ thư viện chuẩn; có rồi thì bỏ qua)
File thô nằm ở build/tai/tau/<tên>/ (git bỏ qua). Sau đó chạy tools/ship_assets.gd để cắt, gộp, giảm lưới vào assets/ship/.
"""
import hashlib, json, os, pathlib, sys, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "tai" / "tau"
API = "https://api.polyhaven.com/files/"
UA = {"User-Agent": "asset-fetch/1.0"}

# tên: (độ nét, [bản đồ])
TEXTURES = {
    "weathered_brown_planks": ("4k", ["Diffuse", "nor_gl", "Rough"]),      # ván vỏ, vách, rương hòm
    "brown_planks_03": ("4k", ["Diffuse", "nor_gl", "Rough"]),             # ván boong bạc nắng
    "rough_wood": ("2k", ["Diffuse", "nor_gl", "Rough"]),                  # cột buồm, xà, trụ
    "wood_peeling_paint_weathered": ("2k", ["Diffuse"]),                   # mặt nạ sơn tróc
    "rusty_metal_04": ("2k", ["Diffuse"]),                                 # mặt nạ gỉ
    "rust_coarse_01": ("1k", ["Diffuse", "nor_gl"]),                       # sắt gỉ
    "rough_linen": ("1k", ["Diffuse", "nor_gl"]),                          # vải bố
}
MODELS = ["wine_barrel_01", "wooden_barrels_01", "wooden_crate_01", "wooden_crate_02", "wooden_bucket_01",
          "wooden_bucket_02", "wooden_lantern_01", "wicker_basket_01",
          "wooden_bowl_01", "lion_head"]


def get(url: str) -> bytes:
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        return r.read()


def save(e: dict, path: pathlib.Path) -> None:
    if path.exists() and hashlib.md5(path.read_bytes()).hexdigest() == e.get("md5"):
        return
    data = get(e["url"])
    if e.get("md5") and hashlib.md5(data).hexdigest() != e["md5"]:
        sys.exit("sai md5: " + e["url"])
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    print("%8d KB  %s" % (len(data) // 1024, path.relative_to(ROOT)))


def main() -> None:
    for name, (res, maps) in TEXTURES.items():
        files = json.loads(get(API + name))
        for m in maps:
            key = m if m in files else next((k for k in files if k.lower() == m.lower()), None)
            if key is None:
                sys.exit("không có bản đồ %s của %s: %s" % (m, name, list(files)))
            save(files[key][res]["jpg"], OUT / name / (m.lower() + ".jpg"))
    for name in MODELS:
        g = json.loads(get(API + name))["gltf"]["1k"]["gltf"]
        d = OUT / name
        save(g, d / (name + ".gltf"))
        for rel, e in g["include"].items():
            if ".." in rel or rel.startswith("/"):
                sys.exit("đường dẫn lạ trong gói: " + rel)
            save(e, d / rel)


if __name__ == "__main__":
    main()
