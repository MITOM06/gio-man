extends SceneTree
# In kích thước (AABB) của mọi model trong một thư mục. Dùng: godot --headless -s tools/inspect_dir.gd -- res://assets/village [lọc]
func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children():
		_aabb(c, xf, acc)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]
	var filt: String = args[1] if args.size() > 1 else ""
	var d := DirAccess.open(dir)
	var files := d.get_files()
	files.sort()
	for f in files:
		if not (f.ends_with(".glb") or f.ends_with(".gltf")):
			continue
		if filt != "" and f.find(filt) < 0:
			continue
		var ps: PackedScene = load(dir + "/" + f)
		if ps == null:
			print(f, " FAIL"); continue
		var n := ps.instantiate()
		var acc := [null]
		_aabb(n, Transform3D.IDENTITY, acc)
		if acc[0] == null:
			print(f, " (no mesh)")
		else:
			var a: AABB = acc[0]
			print("%-40s x[%.2f,%.2f] y[%.2f,%.2f] z[%.2f,%.2f]" % [f.get_basename(), a.position.x, a.end.x, a.position.y, a.end.y, a.position.z, a.end.z])
		n.free()
	quit()
