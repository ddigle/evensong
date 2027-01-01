class_name LowHp
extends Node2D
## The screen's edges go red while the local player has little HP left (a child of Hud, under all it draws): his eyes are on the fight, not on the bar.
## It beats for FRESH_MS after each loss, then stays, faint, till he heals. A picture of the HUD's own pixels, made once for a view size. Screen side only,
## for a session's guest too (his HP is told). Every number here is PROVISIONAL (docs/design/combat.md).

## The HP at which it comes: one more blow or two of a leader's (22), and what a friend raises him with (Config.REVIVE_HP).
const AT: int = 30
## How strong it beats at AT and at 1 HP (alpha), and which part of that stays between the beats and after them.
const STRONG: Vector2 = Vector2(0.7, 0.9)
const STAYS: float = 0.35
const BEAT_MS: int = 900
const FRESH_MS: int = 5 * BEAT_MS
const COLOR: Color = Color8(0xb8, 0x2a, 0x20)
## How many steps of see-through it has from the edge in, dithered into each other. Where the picture is of whole dots it has none: there the HUD's px are
## coarser than they, and the dither was seen as a net.
const STEPS: int = 4
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

## How far in from the edge it comes (px).
static var depth: int = 20

var player: Player
var _picture: ImageTexture
var _depth: int = 0
var _even: bool = false
var _hp: int = Config.PLAYER_HP_MAX
var _since: int = -FRESH_MS


func _init() -> void:
	name = &"LowHp"
	visible = false


func _process(_delta: float) -> void:
	var hp: int = player.vitals.hp if player != null and is_instance_valid(player) and player.vitals.life == Vitals.Life.ALIVE else 0
	var now: int = Time.get_ticks_msec()
	if hp < _hp:
		_since = now
	_hp = hp
	var a: float = strength(hp, now - _since)
	visible = a > 0.0
	if not visible:
		return
	modulate.a = a
	var view: Vector2i = Vector2i(get_viewport_rect().size)
	var even: bool = MapCam.now.dotted
	if _picture == null or Vector2i(_picture.get_size()) != view or _depth != depth or _even != even:
		_depth = depth
		_even = even
		_picture = ImageTexture.create_from_image(picture(view, depth, even))
		queue_redraw()


func _draw() -> void:
	if _picture != null:
		draw_texture(_picture, Vector2.ZERO)


## How strong it is with `hp` left, `since` ms after the last loss (0: not there).
static func strength(hp: int, since: int) -> float:
	if hp <= 0 or hp > AT:
		return 0.0
	var most: float = lerpf(STRONG.y, STRONG.x, float(hp - 1) / (AT - 1))
	var beat: float = 1.0 - float(posmod(since, BEAT_MS)) / BEAT_MS if since < FRESH_MS else 0.0
	return most * lerpf(STAYS, 1.0, beat * beat)


## The edges for a screen of `view`, `deep` px in at the middle of a side and farther in the corners; `even`: without STEPS.
static func picture(view: Vector2i, deep: int, even: bool = false) -> Image:
	var img: Image = Image.create_empty(view.x, view.y, false, Image.FORMAT_RGBA8)
	var reach: int = deep * 2
	for y: int in view.y:
		var up: float = maxf(1.0 - float(mini(y, view.y - 1 - y)) / reach, 0.0)
		for x: int in view.x:
			if up <= 0.0 and x == reach and view.x > reach * 2:
				break  # nothing in the middle: the right side is the left's mirror, below
			var aside: float = maxf(1.0 - float(mini(x, view.x - 1 - x)) / reach, 0.0)
			var a: float = minf(up * up * up + aside * aside * aside, 1.0)
			if not even:
				a = minf(floorf(a * STEPS + (BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16.0) / STEPS, 1.0)
			if a > 0.0:
				img.set_pixel(x, y, Color(COLOR, a))
				if up <= 0.0:
					img.set_pixel(view.x - 1 - x, y, Color(COLOR, a))
	return img
