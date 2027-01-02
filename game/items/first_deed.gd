class_name FirstDeed
extends RefCounted
## docs/design/gear-late.md "철 무기의 이름": what is done for the first time with the iron weapon of one's own class gives a name (Config.FIRST_NAMES) that this
## weapon goes by from then on, and the silver one after it (Vow.goes_by). Five things that are in the world anyway: the first dungeon's ambush beaten, the chapel's prayer
## broken off, the procession's priest felled, the last small shrine broken, the leader felled. Nothing is taken for it and nothing asked beforehand; what
## counts is the weapon he has as it ends (WornPanel.weapon). What was done before does not count, done again it does. The collection
## counts how often a thing is done, whatever with; this only that it was done in iron once.
## Here is what can be read from the arenas; Main._watch_firsts looks each tick, the shrines too: with a look now and then he could change his weapon between the
## last blow and it. The whole look is 12 us with three arenas, the shrines 3 of them.
## In a session (○ 총괄) each machine sees to its own player, from what every machine is told anyway (hear, off Main._on_told): who stands within NEAR_PX of it as it
## ends, on its map, has done it, whoever struck last; of the shrines, who is on the surface as the last breaks and stood so near to any of them as it broke
## (shrine_fell: friends who share them out have all done it, who watered the beds meanwhile has not).

const AMBUSH: StringName = &"first_ambush"
const CHAPEL: StringName = &"first_chapel"
const LEADER: StringName = &"first_leader"
const PROCESSION: StringName = &"first_procession"
const SHRINES: StringName = &"first_shrines"

const NEAR_PX: float = Config.RUNNER_HEARD_PX
## IMPL: a guest draws the heretics a little behind the words he is sent: so long (ticks) after the procession's end its priest may still be seen to fall.
const PRIEST_LATE_TICKS: int = 60

## In a session: whether a procession was called this evening and has not ended, and till which tick its priest may be seen to have fallen.
var called: bool = false
var _priest_until: int = 0
## In a session: whether a small shrine broke near him since he came in (shrine_fell). Kept in no file: who leaves and comes back has to be near another.
var by_shrine: bool = false
## What each map's arena had seen of each (count) when last looked, in Config.FIRST_NAMES' order; no entry: not looked at yet.
var _had: Dictionary[int, PackedInt32Array] = {}


## The deeds done in `arenas` (by map) since the last look. Of an arena seen for the first time none.
func done(arenas: Dictionary[int, Arena]) -> Array[StringName]:
	var out: Array[StringName] = []
	for map: int in arenas:
		var now: PackedInt32Array = []
		for id: StringName in Config.FIRST_NAMES:
			now.append(count(id, arenas[map]))
		if _had.has(map):
			for i: int in now.size():
				if _had[map][i] >= 0 and now[i] > _had[map][i] and _whole(Config.FIRST_NAMES[i], arenas[map]):
					out.append(Config.FIRST_NAMES[i])
		_had[map] = now
	return out


func forget() -> void:
	_had.clear()


## How often `id` was done in `a` (-1: not to be known here, or not yet). The shrines: 1 while none of them stands.
static func count(id: StringName, a: Arena) -> int:
	match id:
		AMBUSH:
			return a.ambush.beaten if a.ambush != null and a.map_id == Config.MAP_DUNGEON else -1  # the second dungeon's is the day's vow's
		CHAPEL:
			return a.chapel.broken if a.chapel != null else -1
		LEADER:
			return a.boss.stat("killed") if a.boss != null and a.boss.id == BossSim.LEADER else -1
		PROCESSION:
			return a.procession.beaten if a.procession != null else -1
		SHRINES:
			return int(shrines(a) == 0) if a.spread != null and a.spread.data == a.data else -1
	return -1


## An ambush whose last ones gave up because every way in was shut is not beaten (DayVow.won).
static func _whole(id: StringName, a: Arena) -> bool:
	return id != AMBUSH or a.ambush.shut_out < Config.AMBUSH_SHUT_OUT


## In a session: the deed the word `note` is for whoever stands at `feet` in `a` (heard; &"": none), and what it says of the procession.
func hear(note: int, cell: Vector2i, on: int, feet: Vector2, a: Arena, tick: int) -> StringName:
	if note == NetProtocol.Note.PROCESSION_COMES or note == NetProtocol.Note.PROCESSION_PRAYS:
		called = true
	elif note in Procession.NOTES.values():
		called = false
		if note == NetProtocol.Note.PROCESSION_STOPPED and a != null and a.data.map_id == on:
			_priest_until = tick + PRIEST_LATE_TICKS
	return heard(note, cell, on, feet, a)


## Each tick of a session: whether the priest of a procession just stopped is seen dead near `feet` in `a` (once).
func stopped(feet: Vector2, a: Arena, tick: int) -> bool:
	if tick >= _priest_until or not priest_lies(a, feet):
		return false
	_priest_until = 0
	return true


## The deed a session's `note` of tile `cell` on map `on` is for whoever stands at `feet` in `a`, the arena of his own map (a guest's mirror; &"": none). Of an
## ambush that gave up only the host's machine knows: a guest's counts it.
static func heard(note: int, cell: Vector2i, on: int, feet: Vector2, a: Arena) -> StringName:
	if a == null or a.data == null or a.data.map_id != on or cell == Walls.NO_CELL or WayMap.middle_of(cell).distance_to(feet) > NEAR_PX:
		return &""
	match note:
		NetProtocol.Note.AMBUSH_BEATEN:
			return AMBUSH if on == Config.MAP_DUNGEON and (a.ambush == null or _whole(AMBUSH, a)) else &""
		NetProtocol.Note.CHAPEL_BROKEN:
			return CHAPEL
	return &""


## Whether a procession's priest lies dead near `feet` in `a`: its end is told in the same words however it came, and where he was to pray, not where he fell.
static func priest_lies(a: Arena, feet: Vector2) -> bool:
	return a != null and a.heretics.any(func(h: HereticSim) -> bool: return h.kind == HereticSim.PRIEST and h.torch and not h.alive() and h.pos.distance_to(feet) <= NEAR_PX)


## In a session: the small shrine of tile `cell` on surface `data` just broke, with him at `feet` there. Whether all are broken now and he had a part in it.
func shrine_fell(cell: Vector2i, feet: Vector2, data: WorldData) -> bool:
	by_shrine = by_shrine or WayMap.middle_of(cell).distance_to(feet) <= NEAR_PX
	return by_shrine and shrines_on(data) == 0


## Whether leader's fight `f`, just won, is his who stands at `feet` (a guest's is a shadow of the host's).
static func won(f: BossFight, feet: Vector2) -> bool:
	return f != null and f.sim != null and f.sim.pos.distance_to(feet) <= NEAR_PX


## The small shrines still standing on surface `data`, off its tiles: a guest's machine has no more of them.
static func shrines_on(data: WorldData) -> int:
	return data.layers[WorldData.Layer.PLACEABLE].count(WorldData.PLACEABLE_ASH_SHRINE) if data != null else 0


## The small shrines still standing on the surface of `a` (null: none to be known).
static func shrines(a: Arena) -> int:
	return a.spread.standing_shrines().size() if a != null and a.spread != null and a.spread.data == a.data else 0


## Whether a procession is on its way tonight, or comes this evening (`dark`: the evening has begun, from then on only one that was called).
static func tonight(a: Arena, day: int, dark: bool) -> bool:
	if a == null or a.procession == null or shrines(a) == 0:
		return false
	return a.procession.source >= 0 or not dark and Procession.comes(a.data.world_seed, day)


## The one of those not yet done to tell of, for one on map `map`: on the surface what may be over tomorrow comes first, then the shrines, but not
## before a procession was stopped (without a shrine none ever comes: who did as he was told would lose the other name); else what waits in the first dungeon,
## the leader last. &"": all done, or what is left cannot be done in this world any more.
static func next(names: Array[StringName], map: int, coming: bool, standing: int) -> StringName:
	var rows: Array[StringName] = []
	if map == Config.MAP_SURFACE:
		if coming:
			rows.append(PROCESSION)
		if standing > 0 and names.has(PROCESSION):
			rows.append(SHRINES)
	rows.append_array([AMBUSH, CHAPEL, LEADER])
	if standing > 0:
		rows.append_array([PROCESSION, SHRINES])
	for id: StringName in rows:
		if not names.has(id):
			return id
	return &""
