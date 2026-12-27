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
## Đồ nội thất nhà dân (`assets/house/`, ROADMAP AM2, tải 2026-12-27)

Mô hình và ảnh 1K của Poly Haven, **CC0 1.0**. Tải bằng `tools/fetch_house_assets.py` (kiểm md5 theo danh mục của họ), ảnh thu nhỏ
bằng `tools/house_textures.py` (đồ nhỏ 512 px), lưới giảm bằng `tools/house_models.gd` (bộ LOD của Godot) rồi ghi thành `.res`.
Trang của mỗi món: `https://polyhaven.com/a/<tên gốc>`.

| File trong repo | Tài nguyên gốc |
|---|---|
| bed_gothic, cabinet_gothic, commode | GothicBed_01, GothicCabinet_01, GothicCommode_01 |
| armchair, chair_green, sofa, rocker | ArmChair_01, GreenChair_01, Sofa_01, Rockingchair_01 |
| console, nightstand_dark, table_low | ClassicConsole_01, ClassicNightstand_01, WoodenTable_01 |
| clock_tall, hutch, mirror | vintage_grandfather_clock_01, vintage_cabinet_01, ornate_mirror_01 |
| chair_carved, cupboard_low | gallinera_chair, gallinera_table |
| frame_a, frame_b, bust | fancy_picture_frame_01, fancy_picture_frame_02, marble_bust_01 |
| table_round, side_table, stool | round_wooden_table_01, side_table_tall_01, wooden_stool_01 |
| settle, cabinet_white, dresser_blue, chair_blue, nightstand_blue, shelf_red, stool_white, table_blue | painted_wooden_bench, _cabinet, _cabinet_02, _chair_02, _nightstand, _shelves, _stool, _table |
| shelf_worn, spinning_wheel | wooden_bookshelf_worn, spinning_wheel_01 |
| candle_one, candle_three, candle_big, candle_wood, lantern | brass_candleholders (3 món), wooden_candlestick, wooden_lantern_01 |
| goblet, pan, pot_tall, pot_low, plate_wood | brass_goblets, brass_pan_01, brass_pot_01, brass_pot_02, carved_wooden_plate |
| vase_white, jar_white, vase_blue | ceramic_vase_01, ceramic_vase_02, antique_ceramic_vase_01 |
| teapot, cup, plate_china, sugar | tea_set_01 (tách món) |
| chest_iron, chest_wood, barrel_wine | treasure_chest, wooden_crate_01, wine_barrel_01 |
| basket, basket_tall, bucket, tub | wicker_basket_01, wicker_basket_02, wooden_bucket_01, wooden_bucket_02 |
| spoon, board, watch, bread, apple, onion | wooden_spoon, wooden_cutting_board, vintage_pocket_watch, croissant, food_apple_01, yellow_onion |
| tex/tex_* | worn_planks, old_wooden_floor_02, herringbone_parquet, terracotta_floor_tiles, rough_linen, quatrefoil_jacquard_fabric, floral_jacquard, dark_paneled_wood, beige_wall_001 |

## Tranh treo trong nhà dân (`assets/house/tex/tex_tranh_*`, ROADMAP AM2, tải 2026-12-27)

Ảnh Open Access của **The Metropolitan Museum of Art**, **CC0 1.0** (https://www.metmuseum.org/about-the-met/policies-and-documents/open-access),
tải bằng `tools/fetch_house_paintings.py` (script kiểm `isPublicDomain` của từng bức), cắt về 4:3 và thu còn 512 px.

| File trong repo | Tác phẩm | Trang |
|---|---|---|
| tranh_0 | Jan van de Cappelle, A State Yacht and Other Craft in Calm Water (ca. 1660) | https://www.metmuseum.org/art/collection/search/435842 |
| tranh_1 | Salomon van Ruysdael, Marine (1650) | https://www.metmuseum.org/art/collection/search/437587 |
| tranh_2 | Jacob van Ruisdael, Wheat Fields (ca. 1670) | https://www.metmuseum.org/art/collection/search/437549 |
| tranh_3 | Jan van Goyen, Sandy Road with a Farmhouse (1627) | https://www.metmuseum.org/art/collection/search/436555 |
| tranh_4 | Meyndert Hobbema, Entrance to a Village (ca. 1665) | https://www.metmuseum.org/art/collection/search/436652 |
| tranh_5 | Henri Joseph van Blarenberghe, The Outer Harbor of Brest (1773) | https://www.metmuseum.org/art/collection/search/435673 |
| tranh_6 | Francesco Guardi, Venice from the Bacino di San Marco (ca. 1765–75) | https://www.metmuseum.org/art/collection/search/436596 |
| tranh_7 | Panfilo Nuvolone, Still Life of Grapes and Peaches (ca. 1617) | https://www.metmuseum.org/art/collection/search/816519 |

# Ảnh và đồ vật của tàu (`assets/ship/`, AJ4)

Cũng từ **Poly Haven**, **CC0 1.0**, tải ngày 2026-12-27 bằng `tools/ship_assets.py` (file thô ở `build/tai/tau/`, không vào git),
xử lý và đóng gói bằng `tools/ship_assets.gd`. Dùng qua `scripts/ship_builder.gd` (vật liệu), `scripts/ship_props.gd` (đồ vật).

| File trong repo | Tài nguyên gốc | Trang |
|---|---|---|
| board_* (8 hàng ván vỏ) | weathered_brown_planks | https://polyhaven.com/a/weathered_brown_planks |
| deck_* (8 hàng ván boong) | brown_planks_03 | https://polyhaven.com/a/brown_planks_03 |
| spar_* (cột, xà) | rough_wood | https://polyhaven.com/a/rough_wood |
| masks.png (sơn tróc, gỉ, hà) | wood_peeling_paint_weathered, rusty_metal_04; kênh hà vẽ bằng code | https://polyhaven.com/a/wood_peeling_paint_weathered , https://polyhaven.com/a/rusty_metal_04 |
| canvas_* (vải buồm) | rough_linen | https://polyhaven.com/a/rough_linen |
| iron_* (gang, sắt rèn) | rust_coarse_01 | https://polyhaven.com/a/rust_coarse_01 |
| props.res, props_* | wine_barrel_01, wooden_barrels_01, wooden_crate_01, wooden_crate_02, wooden_bucket_01, wooden_bucket_02, wooden_lantern_01, wicker_basket_01, wooden_bowl_01, lion_head (giảm lưới); rương, dây cuộn, lưới, bao, sọ, xương, chai dựng bằng code | https://polyhaven.com/a/wine_barrel_01 (các tên khác: thay đuôi địa chỉ) |
