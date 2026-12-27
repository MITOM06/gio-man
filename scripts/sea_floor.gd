class_name SeaFloor
extends Node3D
## Đáy biển kín cả hải đồ (AH14): lặn xuống ở đâu cũng có đáy thật, có dốc, đồng bằng, rãnh, gò đá và sinh cảnh.
##
## `at(x, z)` là độ cao đáy CHUẨN của biển khơi; world.terrain_height() gọi nó ở chỗ không có đất đảo / lục địa.
## Công thức gồm: đáy tự nhiên từ nhiễu có seed cố định (cùng chỗ luôn ra cùng cảnh), sườn thoải nối liền chân đảo
## (mép lưới đảo ở -10 m), nối liền thềm lục địa (lưới lục địa dừng ở -12 m) và nền các điểm lặn (DiveSite).
## Mọi thứ đọc từ danh sách đảo / lục địa / điểm lặn của world, không ghi toạ độ cứng: thêm đảo thì đáy tự nối theo.
##
## Hình chỉ dựng khi có người xuống nước: chia ô TILE m quanh camera, tính ở luồng phụ, đưa vào cảnh vài ô mỗi khung.
## Đi tàu trên mặt thì không có node nào.

const TILE := 48.0
const CELL := 6.0              # ô tra vật cản cho sinh vật
const BODY := 0.8              # phần dư quanh khối đặc khi chia ô
const N := 20                    # ô con mỗi cạnh (2,4 m)
const STEP := TILE / N
const VIEW := 135.0              # ô cách camera dưới mức này thì dựng (sương nước đã che gần hết ở đây)
const KEEP := 185.0              # xa hơn thì bỏ
const DEEP_VIEW := 100.0         # camera sâu hơn 18 m: nước tối, nhìn ngắn hơn
const MAX_RUNNING := 4
const LINGER := 20.0             # lên khỏi nước bao lâu thì dọn hẳn
const SKIRT := 130.0             # bề rộng sườn từ chân đảo xuống đáy tự nhiên
const MAIN_CUT := -12.0          # lục địa có lưới tới mức này (Mainland.DEEP_CUT)
const SHALLOWEST := -12.5        # đáy tự nhiên không bao giờ nông hơn (tàu lớn nhất mớn 6 m)
const BIG_FOOT := 64.0            # đảo lớn (BigIsle): sườn cát xuống tới -10 m ở cách bờ chừng này
const REG := 256.0               # ô tra nhanh: đảo / điểm lặn nào gần

enum { SAND, REEF, KELP, GRASS, ROCK, COLD, DEEP }
const BIOME_NAMES := ["cat", "ran_san_ho", "tao_be", "co_bien", "bai_da", "vung_lanh", "vung_toi"]  # no-tr

static var main: SeaFloor = null

var world: Node
var fauna: SeaFauna
var force := false               # kịch bản thử: dựng quanh _focus kể cả khi không ai ở dưới nước
var _focus := Vector2.ZERO
var active := false
var stats := {"tiles": 0, "job_ms_max": 0.0, "job_ms_sum": 0.0, "apply_ms_max": 0.0}

var _islands: Array = []         # [Island, x, z, bound, là đảo lớn, có thảm Seabed]: đọc sẵn vì luồng phụ không được hỏi vị trí node
var _mainland: Mainland = null
var _sites: Array = []           # {c: Vector2, r, depth, noise}
var _ports: Array = []           # Vector2: cầu tàu, chỗ neo (không cho đá, tảo mọc)
var _cold: Array = []            # [Vector2 tâm, bán kính đảo]
var _regions := {}
var _reg_mutex := Mutex.new()
var _tiles := {}                 # Vector2i -> {node, body, solids, plan}
var _cells := {}                 # ô CELL m -> {ô đáy: [khối đặc]}
var _running := {}
var _done: Array = []
var _idle := 0.0
var _tick := 0.0
var _steps: Array = []           # [ô, việc nhỏ]: đưa cây đá của ô vào cảnh, mỗi khung một ít
var _quality := -1

var _n_base := _noise(7101, 1.0 / 2300.0, 2)
var _n_shelf := _noise(7102, 1.0 / 900.0, 1)
var _n_trench := _noise(7103, 1.0 / 3000.0, 2)
var _n_mound := _noise(7104, 1.0 / 250.0, 1)
var _n_roll := _noise(7105, 1.0 / 80.0, 2)
var _n_fine := _noise(7106, 1.0 / 14.0, 1)
var _n_eco := _noise(7107, 1.0 / 330.0, 1)
var _n_rock := _noise(7108, 1.0 / 280.0, 1)
var _n_crag := _noise(7109, 1.0 / 44.0, 1)


static func _noise(sd: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = oct
	if oct == 1:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n


## Gọi sau khi mọi đảo và lục địa đã có, TRƯỚC khi dựng điểm lặn. site_defs = world.DIVE_SITES.
func setup(w: Node, site_defs: Array) -> void:
	name = "SeaFloor"
	main = self
	world = w
	_mainland = w.get("mainland")
	for d: Dictionary in site_defs:
		_sites.append({"c": Vector2(float(d["x"]), float(d["z"])), "r": float(d.get("radius", 70.0)),
			"depth": float(d.get("depth", 20.0)), "noise": DiveSite.floor_noise(int(d.get("seed", 1))), "flat": float(d.get("flat", 0.0))})
	for isl: Island in w.get("islands"):
		# Điểm trên bờ lục địa (_main): đất do mainland.gd lo.
		if not bool(isl.get("_main")):
			var big := isl is BigIsle          # đảo lớn dựng thảm Seabed muộn (khi tàu tới gần) nên lúc này chưa có meta
			_islands.append([isl, isl.position.x, isl.position.z, isl.bound, big, big or isl.has_meta("seabed")])
			if big:
				# Nơi có công trình chạm nước (nhà sàn trong đầm, cầu gỗ, cồn cát, bãi tàu đắm): chừa ra như trước cảng.
				for poi: Dictionary in (isl as BigIsle).pois:
					var at: Vector2 = poi["pos"]
					if isl.height_local(at.x, at.y) < 2.5 or str(poi["kind"]) in ["stilt", "jetty", "cay", "wreck", "fort"]:
						_ports.append(at + Vector2(isl.position.x, isl.position.z))
		if isl.has_port:
			_ports.append(Vector2(isl.pier_end.x, isl.pier_end.z))
			_ports.append(Vector2(isl.mooring.origin.x, isl.mooring.origin.z))
		if str(isl.def.get("kind", "")) in ["snow", "ice"]:
			_cold.append([Vector2(isl.position.x, isl.position.z), isl.bound])
	visible = false
	fauna = SeaFauna.new()
	fauna.floor_ref = self
	add_child(fauna)
	var light := SeaLight.new()
	light.floor_ref = self
	add_child(light)
	# Dựng sẵn mọi mesh cây, đá, sinh vật ngay lúc nạp: lần đầu nhảy xuống nước không khựng.
	var t0 := Time.get_ticks_usec()
	_check_quality()
	while SeaKit.warm_one() or SeaFlora.warm_one() or SeaCreatures.warm_one():
		pass
	stats["warm_ms"] = (Time.get_ticks_usec() - t0) / 1000.0


## Mức đồ hoạ đổi thì mật độ và tầm nhìn cây đổi theo; ô đang có dựng lại.
func _check_quality() -> void:
	var q := clampi(Settings.quality, 0, 2)
	if q == _quality:
		return
	_quality = q
	SeaKit.set_level([0.45, 0.72, 1.0][q], [0.65, 0.82, 1.0][q])
	if not _tiles.is_empty():
		clear_all()


# ---------- Độ cao chuẩn ----------

## Đáy tự nhiên của biển khơi (số âm). Thềm nông 13–19 m, dốc thoải, đồng bằng ~34 m, rãnh sâu tới ~70 m, gò đá.
func natural(x: float, z: float) -> float:
	var t := smoothstep(-0.20, 0.32, _n_base.get_noise_2d(x, z))
	var d := lerpf(16.0 + _n_shelf.get_noise_2d(x, z) * 4.0, 34.0, t)
	var r := absf(_n_trench.get_noise_2d(x, z))
	if r < 0.075:
		d += 36.0 * smoothstep(0.075, 0.0, r) * lerpf(0.4, 1.0, t)
	d += _n_roll.get_noise_2d(x, z) * 2.4 + _n_fine.get_noise_2d(x, z) * 0.28
	var m := _n_mound.get_noise_2d(x, z)
	if m > 0.44:
		d -= 11.0 * smoothstep(0.44, 0.82, m)
	var k := _n_rock.get_noise_2d(x, z)
	if k > 0.26:
		# Bãi đá: gờ và khe sắc, sâu 3–4 m.
		var c := absf(_n_crag.get_noise_2d(x, z))
		d += (smoothstep(0.26, 0.0, c) * 3.4 - 1.2 * smoothstep(0.30, 0.65, c)) * smoothstep(0.26, 0.40, k)
	if d < 15.0:
		d = 15.0 - 2.5 * (1.0 - exp((d - 15.0) / 2.5))
	return -d


## Quãng (m) từ chân đảo ra ngoài; <= 0 là chỗ đảo tự lo địa hình.
static func _past_lip(e: Array, gx: float, gz: float) -> float:
	var x := gx - float(e[1])
	var z := gz - float(e[2])
	if bool(e[4]):
		var big: Variant = e[0]
		return -float(big._sd(x, z, sqrt(x * x + z * z))) - BIG_FOOT
	return (e[0] as Island).past_lip(x, z)


## Đảo e đã có thảm Seabed (scripts/seabed.gd) lo chỗ nông này? Seabed chỉ rải quanh bờ ngoài (0,6–1,3 lần bán kính bờ),
## nên giữa đầm của vành san hô vẫn thuộc về đáy biển chung.
static func carpeted(e: Array, p: Vector2) -> bool:
	if not bool(e[5]):
		return false
	var q := p - Vector2(e[1], e[2])
	var d := q.length()
	if d >= float(e[3]) * 1.5:
		return false
	return not bool(e[4]) or d > (e[0] as Island).rim(q.angle()) * 0.58


## Đảo, điểm lặn, lục địa ở gần ô REG chứa (x, z). Gọi được từ luồng phụ.
func _region(x: float, z: float) -> Dictionary:
	var k := Vector2i(floori(x / REG), floori(z / REG))
	_reg_mutex.lock()
	var got: Variant = _regions.get(k)
	_reg_mutex.unlock()
	if got != null:
		return got
	var c := Vector2((k.x + 0.5) * REG, (k.y + 0.5) * REG)
	var half := REG * 0.7072
	var out := {"isl": [], "sites": [], "ports": [], "main": false, "cold": 0.0}
	for e: Array in _islands:
		if c.distance_to(Vector2(e[1], e[2])) < float(e[3]) * 1.5 + SKIRT + half:
			(out["isl"] as Array).append(e)
	for s: Dictionary in _sites:
		if c.distance_to(s["c"]) < float(s["r"]) * 1.3 + half:
			(out["sites"] as Array).append(s)
	for p: Vector2 in _ports:
		if c.distance_to(p) < 130.0 + half:
			(out["ports"] as Array).append(p)
	if _mainland != null:
		out["main"] = _mainland.sdist(c.x, c.y) > -760.0 - half * 1.5
	for q: Array in _cold:
		var d := c.distance_to(q[0]) - float(q[1])
		out["cold"] = maxf(float(out["cold"]), smoothstep(2000.0, 1200.0, d))
	_reg_mutex.lock()
	_regions[k] = out
	_reg_mutex.unlock()
	return out


## Độ cao đáy tại (x, z) và phần đã có lưới đất che: x = độ cao, y = 0 biển khơi .. 1 đã nằm dưới lưới đảo / lục địa.
func sample(x: float, z: float, reg: Dictionary) -> Vector2:
	var m := -30.0
	if bool(reg["main"]):
		m = _mainland.height(x, z)
	var lip := INF
	var inside := -INF
	var foot_sum := 0.0
	var foot_w := 0.0
	for e: Array in reg["isl"]:
		var l := _past_lip(e, x, z)
		if l >= SKIRT:
			continue
		var fh := (e[0] as Island).height_local(x - float(e[1]), z - float(e[2]))
		if l <= 0.0:
			inside = maxf(inside, fh)
			continue
		lip = minf(lip, l)
		# Hai đảo sát nhau: trộn chân của cả hai, đảo nào gần hơn thì nặng hơn (chỉ lấy đảo gần nhất là có bậc ở đường phân giới).
		var wt := (1.0 - smoothstep(0.0, SKIRT, l)) / maxf(l, 0.02)
		foot_sum += fh * wt
		foot_w += wt
	if inside > -INF:
		return Vector2(maxf(m, inside), 1.0)
	if m >= MAIN_CUT:
		return Vector2(m, 1.0)
	var h := natural(x, z)
	for s: Dictionary in reg["sites"]:
		var lx := x - (s["c"] as Vector2).x
		var lz := z - (s["c"] as Vector2).y
		var q := sqrt(lx * lx + lz * lz) / float(s["r"])
		if q < 1.3:
			h = lerpf(DiveSite.floor_h(s["noise"], float(s["depth"]), lx, lz, float(s["flat"])), h, smoothstep(0.76, 1.3, q))
	var foot := h
	if foot_w > 0.0:
		foot = foot_sum / foot_w
		h = lerpf(foot, h, smoothstep(0.0, SKIRT, lip))
	var cover := smoothstep(14.0, 6.0, lip)
	if m > -29.0:
		# Lưới lục địa còn thò xuống quá MAIN_CUT tới một ô ở bờ dốc: bám đúng mặt đó tới -17 rồi mới chuyển sang đáy tự nhiên.
		h = lerpf(m, h, smoothstep(-17.0, -28.0, m))
		if lip < 40.0:
			# Ngay chân đảo mà cũng là thềm lục địa: nối vào đúng mức bên trong chân đảo (max của hai mặt), không thành bậc.
			h = lerpf(maxf(m, foot), h, smoothstep(0.0, 40.0, lip))
		cover = maxf(cover, smoothstep(-19.0, -15.5, m))
	return Vector2(h, minf(cover, 0.999))


## Độ cao đáy biển chuẩn (luồng chính). Chỗ đã dựng lưới thì lấy đúng mặt lưới đang thấy và đang va chạm (rẻ hơn, và người
## lặn, cá, đồ rơi luôn khớp mặt cát); chưa dựng thì tính từ noise.
func at(x: float, z: float) -> float:
	var k := Vector2i(floori(x / TILE), floori(z / TILE))
	var t: Variant = _tiles.get(k)
	if t != null:
		return grid_h((t as Dictionary)["heights"], x - k.x * TILE, z - k.y * TILE)
	return sample(x, z, _region(x, z)).x


# ---------- Sinh cảnh ----------

## x = loại (enum ở trên), y = độ đậm 0..1 (mép vùng thưa dần).
func biome(x: float, z: float, h: float, cold: float) -> Vector2:
	if h < -40.0:
		return Vector2(DEEP, smoothstep(-40.0, -46.0, h))
	if cold > 0.5:
		return Vector2(COLD, cold)
	var k := _n_rock.get_noise_2d(x, z)
	if k > 0.28:
		return Vector2(ROCK, smoothstep(0.28, 0.40, k))
	var e := _n_eco.get_noise_2d(x, z)
	if h > -26.0:
		if e > 0.10:
			return Vector2(REEF, smoothstep(0.10, 0.26, e) * smoothstep(-26.0, -22.0, h))
		if e < -0.34 and h > -23.0:
			return Vector2(GRASS, smoothstep(-0.34, -0.46, e))
	if h > -31.0 and h < -12.0 and e < -0.04 and e > -0.34:
		return Vector2(KELP, smoothstep(-0.04, -0.12, e) * smoothstep(-0.34, -0.27, e) * smoothstep(-31.0, -28.0, h))
	return Vector2(SAND, 1.0)


## Sinh cảnh tại một điểm (luồng chính): [loại, độ đậm].
func biome_at(p: Vector3) -> Array:
	var reg := _region(p.x, p.z)
	var b := biome(p.x, p.z, sample(p.x, p.z, reg).x, float(reg["cold"]))
	return [int(b.x), b.y]


const FLOOR_COL := [
	Color(0.70, 0.63, 0.48), Color(0.76, 0.70, 0.56), Color(0.50, 0.46, 0.33), Color(0.47, 0.49, 0.32),
	Color(0.40, 0.385, 0.36), Color(0.60, 0.62, 0.63), Color(0.30, 0.31, 0.33)]


func _color(b: Vector2, h: float, slope: float, cover: float, x: float, z: float) -> Color:
	var c: Color = (FLOOR_COL[SAND] as Color).lerp(FLOOR_COL[int(b.x)], b.y)
	var mot := _n_roll.get_noise_2d(x * 2.6 + 90.0, z * 2.6)
	c = c.lerp(c.darkened(0.24), smoothstep(0.0, 0.5, mot))
	c = c.lerp(FLOOR_COL[ROCK], smoothstep(0.10, 0.24, slope) * 0.9)
	# Gần chân đảo / thềm lục địa: cùng màu cát ướt với lưới đất để không thấy đường nối.
	return c.lerp(Color(0.64, 0.58, 0.45), cover)


# ---------- Vòng đời ----------

func _wanted(cam: Camera3D) -> bool:
	if force:
		return true
	var ch: Variant = world.get("character")
	if ch != null and bool(ch.get("active")):
		if ch.get("ship") != null:
			return false                 # khoang tàu dưới mực nước vẫn khô
		if str(ch.get("level")) in ["swim", "dive"]:
			return true
	var p := cam.global_position
	return p.y < Waves.height(p.x, p.z) - 0.05 and at(p.x, p.z) < p.y


func _process(delta: float) -> void:
	if not active:
		_tick -= delta
		if _tick > 0.0:
			return
		_tick = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not _wanted(cam):
		if active:
			_show(false)
			_idle = 0.0
		elif not _tiles.is_empty() or not _running.is_empty():
			_collect()
			_idle += 0.2
			if _idle > LINGER:
				clear_all()
		return
	if not active:
		_check_quality()
		_show(true)
	_tick -= delta
	var f := _focus if force else Vector2(cam.global_position.x, cam.global_position.z)
	if _tick <= 0.0:
		_tick = 0.12
		_update(f, DEEP_VIEW if cam.global_position.y < -18.0 else VIEW)
	_collect()
	# Tối đa ~2 ms mỗi khung cho việc đưa ô vào cảnh: mặt đáy trước, cây đá sau.
	var t0 := Time.get_ticks_usec()
	while not _done.is_empty() and Time.get_ticks_usec() - t0 < 2000:
		_apply(_done.pop_front())
	_work(2000 - (Time.get_ticks_usec() - t0))


## Chạy các việc nhỏ đang chờ trong chừng us micro giây.
func _work(us: int) -> void:
	var t0 := Time.get_ticks_usec()
	var n := 0
	while n < _steps.size() and Time.get_ticks_usec() - t0 < us:
		var e: Array = _steps[n]
		n += 1
		if _tiles.has(e[0]) and is_same(_tiles[e[0]], e[1]):
			var t1 := Time.get_ticks_usec()
			(e[2] as Callable).call()
			stats["step_ms_max"] = maxf(float(stats.get("step_ms_max", 0.0)), (Time.get_ticks_usec() - t1) / 1000.0)
	if n > 0:
		_steps = _steps.slice(n)


## Hiện / giấu cả đáy biển (cây đá vẽ thẳng qua RenderingServer nên không theo visible của nút).
func _show(on: bool) -> void:
	active = on
	visible = on
	fauna.set_on(on)
	for t: Dictionary in _tiles.values():
		t["on"] = on
		for r: RID in t.get("rids", []):
			RenderingServer.instance_set_visible(r, on)


## Dựng ngay mọi ô quanh pos (chặn luồng chính): chỉ cho kịch bản thử.
func prepare(pos: Vector3) -> void:
	force = true
	_check_quality()
	_show(true)
	var f := Vector2(pos.x, pos.z)
	_focus = f
	for i in 80:
		_update(f, VIEW)
		if _running.is_empty() and _done.is_empty():
			break
		for tid: int in _running.keys():
			WorkerThreadPool.wait_for_task_completion(tid)
			_done.append(_running[tid])
		_running.clear()
		while not _done.is_empty():
			_apply(_done.pop_front())
	_work(100000000)


func clear_all() -> void:
	for tid: int in _running.keys():
		WorkerThreadPool.wait_for_task_completion(tid)
	_running.clear()
	_done.clear()
	_steps.clear()
	for k: Vector2i in _tiles.keys():
		_free_tile(k)


func _exit_tree() -> void:
	clear_all()
	if main == self:
		main = null


static func _tile_dist(f: Vector2, k: Vector2i) -> float:
	var q := f.clamp(Vector2(k.x * TILE, k.y * TILE), Vector2((k.x + 1) * TILE, (k.y + 1) * TILE))
	return f.distance_to(q)


## Đảo lớn trả độ cao phẳng -10 ở mọi chỗ ngoài chân đảo, và ô va chạm 256 m của nó (scripts/big_terrain.gd) giữ nguyên mặt
## phẳng vô hình đó: người lặn sẽ đụng "sàn" ở -10 trong khi đáy thật sâu hơn nhiều. Hạ phần ngoài chân đảo xuống khỏi đáy.
func _cut_big(f: Vector2) -> void:
	for e: Array in _islands:
		if not bool(e[4]) or f.distance_to(Vector2(e[1], e[2])) > float(e[3]) + 600.0:
			continue
		for t: Dictionary in (e[0] as BigIsle).terrain._tiles.values():
			var body: Variant = t["node"]
			if int(t["lvl"]) != 0 or body == null or (body as Node).has_meta("sea_cut"):
				continue
			(body as Node).set_meta("sea_cut", true)
			for cs: Node in (body as Node).get_children():
				if not cs is CollisionShape3D or not (cs as CollisionShape3D).shape is HeightMapShape3D:
					continue
				var hm := (cs as CollisionShape3D).shape as HeightMapShape3D
				var k := (cs as CollisionShape3D).scale.y
				var src := hm.map_data
				var hs := src.duplicate()
				var wd := hm.map_width
				var lim := -9.9 / k
				var cut := false
				for j in hm.map_depth:
					for i in wd:
						# Giữ lại một mắt lưới sát chân đảo để mặt cát đang thấy vẫn đỡ được người.
						if src[j * wd + i] < lim and src[j * wd + maxi(i - 1, 0)] < lim and src[j * wd + mini(i + 1, wd - 1)] < lim \
							and src[maxi(j - 1, 0) * wd + i] < lim and src[mini(j + 1, hm.map_depth - 1) * wd + i] < lim:
							hs[j * wd + i] = -90.0 / k
							cut = true
				if cut:
					hm.map_data = hs


func _update(f: Vector2, view: float) -> void:
	_cut_big(f)
	for k: Vector2i in _tiles.keys():
		if _tile_dist(f, k) > KEEP:
			_free_tile(k)
	if _running.size() + _done.size() >= MAX_RUNNING * 2:
		return
	var busy := {}
	for j: Dictionary in _running.values():
		busy[j["key"]] = true
	for j2: Dictionary in _done:
		busy[j2["key"]] = true
	var c := Vector2i(floori(f.x / TILE), floori(f.y / TILE))
	var n := ceili(view / TILE)
	var want: Array = []
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var k2 := c + Vector2i(dx, dz)
			if _tiles.has(k2) or busy.has(k2):
				continue
			var d := _tile_dist(f, k2)
			if d < view:
				want.append([d, k2])
	want.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for w: Array in want:
		if _running.size() >= MAX_RUNNING * 2:
			break
		var job := {"key": w[1]}
		_running[WorkerThreadPool.add_task(_run_job.bind(job), false, "sea_floor")] = job


func _collect() -> void:
	for tid: int in _running.keys():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_done.append(_running[tid])
			_running.erase(tid)


# ---------- Luồng phụ: tính một ô ----------

func _run_job(job: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var key: Vector2i = job["key"]
	var o := Vector2(key.x * TILE, key.y * TILE)
	var reg := _region(o.x + TILE * 0.5, o.y + TILE * 0.5)
	# Ô nằm vắt qua hai vùng tra nhanh thì gộp lại.
	for cx: float in [-STEP, TILE + STEP]:
		for cz: float in [-STEP, TILE + STEP]:
			var r2 := _region(o.x + cx, o.y + cz)
			if not is_same(r2, reg):
				reg = _merge(reg, r2)
	var W := N + 3
	var hb := PackedFloat32Array()
	var cv := PackedFloat32Array()
	hb.resize(W * W)
	cv.resize(W * W)
	for j in W:
		for i in W:
			var s := sample(o.x + (i - 1) * STEP, o.y + (j - 1) * STEP, reg)
			hb[j * W + i] = s.x
			cv[j * W + i] = s.y
	var V := N + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var heights := PackedFloat32Array()
	verts.resize(V * V)
	norms.resize(V * V)
	cols.resize(V * V)
	heights.resize(V * V)
	var cold := float(reg["cold"])
	var bio := PackedVector2Array()
	bio.resize(V * V)
	var bedk := PackedByteArray()          # CUSTOM0 cho shader đất: g vụn san hô, b sỏi đá, a bùn thực vật
	bedk.resize(V * V * 4)
	for j in V:
		for i in V:
			var k := j * V + i
			var b := (j + 1) * W + i + 1
			var h := hb[b]
			var x := o.x + i * STEP
			var z := o.y + j * STEP
			# Dưới lưới đảo / lục địa: hạ xuống một chút (sâu dần vào trong) để hai mặt không trùng nhau.
			var y := h
			if cv[b] > 0.0:
				y -= 0.05 * cv[b]
				if cv[b] >= 1.0:
					y -= 1.4 * smoothstep(MAIN_CUT if bool(reg["main"]) else -9.95, -9.0, h)
			verts[k] = Vector3(i * STEP - TILE * 0.5, y, j * STEP - TILE * 0.5)
			heights[k] = h
			var nrm := Vector3(hb[b - 1] - hb[b + 1], 2.0 * STEP, hb[b - W] - hb[b + W]).normalized()
			norms[k] = nrm
			bio[k] = biome(x, z, h, cold)
			cols[k] = _color(bio[k], h, 1.0 - nrm.y, cv[b], x, z)
			var bi := int(bio[k].x)
			var bw := bio[k].y * (1.0 - cv[b])
			var slope := 1.0 - nrm.y
			bedk[k * 4 + 1] = int(255.0 * clampf((0.85 if bi == REEF else (0.25 if bi == ROCK else 0.0)) * bw, 0.0, 1.0))
			bedk[k * 4 + 2] = int(255.0 * clampf((0.75 if bi == ROCK else (0.70 if bi == COLD else (0.45 if bi == KELP else 0.0))) * bw + smoothstep(0.04, 0.12, slope) * 0.7, 0.0, 1.0))
			bedk[k * 4 + 3] = int(255.0 * clampf((0.75 if bi == GRASS else (0.55 if bi == KELP else 0.0)) * bw, 0.0, 1.0))
	var idx := PackedInt32Array()
	for j in N:
		for i in N:
			var a := j * V + i
			var c2 := a + V
			# Ô con nằm hẳn dưới mặt đảo thì khỏi vẽ.
			if minf(minf(heights[a], heights[a + 1]), minf(heights[c2], heights[c2 + 1])) > -9.0:
				continue
			idx.append_array(PackedInt32Array([a, a + 1, c2, a + 1, c2 + 1, c2]))
	job["verts"] = verts
	job["norms"] = norms
	job["cols"] = cols
	job["bed"] = bedk
	job["idx"] = idx
	job["heights"] = heights
	var plan := SeaFlora.plan(self, key, o, heights, bio, reg)
	job["plan"] = plan
	job["cells"] = _bucket(plan["solids"])
	job["ms"] = (Time.get_ticks_usec() - t0) / 1000.0


static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {"main": bool(a["main"]) or bool(b["main"]), "cold": maxf(float(a["cold"]), float(b["cold"]))}
	for k: String in ["isl", "sites", "ports"]:
		var l: Array = (a[k] as Array).duplicate()
		for v: Variant in b[k]:
			if not l.has(v):
				l.append(v)
		out[k] = l
	return out


## Độ cao đúng trên lưới của ô (lx, lz tính từ góc ô), cùng cách chia tam giác với mesh.
static func grid_h(hs: PackedFloat32Array, lx: float, lz: float) -> float:
	var fx := clampf(lx / STEP, 0.0, N - 0.001)
	var fz := clampf(lz / STEP, 0.0, N - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var w := N + 1
	# Đường chéo ô nối (i+1, j) với (i, j+1), đúng như HeightMapShape3D chia tam giác: mắt thấy, va chạm và hàm này là một mặt.
	var h10 := hs[j * w + i + 1]
	var h01 := hs[(j + 1) * w + i]
	if u + v <= 1.0:
		var h00 := hs[j * w + i]
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	var h11 := hs[(j + 1) * w + i + 1]
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)


# ---------- Luồng chính: đưa ô vào cảnh ----------

func _apply(job: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var key: Vector2i = job["key"]
	if _tiles.has(key):
		return
	var root := Node3D.new()
	root.name = "F_%d_%d" % [key.x, key.y]
	root.position = Vector3((key.x + 0.5) * TILE, 0.0, (key.y + 0.5) * TILE)
	add_child(root)
	var tile := {"node": root, "body": RID(), "plan": job["plan"], "heights": job["heights"], "on": visible}
	_tiles[key] = tile
	tile["cells"] = job["cells"]
	for c: Vector2i in job["cells"]:
		if not _cells.has(c):
			_cells[c] = {}
		(_cells[c] as Dictionary)[key] = job["cells"][c]
	if not (job["idx"] as PackedInt32Array).is_empty():
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = job["verts"]
		arr[Mesh.ARRAY_NORMAL] = job["norms"]
		arr[Mesh.ARRAY_COLOR] = job["cols"]
		arr[Mesh.ARRAY_CUSTOM0] = job["bed"]
		arr[Mesh.ARRAY_INDEX] = job["idx"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, VegLod.CUSTOM_FMT)
		var mi := MeshInstance3D.new()
		mi.name = "Floor"
		mi.mesh = mesh
		mi.material_override = Island._terrain_mat()
		mi.layers = 2                # vật liệu đất đã tự vẽ lưới nắng: tấm chiếu nắng của DiveSite (lớp 1) bỏ qua
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		# Va chạm: lưới độ cao như lục địa.
		var hm := HeightMapShape3D.new()
		hm.map_width = N + 1
		hm.map_depth = N + 1
		var hs := PackedFloat32Array()
		var vs: PackedVector3Array = job["verts"]
		hs.resize(vs.size())
		for i in vs.size():
			hs[i] = vs[i].y / STEP
		hm.map_data = hs
		var sb := StaticBody3D.new()
		sb.name = "Ground"
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = hm
		cs.scale = Vector3.ONE * STEP
		sb.add_child(cs)
		root.add_child(sb)
	for st: Callable in SeaFlora.steps(root, job["plan"], tile):
		_steps.append([key, tile, st])
	fauna.add_tile(key, job["plan"])
	stats["tiles"] = int(stats["tiles"]) + 1
	stats["job_ms_sum"] = float(stats["job_ms_sum"]) + float(job["ms"])
	stats["job_ms_max"] = maxf(float(stats["job_ms_max"]), float(job["ms"]))
	stats["apply_ms_max"] = maxf(float(stats["apply_ms_max"]), (Time.get_ticks_usec() - t0) / 1000.0)


func _free_tile(k: Vector2i) -> void:
	var t: Dictionary = _tiles[k]
	fauna.drop_tile(k)
	for r: RID in t.get("rids", []):
		RenderingServer.free_rid(r)
	(t["node"] as Node).queue_free()
	if (t["body"] as RID).is_valid():
		PhysicsServer3D.free_rid(t["body"])
	for c: Vector2i in t["cells"]:
		var d: Dictionary = _cells[c]
		d.erase(k)
		if d.is_empty():
			_cells.erase(c)
	_tiles.erase(k)


# ---------- Hỏi vật cản cho sinh vật ----------

## Chia khối đặc vào ô vuông CELL m (khối nào chạm ô nào, tính dư BODY m thân con vật): mỗi con vật chỉ phải xét vài khối ngay cạnh.
static func _bucket(solids: Array) -> Dictionary:
	var out := {}
	for s: Array in solids:
		var c: Vector3 = s[0]
		var r := float(s[1]) + BODY
		for kz in range(floori((c.z - r) / CELL), floori((c.z + r) / CELL) + 1):
			for kx in range(floori((c.x - r) / CELL), floori((c.x + r) / CELL) + 1):
				var k := Vector2i(kx, kz)
				if not out.has(k):
					out[k] = []
				(out[k] as Array).append(s)
	return out


## Các khối đặc (đá, san hô cao...) chạm vòng bán kính r quanh điểm: [Vector3 tâm, bán kính] (r lớn thì một khối có thể lặp lại).
func _solids_near(x: float, z: float, r: float) -> Array:
	var out: Array = []
	var e := maxf(r - BODY, 0.0)
	for kz in range(floori((z - e) / CELL), floori((z + e) / CELL) + 1):
		for kx in range(floori((x - e) / CELL), floori((x + e) / CELL) + 1):
			var d: Variant = _cells.get(Vector2i(kx, kz))
			if d == null:
				continue
			for list: Array in (d as Dictionary).values():
				for s: Array in list:
					var c: Vector3 = s[0]
					var rr := r + float(s[1])
					if (c.x - x) * (c.x - x) + (c.z - z) * (c.z - z) < rr * rr:
						out.append(s)
	return out


## Mức thấp nhất mà đàn cá bán kính r quanh (x, z) được bơi: trên đáy và trên đỉnh mọi tảng đá trong vòng đó.
func clear_top(x: float, z: float, r: float) -> float:
	var top := at(x, z)
	for i in 6:
		var a := TAU * i / 6.0
		top = maxf(top, at(x + cos(a) * r, z + sin(a) * r))
	for s: Array in _solids_near(x, z, r):
		top = maxf(top, (s[0] as Vector3).y + float(s[1]))
	return top


## Mặt đáy đúng như lưới đang vẽ (con bò đáy bám theo mặt này, không chìm không hở); ô chưa dựng thì theo công thức.
func mesh_at(x: float, z: float) -> float:
	return at(x, z)


## Pháp tuyến đáy.
func normal(x: float, z: float) -> Vector3:
	return Vector3(mesh_at(x - 0.6, z) - mesh_at(x + 0.6, z), 1.2, mesh_at(x, z - 0.6) - mesh_at(x, z + 0.6)).normalized()


## Khoảng cách (m) tới mép vùng của điểm lặn gần nhất; âm = ở trong (chỗ đó DiveSite tự thả cá).
func site_gap(p: Vector3) -> float:
	var best := INF
	for s: Dictionary in _region(p.x, p.z)["sites"]:
		best = minf(best, Vector2(p.x, p.z).distance_to(s["c"]) - float(s["r"]) * 0.74)
	return best


## Vector đẩy điểm p (thân bán kính r) ra khỏi đá.
func solid_push(p: Vector3, r: float) -> Vector3:
	for s: Array in _solids_near(p.x, p.z, r):
		var d := p - (s[0] as Vector3)
		var gap := float(s[1]) + r - d.length()
		if gap > 0.0:
			if d.length() < 0.05:
				d = Vector3.UP
			return d.normalized() * gap
	return Vector3.ZERO


func node_count() -> int:
	var n := 0
	for t: Dictionary in _tiles.values():
		n += (t["node"] as Node).find_children("*", "", true, false).size() + 1
	return n + fauna.node_count()
