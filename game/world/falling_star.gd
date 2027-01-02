class_name FallingStar
extends RefCounted
## A star falls on some clear nights (12-26, an agent's idea on the person's word to go on inventing content: ○, not ●): it goes over whoever looks, comes
## down on the grass far from the altar's light, and leaves crystals of one element there (Element.CRYSTALS), for whoever dares to fetch them by night.
## The night, the hour and the element follow from the world's seed and the day (Main.sky_day), as the weather does; the tile from them and from how the
## world is as the star begins to fall: then it is chosen once (follow), and the note, the picture and the landing keep to it. Only what it leaves is in
## the world: a loose drop, put there by the host (or the lone player's game) in the tick it lands. What one sees of it is Star3D's.

## PROVISIONAL, all of these: how many nights of 100 have one, when in the night it lands (shares of it), the crystals it leaves (least, most).
const CHANCE: int = 40
## PROVISIONAL (○ docs/design/life-hours.md, the first three days): by the end of which night each world has had one.
const BY_NIGHT: int = 2
## IMPL: how many moments of that night are looked at for a clear one.
const LOOKS: int = 20
const WHEN: Vector2 = Vector2(0.12, 0.5)
const CRYSTALS: Vector2i = Vector2i(2, 3)
## How far from the light's edge and the map's it lands (tiles), and how far from the altar at most.
const FROM_LIGHT: int = 6
const FROM_EDGE: int = 7
const FARTHEST: int = 38
const TRIES: int = 400
## It is seen this long before it lands (ticks).
const FALL_TICKS: int = 200
## What it leaves may reach a guest this many ticks late.
const LATE: int = 60

## What this machine knows of the night's star: its day, the tick it lands at (-1: none tonight), and its tile once it falls ((-1, -1): not yet).
var day: int = -1
var tick: int = -1
var at: Vector2i = Vector2i(-1, -1)
## One of many of a night (StarShower, one_of): the crystal it leaves, one of them; &"": the night's own, and as many as follow from the seed.
var item: StringName = &""
var _looked: bool = false  # its tile was looked for
var _seen: bool = false  # what it left was there
var _before: Dictionary[int, bool] = {}  # the drops like it that lay there before it came


## One of the many that fall on day `p_day`: at tick `p_tick`, with one crystal `p_item`. Where, `place` says.
static func one_of(p_day: int, p_tick: int, p_item: StringName) -> FallingStar:
	var s: FallingStar = FallingStar.new()
	s.day = p_day
	s.tick = p_tick
	s.item = p_item
	return s


## It lands (or did, before the game was loaded) on tile `c`: at `ticks` none like it that lies there already is it, unless it has landed.
func place(data: WorldData, c: Vector2i, ticks: int) -> void:
	at = c
	_looked = true
	_before.clear()
	if ticks <= tick:
		_mind_before(data)


func _mind_before(data: WorldData) -> void:
	for id: int in data.drops:
		if _is_like(data, data.drops[id]):
			_before[id] = true


## The crystal it leaves, and how many.
func what(data: WorldData) -> StringName:
	return item if not item.is_empty() else crystal(data.world_seed, day)


func how_many(data: WorldData) -> int:
	return 1 if not item.is_empty() else many(data.world_seed, day)


## One tick: day `p_day` (-1: the clock tells none) stands at `ticks`. A star that begins to fall gets its tile.
func follow(data: WorldData, p_day: int, ticks: int) -> void:
	if data == null:
		return
	if p_day != day:
		day = p_day
		tick = tick_of(data.world_seed, day) if day >= 0 else -1
		_seen = false
		forget()
	if not _looked and falls(ticks) and data.drops.size() < Config.MAX_DROPS:
		_looked = true
		at = spot(data, day)
		_mind_before(data)


## A guest below ground hears nothing of what is built above: what he took for its tile there is no use up here
## (once he saw it lie there, he knows).
func forget() -> void:
	if _seen:
		return
	at = Vector2i(-1, -1)
	_looked = false
	_before.clear()


## Whether it is on its way at `ticks`, or landing.
func falls(ticks: int) -> bool:
	return tick >= 0 and ticks <= tick and ticks > tick - FALL_TICKS


## What it leaves, as it lands at `ticks` (empty: none now, no place, or the map holds all the drops it may): beside its tile, if that was built on
## meanwhile.
func landing(data: WorldData, ticks: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if data == null or tick < 0 or ticks != tick or at.x < 0 or data.drops.size() >= Config.MAX_DROPS:
		return out
	var c: Vector2i = at
	for r: int in range(1, 6):
		if _lands_on(data, c):
			break
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				if not _lands_on(data, c) and _lands_on(data, at + Vector2i(x, y)):
					c = at + Vector2i(x, y)
	if not _lands_on(data, c):
		return out
	out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), what(data), how_many(data),
		ItemDB.Grade.NONE, c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))
	return out


static func _lands_on(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and data.blocked_grid()[c.y * data.size.x + c.x] == 0


## Where what it left lies, once it has landed ((-1, -1): taken, or it never came): by its tile, and for whoever came later or took another tile for it,
## by what it is, out in the dark (not one of many: a single crystal may be anybody's).
func lies(data: WorldData, ticks: int) -> Vector2i:
	if tick < 0 or ticks < tick:
		return Vector2i(-1, -1)
	var other: Vector2i = Vector2i(-1, -1)
	for id: int in data.drops:
		var d: WorldData.Drop = data.drops[id]
		if _before.has(id) or not _is_like(data, d):
			continue
		if at.x >= 0 and maxi(absi(d.cell().x - at.x), absi(d.cell().y - at.y)) <= 5:
			_seen = true
			return d.cell()
		other = d.cell()
	if _seen or other.x < 0 or not item.is_empty() or at.x >= 0 and ticks - tick < LATE or SafeZone.for_world(data).is_in_safe_zone(Vector2(other * Config.TILE) + Vector2(8, 8)):
		return Vector2i(-1, -1)
	return other


## Whether a pickup on the tile it lies on that came to `o` had what it left (not a flower that stood there).
func took(data: WorldData, o: WorldItems.Outcome) -> bool:
	return o.ok() and not o.gathered and o.item == what(data)


func _is_like(data: WorldData, d: WorldData.Drop) -> bool:
	return d.item == what(data) and d.count == how_many(data)


## The tick of day `day` it lands at (-1: none that night). A world without one up to night BY_NIGHT has one that night: in most of those a whole night had
## nothing new in it. From the seed and the night alone, so it is the same each time it is asked, on every machine and in a world opened again.
static func tick_of(world_seed: int, night: int) -> int:
	var t: int = _drawn(world_seed, night)
	if t >= 0 or night != BY_NIGHT or range(1, BY_NIGHT).any(func(before: int) -> bool: return _drawn(world_seed, before) >= 0):
		return t
	return _clear(world_seed, night)


## That of a night by the draw.
static func _drawn(world_seed: int, night: int) -> int:
	if int(Weather.chance(world_seed, night, 0, "star") * 100.0) >= CHANCE:
		return -1
	var t: int = _when(Weather.chance(world_seed, night, 1, "star"))
	return t if _is_clear(world_seed, night, t) else -1  # nobody sees it through the clouds


## The first clear moment of night `night` one may land at, from the one drawn for it on, and round again from the first (-1: clouds all along).
static func _clear(world_seed: int, night: int) -> int:
	var from: float = Weather.chance(world_seed, night, 1, "star")
	for i: int in LOOKS:
		var t: int = _when(fposmod(from + i / float(LOOKS), 1.0))
		if _is_clear(world_seed, night, t):
			return t
	return -1


static func _when(share: float) -> int:
	return Config.DAY_TICKS + int(Config.NIGHT_TICKS * lerpf(WHEN.x, WHEN.y, share))


static func _is_clear(world_seed: int, night: int, t: int) -> bool:
	var w: Weather = Weather.at(world_seed, night, t)
	return w.rain <= 0.0 and w.fog <= 0.0


## Where it lands: a free tile of grass out in the dark, that one can walk to ((-1, -1): there is none).
static func spot(data: WorldData, night: int) -> Vector2i:
	if not data.altar_rect.has_area():
		return Vector2i(-1, -1)
	var zone: SafeZone = SafeZone.for_world(data)
	var altar: Vector2i = data.altar_rect.get_center()
	var least: float = zone.radius / Config.TILE + FROM_LIGHT
	var walk: PackedByteArray = []
	for i: int in TRIES:
		var a: float = Weather.chance(data.world_seed, night, i, "angle") * TAU
		var far: float = lerpf(least, FARTHEST, Weather.chance(data.world_seed, night, i, "far"))
		var c: Vector2i = altar + Vector2i((Vector2.from_angle(a) * far).round())
		if not is_open(data, c):
			continue
		if walk.is_empty():
			walk = walkable(data, altar + Vector2i(0, data.altar_rect.size.y))
		if walk[c.y * data.size.x + c.x] == 1:
			return c
	return Vector2i(-1, -1)


## Whether one may land on tile `c`: free grass, clean, not by the map's edge.
static func is_open(data: WorldData, c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, data.size).grow(-FROM_EDGE).has_point(c) and DecorView.free_grass(data, c) and not Purify.is_corrupted(data, c)


## How many crystals.
static func many(world_seed: int, night: int) -> int:
	return CRYSTALS.x + int(Weather.chance(world_seed, night, 2, "star") * (CRYSTALS.y - CRYSTALS.x + 0.999))


static func crystal(world_seed: int, night: int) -> StringName:
	return Element.CRYSTALS[mini(int(Weather.chance(world_seed, night, 3, "star") * Element.CRYSTALS.size()), Element.CRYSTALS.size() - 1)]


## The tiles one can walk to from `start`, a shut door no bar: 1 each.
static func walkable(data: WorldData, start: Vector2i) -> PackedByteArray:
	var grid: PackedByteArray = data.blocked_grid()
	var walls: PackedByteArray = data.layers[WorldData.Layer.WALL]
	var w: int = data.size.x
	var seen: PackedByteArray = []
	seen.resize(grid.size())
	var next: PackedInt32Array = [start.y * w + start.x]
	seen[next[0]] = 1
	var k: int = 0
	while k < next.size():
		var i: int = next[k]
		k += 1
		var x: int = i % w
		for n: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w] as Array[int]:
			if n >= 0 and n < grid.size() and seen[n] == 0 and (grid[n] == 0 or walls[n] & Walls.KIND_MASK == Walls.KIND_DOOR
					or n >= w and walls[n] == 0 and walls[n - w] & Walls.KIND_MASK == Walls.KIND_DOOR):
				seen[n] = 1
				next.append(n)
	return seen
