extends Node
func _ready() -> void:
	var ps: PackedScene = load("res://assets/ual/AnimationLibrary_Godot_Standard.gltf")
	var r := ps.instantiate()
	var mi: MeshInstance3D = r.find_child("Mannequin", true, false)
	var rows := {}
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for p in v:
			if p.y < 1.50 or absf(p.x) > 0.12: continue
			var k := int(floor(p.y * 50.0))
			var e: Array = rows.get(k, [-9.0, 9.0, 0.0, -9.0])
			e[0] = maxf(e[0], p.z); e[1] = minf(e[1], p.z); e[2] = maxf(e[2], absf(p.x))
			if absf(p.x) > 0.02 and absf(p.x) < 0.045: e[3] = maxf(e[3], p.z)
			rows[k] = e
	var ks := rows.keys(); ks.sort()
	for k in ks:
		var e: Array = rows[k]
		print("y=%.2f front=%.3f back=%.3f halfw=%.3f front@eye-x=%.3f" % [k / 50.0, e[0], e[1], e[2], e[3]])
	get_tree().quit()
