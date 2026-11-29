# Tàu nhiều tầng (đợt 1/4) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Đi bộ bằng cầu thang xuống từng tầng (góc nhìn sau lưng, không chuyển góc nhìn), số tầng và khoang theo cỡ tàu, thân tàu cao và to hơn.

**Architecture:** Giữ di chuyển bằng công thức. `ShipLayout` là nguồn duy nhất cho tầng, cầu thang, khoang, vách; `ShipBuilder` dựng hình theo nó; `character.gd` đi theo `ShipLayout.walk`.

**Tech Stack:** Godot 4.7, GDScript. Không thêm asset ngoài.

**Spec (Khang duyệt trong chat 29/11, phương án B "khoang có công dụng"):**

| Tàu (id) | L | B | F (mạn nổi) | D | decks |
|---|---|---|---|---|---|
| thuyen_chai | 18 | 6.0 | 3.2 | 2.0 | 1 |
| en_bien | 25 | 6.8 | 3.3 | 2.2 | 1 |
| hai_yen | 26 | 7.2 | 3.4 | 2.4 | 1 |
| song_bac | 32 | 8.8 | 4.0 | 3.2 | 2 |
| manh_ho | 38 | 10.0 | 4.6 | 3.6 | 2 |
| bao_tap | 42 | 10.4 | 5.0 | 3.8 | 2 |
| than_phong | 48 | 11.8 | 6.0 | 4.6 | 3 |
| hoang_long | 54 | 14.0 | 7.0 | 5.4 | 3 |
| long_vuong | 64 | 16.0 | 8.5 | 6.0 | 4 |

Khoang (mũi → đuôi), tầng 1 ngay dưới boong:

| decks | tầng 1 | tầng 2 | tầng 3 | tầng 4 |
|---|---|---|---|---|
| 1 | ngủ · kho (kèm lồng giam) · cabin | | | |
| 2 | ngủ · bếp · cabin | thuốc súng · kho · giam | | |
| 3 | pháo · cabin | ngủ · bếp · giam | thuốc súng · kho | |
| 4 | pháo · cabin | pháo · bếp | ngủ · giam | thuốc súng · kho |

Công dụng chạy ở đợt này: kho (xem sức chứa, số giữ nguyên), cabin (ngủ 8 giờ + lưu). Phòng ngủ, thuốc súng, bếp, giam: đợt 2–4.

## Global Constraints

- `DECK_H = 2.8` (sàn tới sàn). Sàn tầng i = `F - 2.8*i`.
- Không đổi `id` tàu, số pháo (`guns`), số muzzle, định dạng save.
- Chỉ tàu người chơi đi xuống được (tàu khác: miệng cầu thang chặn).
- Thuỷ thủ / lính vẫn chỉ ở boong chính (đợt 2 mới xuống tầng).
- Chữ trong game tiếng Việt; không thêm asset ngoài.
- `ShipBuilder.profile/deck_y/half_breadth/plan` giữ chữ ký (shader biển chép `plan`).

## Review Focus

1. Đi chéo vào hông cầu thang / đứng ở mép miệng hầm: không lọt sàn, không nhảy tầng.
2. Camera ở tầng dưới: không xuyên vỏ tàu / trần, không thấy nước biển trong khoang.
3. Đang áp mạn mà người chơi ở dưới: địch không chém xuyên sàn.
4. Save cũ đang sở hữu tàu: mở lên không lỗi, tàu mới đúng cỡ.
5. Tàu mạn cao cập cảng: xuống cầu tàu không mất máu, lên lại được.

---

### Task 1: Bố trí tầng trong `ShipLayout` + bảng tàu mới

**Files:** Modify `scripts/ship_layout.gd`, `scripts/game.gd` (SHIPS), `scripts/ship_builder.gd` (`profile`: thêm `n`, ngưỡng boong mũi `L >= 29`). Create `tools/layout_check.gd`, `tools/layout_check.tscn`.

**Produces:** `level_y(p,i)`, `stairs(p) -> [{i,x0,x1,z_top,z_bot}]`, `rooms(p) -> [{level,z0,z1,kind}]`, `walls(p) -> [{level,z,door}]`, `deck_of(p,pos) -> int`, `walk(p,deck_obstacles,hold_obstacles,from,d,below_ok) -> Vector3`, `inside(p,deck,point) -> bool`, `hold_entry(p)`.

- [ ] Viết `layout_check`: với cả 9 tàu, loang (BFS bước 0,25 m) bằng `walk` từ cạnh miệng cầu thang; đòi: tới được mọi tầng `0..n`, mọi khoang; từ tầng sâu nhất về được boong; không bước nào đổi cao quá 0,6 m; không điểm nào ra ngoài thân. In `LAYOUT OK` / `LAYOUT FAIL <tàu>: <lý do>`.
- [ ] Chạy, thấy FAIL.
- [ ] Viết API + bảng tàu; chạy lại thấy `LAYOUT OK`.
- [ ] Commit.

### Task 2: Dựng hình trong `ShipBuilder`

**Files:** Modify `scripts/ship_builder.gd` (`_build_hull` khoét miệng cầu thang, `_build_deck` thành giếng thang có lan can, `_build_guns` pháo dưới theo tầng pháo, `_build_hold` vòng lặp theo tầng: sàn, vách lót, xà, cầu thang, vách khoang, đồ đạc, đèn, `obstacles_hold` thêm khoá `level`), `scripts/ship.gd` (chỉ hiện `Hold` khi camera gần), `scripts/dive_site.gd` (xác tàu giữ kích thước cũ).

- [ ] `layout_check` đọc `obstacles_hold` thật từ `ShipBuilder.build`, vẫn `LAYOUT OK`.
- [ ] Chụp `tools/showcase.tscn` và từng tầng; xem ảnh.
- [ ] Commit.

### Task 3: Nhân vật và camera

**Files:** Modify `scripts/character.gd` (`_move_ship` dùng `walk`, `level` = deck/hold theo `deck_of`, camera sau lưng bị kẹp bởi `inside`, bỏ góc nhìn thứ nhất), `scripts/fighter.gd` (không nhắm mục tiêu lệch cao > 2 m), `scripts/world.gd` (bỏ F xuống/lên khoang, che nước khi người chơi trên tàu mình, tên khoang, F ngủ / kiểm kho, `_deck_spot` né giếng thang, `cam_dist`).

- [ ] Sửa kịch bản `auto`: đi xuống tầng sâu nhất bằng phím (in `BELOW <n>/<n>`) rồi đi lên (`UP deck`).
- [ ] `GM_SCENE=auto` in `AUTO OK`, không `SCRIPT ERROR`; thử thêm `GM_SHIP=long_vuong`.
- [ ] Commit.

### Task 4: Thang mạn ở cảng

**Files:** Modify `scripts/world.gd`, `scripts/character.gd` (kind `"gangway"`).

- [ ] Tàu `F >= 4` cập cảng thì thả thang từ mép cầu tàu lên lan can; `[F]` leo xuống / leo lên; nhổ neo thì cất.
- [ ] Kịch bản `auto` / ảnh: xuống cầu tàu đầy máu. Commit.

### Task 5: Chốt

- [ ] README (điều khiển, khoang, bảng tàu), ROADMAP (giai đoạn E: đợt 1–4), bản 0.8.0.
- [ ] Ảnh các tầng, `GM_SCENE=perf` so mốc.
- [ ] `tools/build_app.sh install` (chỉ khi app đang đóng), push. **Không** đăng release mới khi chưa hỏi.
