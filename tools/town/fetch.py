"""Tải chất liệu / mô hình CC0 của Poly Haven cho nhà cửa, mặt phố, đồ vật (ROADMAP AJ3) vào build/tai/ (git bỏ qua).
Dùng: python3 -I tools/town/fetch.py build/tai [mã ...]     Bỏ trống mã = tải hết. Đã có thì bỏ qua."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nature"))
import fetch as F
from concurrent.futures import ThreadPoolExecutor

TEX = """white_plaster_02 white_rough_plaster peeling_painted_wall painted_plaster_wall wall_bricks_plaster red_brick_plaster_patch_02
church_bricks_03 medieval_red_brick coral_stone_wall medieval_blocks_05 castle_wall_slates sandstone_blocks_05 rock_tile_floor
clay_roof_tiles_02 roof_09 ceramic_roof_01 roof_slates_02 reed_roof_03 rough_wood wood_planks_grey distressed_painted_planks
brown_planks_05 cobblestone_floor_04 cobblestone_floor_08 cobblestone_large_01 gravel_road rocky_trail brown_mud_dry muddy_tracks rough_linen hessian_230 thatch_roof_angled bark_brown_02""".split()
MOD = """wine_barrel_01 wooden_crate_01 wooden_crate_02 wooden_bucket_01 wooden_bucket_02 wicker_basket_01 wooden_lantern_01 WoodenTable_01
wooden_table_02 wooden_stool_01 wooden_stool_02 painted_wooden_bench rusted_spade_01 picke_dirty_01 hatchet cannon_01 stone_fire_pit planter_pot_clay
ceramic_pot treasure_chest planter_box_01 food_apple_01 food_lime_01 lemon sweet_potato yellow_onion food_pomegranate_01 bananas
handsaw_wood cross_pein_hammer bench_vice_01 modular_wooden_pier large_castle_door""".split()

if __name__ == "__main__":
    root = sys.argv[1]
    want = sys.argv[2:] or TEX + MOD

    def one(i):
        try:
            if i in TEX:
                F.texture(i, "2k", root)
            else:
                F.model(i, "1k", root)
            return "xong " + i
        except Exception as e:
            return "LỖI %s %r" % (i, e)

    with ThreadPoolExecutor(6) as ex:
        for r in ex.map(one, want):
            print(r, flush=True)
