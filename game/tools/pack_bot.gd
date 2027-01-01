extends "res://tools/fight_bot.gd"
## One player alone against a pack of heretics that does not let him go: above ground at night, in a room of the first dungeon or of the second (room2), or shut in with them
## in one of --where=<tiles wide>x<tiles high> walled there.
##   godot --headless --path game --script res://tools/pack_bot.gd -- [--where=night|room|room2|7x7] [--foes=5] [--kind=crossbow] [--with=root] [--elite] [--third=0] [--heal] (and fight_bot.gd's flags)
## --kind: all of them of that kind (else as the place has them). --with: one of them is of that kind, whatever the rest are. --elite: that one (without --with the first) is an elite. --third: ThirdHit on or off. --heal: he is whole again after every hit, so that a fight always ends and its time can be held against another's.

const FOES: int = 5

var where: String = "night"
var foes: int = FOES
var kind: StringName = &""
var with_: StringName = &""
var elite: bool = false
var third: bool = true
var heals: bool = false
var _shut: Rect2i = Rect2i()  # the walled room's floor in tiles


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--where":
			where = value
			return value in ["night", "room", "room2"] or _room_size().x > 0 and _room_size().y > 0
		"--foes":
			foes = value.to_int()
			return foes > 0
		"--kind":
			kind = StringName(value)
			return kind in HereticSim.KINDS
		"--with":
			with_ = StringName(value)
			return with_ in HereticSim.KINDS
		"--elite":
			elite = true
			return true
		"--third":
			third = value != "0"
			return true
		"--heal":
			heals = true
			max_seconds = 180
			return true
	return false


func _room_size() -> Vector2i:
	var wide: String = where.get_slice("x", 0)
	var high: String = where.get_slice("x", 1)
	return Vector2i(wide.to_int(), high.to_int()) if where.contains("x") and wide.is_valid_int() and high.is_valid_int() else Vector2i.ZERO


func title() -> String:
	return "pack%d%s%s%s@%s%s%s" % [foes, kind, "" if with_.is_empty() else "+%s" % with_, "*" if elite else "", where, "" if third else " third=0", " healed" if heals else ""]


func map() -> int:
	return Config.MAP_SURFACE if where == "night" else Config.MAP_DUNGEON2 if where == "room2" else Config.MAP_DUNGEON


func set_up(a: Arena, p: Player, world_seed: int) -> String:
	a.third.on = third
	a.mixed_on = false  # the second dungeon's own, whatever day the world begins on
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world_seed, where])  # the same ground and pack for every class and hand, with and without
	_shut = _wall_in(a) if where.contains("x") else Rect2i()
	if where.contains("x") and not _shut.has_area():
		return "no room for %s" % where
	if heals:
		p.hurt.connect(func(_amount: int, _down: bool) -> void: p.vitals.hp = Config.PLAYER_HP_MAX)
	return "" if _place(a, p, rng) else "no ground"


func each_tick(a: Arena, bot: PlayerBot) -> void:
	for h: HereticSim in a.heretics:
		h.home = h.pos  # they do not give him up
		h.alert_by = bot.player().get_instance_id()
		h.alert_ticks = Config.HERETIC_ALERT_TICKS


## Walls in a floor of `where`'s size, clear of the leader's room.
func _wall_in(a: Arena) -> Rect2i:
	var size: Vector2i = _room_size()
	for y: int in range(4, a.data.size.y - size.y - 4):
		for x: int in range(4, a.data.size.x - size.x - 4):
			var floor_: Rect2i = Rect2i(x, y, size.x, size.y)
			var all: Rect2i = floor_.grow(3)
			var free: bool = true
			for i: int in all.get_area():
				var c: Vector2i = all.position + Vector2i(i % all.size.x, i / all.size.x)
				free = free and not (a.boss != null and a.boss.room.holds(Arena.spawn_feet(c)))
			if not free:
				continue
			for i: int in all.get_area():
				var c: Vector2i = all.position + Vector2i(i % all.size.x, i / all.size.x)
				var open: bool = floor_.grow_side(SIDE_TOP, 1).has_point(c)  # the row under the wall is its face
				a.data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)
				a.data.set_value(WorldData.Layer.WALL, c, 0 if open else Walls.pack(Walls.KIND_ROCK, 0))
			return floor_
	return Rect2i()


## Open ground for him, and the pack in sight of it.
func _place(a: Arena, p: Player, rng: RandomNumberGenerator) -> bool:
	for turn: int in 4000:
		var cell: Vector2i = Vector2i(rng.randi_range(6, a.data.size.x - 7), rng.randi_range(6, a.data.size.y - 7))
		if _shut.has_area():
			cell = _shut.position + Vector2i(rng.randi_range(0, _shut.size.x - 1), rng.randi_range(0, _shut.size.y - 1))
		var at: Vector2 = Arena.spawn_feet(cell)
		if not Movement.can_stand(a.data, at) or a.boss != null and a.boss.room.holds(at) or at.distance_to(p.sim_position) < 200.0 and where == "night":
			continue
		var spots: PackedVector2Array = []
		for i: int in 60:
			var to: Vector2 = at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(32.0 if _shut.has_area() else 64.0, 112.0)
			if spots.size() < foes and Movement.can_stand(a.data, to) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(to)):
				spots.append(to)
		if spots.size() < foes:
			continue
		p.teleport(at)
		for i: int in foes:
			var rolled: StringName = a.roll_kind(rng.randi_range(1, 10000))
			var h: HereticSim = a.spawn_heretic(spots[i], with_ if i == 0 and with_ != &"" else kind if kind != &"" else rolled, elite and i == 0)
			h.alert_by = p.get_instance_id()
		return true
	return false
