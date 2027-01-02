class_name PlaceName
extends HeadName
## The name of a thing on the ground that is to be struck, over it, while the local player is near: the heretics' shrines (Main._name_shrine). With
## the mouse not on it nothing said that those horns and skulls can be broken: four strangers of four took them for furniture (docs/design/art.md).
## In the HUD's layer, for no figure carries it.

## How high over his feet (px) the local player's head ends, and how wide he is (px of the picture).
const HE_HIGH: float = 24.0
const HE_WIDE: float = 26.0

## Where world px stand in the picture, so many px over the ground (View3D.on_screen); not set: no picture, no name.
var eye: Callable = Callable()
## Where the local player's feet are (world px; INF: he is gone); not set: it makes way for nobody.
var him: Callable = Callable()
## Where the numbers and words of blows are in the picture (View3D.numbers); not set: it lies on them.
var numbers: Callable = Callable()
## The middle of the thing's near edge and of the thing (world px), how far over that edge the flat game's drawing of it ends (px of the picture), and how high
## the solid is (px).
var at: Vector2 = Vector2.INF
var middle: Vector2 = Vector2.INF
var high: float = 0.0
var peak: float = 0.0


func _init() -> void:
	super()
	name = &"PlaceName"
	process_priority = 20  # after View3D: where its camera stands in this very frame


func _process(delta: float) -> void:
	if visible and eye.is_valid():
		if MapCam.now.dotted:  # no px of the screen is one of the thing's there: over its top as it is seen
			var over: Vector2 = eye.call(middle, peak)
			position = (over - Vector2(0.0, TOP_Y + UiText.LINE)).round()
			var foot: Vector2 = eye.call(middle, 0.0)
			if get_viewport_rect().has_point(foot):  # a high one far up the picture has its top out of it: its name stays, under the lines there
				position.y = maxf(position.y, float((get_parent() as Hud).step_end() + Hud.PLATE_UP) - TOP_Y)
			if _on_number():
				return
			if him.is_valid():
				var feet: Vector2 = him.call()
				make_way(feet.is_finite() and _over(feet), delta)
			return
		var on: Vector2 = eye.call(at)
		position = (on - Vector2(0.0, high + TOP_Y + UiText.LINE)).round()


## A number it lies on is seen from its first frame: the name is gone at once, for who strikes the thing knows it by now, and is back a while after the last one.
func _on_number() -> bool:
	if not numbers.is_valid():
		return false
	var all: Array[Rect2] = numbers.call()
	var its: Rect2 = place()
	if not all.any(func(r: Rect2) -> bool: return r.intersects(its)):
		return false
	modulate.a = _least()
	_told = maxf(_told, READ_S)
	_off_him = 0.0
	return true


## Whether it lies on who has his feet at `feet`: right behind the thing his face is where its name is.
func _over(feet: Vector2) -> bool:
	var head: Vector2 = eye.call(feet, HE_HIGH)
	var foot: Vector2 = eye.call(feet, 0.0)
	var its: Rect2 = place()
	return its.intersects(Rect2(head.x - HE_WIDE / 2.0, head.y, HE_WIDE, maxf(foot.y - head.y, 0.0)))


## It is gone then, and not see-through as an elite's: who stands there has read it, and nothing else tells where he looks.
func _least() -> float:
	return 0.0


## Shows `words` over the thing that covers cells `rect`; none for "".
func show_over(words: String, rect: Rect2i, p_high: float, p_peak: float) -> void:
	if not words.is_empty():
		at = Vector2(rect.position.x + rect.size.x / 2.0, rect.end.y) * Config.TILE
		middle = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Config.TILE
		high = p_high
		peak = p_peak
	show_name(words, eye.is_valid() and not words.is_empty(), Hud.WARN_INK)
