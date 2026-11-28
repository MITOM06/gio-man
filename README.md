# Gió Mặn

Game cướp biển thế giới mở, 3D, chạy native trên macOS (Apple Silicon). Dựng bằng **Godot 4.7** + GDScript, code 100% do AI viết.

Bản hiện tại: **0.4.0** — leo trèo tự do, lên / sang tàu bằng động tác; 0.3: bơi lặn, 5 điểm lặn xác tàu đắm, cá, cá mập; trước đó (0.2) thêm nhân vật người thật, tàu chi tiết, đi trên boong, leo cột buồm, khoang dưới, lén lút, đấu kiếm, súng lục, trại hải tặc, tháp quan sát, áp mạn.

## Chơi

Mở `/Applications/Gió Mặn.app`. Dữ liệu lưu ở `~/Library/Application Support/GioMan/save.json` (xoá file này để chơi lại từ đầu).

| Cầm lái | |
|---|---|
| W / S | thêm buồm / hạ buồm (3 mức) |
| A / D | bẻ lái |
| Chuột, lăn chuột | xoay góc nhìn, gần / xa |
| Chuột trái, Q / E | bắn pháo mạn đang nhìn / mạn trái / mạn phải |
| F | cập cầu tàu (ở cảng) hoặc thả neo (gần bãi biển); bạn đứng lên boong rồi tự nhảy xuống |
| R | rời bánh lái, đi lại trên boong |
| G | áp mạn tàu địch đã mất hơn nửa thân tàu và đang ở sát |

| Đi bộ (trên bờ và trên boong) | |
|---|---|
| W A S D, Shift, Space | chạy, nước rút, nhảy |
| C | cúi lén; cúi trong bụi rậm thì lính gần như không thấy |
| Chuột trái | chém; đứng sau lưng lính chưa phát hiện thì thành hạ gục lén |
| Q (giữ) | đỡ đòn kiếm từ phía trước |
| Space khi đang cầm kiếm và di chuyển | lăn né |
| Chuột phải (giữ) + chuột trái | ngắm và bắn súng kíp (nạp lại 2,6 giây) |
| F | nói chuyện, mở rương, hạ gục lén, cầm lái, xuống khoang, leo dây / leo thang tháp |

| Leo trèo và lên xuống tàu (không dịch chuyển, đều là động tác) | |
|---|---|
| Giữ Shift + W lao vào tường nhà, vách đá, đá lớn | bám vào leo; W A S D leo lên / xuống / ngang |
| Space + W khi đang leo | bật người lên cao hơn |
| Space / C khi đang leo | nhảy ra khỏi tường / buông tay |
| Leo tới mép (mái nhà, đỉnh đá, lan can tàu) | tự đu người qua mép đứng lên trên |
| Nhảy hoặc rơi trúng tường | chụp lấy tường mà bám |
| Ra sát lan can, hướng ra ngoài + Space | nhảy qua lan can: sang tàu địch khi áp mạn, sang cầu tàu, hoặc xuống biển |
| Bơi hoặc chạy (từ cầu tàu) vào mạn tàu | bám mạn trèo lên, tới lan can thì đu qua lên boong |
| Rơi trúng boong tàu | đáp xuống boong |

| Dưới nước | |
|---|---|
| Lội ra chỗ sâu, hoặc nhảy qua lan can tàu | xuống biển (từ chòi quan sát: Space để lao xuống) |
| W A S D, Shift | bơi, bơi nhanh |
| C (giữ) / Space (giữ) | lặn xuống / ngoi lên; khi đã chìm, W bơi theo đúng hướng nhìn |
| Chuột trái | chém (cá mập) |
| F | mở rương dưới đáy |

Chung: `M` hải đồ, `H` bảng điều khiển, `Esc` tạm dừng.

## Có gì

- **Biển:** rộng khoảng 6,4 km, 8 đảo; 3 đảo có cảng. Hải tặc (cờ đen) tấn công khi thấy, tàu buôn (cờ xanh) bị bắn thì chạy.
- **6 loại thuyền** mua ở thợ đóng tàu, dựng bằng code: thân có nẹp, lỗ pháo, cầu thang, thang dây, chòi quan sát, khoang dưới có hàng hoá và khoang thuyền trưởng. Thông số ở `scripts/game.gd`.
- **Trên tàu:** thuỷ thủ đứng trên boong; đi lại, cầm lái, leo dây lên chòi quan sát, xuống khoang (góc nhìn thứ nhất). Lên / xuống / sang tàu đều bằng động tác: nhảy qua lan can, bám mạn trèo lên.
- **Leo trèo tự do:** tường nhà, mái ngói, vách đá, đá lớn, cột; tới mép thì đu qua. Dáng leo tay chân dựng bằng code (IK) trên khung xương sẵn có, động tác đu qua mép lấy từ Quaternius UAL2 (CC0).
- **Trên bờ:** thị trấn cảng có nhà, chợ, dân; đảo hoang có trại hải tặc canh rương, tháp quan sát (leo lên thì bản đồ nhỏ hiện rương và lính), bụi rậm ẩn nấp.
- **Dưới nước:** bơi và lặn ở bất cứ đâu, hơi thở 45 giây. 5 điểm lặn giữa biển (xác tàu đắm, rương, ngọc trai, đàn cá, cá mập) hiện trên hải đồ khi tàu đi ngang qua; cá bơi quanh bờ các đảo.
- **Lính gác:** có tầm nhìn hình nón và nghe tiếng chân; dấu `?` đầy dần thành `!` là bị phát hiện, cả trại sẽ kéo tới. Cùng lúc tối đa 2 tên ra đòn. Vài tên có súng.
- **Áp mạn:** hai tàu khoá vào nhau, bạn và thuỷ thủ nhảy sang đánh; hạ hết thuỷ thủ địch thì được vàng gấp 2,5 lần so với đánh chìm và vá được 25% thân tàu.
- **Chết:** tàu chìm thì dạt về cảng đã ghé gần nhất, mất 20% vàng; gục trên bờ hoặc khi áp mạn thì về lại tàu, mất 10% vàng.

## Chưa có

- Chưa chạy trên tường, chưa nhảy từ mái này sang mái kia có trợ lực, chưa đu dây sang tàu.
- Nhiệm vụ, cốt truyện, buôn hàng, ngày đêm, gió ảnh hưởng tốc độ.
- Thuỷ thủ địch chỉ xuất hiện trên boong khi áp mạn.

## Phát triển

```bash
godot --path . --editor            # mở editor (không bắt buộc)
godot --path .                     # chạy thẳng từ source
tools/build_app.sh install         # xuất .app, ký lại, cài đè vào /Applications
```

Kiểm thử tự động (không cần bấm gì):

```bash
GM_NOSAVE=1 GM_SCENE=auto tools/run.sh 150 /tmp/auto.log --headless   # chạy lướt mọi luồng, in "AUTO OK"
GM_NOSAVE=1 GM_SCENE=battle GM_SHOT=/tmp/b.png tools/run.sh 45 /tmp/b.log -w --resolution 1600x900
```

### Cấu trúc

| File | Việc |
|---|---|
| `scripts/world.gd` | dựng thế giới, chế độ cầm lái / đi bộ, cập bến, lính gác đảo, áp mạn, cửa hàng |
| `scripts/game.gd` | danh mục thuyền, vàng, lưu game |
| `scripts/ship_builder.gd` | dựng hình tàu (thân, boong, khoang, cột, dây, buồm) từ bảng thông số |
| `scripts/ship_layout.gd` | bố trí boong dùng chung cho dựng hình và di chuyển: mặt boong, cầu thang, miệng hầm, đường leo |
| `scripts/ship.gd`, `cannonball.gd`, `enemy_ai.gd` | tàu, đạn pháo, AI tàu địch |
| `scripts/human.gd` | người: model + animation, sơn quần áo theo khớp xương, mũ, kiếm, súng |
| `scripts/character.gd` | người chơi: đi trên bờ (vật lý), trên boong / khoang / chòi (công thức), leo, đánh, bắn |
| `scripts/fighter.gd` | lính gác và thuỷ thủ do máy điều khiển: tuần tra, phát hiện, đấu kiếm, bắn súng |
| `scripts/island.gd` | địa hình đảo, thị trấn, trại hải tặc, tháp, bụi rậm, rương |
| `scripts/dive_site.gd`, `sealife.gd`, `fish_school.gd`, `shark.gd` | điểm lặn, đàn cá, cá mập |
| `scripts/npc.gd` | dân trên đảo |
| `scripts/hud.gd`, `minimap.gd` | giao diện, hải đồ |
| `scripts/ocean.gd`, `waves.gd`, `shaders/` | mặt biển, sóng, buồm, cờ |
| `scripts/sfx.gd`, `audio/` | âm thanh và nhạc |

Kịch bản thử: `sail`, `battle`, `port`, `shop`, `map`, `help`, `deck`, `camp`, `board`, `dive`, `parkour`, `auto` (cuối `scripts/world.gd`); đặt `GM_SHIP=<id thuyền>` để thử với thuyền khác. Xem riêng từng phần: `tools/showcase.tscn` (tàu), `tools/island_view.tscn` (đảo), `tools/human_view.tscn` (người), `tools/audio_check.tscn` (âm thanh).

Lưu ý khi build: tên file bên trong `.app` phải không dấu. Tên có dấu làm chữ ký báo `sealed resource is missing or invalid`; `tools/build_app.sh` đã xử lý bằng cách ghi tên hiển thị vào `Info.plist` rồi ký lại.

## Asset bên ngoài (đều CC0, file giấy phép trong `licenses/`)

- Người và animation: **Quaternius Universal Animation Library** và **Universal Animation Library 2** (bản Standard).
- Nhà trong thị trấn: **Quaternius Medieval Village MegaKit**.
- Cây, đá, lều, rào, sạp chợ: **Kenney Nature Kit**, **Kenney Survival Kit**.
- Thùng, rương, tháp, xuồng, cờ: **Kenney Pirate Kit**.
- Âm thanh và nhạc: OpenGameArt (CC0) và Kenney; từng file ghi ở `licenses/audio-SOURCES.md`.

Thân tàu, cột buồm, dây, khoang, địa hình đảo và mặt biển sinh bằng code trong repo này. Thư mục `assets/kaykit/` (nhân vật đầu to của bản 0.1) không còn dùng.
