# Phát triển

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

## Cấu trúc

| File | Việc |
|---|---|
| `scripts/world.gd` | dựng thế giới, chế độ cầm lái / đi bộ, cập bến, lính gác đảo, áp mạn, cửa hàng |
| `scripts/game.gd` | danh mục thuyền, vàng, lưu game |
| `scripts/crew.gd` | thuỷ thủ: vị trí, đường đi giữa các tầng, thuê, nhuệ khí |
| `scripts/navigator.gd` | tìm đường trên biển cho người giữ lái (A*) |
| `scripts/ship_builder.gd` | dựng hình tàu (thân, boong, khoang, cột, dây, buồm) từ bảng thông số |
| `scripts/ship_layout.gd` | bố trí tàu dùng chung cho dựng hình và di chuyển: mặt boong, các tầng, cầu thang, khoang, vách, đường leo, giới hạn camera |
| `scripts/ship.gd`, `cannonball.gd`, `enemy_ai.gd` | tàu, đạn pháo, AI tàu địch |
| `scripts/human.gd` | người: animation, chọn khuôn mặt / tóc / da, thay trang phục lúc đang chơi (`set_outfit`), độ nắm bàn tay, chớp mắt, mấp máy môi, kiếm, súng |
| `scripts/human_outfit.gd` | bảng trang phục: mỗi bộ đồ một mã (kiểu cắt, màu, vải, độ cũ, mũ); quân phục ba nước, ba băng cướp, dân cảng |
| `scripts/human_body.gd` | kho lưới người dựng sẵn (`assets/nguoi/`), bộ xương theo dáng người, vật liệu dùng chung, bảng màu từng người |
| `tools/nguoi/` | bộ công cụ Python dựng người từ dữ liệu CC0: dáng, mặt, tóc, may quần áo, ghép kiểu, xuất cho Godot (thứ tự chạy ở đầu `dung.py`) |
| `scripts/character.gd` | người chơi: đi trên bờ (vật lý), trên boong / khoang / chòi (công thức), leo, đánh, bắn |
| `scripts/fighter.gd` | lính gác và thuỷ thủ do máy điều khiển: tuần tra, phát hiện, đấu kiếm, bắn súng |
| `scripts/island.gd` | địa hình đảo, thị trấn, trại hải tặc, tháp, bụi rậm, rương |
| `scripts/dive_site.gd`, `sealife.gd`, `fish_school.gd`, `shark.gd` | điểm lặn, đàn cá, cá mập |
| `scripts/npc.gd` | dân trên đảo |
| `scripts/hud.gd`, `minimap.gd` | giao diện, hải đồ |
| `scripts/ocean.gd`, `waves.gd`, `shaders/` | mặt biển, sóng, bầu trời, thân tàu, buồm, cờ, lá, cỏ |
| `scripts/mates.gd`, `mate_panel.gd` | thuyền phó: danh sách, sức, mảnh, bảng giao diện |
| `scripts/weapons.gd`, `aim_pose.gd` | danh mục và hình vũ khí, dáng cầm súng hai tay |
| `scripts/arms_rig.gd`, `worn_gear.gd`, `arms_mesh.gd` | chỗ đeo vũ khí (bảng `CARRY` / `GUN_CARRY`: xương + độ lệch), vỏ, bao, dây đeo |
| `scripts/human_act.gd`, `act_pose.gd`, `act_defs.gd` | máy diễn động tác tay theo mốc (IK hai tay chồng lên animation) và bảng các động tác: rút / tra, nạp đạn, mở rương, cạy khoá, nhặt, uống... |
| `scripts/hand_deed.gd`, `chest_act.gd` | việc tay của người chơi (`ch.deed.start(...)`, `ch.deed.pick_lock(...)`), rương có nắp mở |
| `scripts/sword_feel.gd`, `blade_fear.gd` | đà và trọng tâm khi đánh kiếm; dân, lính thấy kiếm trần giữa phố |
| `scripts/tree_mesh.gd`, `grass_field.gd` | cây / dừa / bụi nhìn gần, thảm cỏ quanh camera |
| `scripts/sfx.gd`, `audio/` | âm thanh và nhạc |

Kiểm bố trí tàu (đi tới được mọi khoang của cả 9 thuyền): `godot --headless --path . res://tools/layout_check.tscn` phải in `LAYOUT OK`.

Robot chơi thử ngẫu nhiên (đánh, áp mạn, cập bến, mua bán, săn cá, nhiệm vụ, chết, lưu / tải…), soát các trạng thái luôn phải đúng: `GM_SCENE=soak GM_SEED=1 GM_STEPS=220` (`tools/soak.gd`; chạy `--headless --fixed-fps 20`, muốn thử cả lưu / tải thì đặt `HOME` là thư mục tạm và bỏ `GM_NOSAVE`).

Robot chơi dài theo cốt truyện (~40 phút game, ~4 phút máy): `GM_SCENE=playtest` (`tools/playtest.gd`; chạy `--headless --fixed-fps 30`). Ra khơi, đánh và áp mạn, dò Đảo Rùa, cập Kim Sa / Vọng Hải / Lam Hải, đi bộ đường đất lục địa, Tháp Mỏm Đá, Vòng Đá Ba Gió, trùm, săn, lặn, ngủ, và lưu / nạp lại thật (thoát ra menu, nạp file) khi không có `GM_NOSAVE` (đặt `HOME` là thư mục tạm). Mỗi giây soát: người rơi xuyên đất / bay / kẹt nước, tàu mắc cạn / kẹt, vàng và hàng âm, chết ngoài trận; đếm node (nghi rò rỉ), lỗi SCRIPT ERROR / "previously freed", FPS. Cuối log có `PT BAD` (lỗi) và `PT note` (chỗ robot phải lách). Chạy một phần: `GM_PT_LEGS=start,scout`; gỡ lỗi đường đi bộ: `GM_PT_PROBE="x,z,tx,tz"`.

Kịch bản mới ở 0.54: `quan` (quán rượu, `GM_PART=khop,nguoi,vao,xx,uong,tin,danh,kiem,luu`), `trom` (trộm nhà dân), `hangbien` (hang buôn lậu), `daybien`, `tauhoa` (tàu hoả công, xebec), `canh` (chụp / đo đồ hoạ theo file lệnh `GM_LENH`); `GM_THAT=1` để các kịch bản khác chạy động tác tay thật thay vì xong ngay.

Tàu mới hoặc cảng mới: `GM_SCENE=rabenh GM_SHIP=ngai_bien` (`--headless --fixed-fps 20`, ~9 phút) cho người lái rời từng cảng ra khơi 700 m rồi quay lại cập bến; phải in `RABENH OK`. Hộp đụng đáy của tàu không sâu quá `Ship.HARBOR_DEPTH`, vì cảng nào cũng đào vừa cho Long Vương.

Kịch bản thử: `mauao` (gặp hàng nghìn người mà áo ai vẫn nguyên màu; có cửa sổ + `GM_SHOT` thì chụp trước / sau), `quanh` (soi vật cản quanh một chỗ trên tàu: `GM_SHIP=<tàu> GM_AT=x,y,z`), `dinhthu` (dinh thự, lính canh, đồ hiếm), `nhacam` (máy quay trong nhà), `bao` (khung hình đứng trong bão, có cửa sổ), `truyna` (treo thưởng, tha tàu, chiến lợi phẩm, ván cầu; `GM_PART=muc,bien,bo,chienloi,van`), `trau` (mỗi hạng tàu chịu mấy loạt mạn; `GM_TRAU="bắn>bia:phe:cấp:đạn"`), `kho` (kho vũ khí trong phòng thuyền trưởng, phím 1 / 2, mua ở cảng, giá ở căn cứ; `GM_SHIP=a,b`), `lenh` (từng lệnh trên bờ, phục kích; `GM_PART=boi`: bơi về tàu không xuồng), `trangphuc` (tiệm trang phục: mua, chỉ số, lưu; có `GM_SHOT` thì chụp), `leo` (bám tường), `haguc` (kéo lính khỏi mép, lan can, vào bụi; `GM_PART=mep,man,bui`), `tratron` (nấp rơm, trà trộn, móc túi, nghe lén, bám theo; `GM_PART=rom,pho,dam,tui,nghe,theo`), `noidao` (các nơi mới trên đảo, `GM_AT=<id>` để thử riêng), `dondien` (đồn điền; `GM_PART=dung,chia,kho,chuong,cat,giet,luu`), `doantau` (đoàn tàu chở hàng, `GM_PART=tu` để chờ đoàn tự ra), `diemcao` (điểm quan sát), `hatthuyen` (thuỷ thủ hát), `dongtac` (động tác tay, `GM_PART=kiem,sung,linh,ruong,viec,hoi,khoa,danh,deo,pho`; có cửa sổ + `--fixed-fps 60` + `GM_FILM=<thư mục>` thì chụp mỗi 0,1 s từ nhiều phía), `grapple` (móc câu áp mạn hai chiều; `GM_PART=low,high,raid,near`), `stealth`, `mainland`, `shore`, `seabed`, `charge`, `paint`, `bottles`, `wildlife`, `econ` (vàng / giờ từng nguồn), `swimhull`, `sinkstraight`, `cabin`, `hatchdoor`, `gundeck`, `fxshow` (`GM_FXPART=muzzle|hits|boom|big|ball`), `fxbench`, `nations`, `duel` (robot đấu trùm, `GM_DUEL`), `swivel`, `storm`, `home`, `treasure`, `legends`, `fleet`, `h2`, `h1`, `mates`, `combat` (chế độ chiến đấu + khẩu lệnh), `rowback`, `hire`, `arms` (mọi vũ khí), `handling` (đo cảm giác lái), `ai_sail` (tàu địch tự chạy), `helm_cam`, `gfx` (6 góc máy cố định + FPS để so đồ hoạ; `GM_WX=storm` để xem giông), `course` (người lái đi vòng mọi cảng; chạy `--headless --fixed-fps 20` cho nhanh), `morale`, `surrender`, `fire`, `repair` (vá thân tới 40%), `sailtear` (buồm rách / vá buồm), `gunbreak` (pháo hỏng / sửa pháo), `muskets`, `life`, `guns`, `crew`, `decks`, `gangway`, `sail`, `battle`, `port`, `shop`, `map`, `help`, `deck`, `camp`, `board`, `dive`, `parkour`, `hunt`, `fort`, `crowd`, `ambience`, `weapons`, `economy`, `quest`, `story2` (đi hết hồi 2 cốt truyện, in `STORY2 OK`), `weather`, `perf`, `fps` (đo FPS bốn cảnh nặng), `auto` (cuối `scripts/world.gd`); đặt `GM_SHIP=<id thuyền>` để thử với thuyền khác. Xem riêng từng phần: `tools/showcase.tscn` (tàu), `tools/island_view.tscn` (đảo), `tools/human_view.tscn` (người), `tools/audio_check.tscn` (âm thanh).

Lưu ý khi build: tên file bên trong `.app` phải không dấu. Tên có dấu làm chữ ký báo `sealed resource is missing or invalid`; `tools/build_app.sh` đã xử lý bằng cách ghi tên hiển thị vào `Info.plist` rồi ký lại.
