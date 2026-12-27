"""Tải mô hình / texture CC0 của Poly Haven cho cây, đá, đất (ROADMAP AJ2) vào build/tai/ (git bỏ qua).
Dùng: python3 -I tools/nature/fetch.py <thư mục tải> [mã tài nguyên ...]
Bỏ trống mã = tải hết danh sách. Mỗi tài nguyên một thư mục; đã có thì bỏ qua."""
import json, os, sys, urllib.request

UA = {"User-Agent": "asset-fetch/1.0"}
# mã -> độ phân giải texture đi kèm mô hình
MODELS = {
    "tree_small_02": "2k", "island_tree_01": "2k", "island_tree_02": "2k", "jacaranda_tree": "2k",
    "fir_tree_01": "2k", "pine_sapling_medium": "2k", "pachira_aquatica_01": "2k",
    "didelta_spinosa": "2k", "searsia_lucida": "2k", "searsia_burchellii": "2k", "othonna_cerarioides": "2k",
    "shrub_01": "1k", "shrub_02": "2k", "shrub_03": "1k", "shrub_04": "2k", "shrub_sorrel_01": "1k",
    "fern_02": "2k", "nettle_plant": "1k", "weed_plant_02": "1k", "anthurium_botany_01": "1k",
    "calathea_orbifolia_01": "1k", "periwinkle_plant": "1k", "dandelion_01": "1k", "celandine_01": "1k",
    "flower_gazania": "1k", "grass_bermuda_01": "2k", "grass_medium_01": "2k", "grass_medium_02": "2k",
    "namaqualand_boulder_02": "2k", "namaqualand_boulder_03": "2k", "namaqualand_boulder_04": "2k",
    "namaqualand_boulder_05": "2k", "namaqualand_boulder_06": "2k", "boulder_01": "2k",
    "rock_moss_set_01": "2k", "rock_moss_set_02": "2k", "coast_rocks_05": "2k", "coast_land_rocks_02": "2k",
    "coast_land_rocks_03": "2k", "coastal_cliff_02": "4k", "coastal_cliff_04": "4k", "namaqualand_cliff_01": "2k",
    "namaqualand_cliff_02": "4k", "rock_face_01": "2k", "rock_face_02": "2k", "sand_rocks_small_01": "2k",
    "dead_tree_trunk_02": "1k", "tree_stump_01": "1k", "tree_stump_02": "1k", "dry_branches_medium_01": "1k",
}
TEXTURES = {t: "2k" for t in ("sandy_gravel", "coast_sand_01", "damp_beach_sand", "ganges_river_pebbles", "forrest_ground_01",
    "leafy_grass", "forest_leaves_04", "forest_leaves_03", "rock_face_03", "rock_face_04", "aerial_rocks_04", "aerial_rocks_02", "rocks_ground_02", "dirt_floor",
    "snow_02", "dark_rock", "palm_tree_bark", "palm_bark", "aerial_grass_rock", "bark_willow", "grass_path_2")}


def get(url, path=None):
    r = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120)
    if path is None:
        return json.load(r)
    tmp = path + ".part"
    with open(tmp, "wb") as f:
        while True:
            b = r.read(1 << 20)
            if not b:
                break
            f.write(b)
    os.replace(tmp, path)


def model(i, res, root):
    d = os.path.join(root, i)
    os.makedirs(os.path.join(d, "textures"), exist_ok=True)
    al = get("https://api.polyhaven.com/files/" + i)
    f = al["gltf"][res]["gltf"]
    todo = [(f["url"], os.path.join(d, i + ".gltf"), f["size"])]
    # Ảnh độ trong suốt của lá để riêng (glTF không kèm): lưu thành alpha_<phần>.<đuôi>
    for k in al:
        if k.lower().endswith("alpha"):
            e = al[k][res].get("png") or al[k][res]["jpg"]
            todo.append((e["url"], os.path.join(d, "alpha_" + k.lower().replace("_alpha", "").replace("alpha", "all") + os.path.splitext(e["url"])[1]), e["size"]))
    todo += [(x["url"], os.path.join(d, n), x["size"]) for n, x in f["include"].items()]
    for url, p, size in todo:
        assert os.path.realpath(p).startswith(os.path.realpath(d))
        os.makedirs(os.path.dirname(p), exist_ok=True)
        if not (os.path.exists(p) and os.path.getsize(p) == size):
            get(url, p)


def texture(i, res, root):
    d = os.path.join(root, "tex_" + i)
    os.makedirs(d, exist_ok=True)
    f = get("https://api.polyhaven.com/files/" + i)
    for k, short in (("Diffuse", "diff"), ("nor_gl", "nor"), ("arm", "arm"), ("Displacement", "disp"), ("Rough", "rough"), ("AO", "ao")):
        if k in f and (k not in ("Rough", "AO") or "arm" not in f):
            e = f[k][res].get("jpg") or f[k][res]["png"]
            p = os.path.join(d, short + os.path.splitext(e["url"])[1])
            if not (os.path.exists(p) and os.path.getsize(p) == e["size"]):
                get(e["url"], p)


if __name__ == "__main__":
    root = sys.argv[1]
    ids = sys.argv[2:] or list(TEXTURES) + list(MODELS)
    for i in ids:
        try:
            if i in TEXTURES:
                texture(i, TEXTURES[i], root)
            if i in MODELS:
                model(i, MODELS[i], root)
            print("xong", i, flush=True)
        except Exception as e:
            print("LỖI", i, repr(e), flush=True)
