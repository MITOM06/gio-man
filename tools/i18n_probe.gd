extends Node
## In thử vài câu đã dịch theo GM_LANG (vd GM_LANG=en). In "I18N OK" nếu bản tiếng Anh nạp được.

func _ready() -> void:
	print("LOCALE ", TranslationServer.get_locale(), " voice=", Settings.voice())
	var a := tr("CÀI ĐẶT")
	print("CÀI ĐẶT -> ", a, " | Loc.t: ", Loc.t("Toàn màn hình"))
	var dir := "res://audio/voice/%s" % ("en/" if Settings.voice() == "en" else "")
	var n := 0
	for k: String in ["sail_full", "fire_left", "combat_on", "boarding", "rogue"]:
		if ResourceLoader.exists(dir + k + ".wav") and load(dir + k + ".wav") is AudioStream:
			n += 1
	print("VOICE ", dir, " ", n, "/5")
	print("I18N OK" if (a == "SETTINGS") == Loc.en() and n == 5 else "I18N FAIL")
	get_tree().quit()
