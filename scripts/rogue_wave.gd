class_name RogueWave
extends Node3D
## Sóng độc trong giông: một bức tường nước chạy ngang biển. Đón bằng mũi / đuôi thì nhẹ,
## ăn ngang mạn thì đau, thủng và chao.

signal hit(ship: Ship, head_on: bool)

const SPEED := 19.0
const WIDTH := 170.0
const HEIGHT := 11.0
const RANGE := 480.0
const HEAD_ON := 0.766           # cos 40°: mũi hoặc đuôi lệch hướng sóng không quá chừng này
const DAMAGE_HEAD := 0.04
const DAMAGE_BROAD := 0.17

const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform float fade = 1.0;
#include "res://shaders/hull_cut.gdshaderinc"
varying vec3 wpos;
void vertex() {
	float k = sin(VERTEX.x * 0.09 + TIME * 2.2) * 0.12 + sin(VERTEX.x * 0.17 - TIME * 3.1) * 0.06;
	VERTEX.y *= 1.0 + k;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (in_hull(wpos)) {
		discard;
	}
	float ragged = 0.11 * sin(UV.x * 90.0 + TIME * 6.0) * sin(UV.x * 37.0 - TIME * 4.0) + 0.05 * sin(UV.x * 230.0 - TIME * 9.0);
	float foam = smoothstep(0.66, 0.82, UV.y + ragged);
	// Vệt bọt chảy dọc mặt sóng.
	float streak = smoothstep(0.75, 1.0, sin(UV.x * 170.0 + sin(UV.y * 9.0) * 2.0)) * smoothstep(0.15, 0.6, UV.y) * 0.45;
	foam = clamp(foam + streak, 0.0, 1.0);
	ALBEDO = mix(mix(vec3(0.008, 0.045, 0.065), vec3(0.03, 0.22, 0.25), smoothstep(0.1, 0.7, UV.y)), vec3(0.93, 0.97, 0.99), foam);
	EMISSION = vec3(0.20, 0.23, 0.25) * foam;
	ROUGHNESS = mix(0.2, 0.9, foam);
	ALPHA = fade * mix(0.96, 1.0, foam);
}
"""

var dir := Vector3(0, 0, 1)      # hướng sóng chạy (đơn vị)
var travelled := 0.0
var _done: Dictionary = {}
var _mat: ShaderMaterial
static var _sh: Shader            # dùng chung: mỗi lần một shader mới thì card hình phải dịch lại (FX.warm_up dịch sẵn)
var _spray_t := 0.0


func _ready() -> void:
	# Mặt cắt sóng (x = dọc hướng chạy, y = cao): lưng thoải, mặt trước dốc.
	var prof := [Vector2(-11.0, -0.5), Vector2(-7.0, 1.4), Vector2(-3.5, 4.4), Vector2(-1.0, 6.8), Vector2(0.6, 7.5),
		Vector2(1.6, 6.6), Vector2(2.0, 4.6), Vector2(2.8, 2.2), Vector2(4.5, 0.4), Vector2(6.0, -0.5)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 70
	var vert := func(i: int, j: int) -> void:
		var u := float(i) / SEG
		var taper := sin(PI * clampf(u, 0.02, 0.98))
		var p: Vector2 = prof[j]
		st.set_uv(Vector2(u, clampf(p.y / 7.5, 0.0, 1.0) * minf(1.0, taper * 1.4)))
		st.add_vertex(Vector3((u - 0.5) * WIDTH, p.y * (HEIGHT / 7.5) * pow(taper, 0.6), p.x * 1.15))
	for i in SEG:
		for j in prof.size() - 1:
			for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				vert.call(c[0], c[1])
	st.generate_normals()
	if _sh == null:
		_sh = Shader.new()
		_sh.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _sh
	Ocean.cut_into(_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	rotation.y = atan2(dir.x, dir.z)      # +Z cục bộ = hướng chạy
	add_to_group("sea_hazards")


func _physics_process(delta: float) -> void:
	var step := SPEED * delta
	travelled += step
	Ocean.cut_into(_mat)
	global_position += dir * step
	global_position.y = Waves.height(global_position.x, global_position.z) * 0.5
	_mat.set_shader_parameter("fade", clampf(minf(travelled / 50.0, (RANGE - travelled) / 60.0), 0.0, 1.0))
	if travelled >= RANGE:
		queue_free()
		return
	_spray_t -= delta
	if _spray_t <= 0.0:
		_spray_t = 0.2
		var x := randf_range(-0.42, 0.42) * WIDTH
		FX.burst(get_parent(), to_global(Vector3(x, HEIGHT * 0.9, 1.0)), Color(0.93, 0.97, 1.0, 0.7), 8, Vector3.UP, 50.0, 3.0, 8.0, 0.8, 1.4, 2.0, Vector3(0, -10.0, 0))
	if travelled < 50.0:
		return
	var side := dir.rotated(Vector3.UP, PI * 0.5)
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.sinking or s.boarded or _done.has(s.get_instance_id()):
			continue
		var rel := s.global_position - global_position
		var ahead := rel.dot(dir)
		# Đỉnh sóng vừa tới thân tàu.
		if ahead > s.half_beam or ahead < -SPEED * 0.5 or absf(rel.dot(side)) > WIDTH * 0.45:
			continue
		_done[s.get_instance_id()] = true
		var head_on := absf(s.forward().dot(dir)) >= HEAD_ON
		FX.splash(get_parent(), s.global_position + Vector3(0, s.spec["freeboard"], 0))
		Sfx.play("splash_big", s.global_position, 5.0)
		if head_on:
			s.weather_damage(s.max_hp * DAMAGE_HEAD, s.global_position - dir * s.half_len)
			s.kick(0.05, -0.14)
			s.motion.react(s, Vector2(0, 1), 0.9)
		else:
			var from_right := 1.0 if s.right().dot(dir) < 0.0 else -1.0
			s.weather_damage(s.max_hp * DAMAGE_BROAD, s.global_position - dir * s.half_beam)
			s.kick(0.42 * from_right, 0.0)
			s.motion.react(s, Vector2(from_right, 0), 1.2)
			if randf() < 0.5:
				s.add_leak()
		hit.emit(s, head_on)
