class_name DeepWays
extends RefCounted
## Where people go in a wide dungeon (Deep3D), from room to room, to the stairs and to the shrine, as it was made: the paving there is worn pale. And the
## soot of the lamps it was made with. PER points to a tile each way.

const PER: int = 4
## IMPL (the look the art was made for): a wall beside a tile makes the way through it longer; how wide a way is (tiles), how far it strays; a lamp's and
## the shrine's soot, how far and how black.
const BY_A_WALL: float = 0.8
const WIDE: float = 0.95
const STRAY: float = 0.45
const LAMP_SOOT: Vector2 = Vector2(1.9, 0.78)
const SHRINE_SOOT: Vector2 = Vector2(1.8, 0.85)

var way: PackedFloat32Array
var soot: PackedFloat32Array
var lumps: FastNoiseLite = FastNoiseLite.new()
var _plan: DeepPlan
var _wide: int
var _deep: int


func _init(plan: DeepPlan) -> void:
	_plan = plan
	_wide = plan.size.x * PER
	_deep = plan.size.y * PER
	way.resize(_wide * _deep)
	soot.resize(_wide * _deep)
	lumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	lumps.fractal_type = FastNoiseLite.FRACTAL_NONE
	lumps.frequency = 1.0
	lumps.seed = 9 if plan.second else 8
	_walk()
	for c: Vector2i in plan.first_lamps:
		_stamp(soot, Vector2(c.x + 0.5, c.y + 1.5), LAMP_SOOT.x, LAMP_SOOT.y)
	if plan.shrine.has_area():
		for x: float in [0.1, 2.9] as Array[float]:
			_stamp(soot, Vector2(plan.shrine.position) + Vector2(x, 1.6), SHRINE_SOOT.x, SHRINE_SOOT.y)


func _net() -> AStarGrid2D:
	var net: AStarGrid2D = AStarGrid2D.new()
	net.region = Rect2i(Vector2i.ZERO, _plan.size)
	net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	for y: int in _plan.size.y:
		for x: int in _plan.size.x:
			var shut: bool = not _plan.made(x, y) or not _plan.made(x, y - 1)
			net.set_point_solid(Vector2i(x, y), shut)
			if shut:
				continue
			var walls: int = 0
			for q: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -2)] as Array[Vector2i]:
				walls += int(not _plan.made(x + q.x, y + q.y))
			net.set_point_weight_scale(Vector2i(x, y), 1.0 + walls * BY_A_WALL)
	return net


func _walk() -> void:
	var net: AStarGrid2D = _net()
	var ends: Array[Vector2i] = []
	for r: Rect2i in _plan.rooms:
		ends.append(Vector2i(Vector2(r.position) + Vector2(r.size) / 2.0))
	for i: int in ends.size():
		_leg(net, ends[i], ends[(i + 1) % ends.size()])
	if _plan.stairs.has_area() and _plan.arrival_room >= 0:
		_leg(net, _plan.stairs.position + Vector2i(0, 1), ends[_plan.arrival_room])
	if _plan.shrine.has_area() and _plan.shrine_room >= 0:
		_leg(net, _plan.shrine.position + Vector2i(1, _plan.shrine.size.y), ends[_plan.shrine_room])


func _leg(net: AStarGrid2D, from: Vector2i, to: Vector2i) -> void:
	if not net.is_point_solid(from) and not net.is_point_solid(to):
		_tread(net.get_point_path(from, to))


func _tread(line: PackedVector2Array) -> void:
	for i: int in line.size():
		line[i] += Vector2(0.5, 0.5)
	for turn: int in 3:  # feet cut corners
		var smooth: PackedVector2Array = line.duplicate()
		for i: int in range(1, line.size() - 1):
			smooth[i] = (line[i - 1] + line[i] * 1.5 + line[i + 1]) / 3.5
		line = smooth
	for i: int in range(1, line.size()):
		for k: int in 4:
			var c: Vector2 = line[i - 1].lerp(line[i], k / 4.0)
			c += Vector2(lumps.get_noise_2d(c.x * 0.31, c.y * 0.31 + 40.0), lumps.get_noise_2d(c.x * 0.31 + 90.0, c.y * 0.31)) * STRAY
			_stamp(way, c, WIDE + 0.25 * lumps.get_noise_2d(c.x * 0.2, c.y * 0.2 - 70.0), 1.0)


func _stamp(on: PackedFloat32Array, c: Vector2, reach: float, much: float) -> void:
	for y: int in range(maxi(0, int((c.y - reach) * PER)), mini(_deep, int((c.y + reach) * PER) + 1)):
		for x: int in range(maxi(0, int((c.x - reach) * PER)), mini(_wide, int((c.x + reach) * PER) + 1)):
			var v: float = much * smoothstep(reach, reach * 0.25, Vector2((x + 0.5) / PER, (y + 0.5) / PER).distance_to(c))
			if v > on[y * _wide + x]:
				on[y * _wide + x] = v
