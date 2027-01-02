extends "res://tests/base_test.gd"
## Which rooms of a dungeon are whose (QuietRooms), over SEEDS worlds of the two sizes: the few that had no room left for a tomb or a chapel have one, all others
## are as they were to the tile (they are in people's files), and the chapel near the arrival is prayed in with somebody on the stairs.

const K := preload("res://tests/test_kinds.gd")

## How many of the wide ones, and of the old ones (as many again would take a minute; all 300 of those were compared once, 12-31).
const SEEDS: Array[int] = [300, 40]
## By size (the wide ones first): the worlds whose ambushes had every deep room of the second dungeon; of those the ones that keep a single ambush.
const TOMBS: Array[Array] = [[26, 50, 86, 87, 101, 117, 118, 124, 142, 149, 168, 177, 216, 217, 231, 233, 251, 256, 278, 284], [18, 31, 35]]
const LONE: Array[int] = [26, 118, 142, 149, 251, 256]
## The wide worlds where the tomb had the only room the two ambushes left, and nothing was ever laid for the day (DayFind): a single ambush too.
const FINDS: Array[int] = [61, 97, 121, 197, 291]
## The wide worlds whose first dungeon had one room left, the ambush's, and those that have no chapel yet.
const CHAPELS: Array[Array] = [[1, 10, 23, 32, 36, 89, 95, 97, 105, 127, 159, 164, 198, 212, 237, 246, 275], []]
const NO_CHAPEL: Array[Array] = [[128, 171, 271, 279, 280], []]
## What the others' rooms come to (_line): from before those had any (main 082ce09eb). A change here moves things in the files people have.
const OTHERS: Array[Array] = [["15a74f0f0cfd09b34458835e99578a28", "9608fa67056860aca0c4374681bf3ae3"],
	["7d7f640574f79b01525cf609f7e7172c", "c6a70720a0ee5caa700092800eb14bdb"]]

var _nodes: Array[Node] = []


func run() -> Array[String]:
	for i: int in 2:
		var by: DungeonSet = [DungeonSet.WIDE, DungeonSet.OLD][i]
		_check_first(by, i)
		_check_second(by, i)
	_check_prayer()
	_check_lantern_left()
	for n: Node in _nodes:
		n.free()
	return failures


static func _line(p: QuietRooms.Picks, marks: Array[Vector2i]) -> String:
	var finds: Array = p.finds.map(func(n: DayFind.Nook) -> Array: return [n.room, n.tiles])
	return str([p.altar, p.ambushes, p.chapel, p.door, p.tombs, p.roams, finds, marks, p.arrival, p.buried, p.buried_ore, p.buried_near])


func _check_first(by: DungeonSet, i: int) -> void:
	var size: Vector2i = by.sizes[Config.MAP_DUNGEON]
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var none: Array[int] = []
	for s: int in range(1, SEEDS[i] + 1):
		var p: QuietRooms.Picks = QuietRooms.of(s, size, Config.MAP_DUNGEON)
		if not p.chapel.has_area():
			none.append(s)
		if not CHAPELS[i].has(s):
			ctx.update(_line(p, p.marks).to_utf8_buffer())
			continue
		var d: WorldData = DungeonGen.as_made(s, size, Config.MAP_DUNGEON)[0]
		var way: int = Arena.arrival_distances(d).get(p.chapel.get_center(), -1)
		var hare: Rect2i = LostHare.room(s, size)
		check(way >= QuietRooms.CHAPEL_NEAR and way < by.spawn_from and p.ambushes.size() == 1 and not p.ambushes.has(p.chapel) and p.chapel != p.altar,
			"%s seed %d: a chapel %d steps in, nobody else's room" % [size, s, way])
		check(hare.has_area() and hare != p.chapel and not Hauler.ways(s, size).is_empty(), "%s seed %d: the hare has its room and the laden one a way" % [size, s])
	check_eq(none, Array(NO_CHAPEL[i], TYPE_INT, &"", null), "%s: the worlds without a chapel" % size)
	check_eq(ctx.finish().hex_encode(), OTHERS[i][0], "%s: every other world's rooms as they were" % size)


func _check_second(by: DungeonSet, i: int) -> void:
	var size: Vector2i = by.sizes[Config.MAP_DUNGEON2]
	var none_yet: Array[Vector2i] = []  # as when that was counted: the elite of the day had no places down here (DayMark.MAPS)
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for s: int in range(1, SEEDS[i] + 1):
		var p: QuietRooms.Picks = QuietRooms.of(s, size, Config.MAP_DUNGEON2)
		var lone: bool = i == 0 and (LONE.has(s) or FINDS.has(s))
		if not TOMBS[i].has(s) and not lone:
			ctx.update(_line(p, none_yet).to_utf8_buffer())
			check(not p.tombs.is_empty() and p.ambushes.size() == 2, "%s seed %d: a room for the tomb" % [size, s])
			continue
		var d: WorldData = DungeonGen.build(s, size, Config.MAP_DUNGEON2)[0]
		var tomb: Rect2i = Tomb.spot(d, p.tombs, [])
		var way: int = Arena.arrival_distances(d).get(tomb.get_center(), -1)
		check(way >= by.elite_from, "%s seed %d: a tomb deep in" % [size, s])
		check(p.ambushes.size() == (1 if lone else 2) and not p.ambushes.any(func(o: Rect2i) -> bool: return o.intersects(tomb)),
			"%s seed %d: %d ambushes, in other rooms" % [size, s, p.ambushes.size()])
		for e: EditLog.WorldEdit in Tomb.edits(tomb, WorldData.PLACEABLE_TOMB_SEALED):
			EditLog.apply_to_data(d, e)
		var laid: int = 0
		for day: int in DayFind.KINDS:
			var spot: DayFind.Spot = DayFind.of_day(d, day)
			laid += int(spot != null and not p.ambushes.has(spot.room) and not spot.room.encloses(tomb))
		check(laid >= DayFind.KINDS - 1, "%s seed %d: the day's things have a room besides (%d of the %d; one world has no wall for the ore)" % [size, s, laid, DayFind.KINDS])
	check_eq(ctx.finish().hex_encode(), OTHERS[i][1], "%s: every other world's rooms as they were" % size)


## In each of the chapels near the arrival: they gather once nobody looks that way (from some stairs one sees in from afar), and who stands on the stairs then
## neither has their prayer begin nor wakes them.
func _check_prayer() -> void:
	for s: int in CHAPELS[0]:
		var d: WorldData = DungeonGen.build(s, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]
		var a: Arena = K.game_arena(d, K.pinned("day"))
		a.chapel = Chapel.new()
		a.chapel.floor = QuietRooms.chapel(s, d.size, d.map_id)
		a.chapel.door = QuietRooms.chapel_door(s, d.size, d.map_id)
		var p: Player = Player.new()
		p.setup(d, "paladin", DungeonGen.arrival_point(d))
		_nodes.append(p)
		var ps: Array[Player] = [p]
		p.sim_position = Arena.spawn_feet(QuietRooms.altar(s, d.size, d.map_id).get_center())
		K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
		p.sim_position = DungeonGen.arrival_point(d)
		K.ticks(a, ps, 2 * Config.NET_TICK_RATE)
		check(a.chapel.gathered() and a.chapel.prayed == 0 and a.chapel._praying(), "seed %d: they pray and mind nobody on the stairs" % s)
		if a.chapel.gathered():
			check(not a.chapel.priest.elite and a.chapel.priest.bearer, "seed %d: so near the stairs the priest is no elite: he has a crystal" % s)


## A file from before the tomb had a room, with a lantern that is out where the day's was laid then: the new day takes it away, and leaves one that burns.
func _check_lantern_left() -> void:
	var d: WorldData = DungeonGen.build(TOMBS[1][0], DungeonSet.OLD.sizes[Config.MAP_DUNGEON2], Config.MAP_DUNGEON2)[0]
	d.progress = WorldProgress.new()
	d.progress.day = 2
	while DayFind.kind_of(d.world_seed, d.progress.day) != DayFind.Kind.LAMP:
		d.progress.day += 1
	var spot: DayFind.Spot = DayFind.of_day(d, d.progress.day)
	var others: Array[Vector2i] = []
	for r: Rect2i in QuietRooms.ambushes(d.world_seed, d.size, d.map_id):
		for y: int in range(r.position.y, r.end.y):
			for x: int in range(r.position.x, r.end.x):
				if DayFind.lamp_fits(d, Vector2i(x, y)) and others.size() < 2:
					others.append(Vector2i(x, y))
	if not check(spot != null and others.size() == 2, "setup: a room that was another's, two places in it"):
		return
	EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, others[0], WorldData.PLACEABLE_LANTERN_OUT))
	EditLog.apply_to_data(d, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, others[1], WorldData.PLACEABLE_LANTERN))
	for e: EditLog.WorldEdit in DayFind._taken_away(d, spot):
		EditLog.apply_to_data(d, e)
	check(d.get_value(WorldData.Layer.PLACEABLE, others[0]) == WorldData.PLACEABLE_NONE, "the one that is out is gone from there")
	check(d.get_value(WorldData.Layer.PLACEABLE, others[1]) == WorldData.PLACEABLE_LANTERN, "one that burns there is somebody's")
