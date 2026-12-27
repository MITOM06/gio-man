class_name HouseSkin
extends RefCounted
## Vỏ nhà phố dựng bằng code + ảnh quét CC0 (AJ3): tường dày thấy ở ô cửa, viền cửa, bậu, cánh chớp, đầu xà, mái ngói có
## độ dày, máng, ống khói, ban công. Thay bộ Medieval Village mà KHÔNG đổi chỗ đứng: đoạn tường 2 m, tầng 3 m, cửa, cửa sổ,
## móng, gờ mái, đỉnh mái y như cũ (va chạm, thang, ruột nhà của AM2 dựa vào đó).
##
## Ba mức: GAN (nhà lẻ đứng sát), PHO (nhà phố gộp ô, và nhà lẻ ở tầm vừa), XA (khối + ô cửa phẳng).
## Kiểu mặt tiền: VOI vôi trát kiểu Tây Ban Nha, KHUNG gỗ lộ, GACH gạch xây, VAN ốp ván sơn, DA đá xây chân + vôi trên.
## Màu tường, màu cửa lấy trong shader theo HÀNG bảng màu (nước nào) + số riêng của căn nhà, nên mọi nhà chung vật liệu.
##
## Mỗi mảnh (đoạn tường, mái, góc...) dựng một lần rồi giữ dạng "soup": [khoá, Material, đỉnh, pháp tuyến, uv, uv2, màu];
## ghép nhà chỉ còn phép nhân Transform3D * PackedVector3Array trong C++. Khoá bắt đầu bằng "hs_" = không cần tangent.

enum { VOI, KHUNG, GACH, VAN, DA }
enum { GAN, PHO, XA }

## Hàng bảng màu theo nơi: [kiểu mặt tiền hay gặp].
const ROWS := {
	0: [VOI, KHUNG, DA, VOI, VAN],            # nơi không thuộc nước nào
	1: [VOI, DA, VOI, VOI, KHUNG],            # Xích Thạch: thuộc địa Tây Ban Nha
	2: [GACH, KHUNG, VAN, VOI, GACH],         # Đông Lam: kiểu Anh
	3: [DA, VOI, DA, VOI],                    # Kim Sa, Vọng Hải: ven Địa Trung Hải
	4: [VOI, VAN, KHUNG, VOI, DA],            # Bạch Hải: Caribe Hà Lan / Pháp, tường nhạt
	5: [VOI, DA, VAN],                        # làng chài, quét vôi
}
const WALL := [
	["e3dccb", "d9c39a", "cfa98b", "e8e4d8", "c9c4b2", "d8b98a", "bfb7a4", "d3c8b0"],
	["dcb56e", "d39a78", "e6dcc3", "c98a68", "e0c48c", "ddc9a4", "c77f5e", "ead9b0"],
	["ddd8c8", "cdbf9f", "e4dfd0", "b9b3a2", "d6cbb0", "c8b58c", "e0d6bd", "bcae8e"],
	["dfc99c", "e6dcc6", "cfa574", "ddb887", "d8cdb4", "c99a70", "ebe3d0", "d3b98d"],
	["ebe7dc", "c4d0cd", "e8d9ad", "e3c3ae", "dcdfd2", "e9e2cf", "b9c9c6", "e6cfa2"],
	["e9e6dc", "e2ddd0", "d8d3c3", "ebe5d3", "dcd2b8", "e6e3da", "cfcab9", "e4d8bb"],
]
const PAINT := [
	["4c5a45", "5d4632", "6b6f66", "3f5257", "7a5b3a", "59483a", "4a4f43", "6e6250"],
	["3f5a3e", "5b3b26", "2f4f55", "6a4a2c", "45583a", "6e3a28", "39502f", "57462f"],
	["33473c", "e0dccd", "5a2f26", "3a4a5a", "d8d2c0", "4a3a2c", "2e3f36", "6a6a60"],
	["4d6a66", "6a4c30", "56704f", "7b6a4e", "3f6070", "5e4a34", "6d7a68", "71543a"],
	["4a7078", "e4e0d4", "5f7f6a", "39566a", "7d6a50", "8aa0a0", "4f6b52", "6b4a34"],
	["5f7a86", "6f624e", "8a8a7c", "4e6a5e", "7c6246", "5b6e78", "867a62", "66543e"],
]

const WIN := {                                 # nửa rộng, mép dưới, chân vòm / mép trên, vòm cao, loại trong town_window
	"Window_Wide_Flat": [0.56, 1.06, 2.42, 0.0, 0],
	"Window_Wide_Round": [0.56, 1.06, 2.20, 0.46, 1],
	"Window_Thin_Round": [0.30, 1.06, 2.20, 0.30, 2],
}
const DOOR_W := 0.66
const DOOR_H := 2.2
const EAVE := 0.7            # mái chìa ngang (như khối va chạm)

static var _part := {}       # mảnh đã dựng: khoá -> soup
static var _am2: GDScript = null
static var _am2_seen := false


# ---------- Hàng màu, kiểu mặt tiền, các đoạn tường ----------

static func row_of(d: Dictionary) -> int:
	var id := str(d.get("id", ""))
	if id in ["kim_sa", "vong_hai", "ruong_muoi", "lo_gom", "doi_che"]:
		return 3
	if str(d.get("kind", "")) == "village":
		return 5
	match str(Nations.PORT_NATION.get(id, "")):
		"xich_thach":
			return 1
		"dong_lam":
			return 2
		"bach_hai":
			return 4
	return 0


## Kiểu mặt tiền của căn nhà đứng ở `at`: theo nơi, không theo thứ tự đặt, để hai nhà cạnh nhau hiếm khi trùng.
static func style_at(row: int, at: Vector3, brick: bool) -> int:
	var h := absi(hash(Vector2i(int(floor(at.x * 0.5)), int(floor(at.z * 0.5)))))
	var set_: Array = ROWS.get(row, ROWS[0])
	var st: int = set_[h % set_.size()]
	return DA if brick and st == VOI and h % 3 == 0 else st


static func _house_shell() -> GDScript:
	if not _am2_seen:
		_am2_seen = true
		if ResourceLoader.exists("res://scripts/house_shell.gd"):
			_am2 = load("res://scripts/house_shell.gd")
	return _am2


## Có ruột nhà vào được (AM2) thì cánh cửa, cánh cửa sổ ở lối vào do HouseShell.put_cores đặt, vỏ để trống chỗ đó.
static func hollow() -> bool:
	return _house_shell() != null


## Các đoạn tường [tầng, mặt (0 trước, 1 sau, 2 +X, 3 -X), thứ tự, kiểu, có cánh chớp, lối vào]. Có HouseShell thì đọc chung
## một nguồn với ruột nhà; không thì tính y như bản cũ trong island.gd.
static func plan(W: int, D: int, floors: int, brick: bool, variant: int, city: bool) -> Array:
	var am2 := _house_shell()
	if am2 != null:
		return am2.call("plan", W, D, floors, brick, variant, city)
	if city:
		variant %= 4
	var key := ("city_" if city else "") + "%d_%d_%d_%s_%d" % [W, D, floors, brick, variant]
	if _part.has("plan" + key):
		return _part["plan" + key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out: Array = []
	for f in floors:
		var bare := brick and f == 0
		for side in 4:
			var n: int = (W if side < 2 else D) / 2
			for i in n:
				var kind := "Straight"
				var shut := false
				if f == 0 and side == 0 and i == n / 2:
					out.append([f, side, i, "Door_Flat", false, "truoc"])
					continue
				if city:
					if rng.randf() < (0.62 if side == 0 else 0.38):
						kind = "Window_Wide_Flat"
					elif not bare and rng.randf() < 0.3:
						kind = "WoodGrid"
					if kind == "Window_Wide_Flat" and side == 0:
						shut = rng.randf() < 0.5
				else:
					var r := rng.randf()
					if r < 0.40:
						kind = "Window_Wide_Flat"
					elif r < 0.58:
						kind = "Window_Wide_Round"
					elif r < 0.70:
						kind = "Window_Thin_Round"
					elif r < 0.80 and not bare:
						kind = "WoodGrid"
					if kind.begins_with("Window"):
						shut = rng.randf() < 0.6
				out.append([f, side, i, kind, shut, ""])
	_part["plan" + key] = out
	return out


static func _seg_xf(W: int, D: int, q: Array) -> Transform3D:
	var side := int(q[1])
	var n: int = (W if side < 2 else D) / 2
	var off := -n + 1.0 + 2.0 * int(q[2])
	var y := int(q[0]) * 3.0
	match side:
		0:
			return Transform3D(Basis(), Vector3(off, y, D * 0.5))
		1:
			return Transform3D(Basis(Vector3.UP, PI), Vector3(-off, y, -D * 0.5))
		2:
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(W * 0.5, y, -off))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-W * 0.5, y, off))


# ---------- Vật liệu ----------

static func _pal(rows: Array) -> PackedColorArray:
	var out := PackedColorArray()
	for r: Array in rows:
		for c: String in r:
			out.append(Color.html(c))
	return out


static func mat(k: String) -> Material:
	var key := "hs_" + k
	if Island._mats.has(key):
		return Island._mats[key]
	var m: ShaderMaterial
	match k:
		"cua_so":
			m = ShaderMaterial.new()
			m.shader = load("res://shaders/town_window.gdshader")
			m.set_shader_parameter("noise_a", Island._noise_tex(false))
			m.set_shader_parameter("pal", _pal(PAINT))
		"tuong":
			m = GeoKit.make("plaster", Color.WHITE)
			m.set_shader_parameter("use_pal", 1.0)
			m.set_shader_parameter("pal", _pal(WALL))
		"chan":             # dải chân tường sơn sẫm màu cửa
			m = GeoKit.make("plaster", Color(1.12, 1.06, 1.0))
			m.set_shader_parameter("use_pal", 1.0)
			m.set_shader_parameter("pal", _pal(PAINT))
		"vien":             # gờ, viền trát vôi trắng ngà
			m = GeoKit.make("plaster", Color(0.90, 0.87, 0.79))
			m.set_shader_parameter("age", 0.4)
		"da":
			m = GeoKit.make("stone_rubble", Color(1.0, 0.97, 0.92))
		"da_deo":
			m = GeoKit.make("stone_wall", Color(1.0, 0.97, 0.92))
		"gach":
			m = GeoKit.make("brick", Color.WHITE)
		"van":
			m = GeoKit.make("siding", Color.WHITE)
			m.set_shader_parameter("use_pal", 1.0)
			m.set_shader_parameter("pal", _pal(WALL))
		"khung":
			m = GeoKit.make("beam", Color(0.60, 0.52, 0.43))
		"go":
			m = GeoKit.make("wood_planks", Color(0.52, 0.44, 0.35))
		"son":              # gỗ sơn cửa, cánh chớp
			m = GeoKit.make("wood_paint", Color.WHITE)
			m.set_shader_parameter("use_pal", 1.0)
			m.set_shader_parameter("pal", _pal(PAINT))
		"trang":            # nẹp gỗ sơn trắng cũ
			m = GeoKit.make("wood_paint", Color(0.86, 0.84, 0.77))
		"sat":
			Island._mats[key] = GeoKit.flat("iron", Color(0.12, 0.12, 0.13), 0.5, 0.65)
			return Island._mats[key]
		"ngoi_ong":
			m = GeoKit.make("roof_tile", Color.WHITE, 1.0, 0.0, true)
		"ngoi_am":
			m = GeoKit.make("roof_pan", Color.WHITE, 1.0, 0.0, true)
		"ngoi_go":
			m = GeoKit.make("roof_shingle", Color.WHITE, 1.0, 0.0, true)
	Island._mats[key] = m
	return m


## Loại ngói theo kiểu nhà.
static func _roof_key(st: int) -> String:
	return ["ngoi_ong", "ngoi_am", "ngoi_am", "ngoi_go", "ngoi_ong"][st]


static func _wall_key(st: int, f: int, bare: bool) -> String:
	match st:
		GACH:
			return "gach"
		DA:
			return "da" if f == 0 else "tuong"
		VAN:
			return "da" if bare else "van"
		KHUNG:
			return "da" if bare else "tuong"
	return "tuong"


# ---------- Bộ gom hình của một mảnh ----------

## Một bề mặt đang gom.
class Sf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()


class Tb:
	var m := {}                  # khoá -> Sf
	var y0 := 0.0                # cao của gốc mảnh so với nền nhà (ghi vào COLOR.r)

	func a(k: String) -> Sf:
		if not m.has(k):
			m[k] = Sf.new()
		return m[k]

	func vert(e: Sf, p: Vector3, n: Vector3, uv: Vector2, mode: float, g: float, b: float) -> void:
		e.v.append(p)
		e.n.append(n)
		e.uv.append(uv)
		e.uv2.append(Vector2(mode, 0.0))
		e.col.append(Color(clampf((y0 + p.y) / 12.0, 0.0, 0.98), g, b, 1.0))

	## Tứ giác p0..p3 đi vòng, pháp tuyến n. uv theo mét x 0,5 (v lên trên). g, b: COLOR (bốn góc hoặc một số).
	func quad(k: String, p: Array, n: Variant, uv: Array, mode := 1.0, g: Variant = 0.0, b: Variant = 0.0) -> void:
		var e: Sf = a(k)
		var fn: Vector3 = n if n is Vector3 else (n[0] as Vector3)
		var flip := ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).dot(fn) > 0.0
		if flip == false and ((p[1] as Vector3) - (p[0] as Vector3)).cross((p[2] as Vector3) - (p[0] as Vector3)).length_squared() < 1e-12:
			flip = ((p[2] as Vector3) - (p[0] as Vector3)).cross((p[3] as Vector3) - (p[0] as Vector3)).dot(fn) > 0.0
		for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
			vert(e, p[i], n if n is Vector3 else n[i], uv[i], mode, g if g is float else g[i], b if b is float else b[i])

	## Tấm tường đứng ở mặt phẳng z, từ (x0, y0) tới (x1, y1); gb, gt = vệt nước ở mép dưới, mép trên ([trái, phải] hoặc số).
	func wall(k: String, x0: float, x1: float, yb: float, yt: float, z := 0.0, gb: Variant = 0.0, gt: Variant = 0.0) -> void:
		if x1 - x0 < 0.002 or yt - yb < 0.002:
			return
		var gl: Array = [gb, gb] if gb is float else gb
		var gh: Array = [gt, gt] if gt is float else gt
		quad(k, [Vector3(x0, yb, z), Vector3(x1, yb, z), Vector3(x1, yt, z), Vector3(x0, yt, z)], Vector3.BACK,
			[Vector2(x0, yb) * 0.5, Vector2(x1, yb) * 0.5, Vector2(x1, yt) * 0.5, Vector2(x0, yt) * 0.5], 1.0, [gl[0], gl[1], gh[1], gh[0]])

	## Thanh / tấm nổi trên tường: mặt trước vát cạnh bev, bốn cạnh bên, không có mặt sau. Biến đổi xf (mặc định đứng yên).
	func slab(k: String, x0: float, x1: float, yb: float, yt: float, zb: float, zf: float, bev := 0.012, xf := Transform3D.IDENTITY, back := false) -> void:
		var mode := 2.0 if yt - yb > x1 - x0 else 1.0
		var F := [Vector3(x0 + bev, yb + bev, zf), Vector3(x1 - bev, yb + bev, zf), Vector3(x1 - bev, yt - bev, zf), Vector3(x0 + bev, yt - bev, zf)]
		var E := [Vector3(x0, yb, zf - bev), Vector3(x1, yb, zf - bev), Vector3(x1, yt, zf - bev), Vector3(x0, yt, zf - bev)]
		var B := [Vector3(x0, yb, zb), Vector3(x1, yb, zb), Vector3(x1, yt, zb), Vector3(x0, yt, zb)]
		var N := [Vector3.DOWN, Vector3.RIGHT, Vector3.UP, Vector3.LEFT]
		var q := func(p: Array, n: Vector3, u: Array, g: float) -> void:
			quad(k, p.map(func(s: Vector3) -> Vector3: return xf * s), xf.basis * n, u, mode, g)
		var uv := func(p: Vector3) -> Vector2: return Vector2(p.x, p.y) * 0.5
		q.call(F, Vector3.BACK, F.map(uv), 0.0)
		if back:
			var R := B.duplicate()
			q.call(R, Vector3.FORWARD, R.map(uv), 0.0)
		for i in 4:
			var j := (i + 1) % 4
			if bev > 0.0:
				q.call([E[i], E[j], F[j], F[i]], ((N[i] as Vector3) + Vector3.BACK).normalized(), [uv.call(E[i]), uv.call(E[j]), uv.call(F[j]), uv.call(F[i])], 0.0)
			var u0: Vector2
			var u1: Vector2
			var dz := (zf - bev - zb) * 0.5
			var d: Vector2 = Vector2(0.0, dz) if i % 2 == 0 else Vector2(dz, 0.0)
			u0 = uv.call(E[i])
			u1 = uv.call(E[j])
			q.call([B[i], B[j], E[j], E[i]], N[i], [u0 - d, u1 - d, u1, u0], 0.0)

	## Hộp GeoKit (tâm, cỡ).
	func box(k: String, size: Vector3, xf: Transform3D, bevel := 0.02) -> void:
		var s := GeoKit.box_arrays(size, bevel)
		_join(k, s[0], s[1], s[2], s[3], xf)

	func tube(k: String, p: Vector3, q: Vector3, r0: float, r1: float, seg := 8, caps := true) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		GeoKit.tube(st, p, q, r0, r1, seg, caps)
		var s := st.commit_to_arrays()
		var v: PackedVector3Array = s[Mesh.ARRAY_VERTEX]
		_join(k, v, s[Mesh.ARRAY_NORMAL], s[Mesh.ARRAY_TEX_UV], GeoKit._flags(v.size(), 2), Transform3D.IDENTITY)

	func _join(k: String, v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, f: PackedVector2Array, xf: Transform3D) -> void:
		var e: Sf = a(k)
		var w := xf * v
		e.v.append_array(w)
		e.n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * n)
		e.uv.append_array(uv)
		e.uv2.append_array(f)
		var c := PackedColorArray()
		c.resize(w.size())
		for i in w.size():
			c[i] = Color(clampf((y0 + w[i].y) / 12.0, 0.0, 0.98), 0.0, 0.0, 1.0)
		e.col.append_array(c)

	func soup() -> Array:
		var out: Array = []
		for k: String in m:
			var e: Sf = m[k]
			out.append(["hs_" + k, HouseSkin.mat(k), e.v, e.n, e.uv, e.uv2, e.col])
		return out


# ---------- Đoạn tường ----------

## Một đoạn tường 2 x 3 m (gốc giữa chân tường, mặt ngoài z = 0, quay ra +Z).
static func _seg(kind: String, st: int, f: int, last: bool, bare: bool, shut: bool, open: bool, alt: int, balcony: bool, lod: int) -> Array:
	var key := "seg_%s_%d_%d_%s_%s_%s_%s_%d_%s_%d" % [kind, st, f, last, bare, shut, open, alt if kind == "Straight" or kind == "WoodGrid" else 0, balcony, lod]
	if _part.has(key):
		return _part[key]
	var t := Tb.new()
	t.y0 = f * 3.0
	var near := lod == GAN
	var bev := 0.012 if near else 0.0
	var wk := _wall_key(st, f, bare)
	var eave := 0.55 if last else 0.12           # hiên che: vệt nước ở mép trên tường
	var foot := 0.85 if f == 0 and wk == "tuong" and st == VOI else 0.0      # dải chân tường sơn màu
	var lower := func(x0: float, x1: float, yt: float, gt: Variant) -> void:
		if foot > 0.0 and yt > foot:
			t.wall("chan", x0, x1, 0.0, foot)
			t.wall(wk, x0, x1, foot, yt, 0.0, 0.0, gt)
		else:
			t.wall("chan" if foot > 0.0 else wk, x0, x1, 0.0, yt, 0.0, 0.0, gt)
	if WIN.has(kind):
		var w: Array = WIN[kind]
		var hw: float = w[0]
		var lo: float = w[1]
		var spring: float = w[2]
		var rise: float = w[3]
		# Dưới bậu cửa: nước mưa chảy vệt, nhạt dần sang hai bên.
		lower.call(-1.0, -hw - 0.18, lo, 0.0)
		lower.call(-hw - 0.18, -hw + 0.05, lo, [0.0, 0.8])
		lower.call(-hw + 0.05, hw - 0.05, lo, 0.8)
		lower.call(hw - 0.05, hw + 0.18, lo, [0.8, 0.0])
		lower.call(hw + 0.18, 1.0, lo, 0.0)
		t.wall(wk, -1.0, -hw, lo, 3.0, 0.0, 0.0, eave)
		t.wall(wk, hw, 1.0, lo, 3.0, 0.0, 0.0, eave)
		var arc := _arc(hw, spring, rise, 8 if near else 6)
		for i in arc.size() - 1:
			var p: Vector2 = arc[i]
			var q: Vector2 = arc[i + 1]
			t.quad(wk, [Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, 3.0, 0), Vector3(p.x, 3.0, 0)], Vector3.BACK,
				[p * 0.5, q * 0.5, Vector2(q.x, 3.0) * 0.5, Vector2(p.x, 3.0) * 0.5], 1.0, [0.0, 0.0, eave, eave])
		_reveal(t, wk, hw, lo, arc, 0.17)
		if not open:
			t.quad("cua_so", [Vector3(-hw, lo, -0.13), Vector3(hw, lo, -0.13), Vector3(hw, spring + rise, -0.13), Vector3(-hw, spring + rise, -0.13)], Vector3.BACK,
				[Vector2(-hw, 0), Vector2(hw, 0), Vector2(hw, spring + rise - lo), Vector2(-hw, spring + rise - lo)], float(w[4]))
		else:
			# Chỗ AM2 đặt cánh mở được: chỉ có khung bao trong hốc.
			for sx: float in [-1.0, 1.0]:
				t.slab("khung", minf(sx * 0.53, sx * 0.56), maxf(sx * 0.53, sx * 0.56), lo, spring, -0.16, -0.05, 0.0)
		_window_trim(t, st, bare, hw, lo, arc, rise, near, bev)
		if shut:
			for sx: float in [-1.0, 1.0]:
				_shutter(t, sx, minf(hw, 0.40), lo - 0.02, (spring if rise == 0.0 else spring + rise * 0.55), hw, near)
		if balcony:
			_balcony(t, near)
	elif kind == "Door_Flat":
		t.wall(wk, -1.0, -DOOR_W, 0.0, 3.0, 0.0, 0.0, eave)
		t.wall(wk, DOOR_W, 1.0, 0.0, 3.0, 0.0, 0.0, eave)
		t.wall(wk, -DOOR_W, DOOR_W, DOOR_H, 3.0, 0.0, 0.0, eave)
		_reveal(t, wk, DOOR_W, 0.0, [Vector2(-DOOR_W, DOOR_H), Vector2(DOOR_W, DOOR_H)], 0.18)
		_door(t, st, open, near, bev)
	else:
		lower.call(-1.0, 1.0, 1.5, 0.0)
		t.wall(wk, -1.0, 1.0, 1.5, 3.0, 0.0, 0.0, eave)
	_facade(t, kind, st, f, last, bare, alt, near, bev)
	_part[key] = t.soup()
	return _part[key]


## Mép trên của ô cửa: thẳng (2 điểm) hoặc vòm, từ trái sang phải.
static func _arc(hw: float, spring: float, rise: float, n: int) -> Array:
	if rise <= 0.0:
		return [Vector2(-hw, spring), Vector2(hw, spring)]
	var out: Array = []
	for i in n + 1:
		var a := PI - PI * i / n
		out.append(Vector2(cos(a) * hw, spring + sin(a) * rise))
	return out


## Má trong của ô cửa: bề dày tường nhìn thấy.
static func _reveal(t: Tb, k: String, hw: float, lo: float, arc: Array, deep: float) -> void:
	var top: float = (arc[0] as Vector2).y
	for sx: float in [-1.0, 1.0]:
		t.quad(k, [Vector3(sx * hw, lo, 0), Vector3(sx * hw, lo, -deep), Vector3(sx * hw, top, -deep), Vector3(sx * hw, top, 0)], Vector3(-sx, 0, 0),
			[Vector2(hw, lo) * 0.5, Vector2(hw + deep, lo) * 0.5, Vector2(hw + deep, top) * 0.5, Vector2(hw, top) * 0.5], 1.0, 0.0, [0.1, 0.8, 0.8, 0.1])
	t.quad(k, [Vector3(-hw, lo, 0), Vector3(hw, lo, 0), Vector3(hw, lo, -deep), Vector3(-hw, lo, -deep)], Vector3.UP,
		[Vector2(-hw, lo) * 0.5, Vector2(hw, lo) * 0.5, Vector2(hw, lo + deep) * 0.5, Vector2(-hw, lo + deep) * 0.5], 1.0, 0.0, [0.1, 0.1, 0.7, 0.7])
	for i in arc.size() - 1:
		var p: Vector2 = arc[i]
		var q: Vector2 = arc[i + 1]
		var mid := (p + q) * 0.5
		var n := Vector3(-mid.x, -absf(mid.y - top) - 0.3, 0.0).normalized() if arc.size() > 2 else Vector3.DOWN
		t.quad(k, [Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, q.y, -deep), Vector3(p.x, p.y, -deep)], n,
			[p * 0.5, q * 0.5, (q + Vector2(0, deep)) * 0.5, (p + Vector2(0, deep)) * 0.5], 1.0, 0.0, [0.3, 0.3, 0.9, 0.9])


static func _window_trim(t: Tb, st: int, bare: bool, hw: float, lo: float, arc: Array, rise: float, near: bool, bev: float) -> void:
	var top: float = (arc[0] as Vector2).y
	var k: String = ["vien", "khung", "trang", "trang", "da_deo"][st]
	var wd: float = [0.13, 0.11, 0.09, 0.10, 0.17][st]
	var pr: float = [0.035, 0.045, 0.03, 0.03, 0.03][st]
	if st == KHUNG and bare:
		k = "da_deo"
	for sx: float in [-1.0, 1.0]:
		t.slab(k, minf(sx * hw, sx * (hw + wd)), maxf(sx * hw, sx * (hw + wd)), lo, top, 0.0, pr, bev)
	if rise == 0.0:
		var up: float = [0.13, 0.13, 0.20, 0.13, 0.22][st]
		t.slab("da_deo" if st == GACH else k, -hw - wd - 0.03, hw + wd + 0.03, top, top + up, 0.0, pr + 0.01, bev)
		if st == VAN and near:
			t.slab(k, -hw - wd - 0.07, hw + wd + 0.07, top + up, top + up + 0.045, 0.0, pr + 0.06, bev)
	else:
		# Vành vòm ghép từ các viên.
		for i in arc.size() - 1:
			var p: Vector2 = arc[i]
			var q: Vector2 = arc[i + 1]
			var c := Vector2(0.0, top)
			var po := p + (p - c).normalized() * wd
			var qo := q + (q - c).normalized() * wd
			var F := [Vector3(p.x, p.y, pr), Vector3(q.x, q.y, pr), Vector3(qo.x, qo.y, pr), Vector3(po.x, po.y, pr)]
			t.quad(k, F, Vector3.BACK, F.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.y) * 0.5))
			t.quad(k, [F[3], F[2], F[2] - Vector3(0, 0, pr), F[3] - Vector3(0, 0, pr)], Vector3(po.x + qo.x, po.y + qo.y - 2.0 * top, 0).normalized(),
				[po * 0.5, qo * 0.5, qo * 0.5 + Vector2(0, pr), po * 0.5 + Vector2(0, pr)])
	# Bậu cửa nhô ra.
	t.slab("khung" if st == KHUNG and not bare else ("trang" if st == VAN else "da_deo"), -hw - wd - 0.05, hw + wd + 0.05, lo - 0.075, lo, 0.0, 0.10, bev)


## Cánh chớp gỗ sơn mở áp vào tường, bản lề ở mép ô cửa; hẹp vừa trong đoạn tường của mình.
static func _shutter(t: Tb, sx: float, wd: float, yb: float, yt: float, hw: float, near: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, -sx * (0.10 if yb > 0.0 else 0.0)), Vector3(sx * (hw + 0.02), 0.0, 0.055))
	var a := 0.0 if sx > 0.0 else -wd
	var b := wd if sx > 0.0 else 0.0
	t.slab("son", a, b, yb, yt, 0.0, 0.035, 0.006 if near else 0.0, xf, true)
	if near:
		for y: float in [yb + 0.16, (yb + yt) * 0.5, yt - 0.16]:
			t.slab("son", a + 0.02, b - 0.02, y - 0.045, y + 0.045, 0.035, 0.055, 0.006, xf)
		for y2: float in [yb + 0.16, yt - 0.16]:
			t.slab("sat", minf(0.0, sx * wd * 0.7), maxf(0.0, sx * wd * 0.7), y2 - 0.016, y2 + 0.016, 0.055, 0.061, 0.0, xf)
	else:
		for y: float in [yb + 0.16, yt - 0.16]:
					t.slab("son", a + 0.02, b - 0.02, y - 0.045, y + 0.045, 0.035, 0.055, 0.0, xf)


## Ban công gỗ nông trên cửa chính (chìa 0,55 m).
static func _balcony(t: Tb, near: bool) -> void:
	t.slab("go", -0.98, 0.98, 0.0, 0.09, 0.0, 0.58, 0.01)
	for sx: float in [-0.8, 0.8]:
		t.box("khung", Vector3(0.10, 0.10, 0.72), Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(sx, -0.22, 0.24)), 0.012)
	t.slab("son", -0.98, 0.98, 0.94, 1.0, 0.50, 0.58, 0.01, Transform3D.IDENTITY, true)
	for sx2: float in [-1.0, 1.0]:
		t.box("son", Vector3(0.05, 0.05, 0.50), Transform3D(Basis(), Vector3(sx2 * 0.95, 0.97, 0.27)), 0.0)
		t.box("son", Vector3(0.07, 0.95, 0.07), Transform3D(Basis(), Vector3(sx2 * 0.94, 0.52, 0.54)), 0.01 if near else 0.0)
	var n := 13 if near else 9
	for i in n:
		var x := lerpf(-0.84, 0.84, i / float(n - 1))
		t.box("son", Vector3(0.032, 0.86, 0.032), Transform3D(Basis(), Vector3(x, 0.52, 0.54)), 0.0)
	for i2 in 3:
		for sx3: float in [-1.0, 1.0]:
			t.box("son", Vector3(0.032, 0.86, 0.032), Transform3D(Basis(), Vector3(sx3 * 0.95, 0.52, 0.12 + i2 * 0.14)), 0.0)


static func _door(t: Tb, st: int, open: bool, near: bool, bev: float) -> void:
	# Khuôn cửa gỗ trong hốc, ngưỡng đá.
	var fk := "trang" if st in [GACH, VAN] else "khung"
	for sx: float in [-1.0, 1.0]:
		t.slab(fk, minf(sx * 0.565, sx * DOOR_W), maxf(sx * 0.565, sx * DOOR_W), 0.0, DOOR_H, -0.17, -0.035, bev)
	t.slab(fk, -DOOR_W, DOOR_W, 2.14, DOOR_H, -0.17, -0.035, bev)
	t.slab("da_deo", -DOOR_W, DOOR_W, 0.0, 0.035, -0.17, 0.05, 0.0)
	# Viền ngoài.
	match st:
		VOI, DA, GACH:
			var k := "vien" if st == VOI else "da_deo"
			for sx2: float in [-1.0, 1.0]:
				t.slab(k, minf(sx2 * DOOR_W, sx2 * 0.86), maxf(sx2 * DOOR_W, sx2 * 0.86), 0.0, DOOR_H, 0.0, 0.05, bev)
				t.slab(k, minf(sx2 * (DOOR_W - 0.02), sx2 * 0.89), maxf(sx2 * (DOOR_W - 0.02), sx2 * 0.89), 0.0, 0.30, 0.0, 0.075, bev)
			t.slab(k, -0.90, 0.90, DOOR_H, DOOR_H + 0.24, 0.0, 0.06, bev)
			t.slab(k, -0.97, 0.97, DOOR_H + 0.24, DOOR_H + 0.32, 0.0, 0.14, bev)
		_:
			for sx3: float in [-1.0, 1.0]:
				t.slab(fk, minf(sx3 * DOOR_W, sx3 * 0.79), maxf(sx3 * DOOR_W, sx3 * 0.79), 0.0, DOOR_H, 0.0, 0.05, bev)
			t.slab(fk, -0.82, 0.82, DOOR_H, DOOR_H + 0.15, 0.0, 0.06, bev)
	if open:
		return
	# Cánh ván ghép, ba nẹp ngang, bản lề sắt, tay nắm.
	t.slab("son", -0.565, 0.565, 0.035, 2.14, -0.15, -0.10, 0.0)
	for y: float in ([0.32, 1.08, 1.86] if near else [0.32, 1.86]):
		t.slab("son", -0.54, 0.54, y - 0.07, y + 0.07, -0.10, -0.075, bev * 0.6)
	if near:
		for y2: float in [0.32, 1.86]:
			t.slab("sat", -0.55, 0.20, y2 - 0.022, y2 + 0.022, -0.075, -0.066, 0.0)
		t.tube("sat", Vector3(0.44, 1.02, -0.075), Vector3(0.44, 1.02, -0.03), 0.028, 0.028, 8)
		t.slab("sat", 0.40, 0.48, 0.90, 1.12, -0.10, -0.07, 0.0)


## Chi tiết riêng từng kiểu mặt tiền trên một đoạn tường.
static func _facade(t: Tb, kind: String, st: int, f: int, last: bool, bare: bool, alt: int, near: bool, bev: float) -> void:
	match st:
		KHUNG:
			if bare:
				t.slab("khung", -1.0, 1.0, 2.80, 3.0, 0.0, 0.07, bev)
				return
			t.slab("khung", -1.09, -0.91, 0.0, 3.0, 0.0, 0.05, bev)
			t.slab("khung", -1.0, 1.0, 2.82, 3.0, 0.0, 0.055, bev)
			if kind == "Door_Flat":
				return
			t.slab("khung", -1.0, 1.0, 0.0, 0.17, 0.0, 0.055, bev)
			if WIN.has(kind):
				for sx: float in [-1.0, 1.0]:
					if alt % 2 == 0:
						_brace(t, Vector2(sx * 0.92, 0.17), Vector2(sx * 0.35, 0.92), bev)
			elif kind == "WoodGrid":
				t.slab("khung", -0.92, 0.92, 1.42, 1.56, 0.0, 0.045, bev)
				t.slab("khung", -0.07, 0.07, 0.17, 2.82, 0.0, 0.042, bev)
				_brace(t, Vector2(-0.92, 0.17), Vector2(-0.07, 1.42), bev)
				_brace(t, Vector2(0.92, 0.17), Vector2(0.07, 1.42), bev)
			else:
				_brace(t, Vector2(-0.92, 0.17) if alt % 2 == 0 else Vector2(0.92, 0.17), Vector2(0.92, 2.82) if alt % 2 == 0 else Vector2(-0.92, 2.82), bev)
				if near:
					t.slab("khung", -0.92, 0.92, 1.42, 1.54, 0.0, 0.035, bev)
		GACH:
			if not last:
				t.slab("da_deo", -1.0, 1.0, 2.84, 3.0, 0.0, 0.05, bev)
		VAN:
			t.slab("trang", -1.0, 1.0, 2.86, 3.0, 0.0, 0.035, bev)
			if f == 0 and not bare and kind != "Door_Flat":
				t.slab("trang", -1.0, 1.0, 0.0, 0.18, 0.0, 0.035, bev)
		VOI:
			if not last:
				t.slab("vien", -1.0, 1.0, 2.84, 2.96, 0.0, 0.045, bev)
			if kind != "Door_Flat" and f == 0:
				t.slab("vien", -1.0, 1.0, 0.85, 0.90, 0.0, 0.02, 0.0)
		DA:
			if f == 0:
				t.slab("da_deo", -1.0, 1.0, 2.80, 3.0, 0.0, 0.06, bev)


## Thanh chéo trên khung gỗ.
static func _brace(t: Tb, a: Vector2, b: Vector2, bev: float) -> void:
	var d := b - a
	var L := d.length()
	var ang := atan2(d.y, d.x)
	t.slab("khung", 0.0, L, -0.07, 0.07, 0.0, 0.036, bev, Transform3D(Basis(Vector3.BACK, ang), Vector3(a.x, a.y, 0.0)))


# ---------- Mái ----------

static func _rise(W: int) -> float:
	return 0.57 * W + 1.45


## Mái dốc hai bên, đỉnh chạy theo Z; y = 0 ở đầu tường tầng trên cùng. Mặt ngói nằm đúng mặt khối va chạm mái.
static func _roof(W: int, D: int, rk: String, lod: int) -> Array:
	var key := "roof_%d_%d_%s_%d" % [W, D, rk, lod]
	if _part.has(key):
		return _part[key]
	var t := Tb.new()
	t.y0 = 6.0
	var hw := W * 0.5 + EAVE
	var hd := D * 0.5 + 0.45
	var ye := -0.45
	var yr := _rise(W)
	var L := Vector2(hw, yr - ye).length()
	var th := 0.11
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var nu := 8 if lod == GAN else (4 if lod == PHO else 1)
	var nv := 5 if lod == GAN else (3 if lod == PHO else 1)
	var sag := 0.0 if lod == XA else 0.05          # nhà cũ: nóc võng nhẹ ở giữa, mặt ngói không phẳng như kẻ
	for sx: float in [-1.0, 1.0]:
		var n := Vector3(sx * (yr - ye), hw, 0.0).normalized()
		var up := Vector3(-sx * hw, yr - ye, 0.0) / L
		var pt: Array = []
		for i in nu + 1:
			var col: Array = []
			for j in nv + 1:
				var z := lerpf(-hd, hd, i / float(nu))
				var s := L * j / nv
				var wob := 0.0
				if lod != XA and j > 0 and j < nv and i > 0 and i < nu:
					wob = rng.randf_range(-0.022, 0.012)
				if j == nv:
					wob = -sag * sin(PI * i / nu)
				col.append(Vector3(sx * hw, ye, z) + up * s + n * wob)
			pt.append(col)
		var nrm := func(i: int, j: int) -> Vector3:
			var du: Vector3 = pt[mini(i + 1, nu)][j] - pt[maxi(i - 1, 0)][j]
			var dv: Vector3 = pt[i][mini(j + 1, nv)] - pt[i][maxi(j - 1, 0)]
			var c := dv.cross(du).normalized()
			return c if c.dot(n) > 0.0 else -c
		for i in nu:
			for j in nv:
				var ids := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
				t.quad(rk, ids.map(func(q: Array) -> Vector3: return pt[q[0]][q[1]]), ids.map(func(q: Array) -> Vector3: return nrm.call(q[0], q[1])),
					ids.map(func(q: Array) -> Vector2: return Vector2(-sx * lerpf(-hd, hd, q[0] / float(nu)), L * q[1] / nv) * 0.5))
		if lod == XA:
			continue
		# Mặt dưới bằng ván, mép hiên, hai mép hồi.
		var dn := -n * th
		var e0 := Vector3(sx * hw, ye, -hd)
		var e1 := Vector3(sx * hw, ye, hd)
		var r0 := Vector3(0.0, yr, -hd)
		var r1 := Vector3(0.0, yr, hd)
		t.quad("go", [e0 + dn, e1 + dn, r1 + dn, r0 + dn], -n, [Vector2(-hd, 0) * 0.5, Vector2(hd, 0) * 0.5, Vector2(hd, L) * 0.5, Vector2(-hd, L) * 0.5], 1.0, 0.0, 0.55)
		t.quad("khung", [e0, e1, e1 + dn, e0 + dn], up * -1.0, [Vector2(-hd, 0) * 0.5, Vector2(hd, 0) * 0.5, Vector2(hd, th) * 0.5, Vector2(-hd, th) * 0.5])
		for sz: float in [-1.0, 1.0]:
			# Ván riềm hồi: một thanh chạy theo dốc.
			var a := Vector3(sx * hw, ye, sz * (hd - 0.02)) + dn * 0.9
			var b := Vector3(0.0, yr, sz * (hd - 0.02)) + dn * 0.9
			t.box("khung", Vector3(0.05, 0.20, a.distance_to(b)), GeoKit.beam_xf(a, b, n), 0.01 if lod == GAN else 0.0)
		_roof_edge(t, rk, sx, n, up, hw, hd, ye, yr, L, lod, rng)
		# Đầu xà dưới hiên.
		if lod == GAN:
			var z2 := -hd + 0.55
			while z2 < hd - 0.3:
				var c := Vector3(sx * hw, ye, z2) + dn * 1.6 + up * 0.42 - n * 0.02
				t.box("khung", Vector3(0.09, 0.13, 0.84), GeoKit.beam_xf(c - up * 0.42, c + up * 0.42, n), 0.01)
				z2 += 0.62
	# Nóc: ngói úp.
	if lod == XA:
		_part[key] = t.soup()
		return _part[key]
	var step := 0.38
	if rk == "ngoi_go":
		for sx4: float in [-1.0, 1.0]:
			var nn := Vector3(sx4 * (yr - ye), hw, 0.0).normalized()
			var uu := Vector3(-sx4 * hw, yr - ye, 0.0) / L
			var mid := Vector3(0, yr, 0) - uu * 0.09 + nn * 0.02
			t.box("khung", Vector3(0.20, 0.03, hd * 2.0), Transform3D(Basis(uu * -1.0, nn, (uu * -1.0).cross(nn)), mid), 0.0)
	else:
		var m := int(hd * 2.0 / step) if lod == GAN else 1
		for i3 in m:
			var za := -hd + hd * 2.0 * i3 / m
			var zb := -hd + hd * 2.0 * (i3 + 1) / m + (0.05 if lod == GAN else 0.0)
			var s0 := -sag * sin(PI * i3 / m) if m > 1 else 0.0
			var s1 := -sag * sin(PI * (i3 + 1) / m) if m > 1 else 0.0
			_half_pipe(t, rk, Vector3(0, yr - 0.045 + s0 + rng.randf_range(-0.008, 0.008), za), Vector3(0, yr - 0.03 + s1, zb), 0.135, 0.115, Vector3.UP, 6 if lod == GAN else 4, lod == GAN)
	_part[key] = t.soup()
	return _part[key]


## Mép hiên: hàng ngói ống ló đầu (ngói ống), nửa ống máng xối (ngói âm, ván gỗ); mép hồi: hàng ngói úp dọc dốc.
static func _roof_edge(t: Tb, rk: String, sx: float, n: Vector3, up: Vector3, hw: float, hd: float, ye: float, yr: float, L: float, lod: int, rng: RandomNumberGenerator) -> void:
	if rk == "ngoi_ong":
		var step := 0.205 if lod == GAN else 0.27
		var m := int(hd * 2.0 / step)
		for i in m + 1:
			var z := -hd + hd * 2.0 * i / m
			var a := Vector3(sx * hw, ye, z + rng.randf_range(-0.012, 0.012)) - up * rng.randf_range(0.05, 0.10) + n * -0.025
			_half_pipe(t, rk, a, a + up * 0.42 + n * -0.012, 0.088, 0.070, n, 5 if lod == GAN else 3, lod == GAN)
	else:
		var g0 := Vector3(sx * (hw + 0.045), ye - 0.055, -hd + 0.05)
		var g1 := Vector3(sx * (hw + 0.045), ye - 0.085, hd - 0.05)
		_half_pipe(t, "sat", g0, g1, 0.075, 0.075, Vector3.DOWN, 6 if lod == GAN else 4, false)
		if lod == GAN:
			t.tube("sat", g1 + Vector3(0, -0.06, -0.06), Vector3(sx * (hw - EAVE + 0.07), ye - 0.75, hd - 0.52), 0.035, 0.035, 6, false)
	if rk != "ngoi_go":
		var seg := 5 if lod == GAN else 3
		for sz: float in [-1.0, 1.0]:
			_half_pipe(t, rk, Vector3(sx * hw, ye, sz * (hd - 0.03)) - up * 0.04 - n * 0.02, Vector3(0, yr, sz * (hd - 0.03)) - n * 0.02, 0.10, 0.10, n, seg, lod == GAN)


## Nửa ống úp từ a tới b, lưng quay về phía n; cap = bịt đầu a.
static func _half_pipe(t: Tb, k: String, a: Vector3, b: Vector3, r0: float, r1: float, n: Vector3, seg: int, cap: bool) -> void:
	var d := (b - a).normalized()
	var s := d.cross(n).normalized()
	var u := s.cross(d)
	var len := a.distance_to(b)
	for i in seg:
		var q0 := PI * i / seg
		var q1 := PI * (i + 1) / seg
		var d0 := s * cos(q0) + u * sin(q0)
		var d1 := s * cos(q1) + u * sin(q1)
		t.quad(k, [a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1], [d0, d1, d1, d0],
			[Vector2(q0 * r0, 0) * 0.5, Vector2(q1 * r0, 0) * 0.5, Vector2(q1 * r0, len) * 0.5, Vector2(q0 * r0, len) * 0.5])
		if cap:
			t.quad(k, [a, a + d0 * r0, a + d1 * r0, a], -d, [Vector2.ZERO, Vector2(q0 * r0, 0) * 0.5, Vector2(q1 * r0, 0) * 0.5, Vector2.ZERO], 1.0, 0.0, 0.8)


# ---------- Phần còn lại của căn nhà: móng, góc, đầu hồi, tường áp mái, ống khói, bậc thềm ----------

static func _body(W: int, D: int, floors: int, st: int, bare: bool, chimney: bool, steps: bool, lod: int) -> Array:
	var key := "body_%d_%d_%d_%d_%s_%s_%s_%d" % [W, D, floors, st, bare, chimney, steps, lod]
	if _part.has(key):
		return _part[key]
	var t := Tb.new()
	var near := lod == GAN
	var bev := 0.02 if near else 0.0
	var top := floors * 3.0
	var hx := W * 0.5
	var hz := D * 0.5
	# Móng đá, gờ móng.
	t.box("da", Vector3(W + 0.7, 2.4, D + 0.7), Transform3D(Basis(), Vector3(0, -1.15, 0)), 0.12 if near else 0.0)
	t.box("da_deo", Vector3(W + 0.86, 0.14, D + 0.86), Transform3D(Basis(), Vector3.ZERO), 0.04 if near else 0.0)
	# Góc nhà.
	for f in floors:
		var y := f * 3.0
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				var c := Vector3(cx * hx, y, cz * hz)
				if st == KHUNG and not (bare and f == 0):
					t.box("khung", Vector3(0.24, 3.0, 0.24), Transform3D(Basis(), c + Vector3(-cx * 0.05, 1.5, -cz * 0.05)), bev)
				elif st == VAN and not (bare and f == 0):
					t.box("trang", Vector3(0.20, 3.0, 0.20), Transform3D(Basis(), c + Vector3(-cx * 0.055, 1.5, -cz * 0.055)), bev)
				elif st in [GACH, DA] or (st == KHUNG and bare) or (st == VAN and bare):
					var n := 8 if near else 5
					for i in n:
						var long := i % 2 == 0
						var hh := 3.0 / n
						t.box("da_deo", Vector3(0.52 if long else 0.30, hh - (0.02 if near else 0.0), 0.30 if long else 0.52),
							Transform3D(Basis(), c + Vector3(-cx * ((0.26 if long else 0.15) - 0.04), (i + 0.5) * hh, -cz * ((0.15 if long else 0.26) - 0.04))), bev * 0.7)
				else:
					t.box("vien", Vector3(0.36, 3.0, 0.36), Transform3D(Basis(), c + Vector3(-cx * 0.145, 1.5, -cz * 0.145)), bev)
	# Tường áp mái hai bên + gờ phào, hai đầu hồi.
	var hw := hx + EAVE
	var yr := _rise(W)
	var k := (yr + 0.45) / hw
	var wall_top := -0.45 + EAVE * k - 0.13 * sqrt(1.0 + k * k)      # chỗ tường gặp mặt dưới mái
	var wk := _wall_key(st, floors, false)
	for sx: float in [-1.0, 1.0]:
		t.quad(wk, [Vector3(sx * hx, top, -hz), Vector3(sx * hx, top, hz), Vector3(sx * hx, top + wall_top, hz), Vector3(sx * hx, top + wall_top, -hz)], Vector3(sx, 0, 0),
			[Vector2(-hz, top) * 0.5, Vector2(hz, top) * 0.5, Vector2(hz, top + wall_top) * 0.5, Vector2(-hz, top + wall_top) * 0.5], 1.0, 0.4, [0.0, 0.0, 0.7, 0.7])
		var ck: String = ["vien", "khung", "da_deo", "trang", "da_deo"][st]
		t.box(ck, Vector3(0.16, 0.14, D + 0.2), Transform3D(Basis(), Vector3(sx * (hx + 0.05), top + 0.03, 0)), bev * 0.6)
		if near and st in [VOI, GACH]:
			t.box(ck, Vector3(0.26, 0.09, D + 0.3), Transform3D(Basis(), Vector3(sx * (hx + 0.09), top + 0.14, 0)), bev * 0.6)
	var apex := yr - 0.13 * sqrt(1.0 + k * k)
	for sz: float in [-1.0, 1.0]:
		var P := [Vector2(-hx, 0.0), Vector2(hx, 0.0), Vector2(hx, wall_top), Vector2(0.0, apex), Vector2(-hx, wall_top)]
		for tri: Array in [[0, 1, 2, 2], [0, 2, 3, 4]]:
			t.quad(wk, tri.map(func(i: int) -> Vector3: return Vector3(P[i].x, top + P[i].y, sz * hz)), Vector3(0, 0, sz),
				tri.map(func(i: int) -> Vector2: return Vector2(sz * P[i].x, top + P[i].y) * 0.5), 1.0, 0.25)
		var g := Transform3D(Basis() if sz > 0.0 else Basis(Vector3.UP, PI), Vector3(0, top, sz * hz))
		_gable(t, g, W, st, apex, wall_top, near)
	# Ống khói gạch xây.
	if chimney:
		var c2 := Vector3(W * 0.24, top + W * 0.18, -D * 0.2)
		t.box("gach", Vector3(0.80, 3.0, 0.80), Transform3D(Basis(), c2 + Vector3(-0.02, 1.4, 0)), bev)
		t.box("da_deo", Vector3(0.94, 0.12, 0.94), Transform3D(Basis(), c2 + Vector3(-0.02, 2.90, 0)), bev)
		t.box("gach", Vector3(0.84, 0.14, 0.84), Transform3D(Basis(), c2 + Vector3(-0.02, 3.03, 0)), bev)
		for px: float in [-0.19, 0.17]:
			t.tube("ngoi_ong", c2 + Vector3(px, 3.08, 0.02), c2 + Vector3(px, 3.42, 0.02), 0.12, 0.095, 8 if near else 6, false)
	# Bậc cửa.
	var nd: int = W / 2
	var dx := -nd + 1.0 + 2.0 * (nd / 2)
	if steps:
		t.box("da_deo", Vector3(1.5, 0.22, 0.75), Transform3D(Basis(), Vector3(dx, -0.06, hz + 0.72)), 0.05 if near else 0.0)
		t.box("da_deo", Vector3(1.8, 0.2, 0.55), Transform3D(Basis(), Vector3(dx, -0.26, hz + 1.25)), 0.05 if near else 0.0)
	if st in [KHUNG, VAN]:
		_hood(t, dx, hz, _roof_key(st), near)
	_part[key] = t.soup()
	return _part[key]


## Mái che cửa: hai con sơn gỗ, tấm mái nhỏ.
static func _hood(t: Tb, dx: float, hz: float, rk: String, near: bool) -> void:
	var y := 2.72
	var n := Vector3(0, cos(0.42), sin(0.42))
	var up := Vector3(0, sin(0.42), -cos(0.42))
	var a := Vector3(dx, y - 0.10, hz + 0.86)
	var L := 0.95
	var p := [a + Vector3(-0.95, 0, 0), a + Vector3(0.95, 0, 0), a + Vector3(0.95, 0, 0) + up * L, a + Vector3(-0.95, 0, 0) + up * L]
	t.quad(rk, p, n, [Vector2(-0.95, 0) * 0.5, Vector2(0.95, 0) * 0.5, Vector2(0.95, L) * 0.5, Vector2(-0.95, L) * 0.5])
	t.box("khung", Vector3(1.90, 0.05, L), Transform3D(Basis(Vector3.RIGHT, n, -up), a + up * L * 0.5 - n * 0.035), 0.0)
	for sx: float in [-0.80, 0.80]:
		t.box("khung", Vector3(0.09, 0.10, 0.80), Transform3D(Basis(), Vector3(dx + sx, y - 0.20, hz + 0.42)), 0.01 if near else 0.0)
		t.box("khung", Vector3(0.08, 0.09, 0.92), Transform3D(Basis(Vector3.RIGHT, -0.86), Vector3(dx + sx, y - 0.53, hz + 0.34)), 0.01 if near else 0.0)


## Đầu hồi: khung gỗ lộ, hoặc cửa sổ gác, lỗ thông gió.
static func _gable(t: Tb, g: Transform3D, W: int, st: int, apex: float, wall_top: float, near: bool) -> void:
	var bev := 0.012 if near else 0.0
	var b := Tb.new()
	b.y0 = 6.0
	var yb := 0.55
	var hh := 0.62
	b.quad("cua_so", [Vector3(-0.27, yb, 0.012), Vector3(0.27, yb, 0.012), Vector3(0.27, yb + hh, 0.012), Vector3(-0.27, yb + hh, 0.012)], Vector3.BACK,
		[Vector2(-0.27, 0), Vector2(0.27, 0), Vector2(0.27, hh), Vector2(-0.27, hh)], 3.0)
	var k: String = ["vien", "khung", "da_deo", "trang", "da_deo"][st]
	for sx: float in [-1.0, 1.0]:
		b.slab(k, minf(sx * 0.27, sx * 0.38), maxf(sx * 0.27, sx * 0.38), yb, yb + hh, 0.0, 0.05, bev)
	b.slab(k, -0.42, 0.42, yb + hh, yb + hh + 0.12, 0.0, 0.055, bev)
	b.slab(k, -0.43, 0.43, yb - 0.07, yb, 0.0, 0.09, bev)
	if st == KHUNG:
		b.slab("khung", -W * 0.5, W * 0.5, 0.0, 0.17, 0.0, 0.06, bev)
		var hx := W * 0.5
		var slope := (apex - wall_top) / hx
		b.slab("khung", -0.08, 0.08, yb + hh + 0.12, apex - 0.15, 0.0, 0.045, bev)
		for sx2: float in [-1.0, 1.0]:
			var xm := sx2 * hx * 0.52
			b.slab("khung", xm - 0.075, xm + 0.075, 0.17, wall_top + slope * hx * 0.48 - 0.12, 0.0, 0.045, bev)
			_brace(b, Vector2(sx2 * (hx - 0.15), 0.17), Vector2(xm, 0.17 + hx * 0.52), bev)
		var yc := yb + hh + 0.55
		var hc := (apex - yc) / slope
		if hc > 0.5:
			b.slab("khung", -hc + 0.05, hc - 0.05, yc, yc + 0.14, 0.0, 0.05, bev)
	elif st == VOI or st == DA:
		b.slab(k, -W * 0.5, W * 0.5, 0.0, 0.10, 0.0, 0.05, bev)
	for key: String in b.m:
		var e: Sf = b.m[key]
		var d: Sf = t.a(key)
		d.v.append_array(g * e.v)
		d.n.append_array(Transform3D(g.basis, Vector3.ZERO) * e.n)
		d.uv.append_array(e.uv)
		d.uv2.append_array(e.uv2)
		d.col.append_array(e.col)


# ---------- Ghép ----------

## Thêm soup vào bộ gom của Island (_soup_add), dời UV cho vân liền giữa các đoạn và ghi hàng màu + số riêng của nhà.
static func put(acc: Dictionary, soup: Array, xf: Transform3D, uv_off: Vector2, tag: float) -> void:
	var rot := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
	var su := Transform2D(0.0, uv_off)
	var s2 := Transform2D(0.0, Vector2(0.0, tag))
	for sf: Array in soup:
		var key: String = sf[0]
		if not acc.has(key):
			acc[key] = [sf[1], [], [], [], [], []]
		var a: Array = acc[key]
		(a[1] as Array).append(xf * (sf[2] as PackedVector3Array))
		(a[2] as Array).append(rot * (sf[3] as PackedVector3Array))
		(a[3] as Array).append(sf[4] if key == "hs_cua_so" else su * (sf[4] as PackedVector2Array))
		(a[4] as Array).append(s2 * (sf[5] as PackedVector2Array))
		(a[5] as Array).append(sf[6])


## Hàng màu + số riêng (0,01..0,99) theo chỗ đứng của căn nhà, cho nhà gộp mesh.
static func tag_at(row: int, at: Vector3) -> float:
	return row + 0.01 + 0.98 * fposmod(sin(floorf(at.x * 0.5) * 12.9898 + floorf(at.z * 0.5) * 78.233) * 437.5453, 1.0)


## Một căn nhà vào bộ gom `acc` (biến đổi xf). tag = tag_at(...); nhà lẻ dùng chung mesh thì tag = hàng màu (số riêng lấy theo chỗ đứng).
static func add(acc: Dictionary, xf: Transform3D, W: int, D: int, floors: int, brick: bool, variant: int, city: bool, st: int, tag: float, lod: int, open := false) -> void:
	if lod == XA:
		add_far(acc, xf, W, D, floors, brick, variant, city, st, tag)
		return
	var nd: int = W / 2
	for q: Array in plan(W, D, floors, brick, variant, city):
		var f := int(q[0])
		var side := int(q[1])
		var i := int(q[2])
		var kind := str(q[3])
		var balc := side == 0 and f == 1 and i == nd / 2 and st in [VOI, DA] and WIN.has(kind) and kind != "Window_Thin_Round"
		var s := _seg(kind, st, f, f == floors - 1, brick and f == 0, bool(q[4]) and not balc, open and q[5] != "", (i + side + f) % 2, balc, lod)
		put(acc, s, xf * _seg_xf(W, D, q), Vector2(i * 1.0 + side * 5.5, f * 1.5), tag)
	var chim := variant % 4 % 3 == 0 if city else variant % 3 != 1
	put(acc, _body(W, D, floors, st, brick, chim, not city, lod), xf, Vector2.ZERO, tag)
	put(acc, _roof(W, D, _roof_key(st), lod), xf * Transform3D(Basis(), Vector3(0, floors * 3.0, 0)), Vector2.ZERO, tag)


## Bản xa: thân, đầu hồi, mái phẳng và ô cửa dán phẳng trên tường. Vài chục tam giác.
static func add_far(acc: Dictionary, xf: Transform3D, W: int, D: int, floors: int, brick: bool, variant: int, city: bool, st: int, tag: float) -> void:
	var key := "far_%d_%d_%d_%s_%d_%s_%d" % [W, D, floors, brick, variant % 4 if city else variant, city, st]
	if not _part.has(key):
		var t := Tb.new()
		var hx := W * 0.5
		var hz := D * 0.5
		var top := floors * 3.0
		var yr := _rise(W)
		var knee := 0.5
		for f in floors:
			var wk := _wall_key(st, f, brick and f == 0)
			var y1 := (f + 1) * 3.0 + (knee if f == floors - 1 else 0.0)
			for side in 4:
				var w := hx if side < 2 else hz
				var g := _seg_xf(W, D, [0, side, 0])
				g.origin = Vector3(0, 0, hz if side == 0 else -hz) if side < 2 else Vector3(hx if side == 2 else -hx, 0, 0)
				var p := [Vector3(-w, f * 3.0, 0), Vector3(w, f * 3.0, 0), Vector3(w, y1, 0), Vector3(-w, y1, 0)]
				t.quad(wk, p.map(func(v: Vector3) -> Vector3: return g * v), g.basis.z, p.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.y) * 0.5))
		for sz: float in [-1.0, 1.0]:
			var a := [Vector3(-hx, top + knee, sz * hz), Vector3(hx, top + knee, sz * hz), Vector3(0, top + yr - 0.2, sz * hz)]
			t.quad(_wall_key(st, floors, false), [a[0], a[1], a[2], a[2]], Vector3(0, 0, sz), [Vector2(-hx, top) * 0.5, Vector2(hx, top) * 0.5, Vector2(0, top + yr) * 0.5, Vector2(0, top + yr) * 0.5])
		for q: Array in plan(W, D, floors, brick, variant, city):
			var kind := str(q[3])
			var g2 := _seg_xf(W, D, q)
			if WIN.has(kind) or kind == "Door_Flat":
				var hw: float = WIN[kind][0] if WIN.has(kind) else 0.6
				var lo: float = WIN[kind][1] if WIN.has(kind) else 0.05
				var hi: float = float(WIN[kind][2]) + float(WIN[kind][3]) * 0.6 if WIN.has(kind) else 2.15
				var p2 := [Vector3(-hw, lo, 0.03), Vector3(hw, lo, 0.03), Vector3(hw, hi, 0.03), Vector3(-hw, hi, 0.03)]
				var door := kind == "Door_Flat"
				t.quad("son" if door else "cua_so", p2.map(func(v: Vector3) -> Vector3: return g2 * v), g2.basis.z,
					p2.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.y) * 0.5 if door else Vector2(v.x, v.y - lo)), 2.0 if door else float(WIN[kind][4]))
				if q[4]:
					for sx: float in [-1.0, 1.0]:
						var p3 := [Vector3(sx * hw, lo, 0.05), Vector3(sx * (hw + 0.4), lo, 0.05), Vector3(sx * (hw + 0.4), hi, 0.05), Vector3(sx * hw, hi, 0.05)]
						t.quad("son", p3.map(func(v: Vector3) -> Vector3: return g2 * v), g2.basis.z, p3.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.y) * 0.5), 2.0)
		t.box("da", Vector3(W + 0.7, 2.4, D + 0.7), Transform3D(Basis(), Vector3(0, -1.15, 0)), 0.0)
		if (variant % 4 % 3 == 0) if city else (variant % 3 != 1):
			t.box("gach", Vector3(0.84, 3.1, 0.84), Transform3D(Basis(), Vector3(W * 0.24, top + W * 0.18 + 1.5, -D * 0.2)), 0.0)
		_part[key] = t.soup()
	put(acc, _part[key], xf, Vector2.ZERO, tag)
	put(acc, _roof(W, D, _roof_key(st), XA), xf * Transform3D(Basis(), Vector3(0, floors * 3.0, 0)), Vector2.ZERO, tag)


## Mesh riêng của một căn nhà lẻ (dùng chung giữa các căn cùng cỡ, cùng kiểu; màu và vết bẩn khác nhau theo chỗ đứng).
static func mesh(W: int, D: int, floors: int, brick: bool, variant: int, row: int, st: int, lod: int, open := false) -> ArrayMesh:
	var key := "hs_%d_%d_%d_%s_%d_%d_%d_%d_%s" % [W, D, floors, brick, variant, row, st, lod, open]
	if Island._house_cache.has(key):
		return Island._house_cache[key]
	var acc := {}
	add(acc, Transform3D.IDENTITY, W, D, floors, brick, variant, false, st, float(row), lod, open)
	var m: ArrayMesh = Island._soup_commit(acc)
	if lod == GAN:
		_flowers(m, W, D, floors, brick, variant, st)
	Island._house_cache[key] = m
	return m


## Bồn hoa gỗ dưới vài cửa sổ mặt tiền.
static func _flowers(m: ArrayMesh, W: int, D: int, floors: int, brick: bool, variant: int, st: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d_%d_%d_%s_%d_box" % [W, D, floors, brick, variant])
	var b := GeoKit.Batch.new()
	var kinds := ["flower_redA", "flower_yellowA", "flower_purpleA", "flower_redB"]
	for q: Array in plan(W, D, floors, brick, variant, false):
		if int(q[1]) != 0 or not WIN.has(q[3]) or rng.randf() < 0.6 or (int(q[0]) == 1 and int(q[2]) == W / 4 and st in [VOI, DA]):
			continue
		var w: float = float(WIN[q[3]][0]) * 2.0 + 0.10
		var c := _seg_xf(W, D, q).origin + Vector3(0.0, 0.83, 0.20)
		b.box(Settlement.m_dark(), Vector3(w, 0.20, 0.22), Transform3D(Basis(), c), 0.015)
		b.box(GeoKit.mat("dirt", Color(0.40, 0.33, 0.27)), Vector3(w - 0.06, 0.03, 0.17), Transform3D(Basis(), c + Vector3(0, 0.09, 0)), 0.0)
		for k in 3:
			b.model(Island.NATURE + kinds[(int(q[2]) + k + int(q[0])) % kinds.size()] + ".glb", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.1), c + Vector3((k - 1) * w * 0.32, 0.09, 0.0)))
	if not b.is_empty():
		b.commit(m)


const NEAR_END := 48.0
const MID_END := 125.0


## Đặt một căn nhà lẻ lên đảo: ba mức chi tiết nối nhau theo khoảng cách.
static func place(isl: Island, at: Vector3, yaw: float, W: int, D: int, floors: int, brick: bool, variant: int, view: float) -> void:
	var row := row_of(isl.def)
	var st := style_at(row, isl.position + at, brick)
	var open := hollow()
	# Mức đồ hoạ Thấp / Vừa: đổi sang bản nhẹ sớm hơn.
	var q := clampi(Settings.quality, 0, 2)
	var n_end: float = [22.0, 34.0, NEAR_END][q]
	var m_end: float = [70.0, 100.0, MID_END][q]
	for e: Array in [[GAN, 0.0, n_end], [PHO, n_end, m_end], [XA, m_end, view]]:
		var mi := MeshInstance3D.new()
		mi.name = ["NhaGan", "NhaVua", "NhaXa"][int(e[0])]
		mi.mesh = mesh(W, D, floors, brick, variant, row, st, int(e[0]), open)
		mi.position = at
		mi.rotation.y = yaw
		mi.visibility_range_begin = e[1]
		mi.visibility_range_begin_margin = 0.0 if e[1] == 0.0 else 4.0
		mi.visibility_range_end = e[2]
		mi.visibility_range_end_margin = 4.0
		if int(e[0]) == XA:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		isl.add_child(mi)


## Tháp đá 4 x 4 m cao bốn tầng, mái chóp (canh cảng, góc tường thành). Cửa ở +Z.
static func tower() -> ArrayMesh:
	if Island._house_cache.has("hs_thap"):
		return Island._house_cache["hs_thap"]
	var acc := {}
	for f in 4:
		for side in 4:
			for i in 2:
				var kind := "Straight"
				if f == 0 and side == 0 and i == 1:
					kind = "Door_Flat"
				elif f >= 1 and i == (f + side) % 2:
					kind = "Window_Thin_Round"
				var key := "tow_%s_%d" % [kind, f]
				if not _part.has(key):
					_part[key] = _tower_seg(kind, f)
				put(acc, _part[key], _seg_xf(4, 4, [f, side, i]), Vector2(i * 1.0 + side * 2.0, f * 1.5), 0.31)
	var t := Tb.new()
	t.box("da", Vector3(4.8, 3.0, 4.8), Transform3D(Basis(), Vector3(0, -1.45, 0)), 0.1)
	t.box("da_deo", Vector3(4.5, 0.35, 4.5), Transform3D(Basis(), Vector3(0, 0.1, 0)), 0.06)
	for y: float in [3.0, 6.0, 9.0]:
		t.box("da_deo", Vector3(4.18, 0.18, 4.18), Transform3D(Basis(), Vector3(0, y, 0)), 0.03)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			for i2 in 30:
				var long := i2 % 2 == 0
				t.box("da_deo", Vector3(0.62 if long else 0.36, 0.385, 0.36 if long else 0.62),
					Transform3D(Basis(), Vector3(cx * (2.04 - (0.31 if long else 0.18)), (i2 + 0.5) * 0.4, cz * (2.04 - (0.18 if long else 0.31)))), 0.02)
	# Con sơn đá đỡ gờ mái.
	t.box("da_deo", Vector3(4.7, 0.22, 4.7), Transform3D(Basis(), Vector3(0, 11.95, 0)), 0.04)
	for side2 in 4:
		var g := Basis(Vector3.UP, side2 * PI * 0.5)
		for i3 in 6:
			t.box("da_deo", Vector3(0.22, 0.42, 0.42), Transform3D(g, g * Vector3(-1.75 + i3 * 0.7, 11.65, 2.12)), 0.03)
		# Mái chóp bốn mặt: hiên ở y 11,6, đỉnh 16,8.
		var hw := 2.82
		var a := g * Vector3(-hw, 11.62, hw)
		var b := g * Vector3(hw, 11.62, hw)
		var p := Vector3(0, 16.8, 0)
		var n := (g * Vector3(0, hw, 5.18)).normalized()
		var L := Vector2(hw, 5.18).length()
		t.quad("ngoi_ong", [a, b, p, p], n, [Vector2(-hw, 0) * 0.5, Vector2(hw, 0) * 0.5, Vector2(0, L) * 0.5, Vector2(0, L) * 0.5])
		t.quad("go", [a - n * 0.12, b - n * 0.12, p - n * 0.12, p - n * 0.12], -n, [Vector2(-hw, 0) * 0.5, Vector2(hw, 0) * 0.5, Vector2(0, L) * 0.5, Vector2(0, L) * 0.5], 1.0, 0.0, 0.5)
		_half_pipe(t, "ngoi_ong", b, p, 0.13, 0.10, (n + (Basis(Vector3.UP, PI * 0.5) * n)).normalized(), 5, true)
		var up := (p - (a + b) * 0.5).normalized()
		for i4 in 27:
			var q := a.lerp(b, (i4 + 0.5) / 27.0) - up * 0.06 - n * 0.02
			_half_pipe(t, "ngoi_ong", q, q + up * 0.4, 0.088, 0.07, n, 4, true)
	t.tube("sat", Vector3(0, 16.7, 0), Vector3(0, 18.7, 0), 0.05, 0.02, 8)
	put(acc, t.soup(), Transform3D.IDENTITY, Vector2.ZERO, 0.31)
	Island._house_cache["hs_thap"] = Island._soup_commit(acc)
	return Island._house_cache["hs_thap"]


static func _tower_seg(kind: String, f: int) -> Array:
	var t := Tb.new()
	t.y0 = f * 3.0
	if kind == "Window_Thin_Round":
		var w: Array = WIN[kind]
		var arc := _arc(w[0], w[2], w[3], 8)
		t.wall("da", -1.0, 1.0, 0.0, 1.06, 0.0, 0.0, 0.3)
		t.wall("da", -1.0, -0.3, 1.06, 3.0)
		t.wall("da", 0.3, 1.0, 1.06, 3.0)
		for i in arc.size() - 1:
			var p: Vector2 = arc[i]
			var q: Vector2 = arc[i + 1]
			t.quad("da", [Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, 3.0, 0), Vector3(p.x, 3.0, 0)], Vector3.BACK, [p * 0.5, q * 0.5, Vector2(q.x, 3.0) * 0.5, Vector2(p.x, 3.0) * 0.5])
		_reveal(t, "da_deo", w[0], 1.06, arc, 0.28)
		t.quad("cua_so", [Vector3(-0.3, 1.06, -0.24), Vector3(0.3, 1.06, -0.24), Vector3(0.3, 2.5, -0.24), Vector3(-0.3, 2.5, -0.24)], Vector3.BACK,
			[Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0.3, 1.44), Vector2(-0.3, 1.44)], 2.0)
		_window_trim(t, DA, true, w[0], 1.06, arc, w[3], true, 0.012)
	elif kind == "Door_Flat":
		t.wall("da", -1.0, -DOOR_W, 0.0, 3.0)
		t.wall("da", DOOR_W, 1.0, 0.0, 3.0)
		t.wall("da", -DOOR_W, DOOR_W, DOOR_H, 3.0)
		_reveal(t, "da_deo", DOOR_W, 0.0, [Vector2(-DOOR_W, DOOR_H), Vector2(DOOR_W, DOOR_H)], 0.18)
		_door(t, DA, false, true, 0.012)
	else:
		t.wall("da", -1.0, 1.0, 0.0, 3.0)
	return t.soup()
