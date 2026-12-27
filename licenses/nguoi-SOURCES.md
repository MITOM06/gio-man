# Nguồn hình người (`assets/nguoi/`, AK1)

Mọi thứ dưới đây theo giấy phép **CC0 1.0** (văn bản: `licenses/CC0-1.0.txt`). Tải ngày 2026-12-27 bằng `tools/nguoi/tai.py`,
dựng lại bằng mã của mình trong `tools/nguoi/` (Python + numpy). **Không dùng dòng mã nào của MPFB / MakeHuman** (GPL / AGPL).

## MakeHuman (https://static.makehumancommunity.org)

| Dùng cho | Gói | Ghi chú |
|---|---|---|
| Thân, khuôn mặt, dáng người, trọng số xương | `src/mpfb/data` của https://github.com/makehumancommunity/mpfb2 (3dobjs, targets, rigs, mesh_metadata) | phần dữ liệu là CC0, phần mã GPL không tải về repo |
| Da | `makehuman_system_assets/skins`, `skins01` (callharvey3d_midtoned_female, toigo_light_skin_female_freckles), `skins02` (mindfront_skin_male_african_middleage, toigo_light_skin_male_freckles) | gộp thành `anh/da.jpg`, `anh/da_nm.png` |
| Mắt, lông mày, lông mi | `makehuman_system_assets` | `anh/mat.png`, `anh/mat_na.png` |
| Tóc | `makehuman_system_assets/hair`, `hair01` (cortu_shaggy_green_hair, cortu_short_messy_hair, culturalibre_hair_02, elvs_french_braid_variation, elvs_reverse_french_braid_bun, elvs_unkempt_french_braid, rehmanpolanski_hair_bun_brown, sonntag78_junglebook_hair) | `anh/toc.png`, `dau/` |
| Râu | `bodyparts05` (grinsegold_beard_sigmund_wip, rehmanpolanski_beard_viking, rehmanpolanski_moustache_viking, wdg_scruffy_beard) | `anh/toc.png`, `dau/` |
| Giày thấp | `makehuman_system_assets/clothes/shoes01` | nằm trong `than/` |
| Ủng | `shoes01/culturalibre_male_boots` (ghi CC0; dựng lại từ bản gốc của Roachburn) | nằm trong `than/` |

Quần áo, mũ, đai, cúc, cầu vai: **tự may bằng mã** (`tools/nguoi/do.py`, `phu.py`), không lấy từ gói nào. Script tải thêm vài gói
không dùng tới (dress01, suits01, shirts01, pants01, skirts01, hats01, underwear04, eyebrows01, eyelashes01); trong `shoes01` có một
món CC-BY (culturalibre_heroine_boots_4), không dùng.

Gói lấy từ https://files.makehumancommunity.org/asset_packs/ (bản `*_cc0.zip`; từng món ghi "license": "CC0" trong file `packs/*.json`).

## Poly Haven (https://polyhaven.com/license): `anh/vai.png`

Bản 1K, gộp thành một ảnh nhiều lớp: rough_linen, hessian_230, denim_fabric, denim_fabric_03, caban, brown_leather,
fabric_leather_01, fabric_leather_02, velour_velvet, poly_wool_herringbone, cotton_jersey, wool_boucle, curly_teddy_natural,
leather_white, fabric_pattern_07, book_pattern, dirty_carpet, quatrefoil_jacquard_fabric, gingham_check
(danh sách tải về; lớp nào dùng ảnh nào xem `tools/nguoi/anh.py`). Trang mỗi ảnh: `https://polyhaven.com/a/<tên>`.
