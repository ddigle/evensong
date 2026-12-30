extends "res://tests/base_test.gd"
## The life about the altar in the river village (Village.Kind.RIVER, --map=new), before it is every new world's: its garden, what grows, lives and falls out
## there, the pilgrims' road, what the villagers ask for and tell. Each rule has its own test; this one asks that the map leaves it room.

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
const SEEDS: Array[int] = [1, 7, 13]  # 13: the shortest second road of forty


func run() -> Array[String]:
	for s: int in SEEDS:
		_check_world(s)
	return failures


func _check_world(s: int) -> void:
	var d: WorldData = NewWorldsTest.new_world(s, Village.Kind.RIVER)
	d.collection = Collection.new()
	d.progress = WorldProgress.new()
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	for counts: Dictionary[StringName, int] in [Config.GATHER_ON_GRASS, Config.GATHER_ON_ASH] as Array[Dictionary]:
		for id: StringName in counts:
			var cells: Array[Vector2i] = VillageFavour._cells(d, WorldData.Layer.VEGETATION, WorldItems.value_of(id))
			check(cells.size() >= counts[id] and cells.all(func(c: Vector2i) -> bool: return walk.has(c)), "seed %d: %s, all to be walked to" % [s, id])
	d.progress.altar_tier = Config.ALTAR_TIER_MAX  # every kind comes by itself
	var herd: Creatures = Creatures.new()
	herd.setup(d, s)
	for kind: StringName in Config.CREATURES:
		check_eq(herd.alive_count(kind), Creatures.cap_of(kind), "seed %d: %s, all there may be" % [s, kind])
	for tier: int in Config.ALTAR_TIER_MAX + 1:
		d.progress.altar_tier = tier
		NewWorldsTest.put(d, Village.raise_edits(d, tier))
		_check_tier(d, "seed %d, tier %d" % [s, tier])
	_check_growth(s)
	var below: WorldData = DungeonGen.generate(s, DungeonSet.under(d).sizes[Config.MAP_DUNGEON])
	check(VillageFavour.words(&"smith", d, below, 1, Vector2.ZERO, "miner", 0).contains("철"), "seed %d: iron for the smith to tell of" % s)
	check(VillageFavour.words(&"innkeeper", d, below, 1, d.altar_center_px(), "miner", 0) != NamesKo.FAVOUR_NO_SHRINE, "seed %d: a shrine for the innkeeper" % s)


func _check_tier(d: WorldData, what: String) -> void:
	var zone: SafeZone = SafeZone.for_world(d)
	var garden: Array[Vector2i] = VillageFavour._garden(d)
	check(garden.size() >= 10 and garden.all(func(c: Vector2i) -> bool: return Farming.withers_at(d, c, zone).is_empty()), "%s: the garden's crops live" % what)
	check(VillageBeasts.seats(d, zone).all(func(c: Vector2i) -> bool: return c.x >= 0), "%s: a place in the light for each captured creature" % what)
	for road: int in 2 if tier_opens(d) else 1:
		var lamps: Array[PilgrimRoad.Post] = []
		for p: PilgrimRoad.Post in PilgrimRoad.posts(d):
			if p.road == road:
				p.lamp = PilgrimRoad.spot(d, p)
				check(p.lamp.x >= 0, "%s: a lamp may stand by %s" % [what, p.at])
				lamps.append(p)
		check(lamps.size() >= PilgrimRoad.SHORTEST and not PilgrimRoad.way(d, lamps).is_empty(), "%s: road %d, %d lamps, leads to the altar" % [what, road, lamps.size()])
	for day: int in range(1, 13):
		check(FallingStar.spot(d, day).x >= 0, "%s: a star has where to fall, night %d" % [what, day])
		check(not RareTracks.prints(d, day).is_empty(), "%s: tracks lie there, day %d" % [what, day])


static func tier_opens(d: WorldData) -> bool:
	return WorldProgress.tier_of(d) >= Config.ENTRANCE2_TIER


## Thirty mornings, all picked each day: as much comes up as on any map, a ring in fog, a sprout after wind.
func _check_growth(s: int) -> void:
	var d: WorldData = NewWorldsTest.new_world(s, Village.Kind.RIVER)
	var fogs: int = 0
	var winds: int = 0
	for day: int in range(2, 32):
		for id: StringName in WorldItems.GATHERABLES:
			for c: Vector2i in VillageFavour._cells(d, WorldData.Layer.VEGETATION, WorldItems.value_of(id)):
				d.set_value(WorldData.Layer.VEGETATION, c, 0)
		var grown: Array[EditLog.WorldEdit] = WildGrowth.edits(d, day)
		if not check_eq(grown.size(), 19 - NoonFlock.kept(&"wild", day) - NoonFlock.kept(&"mushroom", day), "seed %d, day %d: a day's growth finds its places" % [s, day]):
			return
		NewWorldsTest.put(d, grown)
		if Weather.kind_of(s, day, 0) == Weather.Kind.FOG:
			fogs += 1
			check(not WildGrowth.ring(d, day).is_empty(), "seed %d, day %d: a ring in the fog" % [s, day])
		if WildGrowth.blew_on(s, day - 1):
			winds += 1
			check(not WildGrowth.sown(d, day).is_empty(), "seed %d, day %d: a sprout after the wind" % [s, day])
	check(fogs > 0 and winds > 0, "seed %d: fog and wind came: %d, %d" % [s, fogs, winds])
