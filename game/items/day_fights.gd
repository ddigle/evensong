class_name DayFights
extends RefCounted
## The fights of the day's vows (DayVow) in the second dungeon as this machine knows them. Alone they are read off its arena, each look anew (of). In a
## session (○ 총괄) each machine sees to its own player, as FirstDeed does, the host's no otherwise than a guest's: from the words every machine is told
## anyway (hear, off Main._on_told) and the heretics it shows (look). There an ambush is one of his if he was near it (FirstDeed.NEAR_PX) at its first word,
## a pack if he was near its leader while that was unhurt, and it is won if he is near as it ends, whoever strikes last; the vow itself is each one's own.
## A guest cannot know that an ambush's last ones gave up: to him it counts as beaten.

## The ambush: how many were sprung and how many of them won, whether one is on, whether the last one's end was no win, and the rooms ready for another.
var sprung: int = 0
var beaten: int = 0
var on: bool = false
var shut: bool = false
var rooms: Array[Rect2i] = []
## The pack: how many there were and how many leaders fell, whether one is there, nobody of it hurt, somebody seen by it, and where its leader is heard from
## (INF: from nowhere). In a session those near him alone, and its leader stands for all of it.
var packs: int = 0
var fell: int = 0
var pack: bool = false
var whole: bool = false
var chasing: bool = false
var heard_at: Vector2 = Vector2.INF
## In a session: whether any elite hound is alive there.
var about: bool = false
## In a session: the elite hounds that lead a pack (one that comes up by itself does not, and nothing on the wire tells them apart), known by their walk from
## room to room or by their howl (its tile, INF: heard and found, or none). One struck down before either counts for nobody.
var _leaders: Dictionary[int, bool] = {}
var _howl: Vector2 = Vector2.INF
## Whether he was near each elite hound when it was last seen unhurt: a leader struck from out of its sight howls only after, and is known for one only then.
var _met: Dictionary[int, bool] = {}
## Which leader is his (-1: none), and whether they fight.
var _his: int = -1
var _begun: bool = false
## In a session: the tiles an ambush was sprung on, each till which tick its room rests.
var _rest: Dictionary[Vector2i, int] = {}


## What arena `a` of the second dungeon knows of them (null: no arena).
static func of(a: Arena) -> DayFights:
	if a == null:
		return null
	var f: DayFights = DayFights.new()
	if a.ambush != null:
		f.sprung = a.ambush.sprung
		f.beaten = a.ambush.beaten
		f.on = a.ambush.on
		f.shut = a.ambush.shut_out >= Config.AMBUSH_SHUT_OUT
		for p: Ambush.Place in a.ambush.places:
			if p.rest <= 0:
				f.rooms.append(p.floor)
	var r: Roamers = a.roamers
	if r != null:
		f.packs = r.packs
		f.fell = r.beaten
		f.pack = r.lead != null
		if f.pack:
			var all: Array[HereticSim] = [r.lead]
			all.append_array(r.others)
			f.whole = all.size() == Config.ROAM_PACK + 1 and all.all(func(h: HereticSim) -> bool: return h.alive() and h.hp >= h.max_hp())
			f.chasing = all.any(func(h: HereticSim) -> bool: return h.has_target)
			f.heard_at = r.lead.pos
	return f


## A session's `note` of tile `cell` on map `map`, told him who stands at `feet` in `a` (his map's arena, or a guest's copy of it).
func hear(note: int, cell: Vector2i, map: int, feet: Vector2, a: Arena, tick: int) -> void:
	if a == null or a.data == null or a.data.map_id != map or map != Config.MAP_DUNGEON2 or cell == Walls.NO_CELL:
		return
	var near: bool = _near(WayMap.middle_of(cell), feet)
	match note:
		NetProtocol.Note.AMBUSHED:
			_rest[cell] = tick + Config.AMBUSH_REST_TICKS
			if near:
				sprung += 1
				on = true
				shut = false
		NetProtocol.Note.AMBUSH_BEATEN:
			if on:
				on = false
				shut = a.ambush != null and a.ambush.shut_out >= Config.AMBUSH_SHUT_OUT
				beaten += int(near)
		NetProtocol.Note.PACK_HOWLS:
			_howl = WayMap.middle_of(cell)


## Each tick of a session: the hounds' leaders that `a` shows him who stands at `feet` (null: he is not in the second dungeon, and knows nothing of it).
func look(a: Arena, feet: Vector2, tick: int) -> void:
	about = false
	if a == null or a.data == null:
		if sprung + packs + _rest.size() + _met.size() + _leaders.size() > 0 or _howl != Vector2.INF:
			_forget()
		return
	var elites: Array[HereticSim] = a.heretics.filter(func(h: HereticSim) -> bool: return h.elite and h.kind == HereticSim.HOUND)
	about = elites.any(func(h: HereticSim) -> bool: return h.alive())
	if _howl != Vector2.INF and not elites.is_empty():
		var howls: HereticSim = elites[0]
		for h: HereticSim in elites:
			if h.pos.distance_to(_howl) < howls.pos.distance_to(_howl):
				howls = h
		_leaders[howls.id] = true
		_howl = Vector2.INF
	heard_at = Vector2.INF
	var there: bool = false
	for h: HereticSim in elites:
		if Roamers.growls(h):
			_leaders[h.id] = true
			heard_at = h.pos
		var unhurt: bool = h.hp >= h.max_hp()
		if unhurt:
			_met[h.id] = _near(h.pos, feet)
		if not pack and h.alive() and _leaders.has(h.id) and _met.get(h.id, false):
			packs += 1
			pack = true
			_begun = false
			_his = h.id
		if not pack or h.id != _his:
			continue
		there = h.alive()
		whole = unhurt
		chasing = h.state != HereticSim.State.IDLE and h.state != HereticSim.State.RETURN
		if there and not _begun and not _near(h.pos, feet):  # gone from it before anything began: his no more, till he is near again
			there = false
		elif there:
			_begun = _begun or chasing or not whole
			heard_at = h.pos
		else:
			fell += int(_near(h.pos, feet))
	pack = pack and there
	whole = pack and whole
	chasing = pack and chasing


## Each tick that he holds a vow on an ambush in a session, on `data`: its rooms but those that rest, as far as he was told.
func find_rooms(data: WorldData, tick: int) -> void:
	rooms = QuietRooms.ambushes(data.world_seed, data.size, data.map_id).filter(func(r: Rect2i) -> bool:
		return not _rest.keys().any(func(c: Vector2i) -> bool: return _rest[c] > tick and r.has_point(c)))


static func _near(at: Vector2, feet: Vector2) -> bool:
	return at.distance_to(feet) <= FirstDeed.NEAR_PX


func _forget() -> void:
	sprung = 0
	beaten = 0
	on = false
	shut = false
	rooms = []
	packs = 0
	fell = 0
	pack = false
	whole = false
	chasing = false
	heard_at = Vector2.INF
	_leaders = {}
	_met = {}
	_howl = Vector2.INF
	_his = -1
	_begun = false
	_rest = {}
