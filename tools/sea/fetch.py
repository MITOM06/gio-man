"""Tải mô hình / texture CC0 của Poly Haven cho đáy biển (ROADMAP AM3) vào build/tai/ (git bỏ qua).
Dùng: python3 -I tools/sea/fetch.py <thư mục tải> [mã ...]      (dùng lại hàm tải của tools/nature/fetch.py)"""
import importlib.util, os, sys

MODELS = {i: "1k" for i in ("lambis_shell", "treasure_chest", "cannon_01", "marble_bust_01", "wine_barrel_01", "wooden_crate_01",
    "wooden_crate_02", "wooden_barrels_01", "ceramic_pot", "planter_pot_clay", "horse_head", "horse_statue_01", "gothic_statue")}
TEXTURES = {i: "1k" for i in ("coral_fort_wall_01", "coral_fort_wall_02", "coral_stone_wall", "coral_mud_01", "coral_ground_02", "coral_gravel",
    "mossy_rock", "coast_sand_rocks_02", "aerial_beach_01", "low_tide_rocks", "moss_wood")}

if __name__ == "__main__":
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nature", "fetch.py")
    sp = importlib.util.spec_from_file_location("nature_fetch", p)
    nf = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(nf)
    root = sys.argv[1]
    for i in sys.argv[2:] or list(TEXTURES) + list(MODELS):
        try:
            if i in TEXTURES:
                nf.texture(i, TEXTURES[i], root)
            if i in MODELS:
                nf.model(i, MODELS[i], root)
            print("xong", i, flush=True)
        except Exception as e:
            print("LỖI", i, repr(e), flush=True)
