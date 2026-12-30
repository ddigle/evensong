class_name HpBar
extends RefCounted
## The small bars over figures and things (view only): a heretic's, a creature's and a shrine's HP, a downed
## player's bleed-out and revive, a meditation's progress, a hurt friend's HP. The inside plus 1 px round it, drawn
## like the pictures: the figures' dark outline with its corner pixels cut, the fill's top row lit, what is lost a dark red-brown (not
## black, so a nearly empty bar still reads as a bar over the dark dungeon). Colours: assets/concept/05-ui/fable-marks.

const OUTLINE: Color = Color8(0x19, 0x10, 0x0f)
const LOST: Color = Color8(0x58, 0x2e, 0x26)
## [the lit top row, the rest] of a fill: a foe's HP, the bleed-out, the revive and other faith-gold fills.
const FOE: Array[Color] = [Color8(0xdd, 0x19, 0x23), Color8(0xbc, 0x01, 0x0e)]
const BLEED: Array[Color] = [Color8(0xd7, 0x80, 0x4e), Color8(0xbf, 0x5e, 0x3d)]
const GOLD: Array[Color] = [Color8(0xfb, 0xe1, 0x79), Color8(0xf6, 0xbd, 0x13)]
## Playtest together-1: a hurt friend's HP, in ivory (not a foe's red, so a friend never reads as an enemy).
const ALLY: Array[Color] = [Color8(0xf9, 0xed, 0xd5), Color8(0xf1, 0xdd, 0xb3)]
## A rare creature's capture notch: an ivory line over the bar's inside, standing NOTCH_UP px out of its top (outlined there), so it is seen
## over the fill and over the lost part alike.
const NOTCH: Color = Color8(0xf9, 0xed, 0xd5)
const NOTCH_UP: int = 2


## A bar on `node` with its outer top-left at `at`: `inner` px inside, `fill` px of it full, in `ramp`.
static func paint(node: CanvasItem, at: Vector2, inner: Vector2i, fill: int, ramp: Array[Color]) -> void:
	frame(node, at, inner + Vector2i(2, 2))
	node.draw_rect(Rect2(at + Vector2.ONE, Vector2(inner)), LOST)
	fill_rows(node, at + Vector2.ONE, Vector2i(fill, inner.y), ramp)


## The dark box of `size` px with its corner pixels cut.
static func frame(node: CanvasItem, at: Vector2, size: Vector2i) -> void:
	node.draw_rect(Rect2(at + Vector2(1, 0), Vector2(size.x - 2, size.y)), OUTLINE)
	node.draw_rect(Rect2(at + Vector2(0, 1), Vector2(size.x, size.y - 2)), OUTLINE)


## The box's edge over again in `color` (a friend near the end: CombatView.friend_beat).
static func edge(node: CanvasItem, at: Vector2, size: Vector2i, color: Color) -> void:
	for y: int in [0, size.y - 1]:
		node.draw_rect(Rect2(at + Vector2(1, y), Vector2(size.x - 2, 1)), color)
	for x: int in [0, size.x - 1]:
		node.draw_rect(Rect2(at + Vector2(x, 1), Vector2(1, size.y - 2)), color)


## A fill of `size` px: its top row lit.
static func fill_rows(node: CanvasItem, at: Vector2, size: Vector2i, ramp: Array[Color]) -> void:
	if size.x <= 0:
		return
	node.draw_rect(Rect2(at, Vector2(size)), ramp[1])
	node.draw_rect(Rect2(at, Vector2(size.x, 1)), ramp[0])


## The notch at inside column `x` of a bar painted at `at`.
static func notch(node: CanvasItem, at: Vector2, inner: Vector2i, x: int) -> void:
	var top: Vector2 = at + Vector2(1 + x, 1 - NOTCH_UP)
	node.draw_rect(Rect2(top + Vector2(-1, 0), Vector2(3, NOTCH_UP - 1)), OUTLINE)
	node.draw_rect(Rect2(top + Vector2(0, -1), Vector2(1, 1)), OUTLINE)
	node.draw_rect(Rect2(top, Vector2(1, inner.y + NOTCH_UP)), NOTCH)
