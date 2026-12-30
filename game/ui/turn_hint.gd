class_name TurnHint
extends RefCounted
## How the hotbar's slots are picked, left of them, for a character made just now (FirstKeys' way: this machine's, nothing saved): the mouse with its wheel
## lit, or the two keys where the wheel does something else or a controller is in hand. It goes once he has turned the hotbar TURNS times. Eight who saw the
## screen without it: none found how. Six who saw it: all did (judges: docs/design/art.md).

## PROVISIONAL (by eye): a flick of the wheel is three or four.
const TURNS: int = 4
const PREV: StringName = &"hotbar_prev"
const NEXT: StringName = &"hotbar_next"
## The mouse, up and down beside it: i ivory, k the dark edge, g the lit wheel.
const MAP: Array[String] = [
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
const COLOURS: Dictionary[String, Color] = {"i": Hud.DIGIT, "k": Hud.FRAME_DARK, "g": Hud.SELECT}
const KEY_GAP: int = 3

var _left: int = TURNS


func turned() -> void:
	_left -= 1


func over() -> bool:
	return _left <= 0


## The keys to say instead of the picture; none while the mouse's wheel turns it.
static func keys() -> PackedStringArray:
	if not Pad.on and InputMap.action_get_events(NEXT).any(func(e: InputEvent) -> bool:
			return e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN):
		return []
	return [GameSettings.action_label(PREV), GameSettings.action_label(NEXT)]


static func size() -> Vector2i:
	var its: PackedStringArray = keys()
	if its.is_empty():
		return Vector2i(MAP[0].length(), MAP.size())
	return Vector2i(UiText.width(its[0]) + UiText.width(its[1]) + 6 + KEY_GAP, Hud.SKILL_KEY_PLATE_UP + 3)
