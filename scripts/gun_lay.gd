class_name GunLay
extends RefCounted
## AH1: đặt nòng pháo tàu mình. Boong tàu lớn cao hơn mặt nước 9 m, bắn ngang thì đạn bay qua đầu tàu nhỏ ở sát
## mạn, nên góc bắn phải tính cả độ cao miệng pháo và nòng phải chúc xuống được. Đường ngắm vẽ ra dùng đúng phép
## tính của viên đạn (scripts/cannonball.gd) nên khớp chỗ rơi.
## Tàu máy vẫn bắn theo phép cũ (Ship.ballistic_elev) để độ khó không đổi.

const MAX_UP := 0.70            # rad: nòng ngóc tối đa
const MAX_DOWN := 0.85          # rad: pháo mạn chúc tối đa (~49°): pháo boong trên của tàu ba tầng với tới tàu nhỏ áp sát
const END_DOWN := 0.35          # rad: pháo mũi / đuôi chúc tối đa (~20°), vướng xà mũi và vách đuôi
const START := 0.6              # đạn hiện ra cách miệng nòng chừng này (Ship._shoot)
const TICK := 1.0 / 60.0        # bước vật lý của viên đạn

# Chuột → tầm khi ngắm tay: từ xa vào tới KNEE giữ đúng cảm giác cũ (mỗi rad chuột đổi SLOPE mét), gần hơn nữa thì
# nhích chậm dần cho tới tầm gần nhất của khẩu.
const HAND_KNEE := 35.0         # tự đứng một khẩu pháo
const HAND_SLOPE := 530.0
const HAND_SPAN := 0.2          # rad chuột dành cho quãng gần
const HELM_FAR := 462.0         # cầm lái, camera hạ thấp hết
const HELM_KNEE := 60.0
const HELM_SLOPE := 473.0
const HELM_TOP := 0.04          # cam_pitch ứng với HELM_FAR
const HELM_SPAN := 0.31


## Góc bắn (đường thấp) để đạn đi qua điểm cách x mét theo phương ngang, cao hơn miệng nòng y mét.
static func elev(x: float, y: float, down := MAX_DOWN) -> float:
	x = maxf(x, 0.5)
	var v2 := Game.BALL_SPEED * Game.BALL_SPEED
	var a := Game.BALL_GRAV * x * x / (2.0 * v2)
	var disc := x * x - 4.0 * a * (y + a)
	if disc < 0.0:
		return MAX_UP
	return clampf(atan((x - sqrt(disc)) / (2.0 * a)), -down, MAX_UP)


## Miệng nòng cao h mét trên mặt nước, góc e: đạn chạm nước cách bao nhiêu mét.
static func reach(h: float, e: float) -> float:
	var vy := Game.BALL_SPEED * sin(e)
	return Game.BALL_SPEED * cos(e) * (vy + sqrt(vy * vy + 2.0 * Game.BALL_GRAV * maxf(h, 0.0))) / Game.BALL_GRAV


## Tầm gần nhất của một khẩu có miệng nòng cao h mét.
static func near(h: float, down := MAX_DOWN) -> float:
	return reach(h, -down)


## Góc ngắm tay → tầm. u: chuột đã kéo xuống quá mức KNEE bao nhiêu rad (âm = còn ở quãng xa).
static func pull(u: float, knee: float, slope: float, span: float, near_: float) -> float:
	if u <= 0.0 or near_ >= knee:
		return maxf(knee - u * slope, near_)
	var k := slope / (knee - near_)
	var tail := exp(-span * k)
	return near_ + (knee - near_) * (exp(-minf(u, span) * k) - tail) / (1.0 - tail)


## Ngược của pull.
static func push(r: float, knee: float, slope: float, span: float, near_: float) -> float:
	if r >= knee or near_ >= knee:
		return (knee - r) / slope
	var k := slope / (knee - near_)
	var tail := exp(-span * k)
	return clampf(-log(clampf((r - near_) / (knee - near_), 0.0, 1.0) * (1.0 - tail) + tail) / k, 0.0, span)


## Cầm lái: camera ngước / hạ (cam_pitch) → tầm bắn. Camera càng cao thì bắn càng gần.
static func helm_range(cam_pitch: float, near_: float) -> float:
	var u := cam_pitch - HELM_TOP - (HELM_FAR - HELM_KNEE) / HELM_SLOPE
	return minf(pull(u, HELM_KNEE, HELM_SLOPE, HELM_SPAN, near_), HELM_FAR)


## Đường bay của đạn từ miệng nòng m tới lúc chạm nước (hoặc hết tầm bay), mỗi điểm cách nhau step giây.
static func path(m: Vector3, dir: Vector3, e: float, life := 7.0, step := 0.05) -> PackedVector3Array:
	var vel := (dir * cos(e) + Vector3.UP * sin(e)) * Game.BALL_SPEED
	var p0 := m + vel.normalized() * START
	var out := PackedVector3Array([p0])
	var t := 0.0
	while t < life:
		t += step
		# Viên đạn cộng trọng lực trước rồi mới dời chỗ, nên rơi thêm nửa bước vật lý.
		var p := p0 + vel * t + Vector3.DOWN * (0.5 * Game.BALL_GRAV * t * (t + TICK))
		var w := Waves.height(p.x, p.z)
		if p.y < w:
			var q := out[out.size() - 1]
			var above := q.y - Waves.height(q.x, q.z)
			out.append(q.lerp(p, clampf(above / maxf(above + w - p.y, 0.001), 0.0, 1.0)))
			break
		out.append(p)
	return out


## Đạn bay được bao lâu theo loại đang nạp (đạn nặng bay ngắn).
static func life(s: Ship) -> float:
	return Ship.HEAVY_LIFE if s.ammo == "heavy" else 7.0


## Độ cao trung bình và cao nhất của miệng pháo một mạn so với mặt nước: [giữa hàng pháo (cục bộ), cao nhất].
static func battery(s: Ship, side: int) -> Array:
	var ms := s._muzzles(side)
	var mid := Vector3.ZERO
	var top := 0.0
	for m: Vector3 in ms:
		mid += m
		top = maxf(top, m.y)
	return [mid / maxf(1.0, ms.size()), top]


## Ngắm vào thân tàu e (không phải mặt nước dưới sống tàu): dời điểm ngắm at lên giữa mạn khô.
static func hull(e: Ship, at: Vector3) -> Vector3:
	return Vector3(at.x, float(e.spec["freeboard"]) * 0.45, at.z)


## Hướng ngang cả loạt phải xoay để bắn tới aim, tính từ hàng pháo (không phải từ giữa tàu: tàu rộng 16 m mà địch
## sát mạn thì lệch hẳn).
static func yaw_to(s: Ship, side_dir: Vector3, aim: Vector3) -> float:
	var to := aim - (s.global_position + side_dir * s.half_beam)
	to.y = 0.0
	if to.dot(side_dir) < 0.5:
		to += side_dir * (0.5 - to.dot(side_dir))
	return side_dir.signed_angle_to(to.normalized(), Vector3.UP)


## Điểm at có nằm trong cung bắn của mạn side_dir không. Tàu dài mà địch áp sát thì chỉ cần nó ngang tầm hàng pháo,
## dù nhìn từ giữa tàu nó lệch hẳn về mũi hay đuôi. min_dot: cos góc lệch tối đa.
static func bears(s: Ship, side_dir: Vector3, at: Vector3, min_dot: float) -> bool:
	var to := at - s.global_position
	to.y = 0.0
	var fwd := s.forward()
	var out := to.dot(side_dir)
	if out < 1.0:
		return false
	var along := maxf(0.0, absf(to.dot(fwd)) - s.half_len * 0.55)
	return out / sqrt(out * out + along * along) >= min_dot


## Góc nòng của khẩu có miệng ở m (toàn cục) khi cả loạt cùng xoay yaw về phía aim. d: hướng bắn nằm ngang.
static func lay(m: Vector3, side_dir: Vector3, yaw: float, aim: Vector3, down := MAX_DOWN) -> float:
	var out := (aim - m).dot(side_dir)
	return elev(maxf(out, 0.5) / maxf(cos(yaw), 0.2), aim.y - m.y, down)
