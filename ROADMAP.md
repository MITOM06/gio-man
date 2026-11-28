# Lộ trình Gió Mặn

Chủ dự án muốn AI làm liên tục, tự chuyển sang việc kế tiếp. Mỗi phiên: đọc file này, làm mục **đầu tiên chưa xong**, kiểm chứng (kịch bản `GM_SCENE=auto` in `AUTO OK`, ảnh chụp từng cảnh mới), build `tools/build_app.sh install`, commit (chỉ `git add` đúng file của việc đó) + push, rồi đánh dấu `[x]` ở đây trong cùng commit.

Nguyên tắc: game gốc (không dùng tên / nhân vật / asset của AC hay The Pirate); asset bên ngoài chỉ CC0, ghi vào `licenses/`; ưu tiên tài nguyên miễn phí có sẵn hơn tự dựng; tiếng Việt trong game.

## Giai đoạn A — khắc phục điểm yếu (đang làm)
- [x] Leo trèo tự do, lên / sang tàu bằng động tác (0.4)
- [x] Đu dây khi áp mạn, chạy lên tường, nhảy xa, leo mũi / đuôi tàu, ngắm pháo bằng tay
- [ ] Ghép việc của 4 agent: phong cách hình ảnh, sinh vật biển, nhiệm vụ + ngày đêm, ngắm súng khi chạy → kiểm thử, build, commit 0.5

## Giai đoạn B — mở rộng bản đồ và tài nguyên
- [ ] Bản đồ lớn gấp đôi (bán kính ~5 km), 16 đảo: thêm 2 cảng mới, đảo rừng rậm có phế tích, đảo núi lửa có dung nham phát sáng, đảo pháo đài, bãi đá ngầm, đảo nhỏ có hang
- [ ] Pháo đài trên biển: bắn sập tháp pháo từ tàu rồi đổ bộ hạ chỉ huy để chiếm; chiếm xong thành điểm an toàn, mở hợp đồng mới
- [x] Thời tiết: mưa, giông bão (sóng lớn, gió mạnh, tầm nhìn thấp), sương mù sáng sớm
- [x] Thêm loại tàu địch (tàu chiến lớn, tàu tuần tra nhanh, đội tàu hộ tống) và thêm thuyền mua được (2–3 chiếc)
- [x] Tài nguyên: gỗ, sắt, vải, đường, rum — lấy khi cướp / chiếm tàu, nhặt ở trại; giá bán khác nhau theo cảng
- [x] Nâng cấp tàu bằng tài nguyên: giáp thân, pháo mạn, tốc độ nạp, buồm (tốc độ), kho chứa (còn thiếu: pháo cối, súng bắn đuổi, mũi húc)
- [x] Nâng cấp nhân vật: máu, súng 2 nòng, ống nhòm, đồ lặn (hơi thở lâu hơn); mua ở cảng

## Giai đoạn C — tính năng
- [x] Màn hình bắt đầu (tiếp tục / chơi mới / cài đặt), menu cài đặt (độ nhạy chuột, âm lượng, chất lượng đồ hoạ)
- [x] Nhiều ô lưu
- [x] Mức truy nã: đánh tàu buôn / lính cảng thì truy nã tăng, tàu săn đuổi; hối lộ / chờ để giảm
- [x] Đi nhanh giữa các cảng đã ghé (có cảnh chuyển)
- [ ] Đám đông ở thị trấn (người đi lại, ngồi quán, chợ), lính tuần trong cảng
- [ ] Săn cá lớn bằng xuồng và lao móc (cá mập trắng, cá đuối)
- [ ] Thêm nhạc / âm thanh môi trường (thị trấn, rừng, bão), hát của thuỷ thủ khi đi biển
- [ ] Hiệu năng: đo FPS khi 16 đảo + bão + nhiều tàu, giảm draw call, LOD

## Giai đoạn D — đánh bóng
- [ ] Rà lại toàn bộ điều khiển và lời nhắc, sửa chỗ khó hiểu
- [ ] README, ảnh chụp màn hình trong repo, bản phát hành trên GitHub (file .app nén)
