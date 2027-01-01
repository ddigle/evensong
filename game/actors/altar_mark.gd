class_name AltarMark
extends Sprite2D
## M5b: a small altar over the head of the player carrying the altar (PATH: hand-placed pixels, assets/concept/05-ui/fable-marks).
## Unshaded so it reads in the dark (the carried altar gives no light); of a tall figure's only its flames are (FINE). The node is a child of the Player (on the feet): right over the head,
## above the effect marks only while the player shows some (raise).

const PATH: String = "res://art/fable/marks/altar_mark_f01.png"
## The same in a tall figure's dots (TallSheet.DOT), seen as the picture of whole dots sees the ground: fable-marks/src/fine.py. Two cells: the stone, in the light he
## stands in, and its flames (`fire`), which shine.
const FINE: String = "res://art/fable/marks/altar_mark_fine_f01.png"

var fine: bool = false
var fire: Sprite2D


func _init() -> void:
	name = &"AltarMark"
	centered = false
	texture = load(PATH)
	material = FixtureView.unshaded_material()
	fire = Sprite2D.new()
	fire.name = &"Fire"
	fire.centered = false
	fire.hframes = 2
	fire.frame = 1
	fire.material = material
	fire.visible = false
	add_child(fire)
	raise(false)
	visible = false


## 2-3: its bottom edge just over the head, or (`up`) over the effect marks; `over` a `tall` figure's (TallFigure.over, px).
func raise(up: bool, tall: bool = false, over: int = 0) -> void:
	if tall != fine:
		fine = tall
		texture = load(FINE if fine else PATH)
		hframes = 2 if fine else 1
		material = null if fine else FixtureView.unshaded_material()
		fire.texture = texture
		fire.visible = fine
		scale = Vector2.ONE * (TallSheet.DOT if fine else 1.0)
	position = Vector2(-int(get_rect().size.x) / 2, -get_rect().size.y) * scale + Vector2(0.0, PrayerMark.bottom(up) - over)
