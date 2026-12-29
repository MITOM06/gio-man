class_name HouseCam
extends RefCounted
## AQ1 (28/12): máy quay ngôi thứ ba khi người chơi đứng trong nhà (nhà dân, dinh thự, quán rượu, nhà lớn).
## Ngoài trời CamGuard dò đúng một chùm tia sau gáy: trống thì giãn, vướng thì thu NGAY. Trong phòng hẹp thì cách đó giật: mép
## tủ, khung cửa quét ngang chùm tia làm tay máy ngắn đi cả mét trong một khung rồi bò ra, rồi lại ngắn.
## Ở đây dò thêm một quạt tia hai bên và trên dưới: vật chắn còn lệch một góc thì tay máy đã ngắn dần từ trước (mỗi rad lệch cho
## thêm SLOPE mét), nên lúc nó tới đúng sau gáy thì máy quay đã ở trước nó rồi. Vẫn giữ một chốt cứng: không bao giờ ở sau tường.
## Chốt đó chỉ dò khối va chạm: nhà đã mở thì tường, đồ đều có khối riêng, còn lưới vỏ ngoài (gờ cửa, mái hắt) làm giật vô cớ.
## Tay máy ngắn thì người mờ dần (fade), không bật tắt.

const WANT := 3.0              # tay máy trong nhà dân
const WANT_BIG := 3.7          # dinh thự, nhà lớn
const SLOPE := 1.8             # m / rad
const PAD := 0.20              # khoảng hở trước vật chắn (near plane 0,12, fov 65)
const YAW_STEP := 0.075         # quạt ngang dày: mép vách ngăn 14 cm nhìn dọc cũng không lọt giữa hai tia
const YAW_N := 19
const ROW := 0.10              # rad
const DOOR_R := 3.2            # ngoài trời, cách cửa đang mở chừng này thì tay máy đã theo luật trong nhà
const PITCH := [0.08, -0.08, 0.16, -0.16, 0.26, -0.26, 0.38, -0.38, 0.52, -0.52, 0.7, -0.7]
const ROW2 := 0.22             # AR3: hàng tia rộng hơn: quả cầu quanh máy quay (0,14 m) quệt trúng tay vịn, mép lỗ thang ở gần mà hai hàng trên bỏ sót
const LEAD := 0.2              # AR3: giây. Đang lên thang thì dò trước từ chỗ đầu sắp tới: mép sàn trên hạ xuống rất nhanh
const SHOW_WAIT := 0.45        # AR3: đủ dài chừng này giây rồi người mới hiện lại, khỏi vừa mờ đã hiện
const IN_MAX := 7.0            # m/s lúc thu vào
const OUT_MAX := 1.9           # m/s lúc giãn ra
const FADE := [0.62, 0.86]     # tay máy ngắn hơn [0]: người mờ đi; dài hơn [1]: hiện lại

static var hold := 0.0         # vừa thu vào: đợi một nhịp rồi mới giãn, khỏi thở ra hít vào
static var _shown := 1.0
static var _gone := false
static var _long := 0.0
static var _last := -999
static var _parts: Array = []


## Tay máy muốn dài bao nhiêu ở chỗ đang đứng; -1 = không ở trong nhà nào.
static func reach(ch: PlayerCharacter) -> float:
	if ch.ship != null or ch.level != "land" or ch.world == null:
		return -1.0
	var h := ch.world.get("halls") as Halls
	if h == null:
		return -1.0
	var L := h.homes.here if not h.homes.here.is_empty() else _doorway(h.homes, ch.global_position)
	var now := Engine.get_physics_frames()
	if not L.is_empty():
		_last = now
		return WANT_BIG if HouseShell.manor(L["h"]) else WANT
	if not h.inn.here.is_empty():
		return WANT
	if not h.inside.is_empty():
		return 4.6
	return 4.6 if now - _last < 100 else -1.0      # vừa bước ra: giãn dần bằng luật trong nhà chừng 1,5 giây, không bung ra một phát


## Căn nhà có cửa đang mở ngay trước mặt (người còn ở ngoài thềm).
static func _doorway(B: Burglary, p: Vector3) -> Dictionary:
	for id: String in B.live:
		var L: Dictionary = B.live[id]
		if p.distance_squared_to((L["xf"] as Transform3D).origin) > 400.0:
			continue
		for e: Dictionary in L["entries"]:
			if str(e.get("st", "")) == "mo" and p.distance_to(B._ep(L, e, 0.0, 0.0)) < DOOR_R:
				return L
	return {}


## Độ dài tay máy cho khung này. head: đầu người, basis: hướng tay máy (+Z ra sau lưng), len: đang dài bao nhiêu.
static func step(ch: PlayerCharacter, head: Vector3, basis: Basis, len: float, want: float, delta: float) -> float:
	var space := ch.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.from = head
	var soft := want
	var fan: Array = []
	for i in YAW_N * 2 + 1:        # hai hàng tia trên dưới tầm nhìn một chút: mép trên tủ, xà cửa vừa chạm cũng thấy trước
		var a := (i - YAW_N) * YAW_STEP
		if absf(a) * SLOPE < want:
			fan.append(Vector3(a, ROW, absf(a)))
			fan.append(Vector3(a, -ROW, absf(a)))
	for dp: float in PITCH:
		fan.append(Vector3(0.0, dp, absf(dp)))
	for i in 13:
		var a2 := (i - 6) * YAW_STEP * 2.0
		fan.append(Vector3(a2, ROW2, absf(a2)))
		fan.append(Vector3(a2, -ROW2, absf(a2)))
	for f: Vector3 in fan:
		var dir := (Basis(Vector3.UP, f.x) * basis * Basis(Vector3.RIGHT, f.y)).z
		q.to = head + dir * (want + 0.5)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var d := head.distance_to(hit["position"])
		# Tường xiên thì phải dừng sớm hơn mới đủ hở, xiên quá thì thôi.
		d -= PAD / clampf(-dir.dot(hit["normal"]), 0.45, 1.0)
		var off := f.z if absf(f.y) != ROW2 or d < 0.7 else Vector2(f.z, ROW2).length()      # xa thì hàng rộng chỉ là lệch góc
		soft = minf(soft, maxf(d, 0.0) + off * SLOPE)
	var go := ch.get_real_velocity() * LEAD
	if absf(go.y) > 0.12:
		q.to = head + go
		if space.intersect_ray(q).is_empty():
			q.from = head + go
			for a: float in [0.0, 0.12, -0.12]:
				var dir := (Basis(Vector3.UP, a) * basis).z
				q.to = q.from + dir * (want + 0.5)
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					soft = minf(soft, maxf(0.0, q.from.distance_to(hit["position"]) - PAD / clampf(-dir.dot(hit["normal"]), 0.45, 1.0)) + 0.08)
	var out := len
	if soft < len:
		out = maxf(soft, len - IN_MAX * delta)      # bám sát, không làm trễ: trễ là chốt cứng dưới kia phải giật
		if len - soft > 0.02:
			hold = 0.18
	else:
		hold = maxf(0.0, hold - delta)
		if hold <= 0.0:
			out = minf(lerpf(len, soft, 1.0 - exp(-3.2 * delta)), len + OUT_MAX * delta)
	return maxf(0.0, minf(out, CamGuard.clear_len(ch, head, head + basis.z * maxf(out, 0.0), 0.14, false, false)))


## Tay máy ngắn quá thì người che kín màn hình: cho mờ đi trong chừng 1/8 giây, giãn ra đủ rồi mới hiện lại (hai mốc cách nhau
## để đứng ngay mốc cũng không chớp). Trả về còn thấy người không.
static func fade(human: Human, len: float, delta: float) -> bool:
	if len < FADE[0]:
		_gone = true
		_long = 0.0
	elif len > FADE[1]:
		_long += delta
		if _long > SHOW_WAIT:
			_gone = false
	var k := move_toward(_shown, 0.0 if _gone else 1.0, delta * 8.0)
	if k >= 0.999 and _shown >= 0.999:
		return true
	if _shown >= 0.999 or _parts.is_empty():
		_parts = human.find_children("*", "GeometryInstance3D", true, false)
	_shown = k
	for n_v: Variant in _parts:
		if is_instance_valid(n_v):
			(n_v as GeometryInstance3D).transparency = 1.0 - k
	if k >= 0.999:
		_parts = []
	return k > 0.02
