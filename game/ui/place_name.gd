class_name PlaceName
extends HeadName
## The name of a thing on the ground that is to be struck, over it, while the local player is near: the heretics' shrines (Main._name_shrine). With
## the mouse not on it nothing said that those horns and skulls can be broken: four strangers of four took them for furniture (docs/design/art.md).
## In the HUD's layer, for no figure carries it.

## Where world px stand in the picture, so many px over the ground (View3D.on_screen); not set: no picture, no name.
var eye: Callable = Callable()
## The middle of the thing's near edge and of the thing (world px), and how high it is (px, as the flat game draws it).
var at: Vector2 = Vector2.INF
var middle: Vector2 = Vector2.INF
var high: float = 0.0


func _init() -> void:
	super()
	name = &"PlaceName"
	process_priority = 20  # after View3D: where its camera stands in this very frame


func _process(_delta: float) -> void:
	if visible and eye.is_valid():
		if MapCam.now.dotted:  # no px of the screen is one of the thing's there: over its top as it is seen
			var top: Vector2 = eye.call(middle, high)
			position = (top - Vector2(0.0, TOP_Y + UiText.LINE)).round()
			return
		var on: Vector2 = eye.call(at)
		position = (on - Vector2(0.0, high + TOP_Y + UiText.LINE)).round()


## Shows `words` over the thing that covers cells `rect`; none for "".
func show_over(words: String, rect: Rect2i, p_high: float) -> void:
	if not words.is_empty():
		at = Vector2(rect.position.x + rect.size.x / 2.0, rect.end.y) * Config.TILE
		middle = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Config.TILE
		high = p_high
	show_name(words, eye.is_valid() and not words.is_empty(), Hud.WARN_INK)
