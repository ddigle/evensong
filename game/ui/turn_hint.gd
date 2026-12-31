class_name TurnHint
extends RefCounted
## How the hotbar's slots are picked, left of them, for a character made just now (FirstKeys' way: this machine's, nothing saved): the mouse with its wheel
## lit, a controller's cross with its two sides lit, or the names of the two keys where something else turns it. It goes once he has turned the hotbar TURNS
## times; the mouse alone stays, in the turned look (Hud.turn_hint_rect). Eight who saw the screen without it: none found how. All who saw the mouse or the cross did (judges: docs/design/art.md).

## PROVISIONAL (by eye): a flick of the wheel is three or four.
const TURNS: int = 4
const PREV: StringName = &"hotbar_prev"
const NEXT: StringName = &"hotbar_next"
## The mouse, up and down beside it: i ivory, k the dark edge, g what is lit.
const MOUSE: Array[String] = [
	".........kkkkkkk..",
	"..kkk...kkiikiikk.",
	".kkikk.kkiiikiiikk",
	"kkiiikkkiiikgkiiik",
	"kiiiiikkiiikgkiiik",
	"kkkkkkkkiiikgkiiik",
	".......kiiiikiiiik",
	".......kkkkkkkkkkk",
	"kkkkkkkkiiiiiiiiik",
	"kiiiiikkiiiiiiiiik",
	"kkiiikkkiiiiiiiiik",
	".kkikk.kkiiiiiiikk",
	"..kkk...kkiiiiikk.",
	".........kkkkkkk..",
]
## Its name is two cut words ("십자왼", "십자오"): both judges who saw them stumbled.
const CROSS: Array[String] = [
	".......kkkkkk.......",
	".......kiiiik.......",
	".......kiiiik.......",
	"...kk..kiiiik..kk...",
	"..kikkkkiiiikkkkik..",
	".kiikgggiiiigggkiik.",
	"kiiikgggiiiigggkiiik",
	"kiiikgggiiiigggkiiik",
	".kiikgggiiiigggkiik.",
	"..kikkkkiiiikkkkik..",
	"...kk..kiiiik..kk...",
	".......kiiiik.......",
	".......kiiiik.......",
	".......kkkkkk.......",
]
const SIDES: PackedStringArray = ["b:13", "b:14"]
const COLOURS: Dictionary[String, Color] = {"i": Hud.DIGIT, "k": Hud.FRAME_DARK, "g": Hud.SELECT}
const KEY_GAP: int = 3

var _left: int = TURNS


func turned() -> void:
	_left -= 1


func over() -> bool:
	return _left <= 0


## The picture of what turns it; none: its keys are named.
static func picture() -> Array[String]:
	if Pad.on:
		if Pad.binds.get(PREV, "") == SIDES[0] and Pad.binds.get(NEXT, "") == SIDES[1]:
			return CROSS
	elif _on(PREV, MOUSE_BUTTON_WHEEL_UP) and _on(NEXT, MOUSE_BUTTON_WHEEL_DOWN):
		return MOUSE
	return []


static func _on(action: StringName, button: MouseButton) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		return e is InputEventMouseButton and (e as InputEventMouseButton).button_index == button)


static func keys() -> PackedStringArray:
	return [GameSettings.action_label(PREV), GameSettings.action_label(NEXT)]


static func size() -> Vector2i:
	var drawn: Array[String] = picture()
	if not drawn.is_empty():
		return Vector2i(drawn[0].length(), drawn.size())
	var its: PackedStringArray = keys()
	return Vector2i(UiText.width(its[0]) + UiText.width(its[1]) + 6 + KEY_GAP, Hud.SKILL_KEY_PLATE_UP + 3)
