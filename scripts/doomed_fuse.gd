class_name DoomedFuse
extends Node
## Tàu vừa bị chiếm: lửa lan và khói dày dần, tàu mình ra xa khỏi tầm nổ thì nó nổ tung (không đếm giờ).
## Gắn làm con của con tàu đó.

const SPREAD := 25.0           # giây để lửa lan hết con tàu (chỉ để nhìn)
const BLAST_POWER := 1.6
const PERSON_MARGIN := 8.0     # người phải ra xa tâm nổ hơn bán kính chừng này (khớp Blast.splash)

var world: Node
var ship: Ship
var t := 0.0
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
	s.keeps_afloat = true   # chỉ nổ khi tàu mình đã ra xa (_blow), không vì cháy hay va quệt
	s.add_child(d)
	Game.say(Loc.t("Tàu địch đang cháy xuống kho thuốc súng! Cho tàu ra xa một quãng là nó nổ."))
	Sfx.shout("fire")
	return d


## Tâm vụ nổ (toạ độ toàn cục).
func _centre() -> Vector3:
	var p: Dictionary = ship.prof
	return ship.visual.to_global(Vector3(0, ShipBuilder.deck_y(p, 0.5) + 0.3, ShipLayout.z_of(p, 0.5)))


## Tàu mình (tính tới mép thân, như Blast.splash) và người đều đã ngoài tầm nổ.
func _clear_of_blast() -> bool:
	var at := _centre()
	var r := Blast.radius(ship, BLAST_POWER)
	var mine: Ship = world.get("player_ship")
	if is_instance_valid(mine) and not mine.sinking:
		var local := mine.to_local(at)
		if Vector2(maxf(absf(local.x) - mine.half_beam, 0.0), maxf(absf(local.z) - mine.half_len, 0.0)).length() < r:
			return false
	var ch: Node3D = world.get("character")
	if is_instance_valid(ch) and bool(ch.get("active")) and ch.global_position.distance_to(at) < r + PERSON_MARGIN:
		return false
	return true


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
	if _clear_of_blast():
		_blow()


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
	Sfx.play("cannon", at, 14.0)
	Sfx.play("sink", at, 6.0)
	Blast.splash(world, ship, at, BLAST_POWER)
	ship.set_meta("no_splash", true)
	ship.sink_speed = 2.2
	ship.keeps_afloat = false
	ship.take_damage(ship.max_hp * 10.0, ship.global_position, null)
