#!/usr/bin/env python3
"""Tranh sơn dầu treo trong nhà dân (ROADMAP AM2): ảnh Open Access (CC0) của The Metropolitan Museum of Art.

Chạy:  python3 -I tools/fetch_house_paintings.py     rồi Godot --import, tools/house_textures.py --import-flags, --import lần nữa
Lấy ảnh cỡ web, cắt giữa về tỉ lệ khung tranh (0.53 x 0.40 m), thu về 512 px, ghi assets/house/tex/tex_tranh_<i>_a.jpg.
Bảo tàng báo tác phẩm không còn thuộc phạm vi công cộng thì dừng, không lấy.
"""
import json
import os
import re
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "build", "tai", "house_tranh")
OUT = os.path.join(ROOT, "assets", "house", "tex")
API = "https://collectionapi.metmuseum.org/public/collection/v1/objects/%d"
IDS = [435842, 437587, 437549, 436555, 436652, 435673, 436596, 816519]
ASPECT = 0.53 / 0.40


def curl(url, path):
    # Máy chủ ảnh chuyển hướng sang images2.metmuseum.org: đi theo, chỉ https, và địa chỉ cuối phải vẫn là của bảo tàng.
    r = subprocess.run(["curl", "-sfL", "--proto-redir", "=https", "--max-redirs", "3", "-A", "asset-fetch/1.0", "--max-time", "90",
                        "--retry", "3", "-o", path, "-w", "%{url_effective}", url], check=True, capture_output=True, text=True)
    if not re.match(r"https://[a-z0-9.-]+\.metmuseum\.org/", r.stdout):
        raise SystemExit("chuyển hướng ra ngoài: " + r.stdout[:120])


def main():
    os.makedirs(RAW, exist_ok=True)
    for i, oid in enumerate(IDS):
        meta = os.path.join(RAW, "%d.json" % oid)
        curl(API % oid, meta)
        with open(meta, encoding="utf-8") as f:
            d = json.load(f)
        url = d.get("primaryImageSmall", "")
        if d.get("isPublicDomain") is not True or not url.startswith("https://images.metmuseum.org/"):
            raise SystemExit("%d: không phải CC0 hoặc địa chỉ ảnh lạ" % oid)
        raw = os.path.join(RAW, "%d.jpg" % oid)
        curl(url, raw)
        with open(raw, "rb") as f:
            if f.read(3) != b"\xff\xd8\xff":
                raise SystemExit("%d: không phải JPEG" % oid)
        info = subprocess.run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", raw], check=True, capture_output=True, text=True).stdout
        w, h = (int(re.search(k + r": (\d+)", info).group(1)) for k in ("pixelWidth", "pixelHeight"))
        # Bỏ 3% mép (viền khung, mép vải) rồi cắt về đúng tỉ lệ.
        cw, ch = w * 0.94, h * 0.94
        cw, ch = min(cw, ch * ASPECT), min(ch, cw / ASPECT)
        dst = os.path.join(OUT, "tex_tranh_%d_a.jpg" % i)
        subprocess.run(["sips", "-c", str(int(ch)), str(int(cw)), raw, "--out", dst], check=True, capture_output=True)
        subprocess.run(["sips", "-z", "384", "512", "-s", "format", "jpeg", "-s", "formatOptions", "86", dst], check=True, capture_output=True)
        print("| tranh_%d | %s, %s (%s) | https://www.metmuseum.org/art/collection/search/%d |" % (i, d["artistDisplayName"], d["title"], d["objectDate"], oid))


main()
