class_name SwordFeel
extends RefCounted
## Sức nặng của đòn kiếm, cộng lên animation: lấy đà (ngả sau, vặn người), dồn hông và chân trước lúc lưỡi tới, đầu dõi
## theo đối thủ, lưỡi chạm thì khựng, đỡ đòn thì dội. Chỉ làm cho người sát camera (HumanAct.sway_on); không đụng sát thương.

const TWIST := {"u2/Sword_Regular_A": 1.0, "u2/Sword_Regular_B": -1.0, "u2/Sword_Regular_A_Trai": -1.0, "u2/Sword_Regular_B_Trai": 1.0, "u2/Sword_Regular_C": 0.25, "Sword_Attack": 0.6}
const HITCH := 0.075       # lưỡi mắc vào mục tiêu chừng này giây


static func on(h: Human) -> bool:
	return h.act != null and h.act.sway_on


## u: 0 = bắt đầu vung, 1 = lưỡi chạm; still: 1 đứng yên, 0 đang bước (chân đi thì không ghim bàn chân).
static func strike(h: Human, u: float, swing: String, still: float) -> void:
	if not on(h):
		return
	var a := h.act
	var side := float(TWIST.get(swing, 0.0))
	var wind := smoothstep(0.0, 0.40, u) * (1.0 - smoothstep(0.45, 0.85, u))
	var drive := smoothstep(0.45, 0.95, u) * (1.0 - smoothstep(1.35, 2.3, u))
	a.follow = 20.0
	a.lean = Vector3(-0.09 * wind + 0.15 * drive, side * (-0.13 * wind + 0.16 * drive), 0.0)
	a.hips_off = Vector3(0.0, -0.015 * wind - 0.05 * drive, -0.05 * wind + 0.10 * drive) * still


## Đang giơ kiếm đỡ: gối chùng, người thu lại sau lưỡi.
static func brace(h: Human, still: float) -> void:
	if on(h):
		h.act.follow = 10.0
		h.act.lean = Vector3(0.07, 0.0, 0.0)
		h.act.hips_off = Vector3(0.0, -0.05, -0.04) * still


static func rest(h: Human) -> void:
	if h.act != null and h.act.follow > 0.0:
		h.act.follow = 0.0
		h.act.lean = Vector3.ZERO
		h.act.hips_off = Vector3.ZERO


## Mắt dõi theo đối thủ (null: thôi nhìn).
static func eye(h: Human, foe: Variant) -> void:
	if h.act == null:
		return
	h.act.look = (foe as Node3D).global_position + Vector3(0, 1.5, 0) if is_instance_valid(foe) and on(h) else Vector3.INF


## Vừa đỡ được / vừa bị đỡ: cả người dội ra sau một nhịp.
static func jolt(h: Human, k := 1.0) -> void:
	if on(h):
		h.act.jolt(Vector3(-0.16, 0.05, 0.0) * k, Vector3(0, -0.02, -0.05) * k)


## Lưỡi vừa mắc vào người / vào kiếm: động tác khựng lại một nhịp rồi đi tiếp.
static func hitch(h: Human) -> void:
	if on(h):
		h.act.hold_anim(HITCH)
