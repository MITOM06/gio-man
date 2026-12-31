class_name Blast
extends RefCounted
## Sóng nổ của một con tàu nổ tung: tàu gần đó hư, người trên boong bị thương / ngã, giảm dần theo khoảng cách.

const SHIP_CAP := 0.6        # một vụ nổ không lấy quá chừng này máu tối đa của tàu bị tạt
const PEOPLE_DMG := 28.0
const PLAYER_DMG := 45.0


## Bán kính tính từ tâm tàu nổ tới mép thân tàu bị tạt. power: 1 = tàu chìm thường, > 1 = nổ tung (tàu bị chiếm).
static func radius(src: Ship, power: float) -> float:
	return (20.0 + src.half_len * 1.1) * (1.5 if power > 1.0 else 1.0)


static func splash(world: Node, src: Ship, at: Vector3, power: float) -> void:
	var r := radius(src, power)
	var base := (18.0 + src.max_hp * 0.11) * power
	var player: Ship = world.get("player_ship")
	for n: Node in world.get_tree().get_nodes_in_group("ships"):
		var o := n as Ship
		if o == null or o == src or o.sinking:
			continue
		var local := o.to_local(at)
		var edge := Vector2(maxf(absf(local.x) - o.half_beam, 0.0), maxf(absf(local.z) - o.half_len, 0.0)).length()
		if edge >= r:
			continue
		var k := 1.0 - edge / r
		var hp0 := o.hp
		var side := at - o.global_position
		side.y = 0.0
		# weather_damage: không tính ai bắn (khỏi bị truy nã oan vì tàu khác nổ).
		var dmg_s := minf(base * k, o.max_hp * SHIP_CAP)
		if o == player and src.has_meta("spare_player"):
			dmg_s = minf(dmg_s, maxf(o.hp - o.max_hp * 0.05, 0.0))
		if o == player and src.has_meta("mine_cap"):
			dmg_s = minf(dmg_s, float(src.get_meta("mine_cap")))      # nổ hẹn giờ: đau nhưng không chìm (DoomedFuse)
		o.weather_damage(dmg_s, o.global_position + side.limit_length(o.half_beam) + Vector3.UP * 2.0)
		o.kick(signf(local.x) * -0.09 * k * power, 0.03 * k)
		if o == player and hp0 - o.hp > 1.0:
			Game.say(Loc.t("Sóng nổ tạt trúng tàu mình! Thân tàu mất %d máu.") % int(hp0 - o.hp))
	# Người trên các tàu khác.
	for c_v: Variant in (world.get("combatants") as Array).duplicate():
		if not is_instance_valid(c_v) or not (c_v is Fighter) or not c_v.alive:
			continue
		var f: Fighter = c_v
		if f.ship == src:
			continue
		var k2 := 1.0 - f.global_position.distance_to(at) / (r + 8.0)
		if k2 > 0.2:
			if f.hp <= PEOPLE_DMG * power * k2:
				f.loot = 0      # chết vì tàu nổ thì không ai lục được
			f.hurt(PEOPLE_DMG * power * k2, null, "blast")   # "blast": ngã lăn rồi mới bò dậy
	var ch: Node3D = world.get("character")
	if is_instance_valid(ch) and bool(ch.get("active")) and bool(ch.get("alive")) and ch.get("ship") != src:
		var k3 := 1.0 - ch.global_position.distance_to(at) / (r + 8.0)
		if k3 > 0.05:
			var dmg := PLAYER_DMG * power * k3 * (0.35 if bool(ch.get("underwater")) else 1.0)
			if src.has_meta("mine_cap") and ch.get("ship") == player:
				dmg = minf(dmg, 18.0)      # đã về được tàu mình: be tàu che bớt
			ch.call("blast_hit", at, dmg, minf(1.0, k3 * power))
			var hud: Node = world.get("hud")
			if hud != null and hud.has_method("blast_flash"):
				hud.call("blast_flash", k3)
