extends RefCounted
## --views of fight_bot.gd: a line for every blow that hurt him, with whether he had whoever dealt it on his screen when that attack began, in three pictures at
## once: "now" the map's own camera (MapCam, a 16:9 window), "near" the same drawn closer (NEAR_TILES of ground from side to side at his feet), "turned" the
## ground turned by 45 degrees, TURNED tiles wide and deep on the screen, his feet at FEET of its height from the top. A foe is where its feet are; what hides
## behind a wall, the mouse that pulls the camera and the map's edge are left out, so this says what the picture covers, not what one notices.
##   EVENSONG_VIEW what=<Player.struck_by> hp=<lost> lead=<ticks from the attack's start to the blow> from=<x,y> at=<x,y> now=<begun>/<foe>/<any> near=... turned=...
## begun: 1 = it was in the picture as the attack began; foe: for how many of those ticks it was; any: it, its shot or its circle on the ground. from: where it stood
## then, at: where it stands as the blow lands (tiles off him). lead=-1: nobody's attack was found for it (a pool, burning ground long after, debris).

const NEAR_TILES: float = 15.0
const TURNED: Vector2 = Vector2(15.0, 17.0)
const FEET: float = 0.58
const VIEWS: PackedStringArray = ["now", "near", "turned"]


class Act:
	extends RefCounted
	var began: int = 0
	var from: Vector2 = Vector2.ZERO
	var last: Vector2 = Vector2.ZERO  # the foe's place, off him, on the last tick it was looked at
	var begun: Array[int] = [0, 0, 0]
	var foe: Array[int] = [0, 0, 0]
	var any: Array[int] = [0, 0, 0]
	var looked: int = -1  # the last tick it was still at it


var _a: Arena
var _p: Player
var _shapes: Array[PackedVector2Array] = []
var _t: int = 0
var _by_foe: Dictionary[int, Act] = {}
var _bursts: Dictionary[int, Act] = {}
var _boss: Act = null
var _boss_on: bool = false
var _boss_attack: int = 0
var _boss_ticks: int = 0
var _of: Dictionary[int, Act] = {}  # by the id of a shot, a flask, a fire, a circle (Arena's), and BOSS_ID on: the leader's
var _bolts: Array[BossFight.Bolt] = []
var _his: Array[BossFight.Bolt] = []  # the leader's
var _bombs: Array[Arena.Flask] = []
var _landed: Dictionary[int, Vector2] = {}  # where the flasks of the last tick were to land
var _hurts: Array[int] = []

const BOSS_ID: int = 1000000000


func _init(a: Arena, p: Player) -> void:
	_a = a
	_p = p
	var cam: MapCam = MapCam.of(a.data)
	var view: Vector2 = cam.view_of(Vector2(480, 270))
	var far: Vector2 = cam._corner(view, 1.0, 0.0) / Config.TILE
	var near: Vector2 = cam._corner(view, -1.0, 0.0) / Config.TILE
	var now: PackedVector2Array = [Vector2(-far.x, far.y), far, near, Vector2(-near.x, near.y)]
	var wide: float = 2.0 * remap(0.0, far.y, near.y, far.x, near.x)
	var closer: PackedVector2Array = []
	for at: Vector2 in now:
		closer.append(at * NEAR_TILES / wide)
	var turned: PackedVector2Array = []
	for at: Vector2 in [Vector2(-0.5, -FEET), Vector2(0.5, -FEET), Vector2(0.5, 1.0 - FEET), Vector2(-0.5, 1.0 - FEET)]:
		turned.append((at * TURNED).rotated(PI / 4.0))
	_shapes = [now, closer, turned]
	p.hurt.connect(func(amount: int, _down: bool) -> void: _hurts.append(amount))


## What the pictures cover, for a line at the start.
func covers() -> String:
	var wide: float = remap(0.0, _shapes[0][0].y, _shapes[0][2].y, _shapes[0][1].x, _shapes[0][2].x)
	return "now: %.1f tiles to either side, %.1f up, %.1f down; near: %.1f, %.1f, %.1f" % [wide, -_shapes[0][0].y, _shapes[0][2].y, NEAR_TILES / 2.0,
		-_shapes[1][0].y, _shapes[1][2].y]


func _off(at: Vector2) -> Vector2:
	return (at - _p.sim_position) / Config.TILE


func _in(view: int, off: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(off, _shapes[view])


## Whether picture `view` shows the ground at `at` (px).
func sees(at: Vector2, view: int) -> bool:
	return _in(view, _off(at))


func _begin(at: Vector2) -> Act:
	var out: Act = Act.new()
	out.began = _t
	out.from = _off(at)
	out.last = out.from
	for v: int in VIEWS.size():
		out.begun[v] = int(_in(v, out.from))
	return out


## Before a tick.
func before() -> void:
	_t += 1
	_hurts.clear()
	var seen: Dictionary[Act, Array] = {}  # what there is of each attack now: the foe first (INF: gone)
	for h: HereticSim in _a.heretics:
		if h.burst_in > 0:
			if not _bursts.has(h.id):
				_bursts[h.id] = _begin(h.pos)
			_bursts[h.id].last = _off(h.pos)
			_bursts[h.id].looked = _t
			seen[_bursts[h.id]] = [_off(h.pos)]
			continue
		var on: bool = h.alive() and h.state == HereticSim.State.ATTACK and not h.stunned()
		if on and (not _by_foe.has(h.id) or _by_foe[h.id].began < _t - h.state_ticks - 2):
			_by_foe[h.id] = _begin(h.pos)
		if on:
			_by_foe[h.id].looked = _t
		if _by_foe.has(h.id) and h.alive():
			_by_foe[h.id].last = _off(h.pos)
			seen[_by_foe[h.id]] = [_off(h.pos)]
	var f: BossFight = _a.boss
	if f != null and f.sim != null and f.sim.alive():
		if f.sim.state != BossSim.State.ATTACK:
			_boss_on = false
		elif not _boss_on or f.sim.attack != _boss_attack or f.sim.state_ticks < _boss_ticks:
			_boss_on = true
			_boss = _begin(f.sim.pos)
		_boss_attack = f.sim.attack
		_boss_ticks = f.sim.state_ticks
		if _boss != null:
			_boss.last = _off(f.sim.pos)
			seen[_boss] = [_off(f.sim.pos)]
		_his = f.bolts.duplicate()
		for b: BossFight.Bolt in _his:
			_thing(seen, BOSS_ID + b.id, _boss, b.pos)
		for c: BossFight.Circle in f.circles:
			_thing(seen, BOSS_ID + c.id, _boss, c.pos)
	_bolts = _a.bolts + _a.spits
	_bombs = _a.bombs.duplicate()
	for b: BossFight.Bolt in _bolts:
		_thing(seen, b.id, _of_foe(b.shooter), b.pos)
	for b: Arena.Flask in _bombs:
		_thing(seen, b.id, _of_foe(b.owner_id), b.target)  # its circle lies there from the throw on
	for fire: Arena.Fire in _a.fires:
		if not _of.has(fire.id):
			for id: int in _landed:
				if _landed[id].distance_to(fire.pos) < Config.TILE:
					_of[fire.id] = _thrown(id)
		_thing(seen, fire.id, null, fire.pos)
	_landed.clear()
	for b: Arena.Flask in _bombs:
		_landed[b.id] = b.target
	for act: Act in seen:
		for v: int in VIEWS.size():
			var there: Array[Vector2] = []
			there.assign(seen[act])
			act.foe[v] += int(there[0] != Vector2.INF and _in(v, there[0]))
			act.any[v] += int(there.any(func(off: Vector2) -> bool: return off != Vector2.INF and _in(v, off)))


func _thing(seen: Dictionary[Act, Array], id: int, act: Act, at: Vector2) -> void:
	if act != null and not _of.has(id):
		_of[id] = act
	var its: Act = _thrown(id)
	if its != null:
		if not seen.has(its):
			seen[its] = [Vector2.INF]
		seen[its].append(_off(at))


func _of_foe(id: int) -> Act:
	return _by_foe[id] if _by_foe.has(id) else null


func _thrown(id: int) -> Act:
	return _of[id] if _of.has(id) else null


## After it: a line for each blow of the tick.
func after(who: String) -> void:
	for i: int in _hurts.size():
		var last: Player.Blow = _p._blows.back() if not _p._blows.is_empty() else null
		var what: String = str(last.what) if last != null else str(_p.felled_by)
		var act: Act = _whose(what)
		var words: PackedStringArray = []
		for v: int in VIEWS.size():
			words.append("%s=%s" % [VIEWS[v], "%d/%d/%d" % [act.begun[v], act.foe[v], act.any[v]] if act != null else "-"])
		print("EVENSONG_VIEW %s what=%s hp=%d lead=%d from=%s at=%s %s" % [who, what, _hurts[i], _t - act.began if act != null else -1,
			"%.1f,%.1f" % [act.from.x, act.from.y] if act != null else "-", "%.1f,%.1f" % [act.last.x, act.last.y] if act != null else "-", " ".join(words)])


func _whose(what: String) -> Act:
	match what:
		"crossbow", "root":
			for b: BossFight.Bolt in _bolts:
				if b.done and b.stopped_by == "player":
					return _thrown(b.id)
			return _nearest(StringName(what))
		"fire_hits":
			for fire: Arena.Fire in _a.fires:
				if fire.pos.distance_to(_p.sim_position) <= fire.radius + 4.0 and _thrown(fire.id) != null:
					return _of[fire.id]
			return null
		"burst_hits":
			var burst: Act = null
			for id: int in _bursts:
				if _bursts[id].looked >= _t - 1 and (burst == null or _bursts[id].last.length() < burst.last.length()):
					burst = _bursts[id]
			return burst
		"cleave", "cross", "slam":
			return _boss
		"bolt":
			for b: BossFight.Bolt in _his:
				if b.done and b.stopped_by == "player":
					return _thrown(BOSS_ID + b.id)
			return _boss
		"scatter", "burn":
			for c: BossFight.Circle in _a.boss.circles:
				if c.erupted and c.pos.distance_to(_p.sim_position) <= c.radius + 4.0 and _of.has(BOSS_ID + c.id):
					return _of[BOSS_ID + c.id]
			return _boss
	return _nearest(StringName(what)) if StringName(what) in HereticSim.KINDS else null


## The attack of the foe of `kind` that is nearest to him.
func _nearest(kind: StringName) -> Act:
	var best: Act = null
	for h: HereticSim in _a.heretics:
		if h.kind == kind and _by_foe.has(h.id) and _by_foe[h.id].looked >= _t - 1 and (best == null or _off(h.pos).length() < best.last.length()):
			best = _by_foe[h.id]
	return best
