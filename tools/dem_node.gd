extends RefCounted
## Đếm node theo "nhánh con của world | script gần nhất | loại" để biết chơi lâu thì loại nào tăng (AR5).
## Dùng: GM_DEM=1 với GM_SCENE=soak / playtest; mỗi mốc in các nhóm đổi nhiều nhất so với mốc trước và so với mốc đầu.

static var _first := {}
static var _prev := {}


static func count(root: Node) -> Dictionary:
	var out := {}
	var todo: Array = [[root, "", ""]]
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var n: Node = it[0]
		var top: String = it[1]
		var near: String = it[2]
		var sc := n.get_script() as Script
		if sc != null:
			near = sc.resource_path.get_file().get_basename() if sc.resource_path != "" else "(noi tuyen)"
		if top == "" and n != root:
			top = near if sc != null else "@" + n.get_class() + ":" + str(n.name).rstrip("0123456789").trim_prefix("@")
		var key := "%s | %s | %s" % [top, near, n.get_class()]
		out[key] = int(out.get(key, 0)) + 1
		for c: Node in n.get_children(true):
			todo.append([c, top, near])
	return out


static func mark(root: Node, name: String) -> void:
	var now := count(root)
	var total := 0
	for k: String in now:
		total += int(now[k])
	print("DEM %s tong=%d tinh=%d MB doi_tuong=%d tai_nguyen=%d" % [name, total, OS.get_static_memory_usage() / 1048576,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))])
	if _first.is_empty():
		_first = now
	else:
		_diff("moc_dau", _first, now, 14)
		_diff("moc_truoc", _prev, now, 8)
	_prev = now


static func _diff(what: String, a: Dictionary, b: Dictionary, top: int) -> void:
	var d := {}
	for k: String in b:
		d[k] = int(b[k]) - int(a.get(k, 0))
	for k: String in a:
		if not b.has(k):
			d[k] = -int(a[k])
	var ks := d.keys()
	ks.sort_custom(func(x: String, y: String) -> bool: return absi(d[x]) > absi(d[y]))
	for k: String in ks.slice(0, top):
		if absi(d[k]) >= 8:
			print("DEM   %s %+d  %s" % [what, d[k], k])
