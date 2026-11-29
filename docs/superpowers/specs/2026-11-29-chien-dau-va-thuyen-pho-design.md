# Chế độ chiến đấu, khẩu lệnh, thuyền phó (0.17, 0.18)

## Khang đã chốt (29/11)

- Thuỷ thủ **không cần tên**.
- Số thuỷ thủ trên tàu **thêm 30%**.
- **Chế độ chiến đấu:** bấm tay, hoặc tự vào khi lọt tầm tàu địch; có chuông như AC4; **chỉ khi đang chiến đấu mới bắn được pháo**.
- **Thuyền phó** kiểu tướng: lái thay, tương tác được, **nhiều người, có độ hiếm**, săn được tướng mạnh, mua được, nâng cấp được. Khi lái, thuyền phó **hô khẩu lệnh**.
- Giọng hô: **giọng AI mã nguồn mở** (biết là phải ghi công).

Mọi con số dưới đây là **Claude chọn**, đổi được (nằm trong bảng dữ liệu).

## Chế độ chiến đấu

| Việc | Quy định |
|---|---|
| Phím | `V` |
| Tự vào | tàu thù (hải tặc; tuần tra khi bị truy nã; pháo đài thù) trong 450 m, đang áp mạn, hoặc tàu mình vừa trúng đạn (30 giây) |
| Tự ra | hết mọi điều trên và không bật tay |
| Bật tay | bất cứ lúc nào (vd trước khi đánh tàu buôn); đang có địch thì không tắt được |
| Bắn | pháo mạn, súng mũi, pháo cối chỉ khi đang chiến đấu. Súng / kiếm cá nhân không đổi |
| Báo hiệu | chuông tàu đổ hồi, khẩu lệnh, chữ "CHIẾN ĐẤU" trên HUD; thuỷ thủ bỏ việc về trạm |

## Khẩu lệnh

Giọng Piper `vi_VN-vais1000-medium` (dữ liệu VAIS-1000, CC-BY 4.0), tạo sẵn thành file, xử lý cho giống hô to. Ghi công ở `licenses/voice-SOURCES.md`. Hai giọng `25hours` (giấy phép không rõ) và `vivos` (cấm thương mại) không dùng.

Hô khi: đổi nấc buồm, nhổ / thả neo, khai hoả từng mạn, súng mũi, pháo cối, vào / hết chiến đấu, áp mạn, cháy, thủng, địch đầu hàng, đánh chìm. Mỗi câu có thời gian chờ để khỏi lặp dồn.

## Thuỷ thủ

- Bỏ tên ở mọi chỗ hiện cho người chơi.
- Số trạm mỗi tàu × 1,3 (thêm vào dự bị); tàu địch cũng vậy.
- Save cũ: tặng một lần thêm 30% số người đang có (không quá số chỗ).

## Thuyền phó (0.18)

**16 người**, tên gốc của game:

| Độ hiếm | Số người | Sức mỗi kỹ năng ở cấp 1 | Số kỹ năng | Lấy ở đâu | Giá mua |
|---|---|---|---|---|---|
| Thường | 6 | 4% | 1 | quán rượu | 600 |
| Hiếm | 5 | 6% | 1 | quán rượu, mảnh | 2500 |
| Sử thi | 3 | 8% | 2 | quán rượu (ít khi), mảnh | 9000 |
| Huyền thoại | 2 | 10% | 2 | chỉ từ mảnh săn được | không bán |

- **Kỹ năng:** nạp pháo, kéo buồm, bẻ lái, tốc độ, sát thương pháo, giáp thân, sửa chữa, giữ nhuệ khí, áp mạn, cướp được nhiều vàng.
- **Nâng cấp:** cấp 1→10 bằng vàng (`300 × cấp × hệ số hiếm` 1/2/3/5); sao 1→5 bằng mảnh (10/20/40/80). Sức = gốc × (1 + 0,08×(cấp−1) + 0,2×(sao−1)), tối đa 2,5 lần gốc.
- **Mảnh:** đủ 10 mảnh thì chiêu mộ được. Săn **tàu tướng** (một tàu có tên, hiện trên hải đồ): đánh chìm được 4 mảnh, áp mạn chiếm được thì được 10. Tàu hải tặc thường: 15% rơi 1 mảnh.
- **Quán rượu:** bày 3 người, đổi theo ngày trong game. Người mới chơi được tặng một phó Thường.
- **Mỗi lúc mang 1 người**, đổi ở cảng hoặc bảng thuyền phó.
- **Trên tàu:** đứng ở đuôi cạnh bánh lái, trang phục theo độ hiếm; bạn rời bánh lái thì người này cầm lái; `[F]` để xem / đổi. Gục khi giáp lá cà thì hết trận dậy lại, không mất.

## Chia bước

1. 0.17: bỏ tên, thêm 30% thuỷ thủ, chế độ chiến đấu + chuông + khẩu lệnh.
2. 0.18: thuyền phó.

## Ngoài phạm vi

Thoại tương tác dài, kỹ năng bấm chủ động của thuyền phó, nhiều phó cùng lúc.
