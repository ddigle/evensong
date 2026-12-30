class_name Procession
extends RefCounted
## The heretics' procession (docs/design/foes.md, 발굴 3; Config.PROCESSION_*): every few nights a priest and his guards walk from a small shrine that
## still stands to the edge of the altar's light, or of the village where that is wider, torches in hand, the priest last. He minds
## nobody, the guards fight for him. There he prays; done, the land round him goes to ash (never what
## CorruptionSpread keeps clean, never more than Config.PROCESSION_ASH_MOST tiles at a time, and purification takes it back). The priest dead, or
## the night over: nothing happens. No shrine left standing: they never come. Called at dusk (Main; a session's host), stepped by the surface's arena while someone is
## there. The world file has the night's (record, WorldSave's PROC): opened again they go on. Called, it answers once: stopped, done, or at
## daybreak that it did not come.

const SALT: int = 0x9E0C
## What each word of take_events is on the wire and in NamesKo.TOLD.
const NOTES: Dictionary[StringName, int] = {&"prays": NetProtocol.Note.PROCESSION_PRAYS, &"stopped": NetProtocol.Note.PROCESSION_STOPPED,
	&"done": NetProtocol.Note.PROCESSION_DONE, &"none": NetProtocol.Note.PROCESSION_NONE}
## The sides of a shrine they come out of, in this order.
const SIDES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]
## The CORRUPTION value of the land its prayers took: no source's own (nothing creeps on from it), so that it can be counted (ash_taken).
const ZONE: int = CorruptionSpread.ENTRANCE2_ZONE + 1

## The corruption source (its index) they come from; -1: none tonight.
var source: int = -1
var priest: HereticSim = null
var guards: Array[HereticSim] = []
## Still to set out, the priest last; ticks to the next.
var waiting: Array[StringName] = []
var next_in: int = 0
var way: PackedVector2Array = []
var place: Vector2 = Vector2.ZERO
var prayed: int = 0
var _from: Vector2 = Vector2.ZERO
var _hp: int = 0
var _look_in: int = 0
## Looks it has waited for somebody close by the shrine to go.
var _held: int = 0
## Said to come and not yet heard of again.
var _owed: bool = false
## How many of them were stopped by the priest's death (FirstDeed), and not by the morning or a light.
var beaten: int = 0
## How many guards have left. What the world's file had of tonight's, till the first step here goes on from it (_resume).
var _gone: int = 0
var _file: WorldSave.ProcessionRecord = null
## Sides of the shrine tried tonight that no way leads from; how often each of them (its id) looked for the way in vain.
var _no_way: Array[Vector2i] = []
var _lost: Dictionary[int, int] = {}
var _events: Array[StringName] = []


## The night of `day` is a procession's. One that falls on the pilgrims' night (PilgrimRoad.comes) sets out the night after.
static func comes(world_seed: int, day: int) -> bool:
	return not PilgrimRoad.comes(day) and (_due(world_seed, day) or PilgrimRoad.comes(day - 1) and _due(world_seed, day - 1))


static func _due(world_seed: int, day: int) -> bool:
	return day >= Config.PROCESSION_FROM_DAY and posmod(day + hash([world_seed, SALT]), Config.PROCESSION_EVERY_DAYS) == 0


## Dusk of day `day`: the shrine they will come from, one far enough off to see them walk (PROCESSION_FAR_TILES) before the others, of nearer ones
## the farthest. Returns the way there from the altar (ZERO: nobody comes; nor while the prayers hold all the land they may).
func call_up(sp: CorruptionSpread, world_seed: int, day: int) -> Vector2:
	_over()
	_owed = false
	if sp == null or sp.data == null or not sp.data.altar_rect.has_area() or not comes(world_seed, day) or ash_taken(sp.data) >= Config.PROCESSION_ASH_MOST:
		return Vector2.ZERO
	var up: Array[int] = sp.standing_shrines()
	if up.is_empty():
		return Vector2.ZERO
	var tiles: Dictionary[int, float] = {}
	for i: int in up:
		tiles[i] = _tiles_off(sp.data, sp.sources[i].centre_px())
	var far: Array[int] = up.filter(func(i: int) -> bool: return tiles[i] >= Config.PROCESSION_FAR_TILES)
	up.sort_custom(func(i: int, j: int) -> bool: return tiles[i] > tiles[j] or tiles[i] == tiles[j] and i < j)
	source = far[posmod(hash([world_seed, SALT, day]), far.size())] if not far.is_empty() else up[0]
	_owed = true
	return sp.sources[source].centre_px() - sp.data.altar_center_px()


func take_events() -> Array[StringName]:
	var out: Array[StringName] = _events
	_events = []
	return out


## The tile event `e` is about: where he prays.
func told_at(e: StringName) -> Vector2i:
	return Walls.NO_CELL if e == &"none" else Aim.feet_cell(place)


## Which of NamesKo.COMPASS `way` points to.
static func compass(way: Vector2) -> int:
	return posmod(roundi(way.angle() / (PI / 4.0)), NamesKo.COMPASS.size())


func under_way() -> bool:
	return priest != null or not way.is_empty()


## One tick: the edits of a prayer that is done.
func step(a: Arena, players: Array[Player]) -> Array[EditLog.WorldEdit]:
	var none: Array[EditLog.WorldEdit] = []
	if _file != null and a.spread != null and a.data.altar_rect.has_area():
		_resume(a)
	if source < 0 or a.spread == null:
		return none
	if not under_way():
		if a.night_now() and a.elite_rest == 0:
			_look_in -= 1
			if _look_in <= 0:
				_look_in = Config.NET_TICK_RATE
				_set_out(a, players)
		return none
	if not a.night_now():
		return _stop()
	if not a.data.altar_rect.has_area():
		return none  # somebody carries the altar: they wait
	if not Combat.box_outside_light(a.data, a.safe, place):
		return _stop()  # and set it down here
	if not waiting.is_empty():
		next_in -= 1
		if next_in <= 0:
			_send(a)
	for h: HereticSim in guards:
		_keep_going(a, h)
	if priest == null:
		return none
	if not priest.alive() or not a.heretics.has(priest):
		beaten += int(not priest.alive())
		return _stop()
	return _pray(a)


## The dawn is over (Main): one that never set out is not the next night's. Whoever of it still walks is an ordinary heretic, torch and all.
func night_over() -> void:
	if under_way() or _file != null and (_file.priest != 0 or _file.left > 0):
		_stop()
	elif _owed:
		_events.append(&"none")
	_owed = false
	_over()


## What the world's file keeps of it (null: none tonight).
func record() -> WorldSave.ProcessionRecord:
	if _file != null or source < 0:
		return _file
	var out: WorldSave.ProcessionRecord = WorldSave.ProcessionRecord.new()
	out.shrine = source
	out.priest = priest.id if priest != null else 0
	out.prayed = prayed
	out.left = _gone
	return out


## The world was opened with tonight's (null: none).
func from_file(rec: WorldSave.ProcessionRecord) -> void:
	_over()
	_file = rec
	_owed = rec != null


## On from the file's: the way and the place from the shrine again (a priest who has prayed is at his), the guards the last ones to carry a torch, as
## many as have left at most (an earlier night's may still walk about with theirs). They find their way back to it (_keep_going); those that had not
## left yet still do.
func _resume(a: Arena) -> void:
	var rec: WorldSave.ProcessionRecord = _file
	_file = null
	source = rec.shrine if rec.shrine < a.spread.sources.size() else -1
	if source < 0 or rec.priest == 0 and rec.left == 0:
		return
	for c: Vector2i in SIDES:
		var feet: Vector2 = Arena.spawn_feet(a.spread.sources[source].rect.position + c)
		if way.is_empty() and Movement.can_stand(a.data, feet):
			way = way_from(a.data, feet)
			_from = feet
	for i: int in range(a.heretics.size() - 1, -1, -1):
		var h: HereticSim = a.heretics[i]
		if h.id == rec.priest:
			priest = h
		elif h.torch and h.alive() and guards.size() < rec.left:
			guards.append(h)
	if priest != null and rec.prayed > 0:
		way = [priest.pos]
	if way.is_empty() or rec.priest != 0 and priest == null:
		_stop()
		return
	place = way[-1]
	prayed = rec.prayed
	_gone = rec.left
	if priest == null:
		waiting = _escorts(a).slice(_gone)
		waiting.append(HereticSim.PRIEST)
	else:
		priest.devout = true
		priest.praying = prayed > 0


func _escorts(a: Arena) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in Config.PROCESSION_GUARDS.size() * a.people_pct() / 100:
		out.append(Config.PROCESSION_GUARDS[i % Config.PROCESSION_GUARDS.size()])
	return out


func _stop() -> Array[EditLog.WorldEdit]:
	_events.append(&"stopped")
	_owed = false
	_over()
	return []


## How far its prayer has come (0..1), as Chapel.fill.
func fill() -> float:
	return float(prayed) / Config.PROCESSION_PRAYER_TICKS if priest != null and priest.praying else 0.0


## How full its prayer is, as Chapel.ring_px (0: he does not pray).
func ring_px() -> float:
	return lerpf(Config.CHAPEL_RING_PX, Config.TILE / 2.0, fill()) if priest != null and priest.praying else 0.0


func _over() -> void:
	if priest != null:
		priest.praying = false
		priest.devout = false
		priest.prayer = 0
	source = -1
	priest = null
	guards.clear()
	waiting.clear()
	way.clear()
	prayed = 0
	_gone = 0
	_file = null
	_look_in = 0
	_held = 0
	_no_way.clear()
	_lost.clear()


## Out of the shrine's side (Arena.spawn_ok, but for the players: who waits for them there sees them come, after PROCESSION_HOLD_LOOKS even one step
## off). Broken since dusk, or no way to the light from any side: they stay at home. One search a look: in vain it is a long one.
func _set_out(a: Arena, players: Array[Player]) -> void:
	var s: CorruptionSpread.Source = a.spread.sources[source]
	if not a.spread.standing(s):
		_stop()
		return
	if not a.data.altar_rect.has_area():
		return
	var hope: bool = false
	var held: bool = false
	for c: Vector2i in SIDES:
		var feet: Vector2 = Arena.spawn_feet(s.rect.position + c)
		hope = hope or (not c in _no_way and Movement.can_stand(a.data, feet))
		if c in _no_way or not a.spawn_ok(feet, [] as Array[Player]):
			continue
		if _held < Config.PROCESSION_HOLD_LOOKS and players.any(func(p: Player) -> bool: return p.sim_position.distance_to(feet) < Config.PROCESSION_HOLD_PX):
			held = true
			continue
		way = way_from(a.data, feet)
		if way.is_empty():
			_no_way.append(c)
			return
		_from = feet
		place = way[-1]
		waiting = _escorts(a)
		waiting.append(HereticSim.PRIEST)
		next_in = 0
		a.count("processions")
		return
	_held += int(held)
	if not hope:
		_over()


## The way from the feet at `from` to where the prayer is said: the first open land (CorruptionSpread.open_tile) within PROCESSION_NEAR_TILES of what
## is kept clean (_by_home), round the village and never through the light.
static func way_from(data: WorldData, from: Vector2) -> PackedVector2Array:
	var zone: SafeZone = CorruptionSpread.guard_zone(data)
	var village: Rect2i = CorruptionSpread.village_ash_rect(data)
	return Movement.way_to(data, from, func(feet: Vector2) -> bool:
		return _by_home(feet, zone, village, Config.PROCESSION_NEAR_TILES) and CorruptionSpread.open_tile(data, Vector2i((feet / Config.TILE).floor()), zone),
		Config.PROCESSION_WAY_TILES, func(feet: Vector2) -> bool:
			return feet.distance_to(zone.center) > zone.radius + Config.TILE and not village.has_point(Vector2i((feet / Config.TILE).floor())))


## How many tiles the feet at `at` are from there in a straight line: no way is shorter.
static func _tiles_off(data: WorldData, at: Vector2) -> float:
	var zone: SafeZone = CorruptionSpread.guard_zone(data)
	var village: Rect2i = CorruptionSpread.village_ash_rect(data)
	var off: float = (at.distance_to(zone.center) - zone.radius) / Config.TILE - Config.CROP_CORRUPTION_REACH_TILES
	if village.has_area():
		off = minf(off, (at / Config.TILE).distance_to((at / Config.TILE).clamp(Vector2(village.position), Vector2(village.end))))
	return off - Config.PROCESSION_NEAR_TILES


## Whether `feet` are within `tiles` of the land the altar's light keeps clean or of the village's.
static func _by_home(feet: Vector2, zone: SafeZone, village: Rect2i, tiles: int) -> bool:
	return feet.distance_to(zone.center) <= zone.radius + (Config.CROP_CORRUPTION_REACH_TILES + tiles) * Config.TILE \
		or (village.has_area() and village.grow(tiles).has_point(Vector2i((feet / Config.TILE).floor())))


## --test-room=procession: all of tonight's are on the way at once, a little before the place; where to stand to see them pass.
func march_for_test(a: Arena, world_seed: int) -> Vector2:
	for day: int in range(Config.PROCESSION_FROM_DAY, Config.PROCESSION_FROM_DAY + Config.PROCESSION_EVERY_DAYS + 1):
		if call_up(a.spread, world_seed, day) != Vector2.ZERO:
			break
	if source < 0:
		return Vector2.ZERO
	_set_out(a, [] as Array[Player])
	if way.is_empty():
		return Vector2.ZERO
	var along: PackedVector2Array = way
	var i: int = maxi(along.size() - 12, 0)
	while not waiting.is_empty():
		_from = along[i]
		way = along.slice(i)
		_send(a)
		i = maxi(i - 2, 0)
	way = along
	for far: int in [6, 5, 7, 4, 8]:
		for t: int in 16:
			var feet: Vector2 = place + Vector2(far * Config.TILE, 0.0).rotated(TAU * t / 16.0)
			if Movement.can_stand(a.data, feet) and Combat.line_clear(a.data, Combat.body_point(feet), Combat.body_point(place)):
				return feet
	return place


func _send(a: Arena) -> void:
	next_in = Config.PROCESSION_GAP_TICKS
	var kind: StringName = waiting.pop_front()
	var last: bool = waiting.is_empty()
	var h: HereticSim = a.spawn_heretic(_from, kind, last)
	h.march = way.duplicate()
	h.torch = true
	if last:
		priest = h
		h.devout = true
		_hp = h.hp
		a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	else:
		_gone += 1
		guards.append(h)


## `h` on its way: where it stands is its home (Arena's leash), and one that lost the way (a chase, a wall) looks for it again now and then.
func _keep_going(a: Arena, h: HereticSim) -> void:
	if not h.alive() or h.has_target or h.praying:
		return
	if not h.march.is_empty():
		h.home = h.pos
		if not h.astray:
			_lost.erase(h.id)
		return
	if h.pos.distance_to(place) <= Config.PROCESSION_THERE_PX:
		h.home = place
	elif (h.clock + h.id) % Config.PROCESSION_LOOK_TICKS == 0 and _lost.get(h.id, 0) < Config.PROCESSION_LOOKS:
		h.march = PackedVector2Array([place])
		h.astray = true  # the arena's one map of the ways there (WayMap), for all of them
		_lost[h.id] = _lost.get(h.id, 0) + 1


## The priest at the place prays and lets nothing move him, his guards round him; every blow takes PROCESSION_BLOW_TICKS of the prayer back.
func _pray(a: Arena) -> Array[EditLog.WorldEdit]:
	_keep_going(a, priest)
	if priest.hp < _hp:
		prayed = maxi(prayed - Config.PROCESSION_BLOW_TICKS, 0)
	if not priest.praying and not priest.has_target and priest.march.is_empty() and priest.pos.distance_to(place) <= Config.PROCESSION_THERE_PX:
		priest.praying = true
		_events.append(&"prays")
	_hp = priest.hp
	if not priest.praying or priest.stunned():
		return []
	prayed += 1
	if prayed < Config.PROCESSION_PRAYER_TICKS:
		return []
	var out: Array[EditLog.WorldEdit] = ash_edits(a.data, Vector2i((place / Config.TILE).floor()))
	a.count("processions_done")
	if out.is_empty():  # nothing there to take
		return _stop()
	_events.append(&"done")
	_owed = false
	_over()
	return out


## The land round tile `at` going to ash, the nearest first: PROCESSION_ASH_TILES round, up to PROCESSION_ASH_MOST tiles of all the prayers together.
static func ash_edits(data: WorldData, at: Vector2i) -> Array[EditLog.WorldEdit]:
	var zone: SafeZone = CorruptionSpread.guard_zone(data)
	var left: int = Config.PROCESSION_ASH_MOST - ash_taken(data)
	var r: int = Config.PROCESSION_ASH_TILES
	var cells: Array[Vector2i] = []
	for y: int in range(-r, r + 1):
		for x: int in range(-r, r + 1):
			if x * x + y * y <= r * r + 1 and CorruptionSpread.open_tile(data, at + Vector2i(x, y), zone):
				cells.append(at + Vector2i(x, y))
	cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var dp: int = (p - at).length_squared()
		var dq: int = (q - at).length_squared()
		return dp < dq or (dp == dq and (p.y < q.y or (p.y == q.y and p.x < q.x))))
	var out: Array[EditLog.WorldEdit] = []
	for c: Vector2i in cells.slice(0, maxi(left, 0)):
		out.append(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c, ZONE))
		out.append(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.ASH))
	return out


## The tiles the prayers took that nobody has purified yet.
static func ash_taken(data: WorldData) -> int:
	return data.layers[WorldData.Layer.CORRUPTION].count(ZONE)
