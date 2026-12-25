class_name VillageSmoke
extends Node2D
## R93 (view only): where a chimney of the oak village smokes: it shows with its house. view3d/view3d.gd draws the smoke (particles).


## A puff of dust at a wall's foot (VillageView._rise): `age` 0 .. 1.
class DustPuff:
	extends Node2D
	const LIGHT: Color = Color8(0xd9, 0xbb, 0x8c)
	const DARK: Color = Color8(0xb5, 0x90, 0x66)
	var age: float = 0.0:
		set(v):
			age = v
			queue_redraw()

	## A round puff: whole at first, thinner by the pixel as it ages.
	func _draw() -> void:
		if age <= 0.0 or age >= 1.0:
			return
		var c: Vector2 = Vector2(0.0, -2.0 - age * 9.0)
		var r: float = 3.0 + age * 5.0
		for y: int in range(floori(c.y - r), ceili(c.y + r) + 1):
			for x: int in range(floori(c.x - r), ceili(c.x + r) + 1):
				if Vector2(x, y).distance_squared_to(c) > r * r:
					continue
				if (age >= 0.45 and posmod(x + y, 2) != 0) or (age >= 0.8 and posmod(x, 2) != 0):
					continue
				draw_rect(Rect2(x, y, 1.0, 1.0), LIGHT if x - c.x + y - c.y < 0.0 else DARK)
