class_name Villagers
extends RefCounted
## R92 (● gameplay-design §3.1 큰나무 마을, 주민): where each villager is at every tick of the day. Pure: a Plan is worked out once from the villager's
## entry of the oak village's layout.json (`villagers`: door, day, evening, home: 4-connected village cells) and says for any tick of the surface's
## clock (DayClock.ticks) where it stands, which way it looks, whether it walks and whether it is out of doors. Nothing is stored, sent or
## random, so every machine of a session has the same people at the same places, and a loaded world has them where its hour puts them.
##
## The day: out of the door in the morning (each a little later than another, Config.VILLAGER_STAGGER_TICKS), rounds of its day spots with a
## pause at each, all rounds stretched so that the last ends at the first spot when the dusk begins; then to its place by the altar, where it
## stands facing the altar; Config.VILLAGER_HOME_TICKS into the night home, indoors until the morning. A way is walked at one speed along the
## middles of its cells' shared edges (path), so a staircase of cells is a straight slanted walk.
##
## away_entry: the same day while the altar is not on the village's plaza (carried off, or set down elsewhere): at dusk it goes home instead, the
## plaza being dark; with the altar across its way it keeps to its door.
##
## keep_dry: the same day with rain in it (docs/design/life.md "발굴", ○): out of doors it runs to its door as the rain begins, each in its own moment,
## stands there under the eaves, where one can talk to it as ever, and walks back into its day after the last drops. Rain that is there before it is
## out keeps it in: it comes out as that ends.
##
## welcome: a new world's first morning (docs/design/life.md, ○): who lives there from the start stands a few steps from where the player comes into the
## world as the day begins, till a while after he has spoken to it (VillagerHello.waits), and walks from there into its day, which is as ever from then on. So that morning alone the
## machines of a session may have it at two places: each waits for its own player.
##
## VillagerWork: one of the day's stops may be where it works. A Spot says so (`works`) beside all it says of any stop.
##
## light: an evening on which it goes to one of the village's lamps first (LampHelp) and from there to the altar. Nobody holds it up on that way.
##
## Hold is this machine's own picture on top: a villager its player stands by stops and turns to it. It does so by showing an earlier moment
## of the same plan (a lag that grows while it is held and is made up after), so it never leaves its way and never jumps.

## A pause's length by the spot's number, in parts of Config.VILLAGER_PAUSE_TICKS (starting at another one for each villager).
const PAUSE_SHARES: Array[float] = [1.0, 1.5, 1.2, 0.8, 1.35]
## Which way it looks at a spot after its first look (the way it came): mostly to the front.
const LOOKS: Array[int] = [RigData.Dir.SOUTH, RigData.Dir.EAST, RigData.Dir.SOUTH, RigData.Dir.WEST, RigData.Dir.SOUTH]


## PROVISIONAL (by eye): how fast it runs from the rain beside its walk, and within how long they all look up at the sky, going and coming (ticks).
const RUN_PACE: float = 2.0
const LOOK_UP_TICKS: int = 4 * 60
const IDLE: int = -1


## One moment of a villager.
class Spot:
	extends RefCounted
	## Feet, px from the village's cell (0, 0)'s corner.
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	## How fast it walks or runs beside a walk.
	var pace: float = 1.0
	## Not in its house (indoors it is not drawn and cannot be talked to).
	var outdoors: bool = false
	## How much of it shows (0..1: the door's fade).
	var shown: float = 0.0
	## In the ring round the altar (Feast), and how high off the ground (px).
	var dances: bool = false
	var hop: float = 0.0
	## On its way to a lamp, or at it (LampHelp).
	var busy: bool = false
	## Where its work is (VillagerWork), and it looks this way at it (RigData.Dir); IDLE: it has none here. And what it is seen to do (&"": it stands or goes).
	var works: int = IDLE
	var does: StringName = &""


## One stretch of the day: from tick `from` (to the next leg's) along `path` (one point: it stands there).
class Leg:
	extends RefCounted
	var from: int = 0
	var path: PackedVector2Array = PackedVector2Array()
	## Px walked at each point of the path.
	var marks: PackedFloat32Array = PackedFloat32Array()
	var outdoors: bool = true
	## Standing: which way at first, and whether it looks about.
	var facing: int = RigData.Dir.SOUTH
	var looks: bool = false
	## Its part in the dance: how fast it goes beside a walk.
	var dances: bool = false
	var pace: float = 1.0
	var busy: bool = false
	var works: int = IDLE

	func length() -> float:
		return marks[marks.size() - 1]


class Plan:
	extends RefCounted
	var id: StringName = &""
	## The building it belongs to (&"" = here from the start).
	var group: StringName = &""
	var legs: Array[Leg] = []
	## Px a tick.
	var speed: float = 0.0
	## The ticks it leaves its door, sets out for the altar, sets out for home and is in again.
	var out_at: int = 0
	var dusk_at: int = 0
	var home_at: int = 0
	var in_at: int = 0

	## Where it is `ticks` into the day (any number: the day comes round).
	func at(ticks: int) -> Spot:
		var t: int = posmod(ticks, DayClock.cycle())
		var lo: int = 0
		var hi: int = legs.size() - 1
		while lo < hi:
			var mid: int = (lo + hi + 1) / 2
			if legs[mid].from <= t:
				lo = mid
			else:
				hi = mid - 1
		var leg: Leg = legs[lo]
		var s: Spot = Spot.new()
		s.outdoors = leg.outdoors
		s.busy = leg.busy
		var done: int = t - leg.from
		var gone: float = done * speed * leg.pace
		if leg.path.size() > 1 and gone < leg.length():
			s.walking = true
			s.pace = leg.pace
			var i: int = 1
			while leg.marks[i] <= gone:
				i += 1
			s.pos = leg.path[i - 1].lerp(leg.path[i], (gone - leg.marks[i - 1]) / (leg.marks[i] - leg.marks[i - 1]))
			s.facing = RigData.facing_toward(leg.path[i - 1], leg.path[i])
		else:
			s.pos = leg.path[leg.path.size() - 1]
			s.facing = leg.facing
			s.works = leg.works
			var look: int = done / maxi(Config.VILLAGER_LOOK_TICKS, 1)
			if leg.looks and look > 0:
				s.facing = LOOKS[(look + leg.from + String(id).length()) % LOOKS.size()]
		if leg.dances:
			s.dances = true
			s.hop = absf(sin(PI * (t - Feast.TURNS_FROM) / Feast.BEAT_TICKS)) * Feast.HOP * (0.5 if s.walking else 1.0)
		if s.outdoors:
			s.shown = clampf(minf(t - out_at, in_at - t) / float(maxi(Config.VILLAGER_FADE_TICKS, 1)), 0.0, 1.0)
		return s


## Which of the two there are of `id` (Villagers, &"pilgrim", &"merchant") lives in the world of `world_seed`: the name of his sheet, &"farmer_a" or &"farmer_b"
## (● R129: both are used, and villages differ in who is who). Whoever has the seed has the same one, a guest too. `turn`: with every step it is the other
## one's turn: a pilgrim's nights (Pilgrim), and so the number of a village, once a world has more than one.
static func face_of(world_seed: int, id: StringName, turn: int = 0) -> StringName:
	return StringName("%s_%s" % [id, "ab"[posmod(hash([world_seed, String(id), "face"]) + turn, 2)]])


## The feet's place on village cell `c` (px).
static func feet(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * Config.TILE, (c.y + 1) * Config.TILE - Config.ARRIVAL_FEET_INSET_PX)


## The walk along a way's cells: from the first cell's feet to the last's through the middle of each step between two cells.
static func path(cells: Array[Vector2i]) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([feet(cells[0])])
	for i: int in range(1, cells.size()):
		out.append((feet(cells[i - 1]) + feet(cells[i])) / 2.0)
	if cells.size() > 1:
		out.append(feet(cells[cells.size() - 1]))
	return out


## The plan of layout entry `entry`, with the altar's place at the village's own spot (`altar`: its footprint's top-left cell; where it stands
## at dusk it faces it) and `tick_rate` ticks a second. `away`: `entry` is an away_entry, whose evening ends at home: in at once.
## `ring`: the evening is a Feast's, and this its place in the ring (radians; NAN: an evening like any other).
static func plan(entry: Dictionary, altar: Vector2i, tick_rate: int = Config.NET_TICK_RATE, away: bool = false,
		ring: float = NAN) -> Plan:
	var p: Plan = Plan.new()
	p.id = StringName(str(entry["id"]))
	p.group = StringName(str(entry.get("group", "")))
	p.speed = Config.VILLAGER_SPEED / tick_rate
	var door: Vector2i = _cell(entry["door"])
	var day: Array[Leg] = []
	for way: Variant in entry["day"]:
		day.append(_walk(way))
	var evening: Leg = _walk(entry["evening"])
	var home: Leg = _walk(entry["home"])
	# each of the three departures at a time of its own (the door's place tells them apart)
	var apart: int = maxi(Config.VILLAGER_STAGGER_TICKS, 1)
	p.out_at = (door.x * 131 + door.y * 57) % apart
	var first_spot: int = p.out_at + _ticks(day[0], p.speed)
	p.dusk_at = maxi(Config.DAY_TICKS - Config.DUSK_TICKS + (door.x * 71 + door.y * 173) % apart, first_spot)
	p.home_at = maxi(Config.DAY_TICKS + Config.VILLAGER_HOME_TICKS + (door.x * 197 + door.y * 29) % apart, p.dusk_at + _ticks(evening, p.speed))
	if away:
		p.home_at = p.dusk_at + _ticks(evening, p.speed)
	if not is_nan(ring):
		p.home_at += Feast.LONGER
	p.in_at = p.home_at + _ticks(home, p.speed)
	_stand(p, 0, feet(door), RigData.Dir.SOUTH, false, false)
	_go(p, p.out_at, day[0])
	# the rounds: as many as fit with the plain pauses, what is left over shared among the pauses
	var spots: int = day.size() - 1
	var pauses: PackedInt32Array = PackedInt32Array()
	var round_ticks: int = 0
	for i: int in spots:
		pauses.append(roundi(Config.VILLAGER_PAUSE_TICKS * PAUSE_SHARES[(i + door.x) % PAUSE_SHARES.size()]))
		round_ticks += pauses[i] + _ticks(day[i + 1], p.speed)
	var free: int = p.dusk_at - first_spot
	var rounds: int = free / round_ticks if round_ticks > 0 else 0
	var spare: int = free - rounds * round_ticks
	var t: int = first_spot
	for k: int in rounds * spots:
		var i: int = k % spots
		_rest(p, t)
		p.legs[p.legs.size() - 1].works = _work_at(entry, day[i])
		t += pauses[i] + spare * (k + 1) / (rounds * spots) - spare * k / (rounds * spots)
		_go(p, t, day[i + 1])
		t += _ticks(day[i + 1], p.speed)
	if rounds == 0:
		_rest(p, t)
	_go(p, p.dusk_at, evening)
	var place: Vector2 = evening.path[evening.path.size() - 1]
	var middle: Vector2 = (Vector2(altar) + Vector2(Config.ALTAR_FOOTPRINT) / 2.0) * Config.TILE
	_stand(p, p.dusk_at + _ticks(evening, p.speed), place, RigData.facing_toward(place, middle), false)
	if not is_nan(ring):
		_dance(p, place, middle, ring)
	_go(p, p.home_at, home)
	_stand(p, p.in_at, feet(door), RigData.Dir.SOUTH, false, false)
	return p


## Which way the one of `entry` looks at its work at the end of `way`; IDLE: it does none there.
static func _work_at(entry: Dictionary, way: Leg) -> int:
	var work: Vector3i = entry.get("work", Vector3i(0, 0, IDLE))
	return work.z if feet(Vector2i(work.x, work.y)) == way.path[way.path.size() - 1] else IDLE


## The evening's dance from `place` by the altar and back there (Feast), `ring` being its place in the ring.
static func _dance(p: Plan, place: Vector2, middle: Vector2, ring: float) -> void:
	var own: float = (place - middle).angle()
	var points: PackedVector2Array = PackedVector2Array([place])
	points.append_array(Feast.arc(middle, own, angle_difference(own, ring)))
	var there: Leg = _along(points)
	var home: PackedVector2Array = points.duplicate()
	home.reverse()
	var back: Leg = _along(home)
	var at: Vector2 = Feast.point(middle, ring)
	var facing: int = RigData.facing_toward(at, middle)
	var t: int = maxi(Feast.FROM, p.legs[p.legs.size() - 1].from)
	_go(p, t, there)
	p.legs[p.legs.size() - 1].dances = true
	_stand(p, t + _ticks(there, p.speed), at, facing, false)
	p.legs[p.legs.size() - 1].dances = true
	for k: int in Feast.turns():
		t = Feast.TURNS_FROM + k * Feast.TURN_TICKS
		var turn: Leg = _along(Feast.arc(middle, ring, TAU if k % 2 == 0 else -TAU))
		_go(p, t, turn)
		p.legs[p.legs.size() - 1].dances = true
		p.legs[p.legs.size() - 1].pace = Feast.PACE
		_stand(p, t + _ticks(turn, p.speed * Feast.PACE), at, facing, false)
		p.legs[p.legs.size() - 1].dances = true
	t = Feast.end()
	_go(p, t, back)
	_stand(p, t + _ticks(back, p.speed), place, RigData.facing_toward(place, middle), false)


## `entry` as it is lived with the altar off the plaza, on village cells `altar` (an empty rect: carried): home at dusk by the way it came out. The
## altar on that way or the rounds (a cell beside it counts, as in build.py's ways): it stands at its door by day; on the door itself:
## empty, nobody comes out.
static func away_entry(entry: Dictionary, altar: Rect2i) -> Dictionary:
	var out: Dictionary = entry.duplicate()
	var ways: Array = entry["day"]
	var first: Array = ways[0]
	var back: Array = first.duplicate()
	back.reverse()
	out["evening"] = back
	out["home"] = [entry["door"]]
	if not altar.has_area():
		return out
	var wide: Rect2i = altar.grow_individual(1, 0, 1, 0)
	if wide.has_point(_cell(entry["door"])):
		return {}
	for way: Array in ways:
		for c: Variant in way:
			if wide.has_point(_cell(c)):
				out["day"] = [[entry["door"]], [entry["door"]]]
				out["evening"] = [entry["door"]]
				return out
	return out


## Puts the rain of `rains` (Weather.rains, one after the other) into `p`, the plan of `entry`: see the class comment. Rain by night, when it is on its way
## in or indoors, changes nothing; nor does it wait at its door past the hour it goes in. `n`: its number in the village: they look up one after the other.
static func keep_dry(p: Plan, entry: Dictionary, rains: Array[Vector2i], n: int) -> void:
	var door: Vector2i = _cell(entry["door"])
	var ground: Dictionary[Vector2i, bool] = _ground(entry)
	var each: int = LOOK_UP_TICKS / 4
	var late: int = (n % 4) * each + (door.x * 89 + door.y * 37) % (each / 2)
	for rain: Vector2i in rains:
		var stays_in: bool = rain.x <= p.out_at
		var from: int = p.out_at if stays_in else rain.x + late
		var until: int = rain.y + late
		if from >= p.home_at or from >= until:
			continue
		var in_way: Leg = _along(_way(ground, p.at(from).pos, feet(door)))
		var there: int = from + _ticks(in_way, p.speed * RUN_PACE)
		until = maxi(until, there)
		var legs: Array[Leg] = p.legs
		p.legs = legs.filter(func(l: Leg) -> bool: return l.from < from)
		if stays_in:
			p.out_at = until
		else:
			if in_way.length() > 0.0:
				_go(p, from, in_way)
				p.legs[p.legs.size() - 1].pace = RUN_PACE
			_stand(p, there, feet(door), RigData.Dir.SOUTH, true)
		_back_into(p, legs, ground, feet(door), from, until)


## Puts the first morning's wait into `p`, the plan of `entry` (see the class comment): out of doors from the day's first tick to `until`, at the place
## nearest the altar on its evening's way that is Config.VILLAGER_WELCOME_PX or more from `player` (village px: where he comes into the world).
static func welcome(p: Plan, entry: Dictionary, player: Vector2, until: int) -> void:
	var evening: Array = entry["evening"]
	var at: Vector2 = feet(_cell(evening[-1]))
	for i: int in range(evening.size() - 1, -1, -1):
		at = feet(_cell(evening[i]))
		if at.distance_to(player) >= Config.VILLAGER_WELCOME_PX:
			break
	var legs: Array[Leg] = p.legs
	p.legs = []
	p.out_at = -Config.VILLAGER_FADE_TICKS  # it was there before him: no fade
	_stand(p, 0, at, RigData.facing_toward(at, player), true)
	_back_into(p, legs, _ground(entry), at, 0, until)


## Puts errand `e` (LampHelp) into `p`, the plan of `entry`: from where it is then to the lamp, there till the lamp has burnt a while, and on into its evening.
## Fills in when it is there, and returns the tick it stands in its evening's place again.
static func light(p: Plan, entry: Dictionary, e: LampHelp.Errand) -> int:
	var points: PackedVector2Array = path(e.cells)
	points[0] = p.at(e.from).pos
	var way: Leg = _along(points)
	e.there = e.from + _ticks(way, p.speed)
	e.at = e.there + LampHelp.REACHES_UP
	e.until = e.at + LampHelp.LOOKS_AT_IT
	var legs: Array[Leg] = p.legs
	p.legs = legs.filter(func(l: Leg) -> bool: return l.from < e.from)
	if way.length() > 0.0:
		_go(p, e.from, way)
		p.legs[p.legs.size() - 1].busy = true
	var at: Vector2 = points[points.size() - 1]
	_stand(p, e.there, at, RigData.facing_toward(at, e.foot), false)
	p.legs[p.legs.size() - 1].busy = true
	var ground: Dictionary[Vector2i, bool] = _ground(entry)
	for c: Vector2i in e.cells:
		ground[c] = true
	var many: int = p.legs.size()
	_back_into(p, legs, ground, at, e.from, e.until)
	for i: int in range(many, p.legs.size()):
		if p.legs[i].path.size() == 1:
			return p.legs[i].from
	return DayClock.cycle()


## The cells the one of `entry` knows its way on.
static func _ground(entry: Dictionary) -> Dictionary[Vector2i, bool]:
	var ground: Dictionary[Vector2i, bool] = {_cell(entry["door"]): true}
	var ways: Array = entry["day"]
	ways = ways + [entry["evening"], entry["home"]]
	for way: Array in ways:
		for c: Variant in way:
			ground[_cell(c)] = true
	return ground


## Leads `p`, which stands at `at` (its last leg, begun at `from`), at tick `until` back into its day `legs`: to the first place it would still be standing
## at when it gets there.
static func _back_into(p: Plan, legs: Array[Leg], ground: Dictionary[Vector2i, bool], at: Vector2, from: int, until: int) -> void:
	for i: int in legs.size():
		var l: Leg = legs[i]
		var ends: int = legs[i + 1].from if i + 1 < legs.size() else DayClock.cycle()
		if not l.outdoors:
			if l.from > from:
				p.legs.append(l)  # it stayed at its door till it goes in
				break
			continue
		if l.path.size() > 1 or l.dances:
			continue
		var out_way: Leg = _along(_way(ground, at, l.path[0]))
		var back: int = until + _ticks(out_way, p.speed)
		if back >= ends:
			continue
		if out_way.length() > 0.0:
			_go(p, until, out_way)
		_stand(p, maxi(back, until), l.path[0], l.facing, l.looks)
		p.legs[p.legs.size() - 1].works = l.works
		p.legs.append_array(legs.slice(i + 1))
		break


## The way from `from` to `to` (px) over the cells of `ground`, the shortest.
static func _way(ground: Dictionary[Vector2i, bool], from: Vector2, to: Vector2) -> PackedVector2Array:
	if from.is_equal_approx(to):
		return PackedVector2Array([to])
	var first: Vector2i = _nearest(ground, from)
	var last: Vector2i = _nearest(ground, to)
	var next: Dictionary[Vector2i, Vector2i] = {last: last}  # each cell got to: the one after it
	var open: Array[Vector2i] = [last]
	var at: int = 0
	while at < open.size() and not next.has(first):
		for d: Vector2i in DungeonGen.STEPS:
			var c: Vector2i = open[at] + d
			if ground.has(c) and not next.has(c):
				next[c] = open[at]
				open.append(c)
		at += 1
	var cells: Array[Vector2i] = [first]
	while next.has(cells[-1]) and next[cells[-1]] != cells[-1]:
		cells.append(next[cells[-1]])
	var out: PackedVector2Array = path(cells)
	out[0] = from
	if out[out.size() - 1] != to:
		out.append(to)
	return out


static func _nearest(ground: Dictionary[Vector2i, bool], at: Vector2) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var least: float = INF
	for c: Vector2i in ground:
		if feet(c).distance_squared_to(at) < least:
			least = feet(c).distance_squared_to(at)
			best = c
	return best


## Where the villager of `entry` is `ticks` into the day (a Plan kept is cheaper: one look-up a tick).
static func spot_at(entry: Dictionary, altar: Vector2i, ticks: int, tick_rate: int = Config.NET_TICK_RATE) -> Spot:
	return plan(entry, altar, tick_rate).at(ticks)


static func _cell(v: Variant) -> Vector2i:
	var a: Array = v
	var x: float = a[0]
	var y: float = a[1]
	return Vector2i(int(x), int(y))


static func _walk(way: Variant) -> Leg:
	var cells: Array[Vector2i] = []
	for c: Variant in way:
		cells.append(_cell(c))
	return _along(path(cells))


static func _along(points: PackedVector2Array) -> Leg:
	var leg: Leg = Leg.new()
	leg.path = points
	leg.marks.append(0.0)
	for i: int in range(1, leg.path.size()):
		leg.marks.append(leg.marks[i - 1] + leg.path[i - 1].distance_to(leg.path[i]))
	return leg


static func _ticks(leg: Leg, speed: float) -> int:
	return ceili(leg.length() / speed)


## Adds a walk along `way` from tick `from` on.
static func _go(p: Plan, from: int, way: Leg) -> void:
	var leg: Leg = Leg.new()
	leg.from = from
	leg.path = way.path
	leg.marks = way.marks
	leg.facing = _last_way(way)
	p.legs.append(leg)


## Adds standing at `at` from tick `from` on.
static func _stand(p: Plan, from: int, at: Vector2, facing: int, looks: bool, outdoors: bool = true) -> void:
	var leg: Leg = Leg.new()
	leg.from = from
	leg.path = PackedVector2Array([at])
	leg.marks = PackedFloat32Array([0.0])
	leg.facing = facing
	leg.looks = looks
	leg.outdoors = outdoors
	p.legs.append(leg)


## Adds a pause where the last walk ended, looking the way it came at first.
static func _rest(p: Plan, from: int) -> void:
	var last: Leg = p.legs[p.legs.size() - 1]
	_stand(p, from, last.path[last.path.size() - 1], last.facing, true)


static func _last_way(way: Leg) -> int:
	var n: int = way.path.size()
	return RigData.facing_toward(way.path[n - 2], way.path[n - 1]) if n > 1 else RigData.Dir.SOUTH


## One villager as this machine shows it (the class comment): step() once a tick.
class Hold:
	extends RefCounted
	## Ticks it is behind its plan.
	var lag: int = 0
	## It waited its fill (Config.VILLAGER_WAIT_TICKS): it walks on and is not held again until it is back on its plan.
	var tired: bool = false
	var _last: int = -1
	var _still: int = 0

	## A clock that moved more than this in one step jumped (a loaded world, --time): nobody is held back over it. One that has stood this long is
	## pinned: nobody walks on the spot.
	const JUMP_TICKS: int = 30

	## The villager of `p` at tick `ticks` of the clock with this machine's player's feet at `near` (village px as Spot.pos; Vector2.INF: nobody to
	## mind). `reach`: from how near it minds them (px).
	func step(p: Plan, ticks: int, near: Vector2 = Vector2.INF, reach: float = Config.VILLAGER_TALK_PX) -> Spot:
		var moved: int = 0
		if _last >= 0:
			moved = posmod(ticks - _last + DayClock.cycle() / 2, DayClock.cycle()) - DayClock.cycle() / 2
		_last = ticks
		_still = _still + 1 if moved == 0 else 0
		if absi(moved) > JUMP_TICKS:
			lag = 0
			tired = false
			moved = 0
		if lag > 0 and p.at(ticks).dances:
			lag = 0  # the ring does not wait (VillagerFolk fades it over to its place)
		var s: Spot = p.at(ticks - lag)
		var by: bool = s.outdoors and near.is_finite() and s.pos.distance_to(near) <= reach
		if lag >= Config.VILLAGER_WAIT_TICKS:
			tired = true
		if by and s.dances:
			by = false  # nobody stops the ring
		var due: Spot = p.at(ticks)
		if due.walking and due.pace > 1.0 and not due.dances:
			tired = true  # the rain has come: it runs, and is not held on the way, nor for what it is behind
		if due.busy:
			tired = true  # nor on its way to a lamp, which burns when its plan says: it makes haste, and is there by then
			lag = maxi(lag - 2 * maxi(moved, 0), 0) if due.walking else 0
			s = p.at(ticks - lag)
		if by and not tired:
			if s.walking:
				lag += maxi(moved, 0)
				s = p.at(ticks - lag)
				s.walking = false
		elif lag > 0:
			var now: Spot = p.at(ticks)
			if now.pos.is_equal_approx(s.pos) and not now.walking and not s.walking:
				lag = 0
				s = now
			elif moved > 0 and ticks % 2 == 0:
				lag -= 1
				s = p.at(ticks - lag)
		if lag == 0:
			tired = false
		if _still > JUMP_TICKS:
			s.walking = false
		if by and not s.walking and not near.is_equal_approx(s.pos):
			s.facing = RigData.facing_toward(s.pos, near)
		return s
