class_name HeadName
extends Node2D
## R84 (사람이 정함, the #183 question: names over the heads only when near): another player's character name over its head, shown while
## the local player stands on the same map within Config.HEAD_NAME_RANGE_PX of it (Main._update_head_names, a session only). Drawn in the
## UI font (UiText), unshaded so it reads at night, centred over the feet right above what is over the head: nothing (and the HP bar), the
## effect marks, a prayer's mark, or the carried altar.

## IMPL: the text's top row over the feet (the effect marks' raised top, then a line of text).
const TOP_Y: int = EffectMarks.FABLE_BOTTOM - 2 * (EffectMarks.FABLE_SIZE + EffectMarks.GAP) - UiText.LINE
## PROVISIONAL (QA 12-15, as R85's room list): a long name is cut to this width (px, UiText; 8 Hangul syllables) with NamesKo.CUT_MARK.
## A 32-syllable name was drawn about 280 px wide over the head.
const MAX_W: int = 80
## IMPL: the text's bottom over the feet with nothing over the head (clear of the HP bars, CombatView.FRIEND_BAR_Y; the villagers' place).
const BARE_BOTTOM: int = -31
## PROVISIONAL (○, by eye on the films of 01-01): over the local player's own figure, his marks or anyone's number a name is only so solid, not before it has been
## read (s), till so long after it was last over them, and it takes so long to get there: a foe fought hand to hand has his name on one's face all the while.
const THIN: float = 0.35
const READ_S: float = 1.0
const STAYS_S: float = 0.5
const FADES_S: float = 0.15
## PROVISIONAL (○, 01-02: a name let through was read by nobody): where the picture is of whole dots it steps aside of his figure instead. So fast it goes (px a s), and
## from one side of him to the other only where that is so much (px) nearer.
const STEPS: float = 120.0
const CHANGES: float = 16.0

var text: String = ""
var _full: String = ""  # the name as given (`text` is it cut)
var _ink: Color = UiText.INK
var _told: float = 0.0  # s: how long it has been there,
var _off_him: float = INF  # and since it was last over him
var _to: float = 0.0  # so far it is to stand aside of its place over its bearer's head (px),
var _by: float = 0.0  # it does by now,
var _in_way: float = INF  # and since it last had to (s)


func _init() -> void:
	name = &"HeadName"
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	visible = false


## Shows `name_text` (hidden when empty or not `near`), cut to MAX_W; in another ink it is no name but the game's own word, and is whole.
func show_name(name_text: String, near: bool, ink: Color = UiText.INK) -> void:
	var on: bool = near and not name_text.is_empty()
	if on and (not visible or name_text != _full):
		_told = 0.0
		_off_him = INF
		_in_way = INF
		_to = 0.0
		_by = 0.0
		position.x = 0.0
		modulate.a = 1.0
	if name_text != _full or ink != _ink:
		_full = name_text
		_ink = ink
		text = NamesKo.cut_to(name_text, MAX_W) if ink == UiText.INK else name_text
		queue_redraw()
	visible = on


## Of those of `tags` that show, only the one stays whose bearer is nearest to `feet` (world px); `was`, the last one, until another is `keep` px nearer.
## Which it is (null: none shows).
static func only_nearest(tags: Array[HeadName], feet: Vector2, was: HeadName, keep: float) -> HeadName:
	var best: HeadName = null
	var least: float = INF
	for t: HeadName in tags:
		var bearer: Node2D = t.get_parent() as Node2D if is_instance_valid(t) and t.visible else null
		if bearer == null:
			continue
		var far: float = bearer.position.distance_to(feet) - (keep if t == was else 0.0)
		if far < least:
			least = far
			best = t
	only(tags, best)
	return best


## All of `tags` but `one` are hidden.
static func only(tags: Array[HeadName], one: HeadName) -> void:
	for t: HeadName in tags:
		if is_instance_valid(t) and t != one:
			t.visible = false


## Right above the head; `marks` over it: above those; the `altar` it carries or a prayer's mark (`prays`): at the top (TOP_Y).
func rest_on(marks: bool, altar: bool, prays: bool = false) -> void:
	position.y = 0.0 if altar or prays else (EffectMarks.FABLE_BOTTOM - EffectMarks.FABLE_SIZE - EffectMarks.GAP if marks else BARE_BOTTOM) - UiText.LINE - TOP_Y


## Every frame of an elite's: whether it lies `over_him`, the local player (or over a number). Of one to be struck (Hud.WARN_INK) it stays as it is.
func make_way(over_him: bool, delta: float) -> void:
	_told += delta
	_off_him = 0.0 if over_him else _off_him + delta
	var least: float = _least()
	modulate.a = move_toward(modulate.a, least if _told > READ_S and _off_him < STAYS_S else 1.0, delta * (1.0 - minf(least, THIN)) / FADES_S)  # a warning never fades, but one that had comes back as quickly as another went


## The same of the local player's own place `him`: it goes to that side of him on which its bearer is (`its`: where it is now, px of the same picture), and back once it
## has been out of his way for a while; at once where it would go over him. No `him`: it is in nobody's way. One to be struck (Hud.WARN_INK) is told over his own head.
## It comes to stand on whole dots of the letters, `letter` to a px.
func step_aside(its: Rect2, him: Rect2, letter: float, delta: float) -> void:
	_in_way += delta
	its.position.x -= position.x
	if _ink == Hud.WARN_INK:
		_in_way = INF
	elif him.has_area() and its.intersects(him):
		var right: float = him.end.x + 1.0 - its.position.x
		var left: float = him.position.x - 1.0 - its.end.x
		_to = right if right - CHANGES * signf(_to) < -left else left
		_in_way = 0.0
	if _in_way >= STAYS_S:
		_to = 0.0
	_by = _to if _by * _to < 0.0 else move_toward(_by, _to, STEPS * delta)
	position.x = roundf(_by * letter) / letter


## So solid it is over him, once it has been read.
func _least() -> float:
	return 1.0 if _ink == Hud.WARN_INK else THIN


## How far over the feet it ends.
func top() -> float:
	return -(TOP_Y + position.y)


## What it takes of the picture (px from its bearer's feet), its plate too.
func place() -> Rect2:
	var wide: float = UiText.width(text) + (0 if _ink == UiText.INK else 2 * Hud.NOTE_PAD) + (EffectMarks.FABLE_SIZE + 2 if _ink == Hud.WARN_INK else 0)
	return Rect2(position.x - wide / 2.0, position.y + TOP_Y - (0 if _ink == UiText.INK else Hud.PLATE_UP), wide, UiText.LINE + (0 if _ink == UiText.INK else 1))


func _draw() -> void:
	if _ink == Hud.WARN_INK:  # one to be struck: as the warning that tells of him (Hud.warn), a sword before it
		var mark: int = EffectMarks.FABLE_SIZE + 2
		var wide: int = UiText.width(text) + mark + 2 * Hud.NOTE_PAD
		var plate: Rect2 = Rect2(-wide / 2, TOP_Y - Hud.PLATE_UP, wide, UiText.LINE + 1)
		draw_rect(plate, Hud.WARN_PLATE)
		draw_rect(plate.grow(-0.5), Hud.WARN_FRAME, false, 1.0)
		draw_texture(EffectMarks.texture(EffectMarks.Kind.ZEAL), plate.position + Vector2(Hud.NOTE_PAD, 2.0))
		UiText.draw(self, Vector2i(-wide / 2 + Hud.NOTE_PAD + mark, TOP_Y), text, _ink)
		return
	if _ink != UiText.INK:  # a word of the game's own lies on the notes' plate: whoever stands behind him is as bright as it
		var w: int = UiText.width(text) + 2 * Hud.NOTE_PAD
		draw_rect(Rect2(-w / 2, TOP_Y - Hud.PLATE_UP, w, UiText.LINE + 1), Color(Hud.FILL, Hud.REFUSED_PLATE))
	elif MapCam.now.dotted:  # a plate over every head would be a board in the picture; without one a name was lost on the village's white flowers
		UiText.draw_wide(self, Vector2i(0, TOP_Y), text, _ink)
		return
	UiText.draw(self, Vector2i(0, TOP_Y), text, _ink, 1)
