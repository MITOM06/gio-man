class_name ActDefs
extends RefCounted
## Kịch bản các động tác tay cho HumanAct. Mỗi hàm trả về một Dictionary:
##   name, dur (giây), R / L (khung khoá hai tay), spine [[t, gập, vặn trái, nghiêng], ...], head, hips [[t, x, y, z], ...],
##   gun / rod (khẩu súng, que thông tự đặt), ev [[t, mốc], ...], in / out (mờ vào / ra), pull [t0, t1] (lưỡi còn trong vỏ),
##   loop [t0, t1], fin (gọi khi kết thúc, cut = bị ngắt).

const A := [0.0, "a", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, true]


static func a(t: float) -> Array:
	return [t, "a", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, true]


## Khung khoá thường: tay ở p (lòng bàn tay chạm đây), ngón hướng f, lòng bàn tay hướng pm.
static func k(t: float, frame: String, p: Vector3, f: Vector3, pm: Vector3, c := 0.8, stop := false, pole := Vector3.ZERO) -> Array:
	var o := [t, frame, p, f, pm, c, stop]
	if pole != Vector3.ZERO:
		o.append(pole)
	return o


## Tay nắm đúng chuôi / báng của món đang cất (khung "m" hoặc "g").
static func grip(t: float, frame: String, off := Vector3.ZERO, pole := Vector3.ZERO) -> Array:
	var o := [t, frame, off, Vector3.ZERO, Vector3.ZERO, 1.0, true]
	if pole != Vector3.ZERO:
		o.append(pole)
	return o


static func pull(t: float, part: float, pole := Vector3.ZERO) -> Array:
	var o := [t, "p", Vector3(part, 0, 0), Vector3.ZERO, Vector3.ZERO, 1.0, false]
	if pole != Vector3.ZERO:
		o.append(pole)
	return o


static func _slot(h: Human) -> String:
	return str(h.arms()._spec.get("slot", "hong"))


# ---------- Rút / tra kiếm ----------

const POLE_OVER := Vector3(-0.75, 0.55, 0.10)      # khuỷu giơ cao khi với qua vai


## Tay phải vòng ra ngoài vai rồi mới với ra sau lưng.
static func _over(t: float) -> Array:
	return k(t, "c", Vector3(-0.44, 1.60, 0.02), Vector3(0.25, 0.80, -0.50), Vector3(0.75, -0.1, 0.45), 0.35, false, POLE_OVER)


## Tay trái đợi trước bụng, chưa chìa ra đỡ súng khi súng còn ở chỗ đeo.
static func _wait_l(t: float) -> Array:
	return k(t, "c", Vector3(0.10, 1.13, 0.24), Vector3(-0.72, 0.10, 0.68), Vector3(-0.35, 0.80, -0.45), 0.4, true)


static func _pull_cfg(h: Human) -> Dictionary:
	if _slot(h) == "lung":
		return {"dir": Vector3(-0.25, 0.92, 0.30), "max": 0.52 if h.melee_id == "kiem_dai" else 1.0}
	match h.melee_id:
		"riu": return {"dir": Vector3(-0.42, 0.86, 0.30), "max": 1.0}
		"dao": return {"dir": Vector3(-0.80, 0.20, 0.56), "max": 1.0}
		"kiem_dai": return {"dir": Vector3(-0.66, 0.60, 0.46), "max": 0.90}
	return {"dir": Vector3(-0.68, 0.58, 0.45), "max": 1.0}


## Tay trái giữ cổ vỏ (đeo hông).
static func _hold_sheath(h: Human, t0: float, t1: float, t2: float) -> Array:
	if _slot(h) != "hong" or h.melee_id in ["dao", "riu"]:
		return []
	var z: float = float(Weapons.BLADE[h.melee_id].mouth) + 0.075
	return [a(0.0), k(t0, "m", Vector3(-0.011, 0.0, z), Vector3(0, -1, 0), Vector3(1, 0, 0), 0.75, true), k(t1, "m", Vector3(-0.011, 0.0, z), Vector3(0, -1, 0), Vector3(1, 0, 0), 0.75, true), a(t2)]


static func draw(h: Human) -> Dictionary:
	var c := _pull_cfg(h)
	var back := _slot(h) == "lung"
	var hold: float = Weapons.BLADE[Weapons.blade_key(h.melee_id, _slot(h))].hold
	var d := {"name": "draw", "dur": 0.46, "in": 0.05, "out": 0.10, "pull_dir": c.dir, "pull_max": c.max}
	var rig := h.arms()
	var take := func() -> void:
		rig.slide = hold
		rig.hold_melee("R")
		Sfx.play("sword_swing", h.global_position, -15.0, 1.75)
	if back:
		d["dur"] = 0.56
		d["R"] = [a(0.0), _over(0.09), grip(0.18, "m", Vector3.ZERO, POLE_OVER), grip(0.21, "m", Vector3.ZERO, POLE_OVER), pull(0.36, 1.0, POLE_OVER),
			[0.45, "w", Vector3(-0.40, 1.70, 0.22), Vector3(-0.62, 0.35, -0.70), Vector3(-0.30, -0.80, 0.50), 1.0, false], a(0.56)]
		d["pull"] = [0.18, 0.36]
		d["spine"] = [[0.0, 0, 0, 0], [0.18, 0.02, -0.16, -0.08], [0.36, 0.05, 0.05, 0.0], [0.56, 0, 0, 0]]
		d["ev"] = [[0.20, take]]
	else:
		var mid := [0.385, "w", Vector3(-0.36, 1.30, 0.44), Vector3(0.62, 0.20, 0.75), Vector3(0.35, -0.80, -0.10), 1.0, false]
		d["R"] = [a(0.0), grip(0.145, "m"), grip(0.165, "m"), pull(0.30, 1.0), mid, a(0.46)]
		d["pull"] = [0.145, 0.31]
		var l := _hold_sheath(h, 0.13, 0.29, 0.44)
		if not l.is_empty():
			d["L"] = l
		d["spine"] = [[0.0, 0, 0, 0], [0.145, 0.12, 0.40, 0.03], [0.30, 0.02, -0.14, 0.0], [0.46, 0, 0, 0]]
		d["ev"] = [[0.155, take]]
	if hold != 0.0:
		var steps: Array = d.ev
		for i in 5:
			steps.append([0.33 + 0.022 * i, func() -> void: rig.set_slide(hold * (1.0 - (i + 1) / 5.0))])
	d["fin"] = func(cut: bool) -> void:
		rig.set_slide(0.0)
		if not cut and rig.melee_at == "":
			rig.hold_melee("R")
	return d


static func sheathe(h: Human, quick := false) -> Dictionary:
	var c := _pull_cfg(h)
	var back := _slot(h) == "lung"
	var hold: float = Weapons.BLADE[Weapons.blade_key(h.melee_id, _slot(h))].hold
	var rig := h.arms()
	var d := {"name": "sheathe", "dur": 0.80, "in": 0.05, "out": 0.12, "pull_dir": c.dir, "pull_max": c.max}
	var put := func() -> void:
		rig.hold_melee("")
		Sfx.play("ui", h.global_position, -16.0, 0.55)
	if back:
		d["R"] = [a(0.0), [0.18, "w", Vector3(-0.40, 1.66, 0.22), Vector3(-0.55, 0.45, -0.70), Vector3(-0.30, -0.80, 0.50), 1.0, false], pull(0.34, 1.0, POLE_OVER), grip(0.56, "m", Vector3.ZERO, POLE_OVER), grip(0.60, "m", Vector3.ZERO, POLE_OVER), a(0.80)]
		d["pull"] = [0.33, 0.58]
		d["spine"] = [[0.0, 0, 0, 0], [0.34, 0.05, 0.0, 0.0], [0.56, 0.02, -0.14, -0.06], [0.80, 0, 0, 0]]
	else:
		d["R"] = [a(0.0), [0.16, "w", Vector3(-0.36, 1.30, 0.44), Vector3(0.62, 0.20, 0.75), Vector3(0.35, -0.80, -0.10), 1.0, false], pull(0.32, 1.0), grip(0.56, "m"), grip(0.60, "m"), a(0.80)]
		d["pull"] = [0.31, 0.58]
		var l := _hold_sheath(h, 0.24, 0.60, 0.78)
		if not l.is_empty():
			d["L"] = l
		d["spine"] = [[0.0, 0, 0, 0], [0.32, 0.05, -0.08, 0.0], [0.56, 0.12, 0.38, 0.03], [0.80, 0, 0, 0]]
		if not quick:
			d["head"] = [[0.0, 0, 0, 0], [0.30, 0.22, 0.30, 0], [0.55, 0.22, 0.22, 0], [0.80, 0, 0, 0]]
	d["ev"] = [[0.59, put]]
	if hold != 0.0:
		var steps: Array = []
		for i in 5:
			steps.append([0.17 + 0.026 * i, func() -> void: rig.set_slide(hold * (i + 1) / 5.0)])
		d["ev"] = steps + d.ev
	if quick:
		_scale(d, 0.55)
	d["fin"] = func(cut: bool) -> void:
		if not cut or rig.melee_at == "":
			rig.hold_melee("")
		else:
			rig.set_slide(0.0)
	return d


## Chuyển kiếm qua tay kia ở trước bụng (rút súng ngắn mà vẫn giữ kiếm).
static func swap_hand(h: Human, to: String) -> Dictionary:
	var rig := h.arms()
	var d := {"name": "swap_hand", "dur": 0.26, "in": 0.05, "out": 0.10}
	var at := Vector3(0.02, 1.16, 0.34)
	var w := [0.12, "w", at, Vector3(0.10, 0.55, 0.83), Vector3(0.0, -0.83, 0.55), 1.0, true]
	d["R"] = [a(0.0), w, a(0.26)]
	d["L"] = [a(0.0), w.duplicate(), a(0.26)]
	d["ev"] = [[0.12, func() -> void: rig.hold_melee(to)]]
	d["fin"] = func(_cut: bool) -> void: rig.hold_melee(to)
	return d


## Tay trái cầm kiếm tự tra vào vỏ bên hông trái (đeo lưng cũng vậy: vòng qua vai).
static func sheathe_left(h: Human) -> Dictionary:
	var rig := h.arms()
	var pole := Vector3(0.70, 0.10, -0.70)
	var d := {"name": "sheathe", "dur": 0.62, "in": 0.05, "out": 0.12, "pull_dir": Vector3(0.30, 0.86, 0.42), "pull_max": 0.80, "side": "L"}
	d["L"] = [a(0.0), pull(0.20, 1.0, pole), grip(0.40, "m", Vector3.ZERO, pole), grip(0.44, "m", Vector3.ZERO, pole), a(0.62)]
	d["pull"] = [0.19, 0.42]
	d["spine"] = [[0.0, 0, 0, 0], [0.24, 0.06, 0.16, 0.0], [0.42, 0.10, 0.22, 0.04], [0.62, 0, 0, 0]]
	d["ev"] = [[0.43, func() -> void:
		rig.hold_melee("")
		Sfx.play("ui", h.global_position, -16.0, 0.55)]]
	d["fin"] = func(cut: bool) -> void:
		if not cut:
			rig.hold_melee("")
	return d


# ---------- Súng: lấy ra / cất đi ----------

static func _gun_back(h: Human) -> bool:
	return bool(Weapons.GUNS[h.gun_id].two)


static func draw_gun(h: Human) -> Dictionary:
	var rig := h.arms()
	var d := {"name": "draw_gun", "in": 0.05, "out": 0.10}
	var take := func() -> void:
		rig.hold_gun("R")
		Sfx.play("ui", h.global_position, -18.0, 0.7)
	if _gun_back(h):
		d["dur"] = 0.52
		d["R"] = [a(0.0), _over(0.08), grip(0.16, "g", Vector3.ZERO, POLE_OVER), grip(0.18, "g", Vector3.ZERO, POLE_OVER),
			[0.30, "v", Vector3(-0.34, 1.74, 0.02), Vector3(0.05, -0.90, -0.42), Vector3(-0.90, -0.05, 0.0), 1.0, false, POLE_OVER],
			[0.41, "v", Vector3(-0.36, 1.44, 0.24), Vector3(-0.86, -0.12, 0.50), Vector3(-0.10, 1.0, 0.0), 1.0, false], a(0.52)]
		d["L"] = [a(0.0), _wait_l(0.10), _wait_l(0.38), a(0.52)]
		d["spine"] = [[0.0, 0, 0, 0], [0.17, 0.04, -0.18, -0.08], [0.32, 0.06, 0.02, 0.0], [0.52, 0, 0, 0]]
		d["ev"] = [[0.175, take]]
	else:
		d["dur"] = 0.36
		var chest := h.arms().gun_slot == "nguc"
		d["R"] = [a(0.0), grip(0.13, "g"), grip(0.145, "g"), grip(0.20, "g", Vector3(0, 0, -0.12)),
			[0.27, "v", Vector3(-0.20, 1.34 if chest else 1.24, 0.36), Vector3(0.45, 0.05, 0.90), Vector3(0.0, 1.0, 0.0), 1.0, false], a(0.36)]
		(d.R[3] as Array)[6] = false
		d["L"] = [a(0.0), _wait_l(0.08), _wait_l(0.22), a(0.36)]
		d["spine"] = [[0.0, 0, 0, 0], [0.13, 0.03, 0.12, 0], [0.36, 0, 0, 0]]
		d["ev"] = [[0.14, take]]
	d["fin"] = func(cut: bool) -> void:
		if not cut and rig.gun_at == "":
			rig.hold_gun("R")
	return d


static func stow_gun(h: Human) -> Dictionary:
	var rig := h.arms()
	var d := {"name": "stow_gun", "in": 0.05, "out": 0.12}
	var put := func() -> void:
		rig.hold_gun("")
		Sfx.play("ui", h.global_position, -18.0, 0.5)
	if _gun_back(h):
		d["dur"] = 0.70
		d["R"] = [a(0.0), [0.16, "v", Vector3(-0.36, 1.44, 0.24), Vector3(-0.86, -0.12, 0.50), Vector3(-0.10, 1.0, 0.0), 1.0, false],
			[0.31, "v", Vector3(-0.34, 1.74, 0.02), Vector3(0.05, -0.90, -0.42), Vector3(-0.90, -0.05, 0.0), 1.0, false, POLE_OVER],
			grip(0.47, "g", Vector3.ZERO, POLE_OVER), grip(0.51, "g", Vector3.ZERO, POLE_OVER), a(0.70)]
		d["L"] = [a(0.0), a(0.70)]
		d["spine"] = [[0.0, 0, 0, 0], [0.31, 0.05, 0.0, 0], [0.47, 0.03, -0.16, -0.08], [0.70, 0, 0, 0]]
		d["ev"] = [[0.49, put]]
	else:
		d["dur"] = 0.50
		d["R"] = [a(0.0), grip(0.20, "g", Vector3(0, 0, -0.13)), grip(0.30, "g"), grip(0.33, "g"), a(0.50)]
		(d.R[1] as Array)[6] = false
		d["spine"] = [[0.0, 0, 0, 0], [0.30, 0.04, 0.10, 0], [0.50, 0, 0, 0]]
		d["ev"] = [[0.32, put]]
	d["fin"] = func(cut: bool) -> void:
		if not cut or rig.gun_at == "":
			rig.hold_gun("")
	return d


# ---------- Nạp đạn súng đá lửa ----------

## Nạp một phát đạn đúng thứ tự: hạ súng xuống tay trái → lấy vỏ đạn giấy ở hộp bên hông phải → cắn rách → mồi thuốc vào
## chảo → đổ thuốc, nhét đạn vào nòng → rút que thông → nện → cắm que về chỗ → lên cò → đưa súng về.
## dur = đúng thời gian nạp của khẩu súng; nơi gọi đẩy tiến độ bằng HumanAct.seek (chạy / bị đánh thì ngừng rồi làm tiếp).
static func load_gun(h: Human, dur: float) -> Dictionary:
	var g: Dictionary = Weapons.GUN_POINTS[h.gun_id]
	var rig := h.arms()
	var act := h.acts()
	var muz: Vector3 = g.muzzle
	var small := h.gun_id == "sung_ngan"
	var long_ := h.gun_id == "sung_truong"
	var rod_len: float = float(g.rod[2]) - float(g.rod[1])
	var d := {"name": "reload", "kind": "reload", "dur": 1.0, "in": 0.03, "out": 0.12}
	# Hai thế cầm: `lv` mồi thuốc (súng ngang tầm bụng, ổ khoá ngửa ra trước mặt) rồi `up` nhồi (nòng dựng lên, súng dài thì
	# báng hạ xuống cạnh đùi trái, miệng nòng vừa tầm tay). Súng ngắn chỉ cần một thế dựng.
	var up_d := Vector3(-0.10, 0.93, 0.35) if small else (Vector3(-0.45, 0.75, 0.49) if long_ else Vector3(-0.40, 0.80, 0.45))
	var up_o := Vector3(0.07, 1.20, 0.31) if small else (Vector3(0.02, 1.31, 0.48) if long_ else Vector3(0.02, 1.33, 0.47))
	var up_at := Vector3.ZERO if small else muz        # súng dài: neo ở miệng nòng (thân có cúi thì miệng nòng vẫn trước ngực)
	var up_t := Vector3(-0.35, 0.30, -0.90) if small else Vector3(0.20, 0.55, -0.80)
	var lv_d := up_d if small else Vector3(0.38, 0.30, 0.87)
	var lv_o := up_o if small else Vector3(-0.09, 1.10, 0.27)
	var lv_t := up_t if small else Vector3(-0.10, 0.95, -0.30)
	d["gun"] = [[0.0, "R", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO], [0.075, "c", lv_o, lv_d, lv_t], [0.315, "c", lv_o, lv_d, lv_t], [0.360, "c", up_o, up_d, up_t, up_at], [0.862, "c", up_o, up_d, up_t, up_at],
		[0.893, "c", lv_o + (Vector3(-0.08, 0.06, 0.02) if small else Vector3.ZERO), Vector3(0.12, 0.55, 0.83) if small else lv_d, Vector3(0, 0.83, -0.55) if small else lv_t],
		[0.935, "c", lv_o + (Vector3(-0.09, 0.08, 0.03) if small else Vector3(0.0, 0.08, 0.02)), Vector3(0.12, 0.42, 0.90) if small else lv_d, Vector3(0, 0.88, -0.45)], [1.0, "R", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]]
	# Tay trái: đỡ dưới ốp gỗ lúc súng ngang, ôm thân súng lúc súng dựng.
	var wrap_f := Vector3(0, -1, 0.05)
	var wrap_p := Vector3(-1, 0, 0)
	if small:
		var lh := Vector3(0.018, 0.052, 0.045)
		d["L"] = [a(0.0), k(0.055, "G", lh, wrap_f, wrap_p, 0.85, true), k(0.95, "G", lh, wrap_f, wrap_p, 0.85, true), a(1.0)]
	else:
		var under := Vector3(0.0, 0.030, 0.30 if long_ else 0.20)
		var ufi := Vector3(-0.72, 0.12, 0.66)
		var hug := Vector3(0.017, 0.056, 0.60 if long_ else 0.22)
		d["L"] = [a(0.0), k(0.055, "G", under, ufi, Vector3.UP, 0.6, true), k(0.315, "G", under, ufi, Vector3.UP, 0.6, true), k(0.360, "G", hug, wrap_f, wrap_p, 0.85, true),
			k(0.862, "G", hug, wrap_f, wrap_p, 0.85, true), k(0.893, "G", under, ufi, Vector3.UP, 0.6, true), k(0.95, "G", under, ufi, Vector3.UP, 0.6, true), a(1.0)]
	# Tay phải.
	var pouch := Vector3(-0.152, 0.985, 0.125)
	var mouth := Vector3(-0.035, 1.622, 0.128)
	var pan: Vector3 = g.pan
	var rod_y: float = g.rod[0]
	var f_pinch := Vector3(0.80, -0.12, -0.55)        # chụm ngón trên miệng nòng (toạ độ súng)
	var pm_pinch := Vector3(0.30, 0.05, -0.90)
	var r: Array = [a(0.0), [0.05, "G", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 1.0, false],
		k(0.115, "h", pouch, Vector3(0.18, -0.95, 0.05), Vector3(0.45, 0.0, -0.85), 0.55, true),
		k(0.145, "h", pouch + Vector3(0, 0.03, 0.01), Vector3(0.18, -0.95, 0.05), Vector3(0.45, 0.0, -0.85), 0.8, true),
		k(0.205, "H", mouth + Vector3(-0.045, -0.025, 0.030), Vector3(0.88, 0.42, -0.20), Vector3(0.15, 0.05, -0.98), 0.8, true),
		k(0.235, "H", mouth + Vector3(-0.055, -0.045, 0.045), Vector3(0.88, 0.42, -0.20), Vector3(0.15, 0.05, -0.98), 0.8, false),
		k(0.285, "G", pan + Vector3(-0.030, 0.050, 0.0), Vector3(0.80, -0.55, 0.10), Vector3(0.45, -0.85, 0.0), 0.8, true),
		k(0.310, "G", pan + Vector3(-0.026, 0.040, 0.0), Vector3(0.80, -0.55, 0.10), Vector3(0.45, -0.85, 0.0), 0.8, true),
		k(0.372, "G", muz + Vector3(-0.055, 0.0, 0.050), f_pinch, pm_pinch, 0.8, true),
		k(0.408, "G", muz + Vector3(-0.050, 0.0, 0.028), f_pinch, pm_pinch, 0.8, true)]
	# Que thông: súng dài phải rút hai nhịp, mỗi nhịp tay trượt xuống nắm lại.
	var rod: Array = [[0.0, 0.0, g.rod[2], 0.0], [0.445, 0.0, g.rod[2], 0.0]]
	var fr := Vector3(1.0, 0.0, 0.10)                 # nắm quanh que: ngón vắt sang trái, ngón cái hướng lên
	var pr := Vector3(0.0, 0.0, 0.0)
	fr = Vector3(0.30, -0.95, 0.0)
	pr = Vector3(0.95, 0.30, 0.0)
	var on_rod := func(t: float, z_on: float, stop := true) -> Array:
		return k(t, "q", Vector3(-0.004, 0.0, z_on), fr, pr, 0.95, stop)
	var seat := muz.z + 0.02                          # đầu loe khi que đã nện tới đáy
	if long_:
		var half := rod_len * 0.52
		r.append_array([on_rod.call(0.445, -0.02), on_rod.call(0.475, -0.02), on_rod.call(0.495, -0.31), on_rod.call(0.530, -0.33),
			on_rod.call(0.560, -0.36), on_rod.call(0.600, -0.31), on_rod.call(0.620, -0.03), on_rod.call(0.660, -0.03), on_rod.call(0.685, -0.03), on_rod.call(0.705, -0.03),
			on_rod.call(0.735, -0.04), on_rod.call(0.752, -0.36), on_rod.call(0.785, -0.37), on_rod.call(0.815, -0.31), on_rod.call(0.840, -0.05), on_rod.call(0.862, -0.02)])
		rod.append_array([[0.475, 0.0, float(g.rod[2]) + half - 0.06, 0], [0.495, 0.0, float(g.rod[2]) + half - 0.06, 0], [0.530, 0.0, float(g.rod[2]) + rod_len, 0], [0.560, 1.0, muz.z + rod_len + 0.01, 0],
			[0.600, 1.0, muz.z + 0.36, 0], [0.620, 1.0, muz.z + 0.36, 0], [0.660, 1.0, seat + 0.04, 0], [0.685, 1.0, seat + 0.16, 0], [0.705, 1.0, seat + 0.04, 0],
			[0.735, 1.0, muz.z + 0.42, 0], [0.752, 1.0, muz.z + 0.42, 0], [0.785, 1.0, muz.z + rod_len + 0.01, 0], [0.815, 0.0, float(g.rod[2]) + rod_len * 0.45, 0], [0.840, 0.0, float(g.rod[2]) + rod_len * 0.30, 0], [0.862, 0.0, g.rod[2], 0], [1.0, 0.0, g.rod[2], 0]])
	else:
		var hz := -0.025
		r.append_array([on_rod.call(0.440, hz), on_rod.call(0.500, hz), on_rod.call(0.545, hz), on_rod.call(0.600, hz), on_rod.call(0.645, hz), on_rod.call(0.690, hz),
			on_rod.call(0.745, hz), on_rod.call(0.790, hz), on_rod.call(0.840, hz)])
		var out_z := muz.z + rod_len + 0.012
		rod.append_array([[0.500, 0.0, float(g.rod[2]) + rod_len + 0.01, 0], [0.545, 1.0, out_z, 0], [0.600, 1.0, seat + 0.035, 0], [0.645, 1.0, seat + rod_len * 0.55, 0], [0.690, 1.0, seat + 0.035, 0],
			[0.745, 1.0, out_z, 0], [0.790, 0.0, float(g.rod[2]) + rod_len + 0.01, 0], [0.840, 0.0, g.rod[2], 0], [1.0, 0.0, g.rod[2], 0]])
	d["rod"] = rod
	# Lên cò: ngón cái móc mỏ cò kéo ra sau, rồi tay nắm lại cổ báng.
	r.append_array([k(0.903, "G", (g.cock as Vector3) + Vector3(-0.016, 0.012, 0.012), Vector3(0.75, -0.62, 0.25), Vector3(0.66, 0.74, 0.0), 0.6, true),
		k(0.926, "G", (g.cock as Vector3) + Vector3(-0.016, 0.004, -0.016), Vector3(0.75, -0.62, 0.25), Vector3(0.66, 0.74, 0.0), 0.7, true),
		[0.958, "G", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 1.0, true], a(1.0)])
	d["R"] = r
	d["spine"] = [[0.0, 0, 0, 0], [0.08, 0.10, 0.10, 0], [0.20, 0.02, 0.05, 0], [0.30, 0.12, 0.10, 0], [0.86, 0.10, 0.08, 0], [1.0, 0, 0, 0]]
	d["head"] = [[0.0, 0, 0, 0], [0.09, 0.24, 0.12, 0], [0.18, 0.02, -0.16, 0.05], [0.235, 0.0, -0.05, 0.05], [0.30, 0.28, 0.14, 0], [0.84, 0.20, 0.10, 0], [1.0, 0, 0, 0]]
	var say := func(snd: String, vol: float, pit: float) -> void:
		if not act.mute:
			Sfx.play(snd, h.global_position, vol, pit)
	var in_hand := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)).rotated(Vector3.UP, 0.0), Vector3(-0.030, 0.128, 0.012))
	d["ev"] = [
		[0.002, func() -> void:
			rig.hold_gun("free")
			rig.set_lock(false, false)],
		[0.130, func() -> void: act.prop("dan", "vien_dan", "R", in_hand)],
		[0.215, func() -> void: say.call("footstep2", -20.0, 1.9)],
		[0.298, func() -> void: say.call("ui", -20.0, 1.5)],
		[0.412, func() -> void: act.prop("dan", "", "", Transform3D.IDENTITY)],
		[0.440, func() -> void:
			rig.set_lock(false, true)
			act.prop("rod", "que_" + h.gun_id, "", Transform3D.IDENTITY)
			if dur > 1.2: say.call("reload", -13.0, 1.15)],
		[0.600 if not long_ else 0.660, func() -> void: say.call("reload", -15.0, 0.85)],
		[0.690 if not long_ else 0.705, func() -> void: say.call("reload", -13.0, 0.80)],
		[0.840 if not long_ else 0.862, func() -> void:
			act.prop("rod", "", "", Transform3D.IDENTITY)
			rig.set_lock(false, false)],
		[0.922, func() -> void:
			rig.set_lock(true, false)
			say.call("reload", -9.0, 1.7)],
		[0.985, func() -> void: rig.hold_gun("R")]]
	d["fin"] = func(cut: bool) -> void:
		rig.set_lock(not cut, false)
		if rig.gun_at == "free":
			rig.hold_gun("R")
	return d


## Co giãn cả kịch bản theo hệ số thời gian.
static func _scale(d: Dictionary, f: float) -> Dictionary:
	d["dur"] = float(d.dur) * f
	for key: String in ["R", "L", "spine", "head", "hips", "gun", "rod", "ev"]:
		if d.has(key):
			var out: Array = []
			for e: Array in d[key]:
				var c := e.duplicate()
				c[0] = float(e[0]) * f
				out.append(c)
			d[key] = out
	for key2: String in ["pull", "loop"]:
		if d.has(key2):
			d[key2] = [float(d[key2][0]) * f, float(d[key2][1]) * f]
	return d
