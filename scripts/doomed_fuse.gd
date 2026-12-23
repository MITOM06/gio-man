class_name DoomedFuse
extends Node
## Tàu vừa bị chiếm: lửa lan và khói dày dần khoảng 20-30 giây rồi mới nổ tung. Gắn làm con của con tàu đó.

const FUSE_MIN := 22.0
const FUSE_MAX := 28.0
const BLAST_POWER := 1.6

var world: Node
var ship: Ship
var fuse := 25.0
var t := 0.0
var _puff := 0.0
var _fires := 0
var _warned := false


static func arm(w: Node, s: Ship) -> DoomedFuse:
	var d := DoomedFuse.new()
	d.world = w
	d.ship = s
	d.fuse = randf_range(FUSE_MIN, FUSE_MAX)
	s.set_meta("doomed", d)
	# Bỏ trống: không lái, không bắn, không dựng người, không áp mạn lại được.
	s.boarded = true
	s.speed = 0.0
	s.sail_level = 0
	s.crew_count = 0
	s.add_child(d)
	Game.say(Loc.t("Tàu địch đang cháy xuống kho thuốc súng! Cho tàu ra xa ngay, còn khoảng %d giây.") % int(d.fuse))
	Sfx.shout("fire")
	return d


func time_left() -> float:
	return fuse - t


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
	var k := clampf(t / fuse, 0.0, 1.0)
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
	if not _warned and fuse - t <= 8.0:
		_warned = true
		Game.say(Loc.t("Sắp nổ!"))
		Sfx.shout("brace")
	if t >= fuse:
		_blow()


func _blow() -> void:
	set_process(false)
	var p: Dictionary = ship.prof
	var at := ship.visual.to_global(Vector3(0, ShipBuilder.deck_y(p, 0.5) + 0.3, ShipLayout.z_of(p, 0.5)))
	var sc := clampf(ship.half_len / 13.0, 1.4, 2.4)
	FX.explosion(world, at, sc)
	for tz: float in [0.25, 0.75]:
		FX.explosion(world, ship.visual.to_global(Vector3(0, ShipBuilder.deck_y(p, tz), ShipLayout.z_of(p, tz))), sc * 0.65)
	FX.shock_ring(world, at, Blast.radius(ship, BLAST_POWER))
	FX.shake(1.1, 1.4, at, 300.0)
	Sfx.play("cannon", at, 14.0)
	Sfx.play("sink", at, 6.0)
	Blast.splash(world, ship, at, BLAST_POWER)
	# Còn đứng trên chính con tàu nổ thì lãnh đủ (Blast.splash bỏ qua người ở tàu nguồn).
	var ch: Node = world.get("character")
	if is_instance_valid(ch) and bool(ch.get("active")) and bool(ch.get("alive")) and ch.get("ship") == ship:
		ch.call("blast_hit", at, Blast.PLAYER_DMG * BLAST_POWER, 1.0)
	ship.set_meta("no_splash", true)
	ship.sink_speed = 2.2
	ship.take_damage(ship.max_hp * 10.0, ship.global_position, null)
