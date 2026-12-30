class_name DeerHerd
extends RefCounted
## Six deer that cross the fields together (docs/design/life-first.md 6, ○). Every EVERY days from day FROM_DAY on they stand at one edge of the map at dawn, graze
## at GROUNDS more places on the way over it, and are gone by the dusk at the edge across. One that takes fright takes the others along, all the same way: into
## the altar's light no beast goes (Creatures.can_walk), so the light, the stream and the walls are what they are driven against.
##
## They are deer like any other (Creatures: its list, its pace, what a kill gives) but for `bound` (CreatureSim.of_herd: the saved bit that keeps a rare one in
## its zone keeps these together): they go about `at`, all of them having it for their home, they count for none of the deer the fields have (Creatures.alive_count),
## and nobody comes for one that is gone. So a world saved while they are there has them again, `at` being where they live.
##
## Who runs the world tells the day (`tell`: Main.step_creatures alone, SessionHost._step_creatures for a session). With a clock that stands still none come, and
## those of a loaded world go once nobody sees them.
## Its draws are its own, but for how long one stands (Creatures.spawn, _begin_idle: the creatures' stream), which no day before FROM_DAY hears of.

const KIND: StringName = &"deer"
## PROVISIONAL (○, by eye and by the measured hunts in the document), all of these: the first such day and how many days on the next; how many; at how many places
## between the two edges they graze; until when they may still come in (someone stood where they would have been seen to appear), when they set out for the edge
## they leave by, and from when on one that nobody sees is gone.
const FROM_DAY: int = 14
const EVERY: int = 7
const MANY: int = 6
const GROUNDS: int = 3
const ENTERS_BY: int = 60 * 60
const LAST_LEG: int = 500 * 60
const UNTIL: int = Config.DAY_TICKS - Config.DUSK_TICKS
## How fast they go from place to place and one that is behind (px a second), how far from the middle they graze, how far apart they go, how far off one hears
## another take fright, how far the first goes ahead of the others, how near one lets him come while it is out of breath (px).
const PACE: float = 22.0
const CATCH_UP: float = 36.0
const ROAM_PX: float = 52.0
const GAP_PX: float = 13.0
const HEARS_PX: float = 8.0 * Config.TILE
const LAG_PX: float = 110.0
const WARY_PX: float = 40.0
## How long they run from one who struck from farther off than they see anybody, or whom they trusted (ticks; else a deer's own `flee_ticks`): out of a bow's
## reach.
const LONG_RUN: int = 200
## Driven against something they stand for so long (ticks), then each breaks out where it is open for the farthest (px, at the most looked for), past him if
## need be, and minds nobody for a while (ticks). How near two of them stand (px), and how fast one makes room (px a tick).
const SHUT_TICKS: int = 50
const BREAK_PX: float = 9.0 * Config.TILE
const BREAK_TICKS: int = 45
const ROOM_PX: float = 12.0
const ROOM_STEP: float = 0.6
const STANDS_TICKS: Vector2i = Vector2i(120, 420)
## IMPL: how far from the map's edge they come in and leave (tiles: least, most), how many places are tried there, how far about a place on the way a meadow is
## looked for (tiles), how far from the light and how near the village the way goes only if it must (tiles), what a tile costs there and beside a wall.
const EDGE: Vector2i = Vector2i(3, 9)
const TRIES: int = 24
## IMPL: spots looked at along one edge: enough that who waits for them there seldom sends them round to another.
const EDGE_TRIES: int = 96
## How far along that edge, of the whole of it: also past what one sees from the altar, which on the new map is all of the north edge's middle.
const ALONG: Vector2 = Vector2(0.1, 0.9)
const MEADOW: int = 7
const SHY: int = 5
const DEAR: float = 6.0
const NARROW: float = 3.0
## IMPL: rows of tiles looked at in a tick, how often one that is off looks for its way (ticks), how fine a straight way is looked at (px), how far apart the steps
## of the first are kept (px), how long no second run is heard after one (ticks), how far off the point is that those who only heard run from (px).
const ROWS: int = 8
const LOOK_TICKS: int = 20
const FINE_PX: float = 4.0
const CRUMB_PX: float = 4.0
const HUSH_TICKS: int = 90
const AFAR: float = 1000.0
## The tries around the way one runs, half of them to the other side first: what is in their way parts them.
const TURNS_OTHER: Array[int] = [0, -1, 1, -2, 2]
const NOWHERE: Vector2i = Vector2i(-1, -1)
## The sides tried in turn, from the day's own (side_of): first the one across, which is neither the last time's nor the next's.
const ELSE_BY: Array[int] = [0, 2, 1, 3]


## Where they can go, a part of the map at a time: every tile that nothing blocks, clean, out of the light.
class Ground:
	extends RefCounted
	var data: WorldData
	var grid: AStarGrid2D = AStarGrid2D.new()
	var row: int = 0

	func _init(p_data: WorldData) -> void:
		data = p_data
		grid.region = Rect2i(Vector2i.ZERO, data.size)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()

	func done() -> bool:
		return row >= data.size.y

	func lay(rows: int) -> void:
		var blocked: PackedByteArray = data.blocked_grid()
		var foul: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
		var w: int = data.size.x
		var lit: float = (WorldProgress.radius_px(data) + 1.5 * Config.TILE) if data.altar_rect.has_area() else 0.0
		var light: Vector2 = data.altar_center_px()
		for y: int in range(row, mini(row + rows, data.size.y)):
			for x: int in w:
				var i: int = y * w + x
				var c: Vector2i = Vector2i(x, y)
				var off: float = Villagers.feet(c).distance_to(light) - lit if lit > 0.0 else INF
				if blocked[i] != 0 or foul[i] != 0 or off < 0.0:
					grid.set_point_solid(c)
				elif off < SHY * Config.TILE or Village.near(data, c, 1):
					grid.set_point_weight_scale(c, DEAR)
				elif x > 0 and blocked[i - 1] != 0 or x < w - 1 and blocked[i + 1] != 0 or y > 0 and blocked[i - w] != 0 or y < data.size.y - 1 and blocked[i + w] != 0:
					grid.set_point_weight_scale(c, NARROW)
		row += rows

	func open(c: Vector2i) -> bool:
		return grid.is_in_boundsv(c) and not grid.is_point_solid(c)

	func way(from: Vector2i, to: Vector2i) -> PackedVector2Array:
		var out: PackedVector2Array = []
		for off: Vector2i in Creatures.STEPS:
			if not open(from) and open(from + off):
				from += off
		if open(from) and open(to):
			for c: Vector2i in grid.get_id_path(from, to):
				out.append(Villagers.feet(c))
		return out

	## A tile with grass all round it.
	func meadow(c: Vector2i) -> bool:
		for y: int in range(-1, 2):
			for x: int in range(-1, 2):
				var n: Vector2i = c + Vector2i(x, y)
				if not open(n) or data.terrain_at(n) != Terrain.GRASS:
					return false
		return true


## The day and its tick, as the one who runs the world tells (day -1: nobody does).
var day: int = -1
var ticks: int = 0
## The middle of the herd (px; INF: there is none): the first of them while they walk.
var at: Vector2 = Vector2.INF
## Where they ran together since somebody last asked (px; INF: nowhere): one sound for all.
var ran: Vector2 = Vector2.INF

## He brought them their young one (LostFawn): none of them takes fright at who only walks, till a weapon is raised near them or one is hit. For this day.
var trusts: bool = false

var _ground: Ground
var _light: SafeZone  # what the ground was laid out by
var _way: PackedVector2Array = []
var _trail: PackedVector2Array = []
var _stops: Array[Vector2i] = []
var _goal: int = -1
var _came: int = -1
var _side_tries: int = 0
var _wait: int = 0
var _run_apart: bool = false
var _long: bool = false
var _quiet: int = 0
var _rank: Dictionary[int, int] = {}
## How long one has stood shut in, by its id, and how long it still breaks out (below 0).
var _shut: Dictionary[int, int] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func comes_on(on_day: int) -> bool:
	return on_day >= FROM_DAY and (on_day - FROM_DAY) % EVERY == 0


## The side they come in by on such a day (RigData.Dir's order: south, east, north, west), never the last time's.
static func side_of(world_seed: int, on_day: int) -> int:
	var h: int = hash([world_seed, "deer"])
	return posmod(h + (on_day - FROM_DAY) / EVERY * (1 if h % 2 == 0 else 3), 4)


## Which place they are to be at by tick `t` of the day: 0 where they came in, GROUNDS + 1 where they leave.
static func leg_at(t: int) -> int:
	return clampi(t * (GROUNDS + 1) / LAST_LEG, 0, GROUNDS + 1)


func tell(p_day: int, p_ticks: int) -> void:
	day = p_day
	ticks = p_ticks


## Whether they are on their way over, with some of the day left to go and see them.
func crosses() -> bool:
	return at.is_finite() and comes_on(day) and ticks < LAST_LEG


## Whether they are on their way from one place to the next.
func walks() -> bool:
	return not _way.is_empty()


## Where they leave the map (px; INF: not known).
func leaves_by() -> Vector2:
	return Villagers.feet(_stops[_stops.size() - 1]) if not _stops.is_empty() else Vector2.INF


## Of `awake` those a deer of theirs takes fright at.
func feared(awake: Array[Player]) -> Array[Player]:
	return awake.filter(func(p: Player) -> bool: return p.action_anim >= 0 and (not p.action_skill.is_empty() or Combat.attack_for(p.action_item) != null)) \
		if trusts else awake


static func members(h: Creatures) -> Array[CreatureSim]:
	return h.list.filter(func(c: CreatureSim) -> bool: return c.alive() and c.of_herd())


## One tick, after the creatures' own (`moved`: they took a step in it, Config.HERD_EMPTY_STRIDE).
func step(h: Creatures, players: Array[Player], moved: bool) -> void:
	_quiet = maxi(_quiet - 1, 0)
	var on: bool = comes_on(day)
	var mine: Array[CreatureSim] = members(h)
	if mine.is_empty():
		at = Vector2.INF
		trusts = false
		if on and h.spawning and _came != day and ticks < ENTERS_BY:
			_enter(h, players)
		return
	if not on or ticks >= UNTIL:
		for c: CreatureSim in mine:
			if not _seen(c.pos, players, h.data):
				h.list.erase(c)
		mine = members(h)
		if mine.is_empty():
			return
	if not at.is_finite():
		at = mine[0].home  # the world was loaded
		_came = day
		_stops.clear()
	if moved:
		_lead(h, mine, on)
		_make_room(h, mine)
	_rank.clear()
	for i: int in mine.size():
		_rank[mine[i].id] = i
		mine[i].home = at


## Whether a picture may show `spot`, or what is `more` px from it.
static func _seen(spot: Vector2, players: Array[Player], data: WorldData, more: float = Config.TILE) -> bool:
	return players.any(func(p: Player) -> bool: return _shows(data, p.sim_position, more).has_point(spot))


static func _shows(data: WorldData, feet: Vector2, more: float) -> Rect2:
	return PlayerCamera.widest(feet, Rect2(Vector2.ZERO, data.size * Config.TILE), MapCam.of(data).told()).grow(more)


# --- the way ---------------------------------------------------------------------------------------------------------------------------

## They come in where nobody sees it: by the day's side, by another if they would be seen there or have no way over from it.
func _enter(h: Creatures, players: Array[Player]) -> void:
	if not _is_laid(h.data):
		return
	_wait -= 1
	if _wait > 0:
		return
	var side: int = (side_of(h.data.world_seed, day) + ELSE_BY[_side_tries % 4]) % 4
	_side_tries += 1
	if _side_tries % 4 == 0:
		_wait = 60
	_rng.seed = hash([h.data.world_seed, day, side, "deer"])
	var from: Vector2i = _by_edge(h.data, side, func(c: Vector2i) -> bool: return not _seen(Villagers.feet(c), players, h.data, ROAM_PX + Config.TILE))
	if from == NOWHERE or not _set_out(h.data, from, side, 0):
		return
	at = Villagers.feet(from)
	_light = h.safe
	for i: int in MANY:
		var spot: Vector2 = _spot(h, null)
		var c: CreatureSim = h.spawn(KIND, spot)
		c.bound = true
		c.home = at
		c.facing = _rng.randi_range(0, 3)
	_came = day


## A meadow by the map's edge on side `side` that `good` says yes to.
func _by_edge(data: WorldData, side: int, good: Callable = Callable()) -> Vector2i:
	for n: int in EDGE_TRIES:
		var off: int = _rng.randi_range(EDGE.x, EDGE.y)
		var along: float = _rng.randf_range(ALONG.x, ALONG.y)
		var c: Vector2i
		match side:
			RigData.Dir.SOUTH:
				c = Vector2i(roundi(along * data.size.x), data.size.y - 1 - off)
			RigData.Dir.NORTH:
				c = Vector2i(roundi(along * data.size.x), off)
			RigData.Dir.EAST:
				c = Vector2i(data.size.x - 1 - off, roundi(along * data.size.y))
			_:
				c = Vector2i(off, roundi(along * data.size.y))
		if _ground.meadow(c) and (not good.is_valid() or good.call(c)):
			return c
	return NOWHERE


## Works out where they go from tile `from` on, being at the place `leg` of the day: over to the side across from `side`, or to another there is a way to.
func _set_out(data: WorldData, from: Vector2i, side: int, leg: int) -> bool:
	var home: Rect2 = _shows(data, data.altar_center_px(), Config.TILE + ROAM_PX) if data.altar_rect.has_area() else Rect2()
	for turn: int in [2, 1, 3]:
		var out: Vector2i = _by_edge(data, (side + turn) % 4, func(c: Vector2i) -> bool: return not home.has_point(Villagers.feet(c)))
		if out == NOWHERE:
			continue
		var way: Array[Vector2i] = _ground.grid.get_id_path(from, out)
		if way.is_empty():
			continue
		_stops.clear()
		_stops.resize(GROUNDS + 2)
		_stops.fill(from)
		var legs: int = GROUNDS + 1 - leg
		for i: int in range(1, legs):
			_stops[leg + i] = _meadow_by(way[way.size() * i / legs], from)
		_stops[GROUNDS + 1] = out
		_goal = leg
		_way.clear()
		_trail.clear()
		return true
	return false


## The meadow nearest to tile `c` that there is a way to from `from`; none near: `c`.
func _meadow_by(c: Vector2i, from: Vector2i) -> Vector2i:
	for far: int in MEADOW + 1:
		for y: int in range(-far, far + 1):
			for x: int in range(-far, far + 1):
				var n: Vector2i = c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == far and _ground.meadow(n) and not _ground.grid.get_id_path(from, n).is_empty():
					return n
	return c


func _is_laid(data: WorldData) -> bool:
	if _ground == null or _ground.data != data:
		_ground = Ground.new(data)
	if not _ground.done():
		_ground.lay(ROWS)
	return _ground.done()


## The middle of the herd goes on to the place of the hour. After a fright it is where the one in the midst of them stands, once they have all calmed down.
func _lead(h: Creatures, mine: Array[CreatureSim], on: bool) -> void:
	if not mine.all(func(c: CreatureSim) -> bool: return c.state in [CreatureSim.State.IDLE, CreatureSim.State.WANDER]):
		if not _run_apart:
			_run_apart = true
			_ground = null  # what was built meanwhile counts from here on
		_way.clear()
		return
	if h.safe != _light:  # the altar went up, or elsewhere
		_light = h.safe
		_ground = null
		_goal = -1
	if not _is_laid(h.data):
		return
	if _run_apart:
		_run_apart = false
		at = _midst(mine).pos
		_goal = -1
		_way.clear()
		_trail.clear()
	if not on:
		return
	var here: Vector2i = Aim.feet_cell(at)
	var leg: int = leg_at(ticks)
	if _stops.is_empty():
		_wait -= 1
		if _wait > 0:
			return
		if not _set_out(h.data, here, side_of(h.data.world_seed, day), leg):
			_wait = 60
			return
	if leg != _goal:
		_goal = leg
		_way = _ground.way(here, _stops[leg])
		_trail = [at]
		_ground = null  # by the next time what was built meanwhile counts
	if _way.is_empty() or mine.filter(func(c: CreatureSim) -> bool: return c.pos.distance_to(at) <= LAG_PX).size() * 2 < mine.size():
		return
	var left: float = PACE / Config.NET_TICK_RATE
	while left > 0.0 and not _way.is_empty():
		var far: float = at.distance_to(_way[0])
		at = at.move_toward(_way[0], left)
		left -= far
		if left >= 0.0:
			_way.remove_at(0)
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(at) >= CRUMB_PX:
		_trail.append(at)
		if _trail.size() * CRUMB_PX > (MANY + 2) * GAP_PX:
			_trail.remove_at(0)


## The one nearest to where they are on the whole.
static func _midst(mine: Array[CreatureSim]) -> CreatureSim:
	var middle: Vector2 = Vector2.ZERO
	for c: CreatureSim in mine:
		middle += c.pos / mine.size()
	var best: CreatureSim = mine[0]
	for c: CreatureSim in mine:
		if c.pos.distance_squared_to(middle) < best.pos.distance_squared_to(middle):
			best = c
	return best


# --- one of them -----------------------------------------------------------------------------------------------------------------------

## One tick of `c`, which nothing frightens (Creatures._step_one): along behind the first while they walk, else about the middle.
func move(h: Creatures, c: CreatureSim) -> void:
	if not at.is_finite():
		at = c.home
	if not _way.is_empty():
		var rank: int = _rank.get(c.id, 0)
		var place: Vector2 = _place(h, rank)
		if place.is_finite():
			_go(h, c, place)
		else:
			_stand(h, c)
		return
	if c.pos.distance_to(at) > ROAM_PX + Config.TILE:
		_go(h, c, at)
	elif c.state == CreatureSim.State.WANDER:
		if c.pos.distance_to(c.target) <= Config.CREATURE_ARRIVE_PX or c.target.distance_to(at) > ROAM_PX + 1.0 \
				or not h._walk(c, c.target - c.pos, c.num_f("walk_speed"), Creatures.WANDER_TURNS):
			_stand(h, c)
	elif c.state_ticks >= c.idle_ticks:
		c.target = _spot(h, c)
		h._set_state(c, CreatureSim.State.WANDER)


func _stand(h: Creatures, c: CreatureSim) -> void:
	if c.state != CreatureSim.State.IDLE:
		h._set_state(c, CreatureSim.State.IDLE)
		c.idle_ticks = _rng.randi_range(STANDS_TICKS.x, STANDS_TICKS.y)


## Where the one of rank `rank` goes, two abreast behind the first (INF: the first has not gone far enough yet).
func _place(h: Creatures, rank: int) -> Vector2:
	var i: int = _trail.size() - 1 - roundi((rank + 0.5) * GAP_PX / CRUMB_PX)
	if i < 1:
		return Vector2.INF
	var aside: Vector2 = (_trail[i] - _trail[i - 1]).normalized().orthogonal() * (7.0 if rank % 2 == 0 else -7.0)
	return _trail[i] + aside if _is_free(h, _trail[i] + aside) else _trail[i]


## A spot to graze at about the middle, none of the others' (`c`: whose; null: for a new one).
func _spot(h: Creatures, c: CreatureSim) -> Vector2:
	var others: Array[CreatureSim] = members(h)
	for n: int in TRIES:
		var spot: Vector2 = (at + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * ROAM_PX).round()
		if _is_free(h, spot) and _is_way(h, at if c == null else c.pos, spot) \
				and others.all(func(o: CreatureSim) -> bool: return o == c or minf(o.pos.distance_to(spot), o.target.distance_to(spot)) > GAP_PX):
			return spot
	return at if c == null else c.pos


## A step toward `to`: straight if it can, else round what is there.
func _go(h: Creatures, c: CreatureSim, to: Vector2) -> void:
	if c.pos.distance_to(to) <= Config.CREATURE_ARRIVE_PX:
		_stand(h, c)
		return
	if c.state != CreatureSim.State.WANDER:
		h._set_state(c, CreatureSim.State.WANDER)
		c.way_wait = 0
	c.target = to
	c.way_wait -= 1
	if c.way_wait < 0 or c.way_out.is_empty():
		c.way_wait = LOOK_TICKS
		c.way_out = [to]
		if not _is_way(h, c.pos, to) and _ground != null and _ground.done():
			var round_it: PackedVector2Array = _ground.way(Aim.feet_cell(c.pos), Aim.feet_cell(to))
			if round_it.size() > 1:
				if _is_way(h, c.pos, round_it[1]):
					round_it.remove_at(0)
				c.way_out = round_it
	elif c.way_out.size() == 1:
		c.way_out[0] = to
	var toward: Vector2i = Movement.along(c.way_out, c.pos)
	if toward != Vector2i.ZERO:
		h._walk(c, Vector2(toward), CATCH_UP if c.pos.distance_to(to) > 2.0 * Config.TILE else c.num_f("walk_speed"), Creatures.FLEE_TURNS)


## How long they run this time (ticks).
func run_ticks() -> int:
	var own: int = Config.CREATURES[KIND]["flee_ticks"]
	return LONG_RUN if _long else own


## One tick of `c` in flight (Creatures._step_one), `near`: whom it sees near it.
func flee(h: Creatures, c: CreatureSim, near: Player) -> void:
	var shut: int = _shut.get(c.id, 0)
	if near != null and shut >= 0:
		c.flee_from = near.sim_position
	var rank: int = _rank.get(c.id, 0)
	if h._step_flee(c, Creatures.FLEE_TURNS if rank % 2 == 0 else TURNS_OTHER):
		_shut[c.id] = mini(shut + 1, 0)
		return
	shut = maxi(shut, 0) + 1
	if shut >= SHUT_TICKS:
		c.flee_from = c.pos - _way_out(h, c, rank) * AFAR
		c.fled = Vector2i.ZERO
		c.moved = Vector2.ZERO
		c.state_ticks = 0
		shut = -BREAK_TICKS
	_shut[c.id] = shut


## The way that is open the farthest for `c`, the even ones looking round one way, the odd ones the other.
static func _way_out(h: Creatures, c: CreatureSim, rank: int) -> Vector2:
	var best: Vector2 = Vector2.DOWN
	var most: float = -1.0
	for i: int in Creatures.STEPS.size():
		var way: Vector2 = Vector2(Creatures.STEPS[(i if rank % 2 == 0 else -i) + (Creatures.STEPS.size() if rank % 2 != 0 and i > 0 else 0)]).normalized()
		var far: float = 0.0
		while far < BREAK_PX and _is_free(h, c.pos + way * (far + FINE_PX)):
			far += FINE_PX
		if far > most:
			most = far
			best = way
	return best


## No two of them stand on one spot, wherever they ran.
func _make_room(h: Creatures, mine: Array[CreatureSim]) -> void:
	for i: int in mine.size():
		for j: int in range(i + 1, mine.size()):
			var off: Vector2 = mine[j].pos - mine[i].pos
			if off.length() >= ROOM_PX or mine[j].stun_ticks > 0:
				continue
			var to: Vector2 = mine[j].pos + (off.normalized() if off.length() > 0.1 else Vector2.from_angle(TAU * j / mine.size())) * ROOM_STEP
			if _is_free(h, to):
				mine[j].pos = to


static func _is_free(h: Creatures, feet: Vector2) -> bool:
	return Movement.can_stand(h.data, feet) and h.can_walk(feet)


static func _is_way(h: Creatures, a: Vector2, b: Vector2) -> bool:
	var steps: int = maxi(ceili(a.distance_to(b) / FINE_PX), 1)
	for i: int in range(1, steps + 1):
		if not _is_free(h, a.lerp(b, float(i) / steps)):
			return false
	return true


## `c` bolted from `from` (Creatures.bolt): who is near it and not running yet runs too, the way that leads the herd from there.
func startle(h: Creatures, c: CreatureSim, from: Vector2) -> void:
	var trusted: bool = trusts
	trusts = false
	var mine: Array[CreatureSim] = members(h)
	_long = trusted or c.pos.distance_to(from) > c.num_f("alert_px") + Config.TILE
	var way: Vector2 = Vector2.ZERO
	for m: CreatureSim in mine:
		way += (m.pos - from) / mine.size()
	way = way.normalized() if way.length() > 1.0 else (c.pos - from).normalized()
	for m: CreatureSim in mine:
		if m == c or m.state == CreatureSim.State.FLEE or m.pos.distance_to(c.pos) > HEARS_PX:
			continue
		m.flee_from = m.pos - way * AFAR
		m.fled = Vector2i.ZERO
		m.moved = Vector2.ZERO
		h._set_state(m, CreatureSim.State.FLEE)
	if _quiet == 0:
		ran = c.pos
	_quiet = HUSH_TICKS
