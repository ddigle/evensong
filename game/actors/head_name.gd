class_name HeadName
extends Node2D
## R84 (사람이 정함, the #183 question: names over the heads only when near): another player's character name over its head, shown while
## the local player stands on the same map within Config.HEAD_NAME_RANGE_PX of it (Main._update_head_names, a session only). Drawn in the
## UI font (UiText), unshaded so it reads at night, centred over the feet with its bottom GAP px over the effect marks and the carried
## altar (their topmost place).

## IMPL: the text's top row over the feet (the effect marks' raised top, then a line of text).
const TOP_Y: int = EffectMarks.FABLE_BOTTOM - 2 * (EffectMarks.FABLE_SIZE + EffectMarks.GAP) - UiText.LINE
## PROVISIONAL (QA 12-15, as R85's room list): a long name is cut to this width (px, UiText; 8 Hangul syllables) with NamesKo.CUT_MARK.
## A 32-syllable name was drawn about 280 px wide over the head.
const MAX_W: int = 80

var text: String = ""
var _full: String = ""  # the name as given (`text` is it cut)


func _init() -> void:
	name = &"HeadName"
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	visible = false


## Shows `name_text` (hidden when empty or not `near`), cut to MAX_W.
func show_name(name_text: String, near: bool) -> void:
	var on: bool = near and not name_text.is_empty()
	if name_text != _full:
		_full = name_text
		text = NamesKo.cut_to(name_text, MAX_W)
		queue_redraw()
	visible = on


func _draw() -> void:
	UiText.draw(self, Vector2i(0, TOP_Y), text, UiText.INK, 1)
