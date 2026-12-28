class_name Charts
extends RefCounted
## AQ5: nơi bí mật trên hải đồ (kho báu, tàu đắm, di tích) và chuyện người chơi biết tới chúng từ đâu.
## Bản khung để các mảng AQ1 (trộm nhà) và AQ2 (sau trận áp mạn) gọi trước; mảng AQ5 viết ruột, giữ nguyên hàm learn().


## Người chơi vừa có tin về một nơi chưa biết. source: "nha" (nhà dân), "nha_giau" (dinh thự), "tau" (tàu thường),
## "thuyen_truong" (phòng thuyền trưởng tàu lớn / hoàng gia): nguồn xịn thì nơi xịn hơn.
## Trả về câu thông báo đã dịch, "" nếu không còn gì mới để biết.
static func learn(_world: Node, _source: String) -> String:
	return Treasure.add_piece()
