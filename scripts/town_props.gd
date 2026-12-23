class_name TownProps
extends RefCounted
## O4c (14/12): kiến trúc từng nơi trên lục địa. Đồ dựng chung cho towns.gd: mái ngói cong bốn mái có đầu đao
## vểnh, cột gỗ trên chân tảng, nền đá có bậc thềm, chum vại tiện tròn có quai, lò rồng, lò bầu, đống củi, đình,
## chùa hai tầng mái, tam quan, cây đa, gác chuông, nhà nguyện, đài phun, cổng thành, ruộng muối, luống chè.
## Mọi hình gộp vào GeoKit.Batch của towns.gd (mỗi vật liệu một mặt: vài draw call mỗi nơi). Khối đứng / va được
## đều có va chạm (qua Island._add_shape / _collide_*), trừ luống chè dùng thân tĩnh riêng (xem tea_rows()).
## Vật liệu chỉ chọn ở mat(): đổi sang vật liệu PBR (O4b) thì sửa mỗi hàm đó.

static var _cache := {}


# ---------- Vật liệu (một chỗ duy nhất) ----------

## O4b: tường, gạch, đá lát, đất dùng vật liệu ảnh chụp GeoKit.mat (gộp 14/12).
static func mat(kind: String) -> Material:
	match kind:
		"roof_tile":
			return Island._roof_tile_mat()
		"ridge":
			return GeoKit.flat("o4c_ridge", Color(0.50, 0.29, 0.21), 0.8)
		"thatch":
			return Settlement.m_thatch()
		"plaster":
			return Settlement.m_white()
		"plaster_red":
			return Settlement.m_red()
		"plaster_ochre":
			return GeoKit.mat("plaster", Color(0.96, 0.90, 0.78))
		"brick":
			return GeoKit.mat("brick")
		"brick_kiln":
			return GeoKit.mat("brick", Color(0.70, 0.55, 0.48))
		"stone":
			return Settlement.m_stone()
		"stone_wall":
			return Fort._stone_mat()
		"paving":
			return GeoKit.mat("stone_paving")
		"wood":
			return Settlement.m_wood()
		"wood_dark":
			return Settlement.m_dark()
		"wood_old":
			return Settlement.m_old()
		"lacquer":
			return Island._plank_mat("o4c_lacquer", Color(0.62, 0.17, 0.10))
		"gold":
			return GeoKit.flat("o4c_gold", Color(0.78, 0.60, 0.26), 0.35, 0.7)
		"bronze":
			return GeoKit.flat("o4c_bronze", Color(0.40, 0.29, 0.15), 0.4, 0.75)
		"iron":
			return Settlement.m_iron()
		"earth":
			return GeoKit.mat("dirt")
		"clay":
			return GeoKit.flat("o4c_clay", Color(0.50, 0.33, 0.23), 0.5)
		"terracotta":
			return GeoKit.flat("o4c_terracotta", Color(0.70, 0.40, 0.26), 0.85)
		"glaze_brown":
			return GeoKit.flat("o4c_glaze_brown", Color(0.30, 0.16, 0.07), 0.22)
		"glaze_celadon":
			return GeoKit.flat("o4c_glaze_cel", Color(0.55, 0.65, 0.53), 0.2)
		"glaze_blue":
			return GeoKit.flat("o4c_glaze_blue", Color(0.17, 0.27, 0.50), 0.2)
		"glaze_cream":
			return GeoKit.flat("o4c_glaze_cream", Color(0.86, 0.82, 0.70), 0.26)
		"soot":
			return GeoKit.flat("o4c_soot", Color(0.10, 0.08, 0.07), 1.0)
		"hole":
			return GeoKit.flat("o4c_hole", Color(0.03, 0.025, 0.02), 1.0)
		"glass":
			return GeoKit.flat("o4c_glass", Color(0.16, 0.22, 0.30), 0.15, 0.4)
		"brine":
			return GeoKit.flat("o4c_brine", Color(0.46, 0.58, 0.62), 0.03, 0.45)
		"water":
			return GeoKit.flat("o4c_water", Color(0.20, 0.33, 0.38), 0.03, 0.4)
		"salt":
			return GeoKit.flat("o4c_salt", Color(0.96, 0.96, 0.94), 0.55)
		"salt_crust":
			return GeoKit.flat("o4c_crust", Color(0.90, 0.90, 0.86), 0.7)
		"tea":
			if not _cache.has("mat_tea"):
				var sm := ShaderMaterial.new()
				sm.shader = load("res://shaders/tea_bush.gdshader")
				_cache["mat_tea"] = sm
			return _cache["mat_tea"]
		"leaf":
			return Island._nature_mat("leafsGreen")
		"bark":
			return Island._nature_mat("woodBarkDark")
		"rope":
			return Settlement.m_rope()
		"cloth_red":
			return GeoKit.flat("o4c_cloth_red", Color(0.66, 0.12, 0.08), 0.9, 0.0, 0.0, true)
		"cloth_yellow":
			return GeoKit.flat("o4c_cloth_yel", Color(0.84, 0.64, 0.18), 0.9, 0.0, 0.0, true)
	return Settlement.m_stone()


# ---------- Lưới tự dựng ----------

## Gom tam giác (đỉnh, pháp tuyến, uv). Mặt trước của Godot là chiều kim đồng hồ: tri() tự đảo thứ tự cho đúng.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
		if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
			v.append(a)
			v.append(c)
			v.append(b)
			n.append(na)
			n.append(nc)
			n.append(nb)
			uv.append(ua)
			uv.append(uc)
			uv.append(ub)
		else:
			v.append(a)
			v.append(b)
			v.append(c)
			n.append(na)
			n.append(nb)
			n.append(nc)
			uv.append(ua)
			uv.append(ub)
			uv.append(uc)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
		tri(a, b, c, na, nb, nc, ua, ub, uc)
		tri(a, c, d, na, nc, nd, ua, uc, ud)

	## Ống thuôn a -> b (không bịt đầu), pháp tuyến tròn.
	func tube(a: Vector3, b: Vector3, r0: float, r1: float, seg := 6) -> void:
		var y := (b - a).normalized()
		var x := y.cross(Vector3.FORWARD)
		if x.length_squared() < 1e-4:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		var z := x.cross(y)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			quad(a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1, d0, d1, d1, d0)

	## Lăng trụ: tiết diện prof (x ngang, y đứng; đi một chiều) kéo từ a tới b, bịt hai đầu (tiết diện lồi).
	func prism(prof: Array, a: Vector3, b: Vector3, caps := true) -> void:
		var z := b - a
		var ln := z.length()
		if ln < 1e-4:
			return
		z /= ln
		var x := Vector3.UP.cross(z)
		if x.length_squared() < 1e-4:
			x = Vector3.RIGHT
		x = x.normalized()
		var y := z.cross(x)
		var m := prof.size()
		var nrm: Array = []
		for i in m:
			var t: Vector2 = (prof[mini(i + 1, m - 1)] as Vector2) - (prof[maxi(i - 1, 0)] as Vector2)
			var n2 := Vector2(-t.y, t.x).normalized()
			nrm.append(x * n2.x + y * n2.y)
		var arc := 0.0
		for i in m - 1:
			var p0: Vector2 = prof[i]
			var p1: Vector2 = prof[i + 1]
			var s0 := x * p0.x + y * p0.y
			var s1 := x * p1.x + y * p1.y
			var a2 := arc + p0.distance_to(p1)
			quad(a + s0, a + s1, b + s1, b + s0, nrm[i], nrm[i + 1], nrm[i + 1], nrm[i],
				Vector2(arc, 0), Vector2(a2, 0), Vector2(a2, ln), Vector2(arc, ln))
			arc = a2
		if caps:
			var cc := Vector2.ZERO
			for p: Vector2 in prof:
				cc += p
			cc /= m
			for e: Array in [[a, -z], [b, z]]:
				var o: Vector3 = e[0]
				var cn: Vector3 = e[1]
				var c3 := o + x * cc.x + y * cc.y
				for i in m - 1:
					var p0: Vector2 = prof[i]
					var p1: Vector2 = prof[i + 1]
					tri(c3, o + x * p0.x + y * p0.y, o + x * p1.x + y * p1.y, cn, cn, cn, cc, p0, p1)

	func add(src: Array, xf: Transform3D) -> void:
		var nb := xf.basis.orthonormalized()
		var sv: PackedVector3Array = src[0]
		var sn: PackedVector3Array = src[1]
		var su: PackedVector2Array = src[2]
		for i in sv.size():
			v.append(xf * sv[i])
			n.append(nb * sn[i])
			uv.append(su[i])

	func arr() -> Array:
		return [v, n, uv]

	func empty() -> bool:
		return v.is_empty()


## Thêm mảng đỉnh vào batch, gộp chung mặt với box()/cyl() cùng vật liệu.
static func put(bt: GeoKit.Batch, m: Material, src: Array, xf: Transform3D) -> void:
	if (src[0] as PackedVector3Array).is_empty():
		return
	bt._add("p%d" % m.get_instance_id(), m, src, xf)


static func bx(bt: GeoKit.Batch, m: Material, size: Vector3, at: Vector3, yaw: float, bevel := 0.03, extra := Basis()) -> void:
	bt.box(m, size, Transform3D(Basis(Vector3.UP, yaw) * extra, at), bevel)


## Khối tiện tròn: prof = các điểm (bán kính, cao) từ dưới lên; điểm lặp lại = góc gãy. Có cache theo key.
static func lathe(key: String, prof: Array, seg: int) -> Array:
	if _cache.has(key):
		return _cache[key]
	var g := Geo.new()
	var m := prof.size()
	var nr: Array = []
	var arc: Array = [0.0]
	for i in m:
		var t: Vector2 = (prof[mini(i + 1, m - 1)] as Vector2) - (prof[maxi(i - 1, 0)] as Vector2)
		if t.length() < 1e-6:
			t = Vector2(0, 1)
		nr.append(Vector2(t.y, -t.x).normalized())
		if i > 0:
			arc.append(float(arc[i - 1]) + (prof[i] as Vector2).distance_to(prof[i - 1]))
	for i in m - 1:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		if p0.distance_to(p1) < 1e-5:
			continue
		var n0: Vector2 = nr[i]
		var n1: Vector2 = nr[i + 1]
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var u0 := float(k) / seg * 3.0
			var u1 := float(k + 1) / seg * 3.0
			g.quad(d0 * p0.x + Vector3(0, p0.y, 0), d1 * p0.x + Vector3(0, p0.y, 0), d1 * p1.x + Vector3(0, p1.y, 0), d0 * p1.x + Vector3(0, p1.y, 0),
				d0 * n0.x + Vector3(0, n0.y, 0), d1 * n0.x + Vector3(0, n0.y, 0), d1 * n1.x + Vector3(0, n1.y, 0), d0 * n1.x + Vector3(0, n1.y, 0),
				Vector2(u0, float(arc[i])), Vector2(u1, float(arc[i])), Vector2(u1, float(arc[i + 1])), Vector2(u0, float(arc[i + 1])))
	var out := g.arr()
	_cache[key] = out
	return out


static func ground_max(I: Island, at: Vector2, yaw: float, W: float, D: float) -> float:
	var fx := Vector2(cos(yaw), -sin(yaw))
	var fz := Vector2(sin(yaw), cos(yaw))
	var y := I.height_local(at.x, at.y)
	for cx: float in [-0.5, 0.0, 0.5]:
		for cz: float in [-0.5, 0.0, 0.5]:
			var q := at + fx * (W * cx) + fz * (D * cz)
			y = maxf(y, I.height_local(q.x, q.y))
	return y


static func ground_min(I: Island, at: Vector2, yaw: float, W: float, D: float) -> float:
	var fx := Vector2(cos(yaw), -sin(yaw))
	var fz := Vector2(sin(yaw), cos(yaw))
	var y := I.height_local(at.x, at.y)
	for cx: float in [-0.5, 0.0, 0.5]:
		for cz: float in [-0.5, 0.0, 0.5]:
			var q := at + fx * (W * cx) + fz * (D * cz)
			y = minf(y, I.height_local(q.x, q.y))
	return y


# ---------- Mái ngói cong bốn mái (mái đình / chùa), đầu đao vểnh ----------

## Điểm trên mái (khung cục bộ: nóc theo trục Z, mép mái ở y = 0). patch 0 = +X, 1 = -X, 2 = +Z, 3 = -Z;
## s chạy dọc mép mái, t từ mép (0) lên nóc (1). Gần góc mép mái vểnh lên và vươn ra (đầu đao).
static func _rp(R: Dictionary, patch: int, s: float, t: float) -> Vector3:
	var hw: float = R["hw"]
	var hd: float = R["hd"]
	var r: float = R["r"]
	var e0 := Vector2(hw, -hd)
	var e1 := Vector2(hw, hd)
	var t0 := Vector2(0, -r)
	var t1 := Vector2(0, r)
	match patch:
		1:
			e0 = Vector2(-hw, hd)
			e1 = Vector2(-hw, -hd)
			t0 = Vector2(0, r)
			t1 = Vector2(0, -r)
		2:
			e0 = Vector2(hw, hd)
			e1 = Vector2(-hw, hd)
			t0 = Vector2(0, r)
			t1 = t0
		3:
			e0 = Vector2(-hw, -hd)
			e1 = Vector2(hw, -hd)
			t0 = Vector2(0, -r)
			t1 = t0
	var L := e0.distance_to(e1)
	var clen: float = R["clen"]
	var q := e0.lerp(e1, s).lerp(t0.lerp(t1, s), t)
	var k := (1.0 - t) * (1.0 - t)
	var wl := pow(clampf(1.0 - s * L / clen, 0.0, 1.0), 2.0)
	var wr := pow(clampf(1.0 - (1.0 - s) * L / clen, 0.0, 1.0), 2.0)
	q += (e0.normalized() * wl + e1.normalized() * wr) * float(R["ext"]) * k
	var y := float(R["rise"]) * t * (0.55 + 0.45 * t) + (wl + wr) * float(R["curl"]) * k
	return Vector3(q.x, y, q.y)


static func _rn(R: Dictionary, patch: int, s: float, t: float) -> Vector3:
	var e := 0.01
	var s0 := maxf(s - e, 0.0)
	var s1 := minf(s + e, 1.0)
	var tt := minf(t, 0.97)
	var t0 := maxf(tt - e, 0.0)
	var t1 := minf(tt + e, 1.0)
	var ds := _rp(R, patch, s1, tt) - _rp(R, patch, s0, tt)
	var dt := _rp(R, patch, s, t1) - _rp(R, patch, s, t0)
	var nn := ds.cross(dt)
	if nn.length_squared() < 1e-10:
		return Vector3.UP
	nn = nn.normalized()
	return nn if nn.y > 0.0 else -nn


## Mảng đỉnh của một mái (cache): mặt ngói, mặt dưới (gỗ), diềm mép mái. W dọc X, D dọc Z (D >= W).
static func roof_arrays(W: float, D: float, rise: float, over: float, curl: float, ext: float) -> Dictionary:
	var key := "roof_%.2f_%.2f_%.2f_%.2f_%.2f_%.2f" % [W, D, rise, over, curl, ext]
	if _cache.has(key):
		return _cache[key]
	var R := {"hw": W * 0.5 + over, "hd": D * 0.5 + over, "rise": rise, "curl": curl, "ext": ext}
	R["r"] = maxf(float(R["hd"]) - float(R["hw"]), 0.0)
	R["clen"] = minf(maxf(2.2, float(R["hw"]) * 0.85), float(R["hw"]) * 1.96)
	var top := Geo.new()
	var under := Geo.new()
	var edge := Geo.new()
	for patch in 4:
		var L := 2.0 * (float(R["hd"]) if patch < 2 else float(R["hw"]))
		var ns := maxi(4, int(ceil(L / 0.8)))
		var nt := 7
		var slope := _rp(R, patch, 0.5, 0.0).distance_to(_rp(R, patch, 0.5, 1.0)) * 1.06
		var P: Array = []
		var N: Array = []
		for i in ns + 1:
			var rowp: Array = []
			var rown: Array = []
			for j in nt + 1:
				var s := float(i) / ns
				var t := float(j) / nt
				rowp.append(_rp(R, patch, s, t))
				rown.append(_rn(R, patch, s, t))
			P.append(rowp)
			N.append(rown)
		var dn := Vector3(0, -0.16, 0)
		for i in ns:
			for j in nt:
				var a: Vector3 = P[i][j]
				var b: Vector3 = P[i + 1][j]
				var c: Vector3 = P[i + 1][j + 1]
				var d: Vector3 = P[i][j + 1]
				var na: Vector3 = N[i][j]
				var nb: Vector3 = N[i + 1][j]
				var nc: Vector3 = N[i + 1][j + 1]
				var nd: Vector3 = N[i][j + 1]
				var u0 := L * i / ns / 1.9
				var u1 := L * (i + 1) / ns / 1.9
				var v0 := slope * (1.0 - float(j) / nt) / 1.9
				var v1 := slope * (1.0 - float(j + 1) / nt) / 1.9
				top.quad(a, b, c, d, na, nb, nc, nd, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
				under.quad(a + dn, b + dn, c + dn, d + dn, -na, -nb, -nc, -nd, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
			# Diềm mép mái (dày ~0,3 m).
			var e0: Vector3 = P[i][0]
			var e1: Vector3 = P[i + 1][0]
			var en := (e1 - e0).cross(Vector3.UP).normalized()
			if en.dot(Vector3(e0.x, 0, e0.z)) < 0.0:
				en = -en
			edge.quad(e0, e1, e1 - Vector3(0, 0.3, 0), e0 - Vector3(0, 0.3, 0), en, en, en, en)
	var out := {"tiles": top.arr(), "under": under.arr(), "edge": edge.arr(), "R": R}
	_cache[key] = out
	return out


## Mái cong đặt tại origin (tâm, cao độ mép mái), quay yaw. W, D là khung cột; mái tự xoay để nóc chạy theo
## chiều dài. opts: mat (ngói), ridge (bờ nóc, true), hips (bờ dải + đầu đao, true), dragons (lưỡng long chầu
## nguyệt), finial (hồ lô trên chóp, mái vuông), collide (true). Trả về cao độ nóc.
static func curved_roof(I: Island, bt: GeoKit.Batch, origin: Vector3, yaw: float, W: float, D: float, rise: float, over: float, curl: float, ext: float, opts := {}) -> float:
	if W > D:
		var tmp := W
		W = D
		D = tmp
		yaw += PI * 0.5
	var RA := roof_arrays(W, D, rise, over, curl, ext)
	var R: Dictionary = RA["R"]
	var bs := Basis(Vector3.UP, yaw)
	var xf := Transform3D(bs, origin)
	var tile_m: Material = opts.get("mat", mat("roof_tile"))
	put(bt, tile_m, RA["tiles"], xf)
	put(bt, mat("wood_dark") if tile_m != mat("thatch") else tile_m, RA["under"], xf)
	put(bt, mat("wood_dark") if tile_m != mat("thatch") else tile_m, RA["edge"], xf)
	var r: float = R["r"]
	var ridge: Material = opts.get("ridge_mat", mat("ridge"))
	var P := func(x: float, y: float, z: float) -> Vector3: return origin + bs * Vector3(x, y, z)
	if bool(opts.get("hips", true)):
		# Bờ dải chạy theo bốn đường hông, cuối là đầu đao cong vút.
		for cn: Array in [[0, 1.0], [0, 0.0], [1, 1.0], [1, 0.0]]:
			var pts: Array = []
			for j in 7:
				var t := 1.0 - j / 6.0
				pts.append(_rp(R, int(cn[0]), float(cn[1]), t) + Vector3(0, 0.16, 0))
			for j in 6:
				bt.beam(ridge, origin + bs * (pts[j] as Vector3), origin + bs * (pts[j + 1] as Vector3), 0.3 - j * 0.015, 0.32, 0.03)
			var tip: Vector3 = pts[6]
			var hd2 := Vector2(tip.x, tip.z).normalized()
			# Đầu đao: vểnh vừa phải như đình chùa Bắc Bộ (bản đầu quá cong, trông như móng vuốt).
			var o1 := tip + Vector3(hd2.x * 0.45, 0.22, hd2.y * 0.45)
			var o2 := o1 + Vector3(hd2.x * 0.22, 0.26, hd2.y * 0.22)
			var o3 := o2 + Vector3(hd2.x * 0.02, 0.12, hd2.y * 0.02)
			bt.beam(ridge, origin + bs * tip, origin + bs * o1, 0.24, 0.26, 0.03)
			bt.beam(ridge, origin + bs * o1, origin + bs * o2, 0.2, 0.2, 0.03)
			bt.beam(ridge, origin + bs * o2, origin + bs * o3, 0.15, 0.15, 0.02)
	if bool(opts.get("ridge", true)):
		if r > 0.4:
			bt.box(ridge, Vector3(0.46, 0.5, r * 2.0 + 0.5), Transform3D(bs, P.call(0.0, rise + 0.12, 0.0)), 0.05)
			# Hai đầu bờ nóc cong lên (đầu kìm).
			for sz: float in [-1.0, 1.0]:
				var a := P.call(0.0, rise + 0.2, sz * (r + 0.2)) as Vector3
				var b2 := P.call(0.0, rise + 0.75, sz * (r + 0.6)) as Vector3
				var c2 := P.call(0.0, rise + 1.35, sz * (r + 0.5)) as Vector3
				bt.beam(ridge, a, b2, 0.4, 0.4, 0.04)
				bt.beam(ridge, b2, c2, 0.3, 0.3, 0.03)
			if bool(opts.get("dragons", false)):
				# Lưỡng long chầu nguyệt: mặt nguyệt giữa nóc, hai rồng uốn khúc chầu vào.
				var moon := P.call(0.0, rise + 1.05, 0.0) as Vector3
				bt.cyl(mat("glaze_cream"), moon - bs.x * 0.08, moon + bs.x * 0.08, 0.5, 0.5, 14, true)
				bt.cyl(mat("gold"), moon - bs.x * 0.12, moon + bs.x * 0.12, 0.2, 0.2, 10, true)
				for sz2: float in [-1.0, 1.0]:
					var prev := P.call(0.0, rise + 1.05, sz2 * 0.75) as Vector3
					for k in 9:
						var z := sz2 * (0.95 + k * 0.42)
						var y := rise + 0.55 + 0.32 * sin(k * 1.25) + (0.4 if k == 0 else 0.0)
						var cur := P.call(0.0, y, z) as Vector3
						bt.beam(mat("glaze_celadon"), prev, cur, 0.22 - k * 0.012, 0.24 - k * 0.012, 0.03)
						prev = cur
		elif bool(opts.get("finial", true)):
			# Hồ lô trên chóp mái vuông.
			put(bt, mat("ridge"), lathe("gourd", [Vector2(0, 0), Vector2(0.42, 0.0), Vector2(0.42, 0.0), Vector2(0.38, 0.3), Vector2(0.2, 0.45),
				Vector2(0.3, 0.65), Vector2(0.32, 0.85), Vector2(0.2, 1.05), Vector2(0.12, 1.15), Vector2(0.16, 1.3), Vector2(0.02, 1.62), Vector2(0, 1.62)], 10),
				Transform3D(bs, P.call(0.0, rise - 0.15, 0.0)))
	if bool(opts.get("collide", true)):
		var hw: float = R["hw"]
		var hd: float = R["hd"]
		var pts2 := PackedVector3Array()
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				pts2.append(Vector3(sx * hw, -0.12, sz * hd))
			pts2.append(Vector3(sx * hw, -0.12, 0))
			pts2.append(Vector3(0, -0.12, sx * hd))
		pts2.append(Vector3(0, rise * 0.9, -r))
		pts2.append(Vector3(0, rise * 0.9, r))
		var cs := ConvexPolygonShape3D.new()
		cs.points = pts2
		I._add_shape(cs, xf)
	return origin.y + rise


## Mái hai dốc dày (tranh / ngói) bằng hai tấm nghiêng + bờ nóc: lán, lò, nhà nguyện. origin = tâm, cao độ mép
## mái; nóc dọc trục Z cục bộ dài L; W = bề ngang tới mép.
static func gable_roof(I: Island, bt: GeoKit.Batch, m: Material, origin: Vector3, yaw: float, W: float, L: float, rise: float, thick := 0.22, collide := true) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var hw := W * 0.5
	var ang := atan2(rise, hw)
	var sl := Vector2(hw, rise).length()
	for sx: float in [-1.0, 1.0]:
		var mid := Vector3(sx * hw * 0.5, rise * 0.5, 0)
		var rot := Basis(Vector3.FORWARD, sx * ang)
		bt.box(m, Vector3(sl + 0.1, thick, L), Transform3D(bs * rot, origin + bs * mid), 0.05)
	bt.box(m, Vector3(0.5, 0.3, L + 0.1), Transform3D(bs, origin + bs * Vector3(0, rise + 0.02, 0)), 0.1)
	if collide:
		var cs := ConvexPolygonShape3D.new()
		cs.points = PackedVector3Array([
			Vector3(-hw, -0.1, -L * 0.5), Vector3(hw, -0.1, -L * 0.5), Vector3(0, rise, -L * 0.5),
			Vector3(-hw, -0.1, L * 0.5), Vector3(hw, -0.1, L * 0.5), Vector3(0, rise, L * 0.5)])
		I._add_shape(cs, Transform3D(bs, origin))


# ---------- Cột, nền, bậc ----------

## Cột tròn trên chân tảng đá. p = chân cột (mặt nền).
static func column(I: Island, bt: GeoKit.Batch, p: Vector3, h: float, r: float, m: Material, collide := true) -> void:
	bt.cyl(m, p, p + Vector3(0, h, 0), r, r * 0.88, 12, true)
	bt.cyl(mat("stone"), p - Vector3(0, 0.1, 0), p + Vector3(0, 0.16, 0), r * 1.75, r * 1.5, 10, true)
	if collide:
		I._collide_cyl(p - Vector3(0, 0.1, 0), r * 1.2, h + 0.1)


## Nền đá cao ht (mặt nền ở base.y + ht), bậc thềm ở mặt trước (+Z cục bộ) rộng sw; va chạm bậc là dốc thoải.
static func platform(I: Island, bt: GeoKit.Batch, base: Vector3, yaw: float, W: float, D: float, ht: float, m: Material, sw := 0.0) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var size := Vector3(W, ht + 0.8, D)
	var mid := base + Vector3(0, (ht - 0.8) * 0.5, 0)
	bt.box(m, size, Transform3D(bs, mid), 0.05)
	I._collide_box(mid, size, yaw)
	# Gờ đá viền mặt nền.
	bt.box(mat("stone_wall"), Vector3(W + 0.12, 0.16, D + 0.12), Transform3D(bs, base + Vector3(0, ht - 0.07, 0)), 0.03)
	if sw > 0.0 and ht > 0.12:
		steps(I, bt, base + bs * Vector3(0, 0, D * 0.5), yaw, sw, ht, m)


## Bậc lên cao ht từ mép p (chân bậc trên cùng) đi ra +Z cục bộ. Hình là bậc, va chạm là dốc.
static func steps(I: Island, bt: GeoKit.Batch, p: Vector3, yaw: float, sw: float, ht: float, m: Material) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var n := maxi(1, int(ceil(ht / 0.17)))
	var rh := ht / n
	var dep := 0.38
	for k in n:
		var top := ht - rh * k
		var z := dep * (k + 0.5)
		bt.box(m, Vector3(sw, top + 0.5, dep + 0.02), Transform3D(bs, p + bs * Vector3(0, (top - 0.5) * 0.5, z)), 0.03)
	# Bậc ngoài cùng cao rh; dốc va chạm từ mặt đất (+0.02) lên mép nền.
	var run := dep * n
	var cs := ConvexPolygonShape3D.new()
	cs.points = PackedVector3Array([
		Vector3(-sw * 0.5, -0.3, 0), Vector3(sw * 0.5, -0.3, 0), Vector3(-sw * 0.5, ht, 0), Vector3(sw * 0.5, ht, 0),
		Vector3(-sw * 0.5, -0.3, run + 0.05), Vector3(sw * 0.5, -0.3, run + 0.05), Vector3(-sw * 0.5, 0.02, run + 0.05), Vector3(sw * 0.5, 0.02, run + 0.05)])
	I._add_shape(cs, Transform3D(bs, p))


## Sàn đá lát (tấm mỏng nhô 13 cm, không va chạm: chân đi trên nền đất ngay dưới).
static func paving(bt: GeoKit.Batch, I: Island, c: Vector2, yaw: float, W: float, D: float, cell := 4.0) -> void:
	var fx := Vector2(cos(yaw), -sin(yaw))
	var fz := Vector2(sin(yaw), cos(yaw))
	var nx := maxi(1, int(ceil(W / cell)))
	var nz := maxi(1, int(ceil(D / cell)))
	var m := mat("paving")
	for i in nx:
		for j in nz:
			var q := c + fx * (-W * 0.5 + (i + 0.5) * W / nx) + fz * (-D * 0.5 + (j + 0.5) * D / nz)
			var y := I.height_local(q.x, q.y)
			bt.box(m, Vector3(W / nx - 0.06, 0.3, D / nz - 0.06), Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, y - 0.02, q.y)), 0.04)


# ---------- Chum, vại, bình ----------

const JAR_PROFILES := {
	"chum": [[0.0, 0.0], [0.24, 0.0], [0.24, 0.0], [0.36, 0.12], [0.46, 0.36], [0.47, 0.52], [0.42, 0.7], [0.33, 0.82], [0.27, 0.88], [0.27, 0.92],
		[0.31, 0.95], [0.31, 0.99], [0.25, 0.99], [0.24, 0.96], [0.24, 0.8], [0.0, 0.8]],
	"vai": [[0.0, 0.0], [0.21, 0.0], [0.21, 0.0], [0.3, 0.14], [0.36, 0.45], [0.36, 0.78], [0.33, 0.96], [0.36, 1.0], [0.36, 1.04], [0.31, 1.04],
		[0.3, 1.0], [0.3, 0.86], [0.0, 0.86]],
	"binh": [[0.0, 0.0], [0.13, 0.0], [0.13, 0.0], [0.21, 0.08], [0.26, 0.22], [0.23, 0.38], [0.13, 0.5], [0.075, 0.6], [0.075, 0.7], [0.11, 0.76],
		[0.11, 0.79], [0.06, 0.79], [0.06, 0.7], [0.0, 0.7]],
	"ang": [[0.0, 0.0], [0.28, 0.0], [0.28, 0.0], [0.42, 0.1], [0.5, 0.27], [0.54, 0.32], [0.54, 0.36], [0.47, 0.36], [0.44, 0.3], [0.3, 0.13], [0.0, 0.13]],
	"lid": [[0.0, 0.0], [0.33, 0.0], [0.33, 0.0], [0.31, 0.05], [0.18, 0.12], [0.07, 0.14], [0.07, 0.2], [0.0, 0.2]],
}


## Chum / vại / bình tiện tròn, có quai nhỏ trên vai (chum, vại). Cao ~1 m ở cỡ 1.
static func jar_arrays(kind: String) -> Array:
	var key := "jar_" + kind
	if _cache.has(key):
		return _cache[key]
	var prof: Array = []
	for p: Array in JAR_PROFILES[kind]:
		prof.append(Vector2(float(p[0]), float(p[1])))
	var body: Array = lathe(key + "_body", prof, 14 if kind != "binh" else 10)
	var g := Geo.new()
	g.add(body, Transform3D.IDENTITY)
	if kind == "chum" or kind == "vai":
		# Bốn quai tai (vòng nhỏ) trên vai.
		var yq := 0.74 if kind == "chum" else 0.84
		var rq := 0.40 if kind == "chum" else 0.355
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			var d := Vector3(cos(a), 0, sin(a))
			var tg := Vector3(-d.z, 0, d.x)
			var c := d * rq + Vector3(0, yq, 0)
			var pts: Array = []
			for i in 6:
				var th := PI * i / 5.0
				pts.append(c + tg * (cos(th) * 0.07) + d * (sin(th) * 0.06))
			for i in 5:
				g.tube(pts[i], pts[i + 1], 0.022, 0.022, 5)
	var out := g.arr()
	_cache[key] = out
	return out


static func jar(bt: GeoKit.Batch, kind: String, glaze: String, p: Vector3, yaw: float, s := 1.0) -> void:
	put(bt, mat(glaze), jar_arrays(kind), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p))


# ---------- Củi ----------

static func log_arrays() -> Array:
	if _cache.has("log"):
		return _cache["log"]
	var g := Geo.new()
	var prof: Array = []
	for i in 8:
		var a := TAU * i / 7.0
		prof.append(Vector2(cos(a), sin(a)) * (0.5 + 0.08 * sin(a * 3.0)))
	g.prism(prof, Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), true)
	var out := g.arr()
	_cache["log"] = out
	return out


## Đống củi chẻ xếp thành khối giữa hai cặp cọc: dài L (theo hướng yaw), cao layers lớp.
static func woodpile(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float, L: float, depth: float, layers: int, rng: RandomNumberGenerator) -> void:
	I.tag("woodpile")
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_min(I, at, yaw, depth, L)
	var base := Vector3(at.x, y, at.y)
	# Củi chẻ: phần lớn thấy vỏ nâu, vài khúc lộ mặt gỗ chẻ sáng (trước toàn wood_old xám, nhìn như đá).
	var bark := Island._nature_mat("woodBark")
	var split := Island._nature_mat("wood") if Island.NATURE_MATS.has("wood") else mat("wood")
	var la := log_arrays()
	var nrow := maxi(2, int(L / 0.22))
	for ly in layers:
		for k in nrow:
			if ly == layers - 1 and rng.randf() < 0.3:
				continue
			var z := -L * 0.5 + (k + 0.5) * L / nrow
			var rr := rng.randf_range(0.085, 0.12)
			var q := base + bs * Vector3(rng.randf_range(-0.08, 0.08), 0.1 + ly * 0.2, z)
			put(bt, split if rng.randf() < 0.3 else bark, la, Transform3D(bs * Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.08, 0.08)).scaled(Vector3(depth * rng.randf_range(0.9, 1.05), rr * 2.0, rr * 2.0)), q))
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			var pp := base + bs * Vector3(sx * depth * 0.42, 0, sz * (L * 0.5 + 0.08))
			bt.cyl(mat("wood_dark"), pp - Vector3(0, 0.2, 0), pp + Vector3(0, layers * 0.2 + 0.35, 0), 0.06, 0.05, 6, true)
	I._collide_box(base + Vector3(0, layers * 0.1 + 0.05, 0), Vector3(depth, layers * 0.2 + 0.1, L + 0.2), yaw)


# ---------- Lò gốm ----------

## Lò rồng: thân vòm gạch dài nằm theo dốc (lên dần về phía dir), lỗ tiếp củi dọc hai bên, cửa lò đầu dưới,
## ống khói đầu trên, mái tranh từng bậc trên cột gỗ, nền đắp đất chỗ đất trũng. Trả về [điểm đầu, điểm cuối].
static func dragon_kiln(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, start: Vector2, dir: Vector2, nseg: int, rng: RandomNumberGenerator) -> Dictionary:
	I.tag("dragon_kiln")
	var Ls := 2.4
	var yaw := atan2(dir.x, dir.y)
	var bs := Basis(Vector3.UP, yaw)
	var brick := mat("brick_kiln")
	var soot := mat("soot")
	var hole := mat("hole")
	var arch: Array = [Vector2(-1.7, -0.4), Vector2(-1.7, 0.85), Vector2(-1.58, 1.45), Vector2(-1.2, 2.0), Vector2(-0.62, 2.34), Vector2(0.0, 2.45),
		Vector2(0.62, 2.34), Vector2(1.2, 2.0), Vector2(1.58, 1.45), Vector2(1.7, 0.85), Vector2(1.7, -0.4)]
	var rib: Array = []
	for p: Vector2 in arch:
		rib.append(Vector2(p.x * 1.06, p.y * 1.04 + (0.0 if p.y < 0.0 else 0.04)))
	# Cao độ chân lò từng đốt: dốc 12–24 %, không thấp hơn mặt đất quá 0,2 m.
	var y0 := I.height_local(start.x, start.y)
	var bases: Array = [y0]
	for i in nseg:
		var q := start + dir * (Ls * (i + 1))
		var want := maxf(I.height_local(q.x, q.y) - 0.25, float(bases[i]) + Ls * 0.12)
		bases.append(minf(want, float(bases[i]) + Ls * 0.24))
	var body := Geo.new()
	var ribs := Geo.new()
	for i in nseg:
		var a2 := start + dir * (Ls * i)
		var b2 := start + dir * (Ls * (i + 1))
		var ya: float = bases[i]
		var yb: float = bases[i + 1]
		var A := Vector3(a2.x, ya, a2.y)
		var B := Vector3(b2.x, yb, b2.y)
		body.prism(arch, A - (B - A) * 0.02, B + (B - A) * 0.02, false)
		# Đai gạch nổi giữa các đốt.
		var mid := A.lerp(B, 0.02)
		ribs.prism(rib, mid - (B - A).normalized() * 0.18, mid + (B - A).normalized() * 0.18, true)
		var pitch := atan2(yb - ya, Ls)
		var xf := Transform3D(bs * Basis(Vector3.RIGHT, -pitch), (A + B) * 0.5)
		# Lỗ tiếp củi hai bên (mỗi đốt một cặp) có gờ gạch.
		for sx: float in [-1.0, 1.0]:
			var hp := xf * Vector3(sx * 1.72, 1.05, 0.0)
			bt.box(brick, Vector3(0.12, 0.62, 0.62), Transform3D(xf.basis, hp), 0.03)
			bt.box(hole, Vector3(0.06, 0.32, 0.32), Transform3D(xf.basis, xf * Vector3(sx * 1.79, 1.05, 0.0)), 0.01)
			# Vệt khói ám trên lỗ.
			bt.box(soot, Vector3(0.04, 0.5, 0.5), Transform3D(xf.basis * Basis(Vector3.FORWARD, sx * 0.35), xf * Vector3(sx * 1.66, 1.58, 0.0)), 0.01)
		# Va chạm thân (hộp nghiêng theo dốc).
		var shp := BoxShape3D.new()
		shp.size = Vector3(3.4, 2.5, Ls + 0.05)
		I._add_shape(shp, Transform3D(xf.basis, xf * Vector3(0, 1.0, 0)))
		# Nền đắp đất nơi đất thấp hơn chân lò.
		var gm := minf(I.height_local(a2.x, a2.y), I.height_local(b2.x, b2.y))
		if minf(ya, yb) - gm > 0.12:
			var top := minf(ya, yb) + 0.05
			var bot := gm - 0.4
			var em := Vector3((a2.x + b2.x) * 0.5, (top + bot) * 0.5, (a2.y + b2.y) * 0.5)
			bt.box(mat("earth"), Vector3(4.4, top - bot, Ls + 0.1), Transform3D(bs, em), 0.25)
			I._collide_box(em, Vector3(4.4, top - bot, Ls + 0.1), yaw)
	put(bt, brick, body.arr(), Transform3D.IDENTITY)
	put(bt, brick, ribs.arr(), Transform3D.IDENTITY)
	# Cửa lò (bầu đốt) đầu dưới: mặt gạch, miệng lò tối, tro.
	var S := Vector3(start.x, y0, start.y)
	var fd := bs * Vector3(0, 0, -1)
	var fc := S + fd * 0.55
	bt.box(brick, Vector3(4.0, 3.0, 1.2), Transform3D(bs, fc + Vector3(0, 1.1, 0)), 0.05)
	I._collide_box(fc + Vector3(0, 1.1, 0), Vector3(4.0, 3.0, 1.2), yaw)
	bt.box(hole, Vector3(1.1, 1.1, 0.06), Transform3D(bs, fc + Vector3(0, 0.65, 0) + fd * 0.6), 0.01)
	bt.cyl(hole, fc + Vector3(0, 1.2, 0) + fd * 0.6, fc + Vector3(0, 1.2, 0) + fd * 0.64, 0.55, 0.55, 12, true)
	bt.box(soot, Vector3(1.9, 1.2, 0.04), Transform3D(bs, fc + Vector3(0, 2.05, 0) + fd * 0.61), 0.01)
	bt.cyl(mat("stone"), fc + fd * 1.6 - Vector3(0, 0.2, 0), fc + fd * 1.6 + Vector3(0, 0.06, 0), 1.0, 1.1, 10, true)
	bt.cyl(mat("soot"), fc + fd * 1.6 + Vector3(0, 0.06, 0), fc + fd * 1.6 + Vector3(0, 0.1, 0), 0.8, 0.8, 10, true)
	# Ống khói đầu trên.
	var E2 := start + dir * (Ls * nseg)
	var ye: float = bases[nseg]
	var E := Vector3(E2.x, ye, E2.y) + bs * Vector3(0, 0, 0.9)
	bt.box(brick, Vector3(3.6, 2.9, 1.8), Transform3D(bs, E + Vector3(0, 1.05, 0)), 0.05)
	I._collide_box(E + Vector3(0, 1.05, 0), Vector3(3.6, 2.9, 1.8), yaw)
	var ch := E + bs * Vector3(0, 0, 0.2)
	put(bt, brick, lathe("kiln_chimney", [Vector2(0, 2.4), Vector2(1.0, 2.4), Vector2(1.0, 2.4), Vector2(0.95, 5.0), Vector2(0.75, 8.6), Vector2(0.75, 8.6), Vector2(0.86, 8.7),
		Vector2(0.86, 9.0), Vector2(0.6, 9.0), Vector2(0.6, 8.7), Vector2(0.0, 8.7)], 4), Transform3D(bs * Basis(Vector3.UP, PI * 0.25), ch))
	bt.box(soot, Vector3(1.24, 0.8, 1.24), Transform3D(bs, ch + Vector3(0, 8.35, 0)), 0.02)
	I._collide_box(ch + Vector3(0, 5.6, 0), Vector3(1.5, 6.6, 1.5), yaw)
	# Mái tranh trên cột, từng bậc 3 đốt.
	var nchunk := int(ceil(nseg / 3.0))
	for ci in nchunk:
		var i0 := ci * 3
		var i1 := mini(i0 + 3, nseg)
		var a3 := start + dir * (Ls * i0)
		var b3 := start + dir * (Ls * i1)
		var cm := (a3 + b3) * 0.5
		var yr := maxf(float(bases[i0]), float(bases[i1])) + 3.15
		var Lc := Ls * (i1 - i0) + 0.6
		gable_roof(I, bt, mat("thatch"), Vector3(cm.x, yr, cm.y), yaw, 7.0, Lc, 1.55, 0.24, true)
		for t in [0.0, 1.0]:
			var pp := a3.lerp(b3, t)
			for sx: float in [-1.0, 1.0]:
				var q3 := pp + Vector2(bs.x.x, bs.x.z) * sx * 2.9
				var gy := I.height_local(q3.x, q3.y)
				bt.cyl(mat("wood_dark"), Vector3(q3.x, gy - 0.2, q3.y), Vector3(q3.x, yr + 0.15, q3.y), 0.11, 0.1, 7, true)
				I._collide_cyl(Vector3(q3.x, gy - 0.2, q3.y), 0.14, yr - gy + 0.3)
			# Xà ngang đỡ mái.
			var l3 := pp - Vector2(bs.x.x, bs.x.z) * 3.0
			var r3 := pp + Vector2(bs.x.x, bs.x.z) * 3.0
			bt.beam(mat("wood_dark"), Vector3(l3.x, yr + 0.05, l3.y), Vector3(r3.x, yr + 0.05, r3.y), 0.14, 0.18, 0.02)
	return {"start": S, "end": E, "bases": bases}


## Lò bầu (lò tròn): thân gạch hình củ, vòm thu lên ống khói, cửa lò vòm, nền đá.
static func round_kiln(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2) -> void:
	I.tag("round_kiln")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_min(I, at, yaw, 6.0, 6.0)
	var base := Vector3(at.x, y, at.y)
	var brick := mat("brick_kiln")
	put(bt, mat("stone"), lathe("rk_base", [Vector2(0, -0.4), Vector2(3.35, -0.4), Vector2(3.35, -0.4), Vector2(3.35, 0.45), Vector2(3.35, 0.45), Vector2(0, 0.45)], 18), Transform3D(bs, base))
	put(bt, brick, lathe("rk_body", [Vector2(2.95, 0.4), Vector2(2.95, 1.4), Vector2(2.82, 2.2), Vector2(2.48, 2.95), Vector2(1.9, 3.6), Vector2(1.2, 4.05),
		Vector2(0.78, 4.25), Vector2(0.78, 4.25), Vector2(0.72, 6.3), Vector2(0.72, 6.3), Vector2(0.84, 6.4), Vector2(0.84, 6.62), Vector2(0.56, 6.62), Vector2(0.56, 6.4), Vector2(0, 6.4)], 18), Transform3D(bs, base))
	# Đai sắt ôm thân.
	bt.cyl(mat("iron"), base + Vector3(0, 1.7, 0), base + Vector3(0, 1.82, 0), 2.98, 2.98, 18, false)
	bt.cyl(mat("soot"), base + Vector3(0, 6.2, 0), base + Vector3(0, 6.41, 0), 0.745, 0.745, 12, false)
	# Cửa lò.
	var fd := bs * Vector3(0, 0, 1)
	var dc := base + fd * 2.9
	bt.box(brick, Vector3(1.7, 2.1, 0.5), Transform3D(bs, dc + Vector3(0, 1.4, 0) + fd * 0.1), 0.04)
	bt.box(mat("hole"), Vector3(0.95, 1.15, 0.06), Transform3D(bs, dc + Vector3(0, 1.0, 0) + fd * 0.37), 0.01)
	bt.cyl(mat("hole"), dc + Vector3(0, 1.57, 0) + fd * 0.37, dc + Vector3(0, 1.57, 0) + fd * 0.40, 0.475, 0.475, 12, true)
	bt.box(mat("soot"), Vector3(1.2, 0.8, 0.04), Transform3D(bs, dc + Vector3(0, 2.3, 0) + fd * 0.36), 0.01)
	# Lỗ dòm lửa quanh thân.
	for k in 5:
		var a := TAU * (k + 0.5) / 5.0
		var d := bs * Vector3(sin(a), 0, cos(a))
		bt.box(mat("hole"), Vector3(0.24, 0.24, 0.1), Transform3D(Basis(Vector3.UP, yaw + a), base + d * 2.86 + Vector3(0, 2.25, 0)), 0.01)
	I._collide_cyl(base - Vector3(0, 0.4, 0), 3.0, 3.4)
	I._collide_cyl(base + Vector3(0, 2.9, 0), 1.9, 1.4)
	I._collide_cyl(base + Vector3(0, 4.2, 0), 0.8, 2.4)
	I._collide_box(dc + Vector3(0, 1.4, 0) + fd * 0.1, Vector3(1.7, 2.1, 0.5), yaw)


## Giá phơi gốm hai tầng (cọc + hai tấm ván), bày chum / bình / ang.
static func drying_rack(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, yaw: float, L: float, rng: RandomNumberGenerator) -> void:
	I.tag("drying_rack")
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, 1.2, L)
	var base := Vector3(at.x, y, at.y)
	var n := int(L / 2.2) + 1
	for k in n:
		var z := -L * 0.5 + k * L / (n - 1)
		for sx: float in [-1.0, 1.0]:
			var pp := base + bs * Vector3(sx * 0.5, 0, z)
			bt.box(mat("wood_dark"), Vector3(0.1, 1.95, 0.1), Transform3D(bs, pp + Vector3(0, 0.9, 0)), 0.01)
	var glazes := ["glaze_brown", "glaze_celadon", "glaze_blue", "glaze_cream", "terracotta", "terracotta"]
	for tier in 2:
		var ty := 0.55 + tier * 0.85
		bt.box(mat("wood"), Vector3(1.15, 0.06, L + 0.3), Transform3D(bs, base + Vector3(0, ty, 0)), 0.01)
		var z2 := -L * 0.5 + 0.35
		while z2 < L * 0.5 - 0.3:
			var kind: String = ["binh", "binh", "ang", "vai"][rng.randi() % 4] if tier == 1 else ["vai", "binh", "chum"][rng.randi() % 3]
			var s := 0.55 if kind in ["vai", "chum"] else 0.85
			if kind == "ang":
				s = 0.6
			var glz: String = glazes[rng.randi() % glazes.size()]
			for sx2: float in [-0.24, 0.24]:
				if kind in ["vai", "chum"] and sx2 > 0.0:
					continue
				var px := 0.0 if kind in ["vai", "chum"] else sx2
				jar(small, kind, glz, base + bs * Vector3(px, ty + 0.03, z2), rng.randf() * TAU, s)
			z2 += 0.62 if kind in ["vai", "chum"] else 0.5
	I._collide_box(base + Vector3(0, 0.95, 0), Vector3(1.2, 1.9, L + 0.3), yaw)


## Hố đất sét: bờ đất đắp vòng quanh, lòng hố đất sét ướt, vũng nước, các bánh đất xếp chồng.
static func clay_pit(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	I.tag("clay_pit")
	var y := ground_min(I, at, 0.0, r * 2.0, r * 2.0)
	var base := Vector3(at.x, y, at.y)
	put(bt, mat("earth"), lathe("pit_rim_%.1f" % r, [Vector2(r - 0.3, 0.06), Vector2(r + 0.2, 0.5), Vector2(r + 0.9, 0.42), Vector2(r + 1.7, -0.3)], 18), Transform3D(Basis(), base))
	put(bt, mat("clay"), lathe("pit_floor_%.1f" % r, [Vector2(0, 0.05), Vector2(r - 0.2, 0.05), Vector2(r - 0.2, 0.05), Vector2(r - 0.28, 0.1)], 18), Transform3D(Basis(), base))
	bt.cyl(mat("water"), base + Vector3(r * 0.25, 0.06, -r * 0.2), base + Vector3(r * 0.25, 0.08, -r * 0.2), r * 0.35, r * 0.35, 12, true)
	for k in 10:
		var a := TAU * k / 10.0
		var q := Vector2(cos(a), sin(a)) * (r + 0.35)
		var seg := TAU * (r + 0.35) / 10.0
		I._collide_box(base + Vector3(q.x, 0.15, q.y), Vector3(0.9, 0.6, seg + 0.1), atan2(-q.y, q.x) + PI * 0.5 + PI * 0.5)
	# Bánh đất sét xếp chồng cạnh hố.
	var st := base + Vector3(r + 2.6, 0, 0.6)
	for i in 9:
		var q2 := st + Vector3((i % 3) * 0.42, 0.13 + int(i / 3) * 0.24, 0.0)
		bt.box(mat("clay"), Vector3(0.38, 0.24, 0.5), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), q2), 0.06)
	I._collide_box(st + Vector3(0.42, 0.36, 0), Vector3(1.3, 0.72, 0.6), 0.0)


# ---------- Đình, chùa, tam quan, cây đa ----------

## Đình làng: nền đá cao có bậc thềm, ba hàng cột lim lớn, hiên trước để trống, vách ván hậu + hai hồi, cửa bức
## bàn, mái ngói bốn mái rất lớn đầu đao vểnh, bờ nóc lưỡng long chầu nguyệt. W = mặt tiền (dọc fx), D = sâu.
static func dinh(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W: float, D: float, col_h: float, bays := 5) -> float:
	I.tag("dinh")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, W + 3.0, D + 3.0)
	var ph := 0.75
	var base := Vector3(at.x, y, at.y)
	platform(I, bt, base, yaw, W + 3.4, D + 3.4, ph, mat("stone"), W * 0.55)
	var fl := base + Vector3(0, ph, 0)
	var colm := mat("lacquer")
	var rows := [-D * 0.5, -D / 6.0, D / 6.0, D * 0.5]
	for ix in bays + 1:
		var lx := -W * 0.5 + W * ix / bays
		for iz in rows.size():
			var lz: float = rows[iz]
			var inner := iz == 1 or iz == 2
			var hh := col_h + (1.3 if inner and ix > 0 and ix < bays else 0.0)
			column(I, bt, fl + bs * Vector3(lx, 0, lz), hh, 0.3 if inner else 0.24, colm)
		# Xà ngang theo chiều sâu.
		bt.box(mat("wood_dark"), Vector3(0.24, 0.34, D + 0.6), Transform3D(bs, fl + bs * Vector3(lx, col_h - 0.1, 0)), 0.03)
	for lz2: float in rows:
		bt.box(mat("wood_dark"), Vector3(W + 0.6, 0.32, 0.24), Transform3D(bs, fl + bs * Vector3(0, col_h - 0.1, lz2)), 0.03)
	# Vách ván: hậu và hai hồi (hiên trước để trống); cửa bức bàn ở hàng cột trong phía trước.
	var wz0 := -D * 0.5
	var wz1 := D / 6.0
	var plank := mat("wood_old")
	bt.box(plank, Vector3(W, col_h - 0.4, 0.14), Transform3D(bs, fl + bs * Vector3(0, (col_h - 0.4) * 0.5, wz0)), 0.02)
	for sx: float in [-1.0, 1.0]:
		bt.box(plank, Vector3(0.14, col_h - 0.4, wz1 - wz0), Transform3D(bs, fl + bs * Vector3(sx * W * 0.5, (col_h - 0.4) * 0.5, (wz0 + wz1) * 0.5)), 0.02)
	var nd := bays * 2
	for k in nd:
		var dx := -W * 0.5 + (k + 0.5) * W / nd
		bt.box(mat("wood_dark"), Vector3(W / nd - 0.1, col_h - 0.5, 0.1), Transform3D(bs, fl + bs * Vector3(dx, (col_h - 0.5) * 0.5 + 0.05, wz1)), 0.01)
		# Song cửa (nan dọc) phía trên.
		bt.box(mat("lacquer"), Vector3(W / nd - 0.3, 0.7, 0.04), Transform3D(bs, fl + bs * Vector3(dx, col_h - 1.05, wz1 + 0.07)), 0.0)
	bt.box(mat("hole"), Vector3(W - 0.3, col_h - 0.45, wz1 - wz0 - 0.3), Transform3D(bs, fl + bs * Vector3(0, (col_h - 0.45) * 0.5, (wz0 + wz1) * 0.5)), 0.0)
	I._collide_box(fl + bs * Vector3(0, col_h * 0.5, (wz0 + wz1) * 0.5), Vector3(W + 0.2, col_h, wz1 - wz0 + 0.2), yaw)
	# Hoành phi trên hiên.
	bt.box(mat("lacquer"), Vector3(3.2, 0.8, 0.1), Transform3D(bs, fl + bs * Vector3(0, col_h - 0.75, D * 0.5 + 0.18)), 0.02)
	bt.box(mat("gold"), Vector3(2.9, 0.55, 0.06), Transform3D(bs, fl + bs * Vector3(0, col_h - 0.75, D * 0.5 + 0.24)), 0.01)
	var rise := (minf(W, D) * 0.5 + 2.4) * 0.62
	curved_roof(I, bt, fl + Vector3(0, col_h - 0.25, 0), yaw, W, D, rise, 2.4, 1.15, 0.85, {"dragons": true})
	return y


## Chùa hai tầng mái tám mái: tầng dưới cột đỏ quanh, tường vàng có cửa, mái cong bốn góc; tầng trên nhỏ hơn mọc
## lên từ giữa mái dưới, mái chóp vuông đầu đao, hồ lô trên chóp. Trả về cao độ nền.
static func pagoda(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W := 9.0) -> float:
	I.tag("pagoda")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, W + 3.0, W + 3.0)
	var ph := 0.6
	var base := Vector3(at.x, y, at.y)
	platform(I, bt, base, yaw, W + 3.2, W + 3.2, ph, mat("stone"), 3.6)
	var fl := base + Vector3(0, ph, 0)
	var col_h := 3.3
	var n := 4
	for ix in n:
		for iz in n:
			if ix != 0 and ix != n - 1 and iz != 0 and iz != n - 1:
				continue
			var lx := -W * 0.5 + W * ix / (n - 1)
			var lz := -W * 0.5 + W * iz / (n - 1)
			column(I, bt, fl + bs * Vector3(lx, 0, lz), col_h, 0.2, mat("lacquer"))
	for s4 in 4:
		var rb := Basis(Vector3.UP, yaw + s4 * PI * 0.5)
		bt.box(mat("wood_dark"), Vector3(W + 0.5, 0.3, 0.24), Transform3D(rb, fl + rb * Vector3(0, col_h - 0.1, W * 0.5)), 0.03)
	# Tường trong: vàng, cửa gỗ ba gian mặt trước, cửa sổ tròn hai hồi.
	var iw := W - 2.2
	bt.box(mat("plaster_ochre"), Vector3(iw, col_h - 0.2, iw), Transform3D(bs, fl + Vector3(0, (col_h - 0.2) * 0.5, 0)), 0.04)
	I._collide_box(fl + Vector3(0, col_h * 0.5, 0), Vector3(iw + 0.1, col_h, iw + 0.1), yaw)
	for k in 3:
		var dx := (k - 1) * iw / 3.2
		var dh := 2.3 if k == 1 else 1.9
		bt.box(mat("lacquer"), Vector3(1.4, dh + 0.2, 0.08), Transform3D(bs, fl + bs * Vector3(dx, (dh + 0.2) * 0.5, iw * 0.5 + 0.03)), 0.01)
		bt.box(mat("wood_dark"), Vector3(1.1, dh, 0.06), Transform3D(bs, fl + bs * Vector3(dx, dh * 0.5 + 0.05, iw * 0.5 + 0.07)), 0.01)
	for sx: float in [-1.0, 1.0]:
		var wp := fl + bs * Vector3(sx * (iw * 0.5 + 0.02), 1.8, 0)
		bt.cyl(mat("lacquer"), wp, wp + bs.x * sx * 0.08, 0.6, 0.6, 14, true)
		bt.cyl(mat("hole"), wp, wp + bs.x * sx * 0.1, 0.42, 0.42, 14, true)
	# Mái dưới (không bờ nóc: tầng trên mọc lên giữa).
	var roof_y := fl.y + col_h - 0.2
	curved_roof(I, bt, Vector3(fl.x, roof_y, fl.z), yaw, W, W, 2.5, 1.5, 0.75, 0.6, {"ridge": false})
	# Tầng trên.
	var uw := W * 0.48
	var u0 := roof_y + 0.6
	var uh := 2.9
	bt.box(mat("plaster_ochre"), Vector3(uw, uh, uw), Transform3D(bs, Vector3(fl.x, u0 + uh * 0.5, fl.z)), 0.04)
	I._collide_box(Vector3(fl.x, u0 + uh * 0.5, fl.z), Vector3(uw, uh, uw), yaw)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var cp := Vector3(fl.x, u0, fl.z) + bs * Vector3(cx * (uw * 0.5 + 0.05), 0, cz * (uw * 0.5 + 0.05))
			bt.cyl(mat("lacquer"), cp, cp + Vector3(0, uh, 0), 0.16, 0.15, 10, true)
	for s5 in 4:
		var rb2 := Basis(Vector3.UP, yaw + s5 * PI * 0.5)
		var wc := Vector3(fl.x, u0 + uh - 1.3, fl.z) + rb2 * Vector3(0, 0, uw * 0.5 + 0.02)
		bt.box(mat("lacquer"), Vector3(1.6, 1.0, 0.06), Transform3D(rb2, wc), 0.01)
		bt.box(mat("hole"), Vector3(1.3, 0.75, 0.05), Transform3D(rb2, wc + rb2 * Vector3(0, 0, 0.03)), 0.0)
		bt.box(mat("wood_dark"), Vector3(uw + 0.4, 0.26, 0.22), Transform3D(rb2, Vector3(fl.x, u0 + uh - 0.1, fl.z) + rb2 * Vector3(0, 0, uw * 0.5 + 0.06)), 0.02)
	# Hoành phi tầng trên mặt trước.
	var hp := Vector3(fl.x, u0 + 0.75, fl.z) + bs * Vector3(0, 0, uw * 0.5 + 0.06)
	bt.box(mat("lacquer"), Vector3(1.9, 0.6, 0.08), Transform3D(bs, hp), 0.02)
	bt.box(mat("gold"), Vector3(1.6, 0.4, 0.05), Transform3D(bs, hp + bs * Vector3(0, 0, 0.04)), 0.01)
	curved_roof(I, bt, Vector3(fl.x, u0 + uh - 0.15, fl.z), yaw, uw, uw, 2.4, 1.35, 0.75, 0.55, {"finial": true})
	return y


## Cổng tam quan: bốn trụ gạch trát vàng có đầu trụ, gian giữa cao mái cong, hai gian bên thấp; tường bao hai bên.
static func tam_quan(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, wing := 6.0) -> float:
	I.tag("tam_quan")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, 11.0, 2.0)
	var base := Vector3(at.x, y, at.y)
	var pil := mat("plaster_ochre")
	paving(bt, I, at, yaw, 11.5, 3.0, 2.9)
	for e: Array in [[-1.95, 4.4], [1.95, 4.4], [-4.75, 3.4], [4.75, 3.4]]:
		var px: float = e[0]
		var ht: float = e[1]
		var pc := base + bs * Vector3(px, 0, 0)
		bt.box(mat("stone"), Vector3(1.05, 0.4, 1.05), Transform3D(bs, pc + Vector3(0, 0.0, 0)), 0.03)
		bt.box(pil, Vector3(0.82, ht, 0.82), Transform3D(bs, pc + Vector3(0, ht * 0.5, 0)), 0.04)
		bt.box(mat("ridge"), Vector3(1.0, 0.22, 1.0), Transform3D(bs, pc + Vector3(0, ht + 0.1, 0)), 0.03)
		I._collide_box(pc + Vector3(0, ht * 0.5, 0), Vector3(0.85, ht, 0.85), yaw)
	# Xà và mái gian giữa / hai gian bên.
	bt.box(mat("wood_dark"), Vector3(4.8, 0.36, 0.5), Transform3D(bs, base + Vector3(0, 4.0, 0)), 0.03)
	curved_roof(I, bt, base + Vector3(0, 4.25, 0), yaw, 4.6, 1.6, 1.55, 0.75, 0.5, 0.4, {})
	for sx: float in [-1.0, 1.0]:
		var sc := base + bs * Vector3(sx * 3.35, 0, 0)
		bt.box(mat("wood_dark"), Vector3(3.0, 0.3, 0.44), Transform3D(bs, sc + Vector3(0, 3.0, 0)), 0.03)
		curved_roof(I, bt, sc + Vector3(0, 3.38, 0), yaw, 2.8, 1.3, 1.1, 0.55, 0.35, 0.28, {})
	# Bảng chữ gian giữa.
	bt.box(mat("lacquer"), Vector3(2.0, 0.6, 0.1), Transform3D(bs, base + bs * Vector3(0, 3.55, 0.27)), 0.02)
	bt.box(mat("gold"), Vector3(1.7, 0.4, 0.06), Transform3D(bs, base + bs * Vector3(0, 3.55, 0.33)), 0.01)
	# Tường bao hai bên, mũ tường ngói.
	for sx2: float in [-1.0, 1.0]:
		var w0 := at + Vector2(bs.x.x, bs.x.z) * sx2 * 5.2
		var w1 := at + Vector2(bs.x.x, bs.x.z) * sx2 * (5.2 + wing)
		low_wall(I, bt, w0, w1, 1.7, mat("plaster_ochre"), true)
	return y


## Tường thấp bám đất từng khúc, có mũ ngói (cap) nếu muốn.
static func low_wall(I: Island, bt: GeoKit.Batch, a: Vector2, b: Vector2, ht: float, m: Material, cap := false) -> void:
	I.tag("low_wall")
	var d := b - a
	var n := maxi(1, int(ceil(d.length() / 5.0)))
	var dir := d.normalized()
	var yaw := atan2(dir.x, dir.y)
	var seg := d.length() / n
	for i in n:
		var p := a + dir * (seg * (i + 0.5))
		var lo := minf(I.height_local((a + dir * seg * i).x, (a + dir * seg * i).y), I.height_local((a + dir * seg * (i + 1)).x, (a + dir * seg * (i + 1)).y))
		var top := I.height_local(p.x, p.y) + ht
		var mid := Vector3(p.x, (lo - 0.5 + top) * 0.5, p.y)
		var size := Vector3(0.5, top - lo + 0.5, seg + 0.04)
		bt.box(m, size, Transform3D(Basis(Vector3.UP, yaw), mid), 0.04)
		I._collide_box(mid, size, yaw)
		if cap:
			bt.box(mat("ridge"), Vector3(0.8, 0.14, seg + 0.06), Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, top + 0.07, p.y)), 0.03)
			bt.box(mat("ridge"), Vector3(0.36, 0.16, seg + 0.06), Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, top + 0.2, p.y)), 0.03)


## Cây đa: thân chùm nhiều gốc, rễ phụ thả xuống đất, tán lớn (model tán cây có sẵn), rễ nổi quanh gốc.
static func banyan(I: Island, bt: GeoKit.Batch, at: Vector2, s: float, rng: RandomNumberGenerator) -> void:
	I.tag("banyan")
	var y := ground_min(I, at, 0.0, 3.0, 3.0)
	var base := Vector3(at.x, y, at.y)
	var bark := mat("bark")
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		bt.cyl(bark, base + d * 0.55 * s - Vector3(0, 0.3, 0), base + d * 0.35 * s + Vector3(0, 4.6 * s, 0), 0.5 * s, 0.32 * s, 8, true)
		# Rễ nổi.
		bt.beam(bark, base + d * 0.7 * s + Vector3(0, 0.35, 0), base + d * (1.9 + rng.randf() * 0.6) * s - Vector3(0, 0.15, 0), 0.32 * s, 0.4 * s, 0.1)
	bt.cyl(bark, base - Vector3(0, 0.3, 0), base + Vector3(0, 5.4 * s, 0), 0.85 * s, 0.6 * s, 10, true)
	# Cành vươn ngang + rễ phụ.
	for k2 in 7:
		var a2 := TAU * k2 / 7.0 + 0.3
		var d2 := Vector3(cos(a2), 0, sin(a2))
		var b0 := base + Vector3(0, 4.6 * s, 0)
		var b1 := base + d2 * (4.2 + rng.randf() * 1.5) * s + Vector3(0, (5.8 + rng.randf()) * s, 0)
		bt.beam(bark, b0, b1, 0.36 * s, 0.36 * s, 0.08)
		for j in 3:
			var rp := b0.lerp(b1, 0.45 + j * 0.22) + Vector3(rng.randf_range(-0.3, 0.3), -0.1, rng.randf_range(-0.3, 0.3))
			var gy := I.height_local(rp.x, rp.z)
			bt.cyl(bark, rp, Vector3(rp.x, gy - 0.1, rp.z), 0.05 * s, 0.07 * s, 5, false)
	# Tán: nhiều cây lá thật (TreeMesh) chụm trên các cành, thay cho model khối phóng to (trông như pha lê).
	_leaf_tree(I, "tree_fat", base + Vector3(0, 1.2 * s, 0), rng.randf() * TAU, 5.2 * s)
	for k3 in 6:
		var a3 := TAU * k3 / 6.0 + 0.3 + rng.randf_range(-0.25, 0.25)
		var off := Vector3(cos(a3), 0.0, sin(a3)) * (3.4 + rng.randf() * 1.2) * s
		_leaf_tree(I, "tree_oak_dark" if k3 % 2 == 0 else "tree_default", base + off + Vector3(0, (2.2 + rng.randf()) * s, 0), rng.randf() * TAU, (3.6 + rng.randf() * 0.8) * s)
	I._collide_cyl(base - Vector3(0, 0.3, 0), 1.25 * s, 5.0 * s)


## Cây lá thật (TreeMesh) như cây trên đảo; không có bản chi tiết thì dùng model.
static func _leaf_tree(I: Island, model: String, pos: Vector3, yaw: float, sc: float) -> void:
	var mesh := TreeMesh.for_model(model)
	if mesh == null:
		I._place(Island.NATURE + model + ".glb", pos, yaw, sc)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * sc
	mi.visibility_range_end = 900.0
	I.add_child(mi)


## Chậu cây cảnh trên bệ đá.
static func bonsai(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, rng: RandomNumberGenerator) -> void:
	I.tag("bonsai")
	var y := I.height_local(at.x, at.y)
	var base := Vector3(at.x, y, at.y)
	bt.box(mat("stone"), Vector3(1.1, 0.55, 1.1), Transform3D(Basis(), base + Vector3(0, 0.22, 0)), 0.05)
	jar(small, "ang", "glaze_blue", base + Vector3(0, 0.5, 0), 0.0, 1.25)
	I._place(Island.NATURE + ["tree_small.glb", "plant_bushDetailed.glb", "tree_plateau.glb"][rng.randi() % 3], base + Vector3(0, 0.62, 0), rng.randf() * TAU, rng.randf_range(1.0, 1.4))
	I._collide_box(base + Vector3(0, 0.45, 0), Vector3(1.2, 0.9, 1.2), 0.0)


# ---------- Vọng Hải: gác chuông, nhà nguyện, đài phun, cổng thành ----------

## Chuông đồng (tiện tròn).
static func bell_arrays() -> Array:
	return lathe("bell", [Vector2(0, 0.08), Vector2(0.78, 0.08), Vector2(0.86, 0.0), Vector2(0.86, 0.0), Vector2(0.8, 0.12), Vector2(0.62, 0.45),
		Vector2(0.54, 0.95), Vector2(0.5, 1.3), Vector2(0.36, 1.45), Vector2(0.0, 1.5)], 16)


## Gác chuông: thân đá vuông có gờ, khe cửa vòm, tầng chuông bốn vòm cuốn, chuông đồng treo xà, mái chóp ngói cong.
static func bell_tower(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, H := 12.5) -> void:
	I.tag("bell_tower")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, 7.0, 7.0)
	var base := Vector3(at.x, y, at.y)
	var st := mat("stone_wall")
	bt.box(mat("stone"), Vector3(7.2, 1.6, 7.2), Transform3D(bs, base + Vector3(0, 0.0, 0)), 0.06)
	bt.box(st, Vector3(6.0, H, 6.0), Transform3D(bs, base + Vector3(0, H * 0.5, 0)), 0.06)
	I._collide_box(base + Vector3(0, H * 0.5, 0), Vector3(6.2, H + 1.0, 6.2), yaw)
	for yy: float in [H * 0.36, H * 0.7, H - 0.15]:
		bt.box(mat("stone"), Vector3(6.4, 0.32, 6.4), Transform3D(bs, base + Vector3(0, yy, 0)), 0.04)
	for s4 in 4:
		var rb := Basis(Vector3.UP, yaw + s4 * PI * 0.5)
		for lv: float in [H * 0.53, H * 0.84]:
			var wc := base + rb * Vector3(0, lv, 3.0)
			_arch_slot(bt, rb, wc, 0.55, 1.5, mat("hole"), mat("stone"))
	# Cửa vòm chân tháp.
	_arch_slot(bt, bs, base + bs * Vector3(0, 1.45, 3.0), 1.5, 2.6, mat("wood_dark"), mat("stone"))
	# Tầng chuông: bốn trụ góc, vòm cuốn mỗi mặt, lan can, sàn.
	var B := base + Vector3(0, H, 0)
	bt.box(mat("stone"), Vector3(6.2, 0.3, 6.2), Transform3D(bs, B + Vector3(0, 0.15, 0)), 0.04)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			bt.box(st, Vector3(1.15, 4.0, 1.15), Transform3D(bs, B + bs * Vector3(cx * 2.45, 2.0, cz * 2.45)), 0.05)
			I._collide_box(B + bs * Vector3(cx * 2.45, 2.0, cz * 2.45), Vector3(1.15, 4.0, 1.15), yaw)
	for s5 in 4:
		var rb2 := Basis(Vector3.UP, yaw + s5 * PI * 0.5)
		# Vòm cuốn: các viên đá xếp nửa vòng tròn.
		for k in 9:
			var th := PI * k / 8.0
			var vp := B + rb2 * Vector3(cos(th) * 1.95, 2.55 + sin(th) * 1.0, 2.45)
			bt.box(st, Vector3(0.55, 0.5, 1.0), Transform3D(rb2 * Basis(Vector3.FORWARD, th - PI * 0.5), vp), 0.03)
		bt.box(st, Vector3(4.6, 0.7, 1.0), Transform3D(rb2, B + rb2 * Vector3(0, 3.75, 2.45)), 0.04)
		bt.box(mat("stone"), Vector3(3.8, 0.9, 0.35), Transform3D(rb2, B + rb2 * Vector3(0, 0.75, 2.6)), 0.04)
	bt.box(mat("stone"), Vector3(6.5, 0.35, 6.5), Transform3D(bs, B + Vector3(0, 4.2, 0)), 0.04)
	# Xà treo + chuông.
	bt.box(mat("wood_dark"), Vector3(5.2, 0.32, 0.32), Transform3D(bs, B + Vector3(0, 3.45, 0)), 0.03)
	put(bt, mat("bronze"), bell_arrays(), Transform3D(bs, B + Vector3(0, 1.6, 0)))
	bt.cyl(mat("iron"), B + Vector3(0, 3.1, 0), B + Vector3(0, 3.3, 0), 0.12, 0.12, 6, true)
	curved_roof(I, bt, B + Vector3(0, 4.3, 0), yaw, 5.6, 5.6, 3.4, 0.75, 0.55, 0.35, {"finial": true})


## Khe cửa vòm (ô tối chữ nhật + nửa tròn trên), có viền đá. Mặt khe quay theo rb (+Z).
static func _arch_slot(bt: GeoKit.Batch, rb: Basis, c: Vector3, w: float, h: float, fill: Material, frame: Material) -> void:
	var nz := rb * Vector3(0, 0, 1)
	bt.box(frame, Vector3(w + 0.36, h + 0.2, 0.12), Transform3D(rb, c + Vector3(0, -0.05, 0) + nz * 0.04), 0.02)
	bt.cyl(frame, c + Vector3(0, h * 0.5, 0) + nz * -0.02, c + Vector3(0, h * 0.5, 0) + nz * 0.1, w * 0.5 + 0.18, w * 0.5 + 0.18, 12, true)
	bt.box(fill, Vector3(w, h, 0.06), Transform3D(rb, c + nz * 0.09), 0.0)
	bt.cyl(fill, c + Vector3(0, h * 0.5, 0) + nz * 0.06, c + Vector3(0, h * 0.5, 0) + nz * 0.12, w * 0.5, w * 0.5, 12, true)


## Nhà nguyện: thân tường vôi dày, trụ áp tường bằng đá, cửa sổ vòm cao, mặt tiền đầu hồi có cửa vòm và cửa sổ
## tròn, hậu cung bán nguyệt, mái ngói dốc. W ngang, L dài (dọc face). Trả về cao độ nền.
static func chapel(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W := 9.0, L := 16.0) -> float:
	I.tag("chapel")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, W + 2.0, L + 2.0)
	var ph := 0.5
	var base := Vector3(at.x, y, at.y)
	platform(I, bt, base, yaw, W + 2.0, L + 2.0, ph, mat("stone"), 4.4)
	var fl := base + Vector3(0, ph, 0)
	var wh := 6.4
	var wall := mat("plaster")
	bt.box(wall, Vector3(W, wh, L), Transform3D(bs, fl + Vector3(0, wh * 0.5, 0)), 0.05)
	I._collide_box(fl + Vector3(0, wh * 0.5, 0), Vector3(W + 0.1, wh, L + 0.1), yaw)
	# Chân tường đá.
	bt.box(mat("stone_wall"), Vector3(W + 0.2, 0.9, L + 0.2), Transform3D(bs, fl + Vector3(0, 0.45, 0)), 0.04)
	# Đầu hồi tam giác hai đầu (cùng dốc mái).
	var rise := W * 0.62
	var g := Geo.new()
	for sz: float in [-1.0, 1.0]:
		var nz := Vector3(0, 0, sz)
		g.tri(Vector3(-W * 0.5, wh, sz * L * 0.5), Vector3(W * 0.5, wh, sz * L * 0.5), Vector3(0, wh + rise - 0.1, sz * L * 0.5), nz, nz, nz,
			Vector2(-W * 0.25, wh * 0.5), Vector2(W * 0.25, wh * 0.5), Vector2(0, (wh + rise) * 0.5))
	put(bt, wall, g.arr(), Transform3D(bs, fl))
	# Mái dốc + diềm.
	gable_roof(I, bt, mat("roof_tile"), fl + Vector3(0, wh - 0.25, 0), yaw, W + 1.4, L + 0.9, rise + 0.38, 0.26, true)
	# Trụ áp tường hai bên + cửa sổ vòm giữa các trụ.
	var nb := 5
	for k in nb + 1:
		var z := -L * 0.5 + 0.4 + k * (L - 0.8) / nb
		for sx: float in [-1.0, 1.0]:
			bt.box(mat("stone_wall"), Vector3(0.7, 4.6, 0.9), Transform3D(bs, fl + bs * Vector3(sx * (W * 0.5 + 0.35), 2.3, z)), 0.04)
			bt.box(mat("stone_wall"), Vector3(0.45, 1.4, 0.75), Transform3D(bs * Basis(Vector3.FORWARD, sx * 0.25), fl + bs * Vector3(sx * (W * 0.5 + 0.25), 5.1, z)), 0.03)
		if k < nb:
			var zc := z + (L - 0.8) / nb * 0.5
			for sx2: float in [-1.0, 1.0]:
				var rb := Basis(Vector3.UP, yaw + sx2 * PI * 0.5)
				_arch_slot(bt, rb, fl + bs * Vector3(sx2 * (W * 0.5 - 0.02), 3.1, zc), 0.85, 2.4, mat("glass"), mat("stone"))
	# Mặt tiền: cửa vòm lớn, cửa sổ tròn trên đầu hồi, góc tường đá.
	var front := fl + bs * Vector3(0, 0, L * 0.5 - 0.02)
	_arch_slot(bt, bs, front + Vector3(0, 1.6, 0), 1.9, 3.0, mat("wood_dark"), mat("stone"))
	var rw := front + Vector3(0, wh + 1.25, 0)
	bt.cyl(mat("stone"), rw, rw + bs.z * 0.14, 1.15, 1.15, 16, true)
	bt.cyl(mat("glass"), rw, rw + bs.z * 0.2, 0.85, 0.85, 16, true)
	for k2 in 4:
		var a := PI * 0.25 * k2
		bt.box(mat("stone"), Vector3(1.7, 0.1, 0.08), Transform3D(bs * Basis(Vector3.FORWARD, a), rw + bs.z * 0.22), 0.0)
	for sx3: float in [-1.0, 1.0]:
		for q in 5:
			bt.box(mat("stone"), Vector3(0.7 if q % 2 == 0 else 0.5, 0.55, 0.7 if q % 2 == 1 else 0.5), Transform3D(bs, fl + bs * Vector3(sx3 * (W * 0.5 - 0.05), 1.2 + q * 1.1, L * 0.5 - 0.05)), 0.03)
	# Thánh giá đá đầu hồi trước... thay bằng chóp đá (không gắn biểu tượng tôn giáo cụ thể).
	put(bt, mat("stone"), lathe("chapel_finial", [Vector2(0, 0), Vector2(0.35, 0), Vector2(0.35, 0), Vector2(0.3, 0.4), Vector2(0.16, 0.5), Vector2(0.22, 0.7), Vector2(0.0, 1.4)], 8),
		Transform3D(bs, fl + bs * Vector3(0, wh + rise + 0.1, L * 0.5 + 0.1)))
	# Hậu cung bán nguyệt + mái nón.
	var ap := fl + bs * Vector3(0, 0, -L * 0.5)
	var ar := W * 0.36
	put(bt, wall, lathe("apse_%.1f" % ar, [Vector2(ar, 0), Vector2(ar, wh - 0.9)], 16), Transform3D(bs, ap))
	put(bt, mat("roof_tile"), lathe("apse_roof_%.1f" % ar, [Vector2(ar + 0.45, wh - 1.05), Vector2(ar + 0.45, wh - 1.05), Vector2(0.05, wh + 1.7), Vector2(0, wh + 1.7)], 16), Transform3D(bs, ap))
	I._collide_cyl(ap, ar + 0.05, wh - 0.9)
	return y


## Đài phun: bể đá bát giác, trụ giữa, bát nước trên, nước trong bể.
static func fountain(I: Island, bt: GeoKit.Batch, at: Vector2, r := 3.0) -> void:
	I.tag("fountain")
	var y := ground_min(I, at, 0.0, r * 2.0, r * 2.0)
	var base := Vector3(at.x, y, at.y)
	var st := mat("stone")
	put(bt, st, lathe("fountain_basin_%.1f" % r, [Vector2(r + 0.25, -0.3), Vector2(r + 0.25, 0.12), Vector2(r + 0.25, 0.12), Vector2(r, 0.18), Vector2(r, 0.62),
		Vector2(r + 0.08, 0.7), Vector2(r + 0.08, 0.78), Vector2(r - 0.34, 0.78), Vector2(r - 0.34, 0.78), Vector2(r - 0.34, 0.2), Vector2(0, 0.2)], 8),
		Transform3D(Basis(Vector3.UP, PI / 8.0), base))
	bt.cyl(mat("water"), base + Vector3(0, 0.56, 0), base + Vector3(0, 0.58, 0), r - 0.36, r - 0.36, 16, true)
	put(bt, st, lathe("fountain_mid", [Vector2(0.55, 0.2), Vector2(0.55, 0.4), Vector2(0.38, 0.55), Vector2(0.3, 1.4), Vector2(0.3, 1.4), Vector2(0.95, 1.55),
		Vector2(1.15, 1.78), Vector2(1.15, 1.86), Vector2(1.0, 1.86), Vector2(1.0, 1.86), Vector2(0.95, 1.7), Vector2(0.25, 1.7), Vector2(0.2, 2.2), Vector2(0.32, 2.4),
		Vector2(0.12, 2.75), Vector2(0.0, 2.8)], 12), Transform3D(Basis(), base))
	bt.cyl(mat("water"), base + Vector3(0, 1.79, 0), base + Vector3(0, 1.81, 0), 0.98, 0.98, 12, true)
	I._collide_cyl(base - Vector3(0, 0.3, 0), r + 0.25, 1.08)
	I._collide_cyl(base + Vector3(0, 0.7, 0), 0.6, 2.1)


## Đài tưởng niệm: bệ ba bậc đá, trụ vuông thuôn có mỏ neo đồng.
static func monument(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float, ht := 5.5) -> void:
	I.tag("monument")
	var y := ground_max(I, at, yaw, 3.0, 3.0)
	var base := Vector3(at.x, y, at.y)
	var bs := Basis(Vector3.UP, yaw)
	for k in 3:
		var s := 3.0 - k * 0.7
		bt.box(mat("stone"), Vector3(s, 0.45, s), Transform3D(bs, base + Vector3(0, 0.1 + k * 0.45, 0)), 0.04)
	bt.box(mat("stone_wall"), Vector3(1.0, ht, 1.0), Transform3D(bs, base + Vector3(0, 1.3 + ht * 0.5, 0)), 0.04)
	put(bt, mat("stone"), lathe("obelisk_top", [Vector2(0, 0), Vector2(0.62, 0), Vector2(0.62, 0), Vector2(0.62, 0.18), Vector2(0.62, 0.18), Vector2(0.0, 1.1)], 4),
		Transform3D(bs * Basis(Vector3.UP, PI * 0.25), base + Vector3(0, 1.3 + ht, 0)))
	# Mỏ neo đồng gắn mặt trước.
	var ac := base + bs * Vector3(0, 2.6, 0.53)
	var brz := mat("bronze")
	bt.box(brz, Vector3(0.14, 1.5, 0.1), Transform3D(bs, ac), 0.02)
	bt.box(brz, Vector3(0.8, 0.12, 0.1), Transform3D(bs, ac + Vector3(0, 0.55, 0)), 0.02)
	bt.cyl(brz, ac + Vector3(0, 0.85, 0) - bs.z * 0.05, ac + Vector3(0, 0.85, 0) + bs.z * 0.05, 0.16, 0.16, 10, true)
	for sx: float in [-1.0, 1.0]:
		bt.beam(brz, ac + Vector3(0, -0.72, 0), ac + bs * Vector3(sx * 0.55, -0.35, 0), 0.12, 0.1, 0.02)
	I._collide_box(base + Vector3(0, 0.4, 0), Vector3(3.0, 1.2, 3.0), yaw)
	I._collide_box(base + Vector3(0, 1.3 + ht * 0.5, 0), Vector3(1.0, ht, 1.0), yaw)


## Cổng thành giữa hai tháp a, b (cục bộ): khối cổng đá cao có lối vòm, viên đá cuốn hai mặt, răng cưa lỗ châu mai,
## hai cánh cửa gỗ mở; tường nối từ tháp tới khối cổng. Lối qua rộng 2*pw, cao 4 m (tới chân vòm).
static func gatehouse(I: Island, bt: GeoKit.Batch, a: Vector2, b: Vector2, pw := 2.6) -> Vector3:
	I.tag("gatehouse")
	var d := b - a
	var Lc := d.length()
	var dir := d / Lc
	var m := (a + b) * 0.5
	var yaw := atan2(dir.x, dir.y)
	var bs := Basis(Vector3.UP, yaw + PI * 0.5)   # +X dọc tường, +Z xuyên qua cổng
	var y := maxf(I.height_local(m.x, m.y), maxf(I.height_local((m + dir * pw).x, (m + dir * pw).y), I.height_local((m - dir * pw).x, (m - dir * pw).y)))
	var base := Vector3(m.x, y, m.y)
	var st := mat("stone_wall")
	var T := 3.4
	var Gw := 12.0
	var H := 9.5
	var sp := 4.0
	var P := func(x: float, yy: float, z: float) -> Vector3: return base + bs * Vector3(x, yy, z)
	_arch_block(I, bt, base, bs, pw, sp, H, T, Gw, st)
	for sz: float in [-1.0, 1.0]:
		# Răng cưa lỗ châu mai trên đỉnh.
		var x := -Gw * 0.5 + 0.45
		var k2 := 0
		while x < Gw * 0.5 - 0.3:
			if k2 % 2 == 0:
				bt.box(st, Vector3(0.9, 1.1, 0.7), Transform3D(bs, P.call(x + 0.2, H + 0.55, sz * (T * 0.5 - 0.35))), 0.04)
			x += 0.9
			k2 += 1
		# Ô biển đá trên vòm.
		bt.box(mat("stone"), Vector3(2.2, 0.9, 0.12), Transform3D(bs, P.call(0.0, sp + pw + 1.3, sz * (T * 0.5 + 0.06))), 0.02)
	# Cánh cửa gỗ mở áp vào hai bên lối.
	for sx3: float in [-1.0, 1.0]:
		var hinge := P.call(sx3 * (pw - 0.1), 0.0, -T * 0.5 + 0.3) as Vector3
		var leaf := Basis(Vector3.UP, yaw + PI * 0.5 + sx3 * 1.45)
		bt.box(mat("wood_dark"), Vector3(pw - 0.1, sp + 0.6, 0.16), Transform3D(leaf, hinge + leaf * Vector3(-sx3 * (pw - 0.1) * 0.5, (sp + 0.6) * 0.5, 0)), 0.02)
		for yb: float in [0.8, 2.4, 3.9]:
			bt.box(mat("iron"), Vector3(pw - 0.15, 0.12, 0.2), Transform3D(leaf, hinge + leaf * Vector3(-sx3 * (pw - 0.1) * 0.5, yb, 0)), 0.01)
	# Tường nối từ tháp tới khối cổng (cao như tường thành), có răng cưa.
	for e: Array in [[a + dir * 2.6, m - dir * Gw * 0.5], [m + dir * Gw * 0.5, b - dir * 2.6]]:
		var p0: Vector2 = e[0]
		var p1: Vector2 = e[1]
		var ln := p0.distance_to(p1)
		if ln < 0.3:
			continue
		var pm := (p0 + p1) * 0.5
		var lo := minf(I.height_local(p0.x, p0.y), I.height_local(p1.x, p1.y))
		var top := maxf(I.height_local(p0.x, p0.y), I.height_local(p1.x, p1.y)) + 6.5
		var c3 := Vector3(pm.x, (top + lo - 3.0) * 0.5, pm.y)
		var sz3 := Vector3(ln + 0.2, top - lo + 3.0, 2.6)
		bt.box(st, sz3, Transform3D(bs, c3), 0.06)
		I._add_shape(_boxs(sz3), Transform3D(bs, c3))
		var t := 0.5
		var k3 := 0
		while t < ln - 0.4:
			if k3 % 2 == 0:
				var q := p0 + dir * t
				bt.box(st, Vector3(1.2, 1.1, 2.6), Transform3D(bs, Vector3(q.x, top + 0.55, q.y)), 0.04)
			t += 1.3
			k3 += 1
	return base


## Khối cổng vòm: hai trụ, phần trên lối, lấp góc vòm theo từng lát, viên đá cuốn hai mặt, gờ đỉnh.
## Khung bs: +X dọc mặt cổng, +Z xuyên qua lối. Lối rộng 2*pw, chân vòm cao sp, đỉnh khối cao H, dày T, rộng Gw.
static func _arch_block(I: Island, bt: GeoKit.Batch, base: Vector3, bs: Basis, pw: float, sp: float, H: float, T: float, Gw: float, st: Material) -> void:
	var P := func(x: float, yy: float, z: float) -> Vector3: return base + bs * Vector3(x, yy, z)
	for sx: float in [-1.0, 1.0]:
		var cx := sx * (pw + (Gw * 0.5 - pw) * 0.5)
		var w := Gw * 0.5 - pw
		bt.box(st, Vector3(w, H + 3.0, T), Transform3D(bs, P.call(cx, (H - 3.0) * 0.5, 0.0)), 0.06)
		I._add_shape(_boxs(Vector3(w, H + 3.0, T)), Transform3D(bs, P.call(cx, (H - 3.0) * 0.5, 0.0)))
	bt.box(st, Vector3(pw * 2.0 + 0.1, H - sp - pw, T), Transform3D(bs, P.call(0.0, sp + pw + (H - sp - pw) * 0.5, 0.0)), 0.04)
	var nsl := 12
	for j in nsl:
		var y0 := sp + pw * j / nsl
		var y1 := sp + pw * (j + 1) / nsl
		var ym := (y0 + y1) * 0.5 - sp
		var fill := pw - sqrt(maxf(pw * pw - ym * ym, 0.0))
		if fill < 0.02:
			continue
		for sx2: float in [-1.0, 1.0]:
			bt.box(st, Vector3(fill + 0.02, y1 - y0 + 0.01, T - 0.05), Transform3D(bs, P.call(sx2 * (pw - fill * 0.5), (y0 + y1) * 0.5, 0.0)), 0.0)
	I._add_shape(_boxs(Vector3(pw * 2.0 + 0.2, H - sp, T)), Transform3D(bs, P.call(0.0, sp + (H - sp) * 0.5, 0.0)))
	for sz: float in [-1.0, 1.0]:
		for k in 11:
			var th := PI * k / 10.0
			var vp := P.call(cos(th) * (pw + 0.3), sp + sin(th) * (pw + 0.3), sz * (T * 0.5 + 0.05)) as Vector3
			bt.box(mat("stone"), Vector3(0.62 if k != 5 else 0.75, 0.42, 0.25), Transform3D(bs * Basis(Vector3.BACK, th - PI * 0.5), vp), 0.03)
		bt.box(mat("stone"), Vector3(Gw + 0.3, 0.35, 0.4), Transform3D(bs, P.call(0.0, H - 0.1, sz * (T * 0.5 + 0.05))), 0.03)


## Cổng đá vòm đứng riêng (lối vào phố): hai trụ, vòm cuốn, gờ mái, hai quả cầu đá trên đỉnh trụ.
static func stone_arch(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, pw := 2.3) -> void:
	I.tag("stone_arch")
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var Gw := pw * 2.0 + 3.0
	var y := ground_max(I, at, yaw, Gw, 1.6)
	var base := Vector3(at.x, y, at.y)
	var H := 6.4
	_arch_block(I, bt, base, bs, pw, 3.6, H, 1.5, Gw, mat("stone_wall"))
	bt.box(mat("stone"), Vector3(Gw + 0.5, 0.4, 1.9), Transform3D(bs, base + Vector3(0, H + 0.2, 0)), 0.04)
	for sx: float in [-1.0, 1.0]:
		var bp := base + bs * Vector3(sx * (Gw * 0.5 - 0.75), H + 0.4, 0)
		bt.box(mat("stone"), Vector3(0.8, 0.5, 0.8), Transform3D(bs, bp + Vector3(0, 0.25, 0)), 0.04)
		put(bt, mat("stone"), lathe("stone_ball", [Vector2(0, 0), Vector2(0.18, 0.0), Vector2(0.18, 0.0), Vector2(0.12, 0.12), Vector2(0.38, 0.45), Vector2(0.4, 0.62),
			Vector2(0.3, 0.9), Vector2(0.0, 1.02)], 12), Transform3D(bs, bp + Vector3(0, 0.5, 0)))


## Trụ biểu (nghi môn đình): đế đá, thân vuông trát vữa, đầu trụ nhiều tầng, búp sen trên đỉnh.
static func pillar(I: Island, bt: GeoKit.Batch, at: Vector2, ht: float) -> void:
	var y := I.height_local(at.x, at.y)
	var base := Vector3(at.x, y, at.y)
	bt.box(mat("stone"), Vector3(1.2, 0.6, 1.2), Transform3D(Basis(), base + Vector3(0, 0.1, 0)), 0.04)
	bt.box(mat("plaster_ochre"), Vector3(0.82, ht, 0.82), Transform3D(Basis(), base + Vector3(0, ht * 0.5 + 0.3, 0)), 0.04)
	bt.box(mat("ridge"), Vector3(1.05, 0.2, 1.05), Transform3D(Basis(), base + Vector3(0, ht + 0.35, 0)), 0.03)
	bt.box(mat("plaster_ochre"), Vector3(0.9, 0.6, 0.9), Transform3D(Basis(), base + Vector3(0, ht + 0.75, 0)), 0.03)
	bt.box(mat("ridge"), Vector3(1.1, 0.18, 1.1), Transform3D(Basis(), base + Vector3(0, ht + 1.12, 0)), 0.03)
	put(bt, mat("plaster_ochre"), lathe("lotus_bud", [Vector2(0, 0), Vector2(0.32, 0.0), Vector2(0.32, 0.0), Vector2(0.4, 0.2), Vector2(0.34, 0.5),
		Vector2(0.16, 0.8), Vector2(0.0, 0.95)], 10), Transform3D(Basis(), base + Vector3(0, ht + 1.2, 0)))
	I._collide_box(base + Vector3(0, (ht + 1.2) * 0.5, 0), Vector3(0.9, ht + 1.2, 0.9), 0.0)


static func _boxs(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


# ---------- Kim Sa: giếng có mái, cột cờ, cổng chợ ----------

## Giếng đá tròn có mái ngói cong nhỏ trên bốn cột, trục quay gỗ, gầu.
static func covered_well(I: Island, bt: GeoKit.Batch, small: GeoKit.Batch, at: Vector2, yaw: float) -> void:
	var y := ground_min(I, at, yaw, 3.0, 3.0)
	var base := Vector3(at.x, y, at.y)
	var bs := Basis(Vector3.UP, yaw)
	bt.box(mat("paving"), Vector3(3.6, 0.3, 3.6), Transform3D(bs, base + Vector3(0, -0.02, 0)), 0.04)
	put(bt, mat("stone"), lathe("well_ring", [Vector2(1.05, -0.2), Vector2(1.05, 0.8), Vector2(1.05, 0.8), Vector2(1.12, 0.86), Vector2(1.12, 0.95),
		Vector2(0.8, 0.95), Vector2(0.8, 0.95), Vector2(0.8, 0.3), Vector2(0.0, 0.3)], 14), Transform3D(bs, base))
	bt.cyl(mat("water"), base + Vector3(0, 0.38, 0), base + Vector3(0, 0.4, 0), 0.78, 0.78, 14, true)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var cp := base + bs * Vector3(cx * 1.35, 0, cz * 1.35)
			bt.cyl(mat("lacquer"), cp, cp + Vector3(0, 2.5, 0), 0.1, 0.09, 8, true)
			I._collide_cyl(cp, 0.12, 2.5)
	bt.cyl(mat("wood_dark"), base + bs * Vector3(-1.35, 1.75, 0), base + bs * Vector3(1.35, 1.75, 0), 0.09, 0.09, 8, true)
	bt.cyl(mat("rope"), base + Vector3(0, 0.95, 0), base + Vector3(0, 1.7, 0), 0.015, 0.015, 4, false)
	small.model(Island.SURVIVAL + "bucket.glb", Transform3D(bs.scaled(Vector3.ONE * 2.2), base + Vector3(0, 0.62, 0)))
	curved_roof(I, bt, base + Vector3(0, 2.45, 0), yaw, 2.7, 2.7, 1.25, 0.5, 0.4, 0.25, {"finial": true})
	I._collide_cyl(base - Vector3(0, 0.2, 0), 1.12, 1.15)


## Cột cờ: đế đá ba tầng vuông, cột gỗ cao, cờ vải, chóp đồng.
static func flag_pole(I: Island, bt: GeoKit.Batch, at: Vector2, yaw: float, ht := 13.0) -> void:
	var y := ground_max(I, at, yaw, 3.4, 3.4)
	var base := Vector3(at.x, y, at.y)
	var bs := Basis(Vector3.UP, yaw)
	for k in 3:
		var s := 3.4 - k * 0.8
		bt.box(mat("stone"), Vector3(s, 0.5, s), Transform3D(bs, base + Vector3(0, 0.1 + k * 0.5, 0)), 0.05)
		bt.box(mat("stone_wall"), Vector3(s + 0.08, 0.1, s + 0.08), Transform3D(bs, base + Vector3(0, 0.32 + k * 0.5, 0)), 0.02)
	var pb := base + Vector3(0, 1.35, 0)
	bt.cyl(mat("wood_dark"), pb, pb + Vector3(0, ht, 0), 0.17, 0.09, 10, true)
	bt.cyl(mat("bronze"), pb + Vector3(0, ht, 0), pb + Vector3(0, ht + 0.5, 0), 0.14, 0.0, 8, true)
	var fc := pb + Vector3(0, ht - 1.0, 0) + bs * Vector3(1.3, 0, 0)
	bt.box(mat("cloth_red"), Vector3(2.5, 1.6, 0.04), Transform3D(bs * Basis(Vector3.UP, 0.12), fc), 0.0)
	bt.box(mat("cloth_yellow"), Vector3(0.7, 0.7, 0.05), Transform3D(bs * Basis(Vector3.UP, 0.12), fc), 0.0)
	I._collide_box(base + Vector3(0, 0.6, 0), Vector3(3.4, 1.6, 3.4), yaw)
	I._collide_cyl(pb, 0.2, ht)


## Cổng chợ gỗ: bốn cột sơn son trên đế đá, gian giữa mái cong cao, hai gian bên thấp, biển chợ.
static func market_gate(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, span := 6.0) -> void:
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, span + 4.0, 2.0)
	var base := Vector3(at.x, y, at.y)
	var hs := span * 0.5
	for e: Array in [[-hs, 4.6], [hs, 4.6], [-hs - 2.3, 3.4], [hs + 2.3, 3.4]]:
		var px: float = e[0]
		var ht: float = e[1]
		var pc := base + bs * Vector3(px, 0, 0)
		bt.box(mat("stone"), Vector3(0.75, 0.5, 0.75), Transform3D(bs, pc + Vector3(0, 0.1, 0)), 0.04)
		bt.cyl(mat("lacquer"), pc + Vector3(0, 0.3, 0), pc + Vector3(0, ht, 0), 0.2, 0.18, 10, true)
		I._collide_cyl(pc - Vector3(0, 0.1, 0), 0.38, ht)
	bt.box(mat("wood_dark"), Vector3(span + 0.8, 0.36, 0.36), Transform3D(bs, base + Vector3(0, 4.35, 0)), 0.03)
	bt.box(mat("wood_dark"), Vector3(span + 0.4, 0.24, 0.24), Transform3D(bs, base + Vector3(0, 3.5, 0)), 0.02)
	curved_roof(I, bt, base + Vector3(0, 4.55, 0), yaw, span + 0.6, 1.5, 1.6, 0.85, 0.55, 0.45, {})
	for sx: float in [-1.0, 1.0]:
		var sc := base + bs * Vector3(sx * (hs + 1.15), 0, 0)
		bt.box(mat("wood_dark"), Vector3(2.7, 0.26, 0.28), Transform3D(bs, sc + Vector3(0, 3.25, 0)), 0.02)
		curved_roof(I, bt, sc + Vector3(0, 3.4, 0), yaw, 2.4, 1.2, 1.0, 0.55, 0.32, 0.25, {})
	# Biển chợ treo giữa hai xà.
	for sz: float in [-1.0, 1.0]:
		bt.box(mat("lacquer"), Vector3(2.6, 0.72, 0.08), Transform3D(bs, base + bs * Vector3(0, 3.92, sz * 0.2)), 0.02)
		bt.box(mat("gold"), Vector3(2.3, 0.48, 0.04), Transform3D(bs, base + bs * Vector3(0, 3.92, sz * 0.25)), 0.01)


## Nhà chợ (chợ đình): nhiều gian cột gỗ để trống, nền đá thấp, mái chồng diêm (mái lớn + mái nhỏ trên nóc).
static func market_hall(I: Island, bt: GeoKit.Batch, at: Vector2, face: Vector2, W: float, D: float, col_h: float) -> void:
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var y := ground_max(I, at, yaw, W, D)
	var base := Vector3(at.x, y, at.y)
	paving(bt, I, at, yaw, W + 3.0, D + 3.0, 3.3)
	var fl := base + Vector3(0, 0.1, 0)
	var nx := 3
	var nz := int(round(D / 3.4)) + 1
	for ix in nx:
		for iz in nz:
			var lx := -W * 0.5 + W * ix / (nx - 1)
			var lz := -D * 0.5 + D * iz / (nz - 1)
			if ix == 1 and iz != 0 and iz != nz - 1:
				continue
			column(I, bt, fl + bs * Vector3(lx, 0, lz), col_h, 0.22, mat("lacquer"))
	for iz2 in nz:
		var lz2 := -D * 0.5 + D * iz2 / (nz - 1)
		bt.box(mat("wood_dark"), Vector3(W + 0.5, 0.3, 0.24), Transform3D(bs, fl + bs * Vector3(0, col_h - 0.1, lz2)), 0.03)
	for sx: float in [-0.5, 0.5]:
		bt.box(mat("wood_dark"), Vector3(0.24, 0.3, D + 0.5), Transform3D(bs, fl + bs * Vector3(W * sx, col_h - 0.1, 0)), 0.03)
	var rise := 3.0
	curved_roof(I, bt, fl + Vector3(0, col_h - 0.2, 0), yaw, W, D, rise, 1.8, 0.8, 0.55, {"ridge": false})
	# Mái chồng diêm: mái nhỏ trên mấy cột trốn nhô lên khỏi nóc, khe thông gió giữa hai lớp mái.
	var uy := fl.y + col_h - 0.2 + rise * 0.74
	for iz3 in nz:
		var lz3 := (D * 0.55 - 1.6) * (float(iz3) / (nz - 1) - 0.5)
		for sx2: float in [-1.0, 1.0]:
			var pp := Vector3(fl.x, uy - 0.3, fl.z) + bs * Vector3(sx2 * 1.2, 0, lz3)
			bt.box(mat("wood_dark"), Vector3(0.16, 1.4, 0.16), Transform3D(bs, pp + Vector3(0, 0.7, 0)), 0.02)
	curved_roof(I, bt, Vector3(fl.x, uy + 0.9, fl.z), yaw, 2.4, D * 0.55, 1.25, 0.9, 0.45, 0.35, {"collide": true})


# ---------- Ruộng muối ----------

## Đụn muối hình nón, sườn hơi phồng.
static func salt_cone(I: Island, bt: GeoKit.Batch, at: Vector2, r: float) -> void:
	var y := I.height_local(at.x, at.y)
	put(bt, mat("salt"), lathe("salt_cone", [Vector2(0, -0.05), Vector2(1.0, -0.05), Vector2(1.0, -0.05), Vector2(0.96, 0.08), Vector2(0.78, 0.36),
		Vector2(0.52, 0.66), Vector2(0.22, 0.92), Vector2(0.0, 1.02)], 16), Transform3D(Basis(Vector3.UP, at.x).scaled(Vector3(r, r * 0.95, r)), Vector3(at.x, y, at.y)))
	I._collide_cyl(Vector3(at.x, y, at.y), r * 0.8, r * 0.55)
	I._collide_cyl(Vector3(at.x, y, at.y), r * 0.42, r * 0.85)


## Cào muối gỗ: cán dài, bàn cào ngang. p = chân cán, q = đầu cán (nơi gắn bàn cào).
static func salt_rake(bt: GeoKit.Batch, p: Vector3, q: Vector3) -> void:
	bt.beam(mat("wood"), p, q, 0.05, 0.05, 0.01)
	var d := (q - p).normalized()
	var sd := d.cross(Vector3.UP).normalized()
	bt.beam(mat("wood_old"), q - sd * 0.45, q + sd * 0.45, 0.1, 0.16, 0.01, d)


## Quang gánh: đòn gánh + hai thúng tre.
static func basket_pole(bt: GeoKit.Batch, I: Island, at: Vector2, yaw: float) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var y := I.height_local(at.x, at.y)
	var base := Vector3(at.x, y, at.y)
	var bk := lathe("basket", [Vector2(0, 0), Vector2(0.24, 0.0), Vector2(0.24, 0.0), Vector2(0.3, 0.12), Vector2(0.34, 0.3), Vector2(0.34, 0.3), Vector2(0.3, 0.3),
		Vector2(0.28, 0.14), Vector2(0.0, 0.14)], 10)
	for sx: float in [-1.0, 1.0]:
		var bp := base + bs * Vector3(sx * 0.75, 0, 0)
		put(bt, mat("rope"), bk, Transform3D(bs, bp))
		put(bt, mat("salt"), lathe("basket_salt", [Vector2(0, 0.24), Vector2(0.31, 0.24), Vector2(0.15, 0.36), Vector2(0, 0.4)], 10), Transform3D(bs, bp))
	bt.beam(mat("wood"), base + bs * Vector3(-0.95, 0.33, 0.2), base + bs * Vector3(0.95, 0.36, 0.25), 0.05, 0.04, 0.01)


## Ruộng muối: lưới ô cols x rows (mỗi ô cell m) quanh pc, bờ đất đắp hình thang giữa các ô (đi lên được),
## ô nước mặn nông lóng lánh xen ô muối đã kết có luống muối cào. Trả về danh sách tâm ô.
static func salt_pans(I: Island, bt: GeoKit.Batch, pc: Vector2, out: Vector2, cols: int, rows: int, cell: float, rng: RandomNumberGenerator) -> Array:
	var side := Vector2(-out.y, out.x)
	var yaw := atan2(out.x, out.y)
	var dike: Array = [Vector2(-0.6, -0.3), Vector2(-0.6, 0.0), Vector2(-0.26, 0.3), Vector2(0.26, 0.3), Vector2(0.6, 0.0), Vector2(0.6, -0.3)]
	var g := Geo.new()
	var hw := cols * cell * 0.5
	var hd := rows * cell * 0.5
	var lines: Array = []
	for i in cols + 1:
		var x := -hw + i * cell
		lines.append([pc + side * x - out * hd, pc + side * x + out * hd])
	for j in rows + 1:
		var z := -hd + j * cell
		lines.append([pc - side * hw + out * z, pc + side * hw + out * z])
	for ln: Array in lines:
		var a: Vector2 = ln[0]
		var b: Vector2 = ln[1]
		var n := int(ceil(a.distance_to(b) / cell))
		for k in n:
			var p0 := a.lerp(b, float(k) / n)
			var p1 := a.lerp(b, float(k + 1) / n)
			var A := Vector3(p0.x, I.height_local(p0.x, p0.y), p0.y)
			var B := Vector3(p1.x, I.height_local(p1.x, p1.y), p1.y)
			var dd := (B - A).normalized() * 0.3
			g.prism(dike, A - dd, B + dd, true)
			var mid := (A + B) * 0.5
			var dyaw := atan2((p1 - p0).x, (p1 - p0).y)
			var cs := ConvexPolygonShape3D.new()
			var L := p0.distance_to(p1) * 0.5 + 0.3
			cs.points = PackedVector3Array([Vector3(-0.62, -0.3, -L), Vector3(0.62, -0.3, -L), Vector3(-0.28, 0.3, -L), Vector3(0.28, 0.3, -L),
				Vector3(-0.62, -0.3, L), Vector3(0.62, -0.3, L), Vector3(-0.28, 0.3, L), Vector3(0.28, 0.3, L)])
			I._add_shape(cs, Transform3D(Basis(Vector3.UP, dyaw), mid))
	put(bt, mat("earth"), g.arr(), Transform3D.IDENTITY)
	var centers: Array = []
	var ridges := Geo.new()
	for i in cols:
		for j in rows:
			var q := pc + side * (-hw + (i + 0.5) * cell) + out * (-hd + (j + 0.5) * cell)
			var y := I.height_local(q.x, q.y)
			centers.append(q)
			var crust := (i * 2 + j) % 3 == 0
			if crust:
				bt.box(mat("salt_crust"), Vector3(cell - 1.0, 0.1, cell - 1.0), Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, y + 0.03, q.y)), 0.0)
				# Muối cào thành luống.
				for r in int((cell - 2.0) / 1.1):
					var lz := -cell * 0.5 + 1.3 + r * 1.1
					var A2 := Vector3(q.x, y + 0.06, q.y) + Basis(Vector3.UP, yaw) * Vector3(-cell * 0.5 + 1.0, 0, lz)
					var B2 := Vector3(q.x, y + 0.06, q.y) + Basis(Vector3.UP, yaw) * Vector3(cell * 0.5 - 1.0, 0, lz)
					ridges.prism([Vector2(-0.22, 0.0), Vector2(-0.08, 0.12), Vector2(0.08, 0.12), Vector2(0.22, 0.0)], A2, B2, true)
			else:
				bt.box(mat("brine"), Vector3(cell - 1.0, 0.1, cell - 1.0), Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, y + 0.06, q.y)), 0.0)
	put(bt, mat("salt"), ridges.arr(), Transform3D.IDENTITY)
	return centers


# ---------- Đồi chè ----------

## Một đoạn luống chè: ống tròn đầu chia đốt ~0,8 m bám mặt đất, mỗi vòng to nhỏ khác nhau (bụi nối bụi),
## hai đầu thu nhỏ. Shader tea_bush làm phần còn lại (xô lệch đỉnh, lá, đọt non).
static func _tea_tube(I: Island, g: Geo, prof: Array, A3: Vector3, B3: Vector3) -> void:
	var flat := Vector3(B3.x - A3.x, 0.0, B3.z - A3.z)
	var ln := flat.length()
	if ln < 1e-3:
		return
	var z := flat / ln
	var x := Vector3.UP.cross(z).normalized()
	var y := Vector3.UP
	var m := prof.size()
	var k := maxi(1, int(ceil(ln / 0.8)))
	var rings: Array = []
	for r in k + 1:
		var t := float(r) / k
		var P := A3.lerp(B3, t)
		if r > 0 and r < k:
			P.y = I.height_local(P.x, P.z) - 0.04
		var hsh := fposmod(sin(P.x * 12.9898 + P.z * 78.233) * 43758.5453, 1.0)
		var sc := 0.86 + 0.28 * hsh
		if r == 0 or r == k:
			sc *= 0.8
		var ring := PackedVector3Array()
		for i in m:
			var p2: Vector2 = prof[i]
			ring.append(P + x * p2.x * sc + y * p2.y * sc)
		rings.append(ring)
	var nrm: Array = []
	for i in m:
		var t2: Vector2 = (prof[mini(i + 1, m - 1)] as Vector2) - (prof[maxi(i - 1, 0)] as Vector2)
		var n2 := Vector2(-t2.y, t2.x).normalized()
		nrm.append(x * n2.x + y * n2.y)
	for r in k:
		var R0: PackedVector3Array = rings[r]
		var R1: PackedVector3Array = rings[r + 1]
		for i in m - 1:
			g.quad(R0[i], R0[i + 1], R1[i + 1], R1[i], nrm[i], nrm[i + 1], nrm[i + 1], nrm[i])
	for e: Array in [[rings[0], -z], [rings[k], z]]:
		var R: PackedVector3Array = e[0]
		var cn: Vector3 = e[1]
		var cc := Vector3.ZERO
		for q in R:
			cc += q
		cc /= m
		for i in m - 1:
			g.tri(cc, R[i], R[i + 1], cn, cn, cn)


## Luống chè chạy theo đường đồng mức: marching squares trên lưới quanh c (bán kính r0..r1) của trường
## cao độ + 0,06 x khoảng cách tới c (chỗ đất phẳng luống thành vòng quanh xóm, lên sườn thì bám đồng mức), mức
## cách nhau thích nghi theo độ dốc (luống cách nhau ~2 m trên mặt đất). skip(p) = true thì bỏ (đường, nhà, chùa).
## Luống là lăng trụ tròn đầu, gộp một mesh riêng (không đổ bóng, ẩn từ 1,2 km); va chạm hộp đưa thẳng vào
## PhysicsServer (không thêm node, không vào danh sách chiếm chỗ của đảo).
static func tea_rows(I: Island, c: Vector2, r0: float, r1: float, skip: Callable) -> int:
	var cell := 2.0
	var n := int(ceil(r1 * 2.0 / cell))
	var o := c - Vector2(r1, r1)
	var H: Array = []
	for j in n + 1:
		var row := PackedFloat32Array()
		row.resize(n + 1)
		for i in n + 1:
			var p := o + Vector2(i, j) * cell
			row[i] = I.height_local(p.x, p.y) + 0.06 * p.distance_to(c)
		H.append(row)
	var prof: Array = [Vector2(-0.52, -0.25), Vector2(-0.54, 0.25), Vector2(-0.4, 0.58), Vector2(-0.15, 0.74), Vector2(0.15, 0.74), Vector2(0.4, 0.58),
		Vector2(0.54, 0.25), Vector2(0.52, -0.25)]
	var g := Geo.new()
	var count := 0
	var base_dh := 0.125
	for j in n:
		for i in n:
			var p00 := o + Vector2(i, j) * cell
			var mid := p00 + Vector2(cell, cell) * 0.5
			var rr := mid.distance_to(c)
			if rr < r0 or rr > r1:
				continue
			var h00: float = (H[j] as PackedFloat32Array)[i]
			var h10: float = (H[j] as PackedFloat32Array)[i + 1]
			var h01: float = (H[j + 1] as PackedFloat32Array)[i]
			var h11: float = (H[j + 1] as PackedFloat32Array)[i + 1]
			var lo := minf(minf(h00, h10), minf(h01, h11))
			var hi := maxf(maxf(h00, h10), maxf(h01, h11))
			if I.height_local(mid.x, mid.y) < 1.5:
				continue
			var gx := ((h10 + h11) - (h00 + h01)) * 0.5 / cell
			var gz := ((h01 + h11) - (h00 + h10)) * 0.5 / cell
			var slope := Vector2(gx, gz).length()
			if slope > 0.6 or I._slope_at(mid.x, mid.y) > 0.55:
				continue
			# Bước mức: luỹ thừa 2 của base_dh sao cho khoảng cách trên mặt đất gần 2,1 m.
			var mlt := 1
			while mlt < 64 and base_dh * mlt * 2.0 / slope < 2.1:
				mlt *= 2
			var dh := base_dh * mlt
			var lv: float = ceilf(lo / dh) * dh
			while lv < hi:
				var pts: Array = []
				var corners := [[p00, h00], [p00 + Vector2(cell, 0), h10], [p00 + Vector2(cell, cell), h11], [p00 + Vector2(0, cell), h01]]
				for e in 4:
					var A: Array = corners[e]
					var B: Array = corners[(e + 1) % 4]
					var ha: float = A[1]
					var hb: float = B[1]
					if (ha < lv) != (hb < lv):
						var t: float = (lv - ha) / (hb - ha)
						pts.append((A[0] as Vector2).lerp(B[0], t))
				lv += dh
				if pts.size() < 2:
					continue
				var segs: Array = [[pts[0], pts[1]]]
				if pts.size() == 4:
					segs.append([pts[2], pts[3]])
				for sg: Array in segs:
					var a2: Vector2 = sg[0]
					var b2: Vector2 = sg[1]
					var mm := (a2 + b2) * 0.5
					if a2.distance_to(b2) < 0.25 or skip.call(mm):
						continue
					var ext := (b2 - a2).normalized() * 0.22
					var A3 := Vector3(a2.x - ext.x, I.height_local(a2.x, a2.y) - 0.04, a2.y - ext.y)
					var B3 := Vector3(b2.x + ext.x, I.height_local(b2.x, b2.y) - 0.04, b2.y + ext.y)
					_tea_tube(I, g, prof, A3, B3)
					var shp := BoxShape3D.new()
					shp.size = Vector3(1.0, 0.75, A3.distance_to(B3))
					I._shapes.append(shp)
					PhysicsServer3D.body_add_shape(I._prop_body_rid(), shp.get_rid(), Transform3D(GeoKit.beam_xf(A3, B3).basis, (A3 + B3) * 0.5 + Vector3(0, 0.3, 0)))
					count += 1
	var tb := GeoKit.Batch.new(Vector3(c.x, 0.0, c.y))
	put(tb, mat("tea"), g.arr(), Transform3D.IDENTITY)
	tb.flush(I, "TeaRows", 1200.0, false)
	return count
