class_name SkillRow
extends RefCounted
## Where the skills and the bars of the body stand beside MapCam.SCREEN (the turned look), and their shapes; Hud draws them. The meter R is paid from is the
## third bar at the upper left, R's key hung where its cost is: on a bar over the skills with a line to R's slot, nobody was sure whose it was. The skills
## stand in eight-sided frames apart from the bag's things, their keys under them. PROVISIONAL (○ docs/design/art.md: judges, two ways laid side by side).

## A skill's frame, from one to the next, how far right of the hotbar the first stands, and how far over its top edge (px).
const SIDE: int = 22
const STEP: int = 25
const APART: int = 16
## How much farther from R's frame the drink key's stands: it is of the bag.
const HEAL_APART: int = 5
## The last pixel of the count there: over the flask's shoulder, for between the picture's middle and the key it hid the red in it. The vow's cross, which is
## there on other slots, stands so far to the left.
const HEAL_COUNT_AT: Vector2i = Vector2i(19, 9)
const BREAKS_LEFT: int = 11
const UP: int = 9
## How far a frame's corners are cut.
const CUT: int = 5
const BED: Color = Color8(0x1e, 0x1b, 0x18)
## The skill's picture in its frame.
const ICON_AT: Vector2i = Vector2i(3, 3)
const ICON: int = 16

## The three bars: each has its mark before it (MARK_X). The meter is as high as the other two together.
const BARS_IN: int = 9
const STAMINA_DOWN: int = 9
const METER: Rect2i = Rect2i(13, 20, 60, 6)
const TROUGH: Color = Color8(0x33, 0x2d, 0x27)
## Where the effects begin: under R's key.
const EFFECTS_TOP: int = 43
const HEART: Array[String] = ["01010", "11111", "11111", "01110", "00100"]
const BOLT: Array[String] = ["00110", "01100", "11110", "00110", "01100"]
const HEART_RED: Color = Color8(0xd8, 0x5a, 0x42)
## The breath: sage, for the paladin's meter is as gold as the breath was ("two rows of the same").
const BREATH: Color = Color8(0x9c, 0xb8, 0x6a)
const BREATH_LOW: Color = Color8(0x5d, 0x6e, 0x3f)
## Whose meter it is, as the heart and the bolt say of theirs. The herbalist's is of leaves: they say it.
const MARKS: Dictionary[String, Array] = {
	"paladin": ["11111", "11111", "11111", "01110", "00100"], "archer": ["00111", "00011", "00101", "01000", "10000"],
	"cleric": ["00100", "01110", "11111", "01110", "00100"], "miner": ["01110", "10001", "00100", "00100", "00100"],
	"thief": ["00011", "00110", "10100", "01000", "10100"],
}
const LEAF: Array[String] = ["00110", "01111", "11110", "11100", "10000"]
const LEAF_STEP: int = 6
const LEAF_NONE: Color = Color8(0x5a, 0x51, 0x47)
## How much darker what does not yet pay for R is, and the lower edge of what the meter holds.
const SHORT_BY: float = 0.3
## R's key while it does not go.
const KEY_SHORT: Color = Color8(0x8c, 0x82, 0x72)
const KEY_H: int = 11
## A key's top, under its frame's top; one that would run into its neighbour's stands over the frame.
const KEY_DOWN: int = 17
const KEY_OVER: int = -9


## The screen is laid out so now.
static func on() -> bool:
	return MapCam.now.screen() == MapCam.SCREEN


static func slot_rect(slot: int, hotbar: int, view: Vector2i) -> Rect2i:
	var last: Vector2i = Hud.slot_origin(hotbar - 1, hotbar, view)
	return Rect2i(last.x + Hud.SLOT + APART + slot * STEP, last.y - UP, SIDE, SIDE)


static func heal_rect(hotbar: int, view: Vector2i) -> Rect2i:
	var r: Rect2i = slot_rect(SkillState.SLOT_COUNT, hotbar, view)
	return Rect2i(r.position + Vector2i(HEAL_APART, 0), r.size)


## The key named `text`, the middle of its top at `at`.
static func key_rect(text: String, at: Vector2i) -> Rect2i:
	var w: int = maxi(UiText.width(text), 7) + 3
	return Rect2i(at.x - w / 2, at.y, w, KEY_H)


## The skills' keys by slot.
static func keys(hotbar: int, view: Vector2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for slot: int in SkillState.SLOT_COUNT:
		out.append(_key_on(slot_rect(slot, hotbar, view), Hud.skill_key_shown(slot), out[slot - 1] if slot > 0 else Rect2i()))
	return out


## The drink key, named `text` (no area: it has none).
static func heal_key(text: String, hotbar: int, view: Vector2i) -> Rect2i:
	return Rect2i() if text.is_empty() else _key_on(heal_rect(hotbar, view), text, keys(hotbar, view)[-1])


## The key named `text` on frame `r`, `before` the key left of it.
static func _key_on(r: Rect2i, text: String, before: Rect2i) -> Rect2i:
	var key: Rect2i = key_rect(text, Vector2i(r.position.x + SIDE / 2, r.position.y + KEY_DOWN))
	if before.has_area() and before.grow(1).intersects(key):
		key.position.y = r.position.y + KEY_OVER
	return key


## The x of the line on the meter that says what R costs: right of what pays for it.
static func cost_x(class_id: String) -> int:
	var cost: int = Skills.signature_cost(class_id)
	var cap: int = Skills.resource_cap(class_id)
	return METER.position.x + (Hud.skill_cost_x(cost, cap, METER.size.x) + 1 if cap > 0 else cost * LEAF_STEP - 1)


## R's key under that line.
static func cost_key(class_id: String) -> Rect2i:
	var r: Rect2i = key_rect(Hud.skill_key_shown(Skills.Slot.SIGNATURE), Vector2i(cost_x(class_id), METER.end.y + 2))
	r.position.x = maxi(r.position.x, 2)
	return r


## An eight-sided plate as large as `r`.
static func plate(ci: CanvasItem, r: Rect2i, color: Color, cut: int = CUT) -> void:
	var n: int = r.size.y
	for y: int in cut:
		var in_: int = cut - 1 - y
		var wide: Vector2 = Vector2(r.size.x - 2 * in_, 1)
		ci.draw_rect(Rect2(Vector2(r.position + Vector2i(in_, y)), wide), color)
		ci.draw_rect(Rect2(Vector2(r.position + Vector2i(in_, n - 1 - y)), wide), color)
	ci.draw_rect(Rect2(r.position.x, r.position.y + cut, r.size.x, n - 2 * cut), color)


## A skill's frame: its dark edge, its rim, its bed.
static func frame(ci: CanvasItem, r: Rect2i, rim: Color) -> void:
	plate(ci, r, Hud.FRAME_DARK)
	plate(ci, r.grow(-1), rim)
	plate(ci, r.grow(-2), BED, CUT - 1)


## A small picture of dots, with `edge` a dark edge round it.
static func dots(ci: CanvasItem, rows: Array, at: Vector2i, color: Color, edge: bool = true) -> void:
	for dark: bool in ([true, false] if edge else [false]) as Array[bool]:
		for y: int in rows.size():
			var row: String = rows[y]
			for x: int in row.length():
				if row[x] == "1":
					var px: Rect2 = Rect2(Vector2(at + Vector2i(x, y)), Vector2.ONE)
					ci.draw_rect(px.grow(1.0) if dark else px, Hud.FRAME_DARK if dark else color)
