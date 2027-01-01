class_name LostHare
extends RefCounted
## A hare that ran down into the first dungeon (docs/design/life-first.md 1, ○). From day FROM_DAY on it sits in a room on the way to the leader; once he is
## beaten and the second entrance is open, on the way to the saint in the second instead, from day FROM_DAY_WON on (map_of: who won goes down the first no
## more), but where it was left behind it waits. Whom it was
## stroked by (F) it comes after, by the very way he walks but slower: he can clear the way for it first, or slip past the foes and wait for it. While a foe is
## after him it cowers where it is; where it lost him it waits till he is back: he walked on, he fell, he went up without it (till the game is closed: then it
## is back in its room). Who goes up the stairs with it behind him has it live in the village from then on, by the farmer's garden. So whoever plays has a beast in the village once: the rare ones only an archer
## brings (● game-concept §4; this is no capture: no snare, no rare kind, nothing in the collection).
## Pictures only, like the village's beasts (VillageBeasts): no foe, blow or rule of the fight knows of it, and it is in nobody's way. Saved is only that it lives
## in the village: a number by its name (KEY) among the villagers' favours (WorldProgress.tales; the file keeps names it does not know). In a session there is none
## below; the one in the village is there for all, a guest told of it by the host (NetProtocol.WORLD_HARE), and hops about on each machine by itself.
## The caller (Main.step_hare) steps it once a tick on the map that is shown (below, at_home).

const KEY: StringName = &"hare"
const KIND: StringName = &"hare"
## PROVISIONAL (○, by eye), all of these. From which day on it is there (an hour in: 15 minutes a day); how fast it goes (px a second; he walks at
## Config.WALK_SPEED), how near it comes up to him (px: farther than F strokes from, VillageBeasts.STROKE_PX), how much of his way it may be behind before it
## waits, from how near it sees him again (px).
const FROM_DAY: int = 5
const FROM_DAY_WON: int = 4
const SPEED: float = 48.0
const HEEL_PX: float = 1.75 * Config.TILE
const LOST_PX: float = 8.0 * Config.TILE
const SEES_PX: float = 5.0 * Config.TILE
## How long it cowers after the last foe was after him, and how long it looks at who strokes it before it sets out (ticks).
const CALM_TICKS: int = 60
const MINDS_TICKS: int = 45
## In the village: how fast it hops about and runs (px a second), how far from its den it goes (tiles), how long it sits between (ticks: least, most), and
## from how far off he no longer sees it run home from the stairs (px).
const HOP_SPEED: float = 30.0
const RUN_SPEED: float = 90.0
const ROAMS: int = 2
const SITS_TICKS: Vector2i = Vector2i(6 * 60, 16 * 60)
const GONE_PX: float = 16.0 * Config.TILE
## The room: how much longer the way to the leader is by it at the most, if there is one so near, and how far down that way it had better be (share of it).
const DETOUR: int = 6
const DOWN: float = 0.6
## IMPL: how far apart his steps are kept (px), half the width its feet need where it looks for a way and where it is on one (so that no corner of it
## counts as shut), how finely that is looked at, how often it looks for a shorter way (ticks) and how far (px).
const CRUMB_PX: float = 6.0
const HALF_PX: float = 4.0
const TIGHT_PX: float = 1.0
const STEP_PX: float = 2.0
const LOOK_TICKS: int = 6
const CUT_PX: float = 6.0 * Config.TILE
const DEN_TILES: int = 8
const ROOMY_TILES: float = 2.0
const FROM_SHOP: int = 2
const LAP_STOPS: int = 10
const LAP_PX: Array[float] = [20.0, 13.0]
## IMPL: a number for its picture (CreatureSim.id) with which it stands still while the pictures' clock does (CreatureView.IDLE_PLAY).
const ID: int = 26 * 2300

## SITS: in its room, or by its den. COMES: after him. COWERS: it will come once no foe is after him. WAITS: where it lost him.
enum Does { SITS, COMES, COWERS, WAITS }

var me: VillageBeasts.Beast
var does: Does = Does.SITS
## Where it sits while it goes after nobody (px; INF: nowhere), on which map.
var seat: Vector2 = Vector2.INF
var _data: WorldData
## Where it waits in the dungeon that was shown last (INF: in its room), and that dungeon.
var _left: Vector2 = Vector2.INF
var _left_in: WorldData
var _at: Vector2 = Vector2.INF
var _facing: int = RigData.Dir.SOUTH
## The way he went that it has yet to go; in the village the way it runs now.
var _trail: PackedVector2Array = []
var _fast: bool = false
var _calm: int = 0
var _minds: int = 0
var _sits: int = 0
## The day it was last stroked in the village, and that it is to run round him once.
var _glad_day: int = -1
var _glad: bool = false
var _clock: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static var _rooms: Dictionary[Vector4i, Rect2i] = {}


## Whether it lives in the village of the world `p` is the progress of.
static func lives(p: WorldProgress) -> bool:
	return p != null and p.tale(KEY) > 0


## The dungeon it runs down into in the world with progress `p`.
static func map_of(p: WorldProgress) -> int:
	return Config.MAP_DUNGEON2 if p != null and p.boss_defeated and p.altar_tier >= Config.ENTRANCE2_TIER else Config.MAP_DUNGEON


## Whether it has by now, and nobody brought it back yet.
static func gone(p: WorldProgress) -> bool:
	return p != null and not lives(p) and p.day >= (FROM_DAY_WON if map_of(p) == Config.MAP_DUNGEON2 else FROM_DAY)


## The dungeon it is in: where it comes after him or was left (he was told that it waits there), else map_of.
func below_in(p: WorldProgress) -> int:
	if is_out() and _data != null and _data.map_id != Config.MAP_SURFACE:
		return _data.map_id
	return _left_in.map_id if _left.is_finite() and _left_in != null and _left_in.progress == p else map_of(p)


## The floor of dungeon `map`'s room it sits in (no area: `size` is not that dungeon's): of those that nothing else happens in (QuietRooms; there are one
## to three) one the boss does not see into from his place, who would wake as one walks in, if there is such a one, and rather one the way from the
## arrival to him goes through or hardly leaves, about DOWN down it.
static func room(world_seed: int, size: Vector2i, map: int = Config.MAP_DUNGEON) -> Rect2i:
	var key: Vector4i = Vector4i(world_seed, size.x, size.y, map)
	if not _rooms.has(key):
		if _rooms.keys().any(func(k: Vector4i) -> bool: return k.x != world_seed):
			_rooms.clear()  # one world at a time
		_rooms[key] = _room(world_seed, size, map)
	return _rooms[key]


static func _room(world_seed: int, size: Vector2i, map: int) -> Rect2i:
	if DungeonSet.of(size).sizes[map] != size:
		return Rect2i()
	var built: Array = DungeonGen.as_made(world_seed, size, map)
	var data: WorldData = built[0]
	var gen: DungeonGen.Layout = built[1]
	var boss: Rect2i = gen.rooms[gen.boss_room] if gen.boss_room >= 0 else BossRoom.choose(data, gen, world_seed).room
	if not boss.has_area():
		return Rect2i()
	return room_in(data, gen, boss, QuietRooms.of(world_seed, size, map))


## The same of dungeon `data` as generated, its rooms picked so far (QuietRooms asks before the chapel has one near the arrival).
static func room_in(data: WorldData, gen: DungeonGen.Layout, boss: Rect2i, picks: QuietRooms.Picks) -> Rect2i:
	var him: Vector2i = BossRoom.walk_of(boss).get_center()
	var down: Dictionary[Vector2i, int] = _steps(data, picks.arrival)
	var up: Dictionary[Vector2i, int] = _steps(data, him)
	if not down.has(him):
		return Rect2i()
	var best: Rect2i = Rect2i()
	var least: float = INF
	for i: int in gen.rooms.size():
		var floor: Rect2i = BossRoom.walk_of(gen.rooms[i])
		if i in [gen.arrival_room, gen.shrine_room] or gen.rooms[i] == boss or floor == picks.chapel or picks.ambushes.has(floor) \
				or not picks.tombs.is_empty() and floor == picks.tombs[0]:
			continue
		var by: int = down[him] + 1000
		var deep: int = 0
		for y: int in range(floor.position.y, floor.end.y):
			for x: int in range(floor.position.x, floor.end.x):
				var c: Vector2i = Vector2i(x, y)
				if down.has(c) and up.has(c) and down[c] + up[c] < by:
					by = down[c] + up[c]
					deep = down[c]
		if by >= down[him] + 1000:
			continue
		var costs: float = maxf(by - down[him] - DETOUR, 0.0) * 10.0 + absf(deep - DOWN * down[him])
		if QuietRooms._boss_sees_into(data, data.map_id, boss, gen.rooms[i]):
			costs += 100000.0
		if costs < least:
			least = costs
			best = floor
	return best


## How many steps each tile of `data` (as generated) is from `start`.
static func _steps(data: WorldData, start: Vector2i) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {start: 0}
	var next: Array[Vector2i] = [start]
	var at: int = 0
	while at < next.size():
		var c: Vector2i = next[at]
		at += 1
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not out.has(n) and data.in_bounds(n) and not Arena.terrain_blocked(data, n):
				out[n] = out[c] + 1
				next.append(n)
	return out


## The tile of the room it sits on in the dungeon `data` as it is now ((-1, -1): none): the open one with open ones about it nearest to the room's middle.
static func nest(data: WorldData) -> Vector2i:
	var floor: Rect2i = room(data.world_seed, data.size, data.map_id)
	return _nearest(data, floor, Vector2(floor.get_center()), true) if floor.has_area() else Vector2i(-1, -1)


## The tile it lives on in the village of the surface `data` ((-1, -1): none): the open one nearest to the middle of the farmer's garden; where there is no
## village, to the ground before the altar. In the light or not: nothing is after it.
static func den(data: WorldData) -> Vector2i:
	var kind: int = Village.kind_of(data)
	var middle: Vector2 = Vector2(data.altar_rect.get_center()) + Vector2(3.0, 4.0)
	if kind != Village.Kind.NONE and not Village.layout(kind).soil.is_empty():
		middle = Vector2.ZERO
		for c: Vector2i in Village.layout(kind).soil:
			middle += Vector2(c + Village.origin_of(data)) / Village.layout(kind).soil.size()
	elif not data.altar_rect.has_area():
		return Vector2i(-1, -1)
	var about: Rect2i = Rect2i(Vector2i(middle.round()), Vector2i.ONE).grow(DEN_TILES)
	var roomy: Vector2i = _nearest(data, about, middle, true)  # where it can run round him, if that is not far
	var close: Vector2i = _nearest(data, about, middle, false)
	return roomy if roomy.x >= 0 and Vector2(roomy).distance_to(middle) <= Vector2(close).distance_to(middle) + ROOMY_TILES else close


static func _nearest(data: WorldData, area: Rect2i, middle: Vector2, wide: bool) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var least: float = INF
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var c: Vector2i = Vector2i(x, y)
			var far: float = (Vector2(c) - middle).length_squared()
			if far < least and _is_seat(data, c) and (not wide or DungeonGen.STEPS.all(func(d: Vector2i) -> bool: return _is_open(data, c + d))):
				least = far
				best = c
	return best


## Whether it may stay on tile `c`: open, nothing grows there or is tilled, no house hides it, and no other F is had there (the merchant's, the prayer's).
static func _is_seat(data: WorldData, c: Vector2i) -> bool:
	if not VillageBeasts._open(data, c) or Village.covered(data, c):
		return false
	if data.map_id != Config.MAP_SURFACE:
		return true
	for y: int in range(-FROM_SHOP, FROM_SHOP + 1):
		for x: int in range(-FROM_SHOP, FROM_SHOP + 1):
			if data.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(x, y)) == WorldData.PLACEABLE_MERCHANT:
				return false
	return not Prayer.in_circle(data, Villagers.feet(c))


static func _is_open(data: WorldData, c: Vector2i) -> bool:
	return data.in_bounds(c) and data.blocked_grid()[c.y * data.size.x + c.x] == 0


## Whether its feet get straight from `a` to `b` (px); `half`: how much room they need to each side.
static func _is_way(data: WorldData, a: Vector2, b: Vector2, half: float = HALF_PX) -> bool:
	var steps: int = maxi(ceili(a.distance_to(b) / STEP_PX), 1)
	for i: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / steps)
		if not _is_open(data, Aim.feet_cell(p - Vector2(half, 0.0))) or not _is_open(data, Aim.feet_cell(p + Vector2(half, 0.0))):
			return false
	return true


## One tick on the map `data` of the dungeon it is in (below_in), which is shown, its picture under `parent`; his feet at `feet` (INF: he is down); `foes`: one is after him.
## True as it falls behind and waits.
func below(parent: Node2D, data: WorldData, feet: Vector2, foes: bool) -> bool:
	_clock += 1
	var begins: bool = _begins(parent, data)
	if begins or does == Does.SITS and _clock % LOOK_TICKS == 0 and not (seat.is_finite() and _is_open(data, Aim.feet_cell(seat))):
		var c: Vector2i = nest(data)
		seat = Villagers.feet(c) if c.x >= 0 else Vector2.INF
		_at = seat
	return _after_him(data, feet, foes, begins)


## One tick of it where it sits or behind him, once it has its seat. `begins`: its picture is new.
func _after_him(data: WorldData, feet: Vector2, foes: bool, begins: bool = false) -> bool:
	if begins and seat.is_finite() and _left_in == data and _left.is_finite() and _is_open(data, Aim.feet_cell(_left)):
		_at = _left
		does = Does.WAITS
	if not seat.is_finite():
		_show(false, false, feet)
		return false
	_minds = maxi(_minds - 1, 0)
	_calm = CALM_TICKS if foes else maxi(_calm - 1, 0)
	if not feet.is_finite():
		if does != Does.SITS:
			does = Does.WAITS
		_trail.clear()
		_minds = 0
		_show(true, false, feet)
		return false
	var goes: bool = false
	var lost: bool = false
	if does == Does.WAITS:
		if _calm == 0 and _clock % LOOK_TICKS == 0 and _at.distance_to(feet) <= SEES_PX and _is_way(data, _at, feet, TIGHT_PX):
			does = Does.COMES
			_trail = [feet]
	elif does != Does.SITS:
		lost = not _keep_to(data, feet)
		if lost:
			does = Does.WAITS
			_trail.clear()
		else:
			does = Does.COWERS if _calm > 0 else Does.COMES
			goes = does == Does.COMES and _minds == 0 and _at.distance_to(feet) > HEEL_PX
	if goes:
		_go(_pace())
	elif does != Does.COWERS and _at.distance_to(feet) <= VillageBeasts.LOOK_PX or _minds > 0:
		_facing = RigData.facing_toward(_at, feet)
	_show(true, goes, feet)
	return lost


## Minds the way he goes, and a shorter one to where he is or was if there is one. False: it is too far behind, or the way is shut.
func _keep_to(data: WorldData, feet: Vector2) -> bool:
	var last: Vector2 = _trail[_trail.size() - 1]
	if last.distance_to(feet) >= CRUMB_PX:
		if last.distance_to(feet) > 2.0 * Config.TILE and not _is_way(data, last, feet):
			return false  # he did not walk there
		_trail.append(feet)
	if _clock % LOOK_TICKS == 0:
		var i: int = _trail.size() - 1
		while i > 0:
			if _at.distance_to(_trail[i]) <= CUT_PX and _is_way(data, _at, _trail[i]):
				_trail = _trail.slice(i)
				break
			i -= 4
		if not _is_way(data, _at, _trail[0], TIGHT_PX):
			return false
	var far: float = 0.0
	var from: Vector2 = _at
	for p: Vector2 in _trail:
		far += from.distance_to(p)
		from = p
	return far <= LOST_PX


## One tick along its way.
func _go(speed: float) -> void:
	var left: float = speed / Config.NET_TICK_RATE
	while left > 0.0 and not _trail.is_empty():
		var far: float = _at.distance_to(_trail[0])
		if far > 0.0:
			_facing = RigData.facing_toward(_at, _trail[0])
		_at = _at.move_toward(_trail[0], left)
		left -= far
		if far <= 0.0 or left >= 0.0:
			if _trail.size() == 1 and does != Does.SITS:
				return  # he stands there: the way goes on from it
			_trail.remove_at(0)


## He strokes it, on day `day`.
func stroke(day: int) -> void:
	_minds = MINDS_TICKS
	if _data == null or _data.map_id == Config.MAP_SURFACE:
		_glad = _glad_day != day
		_glad_day = day
	elif does in [Does.SITS, Does.WAITS]:
		does = Does.COMES
		_trail = [_at]


## Whether it comes after whom it is stroked by now: below, in its room or where it waits.
func would_come() -> bool:
	return _data != null and _data.map_id != Config.MAP_SURFACE and does in [Does.SITS, Does.WAITS]


## He takes the stairs: whether it goes with him, even if it still has some of his way to go (else it waits below). `feet`: his.
func goes_up(feet: Vector2) -> bool:
	return does == Does.COMES or does == Does.COWERS and _at.distance_to(feet) <= SEES_PX


## Whether it is out of its room.
func is_out() -> bool:
	return does != Does.SITS


## It lives in the village of the world `p` is the progress of, from now on.
static func settle(p: WorldProgress) -> void:
	p.tales[KEY] = 1
	p.revision += 1


## It has come up the stairs with him, to `feet` on the surface `data`: it runs home from there while he sees it.
func runs_home(parent: Node2D, data: WorldData, feet: Vector2) -> void:
	_begins(parent, data)
	_left = Vector2.INF  # it waits nowhere any more
	var c: Vector2i = den(data)
	seat = Villagers.feet(c) if c.x >= 0 else Vector2.INF
	_at = seat
	if not seat.is_finite():
		return
	var way: PackedVector2Array = _way(data, Aim.feet_cell(feet), c)
	if way.size() > 1:
		_at = way[0]
		_trail = way
		_fast = true
		_minds = MINDS_TICKS  # it looks round at him first


static func _way(data: WorldData, from: Vector2i, to: Vector2i) -> PackedVector2Array:
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, data.size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var blocked: PackedByteArray = data.blocked_grid()
	for i: int in blocked.size():
		if blocked[i] != 0:
			grid.set_point_solid(Vector2i(i % data.size.x, i / data.size.x))
	var out: PackedVector2Array = []
	for c: Vector2i in grid.get_id_path(from, to):
		out.append(Villagers.feet(c))
	return out


## One tick on the surface `data`, which is shown, where it lives; his feet at `feet` (INF: he is not there, or down).
func at_home(parent: Node2D, data: WorldData, feet: Vector2) -> void:
	_clock += 1
	_begins(parent, data)
	if not seat.is_finite() or _clock % VillageBeasts.LOOK_TICKS == 0 and not _is_seat(data, Aim.feet_cell(seat)):
		var c: Vector2i = den(data)
		seat = Villagers.feet(c) if c.x >= 0 else Vector2.INF
		_at = seat
		_trail.clear()
	if not seat.is_finite():
		_show(false, false, feet)
		return
	_minds = maxi(_minds - 1, 0)
	if _fast and _at.distance_to(feet if feet.is_finite() else _at) > GONE_PX:
		_trail.clear()  # out of his sight: it is there
		_fast = false
		_at = seat
	if _minds == 0 and _glad:
		_glad = false
		_trail = _lap(data, feet)
		_fast = not _trail.is_empty()
	if _minds == 0 and _trail.is_empty():
		_fast = false
		_sits -= 1
		if _sits <= 0:
			_sits = _rng.randi_range(SITS_TICKS.x, SITS_TICKS.y)
			_hop_about(data, feet)
	var goes: bool = _minds == 0 and not _trail.is_empty()
	if goes and _clock % LOOK_TICKS == 0 and not _is_way(data, _at, _trail[0], TIGHT_PX):
		_trail.clear()  # something was built in its way
		_at = seat
		goes = false
	if goes:
		_go(RUN_SPEED if _fast else HOP_SPEED)
	elif feet.is_finite() and _at.distance_to(feet) <= VillageBeasts.LOOK_PX:
		_facing = RigData.facing_toward(_at, feet)
	_show(true, goes, feet)


## A few hops to another tile by its den; not while he stands by it.
func _hop_about(data: WorldData, feet: Vector2) -> void:
	if feet.is_finite() and _at.distance_to(feet) <= VillageBeasts.LOOK_PX:
		return
	for i: int in 8:
		var c: Vector2i = Aim.feet_cell(seat) + Vector2i(_rng.randi_range(-ROAMS, ROAMS), _rng.randi_range(-ROAMS, ROAMS))
		var to: Vector2 = Villagers.feet(c)
		if to != _at and _is_seat(data, c) and _is_way(data, _at, to):
			_trail = [to]
			return


## Once round him at `feet` and back to where it is (empty: no room for it).
func _lap(data: WorldData, feet: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = []
	if not feet.is_finite() or feet.is_equal_approx(_at):
		return out
	for far: float in LAP_PX:
		var off: Vector2 = (_at - feet).normalized() * far
		var was: Vector2 = _at
		out.clear()
		for i: int in LAP_STOPS + 1:
			var to: Vector2 = feet + off.rotated(TAU * i / LAP_STOPS) if i < LAP_STOPS else _at
			if not _is_way(data, was, to):
				break
			out.append(to)
			was = to
		if out.size() > LAP_STOPS:
			return out
	return []


## Whether F from feet `from`, looking `toward`, strokes it (VillageBeasts.near).
func near(from: Vector2, toward: Vector2) -> bool:
	if me == null or not is_instance_valid(me.view) or me.shown < 1.0 or me.sim.walking:
		return false
	var way: Vector2 = _at - from
	return way.length() <= VillageBeasts.STROKE_PX and way.dot(toward) >= 0.0


## It is not on the map that is shown: gone from its picture, and where it waits, or in its room or by its den, when it is again.
func rest() -> void:
	if _data != null and _data.map_id != Config.MAP_SURFACE:
		_left = _at if is_out() else Vector2.INF
		_left_in = _data
	if me != null and is_instance_valid(me.view):
		me.view.queue_free()
	me = null
	_data = null
	seat = Vector2.INF
	_at = seat
	does = Does.SITS
	_trail.clear()
	_minds = 0
	_fast = false
	_glad = false
	_calm = 0


## A new picture on another map than before; whether it is.
func _begins(parent: Node2D, data: WorldData) -> bool:
	if me != null and is_instance_valid(me.view) and me.view.get_parent() == parent and _data == data:
		return false
	rest()
	_data = data
	_rng.seed = hash([data.world_seed, String(KEY)])
	me = VillageBeasts.Beast.new()
	me.sim = _body()
	me.sim.hp = me.sim.hp_max()
	me.kind = me.sim.kind
	me.view = CreatureView.new()
	me.view.name = &"Lost_%s" % me.kind
	me.view.visible = false
	me.tag = HeadName.new()
	me.view.add_child(me.tag)
	parent.add_child(me.view)
	return true


## What its picture shows, and how fast it comes after him (px a second).
func _body() -> CreatureSim:
	var c: CreatureSim = CreatureSim.new()
	c.kind = KIND
	c.id = ID
	return c


func _pace() -> float:
	return SPEED


func _show(there: bool, goes: bool, feet: Vector2) -> void:
	var p: VillageBeasts.Pose = null
	if there:
		p = VillageBeasts.Pose.new()
		p.pos = _at
		p.facing = _facing
		p.walking = goes
		p.flits = goes and (_fast or does != Does.SITS)  # so fast its walking feet would slide
		if does == Does.COWERS:
			p.pos.x += (_clock / 4) % 2  # it trembles
	VillageBeasts._show(me, p, 0 if does == Does.COWERS else _clock, feet)
	me.view.glow.visible = false
