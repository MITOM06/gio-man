class_name DoomedFuse
extends Node
## Tàu vừa bị chiếm: lửa lan và khói dày dần, đúng FUSE giây sau thì nổ, dù mình có sang lục đồ hay không (AT3.1).
## Còn đứng trên đó lúc hết giờ thì diễn cảnh phóng về tàu mình (cutscene "escape"). Tàu mình còn ở sát thì bị tạt mất máu.
## AH4: đạn của tàu khác bắn trúng nó thì mỗi phát có một tỉ lệ nhỏ làm nó nổ kho thuốc súng (tạt sang tàu mình nếu ở sát)
## hoặc thủng rồi chìm. Báo trước WARN giây: chuông, khói đặc, tiếng hô, cho kịp rời tàu. Đạn của mình thì không.
## Gắn làm con của con tàu đó.

const FUSE := 60.0             # giây từ lúc chiếm được tới lúc nổ
const LAST := 10.0             # chuông đổ dồn trong chừng này giây cuối
const MINE_CAP := 0.22         # vụ nổ hẹn giờ lấy của tàu mình tối đa chừng này máu, không bao giờ làm chìm
const SPREAD := 45.0           # giây để lửa lan hết con tàu (chỉ để nhìn)
const BLAST_POWER := 1.6
const P_BLOW := 0.05           # mỗi phát đạn lạc: tỉ lệ lửa bén vào kho thuốc súng
const P_HOLE := 0.05           # mỗi phát đạn lạc: tỉ lệ thủng to rồi chìm
const WARN := 9.0              # giây từ lúc báo tới lúc nổ / chìm
const ABOARD_DMG := 60.0       # người đang đứng trên tàu lúc nó nổ mất chừng này máu
const ABOARD_CAP := 0.65       # nhưng không quá chừng này phần máu tối đa: đang đầy máu thì không chết ngay

var world: Node
var ship: Ship
var t := 0.0
var warn := ""                 # "" | "blow" (sắp nổ) | "hole" (sắp chìm)
var _warn_t := 0.0
var _bell := 0.0
var _puff := 0.0
var _fires := 0


static func arm(w: Node, s: Ship) -> DoomedFuse:
	var d := DoomedFuse.new()
	d.world = w
	d.ship = s
	s.set_meta("doomed", d)
	# Bỏ trống: không lái, không bắn, không dựng người, không áp mạn lại được.
	s.boarded = true
	s.speed = 0.0
	s.sail_level = 0
	s.crew_count = 0
	s.keeps_afloat = true   # chỉ nổ khi hết giờ (_blow), không vì cháy hay va quệt
	s.add_child(d)
	Game.say(Loc.t("Tàu địch đang cháy xuống kho thuốc súng: một phút nữa nổ. Kịp thì leo sang lục đồ, không thì cho tàu ra xa."))
	Sfx.shout("fire")
	return d


## Còn bao nhiêu giây (đạn lạc làm nó nổ sớm thì tính theo lượt báo đó).
func time_left() -> float:
	var left := maxf(0.0, FUSE - t)
	return minf(left, maxf(_warn_t, 0.0)) if warn != "" else left


## Một phát đạn trúng tàu đã chiếm (Ship.take_damage gọi): chỉ tính đạn của tàu / tháp pháo khác.
static func stray_hit(s: Ship, by: Node) -> void:
	var d: DoomedFuse = s.get_meta("doomed") as DoomedFuse
	if d == null or d.warn != "" or s.sinking or not (by is Ship or by is Fort.Tower) or by == d.world.get("player_ship"):
		return
	d.strike(roll())


static func roll() -> String:
	var r := randf()
	return "blow" if r < P_BLOW else ("hole" if r < P_BLOW + P_HOLE else "")


func strike(kind: String) -> void:
	if kind == "":
		return
	warn = kind
	_warn_t = WARN
	_bell = 0.0
	if kind == "blow":
		Game.say(Loc.t("Đạn lạc làm lửa bén tới kho thuốc súng tàu vừa chiếm! Rời khỏi nó ngay!"))
		Sfx.shout("fire", 1.0)
	else:
		Game.say(Loc.t("Đạn lạc xé toạc mạn tàu vừa chiếm, nó sắp chìm! Rời khỏi nó ngay!"))
		Sfx.shout("leak", 1.0)


## Đang báo trước: chuông đổ dồn, khói đen đặc (sắp nổ) hoặc nước phụt ở mạn (sắp chìm).
func _warning(delta: float) -> void:
	_warn_t -= delta
	_bell -= delta
	if _bell <= 0.0:
		_bell = 1.4
		var at := _centre()
		Sfx.play("combat_bell", at, 2.0)
		if warn == "blow":
			FX.burst(world, at + Vector3.UP * 2.0, Color(0.05, 0.045, 0.04, 0.9), 22, Vector3.UP, 20.0, 3.0, 7.0, 4.5, 7.0, 4.0, Vector3(0, 2.2, 0))
		else:
			for sd: float in [-1.0, 1.0]:
				var g := ship.visual.to_global(Vector3(sd * (ship.half_beam + 0.6), 0.0, ShipLayout.z_of(ship.prof, 0.5)))
				FX.splash(world, Vector3(g.x, Waves.height(g.x, g.z), g.z), 0.7)
	if _warn_t > 0.0:
		return
	if warn == "blow":
		_blow()
	else:
		_founder()


## Thủng rồi chìm êm: không nổ, không tạt sang ai. Người còn đứng trên đó rơi xuống biển (world._eject_from_sinking).
func _founder() -> void:
	set_process(false)
	ship.set_meta("no_splash", true)
	ship.set_meta("founder", true)
	ship.keeps_afloat = false
	Sfx.play("sink", _centre(), 4.0)
	ship.take_damage(ship.max_hp * 10.0, ship.global_position, null)


## Người còn đứng trên tàu lúc nó nổ: bị thương nặng và văng xuống biển, về phía không có tàu mình.
func _throw_person(at: Vector3) -> void:
	var ch := world.get("character") as PlayerCharacter
	if ch == null or not ch.active or not ch.alive or ch.ship != ship:
		return
	var hud: Node = world.get("hud")
	if hud != null and hud.has_method("blast_flash"):
		hud.call("blast_flash", 1.0)
	ch.hurt(minf(ABOARD_DMG, ch.max_hp * ABOARD_CAP), null, "blast")
	if not ch.alive:
		return
	var side := signf(ch.local.x) if absf(ch.local.x) > 0.05 else 1.0
	var mine: Ship = world.get("player_ship")
	if is_instance_valid(mine) and mine.global_position.distance_to(ship.global_position) < mine.half_len + ship.half_len:
		side = -signf(ship.to_local(mine.global_position).x)
	var z := clampf(ch.local.z, -ship.half_len * 0.7, ship.half_len * 0.7)
	var to := ship.global_transform * Vector3(side * (ship.half_beam + 7.0), 0.0, z)
	to.y = Waves.height(to.x, to.z) - 0.3
	ch.climb = {}
	if ch.level == "hold":
		ch.global_position = Vector3(ch.global_position.x, at.y, ch.global_position.z)      # văng ra theo lỗ nổ giữa boong
	ch.dive_to(to)
	Game.say(Loc.t("Tàu nổ hất bạn xuống biển. Bơi về tàu mình!"))


## Tâm vụ nổ (toạ độ toàn cục).
func _centre() -> Vector3:
	var p: Dictionary = ship.prof
	return ship.visual.to_global(Vector3(0, ShipBuilder.deck_y(p, 0.5) + 0.3, ShipLayout.z_of(p, 0.5)))


## Chỗ trên boong (toạ độ cục bộ) của đám cháy thứ k.
func _spot(k: int) -> Vector3:
	var p: Dictionary = ship.prof
	var z: float = ShipLayout.z_of(p, [0.55, 0.28, 0.72, 0.4, 0.63][k % 5])
	var x: float = ShipLayout.deck_half_width(p, z) * [0.0, -0.4, 0.4, 0.5, -0.5][k % 5]
	return Vector3(x, ShipLayout.floor_y(p, x, z), z)


func _process(delta: float) -> void:
	if ship == null or ship.sinking:
		set_process(false)
		return
	t += delta
	var k := clampf(t / SPREAD, 0.0, 1.0)
	# Thêm một đám cháy sau mỗi quãng.
	if _fires < 5 and k >= _fires * 0.18:
		var at := _spot(_fires)
		_fires += 1
		FX.fire_emitter(ship.visual, at)
		Sfx.play("cannon", ship.visual.to_global(at), -12.0)
	_puff -= delta
	if _puff <= 0.0:
		_puff = lerpf(0.55, 0.22, k)
		var g := ship.visual.to_global(_spot(randi() % maxi(_fires, 1)) + Vector3(0, 1.5, 0))
		FX.burst(world, g, Color(0.07, 0.06, 0.05, 0.75), 4 + int(8.0 * k), Vector3.UP, 26.0, 1.5, 3.5, 2.0 + 3.0 * k, 3.5 + 3.0 * k, 3.0, Vector3(0, 1.4, 0))
	if warn != "":
		_warning(delta)
	if warn == "" and FUSE - t <= LAST:
		_bell -= delta
		if _bell <= 0.0:
			if not has_meta("last"):
				set_meta("last", true)
				Game.say(Loc.t("Lửa tới cửa kho thuốc súng rồi! Về tàu mau!"))
				Sfx.shout("fire", 1.0)
			_bell = 1.2
			Sfx.play("combat_bell", _centre(), 2.0)
	if is_processing() and t >= FUSE:
		_time_up()


## Hết giờ. Đang ở trên tàu này mà tàu mình còn sát bên: cảnh phóng về rồi mới nổ.
func _time_up() -> void:
	set_process(false)
	var ch := world.get("character") as PlayerCharacter
	var mine: Ship = world.get("player_ship")
	var cs := world.get("cutscene") as Cutscene
	if ch != null and ch.active and ch.alive and ch.ship == ship and cs != null and beside(mine) and int(world.get("mode")) == 1:
		var side := 1.0 if (ship.global_position - mine.global_position).dot(mine.right()) > 0.0 else -1.0
		if cs.play_scene("escape", ship, side, func() -> void:
			world.call("land_on_own_deck", side)
			_blow()):
			return
	_blow()


## Tàu mình có đang nằm sát mạn con tàu này không (leo qua lại được).
func beside(mine: Ship) -> bool:
	if not is_instance_valid(mine) or mine.sinking or ship == null or ship.sinking:
		return false
	var rel := ship.global_position - mine.global_position
	var gap := absf(rel.dot(mine.right())) - mine.half_beam - ship.half_beam
	return gap < 4.0 and absf(rel.dot(mine.forward())) < (mine.half_len + ship.half_len) * 0.45 and absf(wrapf(ship.rotation.y - mine.rotation.y, -PI, PI)) < 0.35


func _blow() -> void:
	set_process(false)
	var p: Dictionary = ship.prof
	var at := _centre()
	var sc := clampf(ship.half_len / 13.0, 1.4, 2.4)
	FX.explosion(world, at, sc)
	for tz: float in [0.25, 0.75]:
		FX.explosion(world, ship.visual.to_global(Vector3(0, ShipBuilder.deck_y(p, tz), ShipLayout.z_of(p, tz))), sc * 0.65)
	FX.shock_ring(world, at, Blast.radius(ship, BLAST_POWER))
	FX.shake(1.1, 1.4, at, 300.0)
	Sfx.play("cannon_big", at, 8.0)
	Sfx.play("sink", at, 6.0)
	var mine: Ship = world.get("player_ship")
	if is_instance_valid(mine):
		ship.set_meta("mine_cap", minf(mine.max_hp * MINE_CAP, maxf(mine.hp - mine.max_hp * 0.05, 0.0)))
	Blast.splash(world, ship, at, BLAST_POWER)
	_throw_person(at)       # sau splash: splash bỏ qua người trên chính tàu này, văng ra rồi mới tính thì bị trừ hai lần
	ship.set_meta("no_splash", true)
	ship.sink_speed = 2.2
	ship.keeps_afloat = false
	ship.take_damage(ship.max_hp * 10.0, ship.global_position, null)
