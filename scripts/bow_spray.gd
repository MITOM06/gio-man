extends Node3D
## Sóng bạc hai bên mũi khi tàu chạy nhanh: tối đa SLOTS tàu gần camera nhất, mỗi tàu 4 bộ hạt dùng lại.

const SLOTS := 3
const MIN_SPEED := 4.0
const FAR := 260.0

var world: Node
var _slots: Array = []       # mỗi ô: {ship, parts: [giọt trái, giọt phải, bụi trái, bụi phải]}
var _t := 0.0
var active := 0              # số tàu đang toé nước (cho kịch bản thử)


func _ready() -> void:
	top_level = true
	if not FX.juice:
		set_process(false)
		return
	FX.prewarm()
	for i in SLOTS:
		var parts: Array = []
		for k in 4:
			var mist := k >= 2
			var p: CPUParticles3D
			if mist:
				p = FX._loop(self, FX._smoke_quad, 22, 1.3, 1.5, 4.0, 30.0, Vector3(0, -4.0, 0), 1.5, 2.7, false)
				p.color_ramp = FX._ramp([0.0, 0.1, 0.5, 1.0], [Color(1, 1, 1, 0), Color(0.96, 0.98, 1, 0.75), Color(0.92, 0.95, 1, 0.4), Color(0.9, 0.93, 1, 0)])
				p.scale_amount_curve = FX._curve([Vector2(0, 0.35), Vector2(1, 1.4)])
			else:
				p = FX._loop(self, FX._drop_mesh, 60, 0.9, 3.0, 8.0, 28.0, Vector3(0, -12.0, 0), 0.18, 0.42, false)
				p.particle_flag_align_y = true
				p.color = Color(0.95, 0.98, 1.0, 0.85)
				p.angle_min = 0.0
				p.angle_max = 0.0
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.7
			p.emitting = false
			parts.append(p)
		_slots.append({"ship": null, "parts": parts})


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_pick()
	active = 0
	for s: Dictionary in _slots:
		var sh: Variant = s.ship
		var on: bool = is_instance_valid(sh) and not sh.sinking and absf(sh.speed) > MIN_SPEED
		var parts: Array = s.parts
		# Đang đứng trong khoang: bụi nước hai bên mũi to cỡ vài mét, thân tàu lướt qua là bay lọt vào khoang.
		var hide := on and FX._cam_dist(self, sh.global_position) < FX.below
		for p: CPUParticles3D in parts:
			p.visible = not hide
		if on:
			active += 1
			var k := clampf((absf(sh.speed) - MIN_SPEED) / 8.0, 0.15, 1.0)
			var f: Vector3 = sh.forward()
			f.y = 0.0
			f = f.normalized()
			var r: Vector3 = sh.right()
			r.y = 0.0
			r = r.normalized()
			for i in 4:
				var side := -1.0 if i % 2 == 0 else 1.0
				# Sinh ra ngoài vỏ tàu (bán kính cụm hạt 0,7 m) để bọt không xuyên qua ván mũi.
				var out := maxf(sh.half_beam * 0.62, ShipLayout.deck_half_width(sh.prof, -sh.half_len * 0.72) + 0.75)
				var at: Vector3 = sh.global_position + f * sh.half_len * 0.78 + r * side * out
				at.y = Waves.height(at.x, at.z) + 0.1
				var p: CPUParticles3D = parts[i]
				p.global_position = at
				# Nước bị rẽ: hất ra ngoài, lên trên, hơi về trước theo tàu.
				p.direction = (r * side * 0.75 + Vector3.UP * (0.8 + 0.4 * k) + f * 0.35).normalized()
				p.initial_velocity_min = (1.5 if i >= 2 else 3.0) * (0.5 + k)
				p.initial_velocity_max = (3.5 if i >= 2 else 6.5) * (0.5 + k)
		for p: CPUParticles3D in parts:
			if p.emitting != on:
				p.emitting = on


func _pick() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var cands: Array = []
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var sh := n as Ship
		if sh != null and not sh.sinking and absf(sh.speed) > MIN_SPEED and sh.global_position.distance_to(eye) < FAR:
			cands.append(sh)
	cands.sort_custom(func(a: Ship, b: Ship) -> bool: return a.global_position.distance_to(eye) < b.global_position.distance_to(eye))
	cands.resize(mini(cands.size(), 1 if Settings.quality <= 0 else SLOTS))
	# Giữ nguyên ô cũ để hạt không nhảy từ tàu này sang tàu khác.
	for s: Dictionary in _slots:
		if cands.has(s.ship):
			cands.erase(s.ship)
		else:
			s.ship = null
	for s: Dictionary in _slots:
		if s.ship == null and not cands.is_empty():
			s.ship = cands.pop_back()
