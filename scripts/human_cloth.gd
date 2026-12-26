extends RefCounted
## (Không đặt class_name: human_body.gd nạp bằng preload, khỏi phụ thuộc bộ nhớ đệm tên lớp của editor.)
## O5b: quần áo rộng như vải thật, không thêm tam giác / draw call.
## Cách làm: dời đỉnh của chính thân UBC (chỗ có quần áo che) ra hình dáng của bộ đồ rộng NGAY TRONG TƯ THẾ
## ĐỨNG NGHỈ (chữ T), rồi để skinning cũ kéo theo xương. Vì skinning tuyến tính, một đỉnh dời đi D lúc đứng nghỉ
## thì khi cử động độ dời xoay theo đúng trọng số xương của đỉnh đó → vải đi theo tay chân, không cần vật lý.
## - Thân áo: chiếu ngang mỗi đỉnh (từ trục giữa người) lên một mặt siêu-elip; bề rộng / ngực / lưng lấy giá trị
##   LỚN NHẤT từ nách trở xuống → vải rủ thẳng từ ngực / bả vai xuống vạt, không bám bụng, eo. Nữ: ngực bị ép phẳng
##   (đỉnh ngực kéo vào), khe ngực và dưới ngực đẩy ra cùng mặt → không lộ dáng ngực.
## - Tay áo: chiếu lên ống tròn quanh trục tay (bán kính nở dần về cổ tay). Ống quần: chiếu lên ống tròn quanh
##   tâm từng lát đùi / ống chân, phía trong đùi kéo về giữa ở dải dưới háng → đáy quần thấp, hai ống liền vải.
## - Gấu áo, gấu tay, gấu quần, miệng ủng: mặt lượn vào trong (ghi độ bên trong vào CUSTOM0.w, shader tô tối như
##   lòng vải). Biến thể (tay dài / ngắn, ủng / giày, cổ chữ V, có thắt lưng) là mesh riêng dùng chung theo giới.
## Toạ độ: +z là phía mặt, tay dọc trục ±x (tư thế chữ T).

const BIN := 0.01
const NB := 200                      # số lát theo chiều cao (0..2 m) / dọc tay

# Bộ phận (theo toạ độ đứng nghỉ, khớp với shaders/human_body.gdshader).
const P_SKIN := 0
const P_ARM := 1
const P_TORSO := 2
const P_LEG := 3

const EASE_TOP := 0.007              # vải trên vai, quanh cổ: dày hơn da bấy nhiêu
const HEM_W := 0.015                 # bề cao dải gấu áo lượn vào trong
const CUFF_W := 0.025                # bề dài dải miệng tay áo lượn vào
const DROP := 0.085                  # đáy quần thấp hơn háng thật bấy nhiêu


## Mốc thêm cho vải (ghi vào land, shader dùng chung).
static func add_landmarks(land: Dictionary, wpos: PackedVector3Array, female: bool) -> void:
	var crotch := 9.0
	for p in wpos:
		if absf(p.x) < 0.015 and p.y > 0.6 and p.y < float(land["waist"]) and absf(p.z) < 0.15:
			crotch = minf(crotch, p.y)
	land["crotch"] = crotch
	# Vạt áo dài quá thắt lưng: nam (có thắt lưng) buông 6 cm dưới thắt lưng; nữ (áo cánh / bà ba, không thắt lưng)
	# dài tới ngay trên háng (dưới háng hai chân tách nhau, vạt áo không liền được).
	land["hem"] = maxf(float(land["waist"]) - (0.12 if female else 0.06), crotch + 0.012)
	land["sleeve_long"] = float(land["wrist_x"]) - 0.008
	land["sleeve_short"] = lerpf(float(land["shoulder_x"]), float(land["elbow_x"]), 0.62)
	# Giày thấp lên tới trên mắt cá một chút; gấu quần rộng phủ xuống tận đó (không lộ cổ chân gầy).
	land["shoe_top"] = float(land["ankle"]) + 0.035


## Mesh thân đã mặc đồ rộng. base: dữ liệu thân đã làm mượt (HumanBody._smooth_body), flags: sleeves, boots,
## neck (cổ chữ V), sash (thắt lưng), female.
static func build(base: Dictionary, land: Dictionary, flags: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, build_arrays(base, land, flags), [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


## Như build() nhưng trả mảng đỉnh (thuần tính toán, gọi được từ luồng phụ; scripts/human_fur.gd dựng áo lông từ đây).
static func build_arrays(base: Dictionary, land: Dictionary, flags: Dictionary) -> Array:
	var P: PackedVector3Array = base["wpos"]
	var nw := P.size()
	var wid: PackedInt32Array = base["wid"]
	var vn: PackedVector3Array = base["n"]
	var off: PackedInt32Array = base["off"]
	var flat: PackedInt32Array = base["flat"]
	var female: bool = flags.get("female", false)
	var sleeves: bool = flags.get("sleeves", true)
	var boots: bool = flags.get("boots", false)
	var vneck: bool = flags.get("neck", false)
	var sash: bool = flags.get("sash", true)
	# Pháp tuyến theo đỉnh đã hàn.
	var N := PackedVector3Array()
	N.resize(nw)
	for k in wid.size():
		N[wid[k]] += vn[k]
	for i in nw:
		N[i] = N[i].normalized()

	var sx: float = land["shoulder_x"]
	var ay: float = land["armpit_y"]
	var wx: float = land["wrist_x"]
	var collar: float = land["collar"]
	var waist: float = land["waist"]
	var sash_h: float = land["sash_h"]
	var knee: float = land["knee"]
	var ankle: float = land["ankle"]
	var crotch: float = land["crotch"]
	var hem: float = land["hem"]
	var hull_top := collar - 0.035      # từ ngang ngực trên trở xuống: vải rủ, không bám cơ ngực

	var part := PackedInt32Array()
	part.resize(nw)
	for i in nw:
		var p := P[i]
		var ax := absf(p.x)
		if ax > sx and p.y > ay:
			part[i] = P_ARM if ax < wx else P_SKIN
		elif p.y > collar + 0.03:
			part[i] = P_SKIN
		elif p.y < crotch:
			part[i] = P_LEG
		else:
			part[i] = P_TORSO

	# ---------- Thống kê theo lát ----------
	# Thân: nửa bề rộng, mặt trước, mặt sau theo chiều cao (cửa sổ ±1 lát).
	var TX := _filled(NB, -1.0)
	var TF := _filled(NB, -9.0)
	var TB := _filled(NB, 9.0)
	for i in nw:
		if part[i] != P_TORSO or absf(P[i].x) > sx:
			continue
		var b := _bin(P[i].y)
		for q in range(b - 1, b + 2):
			if q < 0 or q >= NB:
				continue
			TX[q] = maxf(TX[q], absf(P[i].x))
			TF[q] = maxf(TF[q], P[i].z)
			TB[q] = minf(TB[q], P[i].z)
	_fill_gaps(TX, -1.0)
	_fill_gaps(TF, -9.0)
	_fill_gaps(TB, 9.0)
	# Tay: tâm (y, z) và bán kính lớn nhất theo |x|.
	var AY := _filled(NB, 0.0)
	var AZ := _filled(NB, 0.0)
	var AC := _filled(NB, 0.0)
	var AR := _filled(NB, 0.0)
	var ay_lo := _filled(NB, 9.0)
	var ay_hi := _filled(NB, -9.0)
	var az_lo := _filled(NB, 9.0)
	var az_hi := _filled(NB, -9.0)
	for i in nw:
		if part[i] != P_ARM:
			continue
		var b := _bin(absf(P[i].x))
		for q in range(b - 2, b + 3):
			if q < 0 or q >= NB:
				continue
			ay_lo[q] = minf(ay_lo[q], P[i].y)
			ay_hi[q] = maxf(ay_hi[q], P[i].y)
			az_lo[q] = minf(az_lo[q], P[i].z)
			az_hi[q] = maxf(az_hi[q], P[i].z)
	for q in NB:
		if ay_lo[q] < 8.0:
			AY[q] = (ay_lo[q] + ay_hi[q]) * 0.5
			AZ[q] = (az_lo[q] + az_hi[q]) * 0.5
			AC[q] = 1.0
	_fill_by_count(AY, AC)
	_fill_by_count(AZ, AC)
	AY = _smooth(AY, 4)
	AZ = _smooth(AZ, 4)
	for i in nw:
		if part[i] != P_ARM:
			continue
		var b := _bin(absf(P[i].x))
		var r := Vector2(P[i].y - AY[b], P[i].z - AZ[b]).length()
		for q in range(b - 1, b + 2):
			if q >= 0 and q < NB:
				AR[q] = maxf(AR[q], r)
	_fill_gaps(AR, 0.0)
	var ARs := _smooth(AR, 4)
	# Chân: tâm (x, z) và bán kính theo chiều cao (một bên, đối xứng qua x = 0).
	var LX := _filled(NB, 0.0)
	var LZ := _filled(NB, 0.0)
	var LC := _filled(NB, 0.0)
	var LR := _filled(NB, 0.0)
	var lx_lo := _filled(NB, 9.0)
	var lx_hi := _filled(NB, -9.0)
	var lz_lo := _filled(NB, 9.0)
	var lz_hi := _filled(NB, -9.0)
	var foot_y := ankle + 0.05      # bàn chân (dài theo z) không tính vào lát ống chân
	for i in nw:
		if part[i] != P_LEG or P[i].y < foot_y:
			continue
		var b := _bin(P[i].y)
		var x := absf(P[i].x)
		for q in range(b - 2, b + 3):
			if q < 0 or q >= NB:
				continue
			lx_lo[q] = minf(lx_lo[q], x)
			lx_hi[q] = maxf(lx_hi[q], x)
			lz_lo[q] = minf(lz_lo[q], P[i].z)
			lz_hi[q] = maxf(lz_hi[q], P[i].z)
	for q in NB:
		if lx_lo[q] < 8.0:
			LX[q] = (lx_lo[q] + lx_hi[q]) * 0.5
			LZ[q] = (lz_lo[q] + lz_hi[q]) * 0.5
			LC[q] = 1.0
	_fill_by_count(LX, LC)
	_fill_by_count(LZ, LC)
	LX = _smooth(LX, 5)
	LZ = _smooth(LZ, 5)
	for i in nw:
		if part[i] != P_LEG or P[i].y < foot_y:
			continue
		var b := _bin(P[i].y)
		var r := Vector2(absf(P[i].x) - LX[b], P[i].z - LZ[b]).length()
		for q in range(b - 1, b + 2):
			if q >= 0 and q < NB:
				LR[q] = maxf(LR[q], r)
	_fill_gaps(LR, 0.0)
	var LRs := _smooth(LR, 5)

	# ---------- Khuôn thân áo ----------
	# Từ nách trở xuống lấy lớn nhất dồn xuống: vải rủ thẳng từ chỗ nhô nhất (ngực, bả vai).
	var fcap := 9.0
	if female:
		# Ép ngực: mặt trước không nhô quá bụng bao nhiêu.
		var bw := _bin(waist + 0.02)
		fcap = TF[bw] + 0.014
	var SX := TX.duplicate()
	var SF := TF.duplicate()
	var SB := TB.duplicate()
	var run_x := 0.0
	var run_f := -9.0
	var run_b := 9.0
	for b in range(_bin(hull_top), -1, -1):
		run_x = maxf(run_x, TX[b])
		run_f = maxf(run_f, minf(TF[b], fcap))
		run_b = minf(run_b, TB[b])
		SX[b] = run_x
		SF[b] = run_f
		SB[b] = run_b
	SX = _smooth(SX, 3)
	SF = _smooth(SF, 3)
	SB = _smooth(SB, 3)
	# Thân dưới (thắt lưng, quần phần hông): theo thân thật, mượt nhiều.
	var HX := _smooth(TX, 4)
	var HF := _smooth(TF, 4)
	var HB := _smooth(TB, 4)

	var D := PackedVector3Array()
	D.resize(nw)
	var S := PackedFloat32Array()       # độ lòng vải: 0 mặt ngoài, 1 bên trong gấu
	S.resize(nw)
	var lock := PackedByteArray()        # 1 = không làm mượt độ dời (gấu, da, chân)
	lock.resize(nw)
	var cloth := PackedByteArray()
	cloth.resize(nw)

	var long_end: float = land["sleeve_long"]
	var short_end: float = land["sleeve_short"]
	var sl_end := long_end if sleeves else short_end
	var cuff := sl_end - (CUFF_W if sleeves else 0.02)
	var sh_r := ARs[_bin(sx + 0.05)] + 0.012
	var cuff_r := (0.066 if female else 0.074) if sleeves else ARs[_bin(cuff)] + 0.032
	var boot_top := knee - 0.07 if boots else float(land["shoe_top"])
	var tr_end := boot_top + (0.035 if boots else 0.016)    # mép ống quần (giày) / chỗ quần chùng trên ủng
	var thigh_r := LRs[_bin(crotch - 0.04)] + 0.018
	var open_r := (LRs[_bin(boot_top)] + 0.03) if boots else (0.068 if female else 0.076)

	for i in nw:
		var p := P[i]
		var ax := absf(p.x)
		var sgn := 1.0 if p.x >= 0.0 else -1.0
		var d := Vector3.ZERO
		var s := 0.0
		var lk := 0
		var cl := 1
		match part[i]:
			P_SKIN:
				cl = 0
				lk = 1
			P_ARM:
				var b := _bin(ax)
				if ax >= sl_end:
					cl = 0
					lk = 1
				else:
					var c := Vector2(AY[b], AZ[b])
					var q := Vector2(p.y, p.z) - c
					var r := q.length()
					var t := clampf((ax - sx) / maxf(cuff - sx, 0.01), 0.0, 1.0)
					var R := maxf(ARs[b] + 0.012, lerpf(sh_r, cuff_r, t))
					# Nếp dọc ống tay.
					var ang := atan2(q.y, q.x)
					R += 0.0025 * sin(ang * 5.0 + ax * 9.0) * t
					var rr := maxf(R, r + 0.006)
					var dsl := Vector3.ZERO
					if r > 0.001:
						var nq := q / r * (rr - r)
						dsl = Vector3(0.0, nq.x, nq.y)
					if ax > cuff:
						# Miệng tay áo: lượn vào sát da, tô như lòng vải.
						var f := smoothstep(cuff, sl_end, ax)
						dsl = dsl.lerp(N[i] * 0.002, f)
						s = f
						lk = 1
					# Sát vai: chỉ dày hơn da một chút, nối liền với thân áo.
					var w := smoothstep(sx, sx + 0.07, ax)
					d = (N[i] * EASE_TOP).lerp(dsl, w)
			P_TORSO:
				var b := _bin(p.y)
				var neck := collar + 0.01 - maxf(p.z, 0.0) * 0.35 + maxf(-p.z, 0.0) * 0.1
				if p.y > neck:
					cl = 0
					lk = 1
				else:
					var top_d := N[i] * EASE_TOP
					var hull_d := Vector3.ZERO
					if p.y < hull_top:
						var ext := _torso_ext(p.y, b, SX, SF, SB, HX, HF, HB, waist, sash_h, hem, sash, female)
						if p.y < hem:
							# Quần phần hông (dưới vạt áo).
							ext = Vector3(HX[b] + 0.010, HF[b] + 0.010, HB[b] - 0.010)
						elif p.y < hem + HEM_W:
							var f2 := smoothstep(hem + HEM_W, hem, p.y)
							var ext_t := Vector3(HX[b] + 0.010, HF[b] + 0.010, HB[b] - 0.010)
							ext = ext.lerp(ext_t, f2)
							s = f2
							lk = 1
						hull_d = _hull_disp(p, ext, 2.6)
						# Nếp rủ dọc thân áo, rõ dần về phía vạt.
						if p.y >= hem + HEM_W:
							var drape := clampf((hull_top - 0.05 - p.y) / 0.3, 0.0, 1.0)
							var th := atan2(p.x, p.z - (ext.y + ext.z) * 0.5)
							var amp := 0.004 * drape * (0.6 + 0.4 * sin(th * 3.0 + 1.7))
							hull_d += Vector3(sin(th), 0.0, cos(th)) * amp * sin(th * 9.0 + 0.8 * sin(th * 2.0))
					var wt := smoothstep(hull_top, hull_top - 0.08, p.y)
					d = top_d.lerp(hull_d, wt)
					# Viền cổ áo: lượn về da trong 1,2 cm.
					var fn := smoothstep(neck - 0.012, neck, p.y)
					if fn > 0.0:
						d = d.lerp(Vector3.ZERO, fn)
						s = maxf(s, fn * 0.6)
						lk = 1
					if vneck and p.z > 0.0:
						var vin := (p.y - (collar - 0.15)) * 0.3 - ax   # > 0: trong khe cổ chữ V
						var fv := smoothstep(-0.012, 0.0, vin)
						if fv > 0.0:
							d = d.lerp(Vector3.ZERO, fv)
							s = maxf(s, fv * 0.6)
							lk = 1
			P_LEG:
				var b := _bin(p.y)
				var c := Vector2(LX[b], LZ[b])
				var q := Vector2(ax, p.z) - c
				var r := q.length()
				var dir := q / r if r > 0.0001 else Vector2(1, 0)
				if p.y >= tr_end:
					# Ống quần rộng, thẳng.
					var t := clampf((crotch - p.y) / maxf(crotch - tr_end, 0.05), 0.0, 1.0)
					var R := maxf(LRs[b] + 0.014, lerpf(thigh_r, open_r, t))
					var ang := atan2(q.y, q.x)
					R += 0.003 * sin(ang * 7.0 + p.y * 6.0) * (0.4 + 0.6 * t)
					var tgt := c + dir * maxf(R, r + 0.004)
					# Đáy quần thấp: dải dưới háng, mặt trong đùi kéo về giữa → hai ống liền vải.
					var wy := smoothstep(crotch - DROP, crotch - DROP * 0.35, p.y)
					var wi := smoothstep(0.0, 0.6, -dir.x)
					tgt.x = lerpf(tgt.x, 0.006, wy * wi)
					tgt.x = maxf(tgt.x, 0.005)
					d = Vector3(tgt.x * sgn - p.x, 0.0, tgt.y - p.z)
				else:
					# Gấu quần lượn vào giày / ủng; dưới đó là giày (ủng).
					var r_in := r + 0.008
					if boots:
						var shaft := maxf(LRs[b] + 0.010, r + 0.004) + 0.007 * smoothstep(boot_top - 0.03, boot_top, p.y)
						r_in = lerpf(r_in, shaft, smoothstep(ankle + 0.02, ankle + 0.10, p.y))
					var shoe := c + dir * r_in
					var d_in := Vector3(shoe.x * sgn - p.x, 0.0, shoe.y - p.z)
					# Bàn chân: chỉ dày hơn da (đế, mũi giày sửa riêng ở _shoe_toes).
					d_in = (N[i] * 0.005).lerp(d_in, smoothstep(ankle - 0.01, ankle + 0.04, p.y))
					if p.y >= boot_top:
						var t2 := clampf((crotch - tr_end) / maxf(crotch - tr_end, 0.05), 0.0, 1.0)
						var R2 := maxf(LRs[b] + 0.014, lerpf(thigh_r, open_r, t2))
						var tgt2 := c + dir * maxf(R2, r + 0.004)
						var d_out := Vector3(tgt2.x * sgn - p.x, 0.0, tgt2.y - p.z)
						var f3 := smoothstep(tr_end, boot_top, p.y)
						d = d_out.lerp(d_in, f3)
						s = f3 * (0.5 if boots else 1.0)
					else:
						d = d_in
					lk = 1
		D[i] = d
		S[i] = s
		lock[i] = lk
		cloth[i] = cl

	# Làm mượt độ dời ở chỗ nối các phần (vai, nách, háng), giữ nguyên gấu / da.
	for it in 6:
		var nd := D.duplicate()
		for i in nw:
			if lock[i] == 1 or cloth[i] == 0:
				continue
			var acc := Vector3.ZERO
			var cnt := 0
			for k in range(off[i], off[i + 1]):
				acc += D[flat[k]]
				cnt += 1
			if cnt > 0:
				nd[i] = D[i].lerp(acc / float(cnt), 0.5)
		D = nd

	var Q := PackedVector3Array()
	Q.resize(nw)
	for i in nw:
		Q[i] = P[i] + D[i]
	_shoe_toes(Q, P, part, ankle)
	# Mượt lại bàn chân sau khi dựng giày (ngón chân UBC chồng mép, chiếu xong có thể gập mép).
	for it in 6:
		var nq := Q.duplicate()
		for i in nw:
			if part[i] != P_LEG or P[i].y > ankle + 0.03 or P[i].z < 0.0:
				continue
			var acc := Vector3.ZERO
			for k in range(off[i], off[i + 1]):
				acc += Q[flat[k]]
			var cnt := off[i + 1] - off[i]
			if cnt > 0:
				var tg := acc / float(cnt)
				tg.y = maxf(tg.y, Q[i].y - 0.002)
				nq[i] = Q[i].lerp(tg, 0.5)
		Q = nq
	return _commit(base, Q, S, cloth)


## Bề ngang (x), mặt trước (y), mặt sau (z) của áo ở độ cao y.
static func _torso_ext(y: float, b: int, SX: PackedFloat32Array, SF: PackedFloat32Array, SB: PackedFloat32Array,
		HX: PackedFloat32Array, HF: PackedFloat32Array, HB: PackedFloat32Array,
		waist: float, sash_h: float, hem: float, sash: bool, female: bool) -> Vector3:
	var flare := maxf(0.0, (waist if sash else waist + sash_h) - y) * (0.05 if sash else 0.06)
	var loose := Vector3(SX[b] + 0.010 + flare, SF[b] + (0.014 if female else 0.014) + flare * 0.6,
		SB[b] - 0.016 - flare * 0.6)
	if not sash:
		return loose
	# Thắt lưng bó áo lại; trên thắt lưng áo phồng, dưới thắt lưng vạt xoè ra.
	var belt := Vector3(HX[b] + 0.016, HF[b] + 0.018, HB[b] - 0.016)
	var below := Vector3(HX[b] + 0.016 + flare, HF[b] + 0.018 + flare, HB[b] - 0.016 - flare * 0.6)
	var a0 := waist
	var a1 := waist + sash_h
	if y > a1 + 0.05:
		return loose
	if y > a1:
		return belt.lerp(loose, smoothstep(a1, a1 + 0.05, y))
	if y > a0:
		return belt
	return belt.lerp(below, smoothstep(a0, a0 - 0.03, y))


## Chiếu ngang điểm p lên mặt siêu-elip quanh trục giữa người. ext = (nửa rộng, mặt trước, mặt sau).
static func _hull_disp(p: Vector3, ext: Vector3, n: float) -> Vector3:
	var zc := (ext.y + ext.z) * 0.5
	var a := maxf(ext.x, 0.02)
	var bz := maxf((ext.y - ext.z) * 0.5, 0.02)
	var q := Vector2(p.x, p.z - zc)
	var r := q.length()
	if r < 0.0005:
		return Vector3.ZERO
	var dd := q / r
	var t := pow(pow(absf(dd.x) / a, n) + pow(absf(dd.y) / bz, n), -1.0 / n)
	# Gần trục (đáy chậu nhìn xuống) thì không đẩy ngang.
	var k := smoothstep(0.02, 0.06, r)
	var tgt := dd * t
	return Vector3(tgt.x - q.x, 0.0, tgt.y - q.y) * k


## Mũi giày tròn, bè ra, có hộp mũi (bàn chân UBC thon nhọn về ngón cái nên giày trông như mũi nhọn).
## Mỗi lát z phía trước khớp ngón: giữ toạ độ tương đối trong lát, kéo về bề ngang / bề cao của lát khớp ngón,
## thu dần tròn ở mũi.
static func _shoe_toes(Q: PackedVector3Array, P: PackedVector3Array, part: PackedInt32Array, ankle: float) -> void:
	_shoe_side(Q, P, part, ankle, 1.0)
	_shoe_side(Q, P, part, ankle, -1.0)


## Một bên chân (mesh UBC không đối xứng tuyệt đối nên đo riêng từng bên).
static func _shoe_side(Q: PackedVector3Array, P: PackedVector3Array, part: PackedInt32Array, ankle: float, side: float) -> void:
	var feet: Array = []
	var z_tip := -9.0
	for i in P.size():
		if part[i] == P_LEG and P[i].y < ankle + 0.05 and P[i].x * side > 0.0:
			feet.append(i)
			z_tip = maxf(z_tip, P[i].z)
	if feet.is_empty():
		return
	# Lát z (1 cm, cửa sổ ±1): [x nhỏ, x lớn, y thấp, y cao] theo |x|.
	var zb := {}
	for i: int in feet:
		var k0 := int(floor(P[i].z / 0.01))
		for k in range(k0 - 1, k0 + 2):
			var e: Array = zb.get(k, [9.0, -9.0, 9.0, -9.0])
			e[0] = minf(e[0], absf(P[i].x))
			e[1] = maxf(e[1], absf(P[i].x))
			e[2] = minf(e[2], P[i].y)
			e[3] = maxf(e[3], P[i].y)
			zb[k] = e
	var best_k := 0
	var best_w := 0.0
	for k: int in zb:
		var e: Array = zb[k]
		var w: float = e[1] - e[0]
		if w > best_w and k * 0.01 > z_tip - 0.09:
			best_w = w
			best_k = k
	var z_ball := best_k * 0.01 + 0.005
	var eb: Array = zb[best_k]
	var cx_b: float = (eb[0] + eb[1]) * 0.5
	var hw_b := best_w * 0.5 + 0.006
	var sole: float = eb[2]
	var toe_top := sole + 0.040
	var z0 := z_ball - 0.06            # từ mu bàn chân trở ra trước: dựng lại thành giày
	var e0: Array = zb.get(int(floor(z0 / 0.01)), eb)
	var cx0: float = (e0[0] + e0[1]) * 0.5
	var hw0: float = (e0[1] - e0[0]) * 0.5 + 0.005
	var top0: float = e0[3] + 0.004
	for i: int in feet:
		var p := P[i]
		if p.z <= z0 - 0.02:
			continue
		var blend := smoothstep(z0 - 0.02, z0 + 0.01, p.z)
		var v := clampf((p.z - z0) / (z_ball - z0), 0.0, 1.0)
		var cx := lerpf(cx0, cx_b, smoothstep(0.0, 1.0, v))
		var hw := lerpf(hw0, hw_b, smoothstep(0.0, 1.0, v))
		var top := lerpf(top0, toe_top, smoothstep(0.0, 1.0, v))
		var hh := (top - sole) * 0.5
		var c := Vector3(cx, sole + hh, minf(p.z, z_ball))
		# Trước khớp ngón: chiếu trong mặt cắt ngang (x, y); mũi giày: chiếu từ tâm lên nửa siêu-elipxôit (mũi tròn tù).
		var q := Vector3(absf(p.x), p.y, p.z) - c
		var r := q.length()
		var dd := q / r if r > 1e-5 else Vector3(0, -1, 0)
		const NE := 2.6
		var L := maxf((z_tip - z_ball) * 0.9, 0.01)
		var t := pow(pow(absf(dd.x) / hw, NE) + pow(absf(dd.y) / hh, NE) + pow(absf(dd.z) / L, NE), -1.0 / NE)
		var tg := c + dd * t
		var sg := 1.0 if p.x >= 0.0 else -1.0
		Q[i] = Q[i].lerp(Vector3(tg.x * sg, maxf(tg.y, sole - 0.001), tg.z), blend)


## Ghép lại mesh: vị trí mới, pháp tuyến mới ở chỗ có vải, CUSTOM0 = (toạ độ đứng nghỉ gốc, độ lòng vải).
static func _commit(base: Dictionary, Q: PackedVector3Array, S: PackedFloat32Array, cloth: PackedByteArray) -> Array:
	var wid: PackedInt32Array = base["wid"]
	var idx: PackedInt32Array = base["idx"]
	var on: PackedVector3Array = base["n"]
	var ot: PackedFloat32Array = base["t"]
	var ov: PackedVector3Array = base["v"]
	var nw := Q.size()
	var wn := PackedVector3Array()
	wn.resize(nw)
	for t in range(0, idx.size(), 3):
		var pa := Q[wid[idx[t]]]
		var fn := (Q[wid[idx[t + 1]]] - pa).cross(Q[wid[idx[t + 2]]] - pa)
		for e in 3:
			wn[wid[idx[t + e]]] += fn
	var n := ov.size()
	var v2 := PackedVector3Array()
	v2.resize(n)
	var n2 := PackedVector3Array()
	n2.resize(n)
	var t2 := ot.duplicate()
	var rest := PackedFloat32Array()
	rest.resize(n * 4)
	for k in n:
		var i := wid[k]
		v2[k] = Q[i]
		var nn := on[k]
		if cloth[i] == 1 and wn[i].length() > 1e-9:
			var n1 := wn[i].normalized()
			if n1.dot(nn) < -0.2:
				n1 = -n1
			nn = n1
		n2[k] = nn
		var tt := Vector3(ot[k * 4], ot[k * 4 + 1], ot[k * 4 + 2])
		tt = tt - nn * nn.dot(tt)
		if tt.length() < 1e-5:
			tt = nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT)
		tt = tt.normalized()
		t2[k * 4] = tt.x
		t2[k * 4 + 1] = tt.y
		t2[k * 4 + 2] = tt.z
		rest[k * 4] = ov[k].x
		rest[k * 4 + 1] = ov[k].y
		rest[k * 4 + 2] = ov[k].z
		rest[k * 4 + 3] = S[i]
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v2
	out[Mesh.ARRAY_NORMAL] = n2
	out[Mesh.ARRAY_TANGENT] = t2
	out[Mesh.ARRAY_TEX_UV] = base["uv"]
	out[Mesh.ARRAY_BONES] = base["bones"]
	out[Mesh.ARRAY_WEIGHTS] = base["weights"]
	out[Mesh.ARRAY_INDEX] = idx
	out[Mesh.ARRAY_CUSTOM0] = rest
	return out


static func _bin(v: float) -> int:
	return clampi(int(floor(v / BIN)), 0, NB - 1)


static func _filled(n: int, v: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n)
	a.fill(v)
	return a


## Lát không có đỉnh nào lấy theo lát gần nhất có dữ liệu.
static func _fill_gaps(a: PackedFloat32Array, empty: float) -> void:
	var c := PackedFloat32Array()
	c.resize(a.size())
	for i in a.size():
		c[i] = 0.0 if a[i] == empty else 1.0
	_fill_by_count(a, c)


static func _fill_by_count(a: PackedFloat32Array, c: PackedFloat32Array) -> void:
	var n := a.size()
	var last := -1
	for i in n:
		if c[i] > 0.0:
			if last < 0:
				for j in i:
					a[j] = a[i]
			elif i - last > 1:
				for j in range(last + 1, i):
					a[j] = lerpf(a[last], a[i], float(j - last) / float(i - last))
			last = i
	if last >= 0:
		for j in range(last + 1, n):
			a[j] = a[last]


static func _smooth(a: PackedFloat32Array, w: int) -> PackedFloat32Array:
	var o := a.duplicate()
	for i in a.size():
		var s := 0.0
		var c := 0
		for j in range(maxi(0, i - w), mini(a.size(), i + w + 1)):
			s += a[j]
			c += 1
		o[i] = s / float(c)
	return o
