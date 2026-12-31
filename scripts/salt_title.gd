class_name SaltTitle
extends TextureRect
## Tên game ở màn vào: chữ như muối đọng, hạt bay theo gió (shaders/salt_title.gdshader). Đọng dần một lần lúc mở màn.

const PAD := 150.0        # chừa bên phải cho hạt muối bay

var _t := 0.0


static func make(text: String, size: int) -> SaltTitle:
	var l := UIStyle.title(text, size, Color.WHITE)
	var box := UIStyle.font("title").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size) + Vector2(PAD, 24.0)
	var vp := SubViewport.new()
	vp.size = Vector2i(box * 2.0)          # nét gấp đôi cho màn Retina
	vp.size_2d_override = Vector2i(box)
	vp.size_2d_override_stretch = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(l)
	l.position = Vector2(4.0, 4.0)
	var out := SaltTitle.new()
	out.add_child(vp)
	out.texture = vp.get_texture()
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.size = box
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := FastNoiseLite.new()
	n.seed = 4
	n.frequency = 0.045
	n.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.noise = n
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/salt_title.gdshader")
	m.set_shader_parameter("noise", nt)
	m.set_shader_parameter("born", 0.0)
	out.material = m
	return out


func _process(delta: float) -> void:
	if _t < 1.0:
		_t = minf(1.0, _t + minf(delta, 0.05) / 2.2)
		(material as ShaderMaterial).set_shader_parameter("born", _t)
