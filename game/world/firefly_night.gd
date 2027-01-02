class_name FireflyNight
extends RefCounted
## The night the fireflies lead him (docs/design/life-hours.md, ○): from day FROM_DAY on, on a clear night on which no heretics walk, they gather on the first
## open grass out of the light. Who comes near sends them on, in a string, to a second place and to a third; there they go round in a ring, and under them the mushrooms
## come up one by one, as in the ring of a morning in fog (WildGrowth.ring), which is how one comes to be. Once a world: a night he does not follow them to
## the end is none, and they come again on the next such night.
## The places follow from the seed, the day and the map. Only that it was followed is kept (WorldProgress.tales by KEY, as Belfry's: the file keeps names it does
## not know). How far they are is not: a game loaded that night has them at the first place again. Alone only: in a session nobody steps it (Main.step_day).

const KEY: StringName = &"fireflies"
## PROVISIONAL (○, docs/design/life-hours.md: the first half hour that has nothing new is days 23 and 24): the first day it may be. By count it is the 22nd for
## one world of four, for the middle one the 23rd, for seven of ten no later than the 24th.
const FROM_DAY: int = 22
## PROVISIONAL (by eye), all of these: from when in the night till when they are there (ticks of the day); how near he comes before they go on, and before they
## make the ring (px: he is to see it whole); how fast they fly (px a second; a player walks Config.WALK_SPEED), and how long after the first of them the
## last sets out (ticks); how long they go round before the first mushroom, how long after each the next comes, and how long they take to come and to go (ticks).
const AT: int = Config.DAY_TICKS + 5 * 60
const UNTIL: int = Config.DAY_TICKS + Config.NIGHT_TICKS - Config.DAWN_TICKS
const NEAR_PX: float = 3.0 * Config.TILE
const RING_NEAR_PX: float = 5.5 * Config.TILE
const SPEED: float = 105.0
const STRING_TICKS: int = 70
const SPIN_TICKS: int = 150
const EACH_TICKS: int = 24
const FADE_TICKS: int = 150
## PROVISIONAL (by eye): how far out of the light the first place may be (tiles, least and most: a village with houses all round has its grass farther off), how
## much farther from the altar each next one is, and by how much the way is bent (radians).
const FIRST_OUT: Vector2i = Vector2i(3, 20)
const NEXT_OUT: Vector2 = Vector2(9.0, 12.0)
const BEND: float = 0.25
## IMPL: how many ways out are tried (that with the nearest first place is taken; they are all tried in one tick), and how many tiles that bar the way (a tree, a
## stone) a stretch may have. Never water: he could not follow.
const TRIES: int = 300
const BARS: int = 2
const PLACES: int = 3

## The day it was stepped for, its places (empty: not tonight) and the one they are at, or on their way to.
var day: int = -1
var spots: Array[Vector2i] = []
var leg: int = 0
## The ticks of the day they set out to it (at the first place: came), began the ring, and went off (-1: not yet).
var since: int = -1
var ring_from: int = -1
var gone: int = -1
var _of: WorldData
var _tried: bool = false


## Whether the night of day `on_day` is free of what else there is to go out to, and clear while they are there. A pilgrim's may be one: he has told all his tales
## by then, and sits by the altar.
static func is_free(world_seed: int, on_day: int) -> bool:
	if Procession.comes(world_seed, on_day) or Snuffer.comes(world_seed, on_day) or StarShower.night_of(world_seed) == on_day:
		return false
	return not Weather.rains(world_seed, on_day).any(func(r: Vector2i) -> bool: return r.x < UNTIL and r.y > AT) and _has_no_fog(world_seed, on_day)


static func _has_no_fog(world_seed: int, on_day: int) -> bool:
	for t: int in range(AT, UNTIL, 300):
		if Weather.at(world_seed, on_day, t).fog > 0.0:
			return false
	return true


static func comes(data: WorldData, on_day: int) -> bool:
	return on_day >= FROM_DAY and data != null and data.map_id == Config.MAP_SURFACE and data.progress != null and data.progress.tale(KEY) == 0 \
		and is_free(data.world_seed, on_day)


## The three places of that night, the last one's the middle of the ring (empty: the map has none).
static func places(data: WorldData, on_day: int) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	if not data.altar_rect.has_area():
		return best
	var zone: SafeZone = SafeZone.for_world(data)
	var altar: Vector2i = data.altar_rect.get_center()
	var lit: int = ceili(zone.radius / Config.TILE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, on_day, Config.WILD_SALT, "fireflies"])
	var walk: PackedByteArray = []
	for i: int in TRIES:
		var a: float = rng.randf() * TAU
		var bend: float = BEND if rng.randf() < 0.5 else -BEND
		var to_mid: float = rng.randf_range(NEXT_OUT.x, NEXT_OUT.y)
		var to_last: float = to_mid + rng.randf_range(NEXT_OUT.x, NEXT_OUT.y)
		var off: int = lit + FIRST_OUT.x
		while off <= lit + FIRST_OUT.y and not FallingStar.is_open(data, _off(altar, a + bend, off)):
			off += 1
		var three: Array[Vector2i] = [_off(altar, a + bend, off), _off(altar, a - bend, off + to_mid), _off(altar, a, off + to_last)]
		if off > lit + FIRST_OUT.y or not best.is_empty() and Vector2(three[0] - altar).length() >= Vector2(best[0] - altar).length():
			continue
		if not three.all(func(c: Vector2i) -> bool: return FallingStar.is_open(data, c)) \
				or not WildGrowth.RING.all(func(by: Vector2i) -> bool: return WildGrowth.spot_ok(data, three[2] + by, Terrain.GRASS, zone)) \
				or not _is_way(data, three[0], three[1]) or not _is_way(data, three[1], three[2]):
			continue
		if walk.is_empty():
			walk = FallingStar.walkable(data, altar + Vector2i(0, data.altar_rect.size.y))
		if three.all(func(c: Vector2i) -> bool: return walk[c.y * data.size.x + c.x] == 1):
			best = three
	return best


static func _off(from: Vector2i, angle: float, tiles: float) -> Vector2i:
	return from + Vector2i((Vector2.from_angle(angle) * tiles).round())


## Whether who walks after them from `a` to `b` has to go round no more than a tree or two.
static func _is_way(data: WorldData, a: Vector2i, b: Vector2i) -> bool:
	var shut: PackedByteArray = data.blocked_grid()
	var bars: int = 0
	var was: Vector2i = a
	var steps: int = ceili(Vector2(b - a).length() * 2.0)
	for i: int in steps + 1:
		var c: Vector2i = Vector2i(Vector2(a).lerp(Vector2(b), i / float(maxi(steps, 1))).round())
		if c == was:
			continue
		was = c
		var by: int = shut[c.y * data.size.x + c.x]
		if by & WorldData.BLOCK_WATER != 0:
			return false
		bars += 1 if by != 0 else 0
	return bars <= BARS


## One tick of the night on surface `data`, its day `p_day` at `ticks`; `feet`: those up there. What comes up.
func step(data: WorldData, p_day: int, ticks: int, feet: Array[Vector2]) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if p_day != day or data != _of:
		rest()
		day = p_day
		_of = data
	if ticks < AT or data == null:
		return out
	if not _tried:
		if ticks >= UNTIL or not data.altar_rect.has_area():  # carried: they wait till it stands
			return out
		_tried = true
		spots = places(data, day) if comes(data, day) else ([] as Array[Vector2i])
		since = ticks
	if spots.is_empty() or gone >= 0:
		return out
	if ring_from >= 0:
		var n: int = ticks - ring_from - SPIN_TICKS
		var nth: int = n / EACH_TICKS
		if n < 0 or n % EACH_TICKS != 0:
			return out
		if nth >= WildGrowth.RING.size():
			gone = ticks
			data.progress.tales[KEY] = 1
			return out
		var c: Vector2i = spots[-1] + WildGrowth.RING[nth]
		if WildGrowth.spot_ok(data, c, Terrain.GRASS, SafeZone.for_world(data)):
			out.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, WildGrowth.ring_value(data, day)))
		return out
	if ticks >= UNTIL:
		gone = ticks
		return out
	var last: bool = leg == PLACES - 1  # at the first place they are all there first, at the others the last of the string
	var near: float = RING_NEAR_PX if last else NEAR_PX
	if ticks < since + fly_ticks() + (STRING_TICKS if leg > 0 else FADE_TICKS) or not feet.any(func(at: Vector2) -> bool: return at.distance_to(middle(leg)) <= near):
		return out
	if last:
		ring_from = ticks
	else:
		leg += 1
		since = ticks
	return out


## None tonight, as far as this machine is concerned (a session began, another world).
func rest() -> void:
	spots = []
	leg = 0
	since = -1
	ring_from = -1
	gone = -1
	_tried = false


## Whether they wait at the first place, and nobody has come yet.
func waits() -> bool:
	return not spots.is_empty() and leg == 0 and gone < 0


## Whether there is anything of them to see at `ticks`.
func is_seen(ticks: int) -> bool:
	return not spots.is_empty() and (gone < 0 or ticks < gone + FADE_TICKS)


## Place `n`'s middle (px).
func middle(n: int) -> Vector2:
	return (Vector2(spots[n]) + Vector2(0.5, 0.5)) * Config.TILE


## How long each of them flies to the place they are on their way to.
func fly_ticks() -> int:
	return 0 if leg == 0 else ceili(middle(leg - 1).distance_to(middle(leg)) / SPEED * Config.NET_TICK_RATE)
