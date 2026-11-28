extends Node
## In AABB các model trong một thư mục: godot --headless res://tools/inspect_dir.tscn -- <thư mục res://> <lọc tên>
func _aabb(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is Node3D:
		xf = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children():
		_aabb(c, xf, acc)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var d := DirAccess.open(args[0])
	for f in d.get_files():
		if not (f.ends_with(".gltf") or f.ends_with(".glb")) or (args.size() > 1 and not f.contains(args[1])):
			continue
		var ps: PackedScene = load(args[0] + "/" + f)
		var n := ps.instantiate()
		var acc := [null]
		_aabb(n, Transform3D.IDENTITY, acc)
		print(f, " ", acc[0])
		n.free()
	get_tree().quit()
