class_name FootActs
extends RefCounted
## Động tác tay của mấy việc lặt vặt lúc đi bộ mà trước đây chỉ có tiếng / con số: ăn thịt, huýt sáo, giơ ống nhòm, thổi tiêu,
## ném đồ. Khung khoá theo HumanAct (xem đầu file đó và ActDefs). Toạ độ H: model lúc đứng nghỉ, đi theo đầu.

const EAT_LEN := 2.5
const BLOW_AT := 0.42           # tiêu rời ống sau chừng này giây
const SPY_IN := 0.38            # đưa ống nhòm lên mắt mất chừng này giây
const EYE := Vector3(-0.033, 1.615, 0.135)


static func a(t: float) -> Array:
	return ActDefs.a(t)


## Ăn thịt nướng: rút trong túi ra, cắn ba miếng.
static func eat(h: Human, on_bite: Callable) -> Dictionary:
	var act := h.acts()
	var f := Vector3(0.80, 0.34, -0.20)
	var p := Vector3(0.10, 0.10, -0.98)
	var near := Vector3(-0.075, 1.455, 0.185)
	var far := Vector3(-0.115, 1.405, 0.275)
	var R: Array = [a(0.0), ActDefs._stash(0.26)]
	var head: Array = [[0.0, 0, 0, 0], [0.40, 0.02, 0, 0]]
	for i in 3:
		var t := 0.62 + i * 0.54
		R.append(ActDefs.k(t, "H", near, f, p, 0.9, true))
		R.append(ActDefs.k(t + 0.10, "H", near, f, p, 0.9, true))
		R.append(ActDefs.k(t + 0.30, "H", far, f, p, 0.9))
		head.append_array([[t, 0.14, -0.05, 0], [t + 0.10, 0.12, -0.05, 0.04], [t + 0.22, -0.02, 0.06, -0.03], [t + 0.34, 0.03, 0.0, 0]])
	R.append(ActDefs._stash(2.20))
	R.append(a(EAT_LEN))
	head.append([EAT_LEN, 0, 0, 0])
	return {"name": "an", "kind": "vat", "dur": EAT_LEN, "in": 0.06, "out": 0.2, "R": R, "head": head,
		"ev": [[0.26, func() -> void: act.prop("thit", "thit", "R", Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-0.045, 0.075, 0.045)))],
			[0.66, on_bite], [2.20, func() -> void: act.drop_props()]]}


## Hai ngón tay đưa lên môi huýt một hơi.
static func whistle(blow: Callable) -> Dictionary:
	var f := Vector3(0.50, 0.55, -0.67)
	var p := Vector3(0.55, -0.80, -0.25)
	var at := Vector3(-0.075, 1.478, 0.225)
	return {"name": "huyt", "kind": "vat", "dur": 0.95, "in": 0.06, "out": 0.18,
		"R": [a(0.0), ActDefs.k(0.24, "H", at, f, p, 0.35, true), ActDefs.k(0.66, "H", at, f, p, 0.35, true), a(0.95)],
		"head": [[0.0, 0, 0, 0], [0.24, -0.06, 0, 0], [0.60, -0.10, 0, 0], [0.95, 0, 0, 0]],
		"spine": [[0.0, 0, 0, 0], [0.24, -0.05, 0, 0], [0.60, 0.06, 0, 0], [0.95, 0, 0, 0]],
		"ev": [[0.26, blow]]}


## Giơ ống nhòm lên mắt phải rồi giữ (loop) tới khi nơi gọi bảo cất: đặt def.erase("loop").
static func spy(h: Human) -> Dictionary:
	var act := h.acts()
	var fr := Vector3(0.50, 0.80, 0.33)
	var fl := Vector3(-0.50, 0.80, 0.33)
	var pr := Vector3(0.62, 0.55, -0.25)
	var pl := Vector3(-0.62, 0.62, -0.10)
	var r := EYE + Vector3(-0.012, -0.020, 0.110)
	var l := EYE + Vector3(0.010, -0.030, 0.330)
	var held := SPY_IN + 1.0          # giữ thì lặp đoạn này; tới held trở đi là hạ xuống, cất
	return {"name": "nhom", "kind": "vat", "dur": held + 0.45, "loop": [SPY_IN, held], "in": 0.06, "out": 0.2,
		"R": [a(0.0), ActDefs._stash(0.16), ActDefs.k(SPY_IN, "H", r, fr, pr, 0.85, true), ActDefs.k(held, "H", r, fr, pr, 0.85, true), ActDefs._stash(held + 0.24), a(held + 0.45)],
		"L": [a(0.0), a(0.14), ActDefs.k(SPY_IN, "H", l, fl, pl, 0.8, true), ActDefs.k(held, "H", l, fl, pl, 0.8, true), a(held + 0.35)],
		"head": [[0.0, 0, 0, 0], [SPY_IN, 0.02, 0, -0.05], [held, 0.02, 0, -0.05], [held + 0.4, 0, 0, 0]],
		"ev": [[0.16, func() -> void: act.prop("nhom", "ong_nhom", "R", ActDefs._in_palm("R", 0.075, 0.035))],
			[SPY_IN - 0.05, func() -> void: act.prop_head("nhom", "ong_nhom", Transform3D(Basis.IDENTITY, EYE + Vector3(0, 0, 0.012)))],
			[held + 0.24, func() -> void: act.drop_props()]]}


## Thổi tiêu: hai tay nâng ống lên miệng, hóp ngực thổi một hơi.
static func blow(h: Human) -> Dictionary:
	var act := h.acts()
	var mouth := Vector3(0.0, 1.520, 0.150)
	var r := mouth + Vector3(-0.012, -0.016, 0.085)
	var l := mouth + Vector3(0.010, -0.020, 0.360)
	var fr := Vector3(0.45, 0.83, 0.33)
	var fl := Vector3(-0.45, 0.83, 0.33)
	var pr := Vector3(0.62, 0.55, -0.25)
	var pl := Vector3(-0.62, 0.62, -0.10)
	return {"name": "thoi", "kind": "vat", "dur": 0.95, "in": 0.05, "out": 0.18,
		"R": [a(0.0), ActDefs._stash(0.12), ActDefs.k(0.28, "H", r, fr, pr, 0.85, true), ActDefs.k(0.60, "H", r, fr, pr, 0.85, true), ActDefs._stash(0.80), a(0.95)],
		"L": [a(0.0), ActDefs.k(0.28, "H", l, fl, pl, 0.8, true), ActDefs.k(0.60, "H", l, fl, pl, 0.8, true), a(0.88)],
		"spine": [[0.0, 0, 0, 0], [0.34, -0.10, 0, 0], [BLOW_AT, 0.08, 0, 0], [0.60, 0.05, 0, 0], [0.95, 0, 0, 0]],
		"ev": [[0.12, func() -> void: act.prop("ong", "ong_thoi", "R", ActDefs._in_palm("R", 0.075, 0.030))],
			[0.24, func() -> void: act.prop_head("ong", "ong_thoi", Transform3D(Basis.IDENTITY, mouth))],
			[0.80, func() -> void: act.drop_props()]]}


## Ném: món đồ nằm trong tay phải tới lúc buông (tay vung theo hoạt cảnh OverhandThrow).
static func toss(h: Human, item: String, release: float, dur: float) -> Dictionary:
	var act := h.acts()
	var d := {"name": "nem", "kind": "vat", "dur": dur, "in": 0.05, "out": 0.12, "R": [a(0.0), a(dur)], "ev": []}
	if item != "":
		d.ev = [[0.02, func() -> void: act.prop("mon", item, "R", ArmsRig.melee_in_hand("R") if item == "dao" else ActDefs._in_palm("R", 0.075, 0.035))], [release, func() -> void: act.drop_props()]]
	return d


## Nạp pháo ở đuôi nòng (lặp cho tới khi nạp xong): chọc lỗ mồi cho thông, nhồi thuốc mồi. Khung "o" = lỗ mồi trên nòng, +Z theo
## hướng nòng, +Y lên trên, +X bên trái người đứng sau pháo (act.obj, World đặt mỗi khung hình).
static func prime(h: Human) -> Dictionary:
	var act := h.acts()
	var f := Vector3(0.10, -0.86, 0.50)
	var p := Vector3(0.62, -0.30, -0.72)
	var up := Vector3(-0.02, 0.235, -0.085)
	var down := Vector3(-0.02, 0.165, -0.085)
	var pour := Vector3(-0.05, 0.115, -0.060)
	var fp := Vector3(0.25, -0.35, 0.90)
	var pp := Vector3(0.50, -0.86, 0.05)
	var rest := Vector3(0.10, 0.005, -0.16)
	var fl := Vector3(-0.25, -0.12, 0.96)
	var pl := Vector3(-0.35, -0.94, 0.0)
	return {"name": "phao", "kind": "vat", "dur": 4.2, "loop": [0.45, 4.0], "in": 0.15, "out": 0.25,
		"hips": [[0.0, 0, 0, 0], [0.45, 0, -0.03, 0.12], [4.2, 0, -0.03, 0.12]],
		"spine": [[0.0, 0, 0, 0], [0.45, 0.30, 0, 0], [0.85, 0.62, 0.10, 0], [1.85, 0.62, 0.10, 0], [2.30, 0.34, 0, 0], [2.75, 0.62, 0.10, 0], [3.50, 0.62, 0.10, 0], [4.0, 0.30, 0, 0], [4.2, 0.30, 0, 0]],
		"R": [a(0.0), ActDefs._stash(0.45), ActDefs.k(0.85, "o", up, f, p, 0.7), ActDefs.k(1.05, "o", down, f, p, 0.7, true), ActDefs.k(1.25, "o", up, f, p, 0.7),
			ActDefs.k(1.45, "o", down, f, p, 0.7, true), ActDefs.k(1.85, "o", up, f, p, 0.7), ActDefs._stash(2.30),
			ActDefs.k(2.75, "o", pour, fp, pp, 0.55, true), ActDefs.k(3.10, "o", pour + Vector3(0.03, -0.02, 0), fp, pp, 0.35), ActDefs.k(3.50, "o", pour, fp, pp, 0.35, true), ActDefs._stash(4.0), ActDefs._stash(4.2)],
		"L": [a(0.0), ActDefs.k(0.45, "o", rest, fl, pl, 0.35, true), ActDefs.k(4.2, "o", rest, fl, pl, 0.35, true)],
		"ev": [[0.47, func() -> void: act.prop("que", "que_cay", "R", ActDefs._pinched("R"))], [2.30, func() -> void: act.drop_props()]]}
