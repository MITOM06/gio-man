# Rà động tác của người chơi (AR2, 29/12/2026)

Bảng mọi thao tác người chơi làm được, chỗ phi logic thấy được khi quay từng thao tác thành dải khung hình, và đã sửa chưa.
Số đo ở cột "Trước" là bản 0.59.0. Chạy lại: `GM_NOSAVE=1 GM_SCENE=ar2` (`GM_PART=ngang,lan,haguc,nem,hoi,an,huyt,nhom,lancan,choi,du,phao,boi,chet`),
quay phim: thêm cửa sổ, `--fixed-fps 60`, `GM_FILM=<thư mục>`.

## Trên bờ

| Thao tác | Chỗ sai thấy được (trước) | Tình trạng |
|---|---|---|
| Ngắm súng, bước ngang / chéo | Người lướt ngang như trượt băng, chân vẫn đi thẳng: chân trượt 2,6 m/s | Đã sửa: hông và chân xoay theo hướng bước (`SideStep`), thân trên giữ hướng ngắm |
| Khom người ngắm, bước ngang | Như trên, 2,75 m/s | Đã sửa (còn trượt một phần, xem Hạn chế) |
| Giơ kiếm đỡ khi bước lùi / ngang | Quay lưng lại lưỡi kiếm của địch | Đã sửa: mặt hướng về kẻ đang đánh mình trong 6 m, chân bước ngang / lùi |
| Hạ gục lén | Địch chết ngay lúc bấm, lưỡi kiếm còn cách 1,4 đến 2,1 m | Đã sửa: bước tới sát, lưỡi tới nơi (0,30 giây) nó mới gục; đang rón rén thì đâm xong lại rón rén |
| Ném dao, đạn khói | Tay không ném gió; vừa đi vừa ném thì chân lướt; địch trúng trước khi dao bay tới | Đã sửa: món đồ nằm trong tay tới lúc buông, bay ra từ bàn tay, tới nơi mới trúng; chân bước chậm |
| Thổi tiêu | Vung tay như ném đá, không có ống | Đã sửa: hai tay nâng ống thổi lên miệng |
| Băng bó | Quỳ xuống mà vẫn trượt đi 1,8 m; kiếm trên tay biến mất | Đã sửa: cất kiếm rồi mới quỳ, quỳ thì đứng yên |
| Uống thuốc khi đi | Hai chân đứng yên mà người trôi | Đã sửa: vừa uống vừa bước chậm |
| Ăn thịt (X) | Không động tác, máu tự lên | Đã sửa: lấy đùi thịt ra cắn ba miếng, cắn miếng đầu mới lên máu |
| Huýt sáo | Chỉ có tiếng | Đã sửa: đưa tay lên môi rồi mới có tiếng |
| Ống nhòm | Phóng to từ sau gáy, tay buông thõng, chạy cũng nhòm được | Đã sửa: lấy ống đồng giơ lên mắt, ống tới mắt mới nhìn được, nhìn từ mắt, chỉ bước chậm |
| Chết lúc đang nhảy | Xác đứng lơ lửng cách đất 1 m | Đã sửa: rơi xuống đất rồi mới nằm |
| Chết trên thang, vách, mạn tàu, đu dây | Treo lơ lửng (5,5 m trên thang tháp) | Đã sửa: tuột tay, ngả ra, rơi có trọng lực |
| Trúng sức nổ lúc đang bám thang | Vẫn bám như không | Đã sửa: bị giật văng khỏi thang |
| Lội nước sâu tới ngực | Chạy nước rút như trên cạn | Đã sửa: ngập gối còn chạy được, tới ngực chỉ bước chậm |
| Nói chuyện, mua bán, ngủ, xem bản đồ, lột da lúc địch đang đánh sát mình | Làm được | Đã chặn: địch đang đánh trong 5 m thì không làm được |
| Đào kho báu | Quỳ bới xong bật sang dáng gặt lúa | Đã sửa |
| Chạy, nhảy, lăn, chém, nạp đạn, bắn, nấp, cạy khoá, mở rương, móc túi, uống rượu, leo vách, leo thang | Xem phim: không thấy lỗi mới (các lỗi cũ đã sửa ở 0.59.0) | Giữ nguyên |
| Câu cá, chặt cây, khiêng xác, cưỡi ngựa / đi xe | Người chơi không có thao tác này | Không có |

## Trên tàu

| Thao tác | Chỗ sai thấy được (trước) | Tình trạng |
|---|---|---|
| Nhảy qua lan can | Hiện thẳng lên mép lan can | Đã sửa: chống tay trèo lên mép rồi mới bật ra |
| Đu dây sang tàu địch | Hai tay giơ hai bên, dây đứng giữa không chạm tay | Đã sửa: hai tay nắm chồng trên sợi dây, người ngả theo dây, co gối |
| Lao từ chòi canh xuống biển | Vừa chạm nước đã hiện ở độ sâu 3 m | Đã sửa: cắm xuống theo đà rồi chậm dần |
| Tự nạp pháo | Khua tay không trước mặt | Đã sửa: cúi xuống đuôi nòng, tay trái vịn nòng, tay phải chọc lỗ mồi rồi nhồi thuốc mồi |
| Đứng vào sau pháo | Hiện sang chỗ đứng | Đã sửa: trượt sang trong 0,15 đến 0,6 giây |
| Gài thùng thuốc nổ (G) | Thùng tự hiện ra | Đã sửa: quỳ xuống đặt |
| Đứng súng quay | Đổi thẳng sang góc nhìn từ mắt | Để nguyên (người không hiện trên màn hình) |
| Cầm lái, kéo buồm, neo, bơm nước, sửa tàu, ngủ | Lệnh cho thủy thủ hoặc màn hình tối đi | Giữ nguyên |

## Dưới nước

| Thao tác | Chỗ sai thấy được (trước) | Tình trạng |
|---|---|---|
| Bơi, đứng nước | Phần thân dưới nước phủ một lớp trắng xoá (mặt nước tưởng người là bãi cạn, vẽ bọt lên) | Đã sửa trong `ocean.gdshader` |
| Bơi | Bao kiếm chổng thẳng lên trời; người nằm trên mặt nước như tấm ván | Đã sửa: bao xuôi theo chân, lưng ngang mặt nước |
| Bơi vào bờ | Đang nằm bơi bật đứng dậy trong một khung hình | Đã sửa: chống chân đứng dậy 0,45 giây |
| Trúng đòn khi bơi | Đứng thẳng dậy ôm ngực | Đã sửa: giật người một nhịp |
| Chết dưới nước | Đứng thẳng dậy rồi mới ngã, chìm | Đã sửa: lật ngửa ra, nổi dập dềnh |
