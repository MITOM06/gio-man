class_name ChartItems
extends RefCounted
## AQ5: gom mọi thứ có thể ghi lên hải đồ thành một danh sách phẳng để scripts/chart_view.gd xếp chỗ rồi vẽ.
## Mỗi món: {id, k: nhóm lọc, icon, at: Vector2 (m), name, info: [dòng], prio, z: mức phóng bắt đầu hiện dấu,
##   lz: mức phóng bắt đầu ghi tên, ink, fill, ring: bán kính khoanh (m), above: vẽ trên mây, isl: cảng bấm đi nhanh được}

## Nhóm lọc theo thứ tự trên dải chú giải: [khoá, dấu, màu mực, tên].
const GROUPS := [
	["cang", "cang", ChartIcons.INK, "Cảng"],
	["nhiem_vu", "viec", ChartIcons.INK, "Nhiệm vụ"],
	["kho_bau", "kho", ChartIcons.RED, "Kho báu, tàu đắm, di tích"],
	["bai_san", "san", ChartIcons.TEAL, "Bãi săn cá"],
	["tau", "tau", ChartIcons.INK, "Tàu trên biển"],
	["phao", "phao", ChartIcons.INK, "Pháo đài, hải đăng"],
	["lang", "lang", ChartIcons.INK, "Làng, trại, đường bộ"],
	["lanh_hai", "vong", ChartIcons.TEAL, "Lãnh hải các nước"],
]


static func on(group: String) -> bool:
	return not Settings.map_off.has(group)


static func item(id: String, k: String, icon: String, at: Vector2, name: String, info: Array, prio: int, z: float, lz: float, more := {}) -> Dictionary:
	var d := {"id": id, "k": k, "icon": icon, "at": at, "name": name, "info": info, "prio": prio, "z": z, "lz": lz,
		"ink": ChartIcons.INK, "fill": ChartIcons.PAPER, "ring": 0.0, "above": false, "isl": null, "col": ChartIcons.INK, "fs": 15, "font": "medium"}
	d.merge(more, true)
	return d


static func _f(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func collect(world: Node) -> Array:
	var out: Array = []
	_isles(world, out)
	if on("kho_bau"):
		_secrets(world, out)
	if on("bai_san") and world.get("hunt") != null:
		for hz: Dictionary in Hunt.ZONES:
			out.append(item(hz["id"], "bai_san", "san", _f(hz["pos"]), Loc.t(hz["name"]), [Loc.t("Thả xuồng săn cá lớn ở đây")], 40, 1.0, 2.2,
				{"ring": float(hz["r"]), "ink": ChartIcons.TEAL, "col": ChartIcons.TEAL}))
	if on("phao"):
		_forts(world, out)
	if on("lang"):
		_villages(world, out)
	if on("tau"):
		_ships(world, out)
	if on("nhiem_vu"):
		for mk: Dictionary in world.get("quests").call("markers"):
			out.append(item("viec%d" % out.size(), "nhiem_vu", "viec", _f(mk["pos"]), Loc.t(str(mk["label"])), [Loc.t("Nhiệm vụ đang theo")], 100, 1.0, 1.0,
				{"ring": float(mk["r"]), "above": true, "font": "bold", "fill": ChartIcons.GOLD, "col": Color("#6d4508")}))
	# Nơi còn trong mây thì không hiện gì.
	return out.filter(func(it: Dictionary) -> bool: return it["above"] or Game.fog.seen(it["at"].x, it["at"].y))


static func _isles(world: Node, out: Array) -> void:
	var home: Island = world.call("home_island")
	for isl: Island in world.get("islands"):
		var id := str(isl.def["id"])
		var known := Game.discovered.has(id)
		var named := known or Game.sighted.has(id)
		if isl == home:
			out.append(item("nha", "cang", "nha", _f(isl.position), Loc.t("Căn cứ"), [Loc.t("Đảo nhà của băng mình")], 92, 1.0, 1.0, {"font": "bold", "col": ChartIcons.RED}))
		if isl.has_port and on("cang"):
			var info: Array = []
			var nid: String = Nations.PORT_NATION.get(id, "")
			if nid != "":
				info.append(Nations.name_of(nid))
			info.append(Loc.t("Bấm chuột trái để đi nhanh tới đây") if known else Loc.t("Chưa ghé lần nào"))
			out.append(item("cang_" + id, "cang", "cang", _f(isl.pier_end), Loc.t(str(isl.def["port"])) if named else Loc.t("Cảng chưa rõ tên"), info, 90 if known else 70, 1.0, 1.0 if known else 1.8,
				{"isl": isl, "font": "bold" if known else "medium", "col": ChartIcons.RED if known else ChartIcons.INK, "fs": 16,
				"fill": ChartIcons.PAPER if known else Color("#cbbd9d"), "ink": ChartIcons.INK if known else ChartIcons.PALE, "mute": not named}))
		elif named and isl != home and not (on("lang") and _on_mainland(world, isl)):
			# Đảo to ghi tên sớm, đảo nhỏ phải phóng gần mới ghi.
			out.append(item("dao_" + id, "", "", _f(isl.position), Loc.t(str(isl.def["name"])), [], 45 if isl.bound > 500.0 else 34, 1.0, 1.4 if isl.bound > 500.0 else 2.6, {"col": Color("#4d3a26"), "fs": 16 if isl.bound > 500.0 else 15}))
	for big: Array in [["dat_lien_ten", "ĐẤT LIỀN ĐÔNG LAM", Mainland.SW * 9300.0 + Mainland.ALONG * -2500.0], ["bang_hai_ten", "BĂNG HẢI", Vector2(0.0, -12900.0)]]:
		out.append(item(big[0], "", "", big[2], Loc.t(big[1]), [], 60, 1.0, 1.0, {"fs": 21, "font": "title", "col": Color("#5b4630")}))


static func _secrets(world: Node, out: Array) -> void:
	var icons := {"kho": "kho", "dam": "dam", "co": "co"}
	for id: String in Charts.known():
		var p: Dictionary = Charts.places[id]
		var st := Charts.state(id)
		var icon: String = icons[p["kind"]]
		if p["kind"] == "co" and str(p["name"]) == "":
			icon = "hang"
		elif id == "den_thuyen_da":
			icon = "den"
		var info: Array = [status(id), Charts.where(id)]
		if st == Charts.HEARD:
			out.append(item(id, "kho_bau", "vong", Charts.ring_center(id), Charts.title(id), info, 80, 1.0, 1.6,
				{"ring": Charts.RING[p["kind"]], "above": true, "ink": ChartIcons.RED, "col": ChartIcons.RED, "secret": id, "mark": icon}))
			continue
		var done := st == Charts.DONE
		var col := ChartIcons.PALE if done else (ChartIcons.RED if p["kind"] == "kho" else ChartIcons.INK)
		out.append(item(id, "kho_bau", icon, p["at"], Charts.title(id), info, 30 if done else 62, 1.0, 5.0 if done else 2.4,
			{"above": Charts.has_clue(id), "ink": col, "col": Color("#6f604a") if done else ChartIcons.INK, "secret": id, "done": done}))
	var bt: Variant = world.get("bottles")
	if bt == null:
		return
	for bid: String in Game.bottle_hints:
		if not Game.bottles.has(bid) and (bt as Node).get("spots").has(bid):
			out.append(item("chai_" + bid, "kho_bau", "chai", _f(bt.call("hint_center", bid)), Loc.t("Chai thư?"), [Loc.t("Tin đồn ở quán rượu")], 55, 1.0, 2.0,
				{"ring": Bottles.HINT_R, "above": true, "ink": ChartIcons.TEAL, "col": ChartIcons.TEAL}))
	for bid2: String in Game.bottles:
		if (bt as Node).get("spots").has(bid2):
			out.append(item("chai_" + bid2, "kho_bau", "chai", _f(bt.get("spots")[bid2]), Loc.t("Chai thư đã nhặt"), [], 10, 4.0, 99.0, {"ink": ChartIcons.PALE}))


## Một dòng trạng thái của nơi bí mật.
static func status(id: String) -> String:
	match Charts.state(id):
		Charts.HEARD:
			return Loc.t("Nghe tin, chưa tới")
		Charts.FOUND:
			return Loc.t("Đã tìm ra, chưa lấy hết")
		Charts.DONE:
			return Loc.t("Đã xong")
	return ""


static func _forts(world: Node, out: Array) -> void:
	for fo: Variant in world.get("forts"):
		if not is_instance_valid(fo):
			continue
		var foe := bool((fo as Node).call("is_hostile"))
		out.append(item("phao_%s" % (fo as Node).get("display_name"), "phao", "phao", _f((fo as Node3D).global_position), str((fo as Node).call("title")),
			[Loc.t("Địch đang giữ, vào tầm là bị bắn") if foe else Loc.t("Đã chiếm, cập gần được sửa tàu miễn phí")], 50, 1.0, 2.2,
			{"fill": Color("#d79a86") if foe else Color("#a9bd97"), "col": ChartIcons.RED if foe else ChartIcons.TEAL}))
	var lh: Variant = world.get("lighthouses")
	if lh != null:
		for id: String in lh.get("records"):
			var r: Dictionary = lh.get("records")[id]
			if Game.discovered.has(str(r["isl"])):
				out.append(item("hd_" + id, "phao", "den_bien", _f(r["pos"]), Lighthouses.title(r), [Loc.t("Leo lên phòng đèn để mở rộng hải đồ")], 22, 1.8, 5.0))


## Làng và mũi đất trên bờ lục địa: đã có dấu riêng, khỏi ghi tên thêm lần nữa.
static func _on_mainland(world: Node, isl: Island) -> bool:
	var ml: Mainland = world.get("mainland")
	return ml != null and ml._feat.any(func(fd: Dictionary) -> bool: return fd["isl"] == isl)


static func _villages(world: Node, out: Array) -> void:
	var ml: Mainland = world.get("mainland")
	if ml != null and Game.discovered.has("dat_lien"):
		for fd: Dictionary in ml._feat:
			var isl: Island = fd["isl"]
			if isl != null and isl.fort_site.is_empty() and not isl.has_port:
				out.append(item("lang_" + str(isl.def["id"]), "lang", "lang", fd["o"], Loc.t(str(isl.def["name"])), [], 30, 1.8, 2.8))
	for isl2: Island in world.get("islands"):
		if isl2 is BigIsle and Game.discovered.has(str(isl2.def["id"])):
			for p: Dictionary in (isl2 as BigIsle).pois:
				if bool(p["map"]):
					out.append(item("poi_%s_%s" % [isl2.def["id"], p["name"]], "lang", "cho", _f(isl2.position) + (p["pos"] as Vector2), Loc.t(str(p["name"])), [], 20, 2.8, 4.2))
	var nt: Variant = world.get("north")
	if nt != null:
		for cid: String in NorthTribe.IDS:
			if NorthTribe.seen(cid) and NorthTribe.places.has(cid):
				out.append(item("trai_" + cid, "lang", "trai", _f(NorthTribe.places[cid]["pos"]), Loc.t(str(NorthTribe.CAMPS[cid]["name"])), [], 32, 1.4, 2.6))
	var ws: Variant = world.get("waysides")
	var il: Variant = world.get("inland")
	var stops := {}
	if ws != null:
		for wid: String in ws.call("all_spots"):
			stops[wid] = [ws.call("all_spots")[wid]["pos"], Waysides.title(wid)]
	if il != null:
		for iid: String in il.get("spots"):
			stops[iid] = [il.get("spots")[iid]["pos"], str(Inland.STOPS[iid]["name"])]
	for sid: String in stops:
		if Game.places.has(sid):
			out.append(item("ghe_" + sid, "lang", "cho", _f(stops[sid][0]), Loc.t(stops[sid][1]), [], 15, 3.6, 5.5))


static func _ships(world: Node, out: Array) -> void:
	for e_v: Variant in world.get("enemies"):
		if not is_instance_valid(e_v) or (e_v as Ship).sinking:
			continue
		var e := e_v as Ship
		var row: Array = {"pirate": ["Tàu hải tặc", ChartIcons.RED], "navy": ["Tàu hải quân", Color("#f6f0df")]}.get(e.faction, ["Tàu buôn", Color("#5f86a8")])
		if not e.is_target():
			row = ["Tàu bỏ trống", ChartIcons.PALE]
		out.append(item("tau_%d" % e.get_instance_id(), "tau", "tau", _f(e.global_position), Loc.t(row[0]), [], 12, 1.0, 99.0, {"fill": row[1]}))
	for lid: String in Legends.LIST:
		if not Legends.beaten(lid):
			out.append(item("ham_" + lid, "tau", "ham", _f(Legends.lair(lid)), Loc.t(str(Legends.LIST[lid].name)), [Loc.t("Hang của chiến hạm huyền thoại")], 56, 1.0, 1.8,
				{"ink": ChartIcons.RED, "col": ChartIcons.RED}))
	var gen: Variant = world.get("general")
	if gen != null and is_instance_valid(gen) and not (gen as Ship).sinking:
		var who := str(Mates.info(str((gen as Ship).get_meta("general", ""))).get("name", ""))
		out.append(item("tuong", "tau", "tuong", _f((gen as Ship).global_position), Loc.t(who), [Loc.t("Tàu tướng đang tuần trên biển")], 84, 1.0, 1.0, {"above": true}))
