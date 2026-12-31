class_name VillageBeasts
extends RefCounted
## The rare creatures an archer captured in this world live on in the altar's light, one of a kind (docs/design/life.md "요리와 사육"): each goes about
## by the light in its own way (class Beast, `roams`):
##   the lamp fox   strolls by day; from dusk to morning it stays by the altar with its tail's lamp up;
##   the silver stag   stands at the light's edge in the morning, strolls by day and is back there at dusk;
##   the ash owl   dozes by day with its eyes shut, wakes at dusk and flits about at night.
## They look at a player who comes near, and F strokes one that stands (FKey.Does.BEAST, `stroke`): it turns to him and what glows on it flares up, the owl
## wakes; and if he walks off then, it goes after him for a while, in the light, and home again (`_follow`). At night the fox runs out to the light's edge to meet this machine's player on his way home (`_greet`) and goes back with him.
## In the morning a stroked fox leads him to the light's edge instead, on the side of what the day has out there (`_lead`; FoxWay), looks that way and goes home.
## Stroked at dusk or by night, the owl flies to the light's edge on the side where tonight's star will come down, and looks that way till what it left is
## taken or the night is over (`_watch`; OwlWatch).
## Pictures only, like the villagers: nothing hits, snares or meets them, nothing is saved or sent. Who lives here
## is read from the world's collection and where they are from its seed, the day, the clock and the map, so a session's machines agree by themselves (but
## for whom the fox meets and who was stroked: each machine its own player's).
## The caller (Main.step_beasts) steps it once a tick.

const KINDS: Array[StringName] = [&"lamp_fox", &"silver_stag", &"ash_owl"]
## The collection's entry that brings each.
const ENTRIES: Dictionary[StringName, StringName] = {&"lamp_fox": &"take_lamp_fox", &"silver_stag": &"take_silver_stag", &"ash_owl": &"take_ash_owl"}
## PROVISIONAL (by eye), all of these. One stroll: out, on and home again, with rests (ticks; a day and night are a whole number of them). How long the stag
## stands at the light's edge in the morning. How far a stroll's stops lie apart (tiles). From how near a player is looked at.
const ROUND_TICKS: int = 45 * 60
const MORNING_TICKS: int = 90 * 60
const STEP_TILES: Vector2 = Vector2(2.0, 5.0)
const LOOK_PX: float = 3.5 * Config.TILE
## The fox's lamp by day beside its night's, and how fast the owl flits beside its flight in the wild.
const DAY_SHINE: float = 0.3
const FLIT: float = 0.6
const TRIES: int = 30
## PROVISIONAL (by eye), these and the greeting's and the flare's below: how long a stroked one minds him (ticks), and how near he must be (px).
const STROKE_TICKS: int = 100
const STROKE_PX: float = 24.0
## The fox's greeting: how long he was out of the light, from how far off its edge he is seen (px: so far that the fox is at the edge as he walks in),
## how fast it runs (px a second), how long it waits for him and goes up to him at the most, how long at the least from one search of the ways out to
## the next (ticks), how near he comes before they have
## met (px; as good as there: NEAR_ENOUGH) and how long it stands with him then, to be stroked (ticks), before it turns home with him.
const AWAY_TICKS: int = 20 * 60
const SEEN_PX: float = 14.0 * Config.TILE
const RUN_SPEED: float = 74.0
const WAIT_TICKS: int = 15 * 60
const SEARCH_TICKS: int = 2 * 60
const MET_PX: float = 2.0 * Config.TILE
const NEAR_ENOUGH: float = 0.5
const STANDS_TICKS: int = 100
## PROVISIONAL (by eye): how long a stroked one goes after him (ticks), at RUN_SPEED and no nearer than MET_PX (F strokes it from nearer: it is not in the
## way of another F). IMPL: ticks between two looks where he is.
const FOLLOW_TICKS: int = 20 * 60
const FOLLOW_LOOK_TICKS: int = 6
## PROVISIONAL (by eye), these: till when in the day a stroked fox leads him (ticks), how fast (px a second: slower than he walks), how far behind he may
## fall before it stops and looks round, how near he is when it goes on, how far off he has gone his own way (px), how long it waits for him and stands
## at the edge (ticks).
const LEAD_TICKS: int = 4 * 60 * 60
const LEAD_SPEED: float = 64.0
const BEHIND_PX: float = 3.5 * Config.TILE
const HEEL_PX: float = 2.0 * Config.TILE
const GONE_PX: float = 9.0 * Config.TILE
const LEAD_WAIT_TICKS: int = 8 * 60
const POINTS_TICKS: int = 15 * 60
## PROVISIONAL (by eye), these: from when in the day a stroked owl watches for the stars (ticks); where it looks round for one on a night that has none, before it
## turns to him again, and how long to each side (ticks; the last of those it minds him); how much farther a tile counts from which a tree or a wall before it hides it (px).
const WATCH_FROM: int = Config.DAY_TICKS - Config.DUSK_TICKS
const LOOKS_ROUND: Array[int] = [RigData.Dir.WEST, RigData.Dir.NORTH, RigData.Dir.EAST]
const LOOK_ROUND_TICKS: int = 18
const LOOK_BACK_TICKS: int = 15
const HIDDEN_COUNTS: float = 4.0 * Config.TILE
## IMPL: ticks between two looks for what there is to see.
const SIGHT_TICKS: int = 10
## A stroked one's glow lights the ground about it too (in the 3D view what glows is on or off): that light's reach (px) and strength at the most.
const FLARE_PX: int = 40
const FLARE: float = 0.7
## PROVISIONAL (by eye): how far from the altar the seats lie: the fox's (tiles), the owl's (share of the light), the stag's (tiles in from its edge); how
## many tiles two seats lie apart at the least; what a tile off that ring counts beside a tile off the seat's own side; how many of the eight ways a
## seat needs open to stroll from; from how near its name shows (share of a head name's reach).
const FOX_FAR: float = Config.PRAYER_CIRCLE_RADIUS_PX / Config.TILE + 0.8
const OWL_FAR: float = 0.72
const STAG_IN: float = 1.5
const SEATS_APART: int = 2
const RING_COUNTS: float = 10.0
const WAYS_OPEN: int = 3
const NAME_NEAR: float = 0.5
## IMPL: the idle sheet's frame with the owl's eyes shut; half the width its feet need beside a wall (px); a number for its pictures (CreatureSim.id).
const ASLEEP_FRAME: int = 5
const HALF_PX: float = 6.0
const FIRST_ID: int = 60000
## IMPL: ticks between two looks whether something was built where it is or goes.
const LOOK_TICKS: int = 30


## Where a beast is and what it does.
class Pose:
	extends RefCounted
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	var flits: bool = false
	var asleep: bool = false
	## How bright what glows on it is (0..1).
	var shine: float = 1.0


## One stroll: its stops (px; the first and the last are its seat) and the ticks (into the round) it leaves each and is at the next.
class Stroll:
	extends RefCounted
	var stops: PackedVector2Array = []
	var leaves: PackedInt32Array = []
	var arrives: PackedInt32Array = []


class Beast:
	extends RefCounted
	var kind: StringName = &""
	var view: CreatureView
	var tag: HeadName
	var sim: CreatureSim
	var shown: float = 0.0
	var seat: Vector2i = Vector2i(-1, -1)
	var stroll: Stroll
	var _round: int = -1  # the round `stroll` is for, and the light and the day it was made in
	var _day: int = -1
	var _zone: SafeZone = SafeZone.new()
	var _at: Vector2 = Vector2.INF  # where it is shown
	## Ticks it still minds who stroked it.
	var stroked: int = 0
	var flare: PointLight2D
	## The greeting: its way from its seat to the light's edge (empty: none under way), the stop it goes to and where it is on the way, whether it goes
	## home, the ticks it has waited.
	var run: PackedVector2Array = []
	var next: int = 0
	var greets_at: Vector2 = Vector2.ZERO
	var homeward: bool = false
	var waited: int = 0
	## He is in the light: it leaves its way and goes straight up to him.
	var to_him: bool = false
	var met: bool = false
	var stands: int = 0  # ticks it still stands with him
	## Ticks it still goes after who stroked it, the open way he went that it has yet to go, and whether it has set out.
	var follows: int = 0
	var trail: PackedVector2Array = []
	var led: bool = false
	## What it leads him to, by `run` (null: it leads nobody), whether it stands and waits for him, and whether that is over.
	var goal: FoxWay.Goal
	var holds: bool = false
	var done: bool = false
	## The owl: the day it was last stroked on at dusk or by night (-1: that is over), what it watches by `run` (px; INF: nothing) and what it sat down for,
	## and whether it looks round for a star that does not come.
	var asked: int = -1
	var sees: Vector2 = Vector2.INF
	var sits_for: Vector2 = Vector2.INF
	var looks_round: bool = false


## The sky's day, for a stroked fox to lead by and an owl to watch (-1: it stands still, and neither does), and what the owl sees by. In a session each machine
## has them do so for its own player: on the others' they stay where they were.
var lead_day: int = -1
var sky: OwlWatch = OwlWatch.new()
var beasts: Array[Beast] = []
var _away: int = 0  # ticks this machine's player has been out of the light (mind_away)
var _called: bool = false  # the fox ran out to him since he was last in the light or on another map: once is enough
var _ways: Dictionary[Vector2i, Vector2i] = {}  # reach, as last searched; for which seat, light and map (_ways_of), and at what _clock
var _ways_for: Array = []
var _ways_at: int = 0
var searches: int = 0  # how often they were searched (the tests')
var _clock: int = 0  # the pictures': it goes on while the day's stands (--time)


## Those the world's collection holds, in the order of KINDS.
static func living(c: Collection) -> Array[StringName]:
	var out: Array[StringName] = []
	if c != null:
		for k: StringName in KINDS:
			if c.has(ENTRIES[k]):
				out.append(k)
	return out


func clear() -> void:
	for b: Beast in beasts:
		if is_instance_valid(b.view):
			b.view.queue_free()
	beasts.clear()


## Once a tick: those of `data`'s collection under `parent` (the y-sorted entities), on day `day`, `ticks` into it. `player_feet`: this machine's player
## there (px; INF: none to look at). `into`: how far into its round a stroll is while the day's clock stands still (-1: by `ticks`). Returns who has come
## since the last step.
func step(parent: Node2D, data: WorldData, day: int, ticks: int, player_feet: Vector2 = Vector2.INF, into: int = -1) -> Array[StringName]:
	_clock += 1
	var came: Array[StringName] = []
	for k: StringName in living(data.collection):
		if not beasts.any(func(b: Beast) -> bool: return b.kind == k):
			beasts.append(_new_beast(k, parent))
			came.append(k)
	var zone: SafeZone = SafeZone.for_world(data)
	var lit: bool = zone.radius > 0.0  # else the altar is carried: they come back to its light
	if lit and beasts.any(func(b: Beast) -> bool: return _is_stale(b, data, zone, day, ticks)):
		var places: Array[Vector2i] = seats(data, zone)
		for b: Beast in beasts:  # all of them: one's new seat may be where another sat
			_plan(b, data, zone, day, ticks, places)
	for b: Beast in beasts:
		var p: Pose = pose(b.kind, b.seat, b.stroll, ticks, player_feet, into) if lit and b.seat.x >= 0 else null
		if b.run.is_empty():
			b.goal = null
		if p != null and b.kind == &"lamp_fox" and b.stroked == STROKE_TICKS and b.run.is_empty():
			_set_out(b, data, zone, ticks)
		var watches: bool = p != null and b.kind == &"ash_owl" and _watch(b, p, data, zone, ticks)
		if p == null:
			b.run.clear()
			b.follows = 0
		elif watches:
			b.follows = 0
		elif b.goal != null:
			_lead(b, p, data, zone, ticks, player_feet)
		elif b.follows > 0:
			_follow(b, p, data, zone, player_feet)
		elif b.kind == &"lamp_fox" or not b.run.is_empty():
			_greet(b, p, data, zone, ticks, player_feet)
		if p != null and not b.run.is_empty():
			p.asleep = false
		if p != null and b.stroked > 0:
			_mind(b, p, player_feet)
		b.flare.energy = FLARE * sin(PI * b.stroked / STROKE_TICKS) if p != null else 0.0
		b.flare.enabled = b.flare.energy > 0.0
		b.stroked = maxi(b.stroked - 1, 0)
		_show(b, p, _clock, player_feet)
	return came


## One tick of this machine's player's being away from `data`'s light, his feet at `feet` (INF: on another map), whether or not that map is shown: who is
## long away is greeted (_greet), once till he was in the light, or on another map, again.
func mind_away(data: WorldData, feet: Vector2) -> void:
	var back: bool = feet.is_finite() and SafeZone.for_world(data).is_in_safe_zone(feet)
	if back or not feet.is_finite():
		_called = false
	_away = 0 if back or _called else mini(_away + 1, AWAY_TICKS)


## The map is not shown: a greeting under way is over (its clock stands: else it would go on another day). An owl that watches sits there still.
func rest() -> void:
	for b: Beast in beasts:
		if not b.sees.is_finite():
			b.run.clear()
		b.follows = 0


## --test-greet: this machine's player counts as long away.
func put_test_away() -> void:
	_away = AWAY_TICKS


## Which beast F from feet `from` strokes, looking `toward` (ZERO: all round): the nearest one shown that stands within STROKE_PX (null: none).
func near(from: Vector2, toward: Vector2 = Vector2.ZERO) -> Beast:
	var best: Beast = null
	var least: float = STROKE_PX
	for b: Beast in beasts:
		if not is_instance_valid(b.view) or b.shown < 1.0 or b.sim.walking:
			continue
		var way: Vector2 = b.sim.pos - from
		if way.length() <= least and way.dot(toward) >= 0.0:
			least = way.length()
			best = b
	return best


func stroke(b: Beast) -> void:
	b.stroked = STROKE_TICKS
	if b.run.is_empty():  # else it came to meet him, and goes home with him as it is
		b.follows = FOLLOW_TICKS
		b.led = b.led and not b.trail.is_empty()
		b.trail = [b.sim.pos]
		b.greets_at = b.sim.pos


## Their names' tags, shown or not.
func tags() -> Array[HeadName]:
	var out: Array[HeadName] = []
	for b: Beast in beasts:
		out.append(b.tag)
	return out


## He is in a fight: who goes after him, or before, turns home.
func let_go() -> void:
	for b: Beast in beasts:
		b.follows = mini(b.follows, 1)
		b.done = true


## Stroked in the morning, the fox `b` leads him where the day has something, if it has: from where it stands to the free tile of the light nearest to that.
func _set_out(b: Beast, data: WorldData, zone: SafeZone, ticks: int) -> void:
	var goal: FoxWay.Goal = FoxWay.pick(data, lead_day, ticks) if lead_day >= 0 and ticks < LEAD_TICKS else null
	if goal == null:
		return
	var way: PackedVector2Array = _way_towards(b, data, zone, b.sim.pos, goal.at, true)
	if not way.is_empty():
		b.goal = goal
		_start(b, way)


## The way for `b` from `from` to the free tile of the light nearest to `at` (empty: none). `him`: a player goes behind it; without one it goes there to be
## seen, rather from a tile where nothing hides it.
func _way_towards(b: Beast, data: WorldData, zone: SafeZone, from: Vector2, at: Vector2, him: bool) -> PackedVector2Array:
	var back: Dictionary[Vector2i, Vector2i] = reach(data, zone, from)
	var taken: Dictionary[Vector2i, bool] = _taken(data, b)
	var to: Vector2i = Vector2i(-1, -1)
	var least: float = INF
	for c: Vector2i in back:
		if taken.has(c) or not is_free(data, zone, c):
			continue
		var far: float = Villagers.feet(c).distance_to(at) + (HIDDEN_COUNTS if not him and is_hidden(data, c) else 0.0)
		if far < least:
			least = far
			to = c
	return _straight(data, back, to, from, him) if to.x >= 0 else PackedVector2Array()


## Whether a tree or a wall that stands before tile `c` hides who sits there (a house: is_free).
static func is_hidden(data: WorldData, c: Vector2i) -> bool:
	for y: int in range(1, 4):
		for x: int in range(-1, 2):
			if Forest.is_tree(data, c + Vector2i(x, y)) or x == 0 and y < 3 and data.get_value(WorldData.Layer.WALL, c + Vector2i(x, y)) != 0:
				return true
	return false


## `b` sets out by `way`, from its first stop.
static func _start(b: Beast, way: PackedVector2Array) -> void:
	var from: Vector2 = way[0]
	b.run = way
	b.next = mini(1, b.run.size() - 1)
	b.greets_at = from
	b.follows = 0
	b.led = false
	b.trail.clear()
	b.homeward = false
	b.holds = false
	b.done = false
	b.to_him = false
	b.met = false
	b.stands = 0
	b.waited = 0


## The owl `b`, its pose `p`: stroked at dusk or by night, it flies to the light's edge towards what `sky` sees and sits there looking at it, whatever he does
## meanwhile; as that changes it goes round to the new side, and home when there is nothing more. Whether it watches.
func _watch(b: Beast, p: Pose, data: WorldData, zone: SafeZone, ticks: int) -> bool:
	var asks: bool = b.stroked == STROKE_TICKS
	if asks and lead_day >= 0 and ticks >= WATCH_FROM:
		b.asked = lead_day
	elif b.asked != lead_day:
		b.asked = -1
	var saw: bool = b.sees.is_finite()
	if b.asked < 0:
		b.sees = Vector2.INF
	elif asks or _clock % SIGHT_TICKS == 0:
		b.sees = sky.sight(data, b.asked, ticks)
	if asks:
		b.looks_round = b.asked >= 0 and ticks >= WATCH_FROM and not b.sees.is_finite()
	if not b.sees.is_finite():
		if saw and not b.run.is_empty():
			b.met = true
			_turn_home(b, data, zone, Villagers.feet(b.seat))
		return false
	var away: bool = not b.run.is_empty() and not b.homeward  # it is on its way there, or there
	var look: bool = asks or _clock % LOOK_TICKS == 0
	if look and (not away or not _is_open_way(data, b.run)) or away and b.sees != b.sits_for and not sky.is_thick(ticks):
		var way: PackedVector2Array = _way_towards(b, data, zone, b.greets_at if not b.run.is_empty() or b.led else p.pos, b.sees, false)
		away = not way.is_empty()
		if away:
			_start(b, way)
			b.sits_for = b.sees
	if not away:
		return false
	var from: Vector2 = b.greets_at
	if b.stroked == 0:  # it minds him first (_mind)
		b.greets_at = from.move_toward(b.run[b.next], RUN_SPEED / Config.NET_TICK_RATE)
	p.pos = b.greets_at
	p.walking = p.pos != from
	p.flits = p.walking
	p.facing = RigData.facing_toward(from, p.pos) if p.walking else RigData.facing_toward(p.pos, b.sees)
	if p.pos == b.run[b.next]:
		b.next = mini(b.next + 1, b.run.size() - 1)
	return true


## The fox before him, its pose `p`, on its way to the light's edge: it stops and looks round when he falls behind, and there it stands and looks where
## `b.goal` is. Then home: also when he goes his own way, comes to blows, or the thing is gone.
func _lead(b: Beast, p: Pose, data: WorldData, zone: SafeZone, ticks: int, feet: Vector2) -> void:
	var far: float = feet.distance_to(b.greets_at) if feet.is_finite() else INF
	if far > GONE_PX or ticks >= LEAD_TICKS or b.waited >= (POINTS_TICKS if b.greets_at == b.run[b.run.size() - 1] else LEAD_WAIT_TICKS) \
			or _clock % LOOK_TICKS == 0 and (not _is_open_way(data, b.run) or FoxWay.of(b.goal.kind, data, lead_day, ticks) == null):
		b.done = true
	p.pos = b.greets_at
	p.walking = false  # whatever its stroll has it do now
	p.flits = false
	if b.done:
		b.goal = null
		b.met = true
		b.to_him = false
		b.stands = 0
		b.waited = 0
		_turn_home(b, data, zone, Villagers.feet(b.seat))
		return
	if b.stroked > 0:
		return  # it minds him first (_mind)
	if b.greets_at == b.run[b.run.size() - 1]:
		b.waited += 1
		p.facing = RigData.facing_toward(p.pos, b.goal.look)
		return
	b.holds = far > (HEEL_PX if b.holds else BEHIND_PX)
	if b.holds:
		b.waited += 1
		p.facing = RigData.facing_toward(p.pos, feet)
		return
	b.waited = 0
	p.facing = RigData.facing_toward(b.greets_at, b.run[b.next])
	p.walking = true
	p.flits = true  # so fast its walking feet would slide
	b.greets_at = b.greets_at.move_toward(b.run[b.next], LEAD_SPEED / Config.NET_TICK_RATE)
	p.pos = b.greets_at
	if p.pos == b.run[b.next]:
		b.next = mini(b.next + 1, b.run.size() - 1)


## A stroked one goes after him, its pose `p`: by the way he went, wherever that is open to it (the light, no field, not the prayer's circle; where it is not
## it waits for him to come round), then home. He has not walked off by the time it minds him no more: nothing comes of it.
func _follow(b: Beast, p: Pose, data: WorldData, zone: SafeZone, feet: Vector2) -> void:
	b.follows -= 1
	if not b.led:  # as it goes about
		b.greets_at = p.pos
		b.trail = [p.pos]
	if not b.led and b.stroked == 0 or not feet.is_finite():
		b.follows = 0
	elif _clock % FOLLOW_LOOK_TICKS == 0 and zone.is_in_safe_zone(feet):
		if _is_leg(data, b.greets_at, feet):
			b.trail = [feet]
		elif _is_leg(data, b.trail[b.trail.size() - 1], feet):
			b.trail.append(feet)
	if b.follows > 0 and _clock % LOOK_TICKS == 0 and not is_way(data, b.greets_at, b.trail[0]):
		b.follows = 0  # something was built in its way
	if b.follows == 0:
		b.trail.clear()
		if b.led:
			b.led = false
			b.met = true
			b.to_him = false
			b.stands = 0
			b.waited = 0
			_turn_home(b, data, zone, Villagers.feet(b.seat))
			p.pos = b.greets_at if not b.run.is_empty() else p.pos
		return
	var was: Vector2 = b.greets_at
	if was.distance_to(feet) > MET_PX:
		b.greets_at = was.move_toward(b.trail[0], RUN_SPEED / Config.NET_TICK_RATE)
		if b.greets_at == b.trail[0] and b.trail.size() > 1:
			b.trail.remove_at(0)
	if b.greets_at != was:
		b.led = true
	if not b.led:
		return
	p.pos = b.greets_at
	p.asleep = false
	p.walking = p.pos != was
	p.flits = p.walking
	if p.walking:
		p.facing = RigData.facing_toward(was, p.pos)
	elif not feet.is_equal_approx(p.pos):
		p.facing = RigData.facing_toward(p.pos, feet)


## `p` of a stroked one: awake, turned to who stroked it, and what glows on it flares up and dies down.
static func _mind(b: Beast, p: Pose, near_feet: Vector2) -> void:
	p.asleep = false
	p.shine += 1.4 * sin(PI * b.stroked / STROKE_TICKS)
	var side: int = LOOKS_ROUND.size() - 1 - floori(float(b.stroked - 1 - LOOK_BACK_TICKS) / LOOK_ROUND_TICKS)
	if not p.walking and b.looks_round and side >= 0 and side < LOOKS_ROUND.size():
		p.facing = LOOKS_ROUND[side]
	elif not p.walking and near_feet.is_finite() and not near_feet.is_equal_approx(p.pos):
		p.facing = RigData.facing_toward(p.pos, near_feet)


## The fox by night, its pose `p` on its seat: who was long out of the light and comes near its edge is met there; once he is in the light it goes up to
## him, and then home with him. Once: he has to be long away again.
func _greet(b: Beast, p: Pose, data: WorldData, zone: SafeZone, ticks: int, feet: Vector2) -> void:
	var home: Vector2 = Villagers.feet(b.seat)
	if b.run.is_empty():
		if _away < AWAY_TICKS or not feet.is_finite() or DayClock.darkness_at(ticks) < 0.5 or feet.distance_to(zone.center) > zone.radius + SEEN_PX \
				or p.pos != home or _clock % 10 != 0:
			return
		b.run = _edge_way(data, zone, _ways_of(data, zone, home), home, feet, _taken(data, b))
		if b.run.is_empty():
			return
		_called = true
		_away = 0
		b.greets_at = home
		b.next = 1
		b.homeward = false
		b.to_him = false
		b.met = false
		b.stands = 0
		b.waited = 0
	if _clock % LOOK_TICKS == 0 and not b.to_him and b.stands == 0 and not _is_open_way(data, b.run):
		b.run.clear()  # something was built in its way
		if not b.homeward:
			_called = false  # another way may lead to him: looked for at once
			_away = AWAY_TICKS
			_ways_for.clear()
		return
	var here: bool = feet.is_finite() and zone.is_in_safe_zone(feet)
	if b.stands > 0:
		p.pos = b.greets_at
		if feet.is_finite() and not feet.is_equal_approx(p.pos):
			p.facing = RigData.facing_toward(p.pos, feet)
		b.stands -= 1 if b.stroked == 0 else 0
		if b.stands == 0:
			_turn_home(b, data, zone, home)
		return
	if not b.met and (here or b.to_him) and _clock % 10 == 0:
		var was_to_him: bool = b.to_him
		var far: float = feet.distance_to(b.greets_at) if here else INF
		b.met = far <= MET_PX + NEAR_ENOUGH
		b.to_him = here and not b.met and b.waited < WAIT_TICKS and _is_leg(data, b.greets_at, feet.move_toward(b.greets_at, MET_PX))
		if b.to_him:
			b.homeward = false
		elif b.met:
			b.stands = STANDS_TICKS
			p.pos = b.greets_at
			return
		elif was_to_him or not b.homeward and b.greets_at == b.run[b.run.size() - 1]:
			_turn_home(b, data, zone, home)  # no straight way to him: it may open on the way home
			if b.run.is_empty():
				return
	var was: Vector2 = b.greets_at
	var to: Vector2 = feet if b.to_him and feet.is_finite() else b.run[b.next]
	var by: float = RUN_SPEED * (0.6 if b.homeward else 1.0) / Config.NET_TICK_RATE
	if b.to_him:
		b.waited += 1
		by = clampf(was.distance_to(to) - MET_PX, 0.0, by)
	b.greets_at = was.move_toward(to, by)
	p.pos = b.greets_at
	p.walking = p.pos != was
	p.flits = p.walking and (not b.homeward or b.kind == &"ash_owl")  # which flies wherever it goes (pose)
	if p.walking:
		p.facing = RigData.facing_toward(was, to)
	elif not b.homeward and feet.is_finite() and not feet.is_equal_approx(p.pos):
		p.facing = RigData.facing_toward(p.pos, feet)
	if b.to_him:
		return
	if p.pos == to and b.next != (0 if b.homeward else b.run.size() - 1):
		b.next += -1 if b.homeward else 1
	elif not p.walking and b.homeward:
		b.run.clear()
	elif not p.walking:
		if feet.is_finite() and feet.distance_to(p.pos) <= MET_PX + NEAR_ENOUGH:
			b.met = true
			b.stands = STANDS_TICKS
			return
		if here or not feet.is_finite() or feet.distance_to(zone.center) > zone.radius + SEEN_PX or DayClock.darkness_at(ticks) < 0.5:
			b.waited += 1  # not while it sees him out there
		if b.waited >= WAIT_TICKS:
			b.homeward = true
			b.next = maxi(b.run.size() - 2, 0)


## Home from where it stands: by the way it came if it is still on it, else by the ways out (none from there: it fades and is on its seat).
func _turn_home(b: Beast, data: WorldData, zone: SafeZone, home: Vector2) -> void:
	b.homeward = true
	var c: Vector2i = Aim.feet_cell(b.greets_at)
	var back: Dictionary[Vector2i, Vector2i] = _ways_of(data, zone, home)
	if not back.has(c):
		b.run.clear()
		return
	b.run = _straight(data, back, c, home)
	b.run[b.run.size() - 1] = b.greets_at
	b.next = maxi(b.run.size() - 2, 0)


## The tiles it does not wait on: another beast's seat and round it, where a player appears.
func _taken(data: WorldData, of: Beast) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for f: Vector2 in WorldItems.reserved_feet(data):
		out[Aim.feet_cell(f)] = true
	for b: Beast in beasts:
		if b != of and b.seat.x >= 0:
			for y: int in range(1 - SEATS_APART, SEATS_APART):
				for x: int in range(1 - SEATS_APART, SEATS_APART):
					out[b.seat + Vector2i(x, y)] = true
	return out


## `reach`, searched anew only when the seat, the light or the map is another; the map is looked at every SEARCH_TICKS at the most.
func _ways_of(data: WorldData, zone: SafeZone, home: Vector2) -> Dictionary[Vector2i, Vector2i]:
	var light: Array = [home, zone.center, zone.radius]
	if _ways_for.slice(0, light.size()) != light or _clock - _ways_at >= SEARCH_TICKS:
		_ways_at = _clock
		var now: Array = light + [_ground(data, zone)]
		if now != _ways_for:
			_ways = reach(data, zone, home)
			_ways_for = now
			searches += 1
	return _ways


## What stands and grows in the light's box: another number when any of it changed (what is done farther out has no part in the ways).
static func _ground(data: WorldData, zone: SafeZone) -> int:
	var tiles: int = ceili(zone.radius / Config.TILE) + 2
	var box: Rect2i = Rect2i(Vector2i((zone.center / Config.TILE).floor()) - Vector2i.ONE * tiles, Vector2i.ONE * (2 * tiles + 1)).intersection(Rect2i(Vector2i.ZERO, data.size))
	var out: PackedByteArray = []
	for grid: PackedByteArray in [data.blocked_grid(), data.layers[WorldData.Layer.VEGETATION], data.layers[WorldData.Layer.FLOOR]] as Array[PackedByteArray]:
		for y: int in range(box.position.y, box.end.y):
			out.append_array(grid.slice(y * data.size.x + box.position.x, y * data.size.x + box.end.x))
	return hash(out)


## The tiles of the light one gets to from `home`, round houses and the prayer's circle: each with the one before it.
static func reach(data: WorldData, zone: SafeZone, home: Vector2) -> Dictionary[Vector2i, Vector2i]:
	var from: Vector2i = Aim.feet_cell(home)
	var back: Dictionary[Vector2i, Vector2i] = {from: from}
	var next: Array[Vector2i] = [from]
	var at: int = 0
	while at < next.size():
		var c: Vector2i = next[at]
		at += 1
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if not back.has(n) and zone.is_in_safe_zone(Villagers.feet(n)) and _open(data, n) and _is_leg(data, Villagers.feet(c), Villagers.feet(n)):
				back[n] = c
				next.append(n)
	return back


## The way from `home` to an open tile by the light's edge, the nearest to `feet`'s side one gets to (empty: none).
static func way_out(data: WorldData, zone: SafeZone, home: Vector2, feet: Vector2) -> PackedVector2Array:
	return _edge_way(data, zone, reach(data, zone, home), home, feet, {} as Dictionary[Vector2i, bool])


static func _edge_way(data: WorldData, zone: SafeZone, back: Dictionary[Vector2i, Vector2i], home: Vector2, feet: Vector2,
		taken: Dictionary[Vector2i, bool]) -> PackedVector2Array:
	var from: Vector2i = Aim.feet_cell(home)
	var side: float = (feet - zone.center).angle()
	for aside: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8, 1.1, -1.1] as Array[float]:
		for off: float in [0.6, 1.2, 1.8] as Array[float]:
			var c: Vector2i = Vector2i(((zone.center + Vector2.from_angle(side + aside) * (zone.radius - off * Config.TILE)) / Config.TILE).floor())
			if c != from and back.has(c) and not taken.has(c) and is_free(data, zone, c):
				return _straight(data, back, c, home)
	return []


## The way `back` leads from `to` to its start, the other way round, its first stop `home` and its corners cut wherever one can go straight (`him`: a player
## behind it too, who is broader than its feet).
static func _straight(data: WorldData, back: Dictionary[Vector2i, Vector2i], to: Vector2i, home: Vector2, him: bool = false) -> PackedVector2Array:
	var all: PackedVector2Array = [Villagers.feet(to)]
	var c: Vector2i = to
	while back[c] != c:
		c = back[c]
		all.append(Villagers.feet(c))
	all.reverse()
	all[0] = home
	var out: PackedVector2Array = [home]
	var i: int = 0
	while i < all.size() - 1:
		var j: int = i + 1
		while j + 1 < all.size() and _is_leg(data, all[i], all[j + 1]) and (not him or _takes_him(data, all[i], all[j + 1])):
			j += 1
		out.append(all[j])
		i = j
	return out


## Whether the straight way from `a` to `b` is open and clear of the prayer's circle.
static func _is_leg(data: WorldData, a: Vector2, b: Vector2) -> bool:
	var middle: Vector2 = data.altar_center_px()
	return Geometry2D.get_closest_point_to_segment(middle, a, b).distance_to(middle) > Config.PRAYER_CIRCLE_RADIUS_PX and is_way(data, a, b)


## Whether a player's feet fit all along the straight way from `a` to `b`.
static func _takes_him(data: WorldData, a: Vector2, b: Vector2) -> bool:
	var steps: int = maxi(ceili(a.distance_to(b) / 2.0), 1)
	for i: int in steps + 1:
		if not Movement.can_stand(data, a.lerp(b, float(i) / steps)):
			return false
	return true


static func _is_open_way(data: WorldData, stops: PackedVector2Array) -> bool:
	for i: int in range(1, stops.size()):
		if not is_way(data, stops[i - 1], stops[i]):
			return false
	return true


func _new_beast(k: StringName, parent: Node2D) -> Beast:
	var b: Beast = Beast.new()
	b.kind = k
	b.sim = CreatureSim.new()
	b.sim.kind = k
	b.sim.hp = b.sim.hp_max()
	b.sim.id = FIRST_ID + KINDS.find(k)
	b.view = CreatureView.new()
	b.view.name = StringName("Beast_%s" % k)
	b.view.visible = false
	b.tag = HeadName.new()
	b.view.add_child(b.tag)
	b.flare = TorchLight.make(FLARE_PX, 0.0, Vector2(0.0, -Config.TILE / 2.0))
	b.flare.name = &"Flare"
	b.flare.enabled = false
	b.view.add_child(b.flare)
	parent.add_child(b.view)
	return b


## Whether `b` needs a new seat and stroll: a round or a day begins, the light changed, or something was built where it is or goes.
static func _is_stale(b: Beast, data: WorldData, zone: SafeZone, day: int, ticks: int) -> bool:
	if b._round != ticks / ROUND_TICKS or b._day != day or b._zone.center != zone.center or b._zone.radius != zone.radius:
		return true
	return ticks % LOOK_TICKS == 0 and (b.seat.x < 0 or not is_free(data, zone, b.seat) or not _still_open(data, b.stroll))


## `b`'s seat, of `places` (seats), and its stroll of the round at `ticks`.
static func _plan(b: Beast, data: WorldData, zone: SafeZone, day: int, ticks: int, places: Array[Vector2i]) -> void:
	if b._zone.center != zone.center or b._zone.radius != zone.radius:
		b.run.clear()  # its edge is elsewhere now
		b.follows = 0
	b._round = ticks / ROUND_TICKS
	b._day = day
	b._zone = zone
	b.seat = places[KINDS.find(b.kind)]
	b.stroll = stroll_of(b.kind, data, zone, b.seat, day, b._round) if b.seat.x >= 0 and roams(b.kind, b._round) else null


## Whether `k` strolls (the owl: flits) in round `round_no` of a day.
static func roams(k: StringName, round_no: int) -> bool:
	var from: int = round_no * ROUND_TICKS
	var when: DayClock.Phase = DayClock.Phase.NIGHT if k == &"ash_owl" else DayClock.Phase.DAY
	return DayClock.phase_at(from) == when and DayClock.phase_at(from + ROUND_TICKS - 1) == when and (k != &"silver_stag" or from >= MORNING_TICKS)


## The tile each of KINDS has for its own in the light `zone` ((-1, -1): none free), whoever of them lives here: the fox's before the altar, the stag's at
## the light's edge, the owl's between. Each the free tile nearest to its place, rather along its ring round the altar than off it, with room to stroll
## from if there is one; never by another's, nor where a player appears, nor in the prayer's circle, where F is the prayer's.
static func seats(data: WorldData, zone: SafeZone) -> Array[Vector2i]:
	var kept: Dictionary[Vector2i, bool] = {}
	for f: Vector2 in WorldItems.reserved_feet(data):
		kept[Aim.feet_cell(f)] = true
	var free: Array[Vector2i] = []
	var from: Vector2i = Vector2i(((zone.center - Vector2.ONE * zone.radius) / Config.TILE).floor())
	var to: Vector2i = Vector2i(((zone.center + Vector2.ONE * zone.radius) / Config.TILE).floor())
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var c: Vector2i = Vector2i(x, y)
			if not kept.has(c) and not Prayer.in_circle(data, Villagers.feet(c)) and is_free(data, zone, c):
				free.append(c)
	var out: Array[Vector2i] = []
	for k: StringName in KINDS:
		out.append(_seat_of(k, data, zone, free, out))
	return out


static func _seat_of(k: StringName, data: WorldData, zone: SafeZone, free: Array[Vector2i], taken: Array[Vector2i]) -> Vector2i:
	var some: float = Weather.chance(data.world_seed, 0, KINDS.find(k), "beast")
	var way: float = lerpf(0.15, 0.85, some) * PI if k == &"lamp_fox" else some * TAU
	var far: float = far_of(k, zone)
	var want: Vector2 = zone.center + Vector2.from_angle(way) * far
	var costs: PackedFloat32Array = []
	for c: Vector2i in free:
		var at: Vector2 = Villagers.feet(c)
		var by_other: bool = taken.any(func(o: Vector2i) -> bool: return maxi(absi(o.x - c.x), absi(o.y - c.y)) < SEATS_APART)
		costs.append(INF if by_other else at.distance_to(want) + RING_COUNTS * absf(at.distance_to(zone.center) - far))
	var best: Vector2i = Vector2i(-1, -1)
	for n: int in TRIES:
		var least: int = -1
		for i: int in costs.size():
			if costs[i] < (costs[least] if least >= 0 else INF):
				least = i
		if least < 0:
			break
		if best.x < 0:
			best = free[least]
		if _has_room(data, zone, free[least]):
			return free[least]
		costs[least] = INF
	return best


## How far from the altar `k`'s seat is to lie (px).
static func far_of(k: StringName, zone: SafeZone) -> float:
	if k == &"lamp_fox":
		return FOX_FAR * Config.TILE
	return zone.radius - STAG_IN * Config.TILE if k == &"silver_stag" else zone.radius * OWL_FAR


## Whether one can stroll from tile `c`: open ways to more than one side.
static func _has_room(data: WorldData, zone: SafeZone, c: Vector2i) -> bool:
	var ways: int = 0
	for i: int in 8:
		var to: Vector2i = c + Vector2i((Vector2.from_angle(i * PI / 4.0) * STEP_TILES.x * 1.5).round())
		if is_free(data, zone, to) and is_way(data, Villagers.feet(c), Villagers.feet(to)):
			ways += 1
	return ways >= WAYS_OPEN


## Whether a beast may stand on tile `c`: in the light, nothing on it, no field, and not hidden behind a house or, in the river village, a crown.
static func is_free(data: WorldData, zone: SafeZone, c: Vector2i) -> bool:
	return data.in_bounds(c) and zone.is_in_safe_zone(Villagers.feet(c)) and _open(data, c) and not Village.covered(data, c) and not Village.hidden(data, c)


static func _open(data: WorldData, c: Vector2i) -> bool:
	if not data.in_bounds(c):
		return false
	var i: int = c.y * data.size.x + c.x
	return data.blocked_grid()[i] == 0 and data.terrain_at(c) != Terrain.SOIL and data.layers[WorldData.Layer.VEGETATION][i] == 0 \
		and data.layers[WorldData.Layer.WALL][i] == 0


## Whether the straight way from `a` to `b` (px) is open for its feet.
static func is_way(data: WorldData, a: Vector2, b: Vector2) -> bool:
	var steps: int = ceili(a.distance_to(b) / HALF_PX)
	for i: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / maxi(steps, 1))
		if not _open(data, Vector2i(((p - Vector2(HALF_PX, 0.0)) / Config.TILE).floor())) or not _open(data, Vector2i(((p + Vector2(HALF_PX, 0.0)) / Config.TILE).floor())):
			return false
	return true


static func _still_open(data: WorldData, s: Stroll) -> bool:
	if s != null:
		for i: int in range(1, s.stops.size()):
			if not is_way(data, s.stops[i - 1], s.stops[i]):
				return false
	return true


## Its stroll in round `round_no` of day `day`: from its seat by two stops and back (null: no room for one).
static func stroll_of(k: StringName, data: WorldData, zone: SafeZone, seat: Vector2i, day: int, round_no: int) -> Stroll:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, day, round_no, String(k)])
	var home: Vector2 = Villagers.feet(seat)
	var stops: PackedVector2Array = [home]
	for i: int in TRIES:
		var from: Vector2 = stops[stops.size() - 1]
		var to: Vector2 = from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(STEP_TILES.x, STEP_TILES.y) * Config.TILE
		var c: Vector2i = Vector2i((to / Config.TILE).floor())
		if not is_free(data, zone, c):
			continue
		to = Villagers.feet(c)
		if to.distance_to(home) < Config.TILE or not is_way(data, from, to) or stops.size() == 2 and not is_way(data, to, home):
			continue
		stops.append(to)
		if stops.size() == 3:
			break
	if stops.size() == 1:
		return null
	stops.append(home)
	var s: Stroll = Stroll.new()
	s.stops = stops
	var speed: float = _speed(k)
	var walks: int = 0
	for i: int in range(1, stops.size()):
		walks += ceili(stops[i - 1].distance_to(stops[i]) / speed)
	var rest: int = (ROUND_TICKS - walks) / stops.size()
	if rest < 0:
		return null
	var t: int = 0
	for i: int in range(1, stops.size()):
		t += rest
		s.leaves.append(t)
		t += ceili(stops[i - 1].distance_to(stops[i]) / speed)
		s.arrives.append(t)
	return s


## Px a tick.
static func _speed(k: StringName) -> float:
	var of: float = Config.CREATURES[k]["flee_speed" if k == &"ash_owl" else "walk_speed"]
	return of * (FLIT if k == &"ash_owl" else 1.0) / Config.NET_TICK_RATE


## What beast `k` of seat `seat` does `ticks` into the day, on stroll `s` (null: it stays), a player's feet at `near`. `into`: step's.
static func pose(k: StringName, seat: Vector2i, s: Stroll, ticks: int, near: Vector2 = Vector2.INF, into: int = -1) -> Pose:
	var p: Pose = Pose.new()
	p.pos = Villagers.feet(seat)
	var dark: float = DayClock.darkness_at(ticks)
	if k == &"lamp_fox":
		p.shine = lerpf(DAY_SHINE, 1.0, dark)
	elif k == &"ash_owl":
		p.asleep = dark <= 0.0
	if s != null:
		var t: int = (into if into >= 0 else ticks) % ROUND_TICKS
		for i: int in s.leaves.size():
			if t < s.leaves[i]:
				break
			var way: float = clampf(float(t - s.leaves[i]) / maxi(s.arrives[i] - s.leaves[i], 1), 0.0, 1.0)
			p.pos = s.stops[i].lerp(s.stops[i + 1], way)
			p.facing = RigData.facing_toward(s.stops[i], s.stops[i + 1])
			p.walking = way < 1.0
	p.flits = p.walking and k == &"ash_owl"
	if not p.walking and not p.asleep and near.is_finite() and near.distance_to(p.pos) <= LOOK_PX and not near.is_equal_approx(p.pos):
		p.facing = RigData.facing_toward(p.pos, near)
	return p


## Shows `b` as `p` has it (null: it is gone from here). Whoever is somewhere else at once fades out there and in here; nobody pops up.
## `clock`: the pictures'.
static func _show(b: Beast, p: Pose, clock: int, near: Vector2) -> void:
	var step_by: float = 1.0 / maxi(Config.VILLAGER_FADE_TICKS, 1)
	if p == null or b._at.is_finite() and b._at.distance_to(p.pos) > Config.TILE:
		b.shown = maxf(b.shown - step_by, 0.0)
		if b.shown <= 0.0:
			b._at = Vector2.INF
	else:
		b.shown = minf(b.shown + step_by, 1.0)
		b._at = p.pos
		b.sim.pos = p.pos
		b.sim.facing = p.facing
		b.sim.walking = p.walking
		b.sim.state = CreatureSim.State.FLEE if p.flits else (CreatureSim.State.WANDER if p.walking else CreatureSim.State.IDLE)
		b.sim.clock = 0 if p.asleep else clock
		b.view.show_sim(b.sim)
		if p.asleep:
			b.view.body.texture = CreatureView.IDLES[b.kind]
			b.view.body.region_rect = Rect2(CreatureView.region(b.kind, b.view.row, ASLEEP_FRAME))
		b.view.glow.visible = not p.asleep
		b.view.glow.modulate = Color(1.0, 1.0, 1.0, CreatureView.breath(b.sim.clock) * p.shine)
	b.view.visible = b.shown > 0.0
	b.view.modulate.a = b.shown
	if b.view.kind.is_empty():
		return  # never shown yet (the altar was carried when it came): its picture knows no kind, and has no height
	b.tag.position.y = float(b.view.bar_y() - UiText.LINE - HeadName.TOP_Y)
	b.tag.show_name(NamesKo.beast(b.kind), b.view.visible and near.is_finite() and near.distance_to(b.view.position) <= Config.HEAD_NAME_RANGE_PX * NAME_NEAR)
