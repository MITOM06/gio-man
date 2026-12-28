class_name PowderKeg
extends Node3D
## L3: thùng thuốc nổ người chơi gài lên tàu địch (phím G khi đang đứng trên tàu nó, hoặc [F] ngay trong
## kho thuốc súng của nó). Châm ngòi FUSE giây (tia lửa, tiếng xèo xèo, đèn chập chờn) rồi nổ dây chuyền:
##  - quả nổ chính: cầu lửa, sóng xung kích, thân tàu nát, ai đứng gần chết, lửa bén boong;
##  - 1–3 tiếng nổ phụ dọc boong ngay sau đó (thùng thuốc, đạn pháo bắt lửa), mỗi chỗ một đám cháy;
##  - gài trong / sát kho thuốc súng: cả tàu nổ tung và chìm nhanh.
## Sóng xung kích đánh cả người chơi và tàu mình, mạnh yếu theo khoảng cách (rung màn hình do FX.explosion lo).
## Tàu chìm vì thuốc nổ tính là người chơi đánh chìm (attacker = tàu người chơi).

const MAX := 3                  # mang theo tối đa
const PRICE := 240              # giá một thùng ở cảng (tab Vũ khí)
const FUSE := 10.0              # giây từ lúc châm ngòi tới lúc nổ
const RADIUS := 13.0            # tầm sóng xung kích gây thương tích cho người (thùng thường)
const POWDER_RADIUS := 22.0     # ... khi kho thuốc súng nổ theo
const SHIP_RADIUS := 18.0       # tầm sóng xung kích làm hư tàu khác (tính tới mép thân tàu)
const POWDER_SHIP_RADIUS := 30.0

var ship: Ship                  # tàu bị gài
var world: Node
var powder := false             # nằm trong / sát kho thuốc súng
var fuse := FUSE                # ngòi của thùng này (giây); nhiệm vụ phá tàu neo dùng ngòi cháy chậm (scripts/sabotage.gd)
var t := 0.0
var exploded := false
var out := false                # lính đã dập ngòi: thùng còn đó, người chơi châm lại được (relight)

var _model: Node3D
var _fuse: MeshInstance3D
var _tip: Node3D
var _sparks: Node3D
var _light: OmniLight3D
var _audio: AudioStreamPlayer3D
var _top := 0.6                 # độ cao nắp thùng (cục bộ)
var _chain: Array = []          # các tiếng nổ phụ còn chờ: {at (cục bộ tàu), t, scale}
var _chain_t := 0.0
var _hits := {}                 # tổng kết (cho kịch bản thử): killed, ship_dmg, own_dmg, player_dmg

static var _sizzle: AudioStreamWAV
static var _fuse_mesh: CylinderMesh
static var _tip_mesh: SphereMesh


## Thả tài nguyên dùng chung (gọi khi thế giới bị huỷ).
static func release() -> void:
	_sizzle = null
	_fuse_mesh = null
	_tip_mesh = null


## Vị trí (cục bộ tàu) nằm trong hoặc sát kho thuốc súng (cùng tầng hoặc ngay tầng trên, lệch dọc ≤ 2 m).
static func near_powder(p: Dictionary, lp: Vector3) -> bool:
	var lv := ShipLayout.deck_of(p, lp)
	if lv < 1:
		return false
	for r: Dictionary in ShipLayout.rooms(p):
		if str(r.kind) == "thuoc_sung" and absi(int(r.level) - lv) <= 1 and lp.z > float(r.z0) - 2.0 and lp.z < float(r.z1) + 2.0:
			return true
	return false


func _ready() -> void:
	_model = TownKit.wrap("barrel")
	_model.scale = Vector3.ONE * 0.58
	add_child(_model)
	_top = _top_of(_model) + 0.02
	# Đai sắt sẫm quanh bụng thùng: nhìn ra thùng thuốc nổ chứ không phải thùng rượu.
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.0
	bm.bottom_radius = 1.0
	bm.height = 1.0
	bm.radial_segments = 16
	bm.rings = 1
	band.mesh = bm
	band.material_override = Human.flat(Color(0.12, 0.10, 0.09), 0.6)
	var r := _radius_of(_model)
	band.scale = Vector3(r * 0.98, 0.06, r * 0.98)
	band.position = Vector3(0, _top * 0.5, 0)
	add_child(band)
	# Ngòi: sợi dây sẫm cắm trên nắp, cháy ngắn dần.
	if _fuse_mesh == null:
		_fuse_mesh = CylinderMesh.new()
		_fuse_mesh.top_radius = 0.018
		_fuse_mesh.bottom_radius = 0.022
		_fuse_mesh.height = 1.0
		_fuse_mesh.radial_segments = 5
		_fuse_mesh.rings = 1
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.20, 0.15, 0.10)
		fm.roughness = 1.0
		_fuse_mesh.material = fm
		_tip_mesh = SphereMesh.new()
		_tip_mesh.radius = 0.045
		_tip_mesh.height = 0.09
		_tip_mesh.radial_segments = 8
		_tip_mesh.rings = 4
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.albedo_color = Color(1.0, 0.75, 0.35)
		tm.emission_enabled = true
		tm.emission = Color(1.0, 0.55, 0.15)
		tm.emission_energy_multiplier = 4.0
		_tip_mesh.material = tm
	_fuse = MeshInstance3D.new()
	_fuse.mesh = _fuse_mesh
	_fuse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fuse.rotation = Vector3(0.0, 0.0, 0.35)
	add_child(_fuse)
	_tip = Node3D.new()
	add_child(_tip)
	var tip_mi := MeshInstance3D.new()
	tip_mi.mesh = _tip_mesh
	tip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tip.add_child(tip_mi)
	_sparks = FX.fuse_sparks(_tip)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.25)
	_light.omni_range = 4.5
	_light.shadow_enabled = false
	_tip.add_child(_light)
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = _sizzle_stream()
	_audio.bus = "SFX"
	_audio.unit_size = 3.0
	_audio.max_distance = 60.0
	_audio.volume_db = -2.0
	_tip.add_child(_audio)
	_audio.play()
	_pose_fuse()


## Đỉnh khối mô hình (đơn vị cục bộ của nút này).
func _top_of(n: Node3D) -> float:
	var top := 0.0
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb := m.get_aabb()
		var xf := n.transform * _rel(n, m)
		for i in 8:
			top = maxf(top, (xf * bb.get_endpoint(i)).y)
	return top if top > 0.05 else 0.6


func _radius_of(n: Node3D) -> float:
	var r := 0.0
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb := m.get_aabb()
		var xf := n.transform * _rel(n, m)
		for i in 8:
			var q := xf * bb.get_endpoint(i)
			r = maxf(r, maxf(absf(q.x), absf(q.z)))
	return r if r > 0.05 else 0.3


## Biến đổi từ nút gốc n tới nút con c.
func _rel(n: Node3D, c: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = c
	while cur != null and cur != n:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Ngòi ngắn dần theo thời gian còn lại; đầu ngòi (tia lửa, đèn, tiếng) bám theo.
func _pose_fuse() -> void:
	var left := clampf(1.0 - t / fuse, 0.0, 1.0)
	var length := 0.04 + 0.42 * left
	var dir := Vector3(-sin(0.35), cos(0.35), 0.0)
	_fuse.scale = Vector3(1.0, length, 1.0)
	_fuse.position = Vector3(0, _top, 0) + dir * length * 0.5
	_tip.position = Vector3(0, _top, 0) + dir * length


## Giây còn lại tới lúc nổ (âm = đã nổ).
func time_left() -> float:
	return fuse - t if not exploded else -1.0


func _process(delta: float) -> void:
	if exploded:
		_run_chain(delta)
		return
	if not is_instance_valid(ship):
		queue_free()
		return
	if out:
		return
	t += delta
	_pose_fuse()
	# Đèn chập chờn, càng gần lúc nổ tiếng xèo càng gắt.
	_light.light_energy = 1.4 + 1.3 * absf(sin(t * 23.0) * sin(t * 7.3 + 1.0))
	_audio.pitch_scale = 1.0 + 0.35 * smoothstep(fuse - 3.0, fuse, t)
	if t >= fuse:
		_blow()


## Lính dập tắt ngòi (scripts/sabotage.gd): còn mẩu ngòi cụt, hết tia lửa, đèn, tiếng xèo.
func snuff() -> void:
	if exploded or out:
		return
	out = true
	_tip.visible = false
	_audio.stop()
	Sfx.play("splash", global_position, -12.0, 1.6)


## Người chơi châm lại ngòi cho cháy thêm f giây (không tốn thùng mới).
func relight(f: float) -> void:
	if exploded or not out:
		return
	out = false
	fuse = f
	t = 0.0
	_tip.visible = true
	_audio.play()
	_pose_fuse()


# ---------- Nổ ----------

func _blow() -> void:
	exploded = true
	var s := ship
	var by: Node = world.get("player_ship")
	var at := global_position + Vector3.UP * 0.5
	var lp := position
	# Rời khỏi tàu: chuỗi nổ phụ vẫn chạy dù tàu chìm mất trước.
	var w := world as Node3D
	reparent(w, true)
	_model.visible = false
	for c: Node in get_children():
		if c != _model:
			c.queue_free()
	var p: Dictionary = s.prof
	var paint: Color = ShipBuilder.colors(s.spec, s.faction)["hull"]
	if powder:
		_powder_blast(s, at, lp, by, paint)
	else:
		_keg_blast(s, at, lp, by, paint)
	# Nổ phụ dọc boong (thùng thuốc, đạn pháo, chum dầu bắt lửa), mỗi tiếng cách nhau vài phần giây.
	var n := 3 if powder else randi_range(1, 3)
	var rng := ShipLayout.deck_range(p)
	var delay := 0.0
	for i in n:
		delay += randf_range(0.28, 0.6) if powder else randf_range(0.35, 0.75)
		var tz := clampf(ShipLayout.t_of(p, lp.z) + randf_range(0.14, 0.32) * (1.0 if i % 2 == 0 else -1.0), rng.x + 0.05, rng.y - 0.05)
		var z := ShipLayout.z_of(p, tz)
		var x := randf_range(-0.55, 0.55) * ShipLayout.deck_half_width(p, z)
		var dl := ShipLayout.off_hole(p, Vector3(x, ShipLayout.floor_y(p, x, z), z))
		_chain.append({"at": dl, "t": delay, "scale": randf_range(0.9, 1.15) if powder else randf_range(0.6, 0.85)})


## Quả nổ chính của một thùng (không dính kho thuốc súng).
func _keg_blast(s: Ship, at: Vector3, lp: Vector3, by: Node, paint: Color) -> void:
	var p: Dictionary = s.prof
	var below := ShipLayout.deck_of(p, lp) > 0
	# Dưới hầm: quả cầu lửa trồi lên qua mặt boong ngay trên.
	var fx_at := at
	if below:
		fx_at = s.visual.global_transform * Vector3(lp.x, ShipBuilder.deck_y(p, ShipLayout.t_of(p, lp.z)) + 0.3, lp.z)
	FX.explosion(w_node(), fx_at, 1.45)
	FX.shock_ring(w_node(), fx_at, 46.0)
	Sfx.play("cannon_big", fx_at, 6.0)
	Sfx.play("hit", fx_at, 6.0)
	Splinters.pool(w_node()).spray(fx_at + Vector3.UP * 0.6, Vector3.UP, 26, paint.lerp(FX.RAW_WOOD, 0.2), FX.RAW_WOOD, 1.8, 1.2, 0.0)
	# Thân tàu: nổ dưới hầm đau hơn (phá vỏ, nước tràn vào).
	var dmg := (s.max_hp * 0.30 + 40.0) * (1.35 if below else 1.0)
	_damage_ship(s, dmg, at, by)
	_fire_at(s, lp)
	if below and is_instance_valid(s) and not s.sinking:
		s.add_leak()
	_shock(at, RADIUS, SHIP_RADIUS, 1.0, s)


## Kho thuốc súng nổ theo: cả tàu tung lên, gãy, chìm nhanh.
func _powder_blast(s: Ship, at: Vector3, lp: Vector3, by: Node, paint: Color) -> void:
	var p: Dictionary = s.prof
	var deck_at: Vector3 = s.visual.global_transform * Vector3(0.0, ShipBuilder.deck_y(p, ShipLayout.t_of(p, lp.z)) + 0.3, lp.z)
	FX.explosion(w_node(), deck_at, 2.1)
	FX.explosion(w_node(), at, 1.2)
	FX.shock_ring(w_node(), deck_at, 80.0)
	FX.shake(1.2, 1.6, deck_at, 340.0)
	Sfx.play("cannon_big", deck_at, 8.0)
	Sfx.play("sink", deck_at, 6.0)
	Splinters.pool(w_node()).spray(deck_at + Vector3.UP, Vector3.UP, 60, paint.lerp(FX.RAW_WOOD, 0.2), FX.RAW_WOOD, 2.6, 1.7, 0.0)
	# Ván boong bốc cháy dọc thân trước khi chìm.
	for k in 3:
		_fire_at(s, Vector3(0, 0, ShipLayout.z_of(p, 0.25 + 0.22 * k)), true)
	s.sink_speed = 2.6
	s.set_meta("no_splash", true)   # sóng nổ của kho thuốc đã tính riêng ở _shock
	_damage_ship(s, s.max_hp * 3.0 + 100.0, at, by)
	_shock(deck_at, POWDER_RADIUS, POWDER_SHIP_RADIUS, 2.0, s)
	# Ai ở dưới hầm cũng không sống nổi.
	for c_v: Variant in s.crew:
		if is_instance_valid(c_v) and c_v.alive and ShipLayout.deck_of(p, (c_v as Node3D).position) > 0:
			c_v.hurt(999.0, null, "cannon")
			_hits.killed = int(_hits.get("killed", 0)) + (0 if c_v.alive else 1)
	s.crew_count = 0


func w_node() -> Node:
	return world


## Trừ máu tàu bị gài; tính công cho tàu người chơi.
func _damage_ship(s: Ship, dmg: float, at: Vector3, by: Node) -> void:
	if not is_instance_valid(s) or s.sinking:
		return
	var hp0 := s.hp
	s.keg_hit = true
	s.keeps_afloat = false
	s.take_damage(dmg, at, by)
	_hits.ship_dmg = float(_hits.get("ship_dmg", 0.0)) + (hp0 - s.hp)


## Một đám cháy ở vị trí cục bộ lp (đưa lên mặt boong nếu nằm dưới hầm).
func _fire_at(s: Ship, lp: Vector3, force := false) -> void:
	if not is_instance_valid(s) or (s.hazards.size() >= 8 and not force):
		return
	var p: Dictionary = s.prof
	var z := clampf(lp.z, ShipLayout.z_of(p, 0.15), ShipLayout.z_of(p, 0.85))
	var x := clampf(lp.x, -ShipLayout.deck_half_width(p, z) * 0.6, ShipLayout.deck_half_width(p, z) * 0.6)
	s.add_hazard("fire", ShipLayout.off_hole(p, Vector3(x, ShipLayout.floor_y(p, x, z), z)), 0)


## Sóng xung kích: người (mọi Fighter quanh đó, kể cả thuỷ thủ mình) chết / bị thương theo khoảng cách,
## người chơi bị thương và bị hất ra, tàu khác (kể cả tàu mình) hư theo khoảng cách tới mép thân.
## power: 1 = thùng thường, 2 = kho thuốc súng.
func _shock(at: Vector3, r_people: float, r_ship: float, power: float, self_ship: Ship) -> void:
	var kill_r := r_people * 0.36
	var killed := 0
	for c_v: Variant in world.get("combatants"):
		if not is_instance_valid(c_v) or not (c_v is Fighter) or not c_v.alive:
			continue
		var f: Fighter = c_v
		var d := f.global_position.distance_to(at)
		if d > r_people:
			continue
		var k := 1.0 - d / r_people
		f.hurt(999.0 if d < kill_r else 120.0 * power * k * k, null, "cannon")
		if not f.alive:
			killed += 1
	# Tàu chưa dựng người (ở xa): trừ thẳng vào số người.
	if is_instance_valid(self_ship) and not self_ship.crew_spawned and self_ship.crew_count > 0:
		var lost := mini(self_ship.crew_count, int(ceil(self_ship.crew_count * (0.25 * power))))
		self_ship.crew_count -= lost
		killed += lost
	_hits.killed = int(_hits.get("killed", 0)) + killed
	# Người chơi.
	var ch: Node3D = world.get("character")
	if is_instance_valid(ch) and bool(ch.get("active")) and bool(ch.get("alive")):
		var d2 := (ch.global_position + Vector3.UP).distance_to(at)
		if d2 < r_people:
			var k2 := 1.0 - d2 / r_people
			var dmg := (100.0 + 20.0 * (power - 1.0)) * k2 * k2
			# Lặn dưới nước thì nước chặn bớt sóng nổ.
			if bool(ch.get("underwater")):
				dmg *= 0.35
			_hits.player_dmg = float(_hits.get("player_dmg", 0.0)) + dmg
			ch.call("blast_hit", at, dmg, k2)
			var hud: Node = world.get("hud")
			if hud != null and hud.has_method("blast_flash"):
				hud.call("blast_flash", k2)
	# Tàu khác trong tầm (tàu mình áp mạn bên cạnh thì dính nặng).
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var o := n as Ship
		if o == null or o == self_ship or o.sinking:
			continue
		var local := o.to_local(at)
		var edge := Vector2(maxf(absf(local.x) - o.half_beam, 0.0), maxf(absf(local.z) - o.half_len, 0.0)).length()
		if edge >= r_ship:
			continue
		var k3 := 1.0 - edge / r_ship
		var odmg := (26.0 if power < 1.5 else 60.0) * k3 * (1.0 + o.max_hp / 1500.0)
		var hp0 := o.hp
		o.take_damage(odmg, o.global_position + (at - o.global_position).normalized() * o.half_beam + Vector3.UP * 2.0, self_ship if is_instance_valid(self_ship) else null)
		o.kick(signf(local.x) * -0.06 * k3 * power, 0.02 * k3)
		if o == world.get("player_ship"):
			_hits.own_dmg = float(_hits.get("own_dmg", 0.0)) + (hp0 - o.hp)


## Chuỗi nổ phụ sau quả nổ chính, rồi tự xoá.
func _run_chain(delta: float) -> void:
	_chain_t += delta
	var s := ship
	for e: Dictionary in _chain.duplicate():
		if _chain_t < float(e.t):
			continue
		_chain.erase(e)
		if not is_instance_valid(s):
			continue
		var lp: Vector3 = e.at
		var at: Vector3 = s.visual.global_transform * lp
		var sc: float = e.scale
		FX.explosion(world, at + Vector3.UP * 0.3, sc)
		Sfx.play("cannon_big", at, 4.0)
		var by: Node = world.get("player_ship")
		_damage_ship(s, s.max_hp * 0.06 + 10.0, at, by)
		_fire_at(s, lp)
		_shock(at + Vector3.UP * 0.3, RADIUS * 0.6 * sc, SHIP_RADIUS * 0.4, minf(sc, 1.0) * 0.8, s)
	if _chain.is_empty() and _chain_t > 0.2:
		queue_free()


func summary() -> Dictionary:
	return _hits


# ---------- Tiếng xèo xèo của ngòi (tạo bằng code, không cần file âm thanh) ----------

static func _sizzle_stream() -> AudioStreamWAV:
	if _sizzle != null:
		return _sizzle
	var rate := 22050
	var n := rate
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var lp := 0.0
	var crack := 0.0
	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.3)
		var hiss := w - lp                                   # bỏ phần trầm: tiếng xì rít
		if rng.randf() < 0.004:
			crack = rng.randf_range(0.5, 1.0)                # tiếng nổ lách tách của thuốc
		crack *= 0.982
		var flutter := 0.55 + 0.45 * absf(sin(float(i) * 0.0019 + sin(float(i) * 0.00041) * 3.0))
		var v := hiss * 0.42 * flutter + rng.randf_range(-1.0, 1.0) * crack * 0.7
		# Hai đầu vòng lặp mờ dần cho khỏi tiếng tách khi lặp lại.
		var edge := minf(1.0, minf(float(i), float(n - 1 - i)) / 300.0)
		data.encode_s16(i * 2, int(clampf(v * edge, -1.0, 1.0) * 30000.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.stereo = false
	st.data = data
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = n
	_sizzle = st
	return st
