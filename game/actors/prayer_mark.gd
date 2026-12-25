class_name PrayerMark
extends Node2D
## M10a: the prayer's marks over a player's head (hand-placed pixels, assets/concept/05-ui/fable-marks; the stage 5 prayer screen waits for
## the faith symbol). Main sets them every tick from the prayer
## (items/prayer.gd):
##   TURN      the direction the player must enter now (its turn's window open): an arrow on a gold-rimmed key over the head
##             (KEYS, 11x11: a key, so it is not read as the buff's arrow), seen by the
##             others (the player itself sees the larger one on its HUD, Hud.show_prayer_prompt)
##   JOINED    a participant who just joined: a small gold spark (SPARKS, 9x9), for Config.PRAYER_JOINED_MARK_TICKS
##   LEFT      a participant who left (hit, quit): the same spark in iron grey, for Config.PRAYER_LEFT_MARK_TICKS
##   MEDITATE  meditating: the gold spark and a progress bar over it (an HpBar)
## Sparks and arrows, not flames: a player standing just south of the altar has them over the altar's lamps. M10-fix: not rings
## either (M10a drew a 5 x 5 gold ring, which read as the cleric's halo: the cleric seemed to wear a joined mark). Unshaded so they read
## in the evening. The node is a child of the Player (on the feet); the marks sit just above the head, in the effect marks' rows
## (just over the head), and a row higher while the player shows effect marks. Layout values are IMPL. The HUD's larger prompt is drawn at
## its own size (PROMPTS, 27x27: to press, then sent).

enum Kind { NONE, JOINED, TURN, LEFT, MEDITATE }

## The meditation bar's width.
const BAR_W: int = 7

## 2-3: the sheets (one row: up, left, down, right; the prompts' sent keys after them; the sparks joined, left) and their cells.
const KEYS: String = "res://art/fable/marks/prayer_f01.png"
const KEY: int = 11
const SPARKS: String = "res://art/fable/marks/spark_f01.png"
const SPARK: int = 9
const PROMPTS: String = "res://art/fable/marks/prompt_f01.png"
const PROMPT: int = 27

static var _keys: Array[AtlasTexture] = []
static var _sparks: Array[AtlasTexture] = []
static var _prompts: Array[AtlasTexture] = []

## What is shown (tests read it): the kind, the arrow's direction (Prayer.Dir), the bar's lit px (0..BAR_W), raised.
var kind: int = Kind.NONE
var dir: int = -1
var fill: int = 0
var raised: bool = false


func _init() -> void:
	name = &"PrayerMark"
	material = FixtureView.unshaded_material()
	light_mask = Config.LIGHT_LAYER_ACTORS
	visible = false


## The key for direction `d` (Prayer.Dir: up, left, down, right).
static func arrow_texture(d: int) -> Texture2D:
	if _keys.is_empty():
		_keys = EffectMarks.cells(KEYS, Vector2i(KEY, KEY))
	return _keys[clampi(d, 0, 3)]


## 2-3: the HUD prompt for direction `d` (`sent`: the key a session client sent, waiting for the host).
static func prompt_texture(d: int, sent: bool) -> Texture2D:
	if _prompts.is_empty():
		_prompts = EffectMarks.cells(PROMPTS, Vector2i(PROMPT, PROMPT))
	return _prompts[clampi(d, 0, 3) + (4 if sent else 0)]


static func spark_texture(left: bool) -> Texture2D:
	if _sparks.is_empty():
		_sparks = EffectMarks.cells(SPARKS, Vector2i(SPARK, SPARK))
	return _sparks[1 if left else 0]


## Top-left (relative to the feet) of the arrow / the spark; the bar's left end; `raised_up`: above the effect marks.
static func arrow_at(raised_up: bool = false) -> Vector2i:
	return Vector2i(-KEY / 2, bottom(raised_up) - KEY)


static func spark_at(raised_up: bool = false) -> Vector2i:
	return Vector2i(-SPARK / 2, bottom(raised_up) - SPARK)


static func bar_at(raised_up: bool = false) -> Vector2i:
	return Vector2i(-BAR_W / 2, spark_at(raised_up).y - 3)  # the inside (2 rows): its outline on the spark's tip


## 2-3: the bottom edge of the marks: the effect marks' (EffectMarks.FABLE_BOTTOM), or over a row of them.
static func bottom(raised_up: bool) -> int:
	return EffectMarks.FABLE_BOTTOM - (EffectMarks.FABLE_SIZE + EffectMarks.GAP if raised_up else 0)


## The meditation bar's lit px for `ticks` of Config.MEDITATE_TICKS (at least 1 once begun).
static func bar_fill(ticks: int) -> int:
	if ticks <= 0:
		return 0
	return clampi(ceili(float(ticks) / Config.MEDITATE_TICKS * BAR_W), 1, BAR_W)


## Shows mark `k` (TURN: with direction `d`; MEDITATE: `bar` px lit); `up` = above the effect marks (the player shows some).
func show_mark(k: int, d: int = -1, bar: int = 0, up: bool = false) -> void:
	if k == kind and d == dir and bar == fill and up == raised:
		return
	kind = k
	dir = d
	fill = bar
	raised = up
	visible = k != Kind.NONE
	queue_redraw()


func _draw() -> void:
	match kind:
		Kind.TURN:
			draw_texture(arrow_texture(dir), Vector2(arrow_at(raised)))
		Kind.JOINED, Kind.LEFT:
			draw_texture(spark_texture(kind == Kind.LEFT), Vector2(spark_at(raised)))
		Kind.MEDITATE:
			draw_texture(spark_texture(false), Vector2(spark_at(raised)))
			HpBar.paint(self, Vector2(bar_at(raised)) - Vector2.ONE, Vector2i(BAR_W, 2), fill, HpBar.GOLD)
