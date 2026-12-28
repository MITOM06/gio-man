class_name CrewPrep
extends RefCounted
## Dựng dần một nhóm lính trước lúc họ hiện ra (thuyền đoàn tàu địch sắp vào tầm nhìn, viện binh dưới hầm).
## Dựng cả nhóm trong một khung thì game đứng 0,15-1 giây (đo 28/12): thân người mỗi khung vài người, đồ đeo (WornGear)
## nhờ luồng phụ. Tới lúc cần, Fighter.spawn chỉ việc nhận người đã mặc đồ xong. Cần gấp thì cứ gọi take(), chưa xong
## tới đâu làm nốt tới đó.

const STEP_USEC := 1500        # mỗi khung dành cho việc này chừng này micro giây

var rows: Array = []           # {outfit, seed, melee, at, pistol, ...}: chọn sẵn mọi thứ của từng người
var _men: Array = []           # Human đã dựng, còn ở ngoài cây; null = đã giao đi
var _keys: Array = []          # đồ đeo của người đó đang nhờ tính
var _ready_n := 0              # số người đầu danh sách đã xong hẳn


## Một người: outfit như Human.create, pistol: có mang súng riêng không.
func add(outfit: Variant, pistol: bool, more := {}) -> void:
	var r := {"outfit": outfit, "seed": randi() & 0xffff, "melee": Weapons.random_melee(randi()), "at": "nguc" if randi() % 3 > 0 else "that_lung", "pistol": pistol}
	r.merge(more)
	rows.append(r)


## Làm tiếp trong khoảng usec. Trả true khi cả nhóm đã sẵn sàng.
func step(usec := STEP_USEC) -> bool:
	var t0 := Time.get_ticks_usec()
	while _men.size() < rows.size():
		_make(_men.size())
		if Time.get_ticks_usec() - t0 > usec:
			return false
	while _ready_n < rows.size():
		for key: Array in _keys[_ready_n]:
			if not WornGear.ready(key):
				return false
		_arm(_ready_n)
		_ready_n += 1
		if Time.get_ticks_usec() - t0 > usec:
			return _ready_n == rows.size()
	return true


func _make(i: int) -> void:
	var r: Dictionary = rows[i]
	var h := Human.create(r.outfit, r.seed)
	h.show_gun = false            # mặc định không súng; nơi dựng người đặt has_pistol
	h.pistol_at = r.at
	_men.append(h)
	var ks: Array = [h.ask_gear(r.melee, "")]
	var long := h.ask_gear(r.melee, "sung_truong")      # ai cũng có thể ra lan can cầm súng dài: nhờ tính, không phải đợi
	if bool(r.pistol):
		ks.append(h.ask_gear(r.melee, "sung_ngan"))
		ks.append(long)
	_keys.append(ks)


func _arm(i: int) -> void:
	var h: Human = _men[i]
	if h != null and h.rig == null:
		h.set_arms(rows[i].melee, "sung_ngan")


## Giao người thứ i (đã mặc đồ, đeo kiếm). Mỗi người chỉ giao một lần.
func take(i: int) -> Human:
	while _men.size() <= i:
		_make(_men.size())
	_arm(i)
	var h: Human = _men[i]
	_men[i] = null
	return h


## Bỏ nhóm giữa chừng thì những người chưa giao cũng đi theo.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for h: Variant in _men:
			if is_instance_valid(h):
				(h as Human).free()
