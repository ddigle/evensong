class_name LampHelp
extends RefCounted
## The villagers go out to the lamps too (docs/design/life-days.md, ○): once all of the village's lamps were lit by hand on AFTER evenings (LampEvening), whoever
## lives there goes to one of them on each such evening from the next on, lights it if nobody did before, and goes on to the altar. One lamp each, and
## LEFT at least are nobody's: the village alone never lights them all. Not in the rain, nor with the altar off its place: then they go home, as ever.
## Worked out once as the evening begins, from the map, the day and the villagers' plans alone (Villagers): when each lamp burns goes by the clock, whatever
## this machine shows of them. How many evenings: a number by its name (KEY) among the villagers' favours (WorldProgress.tales, as LostHare's).
## In a session the host tells its guests that they go (`goes`, NetProtocol.WORLD_HELP); who goes to which lamp each machine works out alike, and that a lamp
## burns is the host's word there too (LampEvening).

const KEY: StringName = &"lamps"
## PROVISIONAL (AFTER and LEFT ○, the others by eye): the evenings it takes; the lamps left to the players; when the first sets out after the evening's begin,
## and how long after one the next; how long it stands there before its lamp burns, and after (ticks); how many tiles it goes at the most; how near its feet
## come to the lamp's (px).
const AFTER: int = 4
const LEFT: int = 2
const SETS_OUT: int = 60
const APART: int = 150
const REACHES_UP: int = 40
const LOOKS_AT_IT: int = 70
const MOST_TILES: int = 24
const BESIDE: Vector2 = Vector2(0.6, 1.5) * Config.TILE


## One villager's way to its lamp: it sets out at tick `from` along village cells `cells`, is there at `there`, the lamp burns at `at`, and it goes on at `until`.
class Errand:
	extends RefCounted
	var id: StringName = &""
	var lamp: int = -1
	var from: int = 0
	var there: int = 0
	var at: int = 0
	var until: int = 0
	var cells: Array[Vector2i] = []
	## The lamp's foot (village px).
	var foot: Vector2 = Vector2.ZERO


## All of them were lit today: one evening more.
static func count(p: WorldProgress) -> void:
	p.tales[KEY] = mini(p.tale(KEY) + 1, WorldProgress.TALE_MAX)


## Whether they go by today, as a session's host tells it (`p` its own): on the very evening that was the last it took they do not yet, and who comes to it late
## is not to see them out.
static func goes(p: WorldProgress) -> bool:
	return p != null and (p.tale(KEY) > AFTER or p.tale(KEY) == AFTER and not p.marked(WorldProgress.MARK_LAMPS))


## A guest's copy `p` of the progress, as the host said (`goes`).
static func follow(p: WorldProgress, going: bool) -> void:
	if going:
		p.tales[KEY] = AFTER
	else:
		p.tales.erase(KEY)


## Whether the villagers of surface `data` go out to the lamps on the evening of day `day`, that being one of LampEvening's.
static func comes(data: WorldData, day: int) -> bool:
	if data == null or data.progress == null or data.progress.tale(KEY) < AFTER or not Village.present(data):
		return false
	return at_home(data) and not Weather.rains(data.world_seed, day).any(func(r: Vector2i) -> bool: return r.x < LampEvening.UNTIL and r.y > LampEvening.FROM - Config.VILLAGER_STAGGER_TICKS)


## Whether the altar of `data` stands in its village's own place.
static func at_home(data: WorldData) -> bool:
	return data.altar_rect == Rect2i(Village.origin_of(data) + Village.layout_of(data).altar, Config.ALTAR_FOOTPRINT)


## Who goes to which of the village's lamps `posts` on the evening of day `day`, in the order they set out: each to the nearest that is nobody's yet.
static func errands(data: WorldData, day: int, posts: Array[LampEvening.Post]) -> Array[Errand]:
	var found: Array[Errand] = []
	if not comes(data, day):
		return found
	var l: Village.Layout = Village.layout_of(data)
	var origin: Vector2i = Village.origin_of(data)
	var free: Array[int] = []
	for i: int in posts.size():
		if posts[i].stands:
			free.append(i)
	var most: int = free.size() - LEFT
	for n: int in l.villagers.size():
		var entry: Dictionary = l.villagers[n]
		var id: StringName = StringName(str(entry["id"]))
		if found.size() >= most or not VillagerTalk.lives(data, id):
			continue
		var p: Villagers.Plan = Villagers.plan(entry, l.altar)
		Villagers.keep_dry(p, entry, Weather.rains(data.world_seed, day), n)
		var e: Errand = _errand(data, origin, p, posts, free, LampEvening.FROM + SETS_OUT + found.size() * APART)
		if e == null:
			continue
		# only if it is by the altar again before the dance, whether there is one today or not
		if Villagers.light(p, entry, e) > Feast.FROM:
			continue
		e.id = id
		free.erase(e.lamp)
		found.append(e)
	return found


## The way of plan `p` from where it is at tick `from` to the nearest of lamps `free` (null: none within MOST_TILES).
static func _errand(data: WorldData, origin: Vector2i, p: Villagers.Plan, posts: Array[LampEvening.Post], free: Array[int], from: int) -> Errand:
	var s: Villagers.Spot = p.at(from)
	if not s.outdoors:
		return null
	var first: Vector2i = Aim.feet_cell(s.pos)
	var before: Dictionary[Vector2i, Vector2i] = {first: first}
	var steps: Dictionary[Vector2i, int] = {first: 0}
	var open: Array[Vector2i] = [first]
	var blocked: PackedByteArray = data.blocked_grid()
	var k: int = 0
	while k < open.size():
		var c: Vector2i = open[k]
		k += 1
		for i: int in free:
			var foot: Vector2 = posts[i].foot - Vector2(origin * Config.TILE)
			var far: float = Villagers.feet(c).distance_to(foot)
			if far < BESIDE.x or far > BESIDE.y:
				continue
			var e: Errand = Errand.new()
			e.lamp = i
			e.from = from
			e.foot = foot
			while c != first:
				e.cells.push_front(c)
				c = before[c]
			e.cells.push_front(first)
			return e
		if steps[c] >= MOST_TILES:
			continue
		for d: Vector2i in DungeonGen.STEPS:
			var to: Vector2i = c + d
			var m: Vector2i = to + origin
			if before.has(to) or not data.in_bounds(m) or blocked[m.y * data.size.x + m.x] != 0:
				continue
			before[to] = c
			steps[to] = steps[c] + 1
			open.append(to)
	return null
