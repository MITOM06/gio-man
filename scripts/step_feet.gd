class_name StepFeet
extends ClimbPose
## Đi trên bậc: hoạt cảnh đi bộ vẫn chạy, nhưng mỗi bàn chân được nhấc / hạ theo đúng mặt bậc dưới nó, hông hạ theo chân
## thấp. ground(điểm toàn cục) trả cao độ mặt bậc (toàn cục), NAN = chỗ đó không có bậc. Đặt ngay sau hoạt cảnh gốc.

const LOOK := 0.13                # bàn chân đang đưa tới thì nhìn trước chừng này để nhấc qua mép bậc
const LIMIT := 0.34

var ground := Callable()
var want := 0.0
var solved_feet: Array = []       # cao độ đế giày trên mặt bậc của chân trái, phải; NAN = chân ấy đang đưa (kịch bản thử đọc)
var _lift := [0.0, 0.0]
var _down := 0.0
var _high := [0.0, 0.0]           # cao độ mặt bậc dưới mỗi chân (toàn cục), đã làm mượt


func _process_modification_with_delta(delta: float) -> void:
	weight = move_toward(weight, want, delta * 6.0)
	if weight <= 0.001 or not ground.is_valid():
		return
	if not _ready_bones:
		_setup()
		if not _ready_bones:
			return
	var sk := get_skeleton()
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	var ankles: Array = []
	var swing := [false, false]
	var lift := [0.0, 0.0]
	for i in 2:
		var s := "L" if i == 0 else "R"
		var foot := sk.get_bone_global_pose(_b["DEF-foot." + s])
		ankles.append(foot)
		var rest_y: float = (_rest[_b["DEF-foot." + s]] as Transform3D).origin.y
		var up := foot.origin.y - rest_y                      # cao hơn mặt đất phẳng bao nhiêu trong hoạt cảnh
		var at := xf * Vector3(foot.origin.x, 0.0, foot.origin.z + 0.06)
		var y: float = ground.call(at)
		swing[i] = up > 0.03
		if swing[i]:
			var y2: float = ground.call(xf * Vector3(foot.origin.x, 0.0, foot.origin.z + 0.06 + LOOK))
			y = maxf(y, y2) if not is_nan(y2) and not is_nan(y) else y
		if not is_nan(y):
			lift[i] = clampf((inv * Vector3(at.x, y, at.z)).y, -LIMIT, LIMIT)
		# Nhấc nhanh, hạ chậm hơn một chút: không cắm mũi giày vào mặt đứng của bậc. Làm mượt theo cao độ thật (toàn cục) chứ
		# không theo người: người đang lên dốc đều, còn chân trụ thì phải đứng yên trên bậc.
		var goal: float = xf.origin.y + lift[i]
		if weight < 0.2 or absf(float(_high[i]) - goal) > 0.8:
			_high[i] = goal
		_high[i] = lerpf(_high[i], goal, 1.0 - exp(-(48.0 if goal > float(_high[i]) else 32.0) * delta))
		_lift[i] = clampf(float(_high[i]) - xf.origin.y, -LIMIT, LIMIT)
	var low: float = minf(minf(_lift[0], _lift[1]), 0.0)
	_down = lerpf(_down, low, 1.0 - exp(-14.0 * delta))
	var hips := sk.get_bone_global_pose(_b["DEF-hips"])
	hips.origin.y += _down * weight
	sk.set_bone_global_pose(_b["DEF-hips"], hips)
	solved_feet.resize(2)
	for i in 2:
		var s := "L" if i == 0 else "R"
		var f: Transform3D = ankles[i]
		var to := f.origin + Vector3(0, float(_lift[i]) * weight, 0)
		_limb(s, to)
		var now := sk.get_bone_global_pose(_b["DEF-foot." + s])
		now.basis = f.basis
		sk.set_bone_global_pose(_b["DEF-foot." + s], now)
		solved_feet[i] = now.origin.y - (_rest[_b["DEF-foot." + s]] as Transform3D).origin.y - lift[i] if not swing[i] else NAN


func _limb(s: String, target: Vector3) -> void:
	var sk := get_skeleton()
	var u: int = _b["DEF-thigh." + s]
	var l: int = _b["DEF-shin." + s]
	var a := sk.get_bone_global_pose(u)
	var knee0 := sk.get_bone_global_pose(l).origin
	var pole := (knee0 - (a.origin + target) * 0.5) + Vector3(0, 0, 0.25)
	var mid := _knee(a.origin, target, _len["leg1" + s], _len["leg2" + s], pole)
	var hinge := (mid - a.origin).cross(target - mid)
	a.basis = _aim_hinge((_rest[u] as Transform3D).basis, mid - a.origin, hinge)
	sk.set_bone_global_pose(u, a)
	var b := sk.get_bone_global_pose(l)
	b.basis = _aim_hinge((_rest[l] as Transform3D).basis, target - mid, hinge)
	sk.set_bone_global_pose(l, b)
