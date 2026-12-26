class_name Wild3D
extends Node3D
## View only: the small wild animals of the surface (12-26, an agent's idea: ○). Sparrows that fly up, rabbits that hop off, deer that graze far from the
## village and run. Every machine has its own: nothing hits them, they hit nobody, no rule sees them. Where they are at home follows from the
## world's seed; whoever walks near (players, heretics, beasts) scares them off, and they are back when nobody has been there for a while.

enum Kind { DEER, RABBIT, BIRD }
enum Doing { REST, STROLL, FLEE }

## PROVISIONAL, all of these (by eye). The surface is cut into squares of so many tiles; so many of 100 have a herd.
const SQUARE: int = 13
const HERDS: int = 42
## A herd: least and most of them, how near one may come (px), its pace strolling and fleeing (px/s), how far from the altar's light its home is (tiles).
const FLOCK: Array[Vector2i] = [Vector2i(1, 3), Vector2i(1, 2), Vector2i(4, 7)]
const SHY: Array[float] = [104.0, 58.0, 50.0]
const PACE: Array[Vector2] = [Vector2(14.0, 128.0), Vector2(22.0, 112.0), Vector2(12.0, 120.0)]
const FROM_LIGHT: Array[float] = [7.0, 2.0, -40.0]
## They come up out of the grass this far from the middle of the picture (px) and are forgotten a bit farther out.
const SIGHT: float = 420.0
const FORGET: float = 520.0
## Scared off, a herd stays away this long (s); one that flees is gone after so long at most.
const AWAY: float = 100.0
const FLEE_SEC: float = 3.6
const CELL: Vector2 = Vector2(28.0, 26.0)
const FADE: float = 2.5  # 1/s


class Beast:
	var kind: int = Kind.RABBIT
	var herd: Vector2i = Vector2i.ZERO
	var at: Vector2 = Vector2.ZERO
	var home: Vector2 = Vector2.ZERO
	var way: Vector2 = Vector2.ZERO
	var left: bool = false
	var up: float = 0.0  # px over the ground
	var doing: int = Doing.REST
	var wait: float = 0.0  # till it does something else (s)
	var t: float = 0.0  # its own clock
	var there: float = 0.0
	var mesh: MeshInstance3D


var beasts: Array[Beast] = []
var fled: int = 0  # tests
var _ground: Ground3D
var _data: WorldData
var _zone: SafeZone
var _mat: ShaderMaterial
var _near: Dictionary[Vector2i, bool] = {}  # the squares whose herd is out
var _away: Dictionary[Vector2i, float] = {}  # square -> when its herd comes back
var _now: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	name = &"Wild3D"


func setup(data: WorldData, ground: Ground3D) -> void:
	_data = data
	_ground = ground
	_zone = SafeZone.for_world(data)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://view3d/card.gdshader") as Shader
	_mat.set_shader_parameter(&"sheet", load("res://art/env/wild.png") as Texture2D)


## The herd at home in square `q` of world `data`: [kind, how many, tile], empty: none.
static func herd(data: WorldData, zone: SafeZone, q: Vector2i) -> Array[Variant]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(q.x, q.y, data.world_seed))
	if rng.randi() % 100 >= HERDS:
		return []
	var roll: int = rng.randi() % 10
	var kind: int = Kind.BIRD if roll < 5 else (Kind.RABBIT if roll < 8 else Kind.DEER)
	var many: int = rng.randi_range(FLOCK[kind].x, FLOCK[kind].y)
	for i: int in 10:
		var c: Vector2i = q * SQUARE + Vector2i(rng.randi() % SQUARE, rng.randi() % SQUARE)
		if not data.in_bounds(c) or not DecorView.free_grass(data, c) or Purify.is_corrupted(data, c):
			continue
		if Vector2(c * Config.TILE).distance_to(zone.center) >= zone.radius + FROM_LIGHT[kind] * Config.TILE:
			return [kind, many, c]
	return []


## One frame: `middle` of the picture (world px), whoever walks there (Cards3D.walkers), the hour (0 day .. 1 night) and the sky.
func follow(middle: Vector2, walkers: Dictionary[int, Vector2], hour: float, sky: Weather, delta: float) -> void:
	_now += delta
	var from: Vector2i = Vector2i(((middle - Vector2(SIGHT, SIGHT)) / (SQUARE * Config.TILE)).floor())
	var to: Vector2i = Vector2i(((middle + Vector2(SIGHT, SIGHT)) / (SQUARE * Config.TILE)).floor())
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var q: Vector2i = Vector2i(x, y)
			if not _near.has(q) and _now >= _away.get(q, 0.0):
				_come(q, middle, hour, sky)
	for i: int in range(beasts.size() - 1, -1, -1):
		var b: Beast = beasts[i]
		_live(b, walkers.values(), delta)
		if b.there <= 0.0 and b.doing == Doing.FLEE or b.at.distance_to(middle) > FORGET:
			b.mesh.queue_free()
			beasts.remove_at(i)
			continue
		_show(b)
	for q: Vector2i in _near.keys():
		if not beasts.any(func(b: Beast) -> bool: return b.herd == q):
			_near.erase(q)


## The herd of square `q` comes out, if this is its hour, and nobody sees it come: at the first look it stands there.
func _come(q: Vector2i, middle: Vector2, hour: float, sky: Weather) -> void:
	_near[q] = true
	var h: Array[Variant] = herd(_data, _zone, q)
	if h.is_empty():
		_away[q] = INF
		return
	var kind: int = h[0]
	var many: int = h[1]
	var c: Vector2i = h[2]
	if kind == Kind.BIRD and (hour > 0.6 or sky.rain > 0.2):  # asleep, or under the leaves
		_away[q] = _now + 10.0
		return
	var home: Vector2 = Vector2(c * Config.TILE) + Vector2(8.0, 8.0)
	if _now > 3.0 and home.distance_to(middle) < SIGHT * 0.75:  # in sight: later
		_away[q] = _now + 4.0
		return
	for i: int in many:
		var b: Beast = Beast.new()
		b.kind = kind
		b.herd = q
		b.home = home
		b.at = home + (Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(6.0, 34.0 if kind == Kind.DEER else 22.0) if i > 0 else Vector2.ZERO)
		if not _free(b.at):
			b.at = home
		b.left = _rng.randf() < 0.5
		b.wait = _rng.randf_range(0.2, 3.0)
		b.t = _rng.randf() * 10.0
		b.mesh = MeshInstance3D.new()
		b.mesh.mesh = Cards3D.unit()
		b.mesh.material_override = _mat
		add_child(b.mesh)
		beasts.append(b)


func _live(b: Beast, walkers: Array[Vector2], delta: float) -> void:
	b.t += delta
	b.wait -= delta
	if b.doing == Doing.FLEE:
		_run(b, delta)
		return
	b.there = minf(b.there + delta * FADE, 1.0)
	for w: Vector2 in walkers:
		if w.distance_to(b.at) < SHY[b.kind]:
			_scare(b, w)
			return
	if b.doing == Doing.STROLL:
		var next: Vector2 = b.at + b.way * PACE[b.kind].x * delta
		if b.wait <= 0.0 or not _free(next):
			b.doing = Doing.REST
			b.wait = _rng.randf_range(1.5, 6.0)
		else:
			b.at = next
	elif b.wait <= 0.0:
		b.doing = Doing.STROLL
		b.wait = _rng.randf_range(0.4, 1.4)
		var back: Vector2 = b.home - b.at
		b.way = back.normalized() if back.length() > 40.0 else Vector2.from_angle(_rng.randf() * TAU)
		b.left = b.way.x < 0.0


## One that takes fright takes its herd with it.
func _scare(b: Beast, of: Vector2) -> void:
	if b.kind == Kind.BIRD:
		Sfx.play(&"birds_up", b.at)
	_away[b.herd] = _now + AWAY
	for o: Beast in beasts:
		if o.herd != b.herd or o.doing == Doing.FLEE:
			continue
		fled += 1
		o.doing = Doing.FLEE
		o.wait = FLEE_SEC - (0.0 if o == b else _rng.randf_range(0.0, 0.25))
		o.t = _rng.randf()
		var off: Vector2 = (o.at - of).normalized() if o.at.distance_to(of) > 1.0 else Vector2.RIGHT
		o.way = off.rotated(_rng.randf_range(-0.45, 0.45))


func _run(b: Beast, delta: float) -> void:
	var step: Vector2 = b.way * PACE[b.kind].y * delta
	var gone: bool = b.wait <= 0.0
	if b.kind == Kind.BIRD:
		b.up += (26.0 + 60.0 * minf((FLEE_SEC - b.wait) * 1.4, 1.0)) * delta
		b.at += step
	else:
		var turn: float = 0.0
		while turn < 2.0 and not (_free(b.at + b.way.rotated(turn) * 14.0) and _free(b.at + b.way.rotated(turn) * step.length())):  # round what stands in the way
			turn = -turn if turn > 0.0 else 0.35 - turn
		if absf(turn) >= 2.0:
			gone = true
		else:
			b.way = b.way.rotated(turn)
			b.at += b.way * PACE[b.kind].y * delta
	b.left = b.way.x < 0.0
	if gone:
		b.there = maxf(b.there - delta * FADE, 0.0)


func _free(p: Vector2) -> bool:
	var c: Vector2i = Vector2i((p / Config.TILE).floor())
	return Rect2i(Vector2i.ZERO, _data.size).has_point(c) and _data.blocked_grid()[c.y * _data.size.x + c.x] == 0


## Its picture: which of the sheet's row, and how high it hops.
func _show(b: Beast) -> void:
	var frame: int = 0
	var hop: float = b.up
	match b.kind:
		Kind.DEER:
			if b.doing == Doing.FLEE:
				frame = 2 + int(b.t * 7.0) % 2
				hop = 3.0 if frame == 2 else 0.0
			elif b.doing == Doing.REST:
				frame = 1 if fmod(b.t, 7.0) < 4.5 else 0
			else:
				hop = float(int(b.t * 5.0) % 2)
		Kind.RABBIT:
			if b.doing == Doing.REST:
				frame = 1 if fmod(b.t, 5.0) < 2.6 else 0
			else:
				var beat: float = fmod(b.t * (4.5 if b.doing == Doing.FLEE else 2.6), 1.0)
				frame = 2 if beat < 0.6 else 1
				hop = roundf(5.0 * sin(PI * minf(beat / 0.6, 1.0)))
		Kind.BIRD:
			if b.doing == Doing.FLEE:
				frame = 2 + int(b.t * 14.0) % 2
			elif b.doing == Doing.REST:
				frame = 1 if fmod(b.t, 1.7) < 0.5 else 0
			else:
				hop = roundf(2.0 * absf(sin(b.t * 14.0)))
	var tall: float = CELL.y / cos(Cards3D.PITCH) * Ground3D.PX
	b.mesh.position = _ground.at(b.at, 0.0) + Vector3(0.0, hop * Ground3D.PX / cos(Cards3D.PITCH), 0.0)
	b.mesh.scale = Vector3(CELL.x * Ground3D.PX * (-1.0 if b.left else 1.0), tall, 1.0)
	b.mesh.set_instance_shader_parameter(&"cell", Vector4(frame * CELL.x, b.kind * CELL.y, CELL.x, CELL.y))
	b.mesh.set_instance_shader_parameter(&"there", b.there)
