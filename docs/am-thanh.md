# Âm thanh: tiếng nào dùng ở đâu

Cập nhật 29/12/2026 (AQ4). Code: `scripts/sfx.gd` (phát, chọn biến thể, kênh, bus), `scripts/ambience.gd` (âm nền theo vùng, chọn nhạc),
`scripts/ground_sound.gd` (bước chân theo mặt đất), `scripts/weather.gd` (mưa, gió, sấm). Nguồn và giấy phép: `licenses/audio-SOURCES.md`.
Dựng lại file: `tools/audio_aq4.py`. Kiểm: `GM_SCENE=amthanh`, `GM_SCENE=ambience`, `tools/audio_check.tscn`.

**Chưa ai nghe các file mới bằng tai**: chọn theo mô tả của tác giả và số đo (độ dài, phổ, độ to, đường năng lượng).

## Thêm một tiếng mới

1. Đặt `audio/<tên>.wav` (hoặc `<tên>1..4.wav` cho biến thể), chạy `--import`, thêm tên vào `Sfx.NAMES`, ghi nguồn.
2. Gọi `Sfx.play("<tên>", vị_trí, dB, cao_độ)`. Không có vị trí = tiếng giao diện / ở ngay mình.
3. Tiếng nghe được rất xa hay chỉ ở sát thì ghi vào `Sfx.REF`; không được mất khi trận đông thì ghi vào `Sfx.PRIORITY`.

## Bảng kiểm kê

Cột "Trước": tiếng dùng trước AQ4. "câm" = gọi tên nhưng không có file, hoặc không gọi.

| Việc / cảnh | Trước | Bây giờ |
|---|---|---|
| Pháo mạn | `cannon` 1 bản | `cannon` 4 bản; tàu pháo nặng `cannon_big`; quá 220 m `cannon_far` ục, vang, tới trễ theo 340 m/s |
| Súng xoay trên mạn | `cannon` | `cannon_small` |
| Pháo cối, kho thuốc nổ, thùng thuốc, tàu nổ khi chìm | `cannon` vặn to | `cannon_big` |
| Mở lỗ pháo, vào giữ khẩu pháo | `chest_open` (mở rương) | `gunport` |
| Đạn trúng thân tàu | `hit` 1 bản | `hit` 4 bản, thêm `wood_break` khi tàu gãy |
| Đạn rơi nước, sóng lớn trùm boong | `splash` | `splash_big` 3 bản |
| Người / đồ rơi nước | `splash` | `splash` 3 bản; lao rơi: `splash_small` |
| Đổi mức buồm | chỉ có tiếng hô | `sail_set` ở tàu |
| Buồm phồng khi có gió | câm | `sail` 4 bản, thưa dày theo gió |
| Bẻ bánh lái | câm | `wheel` |
| Thả neo / nhổ neo | chỉ có tiếng hô | `anchor_down` (xích + nước), `anchor_up` (tời) |
| Mái chèo tàu, xuồng, thuyền đổ bộ | câm hoặc `splash` | `oar` |
| Đu dây, ném móc | `sail`, `board` (tàu đâm tàu) | `rope`; móc cắn gỗ `wood_break` |
| Súng ngắn / súng dài | cùng `pistol` | `pistol` 4 bản / `musket` 2 bản |
| Nạp đạn | `footstep2`, `ui`, `reload` vặn cao độ | `load_bite` cắn giấy, `load_pour` rót thuốc, `load_ram` thông nòng, `load_cock` lên cò |
| Chém, đỡ, trúng | 1 bản mỗi tiếng | `sword_swing` 5, `sword_clash` 4, `sword_hit` 3 |
| Rút / tra kiếm | `sword_swing`, `ui` | `sword_draw` |
| Đấm nhau trong quán | `hit` (đạn trúng tàu) | `punch`; bàn ghế vỡ `wood_break` + `clink` |
| Người đau, chết | 1 bản mỗi tiếng | `hurt` 5, `death` 4 |
| Dân la hoảng | `hurt` nâng cao độ | `scream_m`, `scream_f` thu riêng |
| Anh em reo (tiệc rượu, chiếm tàu) | `chest_open`, `coin` | `cheer`, `clink`, `coins_big` |
| Bước chân | `footstep` gỗ ở mọi nơi | `step_wood`, `step_stone`, `step_dirt`, `step_sand`, `step_grass`, `step_snow`, `step_water` |
| Leo tường | `climb` 1 bản | `climb` 3 bản |
| Leo thang, bậc thang hầm | `climb`, `footstep` | `ladder_step` (AQ3 gọi ở chỗ leo thang) |
| Ván cầu trừng phạt | chưa có | `plank_set`, `plank_step` (AQ2 gọi) |
| Bơi, lặn, ngoi lên sắp hết hơi | câm | `swim`, `bubbles`, `gasp` |
| Cửa nhà, cửa phòng trên tàu | `creak`, `chest_open` | `door_open` 3, `door_close` 2 |
| Cạy khoá | `ui`, `reload`, `hit` vặn cao độ | `lock_pick` 3, `lock_open`; gãy que `load_cock` |
| Phá cửa | `board`, `hit` | `door_ram`, `wood_break` |
| Lục tủ, ngăn kéo | `creak` | `drawer` |
| Tiền | `coin` 1 bản | `coin` 4 bản; rương lớn, kho báu `coins_big` |
| Đào kho báu, xới đất | `chest_open`, `footstep3` | `dig` 3 bản |
| Đốt đuốc, lửa bùng (đền, băng, cắt cảnh) | `fire`: **câm, không có file** | `fire` |
| Gõ thùng, đóng nắp rương | `barrel`: **câm, không có file** | `barrel` |
| Cá phát hiện mình, sắp đánh xuồng | `alert` (**tiếng lính địch**) | `fish_alert`: nước cuộn, đàn trầm, trống trầm |
| Cá trúng lao, quẫy | `hit`, `splash` | `harpoon_hit`, `fish_thrash`; đuôi đập `splash_big` |
| Phóng lao | `sword_swing` | `harpoon_throw` |
| Cá voi phun nước, kêu dưới biển | `splash`, câm | `whale_blow`, `whale_call` |
| Thú chết | `hit` (đạn trúng tàu) | `body_fall`, lợn `pig`, dê `goat` |
| Lột thịt, nướng thịt | `chest_open` | `sword_hit` trầm, `fire` |
| Lên sao truy nã | `alert` | `bounty`: trống lệnh, kèn |
| Mở hải đồ, hé mảnh mới | câm | `map_open`, `map_reveal` (AQ5 gọi) |
| Đồ hiếm / huyền thoại, tủ súng | câm | `rare_loot` (AQ1), `armory` (AQ6) |
| Đọc thư, xé tờ truy nã | câm, `ui` | `paper` |
| Phố | âm nền, `bell`, `gull` | thêm `amb_market` ở quảng trường, `dog`, `rooster` rạng sáng, `hen`, `horse`, `church_bell` |
| Quán rượu | tiếng phố vọng | `amb_tavern`, `amb_fire`, `clink`, `laugh`, `cheer`, nhạc riêng |
| Nhà dân | tiếng phố vọng | `amb_fire`, mưa trên mái `amb_rain_in`, tiếng ngoài lọc ục |
| Khoang tàu khi mưa / bão | mưa to như ngoài boong | mưa, gió, sóng, tiếng ngoài đi qua bộ lọc; `amb_rain_in`, `amb_rough` nhỏ |
| Biển động | sóng to hơn 4 dB | thêm `amb_rough` theo sức bão |
| Bến cảng | sóng chung | `amb_harbor`: nước vỗ mạn thuyền neo |
| Hang buôn lậu | sóng chung | `amb_cave`: nước nhỏ giọt |

Vẫn dùng chung hoặc còn câm: lính máy nạp đạn (câm, tránh ồn), bước chân lính và dân (câm), vượn và cá sấu kêu (chưa có bản thu CC0 hợp),
đóng rương, cột đá xoay trong đền (`creak`).

## Nhạc

Mỗi tình huống một nhóm, xáo thứ tự, không phát lại ngay bài vừa xong. Hai bài gối nhau 0,6 đến 4 giây.

| Nhóm | Khi nào | Bài | Nghỉ giữa hai bài |
|---|---|---|---|
| (menu) | Màn hình chính | `music_main` The Buccaneer's Haul | lặp |
| sea | Đi biển | `music_sea` The Great Sea, `2` Voyage of Discovery, `3` Three Sheets To The Wind, `4` Into the Wilds, `music_shanty` (ban ngày) | 35–80 s |
| storm | Bão trên 0,55 | Stormfront | 20–40 s |
| combat | Có địch đe doạ | Hunted, Five Armies, Legionnaire | không |
| board | Đang áp mạn | Clenched Teeth | lặp |
| climax | Tàu mình dưới 35% máu, mình dưới 30%, hoặc ba tàu địch trong 350 m | Fate and Fortune | lặp, giữ ít nhất 14 s |
| boss | Chiến hạm huyền thoại, tàu tướng trong 500 m | The Kraken's Pursuit | lặp, giữ ít nhất 14 s |
| victory | Hết trận mà có tàu bị hạ / chiếm | Jubilee, 42 giây đầu | một lần |
| stealth | Trong nhà người ta; khom người gần lính trong 40 m | Hidden Agenda, Mysterioso March | 12–30 s |
| town / tavern / island / dive | theo vùng | `music_town`, Minstrel Guild / Rum 'n' the Barrel / `music_island` / `music_dive` | 8–100 s |

Vừa hết trận (không có nhạc thắng) hoặc hết nhạc thắng thì im 10 đến 20 giây cho nghe sóng.

## Trộn âm

- File cân sẵn theo nhóm (RMS của 100 ms to nhất / đỉnh): lớn −9 / −1 dB, vừa −12 / −3, nhỏ −16,5 / −5, bước chân −21 / −7.
  Âm nền −20 đến −28 LUFS; nhạc −14 (cao trào) đến −20 LUFS (rón rén).
- Nhỏ dần theo khoảng cách: mất 20·log10(1 + d / ref) dB, `ref` theo từng tiếng (pháo 90 m, tiếng kêu 16 m, bước chân 7 m).
- 32 kênh. Một tiếng chồng tối đa 6 kênh; hết kênh thì cướp kênh ưu tiên thấp nhất. Tổng có bộ ghìm đỉnh −0,5 dB ở Master.
- Bus: `Ngoai` → `SFX` → Master (có bộ lọc thông thấp khi trong nhà, trong khoang, dưới nước); `Nhac` → `Music` → Master (lùi 8 dB khi có tiếng báo hiệu).
  Thanh Nhạc / Hiệu ứng trong Cài đặt chỉnh `Music` và `SFX`, nên vẫn đúng.
