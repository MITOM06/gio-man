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

# Ảnh và đồ vật của tàu (`assets/ship/`, AJ4)

Cũng từ **Poly Haven**, **CC0 1.0**, tải ngày 2026-12-27 bằng `tools/ship_assets.py` (file thô ở `build/tai/tau/`, không vào git),
xử lý và đóng gói bằng `tools/ship_assets.gd`. Dùng qua `scripts/ship_builder.gd` (vật liệu), `scripts/ship_props.gd` (đồ vật).

| File trong repo | Tài nguyên gốc | Trang |
|---|---|---|
| board_* (8 hàng ván vỏ) | weathered_brown_planks, brown_planks_03 | https://polyhaven.com/a/weathered_brown_planks , https://polyhaven.com/a/brown_planks_03 |
| deck_* (8 hàng ván boong) | weathered_brown_planks, brown_planks_03 | như trên |
| spar_* (cột, xà) | rough_wood | https://polyhaven.com/a/rough_wood |
| masks.png (sơn tróc, gỉ, hà) | wood_peeling_paint_weathered, rust_coarse_01; kênh hà vẽ bằng code | https://polyhaven.com/a/wood_peeling_paint_weathered , https://polyhaven.com/a/rust_coarse_01 |
| canvas_* (vải buồm) | rough_linen | https://polyhaven.com/a/rough_linen |
| iron_* (gang, sắt rèn) | rusty_metal_04 | https://polyhaven.com/a/rusty_metal_04 |
| props.res, props_* | wine_barrel_01, wooden_barrels_01, wooden_crate_01, wooden_crate_02, wooden_bucket_01, wooden_bucket_02, wooden_lantern_01, wicker_basket_01, wooden_bowl_01, lion_head (giảm lưới); rương, dây cuộn, lưới, bao, sọ, xương, chai dựng bằng code | https://polyhaven.com/a/wine_barrel_01 (các tên khác: thay đuôi địa chỉ) |
