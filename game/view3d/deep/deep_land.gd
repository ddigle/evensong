class_name DeepLand
extends RefCounted
## The map of a wide dungeon's land for its rock (rock.gdshader, cut.gdshader): how deep a place lies in the rock, for there it sinks into the dark, and the
## light of the lamps in the air over it. One point a tile, PAST tiles beyond the map. And the dark teeth that stand in the deep rock south of a floor
## (far.gdshader): they frame the picture's lower edge.

const PAST: int = 16
## IMPL (the look the art was made for): how deep it counts (tiles), how far a lamp lights the air.
const DEEPEST: float = 6.5
const AIR: float = 6.5
const TEETH_SHEET: Vector2 = Vector2(704, 284)
const TOOTH: Rect2 = Rect2(0, 192, 80, 92)  ## the first of TEETH_KINDS, TOOTH_APART dots to the next
const TOOTH_APART: float = 88.0
const TEETH_KINDS: float = 8.0
const TEETH: float = 0.27
const TOOTH_TINT: Array[Color] = [Color(1.15, 1.05, 1.05), Color(0.62, 0.62, 0.66)]
const SLOPE: float = 0.625  ## the camera's (tilt 32): so much lower a tooth must be for each tile nearer to the floor, or it hides some of it

var plan: DeepPlan
var picture: Image
var size: Vector2i
var _deep: PackedFloat32Array


func _init(p_plan: DeepPlan) -> void:
	plan = p_plan
	size = plan.size + Vector2i.ONE * 2 * PAST
	_deep.resize(size.x * size.y)


## The frame's place in tiles: its corner, its size.
func frame() -> Vector4:
	return Vector4(-PAST, -PAST, size.x, size.y)


## All of it from the plan as it is, there and back.
func measure() -> void:
	for y: int in size.y:
		for x: int in size.x:
			_deep[y * size.x + x] = 9.0 if plan.rock(x - PAST, y - PAST) else 0.0
	for back: bool in [false, true] as Array[bool]:
		var s: int = 1 if back else -1
		for i: int in _deep.size():
			var k: int = _deep.size() - 1 - i if back else i
			var x: int = k % size.x
			var y: int = k / size.x
			var v: float = _deep[k]
			if x + s >= 0 and x + s < size.x:
				v = minf(v, _deep[k + s] + 1.0)
			if y + s >= 0 and y + s < size.y:
				v = minf(v, _deep[k + s * size.x] + 1.0)
				if x > 0:
					v = minf(v, _deep[k + s * size.x - 1] + 1.41)
				if x < size.x - 1:
					v = minf(v, _deep[k + s * size.x + 1] + 1.41)
			_deep[k] = v


func deep(x: int, y: int) -> float:
	var u: int = x + PAST
	var v: int = y + PAST
	return _deep[v * size.x + u] if u >= 0 and v >= 0 and u < size.x and v < size.y else 9.0


func paint(lamps: Array[DeepLamps.Lamp]) -> void:
	var light: PackedVector3Array = []
	light.resize(_deep.size())
	for l: DeepLamps.Lamp in lamps:
		var tint: Color = l.tint.srgb_to_linear()
		var at: Vector2 = Vector2(l.at.x, l.at.z) + Vector2.ONE * PAST
		for y: int in range(maxi(0, int(at.y - AIR)), mini(size.y, int(at.y + AIR) + 1)):
			for x: int in range(maxi(0, int(at.x - AIR)), mini(size.x, int(at.x + AIR) + 1)):
				var r: float = Vector2(at.x - x - 0.5, at.y - y - 0.5).length() / AIR
				if r < 1.0:
					light[y * size.x + x] += Vector3(tint.r, tint.g, tint.b) * (l.force * (1.0 - r) * (1.0 - r))
	picture = Image.create(size.x, size.y, false, Image.FORMAT_RGBAH)
	for k: int in _deep.size():
		picture.set_pixel(k % size.x, k / size.x, Color(light[k].x, light[k].y, light[k].z, clampf((_deep[k] - 0.5) / DEEPEST, 0.0, 1.0)))


func teeth() -> DeepBag:
	var out: DeepBag = DeepBag.new()
	for y: int in plan.size.y + 12:
		for x: int in range(-10, plan.size.x + 10):
			if DeepPlan.hash01(x + 71, y + 613) > TEETH or not plan.rock(x, y):
				continue
			var n: int = 0
			while n < 13 and plan.rock(x, y - n):
				n += 1
			if plan.turned and n >= 5:  # the floors that lie behind it are those to the west and the north-west too
				n = mini(n, 1 + mini(plan.steps_to_floor(x, y, Vector2i(-1, 0), 12), plan.steps_to_floor(x, y, Vector2i(-1, -1), 12)))
			if n < 5 or n > 12 or minf(deep(x - 1, y), deep(x + 1, y)) < 3.0:
				continue
			var at: Vector2 = Vector2(x + 0.5, y + 0.2 + 0.6 * DeepPlan.hash01(x * 3 + 1, y + 88))
			var foot: float = minf(plan.high(x, y).x, plan.high_at(at))
			var tall: float = minf(SLOPE * (n - 0.5) - foot - 0.12, 2.9) * (0.8 + 0.2 * DeepPlan.hash01(x, y + 19))
			if tall >= 0.38:
				_tooth(out, Vector3(at.x, foot - 0.1, at.y), tall, int(DeepPlan.hash01(x + 9, y) * TEETH_KINDS))
	return out


func _tooth(out: DeepBag, at: Vector3, tall: float, look: int) -> void:
	var half: float = tall * TOOTH.size.x / TOOTH.size.y / 2.0
	var from: Vector2 = (TOOTH.position + Vector2(look * TOOTH_APART, 0)) / TEETH_SHEET
	var to: Vector2 = from + TOOTH.size / TEETH_SHEET
	var tint: Color = Color(Color.WHITE if plan.third else TOOTH_TINT[int(plan.second)], fposmod(at.x * 0.37 + at.z * 0.71, 1.0))
	var p: PackedVector3Array = [at + Vector3(-half, tall, 0), at + Vector3(half, tall, 0), at + Vector3(half, 0, 0), at + Vector3(-half, 0, 0)]
	var uv: PackedVector2Array = [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]
	for i: int in [0, 1, 2, 0, 2, 3] as Array[int]:
		out.corner(p[i], Vector3.UP, uv[i], Vector2.ZERO, tint)
