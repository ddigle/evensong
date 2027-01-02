class_name UiText
extends RefCounted
## 2-1a (game-concept §14): the Korean pixel font for code-drawn UI. Galmuri9 by Lee Minseo (SIL OFL 1.1, art/fonts/OFL.txt;
## every modern Hangul syllable). Drawn at its own pixel size with no antialiasing (the import sets it), so on the 480x270 canvas
## (● R31) each glyph pixel is one screen pixel. Every string gets a 1 px dark rim (four offsets; `corners` adds four) so it reads on lit grass and on
## the evening dark alike.

const FONT: FontFile = preload("res://art/fonts/Galmuri9.ttf")
## Galmuri9's pixel size (its CSS sets 10px): another size scales the pixel squares unevenly.
const SIZE: int = 10
## The baseline sits this far below the top of a line (Galmuri9: ascent 11 at SIZE).
const ASCENT: int = 9
const LINE: int = 12
const INK: Color = Color(0.96, 0.91, 0.78)  # ivory (brief §4 faith row)
const GOLD: Color = Color(0.93, 0.74, 0.36)
const DIM: Color = Color(0.72, 0.66, 0.56)
const RIM: Color = Color(0.08, 0.05, 0.06, 0.92)
const _RIM_OFFSETS: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
const _RIM_CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
## PROVISIONAL (by eye over the village's whitest flowers, where a name was lost): a second pixel round the rim, how dense one of its twelve is, and its corners
## with it: denser, a name of three syllables was a black lump.
const _WIDE_OFFSETS: Array[Vector2] = [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-2, -1), Vector2(2, -1), Vector2(-2, 1), Vector2(2, 1),
	Vector2(-1, -2), Vector2(1, -2), Vector2(-1, 2), Vector2(1, 2)]
const WIDE: float = 0.14
const WIDE_CORNERS: float = 0.6


static func width(text: String) -> int:
	text = Pad.words(text)
	return ceili(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x)


## Draws `text` with its top-left at `top_left` (whole pixels), rimmed. `align` 0 = left, 1 = centred on top_left.x,
## 2 = right-aligned to top_left.x. `corners`: how dense the rim's corners are (0 = it has none).
static func draw(ci: CanvasItem, top_left: Vector2i, text: String, color: Color = INK, align: int = 0, corners: float = 0.0) -> void:
	if text.is_empty():
		return
	text = Pad.words(text)
	var x: int = top_left.x
	if align == 1:
		x -= width(text) / 2
	elif align == 2:
		x -= width(text)
	var base: Vector2 = Vector2(x, top_left.y + ASCENT)
	var rim: Color = Color(RIM, RIM.a * color.a)
	if corners > 0.0:
		for o: Vector2 in _RIM_CORNERS:
			ci.draw_string(FONT, base + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(RIM, corners * color.a))
	for o: Vector2 in _RIM_OFFSETS:
		ci.draw_string(FONT, base + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, rim)
	ci.draw_string(FONT, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, color)


## `draw` centred under `top`, with a rim two pixels wide and its corners too: for what lies on the picture itself and has no plate.
static func draw_wide(ci: CanvasItem, top: Vector2i, text: String, color: Color = INK) -> void:
	var said: String = Pad.words(text)
	var base: Vector2 = Vector2(top.x - width(text) / 2, top.y + ASCENT)
	for o: Vector2 in _WIDE_OFFSETS:
		ci.draw_string(FONT, base + o, said, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(RIM, WIDE * color.a))
	draw(ci, top, text, color, 1, WIDE_CORNERS)


## A number stays on the line of this word ("피해 13").
const WITH_NUMBER: String = "피해"


## 2-3: `text` broken at its line breaks and its spaces into lines at most `w` px wide (a word wider than that is broken where it must be).
static func wrap(text: String, w: int) -> PackedStringArray:
	text = Pad.words(text)  # before it is cut into lines: a word to change may stand over a break
	var out: PackedStringArray = []
	for part: String in text.split("\n", false):
		var line: String = ""
		for word: String in part.split(" ", false):
			var longer: String = word if line.is_empty() else line + " " + word
			if width(longer) <= w:
				line = longer
				continue
			if line.ends_with(" " + WITH_NUMBER) and word.left(1).is_valid_int():
				line = line.trim_suffix(" " + WITH_NUMBER)
				word = WITH_NUMBER + " " + word
			if not line.is_empty():
				out.append(line)
			line = word
			while width(line) > w and line.length() > 1:
				var n: int = line.length() - 1
				while n > 1 and width(line.left(n)) > w:
					n -= 1
				out.append(line.left(n))
				line = line.substr(n)
		if not line.is_empty():
			out.append(line)
	return out
