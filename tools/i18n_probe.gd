extends Node
## In thử vài câu đã dịch theo GM_LANG (vd GM_LANG=en). In "I18N OK" nếu bản tiếng Anh nạp được.

func _ready() -> void:
	print("LOCALE ", TranslationServer.get_locale(), " voice=", Settings.voice())
	var a := tr("CÀI ĐẶT")
	print("CÀI ĐẶT -> ", a, " | Loc.t: ", Loc.t("Toàn màn hình"))
	print("I18N OK" if (a == "SETTINGS") == Loc.en() else "I18N FAIL")
	get_tree().quit()
