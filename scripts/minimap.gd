extends Control
## Bản đồ tròn ở góc màn hình, hướng Bắc (-Z) ở trên; HUD cắt bằng mặt nạ và vẽ vành. Hải đồ lớn: scripts/sea_chart.gd.
## Ba lớp: biển + đất (_draw), mây chỗ chưa đi tới (_cloud), dấu và người (_top, luôn nằm trên mây).

const LAND_M := 170.0          # bán kính nhìn thấy lúc đi bộ (m)
const SEA_M := 1100.0          # lúc đi biển; mây chỉ che được ngoài Charts.SEA_R nên bờ gần tàu lúc nào cũng thấy

var world: Node
var _cloud: ColorRect
var _top: Control
var _redraw_t := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud = ColorRect.new()
	_cloud.material = ChartView.cloud_material()
	_top = Control.new()
	for c: Control in [_cloud, _top]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_top.draw.connect(_draw_top)
	var m := _cloud.material as ShaderMaterial
	m.set_shader_parameter("puff", 16.0)
	m.set_shader_parameter("ink", 0.0)
	m.set_shader_parameter("drop", 3.0)
	m.set_shader_parameter("light", Color(0.80, 0.84, 0.86))
	m.set_shader_parameter("shade", Color(0.52, 0.59, 0.64))


## Vẽ lại tối đa ~15 lần / giây, và chỉ khi thật sự đang hiện.
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_redraw_t -= delta
	if _redraw_t <= 0.0:
		_redraw_t = 1.0 / 15.0
		var per := _scale()
		var m := _cloud.material as ShaderMaterial
		m.set_shader_parameter("mask_b", Game.fog.texture())
		m.set_shader_parameter("origin", _origin() - size * 0.5 * per)
		m.set_shader_parameter("area", size)
		m.set_shader_parameter("mpp", per)
		queue_redraw()
		_top.queue_redraw()


func _origin() -> Vector2:
	var p: Vector3 = world.call("focus_position")
	return Vector2(p.x, p.z)


## Mét trên một điểm ảnh.
func _scale() -> float:
	return (SEA_M if bool(world.call("player_aboard")) else LAND_M) / maxf(minf(size.x, size.y) * 0.5, 1.0)


func _seen(p: Vector3) -> bool:
	return Game.fog.seen(p.x, p.z)


func _draw() -> void:
	if world == null:
		return
	var c := size * 0.5
	var rad := minf(size.x, size.y) * 0.5
	var scale_m := _scale()
	var origin := _origin()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.20, 0.30, 0.85))
	# Lục địa tây nam: một dải bờ dài, vẽ trước các đảo.
	var ml: Variant = world.get("mainland")
	if ml != null:
		var mpts := PackedVector2Array()
		for q0: Vector2 in (ml as Mainland).map_outline():
			mpts.append(c + (q0 - origin) / scale_m)
		var mknown: bool = Game.discovered.has("dat_lien")
		var mcol := Color(0.74, 0.70, 0.50) if mknown else Color(0.45, 0.47, 0.45, 0.8)
		draw_colored_polygon(mpts, mcol)
		(ml as Mainland).draw_map(self, c, origin, scale_m, rad)   # O2: đường bộ, thành phố, làng
	# Lãnh hải các nước: vòng màu nhạt quanh cảng.
	for isl0: Island in world.get("islands"):
		var nid: String = Nations.PORT_NATION.get(str(isl0.def["id"]), "")
		if nid == "":
			continue
		var zc := (Vector2(isl0.position.x, isl0.position.z) - origin) / scale_m
		var zr := Nations.zone_r(isl0) / scale_m
		if absf(zc.x) > rad + zr or absf(zc.y) > rad + zr:
			continue
		var zcol: Color = Nations.LIST[nid]["map"]
		draw_circle(c + zc, zr, Color(zcol.r, zcol.g, zcol.b, 0.06))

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
			isl.call("draw_map", self, c, origin, scale_m, rad, known)   # AF5: đầm, lối mòn, tên các nơi trên đảo lớn


## Dấu và người: vẽ trên lớp mây.
func _draw_top() -> void:
	if world == null:
		return
	var ci := _top
	var c := size * 0.5
	var rad := minf(size.x, size.y) * 0.5
	var scale_m := _scale()
	var origin := _origin()
	var focus: Vector3 = world.call("focus_position")
	for isl: Island in world.get("islands"):
		if isl.has_port and _seen(isl.pier_end):
			var pv := (Vector2(isl.pier_end.x, isl.pier_end.z) - origin) / scale_m
			if absf(pv.x) < rad - 4.0 and absf(pv.y) < rad - 4.0:
				ci.draw_circle(c + pv, 4.5, Color(1.0, 0.85, 0.2))
				ci.draw_arc(c + pv, 4.5, 0, TAU, 12, Color(0.2, 0.1, 0.0), 1.2)

	# Nhà có manh mối: hình mái nhà xanh; ra ngoài tầm nhìn thì ghim ở vành.
	for cl: Dictionary in Burglary.clues():
		var hv0 := (Vector2((cl["pos"] as Vector3).x, (cl["pos"] as Vector3).z) - origin) / scale_m
		if hv0.length() * scale_m > 400.0:
			continue
		var hv1 := c + hv0.limit_length(rad - 9.0)
		var roof := PackedVector2Array([hv1 + Vector2(-6, 0), hv1 + Vector2(0, -6.5), hv1 + Vector2(6, 0), hv1 + Vector2(4, 0), hv1 + Vector2(4, 5.5), hv1 + Vector2(-4, 5.5), hv1 + Vector2(-4, 0)])
		ci.draw_colored_polygon(roof, UIStyle.GREEN)
		roof.append(roof[0])
		ci.draw_polyline(roof, Color(0.05, 0.12, 0.05), 1.4, true)

	for site: Node3D in world.get("dive_sites"):
		var sd: Dictionary = site.get("def")
		if not Game.wrecks.has(str(sd["id"])):
			continue
		var sv := (Vector2(float(sd["x"]), float(sd["z"])) - origin) / scale_m
		if absf(sv.x) > rad - 5.0 or absf(sv.y) > rad - 5.0:
			continue
		var wc := Color(0.45, 0.9, 1.0)
		ci.draw_line(c + sv + Vector2(-5, -5), c + sv + Vector2(5, 5), wc, 2.5)
		ci.draw_line(c + sv + Vector2(-5, 5), c + sv + Vector2(5, -5), wc, 2.5)

	var hn: Variant = world.get("hunt")
	if hn != null:
		for hz: Dictionary in Hunt.ZONES:
			var hp3: Vector3 = hz["pos"]
			var hv := (Vector2(hp3.x, hp3.z) - origin) / scale_m
			var hr := float(hz["r"]) / scale_m
			if absf(hv.x) > rad + hr or absf(hv.y) > rad + hr or not _seen(hp3):
				continue
			var hc := Color(1.0, 0.6, 0.2)
			ci.draw_arc(c + hv, maxf(hr, 6.0), 0, TAU, 32, hc, 2.0)
			ci.draw_line(c + hv + Vector2(-4, 0), c + hv + Vector2(4, 0), hc, 2.0)
			ci.draw_line(c + hv + Vector2(0, -4), c + hv + Vector2(0, 4), hc, 2.0)

	var fts: Variant = world.get("forts")
	if fts is Array:
		for fo: Node3D in fts:
			if not is_instance_valid(fo):
				continue
			var fv := (Vector2(fo.global_position.x, fo.global_position.z) - origin) / scale_m
			if absf(fv.x) > rad - 6.0 or absf(fv.y) > rad - 6.0 or not _seen(fo.global_position):
				continue
			var fc := Color(0.95, 0.3, 0.2) if bool(fo.call("is_hostile")) else Color(0.4, 0.95, 0.45)
			ci.draw_rect(Rect2(c + fv - Vector2(6, 6), Vector2(12, 12)), Color(0, 0, 0, 0.8))
			ci.draw_rect(Rect2(c + fv - Vector2(5, 5), Vector2(10, 10)), fc)

	for e: Ship in world.get("enemies"):
		if not is_instance_valid(e) or e.sinking:
			continue
		var ev := (Vector2(e.global_position.x, e.global_position.z) - origin) / scale_m
		if absf(ev.x) > rad - 3.0 or absf(ev.y) > rad - 3.0:
			continue
		if e.global_position.distance_to(focus) > (1800.0 if Economy.level("gear", "nhom") >= 1 else 900.0):
			continue
		if not e.is_target():      # đã chiếm, đang cháy bỏ trống: chấm xám nhỏ
			ci.draw_circle(c + ev, 2.5, Color(0.55, 0.55, 0.55))
			continue
		ci.draw_circle(c + ev, 3.5, Color(0.95, 0.2, 0.15) if e.faction == "pirate" else (Color(1, 1, 1) if e.faction == "navy" else Color(0.35, 0.65, 1.0)))

	# Vòi rồng (vòng trắng xoáy) và sóng độc (vạch trắng kèm hướng chạy).
	for sp_v: Variant in world.get("spouts"):
		if is_instance_valid(sp_v):
			var sv := (Vector2((sp_v as Node3D).position.x, (sp_v as Node3D).position.z) - origin) / scale_m
			if absf(sv.x) < rad and absf(sv.y) < rad:
				ci.draw_arc(c + sv, maxf(Waterspout.PULL_R / scale_m, 4.0), 0, TAU, 24, Color(1, 1, 1, 0.5), 1.2)
				ci.draw_arc(c + sv, 3.5, 0, PI * 1.5, 12, Color.WHITE, 2.0)
	for wv_v: Variant in world.get("waves_out"):
		if is_instance_valid(wv_v):
			var wn := wv_v as RogueWave
			var wd := Vector2(wn.dir.x, wn.dir.z)
			var mid := (Vector2(wn.position.x, wn.position.z) - origin) / scale_m
			var half := Vector2(-wd.y, wd.x) * (RogueWave.WIDTH * 0.5 / scale_m)
			if absf(mid.x) < rad and absf(mid.y) < rad:
				ci.draw_line(c + mid - half, c + mid + half, Color.WHITE, 2.5)
				ci.draw_line(c + mid, c + mid + wd * 9.0, Color(1.0, 0.5, 0.4), 2.0)

	# Căn cứ: lá cờ xanh.
	var hm_isl: Island = world.call("home_island")
	if hm_isl != null:
		var hv2 := (Vector2(hm_isl.position.x, hm_isl.position.z) - origin) / scale_m
		if absf(hv2.x) < rad - 6.0 and absf(hv2.y) < rad - 6.0:
			var hat := c + hv2
			ci.draw_line(hat + Vector2(-4, 6), hat + Vector2(-4, -8), Color(0.9, 0.9, 0.85), 1.6)
			ci.draw_colored_polygon(PackedVector2Array([hat + Vector2(-3, -8), hat + Vector2(7, -5), hat + Vector2(-3, -2)]), Color(0.35, 0.85, 0.45))

	# Kho báu: vùng khoanh khi mới nghe tin (tâm lệch chỗ thật), dấu X khi đã thấy tận mắt.
	for hid: String in Charts.places:
		var hoard: Dictionary = Charts.places[hid]
		if hoard["kind"] != "kho":
			continue
		var st := Charts.state(hid)
		if st == Charts.HEARD:
			var tv := (Charts.ring_center(hid) - origin) / scale_m
			var tr_ := maxf(Treasure.CIRCLE / scale_m, 5.0)
			if tv.length() < rad + tr_:
				ci.draw_arc(c + tv, tr_, 0, TAU, 32, Color(0.85, 0.45, 1.0), 2.0)
		elif st == Charts.FOUND:
			var xv: Vector2 = (hoard["at"] - origin) / scale_m
			if xv.length() < rad - 6.0:
				ci.draw_line(c + xv + Vector2(-6, -6), c + xv + Vector2(6, 6), Color(1.0, 0.25, 0.2), 3.0)
				ci.draw_line(c + xv + Vector2(-6, 6), c + xv + Vector2(6, -6), Color(1.0, 0.25, 0.2), 3.0)

	# Hang chiến hạm huyền thoại chưa hạ: dấu đầu lâu đỏ.
	for lid: String in Legends.LIST:
		if Legends.beaten(lid) or not _seen(Legends.lair(lid)):
			continue
		var lp3 := Legends.lair(lid)
		var lv2 := (Vector2(lp3.x, lp3.z) - origin) / scale_m
		if absf(lv2.x) > rad - 8.0 or absf(lv2.y) > rad - 8.0:
			continue
		var at2 := c + lv2
		ci.draw_circle(at2 + Vector2(0, -1), 6.0, Color(0.86, 0.22, 0.18))
		ci.draw_rect(Rect2(at2 + Vector2(-3, 3), Vector2(6, 4)), Color(0.86, 0.22, 0.18))
		ci.draw_circle(at2 + Vector2(-2.2, -1), 1.6, Color(0.08, 0.04, 0.04))
		ci.draw_circle(at2 + Vector2(2.2, -1), 1.6, Color(0.08, 0.04, 0.04))

	# Tàu tướng: sao vàng.
	var gen: Variant = world.get("general")
	if gen != null and is_instance_valid(gen) and not (gen as Ship).sinking:
		var gv2 := (Vector2((gen as Ship).global_position.x, (gen as Ship).global_position.z) - origin) / scale_m
		gv2 = gv2.limit_length(rad - 8.0)
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + PI * i / 5.0
			star.append(c + gv2 + Vector2(cos(a), sin(a)) * (8.0 if i % 2 == 0 else 3.4))
		ci.draw_colored_polygon(star, Color(1.0, 0.82, 0.2))
	# Chai thư (scripts/bottles.gd): chai đã nhặt, vòng khoanh tin đồn.
	var bt: Variant = world.get("bottles")
	if bt != null:
		(bt as Node).call("draw_map", ci, c, origin, scale_m, rad)
	var rn: Variant = world.get("ruins")
	if rn != null:
		(rn as Node).call("draw_map", ci, c, origin, scale_m, rad)
	var ws: Variant = world.get("waysides")
	if ws != null:
		(ws as Node).call("draw_map", ci, c, origin, scale_m, rad)
	var il: Variant = world.get("inland")
	if il != null:
		(il as Node).call("draw_map", ci, c, origin, scale_m, rad)
	var lh: Variant = world.get("lighthouses")
	if lh != null:
		(lh as Node).call("draw_map", ci, c, origin, scale_m, rad)
	var fr: Variant = world.get("frost")
	if fr != null:
		(fr as Node).call("draw_map", ci, c, origin, scale_m, rad)
	var nt: Variant = world.get("north")
	if nt != null:
		(nt as Node).call("draw_map", ci, c, origin, scale_m, rad)

	for l: Dictionary in world.get("loot"):
		var n: Node3D = l["node"]
		var lv := (Vector2(n.global_position.x, n.global_position.z) - origin) / scale_m
		if absf(lv.x) < rad - 3.0 and absf(lv.y) < rad - 3.0:
			ci.draw_circle(c + lv, 2.5, Color(1.0, 0.9, 0.3))

	var near: Dictionary = world.call("land_markers")
	for q3: Vector3 in near["towers"]:
		var tv := (Vector2(q3.x, q3.z) - origin) / scale_m
		if absf(tv.x) < rad - 4.0 and absf(tv.y) < rad - 4.0:
			ci.draw_rect(Rect2(c + tv - Vector2(4, 4), Vector2(8, 8)), Color(0.4, 0.8, 1.0))
	for q6: Vector3 in near["sites"]:
		var sv2 := (Vector2(q6.x, q6.z) - origin) / scale_m
		if absf(sv2.x) < rad - 5.0 and absf(sv2.y) < rad - 5.0:
			var h := c + sv2
			var roof := PackedVector2Array([h + Vector2(-5, -1), h + Vector2(0, -6), h + Vector2(5, -1), h + Vector2(3.5, -1), h + Vector2(3.5, 4.5), h + Vector2(-3.5, 4.5), h + Vector2(-3.5, -1)])
			ci.draw_colored_polygon(roof, Color(0.98, 0.93, 0.80))
			roof.append(roof[0])
			ci.draw_polyline(roof, Color(0.18, 0.12, 0.08), 1.0)
	for q4: Vector3 in near["chests"]:
		var cv2 := (Vector2(q4.x, q4.z) - origin) / scale_m
		if absf(cv2.x) < rad - 4.0 and absf(cv2.y) < rad - 4.0:
			ci.draw_rect(Rect2(c + cv2 - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.85, 0.2))
	for q5: Vector3 in near["foes"]:
		var fv2 := (Vector2(q5.x, q5.z) - origin) / scale_m
		if absf(fv2.x) < rad - 4.0 and absf(fv2.y) < rad - 4.0:
			ci.draw_circle(c + fv2, 3.5, Color(0.95, 0.2, 0.15))

	# Mục tiêu nhiệm vụ: hình thoi vàng; vùng tìm kiếm là vòng tròn.
	var qs: Node = world.get("quests")
	if qs != null and qs.has_method("markers"):
		for mk: Dictionary in qs.call("markers"):
			var mp: Vector3 = mk["pos"]
			var mv := (Vector2(mp.x, mp.z) - origin) / scale_m
			var mc := Color(1.0, 0.78, 0.15) if bool(mk["story"]) else Color(1.0, 0.95, 0.7)
			if float(mk["r"]) > 0.0:
				var rr := float(mk["r"]) / scale_m
				if absf(mv.x) < rad + rr and absf(mv.y) < rad + rr:
					ci.draw_arc(c + mv, rr, 0, TAU, 40, Color(mc, 0.85), 2.0)
			mv = mv.limit_length(rad - 7.0)
			var q := c + mv
			if not (is_finite(q.x) and is_finite(q.y)) or size.x < 8.0:
				continue
			ci.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(5, 0), q + Vector2(0, 7), q + Vector2(-5, 0)]), mc)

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
				ci.draw_dashed_line(prev, nx, Color(cc, 0.8), 1.8, 6.0)
				prev = nx
		gv = gv.limit_length(rad - 7.0)
		ci.draw_arc(c + gv, 7.0, 0, TAU, 20, cc, 2.5)
		ci.draw_circle(c + gv, 2.5, cc)

	# Tàu của người chơi (mũi tên) và nhân vật (chấm).
	var ps: Ship = world.get("player_ship")
	if is_instance_valid(ps):
		var pv2 := (Vector2(ps.global_position.x, ps.global_position.z) - origin) / scale_m
		var f := ps.forward()
		var d := Vector2(f.x, f.z).normalized()
		var n2 := Vector2(-d.y, d.x)
		var tip := c + pv2 + d * 9.0
		ci.draw_colored_polygon(PackedVector2Array([tip, c + pv2 - d * 6.0 + n2 * 5.0, c + pv2 - d * 6.0 - n2 * 5.0]), Color(1, 1, 1))
	if not bool(world.call("player_at_sea")):
		var fv := (Vector2(focus.x, focus.z) - origin) / scale_m
		ci.draw_circle(c + fv, 4.0, Color(0.3, 1.0, 0.4))
