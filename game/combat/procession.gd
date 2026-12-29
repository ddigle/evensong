class_name Procession
extends RefCounted
## The heretics' procession (docs/design/foes.md, 발굴 3; Config.PROCESSION_*): every few nights a priest and his guards walk from a small shrine that
## still stands to the edge of the altar's light, or of the village where that is wider, torches in hand, the priest last. He minds
## nobody, the guards fight for him. There he prays; done, the land round him goes to ash (never what
## CorruptionSpread keeps clean, never more than Config.PROCESSION_ASH_MOST tiles at a time, and purification takes it back). The priest dead, or
## the night over: nothing happens. No shrine left standing: they never come. Called at dusk (Main), stepped by the surface's arena while someone is
## there; nothing of it is saved: a world opened at night has none until the next.

const SALT: int = 0x9E0C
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
## Sides of the shrine tried tonight that no way leads from; how often each of them (its id) looked for the way in vain.
var _no_way: Array[Vector2i] = []
var _lost: Dictionary[int, int] = {}
var _events: Array[StringName] = []


## The night of `day` is a procession's. One that falls on the pilgrims' night (PilgrimRoad.comes) sets out the night after.
static func comes(world_seed: int, day: int) -> bool:
	return not PilgrimRoad.comes(day) and (_due(world_seed, day) or PilgrimRoad.comes(day - 1) and _due(world_seed, day - 1))


static func _due(world_seed: int, day: int) -> bool:
	return day >= Config.PROCESSION_FROM_DAY and posmod(day + hash([world_seed, SALT]), Config.PROCESSION_EVERY_DAYS) == 0


## Dusk of day `day`: the shrine they will come from. Returns the way there from the altar (ZERO: nobody comes).
func call_up(sp: CorruptionSpread, world_seed: int, day: int) -> Vector2:
	_over()
	if sp == null or sp.data == null or not sp.data.altar_rect.has_area() or not comes(world_seed, day):
		return Vector2.ZERO
	var up: Array[int] = sp.standing_shrines()
	if up.is_empty():
		return Vector2.ZERO
	source = up[posmod(hash([world_seed, SALT, day]), up.size())]
	return sp.sources[source].centre_px() - sp.data.altar_center_px()


func take_events() -> Array[StringName]:
	var out: Array[StringName] = _events
	_events = []
	return out


func under_way() -> bool:
	return priest != null or not way.is_empty()


## One tick: the edits of a prayer that is done.
func step(a: Arena, players: Array[Player]) -> Array[EditLog.WorldEdit]:
	var none: Array[EditLog.WorldEdit] = []
	if source < 0 or a.spread == null:
		return none
	if not under_way():
		if a.night_now() and a.elite_rest == 0:
			_look_in -= 1
			if _look_in <= 0:
				_look_in = Config.NET_TICK_RATE
				_set_out(a, players)
		return none
	if not a.night_now() or not a.data.altar_rect.has_area():
		_over()
		return none
	if not waiting.is_empty():
		next_in -= 1
		if next_in <= 0:
			_send(a)
	for h: HereticSim in guards:
		_keep_going(a, h)
	if priest == null:
		return none
	if not priest.alive() or not a.heretics.has(priest):
		_events.append(&"stopped")
		_over()
		return none
	return _pray(a)


## The dawn is over (Main): one that never set out is not the next night's. Whoever of it still walks is an ordinary heretic, torch and all.
func night_over() -> void:
	_over()


func _over() -> void:
	if priest != null:
		priest.praying = false
		priest.devout = false
	source = -1
	priest = null
	guards.clear()
	waiting.clear()
	way.clear()
	prayed = 0
	_look_in = 0
	_no_way.clear()
	_lost.clear()


## Out of the shrine's side, if nobody stands near it (Arena.spawn_ok). Broken since dusk, or no way to the light from any side: they stay at
## home. One search a look: in vain it is a long one.
func _set_out(a: Arena, players: Array[Player]) -> void:
	var s: CorruptionSpread.Source = a.spread.sources[source]
	if not a.spread.standing(s):
		_over()
		return
	if not a.data.altar_rect.has_area():
		return
	var hope: bool = false
	for c: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)] as Array[Vector2i]:
		var feet: Vector2 = Arena.spawn_feet(s.rect.position + c)
		hope = hope or (not c in _no_way and Movement.can_stand(a.data, feet))
		if c in _no_way or not a.spawn_ok(feet, players):
			continue
		way = way_from(a.data, feet)
		if way.is_empty():
			_no_way.append(c)
			return
		_from = feet
		place = way[-1]
		var n: int = Config.PROCESSION_GUARDS.size() * a.people_pct() / 100
		for i: int in n:
			waiting.append(Config.PROCESSION_GUARDS[i % Config.PROCESSION_GUARDS.size()])
		waiting.append(HereticSim.PRIEST)
		next_in = 0
		a.count("processions")
		return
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
		guards.append(h)


## `h` on its way: where it stands is its home (Arena's leash), and one that lost the way (a chase, a wall) looks for it again now and then.
func _keep_going(a: Arena, h: HereticSim) -> void:
	if not h.alive() or h.has_target or h.praying:
		return
	if not h.march.is_empty():
		h.home = h.pos
		return
	if h.pos.distance_to(place) <= Config.PROCESSION_THERE_PX:
		h.home = place
	elif (h.clock + h.id) % Config.PROCESSION_LOOK_TICKS == 0 and _lost.get(h.id, 0) < Config.PROCESSION_LOOKS:
		h.march = Movement.way_to(a.data, h.pos, func(feet: Vector2) -> bool: return feet.distance_to(place) < Config.TILE, Config.PROCESSION_WAY_TILES,
			func(feet: Vector2) -> bool: return Combat.box_outside_light(a.data, a.safe, feet))
		_lost[h.id] = _lost.get(h.id, 0) + 1 if h.march.is_empty() else 0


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
	_events.append(&"done")
	a.count("processions_done")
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
