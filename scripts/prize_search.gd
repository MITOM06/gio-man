class_name PrizeSearch
extends RefCounted
## AT3.1: lục đồ trên con tàu vừa chiếm trong lúc nó cháy xuống kho thuốc súng (scripts/doomed_fuse.gd đếm giờ).
## Mỗi phòng một lần, thêm một lần trên boong; phải đứng cạnh một món đồ thật (rương, thùng, bàn...) mới lục được.
## Khoang thuyền trưởng đáng giá nhất. Tàu càng to càng nhiều phòng, một phút không đủ lục hết.

const NEAR := 0.95
const DUR := 1.7
const WHAT := {"cabin": "Lục khoang thuyền trưởng", "kho": "Lục kho hàng", "thuoc_sung": "Lục kho thuốc súng", "bep": "Lục bếp",
	"ngu": "Lục rương thuỷ thủ", "phao": "Lục hòm đạn sàn pháo", "giam": "Lục phòng giam", "boong": "Lục đồ trên boong"}


## Phòng đang đứng: khoá để nhớ đã lục và loại phòng.
static func _where(ch: PlayerCharacter) -> Array:
	var p: Dictionary = ch.ship.prof
	if ShipLayout.in_cabin(p, ch.local):
		return ["cabin", "cabin"]
	if ch.level == "hold":
		var r := ShipLayout.room_at(p, ch.local)
		if r.is_empty():
			return []
		var kind := str(r.kind)
		return ["%d_%d" % [int(r.level), int(float(r.z0) * 10.0)], kind if WHAT.has(kind) else "kho"]
	return ["boong", "boong"]


## Lựa chọn bấm F ({} nếu không có gì để lục ở đây).
static func option(ch: PlayerCharacter) -> Dictionary:
	var s := ch.ship
	if s == null or not is_instance_valid(s) or not s.has_meta("doomed") or s.sinking or not ch.level in ["deck", "hold"]:
		return {}
	var at := _where(ch)
	if at.is_empty() or (s.get_meta("searched", []) as Array).has(at[0]):
		return {}
	var hold: Array = s.built.get("obstacles_hold", [])
	var best := NEAR
	var spot := Vector3.ZERO
	for m: Dictionary in s.obstacles + hold:
		if not m.has("n") or not ShipLayout._box_level(m, ch.local.y):
			continue
		var d: float = ShipLayout._box_dist(m, Vector2(ch.local.x, ch.local.z))[0]
		if d < best:
			best = d
			spot = Vector3(float(m.x), ch.local.y, float(m.z))
	if best >= NEAR:
		return {}
	return {"d": best, "type": "prize", "key": at[0], "kind": at[1], "spot": spot, "text": Loc.t("[F] %s") % Loc.t(str(WHAT[at[1]]))}


## Lục xong: cộng đồ, trả câu báo.
static func take(s: Ship, key: String, kind: String) -> String:
	var done: Array = s.get_meta("searched", [])
	if done.has(key):
		return ""
	done.append(key)
	s.set_meta("searched", done)
	var tier := int(s.get_meta("tier", 0))
	var got: Array = []
	var gold := 0
	match kind:
		"cabin":
			gold = randi_range(90, 150) + tier * 70
		"ngu", "giam":
			gold = randi_range(20, 45) + tier * 12
		"phao", "thuoc_sung":
			var shot := Ammo.loot(6 + tier * 4)
			if shot != "":
				got.append(shot)
			var small := Bullets.loot(8 + tier)
			if small != "":
				got.append(small)
		_:
			gold = randi_range(10, 30) + tier * 8
			var res := {}
			res[["go", "vai", "sat"][randi() % 3]] = randi_range(4, 8) + tier
			for id: String in res:
				var n := Economy.add_res(id, int(res[id]))
				if n > 0:
					got.append("%d %s" % [n, Economy.res_name(id).to_lower()])
	if gold > 0:
		Game.add_gold(gold)
		got.push_front(Loc.t("%d vàng") % gold)
	return Loc.t("Lục được %s.") % ", ".join(got) if not got.is_empty() else Loc.t("Chẳng còn gì đáng lấy ở đây.")
