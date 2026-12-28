class_name GroundSound
extends RefCounted
## Bước chân kêu theo mặt đất dưới chân. Trả tên tiếng cho Sfx.play: step_wood / stone / dirt / sand / grass / snow / water.

const SAND_H := 2.4              # dưới độ cao này trên đảo là bãi cát
const PLAZA_R := 32.0            # lòng quảng trường lát đá
const TOWN_R := 95.0             # phố đất nện
const Snow := preload("res://scripts/snowfall.gd")


static func step(world: Node, ch: Node3D) -> String:
	if ch.get("ship") != null:
		return "step_wood"
	var halls: Halls = world.get("halls")
	if halls != null:
		if not halls.inside.is_empty():
			return "step_stone"          # nhà thờ, toà thị chính: nền đá
		if halls.sheltered():
			return "step_wood"
	return at(world, ch.global_position)


## Mặt đất tại p (p.y = gót chân).
static func at(world: Node, p: Vector3) -> String:
	var h: float = world.call("terrain_height", p)
	if h < 1.6 and p.y < Waves.height(p.x, p.z) + 0.02:
		return "step_water"
	if p.y > h + 0.45:
		return "step_wood"               # cầu tàu, sàn chòi, ván
	var road := (world.get("mainland") as Mainland).road_at(p.x, p.z) if world.get("mainland") != null else Vector2(INF, 0.0)
	var isl: Island = world.call("_island_at", p)
	var town := INF
	if isl != null and isl.has_port:
		town = Vector2(p.x - isl.position.x - isl.town_center.x, p.z - isl.position.z - isl.town_center.y).length()
	if town < PLAZA_R:
		return "step_stone"
	if Snow.cold(p) or isl != null and isl.biome in ["snow", "ice"]:
		return "step_snow"
	if road.x < 3.0 or town < TOWN_R:
		return "step_dirt"
	if isl != null and isl.biome in ["volcano", "fort"] and h >= SAND_H:
		return "step_stone"
	return "step_sand" if h < SAND_H else "step_grass"
