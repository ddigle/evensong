class_name TracksView
extends Node2D
## A rare creature's tracks on the ground (RareTracks): drawn in code, a few px each. It lies among the ground's pictures, below the decals and the
## entities, so the hour lights it like the grass.

## PROVISIONAL (by eye): the pressed ground and the faint shimmer the kind leaves in it, and how plain both are at the most.
const PRESSED: Color = Color(0.16, 0.13, 0.12, 0.7)
const SHIMMER: Dictionary[StringName, Color] = {&"lamp_fox": Color(1.0, 0.8, 0.45, 0.75), &"silver_stag": Color(0.86, 0.93, 1.0, 0.75),
	&"ash_owl": Color(0.8, 0.78, 0.86, 0.75)}
## Each kind's print, its toes to the right: the pressed px, and those that shimmer (from the print's middle).
const PRINTS: Dictionary[StringName, Array] = {
	&"lamp_fox": [[Vector2(-1, -1), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 0), Vector2(0, 1), Vector2(-1, 1)], [Vector2(2, -2), Vector2(3, 0), Vector2(2, 2)]],
	&"silver_stag": [[Vector2(-2, -1), Vector2(-1, -1), Vector2(0, -1), Vector2(-2, 1), Vector2(-1, 1), Vector2(0, 1)], [Vector2(1, -1), Vector2(2, -1), Vector2(1, 1), Vector2(2, 1)]],
	&"ash_owl": [[Vector2(-2, 0), Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0)], [Vector2(1, -2), Vector2(2, 0), Vector2(1, 2)]],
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
			var px_of: Array = PRINTS[kind][part]
			for px: Vector2 in px_of:
				draw_rect(Rect2((p.at + px.rotated(p.way.angle())).round(), Vector2.ONE), PRESSED if part == 0 else SHIMMER[kind])
