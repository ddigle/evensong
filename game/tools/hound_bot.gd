extends "res://tools/fight_bot.gd"
## One player alone against one pack of hounds (Config.HERETIC_KINDS hound, as many as its `pack` says), in the second dungeon or above ground at night out of the light,
## with nobody else about: they come together from one side, the first 100 to 130 px off, and have seen him.
##   godot --headless --path game --script res://tools/hound_bot.gd -- [--where=dungeon2|night] (and fight_bot.gd's flags)

var where: String = "dungeon2"


func own_flag(flag: String, value: String) -> bool:
	where = value
	return flag == "--where" and value in ["dungeon2", "night"]


func title() -> String:
	return "hounds@%s" % where


func map() -> int:
	return Config.MAP_DUNGEON2 if where == "dungeon2" else Config.MAP_SURFACE


## Him on some open ground and the pack in his sight, the same for every class, gear and hand of one seed.
func set_up(a: Arena, p: Player, world_seed: int) -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world_seed, where])
	var many: int = roundi(HereticSim.kind_num(HereticSim.HOUND, "pack"))
	for turn: int in 4000:
		var at: Vector2 = Arena.spawn_feet(Vector2i(rng.randi_range(6, a.data.size.x - 7), rng.randi_range(6, a.data.size.y - 7)))
		var first: Vector2 = at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(100.0, 130.0)
		if not _open(a, at, at) or not _open(a, first, at) or where == "night" and a.in_light(at.move_toward(a.safe.center, 160.0)):
			continue
		var pack: PackedVector2Array = [first]
		for i: int in 40:
			var to: Vector2 = first + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 48.0)
			if pack.size() < many and _open(a, to, at) and to.distance_to(at) >= 80.0 and Array(pack).all(func(o: Vector2) -> bool: return o.distance_to(to) >= 14.0):
				pack.append(to)
		if pack.size() < many:
			continue
		p.teleport(at)
		for to: Vector2 in pack:
			var h: HereticSim = a.spawn_heretic(to, HereticSim.HOUND)
			h.alert_by = p.get_instance_id()
			h.alert_ticks = Config.HERETIC_ALERT_TICKS
		return ""
	return "no ground for them"


static func _open(a: Arena, feet: Vector2, seen_from: Vector2) -> bool:
	return Movement.can_stand(a.data, feet) and not (a.boss != null and a.boss.room.holds(feet)) \
		and Combat.line_clear(a.data, Combat.body_point(seen_from), Combat.body_point(feet))
