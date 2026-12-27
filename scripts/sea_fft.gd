class_name SeaFFT
extends RefCounted
## Sóng nhỏ của mặt biển (bước sóng dưới 15 m) tính bằng FFT trên GPU, ba lớp ô lặp. Hình lớn của biển vẫn là Waves.height
## (tàu và người nổi theo); lớp này chỉ thêm gợn cao chừng 10-20 cm và độ dốc để mặt nước bắt sáng như thật.
## Ảnh ra: disp (Dx, h, Dz, bọt) và slope (hx, hz, bọt, hx^2 + hz^2), mỗi ảnh 3 lớp, có mip.

const N := 256
const SLICE_ARRAY := 3 as RenderingDevice.TextureSliceType   # TEXTURE_SLICE_2D_ARRAY: C++ có, GDScript chưa đặt tên
const MIPS := 8
const SIZE := [47.0, 13.0, 3.7]           # cạnh ô lặp (m)
const CUT := [15.0, 3.6, 0.9, 0.05]       # ranh bước sóng giữa các lớp (m)

var disp := Texture2DArrayRD.new()
var slope := Texture2DArrayRD.new()
var ok := false
var frozen := false                       # ngừng tính (chỉ để đo giá FPS)
var gain := Vector4(0.5, 0.8, 0.9, 0.0)   # độ cao từng lớp so với biển lộng gió
var foam_at := Vector4(0.35, 0.2, 0.0, 0.0)
var _rt := {}
var _t := 0.0
var _odd := false


func _init() -> void:
	if RenderingServer.get_rendering_device() != null:
		RenderingServer.call_on_render_thread(_rt_init)


func release() -> void:
	disp.texture_rd_rid = RID()
	slope.texture_rd_rid = RID()
	if ok:
		ok = false
		RenderingServer.call_on_render_thread(_rt_free)


## Đặt ảnh và số đo vào một ShaderMaterial (ocean, sea_patch).
func bind(m: ShaderMaterial) -> void:
	m.set_shader_parameter("wave_disp", disp)
	m.set_shader_parameter("wave_slope", slope)
	m.set_shader_parameter("wave_slope2", slope)
	m.set_shader_parameter("fft_size", Vector3(SIZE[0], SIZE[1], SIZE[2]))


## far: người chơi ở sâu trong đất liền, gợn sóng ngoài kia chỉ còn vài điểm ảnh -> tính cách khung.
func step(time: float, far := false) -> void:
	if not ok or frozen:
		return
	_odd = not _odd
	if far and _odd:
		return
	var dt := clampf(time - _t, 0.0, 0.1)
	_t = time
	RenderingServer.call_on_render_thread(_rt_step.bind(time, dt, gain, foam_at))


func _tex(rd: RenderingDevice, fmt: int, mips: int, sampled: bool) -> RID:
	var f := RDTextureFormat.new()
	f.format = fmt
	f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	f.width = N
	f.height = N
	f.array_layers = 3
	f.mipmaps = mips
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	if sampled:
		f.usage_bits |= RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var t := rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(t, Color(0, 0, 0, 0), 0, mips, 0, 3)
	(_rt["free"] as Array).append(t)
	return t


func _uset(rd: RenderingDevice, name_: String, imgs: Array, smp: Array = []) -> RID:
	var us: Array[RDUniform] = []
	for id: RID in imgs:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = us.size()
		u.add_id(id)
		us.append(u)
	if not smp.is_empty():
		var u2 := RDUniform.new()
		u2.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u2.binding = us.size()
		u2.add_id(smp[0])
		u2.add_id(smp[1])
		us.append(u2)
	return rd.uniform_set_create(us, _rt[name_], 0)


func _rt_init() -> void:
	var rd := RenderingServer.get_rendering_device()
	_rt = {"free": []}
	for n: String in ["pho", "buoc", "fft", "ghep", "mip"]:
		var sh := rd.shader_create_from_spirv((load("res://shaders/bien/%s.glsl" % n) as RDShaderFile).get_spirv())
		_rt[n] = sh
		_rt[n + "_p"] = rd.compute_pipeline_create(sh)
		(_rt["free"] as Array).append(sh)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var sm := rd.sampler_create(st)
	(_rt["free"] as Array).append(sm)
	var f32 := RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	var f16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	var h0 := _tex(rd, f32, 1, false)
	var a := _tex(rd, f32, 1, false)
	var b := _tex(rd, f32, 1, false)
	var foam := _tex(rd, RenderingDevice.DATA_FORMAT_R32_SFLOAT, 1, false)
	var d := _tex(rd, f16, MIPS, true)
	var s := _tex(rd, f16, MIPS, true)
	var views: Array = []
	_rt["mipset"] = []
	for t: RID in [d, s]:
		var v: Array = []
		for m in MIPS:
			v.append(rd.texture_create_shared_from_slice(RDTextureView.new(), t, 0, m, 1, SLICE_ARRAY))
		views.append_array(v)
		for m2 in range(1, MIPS):
			(_rt["mipset"] as Array).append([_uset(rd, "mip", [v[m2]], [sm, v[m2 - 1]]), N >> m2, m2])
	# Cùng một cỡ thì ảnh độ dời và ảnh độ dốc tính song song: xếp cạnh nhau để chỉ chờ nhau một lần mỗi cỡ.
	(_rt["mipset"] as Array).sort_custom(func(p: Array, q: Array) -> bool: return p[2] < q[2])
	_rt["views"] = views
	_rt["s_buoc"] = _uset(rd, "buoc", [h0, a, b])
	_rt["s_fft"] = _uset(rd, "fft", [a, b])
	_rt["s_ghep"] = _uset(rd, "ghep", [a, b, views[0], views[MIPS], foam])
	var w: Vector2 = Waves.main_dir()
	var l := rd.compute_list_begin()
	_run(rd, l, "pho", _uset(rd, "pho", [h0]), PackedFloat32Array([SIZE[0], SIZE[1], SIZE[2], 0, CUT[0], CUT[1], CUT[2], CUT[3], w.x, w.y, 0, 0]).to_byte_array(), N / 8, N / 8)
	rd.compute_list_end()
	disp.texture_rd_rid = d
	slope.texture_rd_rid = s
	ok = true


func _rt_free() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return
	for v: RID in _rt.get("views", []):
		if v.is_valid():
			rd.free_rid(v)
	var fr: Array = _rt.get("free", [])
	fr.reverse()
	for r: RID in fr:
		if r.is_valid():
			rd.free_rid(r)
	_rt = {}


func _run(rd: RenderingDevice, l: int, name_: String, uset: RID, pc: PackedByteArray, gx: int, gy: int, wait := true) -> void:
	rd.compute_list_bind_compute_pipeline(l, _rt[name_ + "_p"])
	rd.compute_list_bind_uniform_set(l, uset, 0)
	rd.compute_list_set_push_constant(l, pc, pc.size())
	rd.compute_list_dispatch(l, gx, gy, 3)
	if wait:
		rd.compute_list_add_barrier(l)


func _rt_step(time: float, dt: float, g: Vector4, th: Vector4) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or _rt.is_empty():
		return
	var l := rd.compute_list_begin()
	_run(rd, l, "buoc", _rt["s_buoc"], PackedFloat32Array([SIZE[0], SIZE[1], SIZE[2], 0, time, 1.1, 0, 0]).to_byte_array(), N / 8, N / 8)
	_run(rd, l, "fft", _rt["s_fft"], PackedInt32Array([0, 0, 0, 0]).to_byte_array(), 1, N)
	_run(rd, l, "fft", _rt["s_fft"], PackedInt32Array([1, 0, 0, 0]).to_byte_array(), 1, N)
	_run(rd, l, "ghep", _rt["s_ghep"], PackedFloat32Array([g.x, g.y, g.z, 0, th.x, th.y, th.z, 0, dt, 0.35, 0, 0]).to_byte_array(), N / 8, N / 8)
	var i := 0
	for m: Array in _rt["mipset"]:
		var k := ceili(int(m[1]) / 8.0)
		i += 1
		_run(rd, l, "mip", m[0], PackedFloat32Array([0, 0, 0, 0]).to_byte_array(), k, k, i % 2 == 0)
	rd.compute_list_end()
