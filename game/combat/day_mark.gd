class_name DayMark
extends RefCounted
## The elite of the day (docs/design/foes.md, 발굴 "오늘의 표적"; Config.DAY_MARK_*): on a day a villager asks for a crystal (Config.VILLAGER_REQUESTS), an
## elite of a known kind and trick stands on a known deep place of the first dungeon from the morning, and whoever asks says where and which
## (NamesKo.VILLAGER_MARKS). Any other crystal answers the request too, so nobody is stuck without it. One a day: it comes only once the elites have
## rested and starts their rest as it falls, so that it brings no more an hour than they do. Nothing of it is saved: a world opened again takes the
## one its file has for it (_read), and one that had fallen may come once more, after the rest the file does keep. Played alone for now
## (Main._mark_the_day): a session's arenas are given no spot.


class Spot:
	extends RefCounted
	var day: int = 0
	var cell: Vector2i = Vector2i.ZERO
	var kind: StringName = &""
	## HereticSim.trick.
	var trick: bool = false
	## Which of NamesKo.COMPASS it lies toward from the arrival.
	var way: int = 0


## Today's (null: none is asked for).
var spot: Spot = null
var foe: HereticSim = null
## The day `foe` stands here for, and the one the last fell on.
var _day: int = -1
var fell_on: int = -1
var _looked: bool = false


## Where the elite of day `day` stands in the first dungeon (`size`: DungeonGen.build's), its kind and its trick: the same on every machine (null: no place
## for it). The places come by turns, one for each request for a crystal (VillagerTalk.crystals_asked), so that the next one who asks sends him elsewhere
## while there are two; no priest: alone he hurts nobody and has nobody to show his tricks on.
static func of(world_seed: int, size: Vector2i, day: int) -> Spot:
	var places: Array[Vector2i] = QuietRooms.marks(world_seed, size, Config.MAP_DUNGEON)
	if places.is_empty() or day < 0:
		return null
	var kinds: Array[StringName] = []
	kinds.assign(Config.HERETIC_MIX["dungeon"].keys())
	kinds.erase(HereticSim.PRIEST)
	var out: Spot = Spot.new()
	out.day = day
	out.cell = places[posmod(hash([world_seed, "mark"]) + VillagerTalk.crystals_asked(world_seed, day), places.size())]
	out.kind = kinds[posmod(hash([world_seed, day, "kind"]), kinds.size())]
	out.trick = posmod(hash([world_seed, day, "trick"]), 2) == 1
	out.way = Procession.compass(Vector2(out.cell - QuietRooms.arrival(world_seed, size, Config.MAP_DUNGEON)))
	return out


func step(a: Arena, players: Array[Player]) -> void:
	if foe != null and not foe.alive():
		foe = null
		fell_on = _day
		a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	elif foe != null and not a.heretics.has(foe):
		foe = null  # taken off the map
	if foe != null and (spot == null or spot.day != _day):
		if not foe.has_target and not Ambush._seen(a, players, foe.pos):
			a.remove_heretics([foe.id] as Array[int])
		foe = null  # the day before's, somebody by: an elite like any other from now on
	if spot == null or foe != null or fell_on == spot.day:
		return
	if not _looked:
		_looked = true
		_read(a)
	if foe == null and a.elite_rest == 0 and (a.spawn_timer % Config.NET_TICK_RATE) == 0:
		_stand(a, players)


## The one a saved world was read with: its trick is not in the file and was rolled anew.
func _read(a: Arena) -> void:
	var home: Vector2 = Arena.spawn_feet(spot.cell)
	var near: float = Config.DAY_MARK_APART_TILES * Config.TILE
	for h: HereticSim in a.heretics:
		if h.alive() and h.elite and h.kind == spot.kind and h.pos.distance_to(home) <= near:
			near = h.pos.distance_to(home)
			foe = h
	if foe != null:
		foe.trick = spot.trick
		_day = spot.day


## It comes out of nowhere only while nobody sees it, on its tile or, that one built on, on one beside it.
func _stand(a: Arena, players: Array[Player]) -> void:
	for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
		var feet: Vector2 = Arena.spawn_feet(spot.cell + d)
		if not a.stands_ok(feet, players) or a.lamps_hold(feet) or Ambush._seen(a, players, feet):
			continue
		foe = a.spawn_heretic(feet, spot.kind, true)
		foe.trick = spot.trick
		_day = spot.day
		a.count("day_marks")
		return


## --test-room=mark: it stands there now; where to stand to come upon it (its own tile: no such place).
func stand_for_test(a: Arena, today: Spot) -> Vector2:
	spot = today
	_looked = true
	_stand(a, [] as Array[Player])
	var home: Vector2 = Arena.spawn_feet(spot.cell)
	for far: int in [9, 8, 7, 10, 6, 5]:
		for i: int in 16:
			var feet: Vector2 = home + Vector2(far * Config.TILE, 0.0).rotated(TAU * i / 16.0)
			if a.stands_ok(feet, [] as Array[Player]) and Combat.line_clear(a.data, Combat.body_point(home), Combat.body_point(feet)):
				return feet
	return home
