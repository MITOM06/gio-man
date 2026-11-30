class_name Loc
## Dịch chữ hiển thị. Chữ gốc trong code là tiếng Việt (msgid), bản tiếng Anh ở i18n/en_*.po.
## Trong hàm thường của Node/Object dùng tr("..."); trong hàm static hoặc hằng thì dùng Loc.t("...").
## Chuỗi có tham số: dịch MẪU trước rồi mới % (vd tr("Được %d vàng") % n), đừng ghép chuỗi bằng +.


static func t(s: String) -> String:
	return TranslationServer.translate(s)


## true khi đang chơi bằng tiếng Anh.
static func en() -> bool:
	return TranslationServer.get_locale().begins_with("en")
