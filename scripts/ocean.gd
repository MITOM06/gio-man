class_name Ocean
extends Node3D
## Mặt biển: lưới hình quạt tâm ở camera (gần thì dày, càng xa càng thưa, tới tận chân trời), chia SECTORS múi để Godot bỏ các
## múi nằm ngoài tầm nhìn. Sóng nhỏ do SeaFFT tính, trời phản chiếu lấy từ Atmos.

const SECTORS := 12
const R0 := 0.35
const R_FAR := 42000.0

var mat: ShaderMaterial
var fft: SeaFFT
var _parts: Array[MeshInstance3D] = []
var _lift := 1.0
## Đang áp mạn: gợn nhỏ tính cách khung, bỏ soi bóng, nhường máy cho cả trăm người trên boong.
var busy := false:
	set(v):
		if v != busy:
			busy = v
			_quality()
var _inland := false                    # người chơi ở sâu trong đất liền
var _lit := false             # đã có Atmos cấp trời


func _ready() -> void:
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/ocean.gdshader")
	mat.set_shader_parameter("foam_tex", load("res://assets/atmos/bot.png"))
	mat.set_shader_parameter("wx_tex", load("res://assets/atmos/troi.png"))
	Waves.apply_to(mat)
	# Vẽ mặt biển trước các vật trong suốt khác (khói pháo, nước bắn), nếu không sẽ che mất chúng.
	mat.render_priority = -100
	fft = SeaFFT.new()
	fft.bind(mat)
	mat.set_shader_parameter("fft_on", 1.0 if RenderingServer.get_rendering_device() != null else 0.0)
	_build()
	_quality()
	Settings.changed.connect(_quality)
	_plain_sky.call_deferred()


func _exit_tree() -> void:
	fft.release()
	_cut = {}
	_cut_tex = null
	_cut_key = []
	_hulls = {}


func _quality() -> void:
	mat.set_shader_parameter("ssr", 1.0 if Settings.quality >= 2 and not busy else 0.0)


## Vành thứ i cách tâm r(i): bước vành = bước cung ở gần (ô gần vuông), xa quá 900 m thì vành thưa hẳn vì sóng ở đó chỉ còn là màu.
func _build() -> void:
	var per: int = [16, 20, 26][clampi(Settings.quality, 0, 2)]
	var ang := TAU / float(SECTORS * per)
	mat.set_shader_parameter("cell0", ang * 1.25)
	var rings := PackedFloat32Array([0.0, R0])
	var r := R0
	while r < 900.0:
		r *= 1.0 + ang * 1.25
		r = maxf(r, rings[rings.size() - 1] + 0.12)
		rings.append(r)
	while r < R_FAR:
		r *= 1.35
		rings.append(r)
	for s in SECTORS:
		var v := PackedVector3Array()
		var idx := PackedInt32Array()
		for i in rings.size():
			for j in per + 1:
				var a := (s * per + j) * ang
				v.append(Vector3(cos(a) * rings[i], 0.0, sin(a) * rings[i]))
		# Vành ngoài trước, vành trong sau: mặt nước là vật trong suốt nên không che nhau bằng depth, tam giác nào vẽ sau thì đè lên.
		# Camera luôn ở tâm lưới nên thứ tự này cho đỉnh sóng gần che sóng xa.
		for i in range(rings.size() - 2, -1, -1):
			for j in per:
				var a0 := i * (per + 1) + j
				var b0 := a0 + per + 1
				if i > 0:
					idx.append_array(PackedInt32Array([a0, b0, a0 + 1]))
				idx.append_array(PackedInt32Array([a0 + 1, b0, b0 + 1]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.extra_cull_margin = 10.0
		add_child(mi)
		_parts.append(mi)


## Cảnh xem thử không có Atmos (tools/town_view...): lấy màu từ ProceduralSkyMaterial, khỏi phản chiếu trời đen.
func _plain_sky() -> void:
	var e: Environment = get_world_3d().environment if get_world_3d() != null else null
	if _lit or e == null or e.sky == null or not (e.sky.sky_material is ProceduralSkyMaterial):
		return
	var psm := e.sky.sky_material as ProceduralSkyMaterial
	var top := psm.sky_top_color.srgb_to_linear()
	var hor := psm.sky_horizon_color.srgb_to_linear()
	var im := Image.create(32, 32, false, Image.FORMAT_RGBAF)
	for y in 32:
		for x in 32:
			var p := Vector2((x + 0.5) / 16.0 - 1.0, (y + 0.5) / 16.0 - 1.0)
			var q := Vector2(p.x + p.y, p.x - p.y) * 0.5
			var up := maxf(1.0 - absf(q.x) - absf(q.y), 0.0)
			im.set_pixel(x, y, hor.lerp(top, pow(Vector3(q.x, up, q.y).normalized().y, 0.45)))
	mat.set_shader_parameter("refl_tex", ImageTexture.create_from_image(im))
	var avg := hor.lerp(top, 0.5) * 0.6
	mat.set_shader_parameter("sky_avg", Vector3(avg.r, avg.g, avg.b))
	mat.set_shader_parameter("cloud_at", Vector4(0, 0, 17, 0))
	for n: Node in get_parent().get_children():
		if n is DirectionalLight3D:
			mat.set_shader_parameter("sun_dir", (n as DirectionalLight3D).global_transform.basis.z)


## Trời và nguồn sáng (daynight.gd / menu.gd gọi mỗi khung).
func light(at: Atmos, lamp: DirectionalLight3D) -> void:
	_lit = true
	mat.set_shader_parameter("sun_dir", lamp.global_transform.basis.z)
	var by_sun := at.sun_open > 0.004
	var c := at.sun_light * at.sun_open if by_sun else lamp.light_color.srgb_to_linear() * lamp.light_energy
	mat.set_shader_parameter("sun_rgb", Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("sun_fix", clampf(at.sun_open / maxf(at.sun_energy, 0.001), 1.0, 4.0) if by_sun else 1.0)
	mat.set_shader_parameter("sky_avg", Vector3(at.sky_avg.r, at.sky_avg.g, at.sky_avg.b))
	mat.set_shader_parameter("cloud_at", Vector4(at.wind_uv.x, at.wind_uv.y, Atmos.WX_KM, at.cover if by_sun else 0.0))
	mat.set_shader_parameter("refl_tex", at.refl)
	_inland = at.over_land > 0.6


## Bỏ mặt nước trong lòng xuồng săn: (x, z, hướng, bật).
func set_boat_mask(v: Vector4, size := Vector2.ONE, second := Vector4.ZERO) -> void:
	mat.set_shader_parameter("boat_size", size)
	mat.set_shader_parameter("boat_mask", v)
	mat.set_shader_parameter("boat_mask2", second)


## Dáng thân tàu ở mực nước cho shader biển (ship_form), đo một lần từ khuôn vỏ của từng tàu.
static func form_of(s: Node3D) -> Vector4:
	if s.has_meta("water_form"):
		return s.get_meta("water_form")
	var p: Dictionary = s.prof
	var at := func(t: float) -> float:
		var z := lerpf(-s.half_len, s.half_len, t)
		return ShipBuilder.half_breadth(p, ShipLayout.hull_t(p, Vector3(0.0, 0.0, z)), 0.0) / maxf(s.half_beam, 0.1)
	var mid: float = maxf(at.call(0.5), 0.1)
	# sin(0,2 / 0,38 * 90 độ) = 0,736: số mũ để mũi tàu đi qua đúng bề ngang ở 1/5 thân.
	var bow := clampf(log(clampf(at.call(0.2) / mid, 0.05, 0.99)) / log(0.736), 0.4, 3.0)
	var f := Vector4(mid, clampf(at.call(1.0) / mid, 0.05, 1.0), bow, 0.0)
	s.set_meta("water_form", f)
	return f


const CUT_SHIPS := 4             # khớp shaders/hull_cut.gdshaderinc
const CUT_COLS := 96
const CUT_ROWS := 32
const CUT_FAR := 160.0           # xa hơn thế không nhìn được vào lòng tàu

static var _cut := {}            # tham số của hull_cut.gdshaderinc lúc này
static var _hulls := {}          # cỡ tàu -> ảnh lòng tàu (_hull_rows)
static var _cut_tex: ImageTexture
static var _cut_key: Array = []


## Cấp hình lòng các tàu gần nhất cho một vật liệu nước có #include hull_cut.gdshaderinc.
static func cut_into(m: ShaderMaterial) -> void:
	for k: String in _cut:
		m.set_shader_parameter(k, _cut[k])


## Lòng tàu theo toạ độ của tàu: mỗi hàng một độ cao (sống tàu -> lan can), mỗi cột một chỗ dọc thân từ mũi tới đuôi ở độ cao đó.
static func _hull_rows(p: Dictionary) -> Image:
	var key := [p.L, p.B, p.D, p.F, p.tum, p.fore, p.bluff, p.sw, p.sf, p.sa, p.rb, p.rs]
	if _hulls.has(key):
		return _hulls[key]
	var im := Image.create_empty(CUT_COLS, CUT_ROWS, false, Image.FORMAT_RGBAF)
	var top := _hull_top(p)
	# Đúng lưới vỏ (ShipBuilder dựng thẳng giữa các trạm, các hàng), không phải đường cong lý thuyết: mỗi trạm một cột điểm
	# (độ cao, nửa bề ngang, z).
	var posts: Array = []
	for t: float in ShipBuilder._stations(p):
		var post := PackedVector3Array()
		for y: float in ShipBuilder._rows(p, t):
			post.append(Vector3(y, ShipBuilder.half_breadth(p, t, y), ShipBuilder.z_at(p, t, y)))
		posts.append(post)
	for r in CUT_ROWS:
		var y := lerpf(-float(p.D), top, float(r) / (CUT_ROWS - 1))
		var cut := PackedVector3Array()          # mặt cắt ngang ở độ cao y: (nửa bề ngang, z, mép lan can)
		for post: PackedVector3Array in posts:
			var h := 1
			while h < post.size() - 1 and y > post[h].x:
				h += 1
			var f := (y - post[h - 1].x) / maxf(post[h].x - post[h - 1].x, 0.001)
			var at := post[h - 1].lerp(post[h], clampf(f, 0.0, 1.0))
			cut.append(Vector3(at.y if f >= 0.0 else 0.0, at.z, post[-1].x))
		var z0 := cut[0].y
		var z1 := cut[-1].y
		var i := 1
		for c in CUT_COLS:
			var z := lerpf(z0, z1, pow(float(c) / (CUT_COLS - 1), 1.5))      # cột dày hơn ở mũi, chỗ mạn cong gắt
			while i < cut.size() - 1 and cut[i].y < z:
				i += 1
			var q := cut[i - 1].lerp(cut[i], clampf((z - cut[i - 1].y) / maxf(cut[i].y - cut[i - 1].y, 0.001), 0.0, 1.0))
			im.set_pixel(c, r, Color(q.x, z0, z1, q.z))
	_hulls[key] = im
	return im


static func _hull_top(p: Dictionary) -> float:
	return maxf(ShipBuilder.deck_y(p, 0.0), ShipBuilder.deck_y(p, 1.0)) + float(p.bul)


## Khoét nước khỏi lòng các tàu nổi ở gần: sóng cao hơn sàn khoang, hơn miệng hầm cũng không thấy trong tàu.
func _cut_hulls(cam_pos: Vector3) -> void:
	var near: Array = []
	for n: Node in get_tree().get_nodes_in_group("ships"):
		var s := n as Ship
		if s == null or s.sinking or s.visual == null or not s.visual.is_visible_in_tree():
			continue
		var d := s.visual.global_position.distance_to(cam_pos) - s.half_len
		if d < CUT_FAR:
			near.append([d, s])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), CUT_SHIPS))
	# Giữ ô theo tàu, không theo thứ tự xa gần: hai tàu đổi chỗ nhau không phải dựng lại ảnh.
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[1].get_instance_id() < b[1].get_instance_id())
	var rows := PackedVector4Array()
	var dims := PackedVector4Array()
	var maps: Array = []
	for e: Array in near:
		var s2: Ship = e[1]
		var inv := s2.visual.global_transform.affine_inverse()
		for k in 3:
			rows.append(Vector4(inv.basis.x[k], inv.basis.y[k], inv.basis.z[k], inv.origin[k]))
		var top := _hull_top(s2.prof)
		dims.append(Vector4(-float(s2.prof.D), 1.0 / (top + float(s2.prof.D)), s2.half_len * 1.25, s2.half_beam * 1.3))
		maps.append(_hull_rows(s2.prof))
	if maps != _cut_key or _cut_tex == null:
		_cut_key = maps
		var all := Image.create_empty(CUT_COLS, CUT_ROWS * CUT_SHIPS, false, Image.FORMAT_RGBAF)
		for k in maps.size():
			all.blit_rect(maps[k], Rect2i(0, 0, CUT_COLS, CUT_ROWS), Vector2i(0, k * CUT_ROWS))
		all.convert(Image.FORMAT_RGBAH)
		if _cut_tex == null:
			_cut_tex = ImageTexture.create_from_image(all)
		else:
			_cut_tex.update(all)
	rows.resize(CUT_SHIPS * 3)
	dims.resize(CUT_SHIPS)
	_cut = {"cut_map": _cut_tex, "cut_row": rows, "cut_dim": dims, "cut_n": near.size()}
	cut_into(mat)
	for m: ShaderMaterial in FX.water_mats:
		cut_into(m)


## Gọi mỗi frame: đặt lưới theo camera và cập nhật vệt nước của các tàu.
func follow(cam_pos: Vector3, ships: Array) -> void:
	var c := Vector3(cam_pos.x, 0.0, cam_pos.z)
	# Camera lên cao thì gần tâm không cần lưới quá dày: giãn cả lưới ra.
	_lift = clampf(absf(cam_pos.y) / 9.0, 1.0, 12.0)
	for mi in _parts:
		mi.transform = Transform3D(Basis.from_scale(Vector3(_lift, 1.0, _lift)), c)
	# Gió càng to gợn càng dựng: lặng 0,15 .. bão 1.
	var w := clampf(Waves.wind, 0.05, 1.2)
	fft.gain = Vector4(lerpf(0.38, 1.05, w), lerpf(0.55, 1.05, w), lerpf(0.72, 1.0, w), 0.0)
	fft.step(Waves.time, _inland or busy)

	var data := PackedVector4Array()
	var dims := PackedVector4Array()
	var forms := PackedVector4Array()
	var count := 0
	for s in ships:
		if count >= 8:
			break
		if not is_instance_valid(s) or s.sinking:
			continue
		var p: Vector3 = s.visual.global_position      # theo thân hình (giông xô lệch khỏi tâm vật lý)
		# Vệt nước ở xa camera nhỏ hơn một điểm ảnh: bỏ, để shader khỏi lặp thừa cho mọi điểm ảnh.
		if count > 0 and Vector2(p.x - cam_pos.x, p.z - cam_pos.z).length() > 650.0:
			continue
		data.append(Vector4(p.x, p.z, s.rotation.y + s.visual.rotation.y, absf(s.speed)))
		dims.append(Vector4(s.half_len, s.half_beam, 0.0, 0.0))
		forms.append(form_of(s))
		count += 1
	while data.size() < 8:
		data.append(Vector4.ZERO)
		dims.append(Vector4.ZERO)
		forms.append(Vector4(1.0, 0.5, 1.0, 0.0))

	var beasts := PackedVector4Array()
	for b: Node in get_tree().get_nodes_in_group("sea_beast"):
		var bp := (b as Node3D).global_position
		if beasts.size() < 8 and bp.y > -7.0 and Vector2(bp.x - cam_pos.x, bp.z - cam_pos.z).length() < 400.0:
			beasts.append(Vector4(bp.x, bp.z, float(b.get("length")) * 0.75, 0.0))
	# Hàng trôi (SalvageKit): như cá sát mặt, phần chìm thấy mờ qua nước chứ không nổi bọt như bãi cạn. Gần trước.
	if beasts.size() < 8:
		var drift: Array = []
		for f: Node in get_tree().get_nodes_in_group("flotsam"):
			var fp := (f as Node3D).global_position
			var fd := Vector2(fp.x - cam_pos.x, fp.z - cam_pos.z).length()
			if fd < 160.0:
				drift.append([fd, Vector4(fp.x, fp.z, 3.6, 0.0)])
		drift.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for d: Array in drift.slice(0, 8 - beasts.size()):
			beasts.append(d[1])
	var beast_n := beasts.size()
	beasts.resize(8)

	mat.set_shader_parameter("beast_data", beasts)
	mat.set_shader_parameter("beast_count", beast_n)
	mat.set_shader_parameter("swim_at", PlayerCharacter.afloat)
	mat.set_shader_parameter("swim_floor", PlayerCharacter.afloat_floor)
	mat.set_shader_parameter("wave_time", Waves.time)
	mat.set_shader_parameter("center", c)
	mat.set_shader_parameter("ship_data", data)
	mat.set_shader_parameter("ship_dims", dims)
	mat.set_shader_parameter("ship_form", forms)
	mat.set_shader_parameter("ship_count", count)
	_cut_hulls(cam_pos)
	mat.set_shader_parameter("amp_scale", Waves.amp_scale)
	mat.set_shader_parameter("rain_amt", Waves.rain)
	mat.set_shader_parameter("storm_amt", Waves.storm)
	mat.set_shader_parameter("wind_amt", Waves.wind)
