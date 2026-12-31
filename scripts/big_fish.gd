class_name BigFish
extends Node3D
## Cá lớn để săn bằng lao: cá đuối (bơi nhanh, vỗ cánh húc), cá mập trắng, cá voi sát thủ (húc), cá nhà táng và cá voi
## lưng gù (to, chậm; phun vòi, quật đuôi). Thân dựng ở sea_beast.gd. Toạ độ toàn cục, mặt nhìn +Z.
## Nhịp một trận: lượn quanh xuồng sát mặt nước trong tầm phóng (stalk), lặn ngắn (dive, còn thấy bóng và gợn nước),
## thỉnh thoảng tấn công có báo trước: lấy đà (runup) -> quay mặt lại, quẫy nước (warn) -> lao thẳng (charge).
## Lao trúng thì cắm lại trên da (stick) và đi theo thân tới khi cá bị kéo lên tàu.

signal rammed(fish: BigFish)
signal died(fish: BigFish)
signal warned(fish: BigFish)      # sắp tấn công: báo cho người chơi né
signal missed(fish: BigFish)      # lao trượt

## girth: bán kính trúng lao (theo chiều dài); body: bán kính thân đặc (theo chiều dài); hz: nhịp đuôi nền; amp: biên độ đuôi;
## fin: đỉnh vây / lưng (theo chiều dài). hits: số cú lao mạnh để hạ; gap: giây giữa hai lần tấn công.
const KINDS := {
	"white": {"name": "Cá mập trắng lớn", "len": 6.2, "hp": 200.0, "speed": 5.6, "dash": 13.0, "depth": -0.75, "hits": 11, "gap": [9.5, 13.0],
		"mesh": "shark", "girth": 0.14, "body": 0.10, "hz": 0.25, "amp": 0.070, "fin": 0.24,
		"tint": Color(0.27, 0.32, 0.36), "belly": Color(0.90, 0.90, 0.87), "loot": {"rang": [2, 3], "da": [2, 4]}},
	"ray": {"name": "Cá đuối khổng lồ", "len": 5.0, "hp": 150.0, "speed": 6.0, "dash": 12.0, "depth": -0.55, "hits": 10, "gap": [8.5, 12.0],
		"mesh": "manta", "girth": 0.4, "body": 0.36, "hz": 0.2, "amp": 0.060, "fin": 0.10,
		"tint": Color(0.045, 0.055, 0.07), "belly": Color(0.90, 0.90, 0.88), "loot": {"da": [3, 5], "dau": [1, 3]}},
	"orca": {"name": "Cá voi sát thủ", "len": 7.0, "hp": 290.0, "speed": 6.2, "dash": 13.5, "depth": -0.95, "hits": 14, "gap": [9.0, 12.5],
		"mesh": "orca", "girth": 0.14, "body": 0.11, "hz": 0.22, "amp": 0.058, "fin": 0.34,
		"tint": Color(0.014, 0.016, 0.020), "belly": Color(0.93, 0.93, 0.91), "loot": {"dau": [3, 6], "da": [2, 3]}},
	"sperm": {"name": "Cá nhà táng", "len": 15.0, "hp": 760.0, "speed": 4.6, "dash": 11.0, "depth": -1.2, "hits": 22, "gap": [11.0, 15.0], "ram": 2,
		"mesh": "sperm", "girth": 0.12, "body": 0.105, "hz": 0.10, "amp": 0.052, "fin": 0.12, "whale": true,
		"tint": Color(0.15, 0.135, 0.13), "belly": Color(0.75, 0.73, 0.70), "loot": {"dau": [6, 8], "da": [2, 3]}},
	"humpback": {"name": "Cá voi lưng gù", "len": 13.5, "hp": 580.0, "speed": 4.3, "dash": 9.0, "depth": -1.1, "hits": 18, "gap": [8.0, 11.5],
		"mesh": "humpback", "girth": 0.125, "body": 0.105, "hz": 0.11, "amp": 0.055, "fin": 0.13, "whale": true,
		"tint": Color(0.035, 0.043, 0.055), "belly": Color(0.86, 0.87, 0.85), "loot": {"dau": [4, 6], "da": [3, 5]}},
}
const TIER_MAX := 3               # chọn săn con to hơn: to nhất là bậc này
const TIER_LEN := 0.12            # mỗi bậc dài thêm
const TIER_HP := 0.35             # mỗi bậc thêm máu (vàng thưởng tính theo máu nên cũng thêm chừng này)
const TIER_LOOT := 0.25            # mỗi bậc thêm da, dầu, răng
const TIER_HITS := 0.15           # mỗi bậc cần thêm chừng này cú trúng
const TIER_GAP := 0.13            # mỗi bậc tấn công dày hơn
const PEN := 0.40                 # lao ngập vào da chừng này mét
const TIP := 1.22                 # mũi lao cách gốc node (Whaleboat.harpoon_mesh)
const DIVE_Y := -4.6              # lặn sâu chừng này: ngoài tầm lao nhưng còn thấy bóng
const WARN_T := 1.2               # báo trước khi lao
const LASH_T := 1.25              # đuôi giơ lên chừng này giây rồi quật xuống
const STAGGER_N := 2             # số cú lao mạnh trúng trong một đợt tấn công thì cá bỏ đòn
const SLAP_R := 5.2               # đuôi đập trúng khi xuồng còn trong chừng này mét (đuôi giơ cách xuồng 4,2 m)
## Xác nằm thế nào: roll góc lật cuối (rad), k / c lò xo và cản khi lật, high tâm thân cao so với mặt nước (phần của thân dày),
## throe mức giãy, sag độ mềm. Cá mập ngửa bụng; cá đuối vẫn sấp, hai cánh rủ; cá voi nằm nghiêng, nổi cao vì mỡ.
const DEATH := {
	"white": {"roll": PI, "k": 3.0, "c": 2.3, "high": -0.42, "throe": 1.0, "sag": 0.45, "fin": 0.035},
	"ray": {"roll": 0.30, "k": 2.4, "c": 2.4, "high": -0.10, "throe": 0.8, "sag": 0.55, "fin": 0.0},
	"orca": {"roll": 2.05, "k": 2.2, "c": 2.0, "high": -0.22, "throe": 0.9, "sag": 0.30, "fin": 0.03},
	"sperm": {"roll": 1.38, "k": 1.3, "c": 1.6, "high": -0.20, "throe": 0.6, "sag": 0.16, "fin": 0.02},
	"humpback": {"roll": 2.45, "k": 1.3, "c": 1.6, "high": -0.24, "throe": 0.6, "sag": 0.18, "fin": 0.05},
}
const LOCK_D := 10.0              # vào gần chừng này thì lao thẳng, không bẻ lái theo xuồng nữa (né được)

var kind := "white"
var display_name := ""
var tier := 0
var hp := 100.0
var max_hp := 100.0
var hits := 5.0
var alive := true
var home := Vector3.ZERO
var radius := 180.0
var boat: Node3D = null          # xuồng đang săn (do hunt.gd đặt), null = không có ai săn
var state := "roam"              # roam | stalk | dive | runup | warn | charge | slap | recoil | flinch | leave | guided | puppet | dead
var length := 6.0
var whale := false
var last_attack := "ram"         # "ram" | "slap"
var sticks: Array = []           # lao đang cắm: [{node, lp (điểm trên da, đơn vị thân), dir (hướng lao, hệ thân)}]
var guide_to := Vector3.ZERO     # state "guided": nơi khác lái (hunt_swim.gd)
var guide_speed := 4.0
var guide_depth := -1.0
var velocity := Vector3.ZERO

static var _tris := {}           # loài -> TriangleMesh (dò điểm lao chạm da)

var _def: Dictionary = {}
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _ang := 0.0
var _dir := Vector3.FORWARD
var _t := 0.0
var _depth := -1.0
var _state_t := 0.0
var _splash_t := 0.0
var _dead_t := 0.0
var _label: Label3D
var _bar: MeshInstance3D
var _name_t := 7.0
var _phase := 0.0
var _amp := 0.0
var _bend := 0.0
var _lift := 0.0
var _spout_t := 3.0
var _wake: MeshInstance3D
var _trail: Array = []           # [vị trí mặt nước, hướng ngang, tuổi, độ đậm]
var _trail_t := 0.0
var _side := 1.0                 # đang lượn quanh xuồng theo chiều nào
var _air_t := 10.0               # còn ở sát mặt nước chừng này giây rồi lặn
var _dive_for := 3.5
var _atk_cd := 14.0              # còn chừng này giây thì tấn công
var _roll := 0.0
var _roll_v := 0.0
var _dep_v := 0.0
var _wave_k := 0.0               # xác nằm theo mặt sóng tới mức nào
var _tip := 0.0                  # chúc ngóc theo sóng
var _twitch := 0.0               # cơn giật cuối: còn chừng này giây tới cơn sau
var _jerk := 0.0
var _die := 1.0                  # lật về bên nào
var droop := Vector3.ZERO
var droop_at := Vector2(0.0, 0.2)
var fin_limp := 0.0
var fold := Vector2.ZERO         # vây ngực cá voi lưng gù đổ xuống (shader)
var bed := Vector4(0, 1, 0, -9)
var _bank := 0.0
var _spd := 0.0
var _shadow: SeaPatch
var _pool: SeaPatch
var _drip_t := 0.0
var _stagger := 0
var _pass := false               # state "slap": đã ngắm đúng, đang bơi thẳng qua cạnh xuồng
var _lash := -1.0                # >= 0: đuôi đã giơ lên được bấy nhiêu giây (state "slap")


static func create(kind_name: String, home_pos: Vector3, zone_r: float, seed_v: int, tier_n := 0) -> BigFish:
	var f := BigFish.new()
	f.kind = kind_name
	f.add_to_group("sea_beast")     # mặt biển không coi thân cá là bãi cạn (ocean.gd)
	f._def = KINDS[kind_name]
	f.tier = clampi(tier_n, 0, TIER_MAX)
	f.display_name = str(f._def["name"])
	f.max_hp = roundf(float(f._def["hp"]) * (1.0 + TIER_HP * f.tier))
	f.hp = f.max_hp
	f.hits = float(f._def["hits"]) * (1.0 + TIER_HITS * f.tier)
	f.length = float(f._def["len"]) * (1.0 + TIER_LEN * f.tier)
	f.home = home_pos
	f.radius = zone_r
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	f._ang = rng.randf() * TAU
	f._side = 1.0 if rng.randf() < 0.5 else -1.0
	f._depth = float(f._def["depth"])
	f.whale = bool(f._def.get("whale", false))
	f._spout_t = rng.randf_range(2.0, 7.0)
	f._air_t = rng.randf_range(11.0, 15.0)
	f._atk_cd = f._next_gap() * 0.6
	f._mesh = MeshInstance3D.new()
	var mk := str(f._def["mesh"])
	f._mesh.mesh = SeaBeast.mesh(mk)
	f._mat = SeaBeast.material(mk, f._def["tint"], f._def["belly"])
	f._mesh.scale = Vector3.ONE * f.length
	f._mesh.material_override = f._mat
	f._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(f._mesh)
	f._wake = MeshInstance3D.new()
	f._wake.mesh = ImmediateMesh.new()
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.vertex_color_use_as_albedo = true
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	f._wake.material_override = wm
	f._wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f._wake.top_level = true
	f.add_child(f._wake)
	var wide := 0.60 if mk == "manta" else 0.25
	f._shadow = SeaPatch.create(SeaPatch.SHADOW_RAY if mk == "manta" else SeaPatch.SHADOW, Vector2(wide, 0.52) * f.length, Color(0.0, 0.010, 0.022, 0.76))
	f._shadow.set_sway(0.0 if f.whale or mk == "manta" else 0.5)
	f._shadow.alpha = 0.0
	f.add_child(f._shadow)
	f._label = Label3D.new()
	f._label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f._label.fixed_size = true
	f._label.font = UIStyle.font()
	f._label.font_size = 40
	f._label.pixel_size = 0.00085
	f._label.offset = Vector2(0, 30)
	f._label.outline_size = 10
	f._label.outline_modulate = Color(0, 0, 0, 0.75)
	f._label.no_depth_test = true
	f._label.visible = false
	f.add_child(f._label)
	f._bar = MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(0.15, 0.011)
	f._bar.mesh = bq
	f._bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f._bar.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/beast_bar.gdshader")
	f._bar.material_override = bm
	f._label.add_child(f._bar)
	f.position = home_pos + Vector3(cos(f._ang), 0, sin(f._ang)) * zone_r * 0.5
	f.position.y = f._depth
	_tri_mesh(mk)
	return f


func _next_gap() -> float:
	var g: Array = _def["gap"]
	return randf_range(float(g[0]), float(g[1])) * (1.0 - TIER_GAP * tier)


## Bán kính trúng lao quanh trục thân (rộng hơn thân thật cho dễ trúng; lao luôn được đưa về đúng mặt da).
func hit_radius() -> float:
	return length * float(_def["girth"]) + 0.75


## Bán kính thân đặc (để không xuyên xuồng, tàu).
func body_radius() -> float:
	return length * float(_def["body"])


## Chóp đuôi (toạ độ toàn cục).
func tail_tip() -> Vector3:
	var b := global_transform.basis.orthonormalized()
	return global_position + (b.x * _bend - b.z * 0.52) * length


func nose() -> Vector3:
	return global_position + global_transform.basis.z.normalized() * length * 0.5


## Đang trong tầm lao (chưa lặn sâu).
func reachable() -> bool:
	return alive and global_position.y > Waves.height(global_position.x, global_position.z) - 2.6 - length * 0.05


## Đang chuẩn bị / đang tấn công.
func attacking() -> bool:
	return alive and (state in ["warn", "charge"] or state == "slap" and _lash >= 0.0)


## Bị thương nặng thì chậm lại: 1 = khoẻ .. 0,7 = sắp chết.
func vigor() -> float:
	return 1.0 - 0.3 * clampf((0.65 - hp / max_hp) / 0.65, 0.0, 1.0)


# ---------- Lao cắm trên thân ----------

static func _tri_mesh(mk: String) -> TriangleMesh:
	if not _tris.has(mk):
		_tris[mk] = SeaBeast.mesh(mk).generate_triangle_mesh()
	return _tris[mk]


static func release() -> void:
	_tris.clear()


## Uốn thân đúng như shaders/sea_beast.gdshader (đơn vị thân): da ở đâu thì lao ở đó.
func deform(lp: Vector3) -> Vector3:
	var v := lp
	if str(_def["mesh"]) == "manta":
		var w := clampf(absf(lp.x) / 0.62, 0.0, 1.0)
		v.y += sin(_phase - w * 2.0 + lp.z * 3.0) * _amp * 2.6 * w * w
		if lp.z < -0.25:
			v.x += sin(_phase * 0.5 + lp.z * 6.0) * 0.05 * (-0.25 - lp.z)
		return _limp(v, lp)
	var s := clampf(0.5 - lp.z, 0.0, 1.05)
	var a := _amp * (0.06 - 0.35 * s + 1.29 * s * s)
	var w2 := sin(_phase - s * 5.0) * a
	var k := maxf(0.0, s - 0.45)
	if _vertical():
		v.y += w2 + _lift * k * k * 1.15
	else:
		v.x += w2
	v.x += _bend * s * s
	return _limp(v, lp)


## Xác mềm rủ theo trọng lực, bẹp theo mặt boong: khớp limp_body() trong shader.
func _limp(v: Vector3, p: Vector3) -> Vector3:
	var sag := droop.length()
	if sag > 0.0001:
		var ray := str(_def["mesh"]) == "manta"
		if ray:
			var e := maxf(0.0, absf(p.x) - 0.10)
			v += droop * e * e * 0.9
			v.x -= signf(p.x) * sag * sag * e * e * e * 0.5
		var q := p.z - droop_at.x
		var e2 := maxf(0.0, absf(q) - droop_at.y)
		var k := (1.5 if q < 0.0 else 0.8) * (0.5 if ray else 1.0)
		v += droop * k * e2 * e2
		v.z -= signf(q) * sag * sag * k * k * e2 * e2 * e2 * 0.667
	var n := Vector3(bed.x, bed.y, bed.z)
	var under := bed.w - v.dot(n)
	if under > -0.02:
		var up := 0.5 * (under + sqrt(under * under + 0.00008))
		var side := n.cross(Vector3(0, 0, 1))
		var sd := v.dot(side)
		v += n * up + side * signf(sd) * up * 0.55 * smoothstep(0.0, 0.03, absf(sd))
	return v


## Đặt độ mềm của xác. g: hướng trọng lực (toàn cục); sag: độ võng; at: khoảng được đỡ (tâm, nửa dài, đơn vị thân).
func set_limp(g: Vector3, sag: float, at: Vector2, fins: float) -> void:
	droop = (global_transform.basis.orthonormalized().inverse() * g.normalized()) * sag
	droop_at = at
	fin_limp = fins


## Mặt sàn dưới thân: pháp tuyến và một điểm (toàn cục). Không gọi thì không có sàn.
func set_bed(n: Vector3, at: Vector3) -> void:
	var inv := global_transform.affine_inverse()
	var ln := (inv.basis * n).normalized()
	bed = Vector4(ln.x, ln.y, ln.z, ln.dot(inv * at) / length)


func _vertical() -> bool:
	return bool(SeaBeast.DEFS.get(str(_def["mesh"]), {}).get("vertical", false))


## Hệ trục da tại lp sau khi uốn (để cán lao nghiêng theo thân).
func _skin_frame(lp: Vector3) -> Basis:
	var z := (deform(lp + Vector3(0, 0, 0.02)) - deform(lp - Vector3(0, 0, 0.02))).normalized()
	var x := deform(lp + Vector3(0.02, 0, 0)) - deform(lp - Vector3(0.02, 0, 0))
	x = (x - z * x.dot(z)).normalized()
	return Basis(x, z.cross(x), z)


## Cây lao n chạm vào vùng thân ở điểm at (toàn cục), đang bay theo dir: cắm vào đúng mặt da. Trả điểm cắm (toàn cục).
func stick(n: Node3D, at: Vector3, dir: Vector3) -> Vector3:
	var mk := str(_def["mesh"])
	var tm := _tri_mesh(mk)
	var inv := global_transform.affine_inverse()
	var lp := (inv * at) / length
	var ld := (inv.basis * dir).normalized()
	var bent := lp
	for i in 3:
		lp = bent - (deform(lp) - lp)      # về dáng thẳng (dáng của lưới gốc)
	var mid := 0.0
	var lim_x := 0.0
	if mk == "manta":
		lim_x = 0.34
	else:
		var sec := SeaBeast.section(mk, clampf(lp.z, -0.34, 0.42))
		mid = (sec.x + sec.y) * 0.5
	var axis := Vector3(clampf(lp.x, -lim_x, lim_x), mid, clampf(lp.z, -0.34 if lim_x == 0.0 else -0.22, 0.42 if lim_x == 0.0 else 0.22))
	var hit := tm.intersect_segment(lp - ld * 0.35, lp + ld * 0.6) if tm != null else {}
	if not hit.is_empty() and lim_x == 0.0:
		# Trúng vây mỏng thì đi tiếp vào thân.
		var q: Vector3 = hit.position
		var sc := SeaBeast.section(mk, q.z)
		if q.z < -0.36 or q.y > sc.x + 0.012 or q.y < sc.y - 0.012 or absf(q.x) > sc.z + 0.012:
			lp = q
			hit = {}
	if hit.is_empty():
		# Sượt sát thân: mũi lao quặp vào chỗ da gần nhất.
		var out := lp - axis
		if out.length() < 0.02:
			out = Vector3.UP
		out = out.normalized()
		if out.y < -0.2:
			out = Vector3(out.x, 0.1, 0.0).normalized() if absf(out.x) > 0.05 else Vector3.UP
		hit = tm.intersect_segment(axis + out * 0.6, axis) if tm != null else {}
		ld = (ld * 0.45 - out * 0.55).normalized()
		if hit.is_empty():
			hit = {"position": axis + out * float(_def["body"]) * 0.8, "normal": out}
	var skin: Vector3 = hit.position
	var nrm: Vector3 = (hit.normal as Vector3).normalized()
	if nrm.dot(skin - axis) < 0.0:
		nrm = -nrm
	# Không để cán nằm rạp dọc da.
	var into := -ld.dot(nrm)
	if into < 0.45:
		ld = (ld - nrm * (0.45 - into)).normalized()
	if n.get_parent() != self:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		add_child(n)
	sticks.append({"node": n, "lp": skin, "dir": ld})
	_pose_sticks()
	return global_transform * (deform(skin) * length)


## Điểm cắm của cây lao thứ i (toàn cục).
func stick_point(i: int) -> Vector3:
	return global_transform * (deform(sticks[i].lp) * length)


func _pose_sticks() -> void:
	for e: Dictionary in sticks:
		var n: Node3D = e.node
		if not is_instance_valid(n):
			continue
		var lp: Vector3 = e.lp
		var d := (_skin_frame(lp) * (e.dir as Vector3)).normalized()
		n.transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT), deform(lp) * length - d * (TIP - PEN))


## Sát thương của một cú lao lực q (0..1), dao mài cấp lv.
func strike_damage(q: float, lv := 0) -> float:
	return max_hp / hits * 1.005 * lerpf(0.6, 1.0, clampf(q, 0.0, 1.0)) * (1.0 + 0.35 * lv)


func hurt(dmg: float) -> void:
	if not alive:
		return
	hp = maxf(0.0, hp - dmg)
	var top := Vector3(global_position.x, Waves.height(global_position.x, global_position.z), global_position.z)
	FX.splash(get_parent(), top, 0.6)
	Sfx.play("fish_thrash", global_position, 1.0)
	_blood_spot(1.1, 9.0)
	if hp <= 0.0:
		alive = false
		state = "dead"
		_dead_t = 0.0
		_label.visible = false
		(_wake.mesh as ImmediateMesh).clear_surfaces()
		_trail = []
		_pool = SeaPatch.create(SeaPatch.BLOOD, Vector2.ONE * 1.4, Color(0.30, 0.012, 0.010, 0.86))
		_pool.grow = length * 0.11
		_pool.size_max = length * 0.72
		add_child(_pool)
		_pool.put(global_position)
		died.emit(self)
		return
	# Sắp đánh hay đang lao tới mà trúng đủ hai cú mạnh thì bỏ đòn; ít hơn thì nó vẫn đánh.
	if state in ["runup", "warn", "charge", "slap"]:
		if state != "runup" and dmg >= max_hp / hits * 0.84:
			_stagger += 1
		if _stagger < STAGGER_N + (1 if whale else 0):
			return
		_atk_cd = maxf(_next_gap() * 0.8, 6.5)
	_lift = maxf(_lift, 0.0) * 0.5
	if state != "dive":
		_go("flinch")


func _go(s: String) -> void:
	state = s
	_state_t = 0.0
	_lash = -1.0
	_pass = false


## Vệt máu trên mặt nước chỗ cá đang bơi.
func _blood_spot(r: float, secs: float) -> void:
	var b := SeaPatch.create(SeaPatch.BLOOD, Vector2.ONE * r, Color(0.33, 0.014, 0.012, 0.72))
	b.ttl = secs
	b.grow = 0.35
	b.size_max = r * 2.4
	get_parent().add_child(b)
	b.put(global_position)


func loot() -> Dictionary:
	var out := {}
	var l: Dictionary = _def["loot"]
	for k: String in l:
		var r: Array = l[k]
		out[k] = roundi(randi_range(int(r[0]), int(r[1])) * (1.0 + TIER_LOOT * tier))
	return out


## Xong chuyến săn: lặn sâu đi mất rồi tự dọn.
func leave() -> void:
	if not alive:
		return
	boat = null
	_go("leave")


# ---------- Mỗi khung ----------

func _process(delta: float) -> void:
	_t += delta
	_state_t += delta
	if state == "dead":
		_do_dead(delta)
		return
	if state == "puppet":
		_animate(delta, _spd, 0.0, 0.0)
		_pose_sticks()
		return
	var p := global_position
	var spd := float(_def["speed"])
	var dash := float(_def["dash"])
	var base := float(_def["depth"])
	var want := _dir
	var lift_to := 0.0
	var depth_to := base
	var depth_rate := 0.9
	var turn_max := 0.75 if not whale else 0.5
	var to_boat := Vector3.ZERO
	var dboat := 1e9
	if boat != null and is_instance_valid(boat):
		to_boat = boat.global_position - p
		to_boat.y = 0.0
		dboat = to_boat.length()
		_atk_cd -= delta
	var ring := clampf(10.5 + length * 0.6, 13.0, 21.0)
	match state:
		"roam":
			_ang += delta * spd / maxf(radius * 0.5, 30.0)
			want = home + Vector3(cos(_ang), 0, sin(_ang)) * radius * 0.5 - p
			if dboat < 90.0:
				_go("stalk")
		"stalk":
			if dboat > 1e8:
				_go("roam")
			else:
				# Lượn vòng quanh xuồng sát mặt nước, trong tầm phóng.
				var n := to_boat.normalized()
				want = Vector3(-n.z, 0, n.x) * _side + n * clampf((dboat - ring) / 5.0, -1.2, 1.6)
				spd *= 0.85
				if dboat > ring + 9.0:
					spd = dash * 0.85
				_air_t -= delta
				if _atk_cd <= 0.0 and dboat < ring + 9.0:
					_atk_cd = _next_gap()
					_stagger = 0
					# Cá nhà táng lao đầu vào húc là chính, đôi khi lướt qua quật đuôi; cá voi lưng gù chỉ quật đuôi.
					_go("slap" if kind == "humpback" or (kind == "sperm" and randf() < 0.3) else "runup")
				elif _air_t <= 0.0 and _atk_cd > 4.0:
					_dive_for = randf_range(2.8, 4.2) if not whale else randf_range(3.6, 5.0)
					if randf() < 0.4:
						_side = -_side
					_go("dive")
		"dive":
			# Lặn ngắn, đi tiếp vòng quanh xuồng rồi trồi lên chỗ khác trong tầm.
			depth_to = DIVE_Y - (1.4 if whale else 0.0)
			if dboat < 1e8:
				var n2 := to_boat.normalized()
				want = Vector3(-n2.z, 0, n2.x) * _side + n2 * clampf((dboat - ring) / 5.0, -1.2, 1.6)
			if _state_t > _dive_for:
				_air_t = randf_range(10.0, 14.0)
				_spout_t = minf(_spout_t, 1.4)
				_go("stalk" if dboat < 1e8 else "roam")
		"runup":
			# Lùi ra xa lấy đà.
			want = -to_boat
			spd = dash * 0.75
			turn_max = 1.3
			if dboat > 1e8:
				_go("roam")
			elif dboat > 23.0 + length * 0.45 or _state_t > 5.0:
				_go("warn")
				warned.emit(self)
		"warn":
			# Quay mặt về xuồng, đứng lại quẫy nước: người chơi còn chừng này giây để tránh.
			want = to_boat
			spd = 1.6
			turn_max = 2.6
			depth_to = base + 0.25
			if dboat > 1e8:
				_go("roam")
			elif _state_t > WARN_T and _dir.dot(to_boat.normalized()) > 0.94:
				_go("charge")
				last_attack = "ram"
			elif _state_t > 5.0:
				_go("stalk")
		"charge":
			if dboat > 1e8:
				_go("roam")
			else:
				spd = dash
				depth_to = base + 0.15
				# Còn xa thì bẻ lái theo xuồng, vào gần thì chỉ lao thẳng.
				want = to_boat if dboat > LOCK_D + length * 0.5 else _dir
				turn_max = 0.55
				if _nose_gap() < 0.3:
					last_attack = "ram"
					_go("recoil")
					rammed.emit(self)
				elif (_dir.dot(to_boat) < 0.0 and dboat > length * 0.3) or _state_t > 8.0:
					_go("stalk")
					_air_t = maxf(_air_t, 7.0)
					# Lao hụt thì điên tiết, vòng lại ngay (con đã bị thương, hoặc cá nhà táng).
					if kind == "sperm" or hp < max_hp * 0.55:
						_atk_cd = minf(_atk_cd, 5.0)
					missed.emit(self)
		"recoil":
			# Húc xong thì khựng, chìm xuống rồi lượn ra.
			depth_to = DIVE_Y
			depth_rate = 1.5
			spd = lerpf(-1.4, spd, smoothstep(0.4, 1.3, _state_t))
			want = Vector3(-to_boat.z, 0, to_boat.x) * _side - to_boat * 0.4 if dboat < 1e8 else _dir
			turn_max = 1.4 if _state_t > 0.5 else 0.0
			if _state_t > 3.4:
				_air_t = randf_range(10.0, 14.0)
				_go("stalk")
		"flinch":
			# Trúng lao: quẫy mạnh, lảng ra một quãng ngắn (không bỏ chạy mất hút), đôi khi lặn.
			spd = dash * 0.62
			turn_max = 1.5
			if dboat < 1e8:
				var n3 := to_boat.normalized()
				want = Vector3(-n3.z, 0, n3.x) * _side - n3 * (0.8 if dboat < ring + 3.0 else -0.4)
			else:
				want = p - home
			if _state_t > 1.3:
				if randf() < (0.55 if _air_t > 4.0 else 0.8):
					_dive_for = randf_range(2.6, 4.2)
					_go("dive")
				else:
					_air_t = maxf(_air_t, 5.0)
					_go("stalk" if dboat < 1e8 else "roam")
		"slap":
			# Bơi tới lướt sát mạn xuồng, thân vừa qua khỏi thì giơ đuôi rồi quật xuống. Cá không biết bơi lùi. Chèo ra xa kịp thì trượt.
			if dboat > 1e8:
				_go("roam")
			else:
				var past := -_dir.dot(to_boat)      # xuồng đã tụt lại sau tâm thân bao nhiêu mét
				if _lash < 0.0:
					var n4 := to_boat.normalized()
					# Nhắm cạnh mạn xuồng; tới gần mà đã ngắm đúng thì bơi thẳng qua (cứ bẻ lái theo xuồng thì xoay vòng quanh nó mãi).
					var lane := to_boat + Vector3(-n4.z, 0, n4.x) * _side * (2.2 + body_radius())
					if dboat < length * 0.5 + 2.0 and _dir.dot(lane.normalized()) > 0.985:
						_pass = true
					elif past > length:
						_pass = false
					if not _pass and (past < 0.0 or dboat > length * 0.5 + 4.0):
						want = lane
					spd = dash * 0.8
					turn_max = 0.0 if _pass else 1.5
					if past > length * 0.06 and dboat < length * 0.5 + 4.0:
						_lash = 0.0
						warned.emit(self)
					elif _state_t > 11.0:
						_go("stalk")
				else:
					_lash += delta
					turn_max = 0.0
					# Chậm lại sao cho lúc quật xuống thì chóp đuôi ngang xuồng.
					spd = clampf((length * 0.50 - past) / maxf(LASH_T + 0.2 - _lash, 0.25), 0.4, dash * 0.6)
					lift_to = 1.0 if _lash < LASH_T else -0.15
					if _lash >= LASH_T and _lift < 0.25:
						_air_t = maxf(_air_t, 6.0)
						_slam()
						_go("flinch")
		"leave":
			depth_to = -16.0
			depth_rate = 0.5
			want = _dir
			spd = dash * 0.8
			if _state_t > 6.0:
				queue_free()
				return
		"guided":
			want = guide_to - p
			spd = guide_speed
			depth_to = guide_depth
			depth_rate = 1.6
			turn_max = 2.2
	if state != "guided":
		spd *= vigor()
	_depth = lerpf(_depth, depth_to, 1.0 - exp(-depth_rate * delta))
	want.y = 0.0
	var turn := 0.0
	if want.length() > 0.01:
		turn = _dir.signed_angle_to(want.normalized(), Vector3.UP)
		_dir = _dir.rotated(Vector3.UP, clampf(turn * 2.2, -turn_max, turn_max) * delta).normalized()
	_spd = lerpf(_spd, spd, 1.0 - exp(-(6.0 if state == "recoil" else 2.6) * delta))
	var np := p + _dir * _spd * delta
	# Không rời vùng săn quá xa.
	if boat == null and state != "leave" and state != "guided" and Vector2(np.x - home.x, np.z - home.z).length() > radius * 1.6:
		_dir = Vector3(home.x - p.x, 0, home.z - p.z).normalized()
	np = _keep_off(np)
	np.y = Waves.height(np.x, np.z) + _depth
	velocity = (np - p) / maxf(delta, 0.0001)
	global_position = np
	_bank = lerpf(_bank, clampf(turn * (0.55 if kind == "ray" else 0.25), -0.4, 0.4) * (0.3 if whale else 1.0), 1.0 - exp(-4.0 * delta))
	_orient()
	_animate(delta, absf(_spd), turn, lift_to)
	_pose_sticks()
	if whale:
		_blow(delta)
	_surface_signs(delta)
	_update_wake(delta, _spd)
	_update_label(dboat, np)


func _orient() -> void:
	global_transform.basis = Basis.looking_at(_dir, Vector3.UP, true) * Basis(Vector3(0, 0, 1), -_bank + _roll)


## Dấu hiệu trên mặt nước: bọt khi quẫy, bóng và bong bóng khi lặn, máu rỉ khi bị thương nặng.
func _surface_signs(delta: float) -> void:
	_splash_t -= delta
	if _splash_t <= 0.0 and state in ["charge", "flinch", "warn", "runup"] and _depth > -2.0:
		_splash_t = 0.28 if state in ["warn", "flinch"] else 0.5
		var tail := tail_tip()
		FX.burst(get_parent(), Vector3(tail.x, Waves.height(tail.x, tail.z), tail.z), Color(0.95, 0.98, 1.0, 0.8), 7,
			Vector3.UP, 30.0, 2.0, 5.5, 0.7, 0.45 if not whale else 0.9, 1.5, Vector3(0, -9, 0))
	elif _splash_t <= 0.0 and _depth < -2.2 and state in ["dive", "recoil", "guided"]:
		_splash_t = 0.4
		var at := global_position + _dir * length * 0.3
		FX.burst(get_parent(), Vector3(at.x, Waves.height(at.x, at.z) + 0.05, at.z), Color(0.93, 0.98, 1.0, 0.7), 6,
			Vector3.UP, 60.0, 0.2, 0.7, 0.9, 0.22, 2.0, Vector3(0, -0.6, 0))
	# Bóng dưới nước: hiện khi lưng đã chìm hẳn.
	var top := _depth + length * float(_def["body"])
	_shadow.alpha = smoothstep(-0.2, -1.6, top) * (1.0 - 0.5 * smoothstep(-5.0, -13.0, _depth))
	_shadow.put(global_position, atan2(_dir.x, _dir.z))
	if hp < max_hp * 0.55 and _depth > -3.0:
		_drip_t -= delta
		if _drip_t <= 0.0:
			_drip_t = lerpf(0.7, 1.5, hp / (max_hp * 0.55))
			_blood_spot(0.7, 7.0)


func _update_label(dboat: float, np: Vector3) -> void:
	# Vạch máu mảnh trên đầu cá khi đang săn ở gần; tên chỉ hiện mấy giây đầu. Sắp tấn công thì đỏ và có dấu !
	_label.visible = boat != null and dboat < 60.0
	if not _label.visible:
		return
	var hot := attacking()
	_name_t -= get_process_delta_time()
	_label.text = "!" if hot else (tr(display_name) if _name_t > 0.0 else "")
	_label.modulate = Color(1.0, 0.42, 0.30) if hot else Color(1.0, 0.92, 0.75)
	var bm := _bar.material_override as ShaderMaterial
	bm.set_shader_parameter("ratio", hp / max_hp)
	bm.set_shader_parameter("tint", Color(0.95, 0.30, 0.20) if hot else Color(0.90, 0.80, 0.56))
	_label.global_position = np + Vector3(0, absf(_depth) + length * float(_def["fin"]) + 1.6, 0)


## Khoảng hở từ mõm tới be xuồng (âm = đã chạm).
func _nose_gap() -> float:
	return _boat_dist(nose()) - 1.05


## Khoảng cách ngang từ điểm q tới trục dọc xuồng.
func _boat_dist(q: Vector3) -> float:
	if boat == null or not is_instance_valid(boat):
		return 1e9
	var f := boat.global_transform.basis.z
	var a := Vector2(f.x, f.z).normalized()
	var r := Vector2(q.x - boat.global_position.x, q.z - boat.global_position.z)
	return (r - a * clampf(r.dot(a), -3.3, 3.3)).length()


## Thân cá không xuyên xuồng, không xuyên vỏ tàu (đang lặn dưới sống thì qua được).
func _keep_off(np: Vector3) -> Vector3:
	var rad := body_radius()
	var axis: Array = [0.42, 0.2, 0.0, -0.2, -0.40] if kind != "ray" else [0.1]
	if boat != null and is_instance_valid(boat) and _depth + rad > -0.7:
		var f := boat.global_transform.basis.z
		var a := Vector2(f.x, f.z).normalized()
		for u: float in axis:
			var q := np + _dir * length * u
			var r := Vector2(q.x - boat.global_position.x, q.z - boat.global_position.z)
			var off := r - a * clampf(r.dot(a), -3.3, 3.3)
			var need := 1.12 + rad * (1.0 if absf(u) < 0.3 else 0.55)
			var d := off.length()
			if d < need:
				var push := (off / d if d > 0.01 else Vector2(_dir.z, -_dir.x)) * (need - d)
				np += Vector3(push.x, 0, push.y)
	var w := get_parent()
	if w != null and w.has_method("nearby_ships"):
		for s_v: Variant in w.call("nearby_ships", np, length + 4.0):
			var s := s_v as Ship
			if s == null or s.visual == null:
				continue
			var inv := s.visual.global_transform.affine_inverse()
			var pts: Array = []
			for u2: float in axis:
				pts.append(inv * (np + _dir * length * u2 + Vector3(0, _depth - np.y, 0)))
			var mv := ShipLayout.hull_push_body(s.prof, pts, rad + 0.3, false, 1000.0)
			if mv != Vector3.ZERO:
				var g := s.visual.global_transform.basis * mv
				np += Vector3(g.x, 0, g.z)
	return np


## Nhịp đuôi theo tốc độ bơi (con to vẫy chậm), thân cong theo vòng lượn, giơ / đập đuôi.
func _animate(delta: float, spd: float, turn: float, lift_to: float) -> void:
	var hz := float(_def["hz"]) + spd / (length * 0.8)
	_phase = fposmod(_phase + TAU * hz * delta, TAU * 2.0)
	var k := clampf(spd / float(_def["speed"]), 0.45, 1.6)
	var a := float(_def["amp"]) * lerpf(0.7, 1.15, clampf(k - 0.45, 0.0, 1.0)) * (1.35 if state in ["flinch", "warn"] else 1.0)
	_amp = lerpf(_amp, a, 1.0 - exp(-3.0 * delta))
	var bend_to := 0.0 if _vertical() else clampf(turn * 0.12, -0.14, 0.14)
	if _lash >= 0.0 and boat != null and is_instance_valid(boat):
		bend_to = 0.13 * signf(global_transform.basis.x.dot(boat.global_position - global_position))      # quăng đuôi về phía xuồng
	_bend = lerpf(_bend, bend_to, 1.0 - exp(-3.0 * delta))
	_lift = move_toward(_lift, lift_to, delta * (1.1 if lift_to > 0.0 else 4.5))
	_push_shape()


func _push_shape() -> void:
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("amp", _amp)
	_mat.set_shader_parameter("bend", _bend)
	_mat.set_shader_parameter("lift", _lift)
	if not alive:
		_mat.set_shader_parameter("droop", droop)
		_mat.set_shader_parameter("droop_at", droop_at)
		_mat.set_shader_parameter("fin_limp", fin_limp)
		_mat.set_shader_parameter("bed", bed)
		_mat.set_shader_parameter("fold", fold)


func death() -> Dictionary:
	return DEATH.get(kind, DEATH["white"])


## Chết: vài cơn giãy yếu dần, thôi quẫy thì chìm nhẹ, lật (cá mập ngửa bụng, cá voi nằm nghiêng, cá đuối sấp rủ cánh), nổi lên
## rồi dập dềnh theo mặt sóng, thân đuôi vây mềm. Mọi thứ đi bằng lò xo từ đúng tư thế lúc còn sống nên không có chỗ khựng.
func _do_dead(delta: float) -> void:
	delta = minf(delta, 0.05)
	if _dead_t == 0.0:
		_die = signf(-_bank) if absf(_bank) > 0.03 else (1.0 if randf() < 0.5 else -1.0)
		_wave_k = 0.0
		_dep_v = 0.0
		_roll_v = 0.0
		_twitch = 0.0
	_dead_t += delta
	var d := death()
	var p := global_position
	# Cơn giãy: mỗi cơn yếu hơn cơn trước, thưa dần, tới giây thứ tư thì thôi.
	var life := exp(-_dead_t * 0.75) * (1.0 - smoothstep(3.2, 4.4, _dead_t))
	_twitch -= delta
	if _twitch <= 0.0 and life > 0.05:
		_twitch = lerpf(0.55, 1.3, clampf(_dead_t / 3.0, 0.0, 1.0)) * randf_range(0.8, 1.2)
		_jerk = life * float(d.throe)
		_roll_v += _jerk * randf_range(-0.9, 0.9)
		if _depth > -2.2 and _jerk > 0.12:
			var tail := tail_tip()
			FX.burst(get_parent(), Vector3(tail.x, Waves.height(tail.x, tail.z), tail.z), Color(0.95, 0.94, 0.94, 0.8), 4 + int(_jerk * 8.0),
				Vector3.UP, 35.0, 1.5, 2.0 + 4.0 * _jerk, 0.7, 0.4 if not whale else 0.85, 1.5, Vector3(0, -9, 0))
			Sfx.play("splash", tail, -10.0 + 8.0 * _jerk)
	_jerk = move_toward(_jerk, 0.0, delta * 0.9)
	var hz := float(_def["hz"]) * 0.35 + (1.5 if not whale else 0.55) * _jerk
	_phase = fposmod(_phase + TAU * hz * delta, TAU * 2.0)
	_amp = lerpf(_amp, float(_def["amp"]) * 1.5 * _jerk + 0.003, 1.0 - exp(-3.5 * delta))
	_lift = lerpf(_lift, 0.0, 1.0 - exp(-2.0 * delta))
	_spd = lerpf(_spd, 0.0, 1.0 - exp(-0.9 * delta))
	var np := _keep_off(p + _dir * _spd * delta)
	# Lật: lò xo có cản, chỉ có tác dụng khi con cá hết sức giữ mình.
	var slack := smoothstep(0.3, 2.0, _dead_t)
	_roll_v += ((_die * float(d.roll) - _roll) * float(d.k) * slack - _roll_v * float(d.c)) * delta
	_roll += _roll_v * delta
	_bank = lerpf(_bank, 0.0, 1.0 - exp(-1.0 * delta))
	# Nổi: thở ra hơi cuối thì chìm, rồi nổi lên, nhấp nhô mới yên.
	var thick := length * float(_def["body"])
	var goal := lerpf(minf(_depth, -1.3 - length * 0.05), thick * float(d.high), smoothstep(0.9, 2.6, _dead_t))
	_dep_v += ((goal - _depth) * 3.2 - _dep_v * 2.4) * delta
	_depth += _dep_v * delta
	# Nằm theo mặt sóng: lấy mặt nước ở mũi, đuôi và hai bên sườn.
	_wave_k = move_toward(_wave_k, smoothstep(-2.6, -0.4, _depth) * smoothstep(0.6, 2.4, _dead_t), delta * 0.5)
	var lat := Vector3.UP.cross(_dir) * length * (0.4 if kind == "ray" else 0.16)
	var fwd := _dir * length * 0.36
	var hn := Waves.height(np.x + fwd.x, np.z + fwd.z)
	var ht := Waves.height(np.x - fwd.x, np.z - fwd.z)
	var hl := Waves.height(np.x + lat.x, np.z + lat.z)
	var hr := Waves.height(np.x - lat.x, np.z - lat.z)
	var here := Waves.height(np.x, np.z)
	np.y = lerpf(here, (hn + ht + hl + hr + here) * 0.2, _wave_k) + _depth
	global_position = np
	var ease := 1.0 - exp(-2.2 * delta)
	_tip = lerpf(_tip, -atan2(hn - ht, length * 0.72) * _wave_k, ease)
	_bend = lerpf(_bend, 0.05 * sin(_dead_t * 0.55 + 1.0) * slack, 1.0 - exp(-0.8 * delta))
	var rock := atan2(hl - hr, lat.length() * 2.0) * _wave_k
	global_transform.basis = Basis.looking_at(_dir, Vector3.UP, true) * Basis(Vector3.RIGHT, _tip) * Basis(Vector3(0, 0, 1), -_bank + _roll + rock)
	# Đầu đuôi trĩu xuống, đung đưa trễ theo sóng.
	var soft := smoothstep(0.8, 3.6, _dead_t)
	set_limp(Vector3(0, -1, 0) + _dir * 0.25 * sin(_dead_t * 0.8), float(d.sag) * soft * (1.0 + 0.25 * sin(_dead_t * 1.1)), Vector2(0.05, 0.12), float(d.fin) * soft)
	_push_shape()
	_pose_sticks()
	_shadow.alpha = move_toward(_shadow.alpha, 0.0, delta)
	_shadow.put(np, atan2(_dir.x, _dir.z))
	if is_instance_valid(_pool):
		_pool.put(np, 0.0)


## Đuôi đập xuống mặt nước: cột nước lớn; xuồng ở trong tầm thì ăn một đòn.
func _slam() -> void:
	var t := tail_tip()
	t.y = Waves.height(t.x, t.z)
	FX.splash(get_parent(), t, 0.9)
	Sfx.play("splash_big", t, 5.0)
	if boat != null and is_instance_valid(boat) and Vector2(boat.global_position.x - t.x, boat.global_position.z - t.z).length() < SLAP_R:
		last_attack = "slap"
		rammed.emit(self)
	else:
		missed.emit(self)


## Cá voi trồi lưng lên thì phun vòi: cá nhà táng phun xiên về trước bên trái, lưng gù phun thẳng.
func _blow(delta: float) -> void:
	_spout_t -= delta
	if _spout_t > 0.0 or _depth < -2.2:
		return
	_spout_t = randf_range(7.0, 11.0)
	spout()


func spout() -> void:
	var b := global_transform.basis.orthonormalized()
	var at := global_position + b * Vector3(length * 0.03 if kind == "sperm" else 0.0, 0.0, length * (0.46 if kind == "sperm" else 0.34))
	at.y = Waves.height(at.x, at.z) + 0.3
	var dir := (b * Vector3(0.35, 1.0, 0.8)).normalized() if kind == "sperm" else Vector3.UP
	for i in 3:
		FX.burst(get_parent(), at, Color(0.93, 0.96, 1.0, 0.5 - i * 0.1), 16, dir, 7.0 + i * 8.0,
			5.0 + i * 1.5, 11.0 - i, 1.5, 0.7 + i * 0.35, 3.0, Vector3(0, -5.0, 0))
	Sfx.play("whale_blow", at, 1.0)


## Vệt rẽ nước hình chữ V: đậm khi vây nhô khỏi mặt nước, gợn mờ khi đang lặn (để còn biết cá ở đâu).
func _update_wake(delta: float, spd: float) -> void:
	for e: Array in _trail:
		e[2] = float(e[2]) + delta
	while not _trail.is_empty() and float(_trail[0][2]) > 2.6:
		_trail.pop_front()
	_trail_t -= delta
	var top := _depth + length * float(_def["fin"])
	if _trail_t <= 0.0 and spd > 1.0 and _depth > -8.0:
		_trail_t = 0.12
		var z := length * (0.0 if not whale else 0.1)
		var at := global_position + _dir * z
		_trail.append([Vector3(at.x, 0.0, at.z), Vector3(-_dir.z, 0.0, _dir.x).normalized(), 0.0, 1.0 if top > 0.05 else 0.5])
	var im := _wake.mesh as ImmediateMesh
	im.clear_surfaces()
	if _trail.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		var prev: Array = []
		for e2: Array in _trail:
			var age := float(e2[2])
			var c: Vector3 = e2[0]
			var side: Vector3 = e2[1]
			# Bọt đứt đoạn: độ đậm lồi lõm theo chỗ, không thành vạch liền như kẻ thước.
			var broken := 0.25 + 0.75 * absf(sin(c.x * 2.3 + c.z * 3.1 + sx))
			var a := clampf(age * 4.0, 0.0, 1.0) * (1.0 - age / 2.6) * 0.30 * broken * float(e2[3])
			var row: Array = []
			for w: Array in [[0.06 + age * 0.85, 0.0], [0.14 + age * 0.95, a], [0.26 + age * 1.1, 0.0]]:
				var q := c + side * sx * float(w[0]) * (1.0 + length * 0.04)
				q.y = Waves.height(q.x, q.z) + 0.05
				row.append([q, Color(0.95, 0.98, 1.0, float(w[1]))])
			if not prev.is_empty():
				for k in 2:
					for v: Array in [prev[k], prev[k + 1], row[k + 1], prev[k], row[k + 1], row[k]]:
						im.surface_set_color(v[1])
						im.surface_add_vertex(v[0])
			prev = row
	im.surface_end()
