class_name TracksView
extends Node2D
## A rare creature's tracks on the ground (RareTracks): drawn in code, some ten px each. It lies among the ground's pictures, below the decals and the
## entities, so the hour lights it like the grass.

## PROVISIONAL (by eye): the pressed ground and the shimmer the kind leaves in it, and how plain both are at the most.
const PRESSED: Color = Color(0.13, 0.1, 0.1, 0.8)
const SHIMMER: Dictionary[StringName, Color] = {&"lamp_fox": Color(1.0, 0.82, 0.42, 0.95), &"silver_stag": Color(0.88, 0.95, 1.0, 0.95),
	&"ash_owl": Color(0.86, 0.82, 0.95, 0.95)}
## Each kind's print, its toes to the right: what is pressed, and what shimmers (px, from the print's middle).
const PRINTS: Dictionary[StringName, Array] = {
	&"lamp_fox": [[Rect2(-4, -2, 4, 4), Rect2(-3, -3, 2, 6)], [Rect2(1, -4, 2, 2), Rect2(3, -1, 2, 2), Rect2(1, 2, 2, 2)]],
	&"silver_stag": [[Rect2(-4, -3, 4, 2), Rect2(-4, 1, 4, 2)], [Rect2(0, -3, 3, 2), Rect2(0, 1, 3, 2)]],
	&"ash_owl": [[Rect2(-4, -1, 6, 2)], [Rect2(1, -4, 2, 2), Rect2(3, -1, 2, 2), Rect2(1, 2, 2, 2)]],
}

var kind: StringName = &""
var prints: Array[RareTracks.Print] = []


func _init() -> void:
	name = &"RareTracks"


## Shows `p_prints` of a `p_kind`, `plain` (0..1) of their strength.
func show_prints(p_kind: StringName, p_prints: Array[RareTracks.Print], plain: float) -> void:
	visible = plain > 0.0 and not p_prints.is_empty()
	modulate.a = plain
	if p_kind != kind or p_prints != prints:
		kind = p_kind
		prints = p_prints
		queue_redraw()


func _draw() -> void:
	if kind.is_empty():
		return
	for p: RareTracks.Print in prints:
		for part: int in 2:
			var dots: Dictionary[Vector2, bool] = {}  # each px once, however the print is turned
			var rects: Array = PRINTS[kind][part]
			for r: Rect2 in rects:
				for y: int in int(r.size.y) * 2:
					for x: int in int(r.size.x) * 2:
						dots[(p.at + (r.position + Vector2(x + 0.5, y + 0.5) / 2.0).rotated(p.way.angle())).floor()] = true
			for px: Vector2 in dots:
				draw_rect(Rect2(px, Vector2.ONE), PRESSED if part == 0 else SHIMMER[kind])
