class_name AltarMark
extends Sprite2D
## M5b: a small altar over the head of the player carrying the altar (PATH: hand-placed pixels, assets/concept/05-ui/fable-marks).
## Unshaded so it reads in the dark (the carried altar gives no light). The node is a child of the Player (on the feet): right over the head,
## above the effect marks only while the player shows some (raise).

const PATH: String = "res://art/fable/marks/altar_mark_f01.png"


func _init() -> void:
	name = &"AltarMark"
	centered = false
	texture = load(PATH)
	raise(false)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	visible = false


## 2-3: its bottom edge just over the head, or (`up`) over the effect marks.
func raise(up: bool) -> void:
	position = Vector2(-texture.get_width() / 2, PrayerMark.bottom(up) - texture.get_height())
