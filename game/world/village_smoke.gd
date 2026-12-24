class_name VillageSmoke
extends Node2D
## R93 (view only): the smoke of one chimney: rings of px that rise, drift east, widen and thin out, stepped by the wall clock. It stands in the
## y-sort with its house; `lift` is where the chimney's mouth is from there (SolidStage).

## PROVISIONAL (not in docs; the approved picture's): how many puffs, how long one lives, how far it rises and drifts, its radius at first and in the end.
const PUFFS: int = 5
const LIFE_MS: int = 2640
const STEP_MS: int = 110
const RISE_PX: float = 30.0
const DRIFT_PX: float = 13.0
const RADIUS: Vector2 = Vector2(1.6, 5.6)
const LIGHT: Color = Color8(0xbb, 0xa5, 0x8a)
const DARK: Color = Color8(0xa0, 0x89, 0x73)

var lift: Vector2 = Vector2.ZERO:
	set(v):
		lift = v
		queue_redraw()
var _step: int = -1


func _init() -> void:
	light_mask = Config.LIGHT_LAYER_WORLD
	var n: VisibleOnScreenEnabler2D = VisibleOnScreenEnabler2D.new()
	n.rect = Rect2(-60.0, -140.0, 120.0, 150.0)
	add_child(n)


func _process(_delta: float) -> void:
	var s: int = Time.get_ticks_msec() / STEP_MS
	if s != _step:
		_step = s
		queue_redraw()


func _draw() -> void:
	var start: float = float(posmod(int(position.x) * 37, LIFE_MS)) / LIFE_MS
	for i: int in PUFFS:
		var u: float = fposmod(float(_step * STEP_MS) / LIFE_MS + start + float(i) / PUFFS, 1.0)
		puff(self, lift + Vector2(u * DRIFT_PX + sin(u * 6.0 + i) * 1.5, -u * RISE_PX), lerpf(RADIUS.x, RADIUS.y, u), u, LIGHT, DARK)


## Draws a puff of radius `r` round `c` on `on`: whole at first, thinner by the pixel as its age `u` goes to 1.
static func puff(on: CanvasItem, c: Vector2, r: float, u: float, light: Color, dark: Color) -> void:
	for y: int in range(floori(c.y - r), ceili(c.y + r) + 1):
		for x: int in range(floori(c.x - r), ceili(c.x + r) + 1):
			if Vector2(x, y).distance_squared_to(c) > r * r:
				continue
			if (u >= 0.45 and posmod(x + y, 2) != 0) or (u >= 0.8 and posmod(x, 2) != 0):
				continue
			on.draw_rect(Rect2(x, y, 1.0, 1.0), light if x - c.x + y - c.y < 0.0 else dark)


## A puff of dust at a wall's foot (VillageView._rise): `age` 0 .. 1.
class DustPuff:
	extends Node2D
	const LIGHT: Color = Color8(0xd9, 0xbb, 0x8c)
	const DARK: Color = Color8(0xb5, 0x90, 0x66)
	var age: float = 0.0:
		set(v):
			age = v
			queue_redraw()

	func _draw() -> void:
		if age > 0.0 and age < 1.0:
			VillageSmoke.puff(self, Vector2(0.0, -2.0 - age * 9.0), 3.0 + age * 5.0, age, LIGHT, DARK)
