class_name SpeechBubble
extends Node2D
## R92: what someone says, over its head: an ivory bubble (the merchant's prompt's colours, brief §4) with dark Galmuri9 letters at their own
## pixel size (UiText), wrapped at Config.BUBBLE_TEXT_W, unshaded so it reads at night, over every figure. The node stands at the speaker's
## head: the point under the bubble stays there, the bubble itself slides to keep inside the screen (box) and beside the local player's own figure (aside), who would be gone under what is
## said to him by someone south of him, and over the hotbar (View3D.seen_px). With no room over the head, up at the screen's top, it stands under the feet
## and points up. It keeps clear of what the HUD has in the top corners (clear_of), and is not shown while its speaker is out of the picture. It goes by
## itself after a time from the text's length (seconds_for).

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
## PROVISIONAL (by eye): so many px the screen's top may push it down over a head (the hat); past that it goes under the feet.
const SLIP: int = 6
## PROVISIONAL: it changes sides once the other is nearer by so much, and slides there at so many px a second.
const STAY_PX: int = 32
const SLIDE: float = 600.0
## PROVISIONAL: so long (s) what is said waits for a speaker who went out of the picture to come back into it.
const WAITS: float = 8.0

## PROVISIONAL (by eye): the least width of words worth folding to beside an open panel; with less room than that they stay as wide as they were.
const ROOM_LEAST: int = 90

## What is said, and that in lines.
var words: String = ""
var lines: PackedStringArray = []
var left: float = 0.0
## Whether the last line was there for all of its time (false: it is there still, or somebody or something cut it short).
var told: bool = false
## How far it stands aside now (px, + east), and that it was only just said: then it is there at once.
var _by: float = 0.0
var _new: bool = true
## How often it has spoken or been folded anew: another number is another shape (Hud._keep_off_speech).
var serial: int = 0
## Whether it stands under the feet: settled as it is said, and over the head after all if the screen's foot comes up to there.
var _under: bool = false
## What the HUD had open at the right as it was folded (Hud.beside, its px), and whether it keeps to the screen left of that or below it.
var _beside: Rect2i = Rect2i()
var _west: bool = false
var _low: bool = false
## Its speaker is out of the picture, and for how long (s); and how far it goes aside for the HUD's corners (px).
var _away: bool = false
var _away_for: float = 0.0
var _off: Vector2 = Vector2.ZERO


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


## Whether somebody who stands in `place` speaks: who has something to say of his own accord waits for that. Nobody waits for one out of the picture.
static func anyone(place: Node) -> bool:
	return is_instance_valid(_last) and _last.visible and not _last._away and _last._place() == place and not _last.get_parent().is_queued_for_deletion()


## The bubble of whoever speaks in `place` (null: nobody, or it has not settled yet where it stands).
static func speaking(place: Node) -> SpeechBubble:
	return _last if anyone(place) and not _last._new else null


## Where the speaker stands (the world's entities).
func _place() -> Node:
	return get_parent().get_parent() if get_parent() != null else null


func say(text: String) -> void:
	if is_instance_valid(_last) and _last != self and _last._place() == _place():
		_last.hush()
	_last = self
	serial += 1
	words = text
	lines = lines_of(text)
	left = seconds_for(text)
	told = false
	_new = true
	_away = false
	_away_for = 0.0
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
	var was_away: bool = _away
	_away = not _pictured()
	_new = _new or was_away and not _away  # he is back: it settles as if only just said
	if _away:
		_away_for += delta
		modulate.a = 0.0
		if _away_for > WAITS:
			hush()
		return
	left -= delta
	if left <= 0.0:
		hush()
		told = true
		return
	modulate.a = clampf(left / Config.BUBBLE_FADE_SEC, 0.0, 1.0)
	var beside: Rect2i = View3D.live.main.hud.beside() if View3D.live != null and View3D.live.main.hud != null else Rect2i()
	var opened: bool = beside.position.x != _beside.position.x
	_beside = beside
	if _new or opened:
		_fold()
		serial += 0 if _new else 1
	var screen: Rect2i = _screen()
	if _new or opened:
		_under = no_room(size_of(lines), Vector2i.ZERO, screen) or _under
	elif _under and _box(screen).position.y < _feet():
		_under = false
	var to: float = aside(_box(screen), screen, _him(), 0 if _new else signi(roundi(_by)))
	_by = to if _new else move_toward(_by, to, delta * SLIDE)
	var b: Rect2i = _box(screen)
	b.position.x += roundi(to)
	var off: Vector2 = _clear(b, screen)
	_off = off if _new else _off.move_toward(off, delta * SLIDE)
	_new = false
	queue_redraw()


## Its words in lines, for the room there is: as ever, but where that lies behind what is open at the right, folded to the screen left of it, or for
## somebody who stands behind it or below it, under his feet and that.
func _fold() -> void:
	_west = false
	_low = false
	_under = false
	lines = lines_of(words)
	if not _beside.has_area():
		return
	var screen: Rect2i = _screen()
	var taken: Rect2i = _taken()
	_under = no_room(size_of(lines), Vector2i.ZERO, screen)
	if not _box(screen).intersects(taken):
		return
	var room: int = taken.position.x - screen.position.x - 2 * (Config.BUBBLE_MARGIN_PX + PAD.x)
	if taken.position.x > 0 and room >= ROOM_LEAST:
		_west = true
		_under = false
		lines = lines_of(words, mini(room, Config.BUBBLE_TEXT_W))
	elif taken.end.y + POINT + size_of(lines).y <= screen.end.y - Config.BUBBLE_MARGIN_PX:
		_low = true
		_under = true


## What is open at the right, in this node's space.
func _taken() -> Rect2i:
	var px: float = View3D.live.cards.said
	return Rect2i(Rect2(Vector2(_beside.position) / px - shown_at(), Vector2(_beside.size) / px))


## What the HUD has at `r` (its px), in this node's space: every pixel it touches there, the two not being of one size.
func _here(r: Rect2i) -> Rect2i:
	var px: float = View3D.live.cards.said
	var from: Vector2i = Vector2i((Vector2(r.position) / px - shown_at()).floor())
	return Rect2i(from, Vector2i((Vector2(r.end) / px - shown_at()).ceil()) - from)


## Whether anything of the speaker, from his feet to his head, is in the picture.
func _pictured() -> bool:
	if View3D.live == null or not get_parent() is Node2D:
		return true
	var head: Vector2 = shown_at()
	return Rect2(Vector2.ZERO, View3D.live.cards.window / View3D.live.cards.said).intersects(Rect2(head - Vector2(HIM.x / 2.0, 0.0), Vector2(HIM.x, _feet())))


## How far a bubble at `b` goes to leave the HUD's corners clear: and the local player and the speaker himself, if it can.
func _clear(b: Rect2i, screen: Rect2i) -> Vector2:
	if View3D.live == null or View3D.live.main.hud == null:
		return Vector2.ZERO
	var kept: Array[Rect2i] = []
	kept.assign(View3D.live.main.hud.top_corners().map(_here))
	if not kept.any(func(r: Rect2i) -> bool: return r.intersects(b)):
		return Vector2.ZERO
	var him: Array[Rect2i] = [_him()]
	var both: Array[Rect2i] = him + ([Rect2i(-HIM.x, 0, 2 * HIM.x, _feet())] as Array[Rect2i])
	for more: Array[Rect2i] in [both, him, [] as Array[Rect2i]] as Array[Array]:
		var out: Vector2i = clear_of(b, kept + more, screen)
		if out != NOWHERE:
			return out
	return Vector2.ZERO


const NOWHERE: Vector2i = Vector2i(0x7FFF, 0x7FFF)


## The shortest way (px) a bubble at `b` goes to lie on none of `kept`, inside `screen` (NOWHERE: there is no such place).
static func clear_of(b: Rect2i, kept: Array[Rect2i], screen: Rect2i) -> Vector2i:
	var free: Rect2i = screen.grow(-Config.BUBBLE_MARGIN_PX)
	var xs: Array[int] = [0]
	var ys: Array[int] = [0]
	for r: Rect2i in kept:
		xs.append_array([r.end.x + GAP - b.position.x, r.position.x - GAP - b.end.x])
		ys.append_array([r.end.y + GAP - b.position.y, r.position.y - GAP - b.end.y])
	var best: Vector2i = NOWHERE
	for x: int in xs:
		for y: int in ys:
			var by: Vector2i = Vector2i(x, y)
			var to: Rect2i = Rect2i(b.position + by, b.size)
			if by.length_squared() < best.length_squared() and free.encloses(to) and not kept.any(func(r: Rect2i) -> bool: return r.intersects(to)):
				best = by
	return best


## `text` in as few lines as `wide` px allow, those as even as they go (no word left alone on the last).
static func lines_of(text: String, wide: int = Config.BUBBLE_TEXT_W) -> PackedStringArray:
	var out: PackedStringArray = UiText.wrap(text, wide)
	for w: int in range(wide - 4, wide / 3, -4):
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
## Config.BUBBLE_MARGIN_PX from the screen's edges; with `feet`, under those, so many px under the head.
static func box(size: Vector2i, at: Vector2i, screen: Rect2i, feet: int = 0) -> Rect2i:
	var free: Rect2i = screen.grow(-Config.BUBBLE_MARGIN_PX)
	var p: Vector2i = at + Vector2i(-size.x / 2, -size.y - POINT if feet == 0 else feet + POINT)
	p.x = maxi(mini(p.x, free.end.x - size.x), free.position.x)
	p.y = maxi(mini(p.y, free.end.y - size.y), free.position.y)
	return Rect2i(p, size)


## Whether the top of `screen` would push a bubble of `size` down over the face of a speaker whose head is at `at`.
static func no_room(size: Vector2i, at: Vector2i, screen: Rect2i) -> bool:
	return at.y - size.y - POINT < screen.position.y + Config.BUBBLE_MARGIN_PX - SLIP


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
	var foot: Vector2i = Vector2i((View3D.live.cards.shown(View3D.live.cards.hero_at, 0.0) - shown_at()).round())
	return Rect2i(foot - Vector2i(HIM.x, HIM.y), Vector2i(HIM.x * 2, HIM.y)).grow(GAP)


func _box(screen: Rect2i) -> Rect2i:
	return box(size_of(lines), Vector2i.ZERO, screen, (maxi(_feet(), _taken().end.y) if _low else _feet()) if _under else 0)


## How far under the head the speaker's feet are seen (px).
func _feet() -> int:
	var speaker: Node2D = get_parent() as Node2D
	if View3D.live == null or speaker == null:
		return maxi(roundi(-position.y), 1)
	return maxi(roundi(View3D.live.cards.shown(speaker.global_position, 0.0).y - shown_at().y), 1)


## Where it is drawn now, in this node's space.
func place() -> Rect2i:
	var b: Rect2i = _box(_screen())
	return Rect2i(b.position + Vector2i(roundi(_by), 0) + Vector2i(_off.round()), b.size)


## The same on the screen, in the HUD's px (View3D.seen_px's way back), its point with it.
func on_screen() -> Rect2i:
	var b: Rect2 = Rect2(place().grow_individual(0, POINT, 0, POINT))
	if View3D.live != null:
		var px: float = View3D.live.cards.said
		return Rect2i(Rect2((b.position + shown_at()) * px, b.size * px))
	b.position += global_position
	return Rect2i(get_viewport().get_canvas_transform() * b)


## Where the 3D view has it: over the speaker's head as that is seen (Cards3D.shown).
func shown_at() -> Vector2:
	var speaker: Node2D = get_parent() as Node2D
	if speaker == null:
		return global_position
	return View3D.live.cards.shown(speaker.global_position, Cards3D.head()) + Vector2(0.0, Cards3D.head()) + global_position - speaker.global_position


## What the screen shows, in this node's space.
func _screen() -> Rect2i:
	if View3D.live != null:
		var r: Rect2 = View3D.live.seen_px()
		var all: Rect2i = Rect2i(Vector2i((r.position - shown_at()).ceil()), Vector2i(r.size.floor()))
		if _west:
			all.end.x = mini(all.end.x, _taken().position.x)
		return all
	var seen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	return Rect2i(Vector2i((seen.position - global_position).ceil()), Vector2i(seen.size.floor()))


func _draw() -> void:
	if lines.is_empty() or _away:
		return
	var b: Rect2i = place()
	# the edge with its corners cut, the paper, a shade along its foot
	draw_rect(Rect2i(b.position + Vector2i(1, 0), b.size - Vector2i(2, 0)), EDGE)
	draw_rect(Rect2i(b.position + Vector2i(0, 1), b.size - Vector2i(0, 2)), EDGE)
	draw_rect(b.grow(-1), PAPER)
	draw_rect(Rect2i(b.position.x + 1, b.end.y - 2, b.size.x - 2, 1), SHADE)
	# the point, under the bubble or over it (one the screen's edges hold over the speaker has none)
	var up: bool = _under and b.position.y >= _feet()
	if up or b.end.y <= -POINT:
		var p: Vector2i = point_of(b)
		var high: int = POINT + (LONGER if p.x != p.y else 0)
		for i: int in high:
			var half: int = (POINT - 1) * (high - 1 - i) / (high - 1)
			var x: int = roundi(lerpf(p.x, p.y, i / float(high - 1)))
			var y: int = b.position.y - i if up else b.end.y - 1 + i
			draw_rect(Rect2i(x - half - 1, y, half * 2 + 3, 1), EDGE)
			draw_rect(Rect2i(x - half, y, half * 2 + 1, 1), PAPER)
		draw_rect(Rect2i(p.y, b.position.y - high if up else b.end.y - 1 + high, 1, 1), EDGE)
	for i: int in lines.size():
		var at: Vector2i = b.position + PAD + Vector2i(0, i * UiText.LINE + UiText.ASCENT)
		draw_string(UiText.FONT, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.SIZE, INK)
