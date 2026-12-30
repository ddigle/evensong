class_name LampEvening
extends RefCounted
## The evening the village's lamps are lit by hand (docs/design/life-first.md, ○): every seventh day (or the next after it that no pilgrim and no procession takes) they do not come on by themselves at dusk. Whoever lights
## them all before night (F beside each, FKey.Does.LAMP) has twice the herbs and mushrooms come up next morning (WildGrowth.edits). Those left out come on
## by themselves as the night begins: nothing is lost, and the night looks as ever.
## Which are lit is known to this game alone: one loaded at dusk has them all out again. Saved is only that they were all lit (WorldProgress.MARK_LAMPS).
## In a session it is the host's (NetSession.lamps, SessionHost._lamp): a guest asks for a lamp and is told which are still to be lit (`word`).
## Once they were all lit on enough evenings the villagers go to some of them too (LampHelp): theirs count as lit by hand.
## A lamp's number is its place in posts_of; the pictures (VillageView, Town3D) know it by that, and how bright it burns by `bright`.

## PROVISIONAL, all of these: the first such day and how many days on the next; from when till when (a quarter of the dusk is over: before that a lamp that
## burns can hardly be told from one that is out, and the dusk's own notes are read); from how near one is lit (px from its foot); how long after one the next
## comes on by itself (ticks).
const FROM_DAY: int = 6
const EVERY: int = 7
const FROM: int = Config.DAY_TICKS - Config.DUSK_TICKS * 3 / 4
const UNTIL: int = Config.DAY_TICKS
const REACH: float = 1.7 * Config.TILE
const SELF_GAP: int = 40
## IMPL: how far from the tick a villager lights a lamp at the host's word of it may come to be of that (ticks).
const HEARD_WITHIN: int = 60
## PROVISIONAL (by eye): one that is lit comes up within UP ticks to PEAK of its own light and goes back to that within SETTLE; with the last all of them burn
## higher once, by WHOLE for WHOLE_TICKS.
const UP: int = 24
const PEAK: float = 1.35
const SETTLE: int = 40
const WHOLE: float = 0.6
const WHOLE_TICKS: int = 90
## The river village's (its layout names none): their feet from the altar's middle (tiles), and the plot each comes with.
const RIVER_AT: Array[Vector2] = [Vector2(-5.35, -1.9), Vector2(4.95, -4.15), Vector2(3.9, 16.0), Vector2(9.9, -0.2), Vector2(-15.9, 3.1), Vector2(24.85, -1.0),
	Vector2(-11.6, -9.7), Vector2(16.0, -12.75), Vector2(-3.9, -12.9)]
const RIVER_PLOTS: Array[StringName] = [&"", &"", &"", &"lamps1", &"lamps1", &"lamps1", &"lamps2", &"lamps2", &"lamps2"]

## The evening as a session's host tells of it (`word`): a bit for each lamp still to be lit by hand, from COUNT_AT four bits for how many there were, and
## ALL_LIT: they were all lit today (MARK_LAMPS). `step` takes it as `told`; OWN: nobody tells, the evening is this machine's.
const MOST: int = 9
const COUNT_AT: int = MOST
const COUNT_MASK: int = 0x0F
const ALL_LIT: int = 1 << 13
const OWN: int = -1


## One of the village's lamps: its foot (px), and whether it stands yet.
class Post:
	extends RefCounted
	var foot: Vector2 = Vector2.ZERO
	var stands: bool = true

	func _init(p_foot: Vector2, p_stands: bool) -> void:
		foot = p_foot
		stands = p_stands


## This evening's: its lamps (none: no such evening now), the numbers of those that are out, of those nobody has lit by hand (by night they come on, and
## stay in this), and how many there were to light.
var posts: Array[Post] = []
var out: Array[int] = []
var waiting: Array[int] = []
var total: int = 0
## Those lit by hand that Main has not told of yet.
var fresh: Array[int] = []
## Where one was lit by hand and no picture has shown it yet (px; View3D).
var waves: Array[Vector2] = []
## The villagers who go out to them this evening, and by which of them a lamp was lit.
var errands: Array[LampHelp.Errand] = []
var by: Dictionary[int, StringName] = {}
var _day: int = -1
var _data: WorldData
var _clock: int = 0
var _late: bool = false  # night has begun: it is too late for F
var _lit_at: Dictionary[int, int] = {}
var _whole_at: int = -1


## Whether day `day` of world `world_seed` has one: every EVERY days from FROM_DAY on, or, where that is a pilgrim's or a procession's, the first day after it
## that is neither's (docs/design/life-days.md, ○): the dusk asks one thing of him. The next is counted from the seventh day, not from the one it was put off to.
static func due(world_seed: int, day: int) -> bool:
	if day < FROM_DAY or _is_taken(world_seed, day):
		return false
	for d: int in range(day - (day - FROM_DAY) % EVERY, day):
		if not _is_taken(world_seed, d):
			return false
	return true


static func _is_taken(world_seed: int, day: int) -> bool:
	return PilgrimRoad.comes(day) or Procession.comes(world_seed, day)


## The first such day from `day` on.
static func next(world_seed: int, day: int = FROM_DAY) -> int:
	while not due(world_seed, day):
		day += 1
	return day


## Whether day `day` of surface `data` has such an evening, and they were not all lit yet.
static func awaits(data: WorldData, day: int) -> bool:
	return data != null and due(data.world_seed, day) and data.progress != null and not data.progress.marked(WorldProgress.MARK_LAMPS) and not posts_of(data).is_empty()


## The lamps of `data`'s village (none: it has no such lamps).
static func posts_of(data: WorldData) -> Array[Post]:
	var found: Array[Post] = []
	if data == null or data.map_id != Config.MAP_SURFACE:
		return found
	var kind: int = Village.kind_of(data)
	var l: Village.Layout = Village.layout(kind)
	var from: Vector2 = Vector2(Village.origin_of(data) * Config.TILE)
	if kind == Village.Kind.RIVER:
		for i: int in RIVER_AT.size():
			found.append(Post.new(from + (l.land.middle + Vector2(0.5, 0.5) + RIVER_AT[i]) * Config.TILE, Village.raised(data, RIVER_PLOTS[i])))
		return found
	for e: Variant in l.lamps:
		var a: Array = e
		found.append(Post.new(from + Vector2(Village.num(a[0]), Village.num(a[1])), Village.raised(data, StringName(str(a[4])))))
	return found


func clear() -> void:
	posts.clear()
	out.clear()
	waiting.clear()
	total = 0
	errands.clear()
	by.clear()
	seen()
	_lit_at.clear()
	_whole_at = -1


## Those lit by now need no more telling, nor showing: they were told of, or nobody here was there to see.
func seen() -> void:
	fresh.clear()
	waves.clear()


## One tick: day `day` (-1: none that counts here) of surface `data` stands at `ticks`. `told`: a session's guest, what the host says of that day (`word`).
func step(data: WorldData, day: int, ticks: int, told: int = OWN) -> void:
	_clock += 1
	_late = ticks >= UNTIL
	if day != _day or data != _data or (ticks < FROM if told == OWN else told == 0):
		if not posts.is_empty():
			clear()
		_day = day
		_data = data
	var were: bool = not posts.is_empty()
	if told != OWN:
		_follow(told, ticks)
	elif not were and ticks >= FROM and not _late and awaits(data, day):
		posts = posts_of(data)
		_begin(range(posts.size()).filter(func(i: int) -> bool: return posts[i].stands))
		_send(ticks)
	if not _late:
		_help(ticks, told == OWN)
		return
	for n: int in mini((ticks - UNTIL) / SELF_GAP + 1, waiting.size()):
		if out.has(waiting[n]):
			out.erase(waiting[n])
			if were:  # else they burn since before this machine came to know of them
				_lit_at[waiting[n]] = _clock


## The evening begins here, `those` still to be lit.
func _begin(those: Array) -> void:
	waiting.assign(those)
	out.assign(those)
	total = maxi(total, out.size())
	print("EVENSONG_LAMPS day=%d out=%d of %d" % [_day, out.size(), total])


## The villagers set out (LampHelp). Of an evening taken up late, those whose lamps would burn by now lit them before anybody here looked.
func _send(ticks: int) -> void:
	errands = LampHelp.errands(_data, _day, posts)
	for e: LampHelp.Errand in errands:
		if e.at < ticks:
			waiting.erase(e.lamp)
			out.erase(e.lamp)
	if not errands.is_empty():
		print("EVENSONG_LAMPS villagers=%s" % [", ".join(errands.map(func(e: LampHelp.Errand) -> String: return "%s:%d@%d" % [e.id, e.lamp, e.at]))])


## Each villager's lamp as its time comes, if it is still out (`own`; a guest waits for the host's word). With the altar taken from its place they went home.
func _help(ticks: int, own: bool) -> void:
	if errands.is_empty():
		return
	if not LampHelp.at_home(_data):
		errands.clear()
		return
	if not own:
		return
	for e: LampHelp.Errand in errands:
		if e.at <= ticks and out.has(e.lamp):
			by[e.lamp] = e.id
			light(e.lamp)


## What the host says: which are still to be lit. Those that were lit before this machine heard of the evening are no news.
func _follow(told: int, ticks: int) -> void:
	if _data == null:
		return
	if (told & ALL_LIT) != 0 and _data.progress != null:
		_data.progress.mark(WorldProgress.MARK_LAMPS)  # the guest's copy: what the farmer and the next morning say goes by it
	if posts.is_empty() and (told >> COUNT_AT & COUNT_MASK) > 0:
		posts = posts_of(_data)
		total = told >> COUNT_AT & COUNT_MASK
		_begin(range(posts.size()).filter(func(i: int) -> bool: return (told & 1 << i) != 0))
		errands = LampHelp.errands(_data, _day, posts)
	for i: int in waiting.duplicate() as Array[int]:
		if (told & 1 << i) == 0:
			for e: LampHelp.Errand in errands:
				if e.lamp == i and absi(ticks - e.at) <= HEARD_WITHIN:
					by[i] = e.id
			_by_hand(i)


## The evening for a session's guests (0: none, and nothing was done today).
func word() -> int:
	var bits: int = total << COUNT_AT
	for i: int in waiting:
		bits |= 1 << i
	return bits | (ALL_LIT if _day >= 0 and _data != null and _data.progress != null and _data.progress.marked(WorldProgress.MARK_LAMPS) else 0)


## The numbers of those to be lit by hand now: none once night has begun.
func wanted() -> Array[int]:
	return out if not _late else [] as Array[int]


## The lamp F from feet `from` lights, looking `toward` (ZERO: all round): the nearest of those wanted within REACH (-1: none).
func near(from: Vector2, toward: Vector2 = Vector2.ZERO) -> int:
	var best: int = -1
	var least: float = REACH
	for i: int in wanted():
		var way: Vector2 = posts[i].foot - from
		if way.length() <= least and way.dot(toward) >= 0.0:
			least = way.length()
			best = i
	return best


## Whether feet at `from` (px) of surface `data` are near enough to light lamp `i`.
func reaches(data: WorldData, from: Vector2, i: int) -> bool:
	return data != null and data == _data and i >= 0 and i < posts.size() and posts[i].foot.distance_to(from) <= REACH


## Lamp `i` is lit by hand, if it is one of those wanted; whether it was the last.
func light(i: int) -> bool:
	if not wanted().has(i):
		return false
	_by_hand(i)
	if not waiting.is_empty():
		return false
	_data.progress.mark(WorldProgress.MARK_LAMPS)
	LampHelp.count(_data.progress)
	print("EVENSONG_LAMPS day=%d all lit, evenings=%d" % [_day, _data.progress.tale(LampHelp.KEY)])
	return true


func _by_hand(i: int) -> void:
	waiting.erase(i)
	out.erase(i)
	_lit_at[i] = _clock
	waves.append(posts[i].foot)
	fresh.append(i)
	if waiting.is_empty():
		_whole_at = _clock


## How many are lit by hand.
func lit() -> int:
	return total - waiting.size()


## How bright each burns, by its own light (1: as on any evening). Empty: all of them do.
func bright() -> PackedFloat32Array:
	var found: PackedFloat32Array = []
	var since: int = _clock - maxi(_whole_at, 0) if _whole_at >= 0 else WHOLE_TICKS
	if posts.is_empty() or out.is_empty() and since >= WHOLE_TICKS and _lit_at.values().all(func(t: int) -> bool: return _clock - t >= UP + SETTLE):
		return found
	var more: float = WHOLE * sin(PI * since / WHOLE_TICKS) if since < WHOLE_TICKS else 0.0
	for i: int in posts.size():
		var since_lit: int = _clock - _lit_at[i] if _lit_at.has(i) else UP + SETTLE
		found.append(0.0 if out.has(i) else _comes_up(since_lit) + more)
	return found


static func _comes_up(age: int) -> float:
	if age < UP:
		return PEAK * smoothstep(0.0, 1.0, float(age) / UP)
	return lerpf(PEAK, 1.0, minf(float(age - UP) / SETTLE, 1.0))
