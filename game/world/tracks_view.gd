class_name TracksView
extends Node2D
## A rare creature's tracks on the ground (RareTracks): drawn in code, some ten px each. It lies among the ground's pictures, below the decals and the
## entities, so the hour lights it like the grass.

## PROVISIONAL (by eye): the pressed ground round a print, the shimmer the kind leaves in it, and how plain both are at the most.
const PRESSED: Color = Color(0.13, 0.1, 0.1, 0.7)
const SHIMMER: Dictionary[StringName, Color] = {&"lamp_fox": Color(1.0, 0.76, 0.32, 0.9), &"silver_stag": Color(0.7, 0.86, 1.0, 0.9),
	&"ash_owl": Color(0.78, 0.7, 0.98, 0.9)}
## Each kind's print, its toes up: # shimmers, and the px round it are pressed. (Plain Arrays: see ItemIcons.MAPS.)
const PRINTS: Dictionary[StringName, Array] = {
	&"lamp_fox": [
		"..#...#..",
		"..#...#..",
		"#.......#",
		"#..###..#",
		"..#####..",
		"..##.##.."],
	&"silver_stag": [
		"..#.#..",
		".##.##.",
		"###.###",
		"###.###",
		"###.###",
		".##.##."],
	&"ash_owl": [
		"#...#...#",
		".#..#..#.",
		"..#.#.#..",
		"...###...",
		"....#....",
		"....#...."],
}
const BESIDE: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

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
		var lit: Dictionary[Vector2i, bool] = lit_px(kind, p.way.angle())
		var pressed: Dictionary[Vector2i, bool] = {}
		for px: Vector2i in lit:
			draw_rect(Rect2(p.at + Vector2(px), Vector2.ONE), SHIMMER[kind])
			for d: Vector2i in BESIDE:
				if not lit.has(px + d):
					pressed[px + d] = true
		for px: Vector2i in pressed:
			draw_rect(Rect2(p.at + Vector2(px), Vector2.ONE), PRESSED)


## The px of `p_kind`'s print that shimmer (from its middle), its toes towards `angle`: each px of the ground asks the picture, so none is left out.
static func lit_px(p_kind: StringName, angle: float) -> Dictionary[Vector2i, bool]:
	var rows: Array = PRINTS[p_kind]
	var first: String = rows[0]
	var size: Vector2i = Vector2i(first.length(), rows.size())
	var out: Dictionary[Vector2i, bool] = {}
	var far: int = ceili(Vector2(size).length() / 2.0)
	for y: int in range(-far, far):
		for x: int in range(-far, far):
			var from: Vector2i = Vector2i((Vector2(x + 0.5, y + 0.5).rotated(-angle - PI / 2.0) + Vector2(size) / 2.0).floor())
			if not Rect2i(Vector2i.ZERO, size).has_point(from):
				continue
			var row: String = rows[from.y]
			if row[from.x] == "#":
				out[Vector2i(x, y)] = true
	return out
