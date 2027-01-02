class_name FieldHares
extends RefCounted
## The hares that come to the farmer's field one morning (docs/design/life-hours.md "일곱째 날", ○): the day of the first week on which nothing else comes for
## the first time. Three of them sit about him. Who walks up to them has them run to the field's other side; who stands still has them come one after another
## and sit down by him, and as he talks to the farmer he does stand still. With all three by him the farmer has a word on it, and F strokes one, as it does any
## hare. A blow near them, or a foe after him there, and they are off for the day.
## Pictures only, each of them a LostHare that is never lost: no rule knows of them, they eat nothing, give nothing and are in nobody's way. Nothing is saved
## (loaded again that morning they are there again) and nothing sent: in a session there are none. The caller (Main.step_field_hares) steps them once a tick.

## PROVISIONAL (○, by eye), all of these. The day, and from when to when in it (ticks: the farmer is out by then; at midday the sparrows come, NoonFlock).
const DAY: int = 7
const FROM: int = 15 * 60
const UNTIL: int = NoonFlock.AT
const MANY: int = 3
## From how near one runs from who walks, how far off him it sits down then, how near to the field's middle he has to stand still for them to come (so near the
## farmer speaks to him, too), and how near they come (px).
const SHY_PX: float = 2.75 * Config.TILE
const AWAY_PX: float = 4.5 * Config.TILE
const CALLS_PX: float = 9.0 * Config.TILE
const ALARM_PX: float = 10.0 * Config.TILE
const BY_PX: float = 22.0
const NEXT_PX: float = 36.0  # with no room left so near him
## How much room a cornered one leaves between him and its way past him (px).
const GAP_PX: float = 1.5 * Config.TILE
## How fast one runs (px a second: as the wild ones do, Config.CREATURES), and how often it thinks again with him at its heels (ticks).
const RUNS: float = 112.0
const AGAIN_TICKS: int = 12
## How long he has to stand still for the first to come, and for each one more (ticks).
const STILL_TICKS: int = 80
const EACH_TICKS: int = 50
## The field: so far about the middle of the farmer's stops (tiles), where they sit at first (tiles from it: least, most), how far apart they stay (px), and the
## fewest places there have to be for them.
const FIELD: int = 8
const FIRST: Vector2 = Vector2(1.5, 5.0)
const APART_PX: float = 14.0
const PLACES: int = 12
const SIDES: int = 12

class Hare:
	extends LostHare
	var n: int = 0
	## It is by him, or on its way there.
	var comes: bool = false

	func _body() -> CreatureSim:
		var c: CreatureSim = super._body()
		c.id = ID + 2 + n
		return c

	func at() -> Vector2:
		return _at

	## Where it is, or will be when it has run.
	func bound_for() -> Vector2:
		return _trail[-1] if not _trail.is_empty() else _at

	func sits() -> bool:
		return _trail.is_empty()

	func put(where: Vector2) -> void:
		_at = where
		_trail.clear()

	func go(way: PackedVector2Array, fast: bool) -> void:
		_trail = way
		_fast = fast

	## Its picture under `parent`, where it is.
	func shows_under(parent: Node2D, data: WorldData) -> void:
		var was: Vector2 = _at
		if _begins(parent, data):
			put(was)

	func stroke(day: int) -> void:
		_minds = MINDS_TICKS
		_glad = _glad_day != day
		_glad_day = day

	## One tick of it: along its way, or it looks at him. `there`: it stays; else it is gone from sight where its way ends.
	func moves(there: bool, feet: Vector2) -> void:
		_clock += 1
		_minds = maxi(_minds - 1, 0)
		if _minds == 0 and _glad:
			_glad = false
			if comes and _trail.is_empty():
				_trail = _lap(_data, feet)
				_fast = true
		var goes: bool = not _trail.is_empty()
		if goes:
			_go(RUNS if _fast else HOP_SPEED)
		elif feet.is_finite() and _at.distance_to(feet) <= CALLS_PX:
			_facing = RigData.facing_toward(_at, feet)
		_show(there or goes, goes, feet)


var hares: Array[Hare] = []
## The places they may sit at (px), and what these were looked up for.
var places: PackedVector2Array = []
var _for: Array = []
var _over: int = -1  # the day they ran off on
var _told: int = -1  # the day the farmer had his word on
var _feet: Vector2 = Vector2.INF
var _still: int = 0


## Whether they are there at tick `ticks` of day `day`.
static func is_time(day: int, ticks: int) -> bool:
	return day == DAY and ticks >= FROM and ticks < UNTIL


## The middle of the farmer's stops in the village of surface `data` (px; INF: he lives in none): where he works, if that is known.
static func field(data: WorldData) -> Vector2:
	var kind: int = Village.kind_of(data)
	if kind == Village.Kind.NONE:
		return Vector2.INF
	for e: Variant in Village.layout(kind).villagers:
		var entry: Dictionary = e
		if str(entry.get("id", "")) != "farmer":
			continue
		var middle: Vector2 = Vector2.ZERO
		if entry.has("work"):
			var work: Vector3i = entry["work"]
			middle = Villagers.feet(Vector2i(work.x, work.y))
		else:
			var ways: Array = entry["day"]
			for way: Array in ways.slice(1):
				middle += Villagers.feet(Villagers._cell(way[-1])) / (ways.size() - 1)
		return middle + Vector2(Village.origin_of(data) * Config.TILE)
	return Vector2.INF


## The places of `data` they may sit at (px), the nearest to the field's middle first: open, in sight, and none the farmer stops at.
static func places_in(data: WorldData) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var middle: Vector2 = field(data)
	if not middle.is_finite():
		return out
	var c: Vector2i = Aim.feet_cell(middle)
	var open: Dictionary[Vector2i, bool] = {c: true}  # what one gets to from there
	var next: Array[Vector2i] = [c]
	while not next.is_empty():
		var from: Vector2i = next.pop_back()
		for d: Vector2i in DungeonGen.STEPS:
			if not open.has(from + d) and Vector2(from + d - c).length() <= FIELD and LostHare._is_open(data, from + d):
				open[from + d] = true
				next.append(from + d)
	var all: Array[Vector2] = []
	for y: int in range(c.y - FIELD, c.y + FIELD + 1):
		for x: int in range(c.x - FIELD, c.x + FIELD + 1):
			var at: Vector2i = Vector2i(x, y)
			if open.has(at) and at != c and LostHare._is_seat(data, at) and not Village.hidden(data, at):
				all.append(Villagers.feet(at))
	all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	return PackedVector2Array(all)


## One tick on the surface `data`, which is shown, their pictures under `parent`: of day `day` at tick `ticks`. His feet at `feet` (INF: he is not up here, or down);
## `alarm`: he strikes, is struck, or a foe is after him; `others`: who else stands about there (the farmer's feet).
func step(parent: Node2D, data: WorldData, day: int, ticks: int, feet: Vector2, alarm: bool, others: PackedVector2Array = []) -> void:
	if not is_time(day, ticks) and hares.is_empty():
		return
	var key: Array = [data.get_instance_id(), day]
	if key != _for:
		rest()
		_for = key
		places = places_in(data) if is_time(day, ticks) else PackedVector2Array()
		_sit_down(data, day)
	_still = _still + 1 if feet.is_finite() and feet == _feet else 0
	_feet = feet
	var near: bool = feet.is_finite() and hares.any(func(h: Hare) -> bool: return h.at().distance_to(feet) <= ALARM_PX)
	if (alarm and near or not is_time(day, ticks)) and _over != day:
		_over = day
		for h: Hare in hares:
			h.comes = false
			_run(h, data, feet)
	for h: Hare in hares:
		h.shows_under(parent, data)
		if h._clock % LostHare.LOOK_TICKS == 0:
			_make_way(h, data)
		if _over != day:
			_mind(h, data, feet, others)
		h.moves(_over != day, feet)
	if _over == day and hares.all(func(h: Hare) -> bool: return h.me.shown <= 0.0):
		_clear()


## Something may have been built where `h` sits or goes: it stops, and is at the nearest place that is free.
func _make_way(h: Hare, data: WorldData) -> void:
	if not h.sits() and not LostHare._is_way(data, h.at(), h._trail[0], LostHare.TIGHT_PX):
		h.comes = false
		h.put(h.at())
	if LostHare._is_open(data, Aim.feet_cell(h.at())):
		return
	h.comes = false
	var best: Vector2 = h.at()
	for p: Vector2 in places:
		if (best == h.at() or p.distance_to(h.at()) < best.distance_to(h.at())) and LostHare._is_open(data, Aim.feet_cell(p)) and not _is_taken(h, p):
			best = p
	h.put(best)


## Whether the farmer has a word to say on day `day`: all of them sit by him, and he has had none. `tells`: he says it.
func has_word(day: int) -> bool:
	return _told != day and by_him()


func tells(day: int) -> void:
	_told = day


## Whether all of them sit by him now.
func by_him() -> bool:
	return hares.size() == MANY and hares.all(func(h: Hare) -> bool: return h.comes and h.sits())


## The one F from feet `from`, looking `toward`, strokes: of those in reach the one he looks at most nearly (null: none).
func stroked(from: Vector2, toward: Vector2) -> Hare:
	var best: Hare = null
	var most: float = -INF
	for h: Hare in hares:
		var faced: float = from.direction_to(h.at()).dot(toward)
		if h.near(from, toward) and faced > most:
			best = h
			most = faced
	return best


## Nobody looks at them: another map is shown, or others play too.
func rest() -> void:
	_clear()
	_for = []
	_feet = Vector2.INF
	_still = 0


func _clear() -> void:
	for h: Hare in hares:
		h.rest()
	hares.clear()


## The places they have as the morning begins: not too near one another, the same ones whenever the world is loaded.
func _sit_down(data: WorldData, day: int) -> void:
	if places.size() < PLACES or _over == day:
		return
	var middle: Vector2 = field(data)
	var near: Array[Vector2] = []
	for p: Vector2 in places:
		if p.distance_to(middle) >= FIRST.x * Config.TILE and p.distance_to(middle) <= FIRST.y * Config.TILE:
			near.append(p)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, "field hares"])
	while hares.size() < MANY and not near.is_empty():
		var at: Vector2 = near.pop_at(rng.randi_range(0, near.size() - 1))
		near.assign(near.filter(func(p: Vector2) -> bool: return p.distance_to(at) >= 2.0 * Config.TILE))
		var h: Hare = Hare.new()
		h.n = hares.size()
		h.put(at)
		hares.append(h)


## What `h` makes of him: it runs from who walks up to it, and comes to who stands still.
func _mind(h: Hare, data: WorldData, feet: Vector2, others: PackedVector2Array) -> void:
	if not feet.is_finite():
		h.comes = false
		return
	var far: float = h.at().distance_to(feet)
	if _still == 0:
		if far < SHY_PX and (h.comes or h.sits() or far < GAP_PX and h._clock % AGAIN_TICKS == 0):
			h.comes = false
			_run(h, data, feet)
		elif h.comes:
			h.comes = false
			h.put(h.at())  # he walks on: it stays where it is
	elif not h.comes and h.sits() and _still >= STILL_TICKS and (_still - STILL_TICKS) % EACH_TICKS == 0 and (_still - STILL_TICKS) / EACH_TICKS >= h.n \
			and feet.distance_to(field(data)) <= CALLS_PX:
		var to: Vector2 = _place_by(h, data, feet, others)
		var way: PackedVector2Array = _way(data, h.at(), to) if to.is_finite() else PackedVector2Array()
		if not way.is_empty():
			h.comes = true
			h.go(way, false)


## It runs to a place of the field well off him, the nearest one it gets to without coming nearer to him; with its back to a wall it darts past him, out of
## his reach if there is room.
func _run(h: Hare, data: WorldData, feet: Vector2) -> void:
	for room: float in [SHY_PX, GAP_PX] as Array[float]:
		var best: Vector2 = Vector2.INF
		var least: float = INF
		for p: Vector2 in places:
			var far: float = p.distance_to(h.at())
			if far >= least or far < Config.TILE or _is_taken(h, p) or feet.is_finite() and (p.distance_to(feet) < AWAY_PX or _gap(h.at(), p, feet) < minf(h.at().distance_to(feet), room) - 1.0):
				continue
			if LostHare._is_way(data, h.at(), p):
				best = p
				least = far
		if best.is_finite():
			h.go([best], true)
			return
	# shut in between what stands there: out by the way round, to the place farthest from him
	var out: Vector2 = h.at()
	for p: Vector2 in places:
		if feet.is_finite() and p.distance_to(feet) > out.distance_to(feet) and not _is_taken(h, p):
			out = p
	if out != h.at():
		h.go(_way(data, h.at(), out), true)


## How near the way from `a` to `b` comes to him at `feet` (px).
static func _gap(a: Vector2, b: Vector2, feet: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(feet, a, b).distance_to(feet)


## The way from `a` to `b` (px): straight, or round what stands between (empty: none through the field).
static func _way(data: WorldData, a: Vector2, b: Vector2) -> PackedVector2Array:
	if LostHare._is_way(data, a, b):
		return [b]
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(Aim.feet_cell(field(data)), Vector2i.ONE).grow(FIELD + 4).intersection(Rect2i(Vector2i.ZERO, data.size))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y: int in range(grid.region.position.y, grid.region.end.y):
		for x: int in range(grid.region.position.x, grid.region.end.x):
			if not LostHare._is_open(data, Vector2i(x, y)):
				grid.set_point_solid(Vector2i(x, y))
	var out: PackedVector2Array = []
	var from: Vector2i = Aim.feet_cell(a)
	var to: Vector2i = Aim.feet_cell(b)
	if grid.is_in_boundsv(from) and grid.is_in_boundsv(to):
		for c: Vector2i in grid.get_id_path(from, to).slice(1, -1):
			out.append(Villagers.feet(c))
		if not out.is_empty():
			out.append(b)
	return out


## Where it sits down by him at `feet`: on its own side of him, where there is room (INF: nowhere).
func _place_by(h: Hare, data: WorldData, feet: Vector2, others: PackedVector2Array) -> Vector2:
	var own: float = (h.at() - feet).angle()
	for far: float in [BY_PX, NEXT_PX] as Array[float]:
		for i: int in SIDES:
			var to: Vector2 = feet + Vector2.from_angle(own + TAU / SIDES * ((i + 1) / 2) * (1 if i % 2 == 0 else -1)) * far
			if not _is_taken(h, to) and Array(others).all(func(o: Vector2) -> bool: return o.distance_to(to) >= APART_PX) \
					and LostHare._is_way(data, to, to) and Combat.ground_clear(data, feet, to):  # he may stand in the free part of a cell that is shut to it
				return to
	return Vector2.INF


func _is_taken(h: Hare, p: Vector2) -> bool:
	return hares.any(func(o: Hare) -> bool: return o != h and o.bound_for().distance_to(p) < APART_PX)
