class_name CrewSong
extends Node
## AN5: thuỷ thủ hát trên tàu mình lúc biển yên: một người hát đoạn đầu, cả nhóm hùa vào điệp khúc (audio/crew_song.ogg).
## Tiếng phát ở giữa boong nên đi xa thì nhỏ dần. Có báo động, bão, tàu chìm thì im ngay.

const FIRST := 90.0
const EVERY := Vector2(420.0, 720.0)
const MIN_CREW := 5
const MIN_MORALE := 50.0
const HOURS := Vector2(6.0, 21.5)

var world: Node
var wait := FIRST
var _p: AudioStreamPlayer3D
var _tick := 0.0


func setup(w: Node) -> void:
	world = w
	_p = AudioStreamPlayer3D.new()
	_p.bus = "SFX"
	_p.stream = load("res://audio/crew_song.ogg")
	_p.unit_size = 16.0
	_p.max_distance = 220.0
	_p.volume_db = -5.0
	_p.finished.connect(_done)
	add_child(_p)


func singing() -> bool:
	return _p.playing


## Biển yên, đủ người, tinh thần tốt, mình đang ở trên tàu.
func calm() -> bool:
	var s: Ship = world.get("player_ship")
	if not is_instance_valid(s) or s.sinking or s.boarded or s.alarm or bool(world.get("in_combat")) or bool(world.get("_dead")):
		return false
	var aboard: bool = int(world.get("mode")) == int(world.Mode.SAIL) or (world.get("character") as Node).get("ship") == s
	var hour := float(Game.day_time)
	return aboard and not s.anchored and Waves.storm < 0.35 and Game.crew.size() >= MIN_CREW and Game.morale >= MIN_MORALE \
		and hour >= HOURS.x and hour <= HOURS.y


func _physics_process(delta: float) -> void:
	if _p.playing:
		var s: Ship = world.get("player_ship")
		if is_instance_valid(s):
			_p.global_position = s.to_global(Vector3(0.0, ShipLayout.floor_y(s.prof, 0.0, 0.0) + 1.6, 0.0))
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var ok := calm()
	if _p.playing:
		if not ok:
			_p.stop()
			_done()
		return
	if ok:
		wait -= 0.5
		if wait <= 0.0:
			_p.play()
			Sfx.under_song(true)


func _done() -> void:
	wait = randf_range(EVERY.x, EVERY.y)
	Sfx.under_song(false)
