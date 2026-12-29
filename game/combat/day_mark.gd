class_name DayMark
extends RefCounted
## The elite of the day (docs/design/foes.md, 발굴 "오늘의 표적"; Config.DAY_MARK_*): on a day a villager asks for a crystal (Config.VILLAGER_REQUESTS), an
## elite of a known kind and trick stands on a known deep place of the first dungeon from the morning, and whoever asks says where and which
## (NamesKo.VILLAGER_MARKS). Any other crystal answers the request too, so nobody is stuck without it. One a day: it comes only once the elites have
## rested and starts their rest as it falls, but while it stands others come as ever: on such a day there is one more than their rest lets by. It is
## called away by nobody (Runner). The file keeps that it stood (WorldProgress.MARK_ELITE), not which it is: a world opened again looks for it (_find),
## and has none on that day if it is no more. Alone Main gives the arena its spot (_mark_the_day), in a session the host (SessionHost._mark_the_day);
## every machine works out for itself what its villagers say (asked), and is told once it has fallen (NetProtocol.Note.DAY_MARK_FELL).


class Spot:
	extends RefCounted
	var day: int = 0
	var cell: Vector2i = Vector2i.ZERO
	var kind: StringName = &""
	## HereticSim.trick.
	var trick: bool = false
	## Which of NamesKo.COMPASS it lies toward from the arrival.
	var way: int = 0


## Today's (null: none is asked for), and the day it is of.
var spot: Spot = null
var progress: WorldProgress = null
var foe: HereticSim = null
## The day `foe` stands here for, or the last one stood.
var foe_day: int = -1
## Where the last one fell, until somebody asked (take_fallen).
var _fell_at: Vector2i = Walls.NO_CELL
var _looked: bool = false


## The one of `p`'s day in the world of surface `surface`: null if nobody asks for a crystal any more, or there is no place for it.
static func asked(surface: WorldData, p: WorldProgress) -> Spot:
	if not VillagerTalk.wants_crystal(surface, p):
		return null
	return of(surface.world_seed, DungeonSet.under(surface).sizes[Config.MAP_DUNGEON], p.day)


## A day as the note on it carries it (one byte).
static func day_byte(day: int) -> int:
	return day & 0xFF


## Where the elite of the day fell, once (Walls.NO_CELL: it has not).
func take_fallen() -> Vector2i:
	var at: Vector2i = _fell_at
	_fell_at = Walls.NO_CELL
	return at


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


## `today` for arena `a` on `p`'s day (null: none), now and then; the first time the one that stood there when the world was saved is looked for.
func give(a: Arena, today: Spot, p: WorldProgress) -> void:
	spot = today
	progress = p
	if spot == null or _looked:
		return
	_looked = true
	if p.marked(WorldProgress.MARK_ELITE):
		_find(a)


## Whether today's stands, or is still to come; and whether it stood and is no more.
func to_be_found() -> bool:
	return spot != null and (foe != null or not progress.marked(WorldProgress.MARK_ELITE))


func gone() -> bool:
	return spot != null and not to_be_found()


func step(a: Arena, players: Array[Player]) -> void:
	if foe != null and not foe.alive():
		_fell_at = Aim.feet_cell(foe.pos)
		foe = null
		a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	elif foe != null and not a.heretics.has(foe):
		foe = null  # taken off the map
	if foe != null and (spot == null or spot.day != foe_day):
		if not foe.has_target and not Ambush._seen(a, players, foe.pos):
			a.remove_heretics([foe.id] as Array[int])
		foe.called = false
		foe = null  # the day before's, somebody by: an elite like any other from now on
	if a.spawn_timer % Config.NET_TICK_RATE == 0:
		_stand_if_due(a, players)


func _stand_if_due(a: Arena, players: Array[Player]) -> void:
	if spot != null and foe == null and spot.day == progress.day and not progress.marked(WorldProgress.MARK_ELITE) and a.elite_rest == 0:
		_stand(a, players)


## The elite of its kind whose home is nearest its place, wherever it was drawn to: its trick is not in the file and was rolled anew.
func _find(a: Arena) -> void:
	var place: Vector2 = Arena.spawn_feet(spot.cell)
	var near: float = Config.DAY_MARK_APART_TILES * Config.TILE
	for h: HereticSim in a.heretics:
		if h.alive() and h.elite and h.kind == spot.kind and h.home.distance_to(place) <= near:
			near = h.home.distance_to(place)
			foe = h
	if foe != null:
		_take()


func _take() -> void:
	foe.trick = spot.trick
	foe.called = true  # nobody who runs for help calls it away from where the villagers say it stands (Runner)
	foe_day = spot.day


## It comes out of nowhere only while nobody sees it, on its tile or, that one built on, on one beside it.
func _stand(a: Arena, players: Array[Player]) -> void:
	for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
		var feet: Vector2 = Arena.spawn_feet(spot.cell + d)
		if not a.stands_ok(feet, players) or a.lamps_hold(feet) or Ambush._seen(a, players, feet):
			continue
		foe = a.spawn_heretic(feet, spot.kind, true)
		_take()
		progress.mark(WorldProgress.MARK_ELITE)
		a.count("day_marks")
		return


## --test-room=mark: it stands there now; where to stand to come upon it (its own tile: no such place).
func stand_for_test(a: Arena, today: Spot, p: WorldProgress) -> Vector2:
	spot = today
	progress = p
	_looked = true
	_stand(a, [] as Array[Player])
	var home: Vector2 = Arena.spawn_feet(spot.cell)
	for far: int in [9, 8, 7, 10, 6, 5]:
		for i: int in 16:
			var feet: Vector2 = home + Vector2(far * Config.TILE, 0.0).rotated(TAU * i / 16.0)
			if a.stands_ok(feet, [] as Array[Player]) and Combat.line_clear(a.data, Combat.body_point(home), Combat.body_point(feet)):
				return feet
	return home
