extends RefCounted
## --views of fight_bot.gd: a line for every blow that hurt him, with whether he had whoever dealt it on his screen when that attack began, in three pictures at
## once: "now" the map's own camera (MapCam, a 16:9 window), "near" a steeper and closer one along the world's axes (NEAR), "turned" one that looks at the ground
## turned by 45 degrees, the screen's right the world's south-east (TURNED). A foe is where its feet are; what hides
## behind a wall, the mouse that pulls the camera and the map's edge are left out, so this says what the picture covers, not what one notices.
##   EVENSONG_VIEW what=<Player.struck_by> hp=<lost> felled=<1: it felled him> lead=<ticks from the attack's start to the blow> from=<x,y> at=<x,y> now=<begun>/<foe>/<any> near=... turned=...
## begun: 1 = it was in the picture as the attack began; foe: for how many of those ticks (lead + 1) it was; any: it, its shot or its circle on the ground. from: where it stood
## then, at: where it stands as the blow lands (tiles off him). lead=-1: nobody's attack (a pool, the loose roof, debris).
## felled=1: what is what took the most of him in his last 3 s (Player.felled_by), so it may be another's than the last blow's.

## What the two cameras thought of show from his feet: tiles to either side, up and down the screen (their perspective, 6 degrees, is left out).
const NEAR: Vector3 = Vector3(7.1, 8.8, 5.5)
const TURNED: Vector3 = Vector3(7.5, 10.8, 6.5)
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
var _hp: int = 0
var _hurts: Array[int] = []

const BOSS_ID: int = 1000000000


func _init(a: Arena, p: Player) -> void:
	_a = a
	_p = p
	var cam: MapCam = MapCam.of(a.data)
	var view: Vector2 = cam.view_of(Vector2(480, 270))
	_shapes = [ground(cam, view), _box(NEAR, 0.0), _box(TURNED, PI / 4.0)]
	p.hurt.connect(func(amount: int, _down: bool) -> void: _hurts.append(amount))


## The ground that camera `cam` shows in a picture of `view` px, round his feet (tiles of the map, x east, y south): its four corners.
static func ground(cam: MapCam, view: Vector2) -> PackedVector2Array:
	var far: Vector2 = cam._corner(view, 1.0, 0.0) / Config.TILE
	var near: Vector2 = cam._corner(view, -1.0, 0.0) / Config.TILE
	return [cam.on_map(Vector2(-far.x, far.y)), cam.on_map(far), cam.on_map(near), cam.on_map(Vector2(-near.x, near.y))]


## From where to where (x) `shape`, which bulges everywhere, reaches along the row `y` tiles south of his feet.
static func row(shape: PackedVector2Array, y: float) -> Vector2:
	var out: Vector2 = Vector2(INF, -INF)
	for i: int in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		if minf(a.y, b.y) <= y and y <= maxf(a.y, b.y) and a.y != b.y:
			var x: float = remap(y, a.y, b.y, a.x, b.x)
			out = Vector2(minf(out.x, x), maxf(out.y, x))
	return out


func _box(size: Vector3, turn: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for at: Vector2 in [Vector2(-size.x, -size.y), Vector2(size.x, -size.y), Vector2(size.x, size.z), Vector2(-size.x, size.z)]:
		out.append(at.rotated(turn))
	return out


## What the pictures cover, for a line at the start.
func covers() -> String:
	var cam: MapCam = MapCam.of(_a.data)
	var as_seen: PackedVector2Array = []
	for at: Vector2 in _shapes[0]:
		as_seen.append(cam.in_picture(at))
	return "now: %.1f tiles to either side, %.1f up, %.1f down%s; near: %s; turned: %s" % [row(as_seen, 0.0).y, -as_seen[0].y, as_seen[2].y,
		"" if cam.turns == 0 else " the screen, its ground turned", NEAR, TURNED]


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
	_hp = _p.vitals.hp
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
		_thing(seen, fire.id, null, fire.pos)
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


## Whose the fires laid on this tick are (they burn at once): the flask's that ended there, else the elite's who lays a ring of them.
func _lay_fires() -> void:
	for fire: Arena.Fire in _a.fires:
		if _of.has(fire.id):
			continue
		for b: Arena.Flask in _bombs:
			if b.done and _thrown(b.id) != null and (b.pos + Vector2(0.0, Config.FEET_HEIGHT / 2.0)).distance_to(fire.pos) < 1.0:
				_of[fire.id] = _of[b.id]
		if not _of.has(fire.id):
			for h: HereticSim in _a.heretics:
				if h.kind == HereticSim.FIREBOMB and h.ring and h.state == HereticSim.State.ATTACK and h.state_ticks == h.telegraph() and _by_foe.has(h.id) \
						and _a.fire_spots(h).any(func(at: Vector2) -> bool: return at.distance_to(fire.pos) < 1.0):
					_of[fire.id] = _by_foe[h.id]


## After it: a line for each blow of the tick.
func after(who: String) -> void:
	_lay_fires()
	for i: int in _hurts.size():
		var last: Player.Blow = _p._blows.back() if not _p._blows.is_empty() else null
		var what: String = str(last.what) if last != null else str(_p.felled_by)
		var act: Act = _whose(what)
		var words: PackedStringArray = []
		for v: int in VIEWS.size():
			words.append("%s=%s" % [VIEWS[v], "%d/%d/%d" % [act.begun[v], act.foe[v], act.any[v]] if act != null else "-"])
		print("EVENSONG_VIEW %s what=%s hp=%d felled=%d lead=%d from=%s at=%s %s" % [who, what, mini(_hurts[i], _hp), int(last == null), _t - act.began if act != null else -1,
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
			var burst: Act = null  # one that was about to on this tick and is through with it: killed before, or by itself at the end of its attack
			for h: HereticSim in _a.heretics:
				if h.kind != HereticSim.BLOATED or h.alive() or h.burst_in > 0:
					continue
				var its: Act = _bursts[h.id] if _bursts.has(h.id) else _of_foe(h.id)
				if its != null and its.looked == _t and (burst == null or _off(h.pos).length() < burst.last.length()):
					burst = its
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


## The attack of the foe of `kind` that is through with its warning, or else of any; of these the nearest to him.
func _nearest(kind: StringName) -> Act:
	var best: Act = null
	var least: float = INF
	for h: HereticSim in _a.heretics:
		if h.kind == kind and _by_foe.has(h.id) and _by_foe[h.id].looked >= _t - 1:
			var far: float = _off(h.pos).length() + (1000.0 if h.telegraphing() else 0.0)
			if far < least:
				least = far
				best = _by_foe[h.id]
	return best
