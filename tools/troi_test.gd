extends Node3D
## Xem nhanh trời + biển, không cần dựng thế giới (vài giây một lượt). Biến môi trường:
##   GM_SHOT   tiền tố ảnh ra;  GM_TROI  danh sách cảnh, cách nhau dấu chấm phẩy: tên,giờ,cloud,rain,storm,fog,wind,hướng nhìn (độ),ngước (độ),cao (m),fov[,camera chạy m/s]
## Chạy: GM_SHOT=/tmp/t GM_TROI="a,10,0.1,0,0,0,0.2,0,5,4,70" tools/run.sh 60 log -w --resolution 1600x900 --path . res://tools/troi_test.tscn

var _at: Atmos
var _oc: Ocean


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var root3 := self
	_at = Atmos.new()
	root3.add_child(_at)
	var we := WorldEnvironment.new()
	we.environment = _at.build()
	root3.add_child(we)
	var sun := Atmos.make_sun()
	root3.add_child(sun)
	_oc = Ocean.new()
	root3.add_child(_oc)
	for kv: String in OS.get_environment("GM_BIEN").split(",", false):      # GM_BIEN="soft=1.0,ssr=1"
		_oc.mat.set_shader_parameter(kv.get_slice("=", 0), float(kv.get_slice("=", 1)))
	var cam := Camera3D.new()
	cam.far = 60000.0
	root3.add_child(cam)
	cam.make_current()
	for c in [[Vector3(-4, 1.0, -16), Color(0.45, 0.45, 0.45)], [Vector3(4, 1.0, -16), Color(0.8, 0.8, 0.8)]]:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.6
		sm.height = 3.2
		m.mesh = sm
		var mt := StandardMaterial3D.new()
		mt.albedo_color = c[1]
		m.material_override = mt
		m.position = c[0]
		root3.add_child(m)
	for line: String in OS.get_environment("GM_TROI").split(";", false):
		var f := line.split(",")
		var h := float(f[1])
		_at.cloud = float(f[2])
		_at.rain = float(f[3])
		_at.storm = float(f[4])
		_at.fog = float(f[5])
		_at.wind = float(f[6])
		Waves.wind = _at.wind
		Waves.storm = _at.storm
		Waves.rain = _at.rain
		Waves.amp_scale = 1.0 + _at.storm * 1.2
		cam.fov = float(f[10])
		cam.position = Vector3(0, float(f[9]), 0)
		cam.rotation_degrees = Vector3(float(f[8]), float(f[7]), 0)
		for i in 100:
			_at.pose(h, 0.0 if i == 4 else 0.016, sun)
			_oc.light(_at, sun)
			if f.size() > 11:
				cam.position += cam.basis.x * float(f[11]) / 60.0
			_oc.follow(cam.position, [])
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [OS.get_environment("GM_SHOT"), f[0]])
		print("SHOT ", f[0])
	get_tree().quit()
