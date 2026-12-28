class_name Waterspout
extends Node3D
## Vòi rồng trong giông: đi lang thang, hút tàu vào; tàu lọt lõi thì bị xé dần.

const PULL_R := 75.0
const CORE_R := 12.0
const PULL_SPEED := 11.0        # m/s sát lõi (tàu nặng bị hút chậm hơn)
const CORE_DAMAGE := 0.045      # phần máu tối đa mỗi giây trong lõi
const LIFE := 70.0
const HEIGHT := 80.0

const CODE := """
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
uniform float fade = 1.0;
varying float h;
void vertex() {
	h = clamp(VERTEX.y / 80.0 + 0.5, 0.0, 1.0);
	float sway = sin(TIME * 0.9 + h * 4.0) * 3.5 * h;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 0.7 + h * 3.0) * 2.5 * h;
}
void fragment() {
	// UV.y = 0 ở miệng trên, 1 ở chân.
	float a = UV.x * 6.2831 * 3.0 - TIME * 7.0 + UV.y * 34.0;
	float band = smoothstep(-0.35, 0.75, sin(a) + 0.45 * sin(UV.x * 6.2831 * 7.0 + TIME * 3.0 - UV.y * 19.0));
	ALBEDO = mix(vec3(0.09, 0.12, 0.16), vec3(0.72, 0.80, 0.86), band);
	ALPHA = (0.38 + 0.50 * band) * fade * smoothstep(0.0, 0.25, UV.y);
}
"""

var world: Node
var velocity := Vector3(6.0, 0.0, 2.0)
var _t := 0.0
var _turn_t := 0.0
var _spray_t := 0.0
var _core_t: Dictionary = {}     # instance_id tàu -> giây trong lõi chưa tính
var _mat: ShaderMaterial
static var _sh: Shader            # dùng chung: mỗi lần một shader mới thì card hình phải dịch lại (FX.warm_up dịch sẵn)


func _ready() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 17.0
	cyl.bottom_radius = 3.0
	cyl.height = HEIGHT
	cyl.radial_segments = 28
	cyl.rings = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	if _sh == null:
		_sh = Shader.new()
		_sh.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _sh
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = _mat
	mi.position.y = HEIGHT * 0.5 - 1.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	add_to_group("sea_hazards")


func _physics_process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("fade", clampf(minf(_t / 4.0, (LIFE - _t) / 5.0), 0.0, 1.0))
	if _t >= LIFE:
		queue_free()
		return
	_turn_t -= delta
	if _turn_t <= 0.0:
		_turn_t = randf_range(3.0, 7.0)
		velocity = velocity.rotated(Vector3.UP, randf_range(-0.9, 0.9))
	var next := global_position + velocity * delta
	if world != null and float(world.call("terrain_height", next)) > -4.0:
		velocity = -velocity
	else:
		global_position = next
	global_position.y = Waves.height(global_position.x, global_position.z)
	_spray_t -= delta
	if _spray_t <= 0.0:
		_spray_t = 0.25
		FX.burst(get_parent(), global_position + Vector3(randf_range(-6, 6), 0.5, randf_range(-6, 6)), Color(0.9, 0.95, 1.0, 0.8), 10, Vector3.UP, 60.0, 5.0, 12.0, 1.0, 1.2, 2.0, Vector3(0, -12.0, 0))
	if _t < 3.0:
		return
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.sinking or s.boarded:
			continue
		var to := global_position - s.global_position
		to.y = 0.0
		var d := to.length()
		if d > PULL_R:
			continue
		var k := 1.0 - d / PULL_R
		var inward := to / maxf(d, 0.1)
		var swirl := inward.rotated(Vector3.UP, PI * 0.5)
		var push := (inward * 0.75 + swirl * 0.65) * PULL_SPEED * k / sqrt(s.heft) * delta
		if world == null or float(world.call("terrain_height", s.global_position + push * 8.0)) < -float(s.spec["draft"]):
			s.global_position += push
		s.rotation.y += 0.25 * k / s.heft * delta
		if d < CORE_R + s.half_beam:
			var acc: float = float(_core_t.get(s.get_instance_id(), 0.0)) + delta
			if acc >= 1.0:
				acc -= 1.0
				s.weather_damage(s.max_hp * CORE_DAMAGE, global_position + Vector3(0, 6, 0))
			_core_t[s.get_instance_id()] = acc
