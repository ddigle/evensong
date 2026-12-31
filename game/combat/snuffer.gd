class_name Snuffer
extends RefCounted
## The heretic who puts out the lamps of the pilgrims' road (● R124; docs/design/foes.md "등불을 끄는 이단"): two nights after the pilgrim's an elite comes
## up out of the way down whose road has the most lamps lit, and goes along them inwards, the outermost first. He minds nobody, stands by each a while and
## it is out (WorldData.PLACEABLE_LANTERN_OUT): whoever hears of it lights it again with F, or the dawn does, and until then the night comes up along that
## stretch again (PilgrimRoad.guards). A blow breaks it off: he fights, and left alone goes on.
## So does who lights one again while he is still near it, or he would only have to be followed. Each lamp once a night. Fewer than LAMPS_LEAST lit as he
## sets out: nobody comes. Called at dusk (Main; a session's host), stepped by the surface's arena while someone is there. A guest is told how
## long he has stood by a lamp as he is of a prayer (HereticSim.prayer). Nothing is saved: a world opened
## after dusk has none that night, and one who walks in it then is an ordinary heretic.

## PROVISIONAL, all of these: how many days after the pilgrim's he comes; from how many lamps on; how long after nightfall (the villagers' lamps have the
## dusk); how long he stands by a lamp; how near its foot (px); how long he must be left alone to go on; how often he looks for a way to a lamp, how far apart.
const AFTER_DAYS: int = 2
const LAMPS_LEAST: int = 4
const COMES_AFTER_TICKS: int = 30 * 60
const STANDS_TICKS: int = 10 * 60
const THERE_PX: float = 20.0
const QUIET_TICKS: int = 3 * 60
## And how near (px) he must be to a lamp he put out to turn on who lights it again: the next one is about seven tiles on.
const NOTICES_PX: float = 8.0 * Config.TILE
const STARTLED_TICKS: int = 2 * 60  # the "!" over him
const LOOKS: int = 3
const LOOK_TICKS: int = 60
## Who comes, another by the night: nobody who prays.
const KINDS: Array[StringName] = [HereticSim.KNIFE, HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.FLAGELLANT]
const SALT: int = 0x1A3F
## Where he stands by a lamp: the tiles round it, those before it first.
const BESIDE: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]

var him: HereticSim = null
## His id, once he has done with the lamps too, and a guest's who saw him by one: he keeps his name (is_he).
var id: int = 0
## The lamps he has not seen to yet, the next first (tiles).
var lamps: Array[Vector2i] = []
## How long he has stood by the one he is at.
var stood: int = 0
## Those he has put out and that are dark still.
var _dark_ones: Array[Vector2i] = []
## The day he was called for (0: nobody comes, or nobody any more), and how long it has been night since.
var _day: int = 0
var _dark: int = 0
var _hp: int = 0
var _quiet: int = 0
var _looks: int = 0
var _look_in: int = 0
var _held: int = 0
var _goal: Vector2 = Vector2.INF


## Whether he comes on the night of `day`: two after the pilgrim's, and where that is a procession's (Procession.comes) the one after it.
static func comes(world_seed: int, day: int) -> bool:
	return _due(day) and not Procession.comes(world_seed, day) or _due(day - 1) and Procession.comes(world_seed, day - 1)


static func _due(day: int) -> bool:
	return PilgrimRoad.comes(day - AFTER_DAYS)


## Dusk of day `day`. The lamps are counted as he sets out.
func call_up(world_seed: int, day: int) -> void:
	_over()
	_day = day if comes(world_seed, day) else 0


## One tick: the edit of a lamp he has just put out.
func step(a: Arena, players: Array[Player]) -> Array[EditLog.WorldEdit]:
	if _day == 0:
		return []
	if not a.night_now():
		if _dark > 0:
			_over()
		return []
	_dark += 1
	if him == null:
		if _dark >= COMES_AFTER_TICKS and _dark % Config.NET_TICK_RATE == 0 and a.elite_rest == 0:
			_set_out(a, players)
		return []
	if not him.alive() or not a.heretics.has(him):
		a.count("snuffers_felled", int(not him.alive()))
		_over()
		return []
	var struck: bool = him.hp < _hp or him.taunted()
	var lit_by: Player = _lit_again(a, players)
	_hp = him.hp
	if not him.devout:
		_quiet = 0 if struck or him.has_target or him.state == HereticSim.State.HURT or him.state == HereticSim.State.ATTACK else _quiet + 1
		if _quiet >= QUIET_TICKS:
			him.devout = true
			him.state = HereticSim.State.IDLE
			him.state_ticks = 0
			_go_on(a)
		return []
	if lit_by != null:
		him.alert_by = lit_by.get_instance_id()
		him.alert_ticks = Config.HERETIC_ALERT_TICKS
		him.look_now = true
		him.startled = STARTLED_TICKS
	if lit_by != null or struck:
		stood = 0
		him.devout = false
		him.march.clear()
		him.astray = false
		him.home = him.pos
		_quiet = 0
		return []
	return _see_to(a)


## Who has just lit one of those he put out, near him: whoever stands nearest to it (null: nobody).
func _lit_again(a: Arena, players: Array[Player]) -> Player:
	var out: Player = null
	for i: int in range(_dark_ones.size() - 1, -1, -1):
		var c: Vector2i = _dark_ones[i]
		var now: int = a.data.get_value(WorldData.Layer.PLACEABLE, c)
		if now == WorldData.PLACEABLE_LANTERN_OUT:
			continue
		_dark_ones.remove_at(i)
		var foot: Vector2 = Arena.spawn_feet(c)
		var who: Player = null
		for p: Player in players:
			if p.vitals.alive() and (who == null or p.sim_position.distance_to(foot) < who.sim_position.distance_to(foot)):
				who = p
		if now == WorldData.PLACEABLE_LANTERN and him.pos.distance_to(foot) <= NOTICES_PX:
			out = who
	return out


## Out of the way down of the road with the most lamps lit (of two alike the second: by the river nobody gets round to the first in time), once nobody stands on its very step (Config.PROCESSION_HOLD_PX), or after
## PROCESSION_HOLD_LOOKS even so.
func _set_out(a: Arena, players: Array[Player]) -> void:
	var by_road: Array[Array] = [[], []]
	for p: PilgrimRoad.Post in PilgrimRoad.posts(a.data):
		if p.lamp.x >= 0:
			by_road[p.road].push_front(p.lamp)
	if by_road[0].size() + by_road[1].size() < LAMPS_LEAST:
		_over()
		return
	var road: int = int(by_road[1].size() >= by_road[0].size())
	var from: Vector2 = DungeonGen.arrival_below(SurfaceGen.entrance2_rect(a.data) if road == 1 else SurfaceGen.entrance_rect(a.data))
	if not Movement.can_stand(a.data, from):
		return
	if _held < Config.PROCESSION_HOLD_LOOKS and players.any(func(p: Player) -> bool: return p.sim_position.distance_to(from) < Config.PROCESSION_HOLD_PX):
		_held += 1
		return
	lamps.assign(by_road[road])
	him = a.spawn_heretic(from, KINDS[posmod(hash([a.data.world_seed, SALT, _day]), KINDS.size())], true)
	him.devout = true
	id = him.id
	_hp = him.hp
	a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	a.count("snuffers")
	_go_on(a)


## By the next lamp he stands till it is out; one that is dark or gone, or that no way leads to, he passes by.
func _see_to(a: Arena) -> Array[EditLog.WorldEdit]:
	if lamps.is_empty() or a.data.get_value(WorldData.Layer.PLACEABLE, lamps[0]) != WorldData.PLACEABLE_LANTERN:
		_next(a)
		return []
	if him.pos.distance_to(_goal) <= THERE_PX and him.march.is_empty():
		if him.stunned():
			return []
		him.facing = RigData.facing_toward(him.pos, Arena.spawn_feet(lamps[0]))
		stood += 1
		if stood < STANDS_TICKS:
			return []
		var out: Array[EditLog.WorldEdit] = [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, lamps[0], WorldData.PLACEABLE_LANTERN_OUT)]
		a.count("lamps_out")
		_dark_ones.append(lamps[0])
		_next(a)
		return out
	stood = 0
	if him.march.is_empty():
		_look_in -= 1
		if _look_in <= 0:
			_looks += 1
			if _looks >= LOOKS:
				_next(a)
			else:
				_go_on(a)
	return []


## Done with the lamp he was at. After the last he is an ordinary heretic of the night.
func _next(a: Arena) -> void:
	_looks = 0
	stood = 0
	if not lamps.is_empty():
		lamps.remove_at(0)
	if lamps.is_empty():
		_over()
	else:
		_go_on(a)


## Off to the lamp that is next, by the arena's map of the ways there (Arena._way_back): to a tile beside it out of the light, each look another.
func _go_on(a: Arena) -> void:
	stood = 0
	_look_in = LOOK_TICKS
	var open: Array[Vector2] = []
	for c: Vector2i in BESIDE:
		var feet: Vector2 = Arena.spawn_feet(lamps[0] + c)
		if a.data.in_bounds(lamps[0] + c) and Movement.can_stand(a.data, feet) and Combat.box_outside_light(a.data, a.safe, feet):
			open.append(feet)
	_goal = open[_looks % open.size()] if not open.is_empty() else Vector2.INF
	him.astray = not open.is_empty()
	him.march = PackedVector2Array([_goal]) if him.astray else PackedVector2Array()


static func is_he(a: Arena, h: HereticSim) -> bool:
	return a.snuffer != null and a.snuffer.id != 0 and a.snuffer.id == h.id


## How far the lamp he stands by has gone (0..1), and the ring round him meanwhile, as Chapel.fill and Chapel.ring_px (0: he stands by none).
func fill() -> float:
	return float(stood) / STANDS_TICKS


func ring_px() -> float:
	return lerpf(Config.CHAPEL_RING_PX, Config.TILE / 2.0, fill()) if stood > 0 else 0.0


func _over() -> void:
	if him != null:
		him.prayer = 0
		him.devout = false
		him.home = him.pos
	him = null
	lamps.clear()
	_dark_ones.clear()
	stood = 0
	_day = 0
	_dark = 0
	_quiet = 0
	_looks = 0
	_held = 0
	_goal = Vector2.INF


## --test-snuffer: tonight, at once, whatever the day.
func start_for_test(a: Arena) -> void:
	_over()
	_day = 1
	_dark = COMES_AFTER_TICKS
	a.elite_rest = 0
	_set_out(a, [] as Array[Player])
