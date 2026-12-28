class_name ChartFog
extends RefCounted
## AQ5: mây che hải đồ. Lưới ô vuông CELL mét phủ kín hải đồ, mỗi ô một bit: 0 = còn mây, 1 = đã tới.
## Game.fog giữ một đối tượng này; lưu bằng encode() (gói bit rồi nén, vài trăm byte), nạp bằng decode().

const CELL := 150.0
const W := 260                  # Game.WORLD_HALF.x * 2 / CELL
const H := 180                  # Game.WORLD_HALF.y * 2 / CELL

var legacy := false             # save cũ chưa có mây: Charts.setup() mở sẵn những nơi người chơi đã tới
var opened := 0                 # số ô đã mở
var ver := 0                    # tăng mỗi lần có ô mới (biết lúc nào phải nạp lại hình)
var _b := PackedByteArray()     # W * H byte, 0 hoặc 255 (đưa thẳng vào hình L8)
var _tex: ImageTexture
var _tex_ver := -1


func _init() -> void:
	_b.resize(W * H)


## Góc tây bắc của hải đồ (x, z toàn cục).
static func corner() -> Vector2:
	return Vector2(Game.WORLD_CENTER.x - Game.WORLD_HALF.x, Game.WORLD_CENTER.z - Game.WORLD_HALF.y)


## Chỗ (x, z) đã tan mây chưa. Ngoài mép hải đồ thì tính theo ô sát mép.
func seen(x: float, z: float) -> bool:
	var q := (Vector2(x, z) - corner()) / CELL
	return _b[clampi(int(q.y), 0, H - 1) * W + clampi(int(q.x), 0, W - 1)] > 0


## Tan mây trong vòng r mét quanh (x, z). Trả số ô vừa mở.
func reveal(x: float, z: float, r: float) -> int:
	var q := (Vector2(x, z) - corner()) / CELL
	var k := r / CELL
	var got := 0
	for cy in range(maxi(0, int(floor(q.y - k))), mini(H - 1, int(q.y + k)) + 1):
		for cx in range(maxi(0, int(floor(q.x - k))), mini(W - 1, int(q.x + k)) + 1):
			var i := cy * W + cx
			if _b[i] == 0 and Vector2(cx + 0.5, cy + 0.5).distance_to(q) <= k:
				_b[i] = 255
				got += 1
	if got > 0:
		opened += got
		ver += 1
	return got


## Tan mây dọc một chặng đường.
func reveal_line(a: Vector2, b: Vector2, r: float) -> void:
	var n := maxi(1, int(ceil(a.distance_to(b) / (r * 0.7))))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		reveal(p.x, p.y, r)


func reveal_all() -> void:
	_b.fill(255)
	opened = W * H
	ver += 1


## Phần hải đồ đã mở (0..1).
func share() -> float:
	return float(opened) / (W * H)


func texture() -> ImageTexture:
	if _tex_ver != ver or _tex == null:
		var img := Image.create_from_data(W, H, false, Image.FORMAT_L8, _b)
		if _tex == null:
			_tex = ImageTexture.create_from_image(img)
		else:
			_tex.update(img)
		_tex_ver = ver
	return _tex


## Bản chụp lưới lúc này (hải đồ giữ lại để cho mây tan dần từ lần mở trước).
func snapshot() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_L8, _b))


func encode() -> String:
	var bits := PackedByteArray()
	bits.resize((W * H + 7) / 8)
	for i in W * H:
		if _b[i] > 0:
			bits[i >> 3] |= 1 << (i & 7)
	return Marshalls.raw_to_base64(bits.compress(FileAccess.COMPRESSION_DEFLATE))


## v lạ, hỏng hay không có: mây kín và đánh dấu legacy.
static func decode(v: Variant) -> ChartFog:
	var f := ChartFog.new()
	f.legacy = true
	if not v is String or v == "":
		return f
	var n := (W * H + 7) / 8
	var bits := Marshalls.base64_to_raw(v).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	if bits.size() != n:
		return f
	for i in W * H:
		if bits[i >> 3] & (1 << (i & 7)):
			f._b[i] = 255
			f.opened += 1
	f.legacy = false
	f.ver = 1
	return f
