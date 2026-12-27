extends Control
## Bản đồ: dạng radar nhỏ ở góc, hoặc toàn hải đồ khi mở lớn. Hướng Bắc (-Z) ở trên.

var world: Node
var big := false
var round_view := false     # bản đồ nhỏ hình tròn (HUD cắt bằng mặt nạ và vẽ vành)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP if big else Control.MOUSE_FILTER_IGNORE


var _redraw_t := 0.0


## Vẽ lại tối đa ~15 lần / giây, và chỉ khi thật sự đang hiện (hải đồ lớn ẩn thì thôi).
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 1.0 / 15.0
		queue_redraw()


## Hải đồ lớn: số mét trên một điểm ảnh, đủ chứa trọn hải đồ chữ nhật.
func _big_scale() -> float:
	return maxf(Game.WORLD_HALF.x * 2.0 / size.x, Game.WORLD_HALF.y * 2.0 / size.y) * 1.03


## Lớp này có đang được bật trên hải đồ lớn không (bản đồ nhỏ thì luôn bật).
func _on(layer: String) -> bool:
	return not big or not Settings.map_off.has(layer)


## Điểm nằm ngoài khung thì dồn ra mép (mép tròn hoặc vuông theo kiểu bản đồ).
func _to_edge(v: Vector2, edge: float) -> Vector2:
	if round_view:
		return v.limit_length(edge)
	if absf(v.x) > edge or absf(v.y) > edge:
		return v * (edge / maxf(absf(v.x), absf(v.y)))
	return v


## Hải đồ lớn: chuột trái vào cảng đã ghé để đi nhanh, chuột phải để đặt điểm đến cho người lái.
func _gui_input(event: InputEvent) -> void:
	if not big or world == null:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		var mid := size * 0.5
		var per_px := _big_scale()
		var at: Vector2 = ((event as InputEventMouseButton).position - mid) * per_px + Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z)
		world.call("map_set_course", Vector3(at.x, 0.0, at.y), 14.0 * per_px)
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var c := size * 0.5
		var scale_m := _big_scale()
		var click: Vector2 = (event as InputEventMouseButton).position
		var best: Island = null
		var bd := 22.0
		for isl: Island in world.get("islands"):
			if not isl.has_port:
				continue
			var pv := c + (Vector2(isl.pier_end.x, isl.pier_end.z) - Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z)) / scale_m
			if pv.distance_to(click) < bd:
				bd = pv.distance_to(click)
				best = isl
		if best != null:
			world.call("fast_travel_to", best)
			accept_event()


var _labels: Array = []
var _marks: Array[Rect2] = []   # chỗ đã có biểu tượng trên hải đồ, chữ phải né


## Nhãn chữ trên hải đồ: gom lại, cuối _draw mới xếp chỗ (tránh đè nhau) rồi vẽ. pos = góc trái
## đường chân chữ của ô rộng w (giống draw_string căn giữa). Nhãn gọi trước được ưu tiên giữ chỗ.
## Ghi chỗ một biểu tượng tâm at, nửa cạnh half.
func _mark(at: Vector2, half: float) -> void:
	_marks.append(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0))


func _lbl(pos: Vector2, text: String, w: float, fsize: int, col: Color, outline: int = 4) -> void:
	_labels.append([pos, text, w, fsize, col, outline])


func _flush_labels(font: Font) -> void:
	var placed: Array[Rect2] = _marks.duplicate()
	# Chữ to (cảng, lục địa) giữ chỗ trước, chữ nhỏ (làng, bãi săn…) né ra.
	var idx := range(_labels.size())
	idx.sort_custom(func(a: int, b: int) -> bool: return _labels[a][3] > _labels[b][3] or (_labels[a][3] == _labels[b][3] and a < b))
	for i: int in idx:
		var l: Array = _labels[i]
		var pos: Vector2 = l[0]
		var text: String = l[1]
		var w: float = l[2]
		var fs: int = l[3]
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := Rect2(pos.x + (w - tw) * 0.5 - 2.0, pos.y - fs * 0.85, tw + 4.0, fs * 1.1)
		# Thử chỗ gần biểu tượng nhất trước (lên / xuống / sang bên), để chữ không trôi xa khỏi thứ nó gọi tên.
		var tries: Array[Vector2] = []
		for dx: float in [0.0, -0.6, 0.6, -0.95, 0.95]:
			for off: float in [0.0, 1.0, -1.0, -2.0, 2.0, -3.0, 3.0]:
				tries.append(Vector2(dx * tw, off * fs * 1.1))
		tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
		var mv := Vector2.ZERO
		for d: Vector2 in tries:
			var r := Rect2(base.position + d, base.size)
			var hit := false
			for q: Rect2 in placed:
				if q.intersects(r):
					hit = true
					break
			if not hit:
				mv = d
				break
		var p2 := pos + mv
		placed.append(Rect2(base.position + mv, base.size))
		draw_string_outline(font, p2, text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, int(l[5]), Color(0, 0, 0, 0.9))
		draw_string(font, p2, text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, l[4])
	_labels.clear()
	_marks.clear()


func _world_rect(c: Vector2, origin: Vector2, scale_m: float) -> Rect2:
	var half := Game.WORLD_HALF / scale_m
	var mid := c + (Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z) - origin) / scale_m
	return Rect2(mid - half, half * 2.0)


func font_or_default() -> Font:
	return get_theme_default_font()


func _draw() -> void:
	if world == null:
		return
	_labels.clear()
	_marks.clear()
	var c := size * 0.5
	var rad := (maxf(size.x, size.y) if big else minf(size.x, size.y)) * 0.5
	var focus: Vector3 = world.call("focus_position")
	var on_land: bool = not bool(world.call("player_aboard"))
	var scale_m: float = _big_scale() if big else ((170.0 if on_land else 1100.0) / rad)
	var origin := Vector2(Game.WORLD_CENTER.x, Game.WORLD_CENTER.z) if big else Vector2(focus.x, focus.z)

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.20, 0.30, 0.85))
	# Lục địa tây nam: một dải bờ dài, vẽ trước các đảo.
	var ml: Variant = world.get("mainland")
	if ml != null:
		var mpts := PackedVector2Array()
		for q0: Vector2 in (ml as Mainland).map_outline():
			mpts.append(c + (q0 - origin) / scale_m)
		var mknown: bool = Game.discovered.has("dat_lien")
		var mcol := Color(0.74, 0.70, 0.50) if mknown else Color(0.45, 0.47, 0.45, 0.8)
		if big:
			var wr := _world_rect(c, origin, scale_m)
			var box := PackedVector2Array([wr.position, Vector2(wr.end.x, wr.position.y), wr.end, Vector2(wr.position.x, wr.end.y)])
			for part: PackedVector2Array in Geometry2D.intersect_polygons(mpts, box):
				if not Geometry2D.is_polygon_clockwise(part):
					draw_colored_polygon(part, mcol)
		else:
			draw_colored_polygon(mpts, mcol)
		if big:
			var lbl := Mainland.SW * 9300.0 + Mainland.ALONG * -2500.0
			_lbl(c + (lbl - origin) / scale_m + Vector2(-160, 0), tr("ĐẤT LIỀN ĐÔNG LAM"), 320, 18, Color(0.75, 0.85, 1.0), 5)
		if _on("duong"):
			(ml as Mainland).draw_map(self, c, origin, scale_m, rad, big, font_or_default())   # O2: đường bộ, thành phố, làng
	if big:
		draw_rect(_world_rect(c, origin, scale_m), Color(1, 1, 1, 0.3), false, 1.5)
	# Lãnh hải các nước: vòng màu nhạt quanh cảng.
	for isl0: Island in world.get("islands"):
		var nid: String = Nations.PORT_NATION.get(str(isl0.def["id"]), "")
		if nid == "" or not _on("lanh_hai"):
			continue
		var zc := (Vector2(isl0.position.x, isl0.position.z) - origin) / scale_m
		var zr := Nations.zone_r(isl0) / scale_m
		if absf(zc.x) > rad + zr or absf(zc.y) > rad + zr:
			continue
		var zcol: Color = Nations.LIST[nid]["map"]
		draw_circle(c + zc, zr, Color(zcol.r, zcol.g, zcol.b, 0.09 if big else 0.06))
		if big:
			draw_arc(c + zc, zr, 0, TAU, 64, Color(zcol.r, zcol.g, zcol.b, 0.45), 1.4)

	var font := get_theme_default_font()
	for isl: Island in world.get("islands"):
		var pts := PackedVector2Array()
		for q: Vector2 in isl.outline:
			pts.append(c + (q - origin) / scale_m)
		var cv := (Vector2(isl.position.x, isl.position.z) - origin) / scale_m
		if absf(cv.x) > rad + isl.bound * 1.1 / scale_m or absf(cv.y) > rad + isl.bound * 1.1 / scale_m:
			continue
		var known: bool = Game.discovered.has(str(isl.def["id"]))
		var col := Color(0.80, 0.74, 0.52) if known else Color(0.45, 0.47, 0.45, 0.8)
		if known and isl.biome in ["snow", "ice"]:
			col = Color(0.92, 0.95, 1.0)
		var seen_far: bool = not known and Game.sighted.has(str(isl.def["id"]))
		if seen_far:
			col = Color(0.64, 0.61, 0.49, 0.9)
		if pts.size() >= 3:
			draw_colored_polygon(pts, col)
		if isl.has_method("draw_map"):
			isl.call("draw_map", self, c, origin, scale_m, rad, big, known)   # AF5: đầm, lối mòn, tên các nơi trên đảo lớn
		if isl.has_port:
			var pv := (Vector2(isl.pier_end.x, isl.pier_end.z) - origin) / scale_m
			if big or (absf(pv.x) < rad - 4.0 and absf(pv.y) < rad - 4.0):
				_mark(c + pv, 5.0)
				draw_circle(c + pv, 4.5, Color(1.0, 0.85, 0.2))
				draw_arc(c + pv, 4.5, 0, TAU, 12, Color(0.2, 0.1, 0.0), 1.2)
		if big and (known or seen_far) and (isl.has_port or _on("ten")):
			var lp := (Vector2(isl.position.x, isl.position.z) - origin) / scale_m
			var label := tr(str(isl.def["port"]) if isl.has_port else str(isl.def["name"]))
			if Nations.PORT_NATION.has(str(isl.def["id"])):
				label += " (" + Nations.name_of(Nations.PORT_NATION[str(isl.def["id"])]) + ")"
			_lbl(c + lp + Vector2(-140, 6), label, 280, 16, Color(1, 0.96, 0.85), 5)

	if big:
		var ice_at := (Vector2(0.0, -12900.0) - origin) / scale_m
		_lbl(c + ice_at + Vector2(-140, 0), tr("BĂNG HẢI"), 280, 18, Color(0.85, 0.93, 1.0), 5)

	for site: Node3D in (world.get("dive_sites") if _on("kho_bau") else []):
		var sd: Dictionary = site.get("def")
		if not Game.wrecks.has(str(sd["id"])):
			continue
		var sv := (Vector2(float(sd["x"]), float(sd["z"])) - origin) / scale_m
		if absf(sv.x) > rad - 5.0 or absf(sv.y) > rad - 5.0:
			continue
		var wc := Color(0.45, 0.9, 1.0)
		draw_line(c + sv + Vector2(-5, -5), c + sv + Vector2(5, 5), wc, 2.5)
		draw_line(c + sv + Vector2(-5, 5), c + sv + Vector2(5, -5), wc, 2.5)
		if big:
			_lbl(c + sv + Vector2(-70, 20), tr(str(sd["name"])), 140, 14, wc, 4)

	var hn: Variant = world.get("hunt")
	if hn != null and _on("bai_san"):
		for hz: Dictionary in Hunt.ZONES:
			var hp3: Vector3 = hz["pos"]
			var hv := (Vector2(hp3.x, hp3.z) - origin) / scale_m
			var hr := float(hz["r"]) / scale_m
			if absf(hv.x) > rad + hr or absf(hv.y) > rad + hr:
				continue
			var hc := Color(1.0, 0.6, 0.2)
			_mark(c + hv, maxf(hr, 6.0))
			draw_arc(c + hv, maxf(hr, 6.0), 0, TAU, 32, hc, 2.0)
			draw_line(c + hv + Vector2(-4, 0), c + hv + Vector2(4, 0), hc, 2.0)
			draw_line(c + hv + Vector2(0, -4), c + hv + Vector2(0, 4), hc, 2.0)
			if big:
				_lbl(c + hv + Vector2(-80, hr + 16), tr(str(hz["name"])), 160, 14, hc, 4)

	var fts: Variant = world.get("forts")
	if fts is Array and _on("phao"):
		for fo: Node3D in fts:
			if not is_instance_valid(fo):
				continue
			var fv := (Vector2(fo.global_position.x, fo.global_position.z) - origin) / scale_m
			if absf(fv.x) > rad - 6.0 or absf(fv.y) > rad - 6.0:
				continue
			var fc := Color(0.95, 0.3, 0.2) if bool(fo.call("is_hostile")) else Color(0.4, 0.95, 0.45)
			_mark(c + fv, 6.0)
			draw_rect(Rect2(c + fv - Vector2(6, 6), Vector2(12, 12)), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(c + fv - Vector2(5, 5), Vector2(10, 10)), fc)
			if big:
				var fname := str(fo.call("title"))
				_lbl(c + fv + Vector2(-80, 22), fname, 160, 14, fc, 4)

	for e: Ship in (world.get("enemies") if _on("tau") else []):
		if not is_instance_valid(e) or e.sinking:
			continue
		var ev := (Vector2(e.global_position.x, e.global_position.z) - origin) / scale_m
		if absf(ev.x) > rad - 3.0 or absf(ev.y) > rad - 3.0:
			continue
		if not big and e.global_position.distance_to(focus) > (1800.0 if Economy.level("gear", "nhom") >= 1 else 900.0):
			continue
		if not e.is_target():      # đã chiếm, đang cháy bỏ trống: chấm xám nhỏ
			draw_circle(c + ev, 2.5, Color(0.55, 0.55, 0.55))
			continue
		draw_circle(c + ev, 3.5, Color(0.95, 0.2, 0.15) if e.faction == "pirate" else (Color(1, 1, 1) if e.faction == "navy" else Color(0.35, 0.65, 1.0)))

	# Vòi rồng (vòng trắng xoáy) và sóng độc (vạch trắng kèm hướng chạy).
	for sp_v: Variant in world.get("spouts"):
		if is_instance_valid(sp_v):
			var sv := (Vector2((sp_v as Node3D).position.x, (sp_v as Node3D).position.z) - origin) / scale_m
			if absf(sv.x) < rad and absf(sv.y) < rad:
				draw_arc(c + sv, maxf(Waterspout.PULL_R / scale_m, 4.0), 0, TAU, 24, Color(1, 1, 1, 0.5), 1.2)
				draw_arc(c + sv, 3.5, 0, PI * 1.5, 12, Color.WHITE, 2.0)
	for wv_v: Variant in world.get("waves_out"):
		if is_instance_valid(wv_v):
			var wn := wv_v as RogueWave
			var wd := Vector2(wn.dir.x, wn.dir.z)
			var mid := (Vector2(wn.position.x, wn.position.z) - origin) / scale_m
			var half := Vector2(-wd.y, wd.x) * (RogueWave.WIDTH * 0.5 / scale_m)
			if absf(mid.x) < rad and absf(mid.y) < rad:
				draw_line(c + mid - half, c + mid + half, Color.WHITE, 2.5)
				draw_line(c + mid, c + mid + wd * 9.0, Color(1.0, 0.5, 0.4), 2.0)

	# Căn cứ: lá cờ xanh.
	var hm_isl: Island = world.call("home_island")
	if hm_isl != null:
		var hv2 := (Vector2(hm_isl.position.x, hm_isl.position.z) - origin) / scale_m
		if absf(hv2.x) < rad - 6.0 and absf(hv2.y) < rad - 6.0:
			var hat := c + hv2
			draw_line(hat + Vector2(-4, 6), hat + Vector2(-4, -8), Color(0.9, 0.9, 0.85), 1.6)
			draw_colored_polygon(PackedVector2Array([hat + Vector2(-3, -8), hat + Vector2(7, -5), hat + Vector2(-3, -2)]), Color(0.35, 0.85, 0.45))
			if big:
				_lbl(hat + Vector2(-60, 20), tr("Căn cứ"), 120, 14, Color(0.55, 0.95, 0.6), 4)

	# Bản đồ kho báu: vùng khoanh trên hải đồ (tâm lệch chỗ thật), dấu X khi đã đứng gần.
	if not Game.map_spot.is_empty() and _on("kho_bau"):
		var spot := Vector2(float(Game.map_spot.x), float(Game.map_spot.z))
		var off := Vector2.from_angle(fmod(spot.x * 0.013 + spot.y * 0.007, TAU)) * Treasure.CIRCLE * 0.55
		var tv := (spot + off - origin) / scale_m
		var tr_ := maxf(Treasure.CIRCLE / scale_m, 5.0)
		if absf(tv.x) < rad + tr_ and absf(tv.y) < rad + tr_:
			draw_arc(c + tv, tr_, 0, TAU, 32, Color(0.85, 0.45, 1.0), 2.0)
		if not big and Vector2(focus.x, focus.z).distance_to(spot) < 25.0:
			var xv := c + (spot - origin) / scale_m
			draw_line(xv + Vector2(-6, -6), xv + Vector2(6, 6), Color(1.0, 0.25, 0.2), 3.0)
			draw_line(xv + Vector2(-6, 6), xv + Vector2(6, -6), Color(1.0, 0.25, 0.2), 3.0)
		if big:
			var line := tr("Kho báu")
			_lbl(c + tv + Vector2(-60, -tr_ - 4), line, 120, 14, Color(0.9, 0.65, 1.0), 4)

	# Hang chiến hạm huyền thoại chưa hạ: dấu đầu lâu đỏ.
	for lid: String in Legends.LIST:
		if Legends.beaten(lid) or not _on("chien_ham"):
			continue
		var lp3 := Legends.lair(lid)
		var lv2 := (Vector2(lp3.x, lp3.z) - origin) / scale_m
		if not big and (absf(lv2.x) > rad - 8.0 or absf(lv2.y) > rad - 8.0):
			continue
		var at2 := c + lv2
		_mark(at2, 7.0)
		draw_circle(at2 + Vector2(0, -1), 6.0, Color(0.86, 0.22, 0.18))
		draw_rect(Rect2(at2 + Vector2(-3, 3), Vector2(6, 4)), Color(0.86, 0.22, 0.18))
		draw_circle(at2 + Vector2(-2.2, -1), 1.6, Color(0.08, 0.04, 0.04))
		draw_circle(at2 + Vector2(2.2, -1), 1.6, Color(0.08, 0.04, 0.04))
		if big:
			var ln := tr(str(Legends.LIST[lid].name))
			_lbl(at2 + Vector2(-80, 24), ln, 160, 14, Color(1.0, 0.45, 0.4), 4)

	# Tàu tướng: sao vàng, hải đồ lớn ghi tên người.
	var gen: Variant = world.get("general")
	if gen != null and is_instance_valid(gen) and not (gen as Ship).sinking:
		var gv2 := (Vector2((gen as Ship).global_position.x, (gen as Ship).global_position.z) - origin) / scale_m
		gv2 = _to_edge(gv2, rad - 8.0)
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + PI * i / 5.0
			star.append(c + gv2 + Vector2(cos(a), sin(a)) * (8.0 if i % 2 == 0 else 3.4))
		draw_colored_polygon(star, Color(1.0, 0.82, 0.2))
		if big:
			var gname := tr(str(Mates.info(str((gen as Ship).get_meta("general", ""))).get("name", "")))
			_lbl(c + gv2 + Vector2(-80, -12), gname, 160, 14, Color(1.0, 0.85, 0.35), 4)

	# Chai thư (scripts/bottles.gd): chai đã nhặt, vòng khoanh tin đồn.
	var bt: Variant = world.get("bottles")
	if bt != null and _on("kho_bau"):
		(bt as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)
	var rn: Variant = world.get("ruins")
	if rn != null and _on("kho_bau"):
		(rn as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)
	var ws: Variant = world.get("waysides")
	if ws != null:
		(ws as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)
	var il: Variant = world.get("inland")
	if il != null:
		(il as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)
	var lh: Variant = world.get("lighthouses")
	if lh != null:
		(lh as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)
	var fr: Variant = world.get("frost")
	if fr != null and _on("kho_bau"):
		(fr as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)
	var nt: Variant = world.get("north")
	if nt != null:
		(nt as Node).call("draw_map", self, c, origin, scale_m, rad, big, font)

	for l: Dictionary in world.get("loot"):
		var n: Node3D = l["node"]
		var lv := (Vector2(n.global_position.x, n.global_position.z) - origin) / scale_m
		if absf(lv.x) < rad - 3.0 and absf(lv.y) < rad - 3.0:
			draw_circle(c + lv, 2.5, Color(1.0, 0.9, 0.3))

	if not big:
		var mk: Dictionary = world.call("land_markers")
		for q3: Vector3 in mk["towers"]:
			var tv := (Vector2(q3.x, q3.z) - origin) / scale_m
			if absf(tv.x) < rad - 4.0 and absf(tv.y) < rad - 4.0:
				draw_rect(Rect2(c + tv - Vector2(4, 4), Vector2(8, 8)), Color(0.4, 0.8, 1.0))
		for q6: Vector3 in mk["sites"]:
			var sv2 := (Vector2(q6.x, q6.z) - origin) / scale_m
			if absf(sv2.x) < rad - 5.0 and absf(sv2.y) < rad - 5.0:
				var h := c + sv2
				var roof := PackedVector2Array([h + Vector2(-5, -1), h + Vector2(0, -6), h + Vector2(5, -1), h + Vector2(3.5, -1), h + Vector2(3.5, 4.5), h + Vector2(-3.5, 4.5), h + Vector2(-3.5, -1)])
				draw_colored_polygon(roof, Color(0.98, 0.93, 0.80))
				roof.append(roof[0])
				draw_polyline(roof, Color(0.18, 0.12, 0.08), 1.0)
		for q4: Vector3 in mk["chests"]:
			var cv2 := (Vector2(q4.x, q4.z) - origin) / scale_m
			if absf(cv2.x) < rad - 4.0 and absf(cv2.y) < rad - 4.0:
				draw_rect(Rect2(c + cv2 - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.85, 0.2))
		for q5: Vector3 in mk["foes"]:
			var fv2 := (Vector2(q5.x, q5.z) - origin) / scale_m
			if absf(fv2.x) < rad - 4.0 and absf(fv2.y) < rad - 4.0:
				draw_circle(c + fv2, 3.5, Color(0.95, 0.2, 0.15))

	# Mục tiêu nhiệm vụ: hình thoi vàng; vùng tìm kiếm là vòng tròn.
	var qs: Node = world.get("quests")
	if qs != null and qs.has_method("markers") and _on("nhiem_vu"):
		for mk: Dictionary in qs.call("markers"):
			var mp: Vector3 = mk["pos"]
			var mv := (Vector2(mp.x, mp.z) - origin) / scale_m
			var mc := Color(1.0, 0.78, 0.15) if bool(mk["story"]) else Color(1.0, 0.95, 0.7)
			if float(mk["r"]) > 0.0:
				var rr := float(mk["r"]) / scale_m
				if absf(mv.x) < rad + rr and absf(mv.y) < rad + rr:
					draw_arc(c + mv, rr, 0, TAU, 40, Color(mc, 0.85), 2.0)
			mv = _to_edge(mv, rad - 7.0)
			var q := c + mv
			if not (is_finite(q.x) and is_finite(q.y)) or size.x < 8.0:
				continue
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(5, 0), q + Vector2(0, 7), q + Vector2(-5, 0)]), mc)
			if big:
				_lbl(q + Vector2(-80, -10), tr(str(mk["label"])), 160, 14, mc, 4)

	# Đường người lái đang đi tới điểm đã đặt.
	var goal: Variant = world.get("course_goal")
	if goal != null:
		var gv := (Vector2((goal as Vector3).x, (goal as Vector3).z) - origin) / scale_m
		var route: Array = world.get("course_path")
		var from_ship: Ship = world.get("player_ship")
		var cc := Color(0.45, 1.0, 0.55)
		if is_instance_valid(from_ship):
			var prev := c + (Vector2(from_ship.global_position.x, from_ship.global_position.z) - origin) / scale_m
			for wp: Vector3 in (route if not route.is_empty() else [goal]):
				var nx := c + (Vector2(wp.x, wp.z) - origin) / scale_m
				draw_dashed_line(prev, nx, Color(cc, 0.8), 1.8, 6.0)
				prev = nx
		gv = _to_edge(gv, rad - 7.0)
		draw_arc(c + gv, 7.0, 0, TAU, 20, cc, 2.5)
		draw_circle(c + gv, 2.5, cc)

	# Tàu của người chơi (mũi tên) và nhân vật (chấm).
	var ps: Ship = world.get("player_ship")
	if is_instance_valid(ps):
		var pv2 := (Vector2(ps.global_position.x, ps.global_position.z) - origin) / scale_m
		var f := ps.forward()
		var d := Vector2(f.x, f.z).normalized()
		var n2 := Vector2(-d.y, d.x)
		var tip := c + pv2 + d * 9.0
		draw_colored_polygon(PackedVector2Array([tip, c + pv2 - d * 6.0 + n2 * 5.0, c + pv2 - d * 6.0 - n2 * 5.0]), Color(1, 1, 1))
	if not bool(world.call("player_at_sea")):
		var fv := (Vector2(focus.x, focus.z) - origin) / scale_m
		draw_circle(c + fv, 4.0, Color(0.3, 1.0, 0.4))

	_flush_labels(font)
	if not round_view:
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), Color(0.85, 0.70, 0.35), false, 2.5)
		draw_string(font, c + Vector2(-5, -size.y * 0.5 + 16), tr("B"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.9, 0.6))
