# Nhuệ khí, bếp, giao lái theo hải đồ, thuê người ở quán rượu (0.13)

## Vì sao

Ba việc còn treo sau giai đoạn E. Khang bảo "còn phần nào cần phát triển tiếp thì làm thêm" (29/11), nên các con số dưới đây là **Claude tự chọn**, Khang sửa được.

## Nhuệ khí thuỷ thủ mình (0..100, lưu trong save, mặc định 75)

| Tác động | Con số |
|---|---|
| Một người chết | −60 / (số người, tối thiểu 8) |
| Thân tàu trúng đòn | −25 × (sát thương / máu tối đa) |
| Đánh chìm tàu | +8 |
| Áp mạn thắng / địch đầu hàng | +15 |
| Cập bến | kéo lên ít nhất 60 |
| Ngủ ở cabin | kéo lên ít nhất 70 |
| Biển yên | hồi dần tới 70; tàu có bếp nhanh gấp 3 (0,1/giây so với 0,033/giây) |
| Phát rượu ở bếp | +30, tốn 1 rượu rum mỗi 8 người |
| Tàu chìm, dạt về cảng | còn 50 |

Ảnh hưởng: tốc độ nạp pháo và kéo buồm. ≥ 80: nhanh hơn 10%. 50–79: bình thường. Dưới 50: chậm dần, đáy 60%.

**Phương án:** (1) nhuệ khí chỉ đổi tốc độ làm việc; (2) thêm nổi loạn, đào ngũ khi quá thấp; (3) thêm đói / lương phải trả. Chọn (1): có hệ quả mà không bắt người chơi làm việc vặt; (2) và (3) đụng vào số người trên tàu, nên chỉ làm khi Khang muốn.

Chỗ ngủ lâu không lạm dụng được: cập bến và ngủ chỉ "kéo lên tới mức sàn", không cộng dồn.

## Giao lái theo hải đồ

Chuột phải lên hải đồ lớn đặt điểm đến (bấm gần cảng thì đến cửa cảng đó; bấm lại vào dấu thì huỷ). Rời bánh lái, người lái nhổ neo, kéo buồm, vòng tránh đảo và pháo đài thù, tới nơi thì hạ buồm. Có địch trong 300 m thì bỏ đường, giữ hướng, chờ lệnh.

**Phương án:** (1) né đất kiểu dò phía trước (đang có) và chỉnh hướng về đích: rẻ nhưng kẹt sau đảo; (2) A* trên lưới mặt biển (`AStarGrid2D`, ô 50 m, theo mớn nước từng tàu): chắc chắn hơn, dựng lưới một lần; (3) vẽ tay các tuyến giữa cảng: không đi được tới điểm bất kỳ. Chọn (2).

## Thuê người ở quán rượu

Bảng hợp đồng của chủ quán có thêm nút "Thuê thuỷ thủ". Tab ở bảng cảng giữ nguyên.

## Sửa kèm (lỗi của 0.12)

Neo tàu ở xa rồi bơi vào cảng thì bảng cảng chỉ còn tab "Tù binh". Giờ mở từ trên bờ luôn đủ tab; riêng bán tù binh vẫn cần tàu ở cảng.
