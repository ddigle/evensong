class_name TracksView
extends Node2D
## A rare creature's tracks on the ground (RareTracks): drawn in code, some ten px each. It lies among the ground's pictures, below the decals and the
## entities, so the hour lights it like the grass. Through a camera of whole dots Prints3D draws them, of what is said here.

## PROVISIONAL (by eye): the pressed ground of a print, the shimmer the kind leaves round it, and how plain both are at the most.
const PRESSED: Color = Color(0.11, 0.08, 0.09, 0.78)
const SHIMMER: Dictionary[StringName, Color] = {&"lamp_fox": Color(1.0, 0.76, 0.32, 0.85), &"silver_stag": Color(0.7, 0.86, 1.0, 0.85),
	&"ash_owl": Color(0.78, 0.7, 0.98, 0.85)}
## Each kind's print, its toes up: # is pressed, and the px round it shimmer (all of it shimmering, a print was a paving stone).
## An odd number of px each way: they turn about the middle one. (Plain Arrays: see ItemIcons.MAPS.)
const PRINTS: Dictionary[StringName, Array] = {
	&"lamp_fox": [
		"..#...#..",
		"..#...#..",
		"#.......#",
		"#..###..#",
		"...###...",
		"..#####..",
		"..##.##.."],
	&"silver_stag": [
		"..#.#..",
		"..#.#..",
		".##.##.",
		".##.##.",
		"###.###",
		"###.###",
		".#...#."],
	&"ash_owl": [
		"....#....",
		"....#....",
		"#...#...#",
		"##..#..##",
		".##.#.##.",
		"..#####..",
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
	if kind.is_empty() or MapCam.now.dotted:  # there Prints3D draws them
		return
	for p: RareTracks.Print in prints:
		var pressed: Dictionary[Vector2i, bool] = pressed_px(kind, p.way.angle())
		var round_it: Dictionary[Vector2i, bool] = {}
		for px: Vector2i in pressed:
			draw_rect(Rect2(p.at + Vector2(px), Vector2.ONE), PRESSED)
			for d: Vector2i in BESIDE:
				if not pressed.has(px + d):
					round_it[px + d] = true
		for px: Vector2i in round_it:
			draw_rect(Rect2(p.at + Vector2(px), Vector2.ONE), SHIMMER[kind])


## The px of `p_kind`'s print that are pressed (from its middle), its toes towards `angle`: each px of the ground asks the picture, so none is left out.
static func pressed_px(p_kind: StringName, angle: float) -> Dictionary[Vector2i, bool]:
	var rows: Array = PRINTS[p_kind]
	var first: String = rows[0]
	var size: Vector2i = Vector2i(first.length(), rows.size())
	var out: Dictionary[Vector2i, bool] = {}
	var far: int = ceili(Vector2(size).length() / 2.0)
	for y: int in range(-far, far + 1):
		for x: int in range(-far, far + 1):
			var from: Vector2i = Vector2i((Vector2(x, y).rotated(-angle - PI / 2.0) + Vector2(size) / 2.0).floor())
			if not Rect2i(Vector2i.ZERO, size).has_point(from):
				continue
			var row: String = rows[from.y]
			if row[from.x] == "#":
				out[Vector2i(x, y)] = true
	return out
