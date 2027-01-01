class_name WarnMask
extends Node2D
## View only: where the warnings that DeepWarn draws over the ground lie, on the flat picture of the signs (Flat3D.signs). What grows before a warning, the trees' shade and
## what else lies there ask that picture and give way (warned.gdshaderinc, town/told.gdshaderinc). Nothing of it is seen: signed.gdshaderinc knows its colour.
## Of a shape that fills up it is the edge and as much as is full, so that flowers part as it comes, and not all of them at once.

const MARK: Color = Color(0.0, 0.0, 1.0)  ## IMPL: signed.gdshaderinc's `unseen`
const EDGE: float = 3.0  ## IMPL: how wide (px) a line is here: warn.gdshaderinc's and the dots beside it

var signs: Array[DeepSign] = []


func _init() -> void:
	visibility_layer = Flat3D.SIGNS


func show_all(all: Array[DeepSign]) -> void:
	if all.is_empty() and signs.is_empty():
		return
	signs = all
	queue_redraw()


func _draw() -> void:
	for s: DeepSign in signs:
		match s.shape:
			DeepSign.Shape.LINE, DeepSign.Shape.LINK:
				draw_line(s.at, s.at + s.dir * s.length, MARK, EDGE)
			DeepSign.Shape.LANE:
				_lane(s)
			DeepSign.Shape.ARC:
				var half: float = deg_to_rad(s.arc_deg) / 2.0
				var from: float = s.dir.angle() - half
				draw_arc(s.at, s.wide, from, from + half * 2.0, 32, MARK, EDGE)
				for way: float in [from, from + half * 2.0] as Array[float]:
					draw_line(s.at, s.at + Vector2.from_angle(way) * s.wide, MARK, EDGE)
				if s.fill * s.wide > 1.0:
					var full: PackedVector2Array = [s.at]
					for i: int in 17:
						full.append(s.at + Vector2.from_angle(from + half * 2.0 * i / 16.0) * s.wide * s.fill)
					draw_colored_polygon(full, MARK)
			DeepSign.Shape.CIRCLE, DeepSign.Shape.OVAL:
				draw_arc(s.at, s.wide, 0.0, TAU, 48, MARK, EDGE)
				if s.fill * s.wide > 1.0:
					draw_circle(s.at, s.wide * s.fill, MARK)
			DeepSign.Shape.RING:
				draw_arc(s.at, s.wide, 0.0, TAU, 48, MARK, EDGE - 1.0)


func _lane(s: DeepSign) -> void:
	var aside: Vector2 = s.dir.orthogonal() * s.wide
	var end: Vector2 = s.at + s.dir * s.length
	for side: Vector2 in [aside, -aside] as Array[Vector2]:
		draw_line(s.at + side, end + side, MARK, EDGE)
	if s.round_ends:
		var back: float = s.dir.angle() + PI / 2.0
		draw_arc(s.at, s.wide, back, back + PI, 16, MARK, EDGE)
		draw_arc(end, s.wide, back + PI, back + TAU, 16, MARK, EDGE)
	else:
		draw_line(end - aside, end + aside, MARK, EDGE)
	var caps: float = s.wide if s.round_ends else 0.0
	var full: float = (s.length + caps * 2.0) * s.fill - caps  # as warn.gdshaderinc fills it: from behind its start till beyond its end
	draw_line(s.at, s.at + s.dir * clampf(full, 0.0, s.length), MARK, s.wide * 2.0)
	if s.round_ends and full > 0.0:
		draw_circle(s.at, s.wide, MARK)
	if s.round_ends and full > s.length:
		draw_circle(end, s.wide, MARK)
