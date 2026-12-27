# Nguồn texture (`assets/polyhaven/`)

Từ **Poly Haven** (https://polyhaven.com), giấy phép **CC0 1.0** (https://polyhaven.com/license; văn bản: `licenses/CC0-1.0.txt`).
Tải ngày 2026-11-29, bản 1K JPG. File `*_detail.jpg` đã chỉnh từ ảnh màu gốc (đưa độ sáng trung bình về một mức
để nhân với màu của game); `*_normal.jpg` là normal map OpenGL lưu lại.

| File trong repo | Tài nguyên gốc | Trang |
|---|---|---|
| hull_* | weathered_brown_planks | https://polyhaven.com/a/weathered_brown_planks |
| deck_* | weathered_planks | https://polyhaven.com/a/weathered_planks |
| sand_* | coast_sand_01 | https://polyhaven.com/a/coast_sand_01 |
| grass_* | leafy_grass | https://polyhaven.com/a/leafy_grass |
| rock_* | rock_face_03 | https://polyhaven.com/a/rock_face_03 |

## Vật liệu công trình (ROADMAP O4b, tải 2026-12-14)

Bản 1K JPG, mỗi bộ 3 file: `*_albedo.jpg` (ảnh màu "Diffuse", giữ màu gốc), `*_normal.jpg` (normal map OpenGL "nor_gl"),
`*_orm.jpg` (ảnh "arm": AO / độ nhám / kim loại, thu về 512 px). Đã nén lại JPG (sips) cho repo nhẹ.
Dùng qua `GeoKit.mat()` (`scripts/geo_kit.gd`) và `shaders/building_material.gdshaderinc`.

| File trong repo | Tài nguyên gốc | Cỡ thật | Trang |
|---|---|---|---|
| plaster_* | white_rough_plaster | 1 m | https://polyhaven.com/a/white_rough_plaster |
| brick_* | medieval_red_brick | 2 m | https://polyhaven.com/a/medieval_red_brick |
| roof_tile_* | clay_roof_tiles_02 | 2,5 m | https://polyhaven.com/a/clay_roof_tiles_02 |
| dirt_* | dirt_floor | 2,07 m | https://polyhaven.com/a/dirt_floor |
| stone_paving_* | rock_tile_floor | 1,96 m | https://polyhaven.com/a/rock_tile_floor |
| stone_wall_* | japanese_stone_wall | 1,9 m | https://polyhaven.com/a/japanese_stone_wall |
| stone_old_* | rustic_stone_wall | 1,52 m | https://polyhaven.com/a/rustic_stone_wall |
| thatch_* | thatch_roof_angled | 0,54 m | https://polyhaven.com/a/thatch_roof_angled |

## Thiên nhiên (ROADMAP AJ2, tải 2026-12-27)

Đất, đá, cây cỏ trong `assets/nature/`. Tải bằng `tools/nature/fetch.py` vào `build/tai/` (không commit), rồi các script trong
`tools/nature/` gói lại: thu nhỏ, gộp màu + độ cao, nướng lá thành tấm, giảm lưới.

Lớp mặt đất `assets/nature/ground/<lớp>_c.webp` (màu, alpha = độ cao) và `<lớp>_n.jpg` (pháp tuyến x, y, độ nhám), gói bằng `ground.py`:

| Lớp | Tài nguyên gốc | Trang |
|---|---|---|
| sand | sandy_gravel | https://polyhaven.com/a/sandy_gravel |
| pebble | ganges_river_pebbles | https://polyhaven.com/a/ganges_river_pebbles |
| grass | forrest_ground_01 | https://polyhaven.com/a/forrest_ground_01 |
| litter | forest_leaves_04 | https://polyhaven.com/a/forest_leaves_04 |
| rock | rock_face_03 | https://polyhaven.com/a/rock_face_03 |
| mossrock | aerial_rocks_04 | https://polyhaven.com/a/aerial_rocks_04 |
| scree | rocks_ground_02 | https://polyhaven.com/a/rocks_ground_02 |
| dirt | dirt_floor | https://polyhaven.com/a/dirt_floor |
| snow | snow_02 | https://polyhaven.com/a/snow_02 |
| lava | dark_rock | https://polyhaven.com/a/dark_rock |

Cây, bụi, dừa `assets/nature/trees/` (`tree.py`, `palm.py`), thảm thực vật `assets/nature/cover/` (`cover.py`), đá `assets/nature/rocks/` (`rock.py`):

| File trong repo | Tài nguyên gốc (https://polyhaven.com/a/<tên>) |
|---|---|
| la_rong, la_nghieng, la_tron, phuong | island_tree_01, island_tree_02, tree_small_02, jacaranda_tree |
| linh_sam_a/b, thong_a/b | fir_tree_01, pine_sapling_medium |
| bui_a, bui_b, bui_d | searsia_burchellii, searsia_lucida, othonna_cerarioides |
| dua_a/b/c, dua_* | hình dựng bằng code (`palm.py`); vỏ: palm_tree_bark; gân lá: grass_medium_02 |
| tham_c | grass_medium_01, grass_medium_02, grass_bermuda_01, fern_02, calathea_orbifolia_01, celandine_01, periwinkle_plant, flower_gazania, dandelion_01, nettle_plant, weed_plant_02 |
| tham_duong_xi_*, tham_la_to, tham_mon, tham_canh_* | fern_02, calathea_orbifolia_01, anthurium_botany_01, dry_branches_medium_01 |
| tham_ngo, tham_lua | hình dựng bằng code (`crop.py`); phiến lá: grass_medium_02 |
| da_lon_a/b/e/f, da_cao_*, da_nho_*, da_tho_* | rock_moss_set_01, rock_moss_set_02 |
| da_lon_c, da_lon_d | namaqualand_boulder_03, namaqualand_boulder_04 |
| da_vach_a/b/c | coastal_cliff_02, namaqualand_cliff_02, namaqualand_cliff_01 |
| da_bo_a/b | coast_land_rocks_02, coast_rocks_05 |
| da_goc_a/b, da_khuc | tree_stump_01, tree_stump_02, dead_tree_trunk_02 |

## Đáy biển (ROADMAP AM3, tải 2026-12-27)

Đồ trong `assets/sea/`. Tải bằng `tools/sea/fetch.py` vào `build/tai/` (không commit), gói bằng `tools/sea/tex.py` (texture),
`tools/sea/relic.py` (vật chìm), rồi `tools/sea/build_res.gd` (lưới + LOD + khối va chạm).

| File trong repo | Tài nguyên gốc (https://polyhaven.com/a/<tên>) |
|---|---|
| tuong_c/n | coral_stone_wall |
| go_c/n | moss_wood |
| phu_c/n (lớp rong rêu, hà bám) | coral_fort_wall_02, mossy_rock |
| vun_c/n (vụn san hô, sỏi) | coral_mud_01 |
| v_phao, v_nong | cannon_01 |
| v_ruong, v_ruong_mo | treasure_chest |
| v_thung, v_thung_vo | wine_barrel_01, wooden_barrels_01 |
| v_hom_a, v_hom_b | wooden_crate_01, wooden_crate_02 |
| v_chum, v_binh | ceramic_pot, planter_pot_clay |
| v_ban, v_ngua, v_vua | marble_bust_01, horse_statue_01, gothic_statue |
| v_oc | lambis_shell |

San hô, bọt biển, hải quỳ, cỏ biển, tảo, sao biển, nhím (`coral.py`), đá ngầm, vòm, hang (`rockform.py`), cột, tường, neo, sườn tàu,
chuông lặn (`relic.py`), vân nắng và gân cát (`tex.py`) là hình dựng bằng code của dự án, không lấy từ nguồn nào.
