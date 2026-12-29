class_name PrayerHalo
extends Node2D
## The halo over a heretic whose prayer is under way (the chapel's priest, the procession's: HereticKindsView.at_prayer): it fills with gold, clockwise
## from its back, and is full when the prayer is done. A blow that takes some of the prayer back knocks a piece of the gold off, ivory for a moment.
## The ring on the floor says the same but tall grass hides it; this one stands over the head. Pixels drawn in code (HpBar's colours), unshaded,
## no words. Its name is the players' mark's (PrayerMark): what is so called Cards3D writes over the picture whole. Sizes and times are PROVISIONAL (by eye).

const NAME: StringName = &"PrayerMark"
const RX: int = 7
const RY: int = 4
## With its dark outline, and a px free over it.
const HEIGHT: int = 2 * RY + 4
## The piece knocked off is this long whatever the blow took (a second of forty is one px: nobody would see it), for so many ticks.
const PIECE_PX: int = 5
const PIECE_TICKS: int = 14

static var _ring: Array[Vector2i] = []

## What is shown (tests read it): the px of gold (-1: no halo) and the ticks the knocked off piece still shows.
var lit: int = -1
var piece: int = 0
var _fill: float = -1.0


func _init() -> void:
	name = NAME
	material = FixtureView.unshaded_material()
	light_mask = Config.LIGHT_LAYER_ACTORS
	visible = false


## The halo's px round its middle, in the order they fill.
static func ring() -> Array[Vector2i]:
	if _ring.is_empty():
		for y: int in range(-RY, RY + 1):
			for x: int in range(-RX, RX + 1):
				if _in(x, y, RX + 0.4, RY + 0.4) and not _in(x, y, RX - 1.6, RY - 0.6):
					_ring.append(Vector2i(x, y))
		_ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _turn(a) < _turn(b))
	return _ring


static func _in(x: int, y: int, rx: float, ry: float) -> bool:
	return pow(x / rx, 2) + pow(y / ry, 2) <= 1.0


static func _turn(c: Vector2i) -> float:
	return fposmod(atan2(float(c.x) / RX, -float(c.y) / RY), TAU)


## The px of gold for a prayer come so far (0..1): one at least, and all of them only when it is done.
static func lit_for(fill: float) -> int:
	return clampi(floori(fill * ring().size()), 1, ring().size())


## Its lower edge, the outline included, at `y` from the feet.
func put_bottom(y: int) -> void:
	position.y = float(y - RY - 2)


## Shows a prayer come so far (0..1; below 0: none); `ticks` have gone by since the last time.
func show_fill(fill: float, ticks: int) -> void:
	var was: Vector2i = Vector2i(lit, piece)
	piece = 0 if fill < 0.0 else PIECE_TICKS if fill < _fill else maxi(piece - ticks, 0)
	lit = lit_for(fill) if fill >= 0.0 else -1
	_fill = fill
	visible = lit >= 0
	if was.x != lit or (was.y > 0) != (piece > 0):
		queue_redraw()


func _draw() -> void:
	var px: Array[Vector2i] = ring()
	for c: Vector2i in px:
		draw_rect(Rect2(c - Vector2i(1, 0), Vector2(3, 1)), HpBar.OUTLINE)
		draw_rect(Rect2(c - Vector2i(0, 1), Vector2(1, 3)), HpBar.OUTLINE)
	for i: int in px.size():
		draw_rect(Rect2(px[i], Vector2.ONE), colour_of(i))


## The colour of its px `i`.
func colour_of(i: int) -> Color:
	if i < lit:
		return HpBar.GOLD[0] if ring()[i].y < 0 else HpBar.GOLD[1]
	return HpBar.NOTCH if piece > 0 and i < lit + PIECE_PX else HpBar.LOST
