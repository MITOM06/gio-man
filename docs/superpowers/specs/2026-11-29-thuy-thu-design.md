# Thuỷ thủ, pháo thủ, giáp lá cà — thiết kế (giai đoạn E, đợt 2)

## Vì sao

Khang muốn tàu "chân thật": mỗi người trên tàu là một người thật đang làm một việc thật, và chiến đấu ăn vào chính những người đó. Hiện giờ thuỷ thủ chỉ để trang trí (số cố định, chết thì hồi lại, buồm và pháo chạy không cần người).

## Khang đã chốt (29/11, nguyên ý)

- Thấy **đúng số người** trên tàu, cả trên boong lẫn dưới boong; không có người "ảo".
- **Một khẩu pháo, hai người nạp.** Người nạp chết thì khẩu đó không bắn được.
- Chết ở **vị trí quan trọng** thì người ở chỗ khác chạy sang thế. Phe địch cũng vậy.
- Áp mạn: một nhóm leo sang tàu đối phương, một nhóm bắn từ xa, một nhóm bắn trên cột buồm.
- Hai tàu ở **cự ly gần** thì thuỷ thủ hai bên bắn súng qua lại.
- Bỏ hai thanh nạp pháo trên màn hình (đã làm); việc nạp nhìn bằng mắt.

## Ràng buộc

- **FPS:** mỗi người hiện hình tốn CPU (đo 29/11: khoảng 0,5 ms mỗi người mỗi khung trước tối ưu). Đã thêm hoạt cảnh thưa theo khoảng cách và chọn mục tiêu thưa. Số người tối đa mỗi tàu chốt sau khi đo toàn màn hình lúc máy rảnh. **Nếu máy không kham nổi thì giảm số người tối đa, không giấu bớt người.**
- Save cũ phải mở được; tàu đang có không được bỗng trống người.
- Đi lại theo `ShipLayout.walk` (đã có cho mọi tầng), không dùng va chạm vật lý.

## Cách làm đã chọn: danh sách từng người

Mỗi thuỷ thủ là một bản ghi lưu trong save: tên, chức việc, máu, gốc gác (tuyển ở cảng / hàng binh — đợt 4 dùng). Mỗi bản ghi ứng với đúng một người hiện hình trên tàu.

Phương án bỏ: chỉ lưu con số (không cho người cụ thể chết ở khẩu cụ thể, không có tù binh có danh tính).

## Vị trí (trạm) — lời giải của Khang cho "ai làm gì"

Tàu có danh sách trạm sinh từ bố trí:

| Trạm | Số người | Ở đâu |
|---|---|---|
| Lái | 1 | bánh lái |
| Pháo | 2 mỗi khẩu | sau khẩu pháo, boong hoặc tầng pháo |
| Buồm | 1 mỗi cột | chân cột buồm |
| Chòi quan sát | 1 mỗi cột (tàu ≥ 2 tầng) | trên chòi, có súng |
| Dự bị | phần còn lại | phòng ngủ, bếp, kho |

Thứ tự lấp trạm khi thiếu người: **lái → pháo → buồm → chòi → dự bị**. Người chết thì người dự bị (hoặc người ở trạm kém quan trọng hơn) đi bộ tới thế, kể cả lên cầu thang từ tầng dưới.

## Đề xuất của Claude (Khang sửa được)

- **Một tổ pháo phục vụ một cặp khẩu trái–phải**, như tàu thật: bắn mạn kia thì tổ chạy sang. Số pháo thủ = 2 × số khẩu một mạn (Long Vương 36 người, không phải 72). Lý do: đúng thực tế và nhẹ máy hơn một nửa. Muốn mỗi khẩu có tổ riêng thì nói, số người tăng gấp đôi.
- Nạp đạn mất `reload` giây của tàu (như hiện nay) nhưng **mỗi khẩu nạp riêng**; khẩu thiếu 1 người nạp chậm gấp đôi, thiếu 2 người thì im.
- Mua thuỷ thủ ở **chủ quán rượu**, ~100 vàng/người, không lương. Tối đa theo phòng ngủ.
- Save cũ: tặng đủ người cho tàu đang dùng.
- Bạn rời bánh lái: người lái giữ hướng và tránh đất; buồm do người ở trạm buồm kéo (thiếu người thì buồm lên chậm).

## Chia bước (bước nào xong cũng chơi được)

| Bước | Có gì |
|---|---|
| 2.0 | Nhẹ máy khi đông người (**xong** 29/11) |
| 2a | Danh sách thuỷ thủ trong save, mua ở quán, trạm, đi lại giữa các tầng, kéo buồm, lái thay |
| 2b | Tổ pháo nạp từng khẩu, đạn giết người và hỏng pháo, người thế chỗ; tàu địch cũng vậy |
| 2c | Áp mạn chia 3 nhóm; hai tàu gần nhau thì bắn súng qua lại |

## Chưa quyết, để bước sau

- Số người tối đa mỗi tàu (chờ đo FPS).
- Đạn trúng người thế nào (2b): trúng boong thì người quanh điểm nổ bị thương theo khoảng cách.
