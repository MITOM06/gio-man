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
