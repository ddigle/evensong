class_name SpeechBubble
extends Node2D
## R92: what someone says, over its head: an ivory bubble (the merchant's prompt's colours, brief §4) with dark Galmuri9 letters at their own
## pixel size (UiText), wrapped at Config.BUBBLE_TEXT_W, unshaded so it reads at night, over every figure. The node stands at the speaker's
## head: the point under the bubble stays there, the bubble itself slides to keep inside the screen (box) and beside the local player's own figure (aside), who would be gone under what is
## said to him by someone south of him. It goes by itself after a time from
## the text's length (seconds_for).

const PAD: Vector2i = Vector2i(6, 4)
## IMPL: the point under it, px high.
const POINT: int = 4
## PROVISIONAL (by eye): how far it leans to a speaker the bubble does not stand over, and so many px higher it is then.
const LEAN: int = 12
const LONGER: int = 3
const PAPER: Color = Color8(0xef, 0xe3, 0xc6)
const EDGE: Color = Color8(0x1a, 0x17, 0x14)
const SHADE: Color = Color8(0xd2, 0xbf, 0x9a)
const INK: Color = Color8(0x3a, 0x28, 0x1e)
## PROVISIONAL (view only): what is kept clear of the local player's figure, from his feet: half as wide, and as high; with a gap round it.
const HIM: Vector2i = Vector2i(12, 34)
const GAP: int = 3
## PROVISIONAL: it changes sides once the other is nearer by so much, and slides there at so many px a second.
const STAY_PX: int = 32
const SLIDE: float = 600.0

var lines: PackedStringArray = []
var left: float = 0.0
## Whether the last line was there for all of its time (false: it is there still, or somebody or something cut it short).
var told: bool = false
## How far it stands aside now (px, + east), and that it was only just said: then it is there at once.
var _by: float = 0.0
var _new: bool = true


func _init() -> void:
	name = &"Bubble"
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	z_as_relative = false
	z_index = Config.FEEL_Z - 1
	process_priority = 100  # after the camera, so it never trails the screen's edge
	visible = false


## Who spoke last, in any world: nobody else does while a new line comes up beside it (`say`).
static var _last: SpeechBubble = null


## Whether somebody who stands in `place` speaks: who has something to say of his own accord waits for that.
static func anyone(place: Node) -> bool:
	return is_instance_valid(_last) and _last.visible and _last._place() == place and not _last.get_parent().is_queued_for_deletion()


## Where the speaker stands (the world's entities).
func _place() -> Node:
	return get_parent().get_parent() if get_parent() != null else null


func say(text: String) -> void:
	if is_instance_valid(_last) and _last != self and _last._place() == _place():
		_last.hush()
	_last = self
	lines = lines_of(text)
	left = seconds_for(text)
	told = false
	_new = true
	visible = not lines.is_empty()
	modulate.a = 1.0
	queue_redraw()


func hush() -> void:
	left = 0.0
	visible = false


func talking() -> bool:
	return visible


func _process(delta: float) -> void:
	if not visible:
		return
	left -= delta
	if left <= 0.0:
		hush()
		told = true
		return
	modulate.a = clampf(left / Config.BUBBLE_FADE_SEC, 0.0, 1.0)
	var screen: Rect2i = _screen()
	var to: float = aside(box(size_of(lines), Vector2i.ZERO, screen), screen, _him(), 0 if _new else signi(roundi(_by)))
	_by = to if _new else move_toward(_by, to, delta * SLIDE)
	_new = false
	queue_redraw()


## `text` in as few lines as Config.BUBBLE_TEXT_W allows, those as even as they go (no word left alone on the last).
static func lines_of(text: String) -> PackedStringArray:
	var out: PackedStringArray = UiText.wrap(text, Config.BUBBLE_TEXT_W)
	for w: int in range(Config.BUBBLE_TEXT_W - 4, Config.BUBBLE_TEXT_W / 3, -4):
		var tighter: PackedStringArray = UiText.wrap(text, w)
		if tighter.size() > out.size():
			break
		out = tighter
	return out


## How long `text` stays (seconds).
static func seconds_for(text: String) -> float:
	return Config.BUBBLE_BASE_SEC + Config.BUBBLE_CHAR_SEC * text.length()


## The bubble's size round `p_lines` (px, without its point).
static func size_of(p_lines: PackedStringArray) -> Vector2i:
	var w: int = 0
	for line: String in p_lines:
		w = maxi(w, UiText.width(line))
	return Vector2i(w, p_lines.size() * UiText.LINE) + PAD * 2


## Where a bubble of `size` stands for a speaker's head at `at` inside `screen` (one space for all): centred over it, slid to keep
## Config.BUBBLE_MARGIN_PX from the screen's edges.
static func box(size: Vector2i, at: Vector2i, screen: Rect2i) -> Rect2i:
	var free: Rect2i = screen.grow(-Config.BUBBLE_MARGIN_PX)
	var p: Vector2i = at - Vector2i(size.x / 2, size.y + POINT)
	p.x = maxi(mini(p.x, free.end.x - size.x), free.position.x)
	p.y = maxi(mini(p.y, free.end.y - size.y), free.position.y)
	return Rect2i(p, size)


## How far (px, + east) a bubble at `b` goes to leave `him` (the local player's figure) clear, inside `screen`: the shorter way, or the `side`
## (-1, 1; 0: none) it already stands on unless that is much the longer. With room on neither side, as far as it can to the one with more.
static func aside(b: Rect2i, screen: Rect2i, him: Rect2i, side: int = 0) -> int:
	if not b.intersects(him):
		return 0
	var free: Rect2i = screen.grow(-Config.BUBBLE_MARGIN_PX)
	var west: int = him.position.x - b.end.x
	var east: int = him.end.x - b.position.x
	var west_over: int = maxi(free.position.x - (b.position.x + west), 0)
	var east_over: int = maxi(b.end.x + east - free.end.x, 0)
	if west_over == east_over:
		return east - east_over if east + west <= side * STAY_PX else west + west_over
	return west + west_over if west_over < east_over else east - east_over


## Where the point of a bubble at `b` leaves it and where it ends (x; the speaker's head is at 0): straight down over him, leaning to him from beside him.
static func point_of(b: Rect2i) -> Vector2i:
	var foot: int = clampi(0, b.position.x + POINT + 2, b.end.x - POINT - 3)
	return Vector2i(foot, roundi(move_toward(foot, 0, LEAN)))


## The local player's figure as the 3D view shows it, in this node's space (empty: it is not on).
func _him() -> Rect2i:
	if View3D.live == null or not is_instance_valid(View3D.live.cards.hero):
		return Rect2i()
	var cards: Cards3D = View3D.live.cards
	var foot: Vector2i = Vector2i((cards.hero_at - cards.up_of(cards.hero_at) - shown_at()).round())
	return Rect2i(foot - Vector2i(HIM.x, HIM.y), Vector2i(HIM.x * 2, HIM.y)).grow(GAP)


## Where it is drawn now, in this node's space.
func place() -> Rect2i:
	var b: Rect2i = box(size_of(lines), Vector2i.ZERO, _screen())
	return Rect2i(b.position + Vector2i(roundi(_by), 0), b.size)


## Where the 3D view's upper picture has it: moved over the speaker's head there (Cards3D.up_of).
func shown_at() -> Vector2:
	var speaker: Node2D = get_parent() as Node2D
	return global_position - (View3D.live.cards.up_of(speaker.global_position, Cards3D.HEAD) if speaker != null else Vector2.ZERO)


## What the screen shows, in this node's space.
func _screen() -> Rect2i:
	if View3D.live != null:  # R96: the 3D view sees farther up
		var at: Vector2 = shown_at()
		var r: Rect2 = View3D.live.seen_px(at.y)
		if MapCam.now.share > 0.0:  # R112: that camera sees much less across the nearer it looks: no wider than at the foot of a bubble the top pushed down
			r = View3D.live.seen_px(maxf(at.y, r.position.y + Config.BUBBLE_MARGIN_PX + size_of(lines).y))
		return Rect2i(Vector2i((r.position - at).ceil()), Vector2i(r.size.floor()))
	var seen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	return Rect2i(Vector2i((seen.position - global_position).ceil()), Vector2i(seen.size.floor()))


func _draw() -> void:
	if lines.is_empty():
		return
	var b: Rect2i = place()
	# the edge with its corners cut, the paper, a shade along its foot
	draw_rect(Rect2i(b.position + Vector2i(1, 0), b.size - Vector2i(2, 0)), EDGE)
	draw_rect(Rect2i(b.position + Vector2i(0, 1), b.size - Vector2i(0, 2)), EDGE)
	draw_rect(b.grow(-1), PAPER)
	draw_rect(Rect2i(b.position.x + 1, b.end.y - 2, b.size.x - 2, 1), SHADE)
	# the point, under the bubble only (a bubble pushed down by the screen's top has none)
	if b.end.y <= -POINT:
		var p: Vector2i = point_of(b)
		var high: int = POINT + (LONGER if p.x != p.y else 0)
		for i: int in high:
			var half: int = (POINT - 1) * (high - 1 - i) / (high - 1)
			var x: int = roundi(lerpf(p.x, p.y, i / float(high - 1)))
			draw_rect(Rect2i(x - half - 1, b.end.y - 1 + i, half * 2 + 3, 1), EDGE)
			draw_rect(Rect2i(x - half, b.end.y - 1 + i, half * 2 + 1, 1), PAPER)
		draw_rect(Rect2i(p.y, b.end.y - 1 + high, 1, 1), EDGE)
	for i: int in lines.size():
		var at: Vector2i = b.position + PAD + Vector2i(0, i * UiText.LINE + UiText.ASCENT)
		draw_string(UiText.FONT, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.SIZE, INK)
