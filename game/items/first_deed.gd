class_name FirstDeed
extends RefCounted
## docs/design/gear-late.md "철 무기의 이름": what is done for the first time with the iron weapon of one's own class gives a name (Config.FIRST_NAMES) that this
## weapon goes by from then on, and the silver one after it (Vow.goes_by). Five things that are in the world anyway: the first dungeon's ambush beaten, the chapel's prayer
## broken off, the procession's priest felled, the last small shrine broken, the leader felled. Nothing is taken for it and nothing asked beforehand; what
## counts is the weapon he has as it ends (WornPanel.weapon). What was done before does not count, done again it does. Alone only so far. The collection
## counts how often a thing is done, whatever with; this only that it was done in iron once.
## Here is what can be read from the arenas; Main._watch_firsts looks each tick, the shrines too: with a look now and then he could change his weapon between the
## last blow and it. The whole look is 12 us with three arenas, the shrines 3 of them.

const AMBUSH: StringName = &"first_ambush"
const CHAPEL: StringName = &"first_chapel"
const LEADER: StringName = &"first_leader"
const PROCESSION: StringName = &"first_procession"
const SHRINES: StringName = &"first_shrines"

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
			return a.boss.stat("killed") if a.boss != null and not a.boss.saint() else -1
		PROCESSION:
			return a.procession.beaten if a.procession != null else -1
		SHRINES:
			return int(shrines(a) == 0) if a.spread != null and a.spread.data == a.data else -1
	return -1


## An ambush whose last ones gave up because every way in was shut is not beaten (DayVow.won).
static func _whole(id: StringName, a: Arena) -> bool:
	return id != AMBUSH or a.ambush.shut_out < Config.AMBUSH_SHUT_OUT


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
