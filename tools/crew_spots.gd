extends Node
## Trạm của thuỷ thủ trên mọi loại tàu, mọi phe: đứng được không, và từ chỗ lái đi bộ tới được không (khoang dưới thì từ
## chân cầu thang). Không cần dựng thế giới nên chạy hết cả danh mục trong một lượt:
##   tools/run.sh 560 <log> --headless res://tools/crew_spots.tscn        (GM_SHIP=<id>[,id] để thử vài chiếc)
## In "SPOTS OK" hoặc "SPOTS FAIL [...]".

const FACTIONS := ["player", "pirate@dau_lau", "pirate@ran_luc", "pirate@ca_nham", "navy@dong_lam", "merchant@bach_hai"]


func _ready() -> void:
	var only := OS.get_environment("GM_SHIP").split(",", false)
	var facs := OS.get_environment("GM_FACS").split(",", false)      # trống = cả sáu phe
	var bad: Array = []
	var n := 0
	for spec: Dictionary in Game.SHIPS:
		if not only.is_empty() and not str(spec["id"]) in only:
			continue
		for fac: String in (FACTIONS if facs.is_empty() else Array(facs)):
			var s := Ship.new()
			s.process_mode = Node.PROCESS_MODE_DISABLED
			add_child(s)
			s.setup(spec, fac.get_slice("@", 0), fac.get_slice("@", 1) if fac.contains("@") else "")
			for st: Dictionary in Crew.stations(s):
				if str(st.kind) == "top":
					continue
				for key: String in ["pos", "pos_r"]:
					if st.has(key):
						n += 1
						var why := _why(s, st[key])
						if why != "":
							bad.append("%s %s: %s %d %s %s %s" % [spec["id"], fac, st.kind, int(st.gun), key, why, (st[key] as Vector3).snappedf(0.01)])
							print("BAD ", bad[-1])  # no-tr
			s.free()
		print("SPOTS xong ", spec["id"], " %.0f giây" % (Time.get_ticks_msec() / 1000.0))  # no-tr
	print("SPOTS OK " if bad.is_empty() else "SPOTS FAIL ", n, " chỗ, hỏng ", bad.size())  # no-tr
	get_tree().quit()


func _why(s: Ship, at: Vector3) -> String:
	var hold_ob: Array = s.built.get("obstacles_hold", [])
	if not Crew._standable(s.prof, s.obstacles, hold_ob, at):
		return "không đứng được"  # no-tr
	if Crew.at_mouth(s.prof, at):
		return "chắn miệng thang"  # no-tr
	if ShipLayout.in_cabin(s.prof, at):
		return ""
	var from := ShipLayout.wheel_stand(s.prof)
	var lv := ShipLayout.deck_of(s.prof, at)
	if lv > 0:      # khoang dưới: từ chân cầu thang xuống tầng đó
		var st: Dictionary = ShipLayout.stairs(s.prof)[lv - 1]
		from = Vector3((float(st.x0) + float(st.x1)) * 0.5, ShipLayout.level_y(s.prof, lv), float(st.z_bot) + signf(float(st.z_bot) - float(st.z_top)) * 0.7)
	for fine: bool in [false, true]:
		var way := DeckSearch.new(s, from, at, lv > 0, fine)
		way.whole = true
		way._max = 40000 if lv == 0 else 9000      # dò hết boong tàu 64 m (lúc chơi chỉ dò quanh chỗ kẹt)
		way.step()
		if way.exact:
			return ""
	return "không có lối tới"  # no-tr
