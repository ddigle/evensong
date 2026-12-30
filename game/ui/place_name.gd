class_name PlaceName
extends HeadName
## The name of a thing on the ground that is to be struck, over it, while the local player is near: the heretics' shrines (Main._name_shrine). With
## the mouse not on it nothing said that those horns and skulls can be broken: four strangers of four took them for furniture (docs/design/art.md).
## In the HUD's layer, for no figure carries it.

## Where world px stand in the picture (View3D.on_screen); not set: no picture, no name.
var eye: Callable = Callable()
## The middle of the thing's near edge (world px), and how high it is there (px of the picture).
var at: Vector2 = Vector2.INF
var high: float = 0.0


func _init() -> void:
	super()
	name = &"PlaceName"
	process_priority = 20  # after View3D: where its camera stands in this very frame


func _process(_delta: float) -> void:
	if visible and eye.is_valid():
		var on: Vector2 = eye.call(at)
		position = (on - Vector2(0.0, high + TOP_Y + UiText.LINE)).round()


## Shows `words` over the thing that covers cells `rect`; none for "".
func show_over(words: String, rect: Rect2i, p_high: float) -> void:
	if not words.is_empty():
		at = Vector2(rect.position.x + rect.size.x / 2.0, rect.end.y) * Config.TILE
		high = p_high
	show_name(words, eye.is_valid() and not words.is_empty(), Hud.WARN_INK)
