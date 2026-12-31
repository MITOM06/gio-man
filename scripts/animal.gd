class_name Animal
extends Node3D
## Một con thú trên đảo: lợn rừng, nai, dê núi, khỉ, rắn độc, cá sấu. Mesh dựng bằng code (một mesh mỗi loài,
## chân / đầu / đuôi cử động trong shaders/animal.gdshader), mặt nhìn +Z, gốc toạ độ ở mặt đất dưới giữa thân.
## Có giao diện "chiến binh" như Shark (team, alive, hp, space_key, space_pos, hurt, stagger) để chém / bắn được.
## Quản lý đàn, sinh / dọn, lột da: scripts/wildlife.gd.

signal died(a: Animal)

## temper: shy = thấy người là chạy; angry = bị đánh (hoặc bị dồn sát) thì húc lại; snake = nằm im, lại gần thì cắn;
## ambush = cá sấu nằm rình ở bờ nước, lại gần thì đớp.
## sense = khoảng cách phát hiện người (nhân với độ lộ: cúi còn nửa, chạy nước rút thêm 25%).
## len / half = chiều dài thân (để trúng đạn dọc thân), r = bán kính thân, h = độ cao tâm thân.
const KINDS := {
	"lon": {"name": "Lợn rừng", "hp": 90.0, "walk": 1.2, "run": 6.4, "sense": 8.0, "temper": "angry", "dmg": 14.0, "reach": 1.5, "cd": 1.4,
		"half": 0.6, "r": 0.38, "h": 0.62, "gait": 2.6, "loot": {"thit": [4, 6], "da_thu": [2, 3]}, "shadow": true},
	"nai": {"name": "Nai", "hp": 60.0, "walk": 1.3, "run": 9.0, "sense": 24.0, "temper": "shy",
		"half": 0.6, "r": 0.32, "h": 1.0, "gait": 1.9, "loot": {"thit": [3, 5], "da_thu": [2, 4]}, "shadow": true},
	"de": {"name": "Dê núi", "hp": 45.0, "walk": 1.0, "run": 6.6, "sense": 15.0, "temper": "shy",
		"half": 0.45, "r": 0.28, "h": 0.68, "gait": 2.8, "loot": {"thit": [2, 3], "da_thu": [1, 2]}, "shadow": false},
	"khi": {"name": "Khỉ", "hp": 25.0, "walk": 1.3, "run": 5.6, "sense": 11.0, "temper": "shy",
		"half": 0.26, "r": 0.2, "h": 0.45, "gait": 4.2, "loot": {}, "shadow": false},
	"ran": {"name": "Rắn độc", "hp": 20.0, "walk": 0.45, "run": 2.4, "sense": 2.4, "temper": "snake", "dmg": 6.0, "reach": 1.8, "cd": 3.0,
		"half": 0.8, "r": 0.12, "h": 0.05, "gait": 5.0, "loot": {"da_ran": [1, 2]}, "shadow": false},
	"sau": {"name": "Cá sấu", "hp": 200.0, "walk": 0.8, "run": 6.0, "sense": 8.5, "temper": "ambush", "dmg": 26.0, "reach": 2.2, "cd": 2.2,
		"half": 1.6, "r": 0.4, "h": 0.3, "gait": 3.0, "loot": {"da_sau": [2, 3], "thit": [3, 5]}, "shadow": true},
	"tuan": {"name": "Tuần lộc", "hp": 80.0, "walk": 1.2, "run": 8.4, "sense": 20.0, "temper": "shy",
		"half": 0.62, "r": 0.34, "h": 1.0, "gait": 1.9, "loot": {"thit": [4, 6], "da_thu": [3, 5]}, "shadow": true},
	"soi": {"name": "Sói", "hp": 55.0, "walk": 1.4, "run": 7.0, "sense": 19.0, "temper": "hunter", "dmg": 11.0, "reach": 1.5, "cd": 1.5,
		"half": 0.5, "r": 0.26, "h": 0.6, "gait": 2.8, "loot": {"thit": [1, 2], "da_thu": [2, 3]}, "shadow": true},
	"gau": {"name": "Gấu trắng", "hp": 260.0, "walk": 1.1, "run": 6.2, "sense": 16.0, "temper": "hunter", "dmg": 30.0, "reach": 2.2, "cd": 2.0,
		"half": 1.0, "r": 0.5, "h": 0.95, "gait": 1.8, "loot": {"thit": [6, 9], "da_thu": [5, 7]}, "shadow": true},
	"cao": {"name": "Cáo", "hp": 22.0, "walk": 1.2, "run": 7.2, "sense": 16.0, "temper": "shy",
		"half": 0.34, "r": 0.18, "h": 0.36, "gait": 3.8, "loot": {"da_thu": [1, 2]}, "shadow": false},
	"tho": {"name": "Thỏ", "hp": 12.0, "walk": 0.9, "run": 7.6, "sense": 13.0, "temper": "shy",
		"half": 0.2, "r": 0.13, "h": 0.18, "gait": 5.0, "loot": {"thit": [1, 1]}, "shadow": false},
}

## Hình chiếu thân xuống đất để không đi xuyên vật thể: các vòng [độ lệch dọc thân (mét, + là phía đầu), bán kính].
## Rắn và đuôi cá sấu tính cả độ uốn sang ngang của shader.
const BODY := {
	"lon": [[-0.45, 0.30], [0.1, 0.37], [0.65, 0.25], [1.0, 0.12]],
	"nai": [[-0.45, 0.26], [0.1, 0.28], [0.6, 0.16], [0.9, 0.24]],
	"de": [[-0.3, 0.23], [0.15, 0.23], [0.6, 0.16]],
	"khi": [[-0.5, 0.12], [-0.15, 0.16], [0.2, 0.16], [0.36, 0.12]],
	"ran": [[0.85, 0.07], [0.45, 0.12], [0.0, 0.18], [-0.45, 0.2], [-0.8, 0.18]],
	"sau": [[1.8, 0.14], [1.35, 0.2], [0.85, 0.32], [0.55, 0.6], [0.0, 0.42], [-0.5, 0.62], [-1.0, 0.28], [-1.5, 0.3], [-2.0, 0.32]],
	"tuan": [[-0.45, 0.28], [0.1, 0.29], [0.6, 0.18], [0.95, 0.22]],
	"soi": [[-0.4, 0.17], [0.0, 0.19], [0.4, 0.17], [0.75, 0.10]],
	"gau": [[-0.6, 0.48], [0.1, 0.48], [0.7, 0.42], [1.35, 0.22]],
	"cao": [[-0.4, 0.12], [-0.05, 0.13], [0.3, 0.12]],
	"tho": [[-0.1, 0.11], [0.1, 0.10]],
}

static var _meshes := {}
static var resolve_us := 0       # thời gian chống xuyên vật thể cộng dồn (wildlife.gd đọc rồi xoá mỗi khung)
static var _shader: Shader

var kind := "lon"
var team := "enemy"
var alive := true
var hp := 60.0
var max_hp := 60.0
var display_name := ""
var herd := 0                    # mã đàn (wildlife.gd): một con hoảng là cả đàn chạy
var looted := false
var state := "idle"              # idle | walk | flee | charge | back | strike | dead
var anger := 0.0                 # còn bao lâu thì hết cáu (lợn rừng, cá sấu)
var home := Vector3.ZERO         # chỗ đàn quanh quẩn (wildlife.gd dời dần)
var world: Node = null
var island: Island = null
var dead_t := 0.0
var far := false                 # wildlife.gd đặt: ở xa camera thì không cập nhật hoạt cảnh
var tame := false                # kịch bản thử (chụp ảnh): không để ý người chơi

var _def: Dictionary = {}
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _dir := Vector3.FORWARD
var _goal := Vector3.ZERO
var _state_t := 0.0
var _phase := 0.0
var _wag := 0.0
var _graze := 0.0
var _speed := 0.0
var _cd := 0.0
var _stagger := 0.0
var _roll := 0.0
var _rng := RandomNumberGenerator.new()
var _tilt := Basis.IDENTITY
var _detour := Vector3.ZERO
var _circles: Array = []
var _detour_t := 0.0


static func create(kind_name: String, seed_v: int, variant := 0) -> Animal:
	var a := Animal.new()
	a.kind = kind_name
	a._def = KINDS[kind_name]
	a.display_name = str(a._def["name"])
	a.max_hp = float(a._def["hp"])
	a.hp = a.max_hp
	a._rng.seed = seed_v
	a._phase = a._rng.randf() * TAU
	a._wag = a._rng.randf() * TAU
	if _shader == null:
		_shader = load("res://shaders/animal.gdshader")
	a._mesh = MeshInstance3D.new()
	a._mesh.mesh = mesh_for(kind_name, variant)
	a._mat = ShaderMaterial.new()
	a._mat.shader = _shader
	a._mat.set_shader_parameter("bob", {"lon": 0.035, "nai": 0.05, "de": 0.04, "khi": 0.05, "ran": 0.0, "sau": 0.01, "tuan": 0.05, "soi": 0.04, "gau": 0.05, "cao": 0.03, "tho": 0.07}[kind_name])
	a._mesh.material_override = a._mat
	a._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(a._mesh)
	# Mỗi con to nhỏ khác nhau chút.
	var s := a._rng.randf_range(0.9, 1.1)
	if variant == 1 and kind_name == "nai":
		s *= 1.08
	a._mesh.scale = Vector3.ONE * s
	return a


# ---------- Giao diện chiến binh ----------

func space_key() -> int:
	return 0


## Điểm trên trục thân gần người chơi nhất (cá sấu dài 4 m: chém vào đầu hay đuôi đều trúng).
func space_pos() -> Vector3:
	var half := float(_def["half"]) * _mesh.scale.z
	var c := global_position
	if world == null or half < 0.5:
		return c
	var ch: Node3D = world.get("character")
	if ch == null:
		return c
	var ax := global_transform.basis.z.normalized()
	var t := clampf((ch.global_position - c).dot(ax), -half, half)
	return c + ax * t


func facing_dir() -> Vector3:
	return _dir


func head_global() -> Vector3:
	return global_position + Vector3(0, float(_def["h"]) + 0.5, 0)


## Trục thân để thử trúng đạn: [đầu, giữa, đuôi] toàn cục và bán kính.
func hit_points() -> Array:
	var ax := global_transform.basis.z.normalized() * float(_def["half"]) * _mesh.scale.z
	var c := global_position + global_transform.basis.y.normalized() * float(_def["h"]) * _mesh.scale.y
	return [c + ax * 0.8, c, c - ax * 0.8]


func hit_radius() -> float:
	return float(_def["r"]) * _mesh.scale.x


func stagger(t := 0.8) -> void:
	_stagger = maxf(_stagger, t)


func hurt(dmg: float, attacker: Node, _kind: String) -> void:
	if not alive:
		return
	hp -= dmg
	if world != null:
		FX.blood(world, hit_points()[1] + Vector3(0, 0.1, 0))
	if hp <= 0.0:
		hp = 0.0
		_die()
		return
	var temper := str(_def["temper"])
	var from := global_position - Vector3(0, 0, 1)
	if attacker is Node3D:
		from = (attacker as Node3D).global_position
	if temper in ["angry", "ambush", "hunter"]:
		# Lợn rừng / cá sấu bị đau thì quay lại húc, trừ khi sắp chết.
		if hp < max_hp * 0.28 and temper != "ambush" and kind != "gau":
			flee_from(from, 8.0)
		else:
			anger = 14.0
			_set_state("charge")
	else:
		flee_from(from, 7.0)


func _die() -> void:
	alive = false
	state = "dead"
	dead_t = 0.0
	_speed = 0.0
	_mat.set_shader_parameter("stride", 0.0)
	_mat.set_shader_parameter("slither", 0.0)
	Sfx.play("body_fall", global_position, -2.0 if kind in ["lon", "sau", "nai", "tuan", "gau", "soi"] else -8.0)
	if kind in ["lon", "de"]:
		Sfx.play("pig" if kind == "lon" else "goat", global_position, -3.0, 0.9)
	# Ngã nghiêng thì thân choán rộng thêm: đẩy xác ra khỏi gốc cây / vách gần đó.
	var lie := resolve(global_position, _dir, float(_def["h"]) * 0.5)
	if lie.x != INF:
		global_position = Vector3(lie.x, _ground(lie), lie.z)
	died.emit(self)


# ---------- Hành vi ----------

func _set_state(s: String) -> void:
	state = s
	_state_t = 0.0


## Hoảng chạy khỏi một điểm (người, tiếng súng) trong ít nhất secs giây.
func flee_from(from: Vector3, secs := 6.0) -> void:
	if not alive or state == "charge" and anger > 0.0:
		return
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
	_goal = global_position + away.normalized() * 30.0
	_set_state("flee")
	_state_t = -maxf(0.0, secs - 6.0)


## Có nên hoảng khi người chơi ở khoảng cách d không.
func notices(d: float, vis: float) -> bool:
	return d < float(_def["sense"]) * vis


## Một bước AI + di chuyển. ch = nhân vật người chơi (đang trên bờ) hoặc null.
func tick(delta: float, ch: PlayerCharacter) -> void:
	_state_t += delta
	_cd = maxf(0.0, _cd - delta)
	anger = maxf(0.0, anger - delta)
	if state == "dead":
		_tick_dead(delta)
		return
	var temper := str(_def["temper"])
	var to_p := Vector3.ZERO
	var dp := 1e9
	var p_ok := not tame and ch != null and ch.alive and ch.active and ch.ship == null and ch.level != "swim" and ch.level != "dive"
	if p_ok:
		to_p = ch.global_position - global_position
		to_p.y = 0.0
		dp = to_p.length()
	var vis := ch.visibility() if p_ok else 1.0
	# Người đang leo thang / tường / cây ở trên cao ngay trên đầu thì không với tới (R2, 15/12: lợn rừng đứng dưới chân
	# tháp quan sát Đảo Rùa húc chết người đang leo thang ở độ cao 5-9 m vì chỉ đo khoảng cách ngang).
	var reach_ok := p_ok and absf(ch.global_position.y - global_position.y) < 2.0
	var spd := 0.0
	var want := _dir
	if _stagger > 0.0:
		_stagger -= delta
		spd = 0.0
	else:
		match state:
			"idle", "walk":
				if p_ok and temper == "shy" and notices(dp, vis):
					flee_from(ch.global_position)
					return
				if p_ok and temper == "angry" and dp < float(_def["sense"]) * 0.45 * vis:
					# Lợn rừng bị dồn sát: húc luôn.
					anger = 8.0
					_set_state("charge")
					return
				if p_ok and temper == "hunter" and dp < float(_def["sense"]) * vis and reach_ok:
					# Sói, gấu: thấy người là lao tới, cả đàn cùng lên.
					anger = 12.0
					_set_state("charge")
					return
				if p_ok and temper == "ambush" and dp < float(_def["sense"]) * maxf(vis, 0.6):
					anger = 6.0
					_set_state("charge")
					return
				if p_ok and temper == "snake" and dp < float(_def["sense"]) * maxf(vis, 0.6) and _cd <= 0.0:
					_set_state("strike")
					return
				if state == "idle":
					if _state_t > _rng.randf_range(2.5, 7.0):
						_goal = _pick_wander()
						_set_state("walk")
				else:
					want = _goal - global_position
					spd = float(_def["walk"])
					if Vector2(want.x, want.z).length() < 0.8 or _state_t > 14.0:
						_set_state("idle")
			"flee":
				want = _goal - global_position
				if p_ok and dp < 40.0:
					want = want.normalized() + (-to_p.normalized()) * 0.8
				spd = float(_def["run"])
				if _state_t > 6.0 and (not p_ok or dp > float(_def["sense"]) * 1.6):
					_goal = global_position
					_set_state("idle")
			"charge":
				if not p_ok or anger <= 0.0 or dp > 45.0 or (temper == "ambush" and global_position.distance_to(home) > 22.0):
					_goal = home
					_set_state("walk")
				else:
					want = to_p
					spd = float(_def["run"])
					if temper == "ambush" and dp > 5.0:
						spd *= 0.55        # cá sấu bò chậm trên cạn, chỉ đớp nhanh khi sát
					if dp < float(_def["reach"]) and _cd <= 0.0 and reach_ok:
						_bite(ch)
						_set_state("back")
			"back":
				# Húc xong lùi ra lấy đà rồi húc tiếp.
				want = -to_p if p_ok else _dir
				spd = float(_def["walk"]) * 2.0
				if _state_t > 0.9:
					_set_state("charge" if anger > 0.0 else "idle")
			"strike":
				# Rắn ngóc đầu đớp một cái rồi trườn đi.
				want = to_p
				spd = 0.0
				if _state_t > 0.25:
					if reach_ok and dp < float(_def["reach"]):
						_bite(ch)
					else:
						_cd = 1.0
					if p_ok:
						flee_from(ch.global_position, 4.0)
					else:
						_set_state("idle")
	_move(delta, want, spd)
	_animate(delta)


func _bite(ch: PlayerCharacter) -> void:
	_cd = float(_def.get("cd", 2.0))
	if ch == null or not ch.alive:
		return
	ch.hurt(float(_def.get("dmg", 5.0)), self, "sword")
	if kind == "ran" and ch.alive and world != null and world.get("wildlife") != null:
		world.get("wildlife").call("poison_player", 10.0)


func _pick_wander() -> Vector3:
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(3.0, 10.0)
	return home + Vector3(cos(a), 0, sin(a)) * r


## Đất chỗ này đi được không (trên mặt nước, không quá dốc, không vào thị trấn / trại).
func _ground_ok(p: Vector3) -> bool:
	if island == null or world == null:
		return true
	var wl: Node = world.get("wildlife")
	return wl == null or bool(wl.call("ground_ok", island, p, kind))


func _move(delta: float, want: Vector3, spd: float) -> void:
	want.y = 0.0
	var old_p := global_position
	var old_dir := _dir
	if _detour_t > 0.0:
		_detour_t -= delta
		want = _detour
	if want.length() > 0.01:
		var turn := 5.0 if state in ["flee", "charge"] else 2.5
		_dir = _dir.slerp(want.normalized(), 1.0 - exp(-turn * delta)).normalized()
		_dir.y = 0.0
		_dir = _dir.normalized() if _dir.length() > 0.01 else Vector3.FORWARD
	_speed = lerpf(_speed, spd, 1.0 - exp(-6.0 * delta))
	var p := global_position
	if _speed > 0.05:
		var np := p + _dir * _speed * delta
		if _ground_ok(np):
			p = np
		else:
			# Gặp nước / vách / thị trấn: quay về chỗ đàn quanh quẩn.
			var back := home - p
			back.y = 0.0
			_dir = back.normalized() if back.length() > 0.5 else -_dir
			if state == "walk" or state == "flee":
				_goal = home
	# Không đi xuyên vật thể: đẩy thân ra khỏi thân cây, đá, nhà, tường, thân tàu (đứng yên, không xoay thì khỏi xét).
	var fixed := p if (p == old_p and _dir == old_dir) else resolve(p, _dir)
	if fixed.x == INF:
		# Kẹt (giữa hai khối): đứng lại chỗ cũ, rẽ ngang một lúc.
		p = old_p
		_dir = old_dir
		_speed *= 0.3
		_start_detour(old_dir)
	else:
		var moved := Vector2(fixed.x - old_p.x, fixed.z - old_p.z).length()
		if _speed > 0.5 and moved < _speed * delta * 0.25 and _detour_t <= 0.0:
			_start_detour(_dir)       # bị chặn đầu: vòng sang bên
		p = fixed
	var gy := _ground(p)
	p.y = gy
	global_position = p
	# Nghiêng theo dốc: đo đất ở mũi và đuôi.
	var half := float(_def["half"])
	var fy := _ground(p + _dir * half)
	var by := _ground(p - _dir * half)
	var pitch := atan2(fy - by, half * 2.0) if kind != "ran" else 0.0
	_tilt = _tilt.slerp(Basis(Vector3.RIGHT, -clampf(pitch, -0.6, 0.6)), 1.0 - exp(-8.0 * delta))
	global_transform.basis = Basis.looking_at(_dir, Vector3.UP, true) * _tilt


func _start_detour(d: Vector3) -> void:
	var side := Vector3(d.z, 0, -d.x)
	if _rng.randf() < 0.5:
		side = -side
	_detour = (side + d * 0.2).normalized()
	_detour_t = 0.8


## Các vòng tròn chiếm chỗ của thân (dọc trục thân): [độ lệch theo hướng mặt, bán kính], đã nhân tỉ lệ.
func body_circles(extra := 0.0) -> Array:
	if _circles.is_empty():
		var sc := _mesh.scale.x
		for c: Array in BODY[kind]:
			_circles.append([float(c[0]) * sc, float(c[1]) * sc])
	if extra == 0.0:
		return _circles
	var out: Array = []
	for c: Array in _circles:
		out.append([c[0], float(c[1]) + extra])
	return out


## Đặt thân ở p hướng dir mà không lún vào vật thể nào: trả vị trí đã đẩy ra, hoặc Vector3(INF, 0, 0) nếu kẹt.
func resolve(p: Vector3, dir: Vector3, extra := 0.0) -> Vector3:
	if island == null:
		return p
	var t0 := Time.get_ticks_usec()
	var out := _resolve(p, dir, extra)
	resolve_us += Time.get_ticks_usec() - t0
	return out


func _resolve(p: Vector3, dir: Vector3, extra: float) -> Vector3:
	var circles := body_circles(extra)
	var wl: Wildlife = world.get("wildlife") if world != null else null
	var ships := wl != null and not wl.ship_obs.is_empty()
	if not ships and not island.obstacles_near(p.x, p.z):
		return p
	for pass_i in 4:
		var total := Vector2.ZERO
		for c: Array in circles:
			var cx := p.x + dir.x * float(c[0])
			var cz := p.z + dir.z * float(c[0])
			var push := island.obstacle_push(cx, cz, float(c[1]))
			if ships:
				push += wl.ship_push(Vector3(cx + push.x, 0, cz + push.y), float(c[1]))
			if push != Vector2.ZERO:
				p.x += push.x
				p.z += push.y
				total += push
		if total == Vector2.ZERO:
			return p
	return Vector3(INF, 0, 0)


## Độ lún sâu nhất của thân vào vật thể (kiểm thử, duyệt toàn bộ khối của đảo).
func penetration() -> float:
	if island == null:
		return 0.0
	var worst := 0.0
	for c: Array in body_circles(0.0 if alive else float(_def["h"]) * 0.5):
		var cp := global_position + _dir * float(c[0])
		worst = maxf(worst, island.obstacle_depth(cp.x, cp.z, float(c[1])))
	return worst


## Xê dịch thân một đoạn v (tách khỏi con khác / khỏi người chơi) nếu chỗ mới không lún vào vật thể.
func nudge(v: Vector3) -> void:
	var p := resolve(global_position + v, _dir)
	if p.x != INF:
		global_position = Vector3(p.x, _ground(p), p.z)


func _ground(p: Vector3) -> float:
	if island != null:
		return island.ground_y(p.x, p.z)
	if world != null:
		return float(world.call("terrain_height", p))
	return p.y


func _animate(delta: float) -> void:
	_wag += delta * (3.0 if state == "idle" else 6.0)
	if far:
		return
	var leg := float(_def["gait"])
	_phase += delta * _speed * leg
	var stride := clampf(_speed / maxf(float(_def["walk"]) * 1.5, 0.1), 0.0, 1.0)
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("stride", stride)
	_mat.set_shader_parameter("wag", _wag)
	var gz := 0.0
	if state == "idle" and kind in ["nai", "de", "lon", "tuan", "tho"]:
		gz = 1.0 if fmod(_state_t, 6.0) < 4.0 else 0.0
		if kind == "nai":
			gz *= 1.8
	elif kind == "sau" and (state == "charge" or state == "back"):
		gz = -0.35         # cá sấu há miệng ngóc đầu khi lao tới
	elif kind == "ran" and state == "strike":
		gz = -0.6
	_graze = lerpf(_graze, gz, 1.0 - exp(-3.0 * delta))
	_mat.set_shader_parameter("graze", _graze)
	if kind == "ran" or kind == "sau":
		_mat.set_shader_parameter("slither", clampf(_speed / float(_def["run"]) * 1.5, 0.0, 1.0))
		if kind == "ran":
			_phase += delta * 1.5     # rắn nằm yên vẫn uốn nhẹ


## Chết: lật nghiêng (kiểu ngã ragdoll), rắn thì ngửa bụng.
func _tick_dead(delta: float) -> void:
	dead_t += delta
	var target := PI * 0.5 if kind != "ran" else PI
	_roll = lerpf(_roll, target, 1.0 - exp(-(5.0 if dead_t < 0.6 else 2.0) * delta))
	var p := global_position
	var drop := sin(_roll) * float(_def["r"]) * 0.55 if kind != "ran" else 0.0
	p.y = _ground(p) + drop * 0.2
	global_position = p
	global_transform.basis = Basis.looking_at(_dir, Vector3.UP, true) * _tilt * Basis(Vector3.FORWARD, _roll)
	# Đã lột da: xác lún xuống đất rồi biến mất.
	if looted:
		_mesh.position.y -= delta * 0.25
		if _mesh.position.y < -1.2:
			queue_free()


# ---------- Mesh ----------

static func mesh_for(kind_name: String, variant := 0) -> ArrayMesh:
	var key := "%s_%d" % [kind_name, variant]
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match kind_name:
			"lon":
				_boar(st)
			"nai":
				_deer(st, variant == 1)
			"de":
				_goat(st, variant)
			"khi":
				_monkey(st)
			"ran":
				_snake(st, variant)
			"sau":
				_croc(st)
			"tuan":
				AnimalMore.reindeer(st)
			"soi":
				AnimalMore.canine(st, 1.12, Color(0.52, 0.51, 0.49), Color(0.80, 0.78, 0.74), Color(0.20, 0.19, 0.18), 1.0)
			"gau":
				AnimalMore.bear(st)
			"cao":
				if variant == 1:
					AnimalMore.canine(st, 0.62, Color(0.87, 0.87, 0.85), Color(0.93, 0.93, 0.91), Color(0.62, 0.61, 0.60), 1.5)
				else:
					AnimalMore.canine(st, 0.62, Color(0.60, 0.31, 0.14), Color(0.86, 0.80, 0.72), Color(0.13, 0.10, 0.09), 1.5)
			"tho":
				AnimalMore.hare(st, variant == 1)
		_meshes[key] = st.commit()
	return _meshes[key]


static func _vert(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, part: int, piv: Vector2) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(piv)
	st.set_uv2(Vector2(part, 0))
	st.add_vertex(p)


## Khối elip tâm c, bán trục r (theo hệ trục b). under = màu bụng (phần dưới pha dần sang).
static func _ell(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, part := 0, piv := Vector2.ZERO, b := Basis.IDENTITY,
		under := Color(-1, 0, 0), rings := 6, segs := 9) -> void:
	var grid: Array = []
	for i in rings + 1:
		var v := PI * i / rings
		var row: Array = []
		for j in segs + 1:
			var u := TAU * j / segs
			var unit := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			var p := c + b * (unit * r)
			var n := (b * Vector3(unit.x / r.x, unit.y / r.y, unit.z / r.z)).normalized()
			var cc := col
			if under.r >= 0.0:
				cc = col.lerp(under, smoothstep(-0.2, -0.75, unit.y))
			row.append([p, n, cc])
		grid.append(row)
	for i in rings:
		for j in segs:
			var q := [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
			for k: int in [0, 1, 2, 0, 2, 3]:
				_vert(st, q[k][0], q[k][1], q[k][2], part, piv)


## Ống thon từ a tới b (chân, sừng, đuôi). Có nắp hai đầu.
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, part := 0, piv := Vector2.ZERO,
		sides := 6, col_b := Color(-1, 0, 0)) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	var cb := col if col_b.r < 0.0 else col_b
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var quad := [[a + d0 * ra, d0, col], [b + d0 * rb, d0, cb], [b + d1 * rb, d1, cb], [a + d1 * ra, d1, col]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			_vert(st, quad[k][0], quad[k][1], quad[k][2], part, piv)
		_vert(st, b, axis, cb, part, piv)
		_vert(st, b + d1 * rb, axis, cb, part, piv)
		_vert(st, b + d0 * rb, axis, cb, part, piv)
		_vert(st, a, -axis, col, part, piv)
		_vert(st, a + d0 * ra, -axis, col, part, piv)
		_vert(st, a + d1 * ra, -axis, col, part, piv)


## Chuỗi ống nối các điểm (đuôi khỉ, sừng cong, gạc nai).
static func _chain(st: SurfaceTool, pts: Array, r0: float, r1: float, col: Color, part := 0, piv := Vector2.ZERO, sides := 5) -> void:
	var n := pts.size() - 1
	for i in n:
		_limb(st, pts[i], pts[i + 1], lerpf(r0, r1, float(i) / n), lerpf(r0, r1, float(i + 1) / n), col, part, piv, sides)


## Bốn chân: hip = độ cao khớp háng, fz / bz = vị trí chân trước / sau, w = nửa khoảng cách hai chân.
static func _legs(st: SurfaceTool, hip: float, fz: float, bz: float, w: float, r0: float, r1: float, col: Color, hoof: Color,
		splay := 0.0, hoof_h := 0.06) -> void:
	var spots := [[1, -1.0, fz], [2, 1.0, fz], [3, -1.0, bz], [4, 1.0, bz]]
	for s: Array in spots:
		var part: int = s[0]
		var sx: float = s[1]
		var z: float = s[2]
		var top := Vector3(w * sx, hip, z)
		var foot := Vector3((w + splay) * sx, hoof_h, z)
		var piv := Vector2(hip, z)
		_limb(st, top, foot, r0, r1, col, part, piv, 6)
		_limb(st, foot, Vector3(foot.x, 0.0, z + 0.01), r1 * 1.05, r1 * 1.15, hoof, part, piv, 6)


static func _boar(st: SurfaceTool) -> void:
	var fur := Color(0.45, 0.35, 0.26)
	var dark := Color(0.22, 0.17, 0.13)
	var belly := Color(0.36, 0.29, 0.22)
	var snout := Color(0.52, 0.40, 0.37)
	var tusk := Color(0.93, 0.90, 0.80)
	var hoof := Color(0.10, 0.09, 0.08)
	# Thân: mông thon, vai u cao, bờm dựng dọc sống lưng.
	_ell(st, Vector3(0, 0.62, -0.12), Vector3(0.27, 0.29, 0.50), fur, 0, Vector2.ZERO, Basis.IDENTITY, belly)
	_ell(st, Vector3(0, 0.68, 0.22), Vector3(0.30, 0.35, 0.40), fur, 0, Vector2.ZERO, Basis.IDENTITY, belly)
	_ell(st, Vector3(0, 0.95, 0.10), Vector3(0.05, 0.07, 0.46), dark, 0, Vector2.ZERO, Basis(Vector3.RIGHT, -0.08), Color(-1, 0, 0), 4, 6)
	_legs(st, 0.58, 0.36, -0.42, 0.15, 0.075, 0.042, dark, hoof)
	# Đầu hình nêm dài chúi xuống, mõm có đĩa mũi, nanh cong lên, tai nhỏ dựng.
	var hp := Vector2(0.70, 0.52)
	var hb := Basis(Vector3.RIGHT, 0.45)
	_ell(st, Vector3(0, 0.64, 0.68), Vector3(0.17, 0.21, 0.24), fur, 5, hp, hb, belly)
	_limb(st, Vector3(0, 0.60, 0.74), Vector3(0, 0.42, 1.06), 0.15, 0.085, fur, 5, hp, 7, fur.darkened(0.15))
	_limb(st, Vector3(0, 0.42, 1.055), Vector3(0, 0.405, 1.085), 0.085, 0.08, snout, 5, hp, 7)
	for sx: float in [-1.0, 1.0]:
		_chain(st, [Vector3(0.07 * sx, 0.43, 0.99), Vector3(0.11 * sx, 0.48, 1.03), Vector3(0.12 * sx, 0.56, 1.00)], 0.018, 0.006, tusk, 5, hp, 4)
		_ell(st, Vector3(0.11 * sx, 0.86, 0.60), Vector3(0.04, 0.08, 0.03), fur.darkened(0.2), 5, hp, Basis(Vector3.FORWARD, -0.45 * sx), Color(-1, 0, 0), 4, 6)
		_ell(st, Vector3(0.105 * sx, 0.68, 0.80), Vector3(0.022, 0.022, 0.022), Color(0.03, 0.03, 0.03), 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
	# Đuôi mảnh có chùm lông.
	var tp := Vector2(0.70, -0.60)
	_limb(st, Vector3(0, 0.72, -0.58), Vector3(0, 0.50, -0.70), 0.018, 0.012, fur, 6, tp, 4)
	_ell(st, Vector3(0, 0.48, -0.71), Vector3(0.03, 0.05, 0.03), dark, 6, tp, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)


static func _deer(st: SurfaceTool, stag: bool) -> void:
	var coat := Color(0.62, 0.42, 0.25)
	var belly := Color(0.90, 0.85, 0.75)
	var dark := Color(0.30, 0.21, 0.14)
	var hoof := Color(0.12, 0.10, 0.08)
	_ell(st, Vector3(0, 1.0, 0.0), Vector3(0.22, 0.27, 0.58), coat, 0, Vector2.ZERO, Basis.IDENTITY, belly)
	# Đùi sau và vai cho ra dáng.
	for sx: float in [-1.0, 1.0]:
		_ell(st, Vector3(0.12 * sx, 0.93, -0.36), Vector3(0.10, 0.24, 0.17), coat, 0, Vector2.ZERO, Basis.IDENTITY, belly, 5, 7)
		_ell(st, Vector3(0.11 * sx, 0.96, 0.34), Vector3(0.09, 0.2, 0.13), coat, 0, Vector2.ZERO, Basis.IDENTITY, belly, 5, 7)
	_legs(st, 0.88, 0.36, -0.40, 0.12, 0.055, 0.026, coat.darkened(0.1), hoof)
	# Cổ dài ngẩng cao, đầu thon, tai to; nai đực có gạc.
	var np := Vector2(1.12, 0.40)
	_ell(st, Vector3(0, 1.34, 0.56), Vector3(0.10, 0.30, 0.12), coat, 5, np, Basis(Vector3.RIGHT, 0.5), belly, 5, 7)
	var hb := Basis(Vector3.RIGHT, 0.25)
	_ell(st, Vector3(0, 1.60, 0.76), Vector3(0.095, 0.10, 0.19), coat, 5, np, hb, belly)
	_limb(st, Vector3(0, 1.57, 0.88), Vector3(0, 1.52, 0.97), 0.06, 0.045, dark, 5, np, 6)
	for sx: float in [-1.0, 1.0]:
		_ell(st, Vector3(0.11 * sx, 1.71, 0.69), Vector3(0.035, 0.10, 0.055), coat, 5, np, Basis(Vector3.FORWARD, -0.9 * sx), Color(-1, 0, 0), 4, 6)
		_ell(st, Vector3(0.075 * sx, 1.64, 0.83), Vector3(0.02, 0.02, 0.02), Color(0.03, 0.03, 0.03), 5, np, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
		if stag:
			var ant := Color(0.74, 0.66, 0.52)
			var base := Vector3(0.05 * sx, 1.69, 0.73)
			var mid := Vector3(0.16 * sx, 1.90, 0.66)
			var top := Vector3(0.22 * sx, 2.10, 0.58)
			_chain(st, [base, mid, top, Vector3(0.24 * sx, 2.22, 0.66)], 0.022, 0.01, ant, 5, np, 4)
			_limb(st, mid, mid + Vector3(0.02 * sx, 0.14, 0.12), 0.015, 0.008, ant, 5, np, 4)
			_limb(st, top, top + Vector3(-0.04 * sx, 0.14, -0.05), 0.013, 0.007, ant, 5, np, 4)
	# Đuôi trắng ngắn.
	_ell(st, Vector3(0, 1.06, -0.60), Vector3(0.05, 0.09, 0.04), belly, 6, Vector2(1.1, -0.57), Basis(Vector3.RIGHT, 0.4), Color(-1, 0, 0), 4, 6)


static func _goat(st: SurfaceTool, variant: int) -> void:
	var coats := [Color(0.84, 0.81, 0.74), Color(0.48, 0.40, 0.32), Color(0.30, 0.27, 0.25)]
	var coat: Color = coats[variant % coats.size()]
	var belly := coat.lightened(0.25)
	var horn := Color(0.36, 0.31, 0.25)
	var hoof := Color(0.12, 0.10, 0.09)
	_ell(st, Vector3(0, 0.70, 0.0), Vector3(0.20, 0.23, 0.44), coat, 0, Vector2.ZERO, Basis.IDENTITY, belly)
	_legs(st, 0.56, 0.28, -0.30, 0.11, 0.05, 0.028, coat.darkened(0.12), hoof)
	var np := Vector2(0.82, 0.32)
	_ell(st, Vector3(0, 0.90, 0.44), Vector3(0.09, 0.19, 0.10), coat, 5, np, Basis(Vector3.RIGHT, 0.5), belly, 5, 7)
	_ell(st, Vector3(0, 1.04, 0.58), Vector3(0.075, 0.085, 0.17), coat, 5, np, Basis(Vector3.RIGHT, 0.5), belly)
	_limb(st, Vector3(0, 0.95, 0.66), Vector3(0, 0.84, 0.70), 0.035, 0.012, coat.darkened(0.3), 5, np, 4)    # râu dê
	for sx: float in [-1.0, 1.0]:
		_chain(st, [Vector3(0.04 * sx, 1.10, 0.56), Vector3(0.07 * sx, 1.24, 0.50), Vector3(0.10 * sx, 1.26, 0.38), Vector3(0.11 * sx, 1.18, 0.30)], 0.026, 0.008, horn, 5, np, 5)
		_ell(st, Vector3(0.10 * sx, 1.05, 0.52), Vector3(0.07, 0.022, 0.035), coat, 5, np, Basis(Vector3.FORWARD, 0.3 * sx), Color(-1, 0, 0), 4, 6)
		_ell(st, Vector3(0.06 * sx, 1.07, 0.64), Vector3(0.016, 0.016, 0.016), Color(0.05, 0.04, 0.02), 5, np, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
	_limb(st, Vector3(0, 0.84, -0.42), Vector3(0, 0.95, -0.50), 0.03, 0.015, coat, 6, Vector2(0.84, -0.42), 4)


static func _monkey(st: SurfaceTool) -> void:
	var fur := Color(0.45, 0.35, 0.25)
	var light := Color(0.68, 0.57, 0.44)
	var face := Color(0.80, 0.63, 0.52)
	# Thân chúi về sau: vai cao hơn hông (tay dài hơn chân).
	_ell(st, Vector3(0, 0.44, 0.0), Vector3(0.13, 0.15, 0.27), fur, 0, Vector2.ZERO, Basis(Vector3.RIGHT, -0.28), light)
	var spots := [[1, -1.0, 0.17, 0.50], [2, 1.0, 0.17, 0.50], [3, -1.0, -0.18, 0.36], [4, 1.0, -0.18, 0.36]]
	for s: Array in spots:
		var sx: float = s[1]
		var z: float = s[2]
		var hip: float = s[3]
		var piv := Vector2(hip, z)
		var knee := Vector3(0.11 * sx, hip * 0.5, z + (0.05 if z > 0.0 else -0.06))
		_limb(st, Vector3(0.09 * sx, hip, z), knee, 0.045, 0.035, fur, int(s[0]), piv, 5)
		_limb(st, knee, Vector3(0.11 * sx, 0.03, z + 0.02), 0.035, 0.03, fur, int(s[0]), piv, 5)
		_ell(st, Vector3(0.11 * sx, 0.025, z + 0.05), Vector3(0.035, 0.022, 0.06), face.darkened(0.35), int(s[0]), piv, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
	var hp := Vector2(0.56, 0.22)
	_ell(st, Vector3(0, 0.64, 0.32), Vector3(0.11, 0.11, 0.10), fur, 5, hp)
	_ell(st, Vector3(0, 0.62, 0.40), Vector3(0.075, 0.08, 0.04), face, 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 4, 7)
	_ell(st, Vector3(0, 0.58, 0.43), Vector3(0.04, 0.03, 0.03), face.darkened(0.1), 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
	for sx: float in [-1.0, 1.0]:
		_ell(st, Vector3(0.11 * sx, 0.66, 0.31), Vector3(0.02, 0.04, 0.035), face, 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
		_ell(st, Vector3(0.03 * sx, 0.645, 0.435), Vector3(0.014, 0.014, 0.012), Color(0.04, 0.03, 0.02), 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 3, 4)
	# Đuôi dài cong vồng lên.
	_chain(st, [Vector3(0, 0.40, -0.24), Vector3(0, 0.44, -0.46), Vector3(0, 0.60, -0.62), Vector3(0, 0.82, -0.62), Vector3(0, 0.92, -0.50)],
		0.028, 0.016, fur, 6, Vector2(0.40, -0.24), 5)


static func _snake(st: SurfaceTool, variant: int) -> void:
	var a := Color(0.45, 0.58, 0.22) if variant == 0 else Color(0.14, 0.13, 0.12)
	var b := Color(0.22, 0.30, 0.10) if variant == 0 else Color(0.90, 0.76, 0.24)
	var belly := Color(0.72, 0.70, 0.42)
	var head_z := 0.86
	var piv := Vector2(0.0, head_z)
	var rings := 36
	var sides := 6
	var pts: Array = []
	for i in rings + 1:
		var t := float(i) / rings
		var z := lerpf(head_z - 0.04, -0.86, t)
		var r := 0.038 * (1.0 - pow(t, 2.2) * 0.85) * (0.75 + 0.25 * smoothstep(0.0, 0.12, t))
		var band := fmod(t * 14.0, 1.0) < 0.35
		pts.append([z, r, b if band else a])
	for i in rings:
		var z0: float = pts[i][0]
		var z1: float = pts[i + 1][0]
		var r0: float = pts[i][1]
		var r1: float = pts[i + 1][1]
		for j in sides:
			var u0 := TAU * j / sides
			var u1 := TAU * (j + 1) / sides
			var q: Array = []
			for c: Array in [[z0, r0, u0, pts[i][2]], [z1, r1, u0, pts[i + 1][2]], [z1, r1, u1, pts[i + 1][2]], [z0, r0, u1, pts[i][2]]]:
				var n := Vector3(cos(float(c[2])), sin(float(c[2])), 0.0)
				var col: Color = c[3]
				if n.y < -0.3:
					col = belly
				q.append([Vector3(n.x * float(c[1]) * 1.25, float(c[1]) + n.y * float(c[1]), float(c[0])), n, col])
			for k: int in [0, 1, 2, 0, 2, 3]:
				_vert(st, q[k][0], q[k][1], q[k][2], 7, piv)
	# Đầu dẹt hình tam giác, mắt, lưỡi chẻ đỏ.
	_ell(st, Vector3(0, 0.035, head_z + 0.03), Vector3(0.055, 0.030, 0.075), a, 7, piv, Basis.IDENTITY, belly, 4, 7)
	for sx: float in [-1.0, 1.0]:
		_ell(st, Vector3(0.035 * sx, 0.05, head_z + 0.06), Vector3(0.012, 0.012, 0.012), Color(0.85, 0.6, 0.1), 7, piv, Basis.IDENTITY, Color(-1, 0, 0), 3, 4)
		_limb(st, Vector3(0, 0.03, head_z + 0.1), Vector3(0.012 * sx, 0.03, head_z + 0.15), 0.004, 0.002, Color(0.75, 0.1, 0.1), 7, piv, 3)


static func _croc(st: SurfaceTool) -> void:
	var skin := Color(0.25, 0.30, 0.17)
	var dark := Color(0.14, 0.17, 0.10)
	var belly := Color(0.66, 0.63, 0.46)
	var tooth := Color(0.92, 0.90, 0.80)
	_ell(st, Vector3(0, 0.30, 0.05), Vector3(0.40, 0.20, 0.85), skin, 0, Vector2.ZERO, Basis.IDENTITY, belly, 6, 10)
	# Gai vảy dọc lưng.
	for i in 9:
		var z := lerpf(-0.65, 0.70, i / 8.0)
		for sx: float in [-1.0, 1.0]:
			_ell(st, Vector3(0.11 * sx, 0.47 - absf(z) * 0.04, z), Vector3(0.045, 0.04, 0.07), dark, 0, Vector2.ZERO, Basis.IDENTITY, Color(-1, 0, 0), 3, 4)
	# Chân ngắn choãi ra hai bên, bàn chân bẹt.
	var spots := [[1, -1.0, 0.55], [2, 1.0, 0.55], [3, -1.0, -0.50], [4, 1.0, -0.50]]
	for s: Array in spots:
		var sx: float = s[1]
		var z: float = s[2]
		var piv := Vector2(0.28, z)
		var top := Vector3(0.30 * sx, 0.28, z)
		var elbow := Vector3(0.50 * sx, 0.20, z + 0.04)
		_limb(st, top, elbow, 0.09, 0.07, skin, int(s[0]), piv, 6)
		_limb(st, elbow, Vector3(0.52 * sx, 0.03, z + 0.08), 0.07, 0.055, skin, int(s[0]), piv, 6)
		_ell(st, Vector3(0.54 * sx, 0.025, z + 0.16), Vector3(0.08, 0.025, 0.11), dark, int(s[0]), piv, Basis.IDENTITY, Color(-1, 0, 0), 3, 6)
	# Đầu: sọ rộng, mõm dài dẹt, mắt lồi, răng lộ hai bên hàm.
	var hp := Vector2(0.30, 0.85)
	_ell(st, Vector3(0, 0.32, 1.02), Vector3(0.25, 0.15, 0.28), skin, 5, hp, Basis.IDENTITY, belly)
	_ell(st, Vector3(0, 0.25, 1.52), Vector3(0.14, 0.085, 0.45), skin, 5, hp, Basis.IDENTITY, belly, 5, 9)
	_ell(st, Vector3(0, 0.29, 1.93), Vector3(0.09, 0.05, 0.07), dark, 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 3, 5)
	for sx: float in [-1.0, 1.0]:
		_ell(st, Vector3(0.12 * sx, 0.44, 1.06), Vector3(0.06, 0.05, 0.06), skin, 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 4, 6)
		_ell(st, Vector3(0.14 * sx, 0.47, 1.09), Vector3(0.025, 0.025, 0.02), Color(0.85, 0.72, 0.2), 5, hp, Basis.IDENTITY, Color(-1, 0, 0), 3, 4)
		for k in 6:
			var tz := 1.22 + k * 0.11
			_limb(st, Vector3(0.12 * sx * (1.0 - k * 0.05), 0.22, tz), Vector3(0.125 * sx * (1.0 - k * 0.05), 0.15, tz + 0.01), 0.012, 0.003, tooth, 5, hp, 3)
	# Đuôi dài to dần về thân, có hai hàng gai.
	var tp := Vector2(0.26, -0.70)
	var n := 8
	for i in n:
		var z0 := lerpf(-0.70, -2.15, float(i) / n)
		var z1 := lerpf(-0.70, -2.15, float(i + 1) / n)
		var r0 := lerpf(0.24, 0.04, float(i) / n)
		var r1 := lerpf(0.24, 0.04, float(i + 1) / n)
		_ell(st, Vector3(0, 0.26 - i * 0.022, (z0 + z1) * 0.5), Vector3(r0 * 0.75, r0 * 0.85, (z0 - z1) * 0.85), skin, 8, tp, Basis.IDENTITY, belly, 4, 7)
		_ell(st, Vector3(0, 0.26 - i * 0.022 + r0 * 0.85, (z0 + z1) * 0.5), Vector3(0.02, 0.05 * (1.0 - i * 0.08), 0.05), dark, 8, tp, Basis.IDENTITY, Color(-1, 0, 0), 3, 4)
