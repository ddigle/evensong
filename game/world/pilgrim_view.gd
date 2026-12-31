class_name PilgrimView
extends VillagerView
## How the pilgrim looks (Pilgrim): a PLACEHOLDER till he has sheets of his own: the miller's, in a dusky cloth, with a small lamp he carries.

## PROVISIONAL (by eye): the cloth's tint; the lamp in his hand: its colours (rim, flame) and its place from his feet. A picture that glows, no light: the
## road's lamps are lights enough.
const CLOTH: Color = Color(0.66, 0.68, 0.86)
const LAMP_RIM: Color = Color(0.93, 0.6, 0.24)
const LAMP_FLAME: Color = Color(1.0, 0.9, 0.62)
const LAMP_AT: Vector2 = Vector2(6.0, -11.0)
## A figure of his own whose sheet has no lamp holds ShotArt's "lamp", in the picture's dots; the middle of it from his feet as he looks out of the picture.
const LAMP_FINE_AT: Vector2 = Vector2(3.75, -5.0)

static var _lamp_picture: ImageTexture

var lamp: Sprite2D


func _init() -> void:
	super(&"miller")
	id = &"pilgrim"
	name = &"Pilgrim"
	body.modulate = CLOTH
	if _lamp_picture == null:
		var img: Image = Image.create(4, 5, false, Image.FORMAT_RGBA8)
		img.fill(LAMP_RIM)
		img.fill_rect(Rect2i(1, 1, 2, 3), LAMP_FLAME)
		_lamp_picture = ImageTexture.create_from_image(img)
	lamp = Sprite2D.new()
	lamp.name = &"Lamp"
	lamp.texture = _lamp_picture
	lamp.material = FixtureView.unshaded_material()
	lamp.position = LAMP_AT
	add_child(lamp)


func be_tall(on: bool) -> void:
	super(on)
	lamp.texture = ShotArt.sheet("lamp") if tall != null else _lamp_picture as Texture2D
	lamp.scale = Vector2.ONE * (TallSheet.DOT if tall != null else 1.0)
	_show_lamp()


## A figure of his own may have a lamp of its own.
func _show_tall(sec: float) -> void:
	super(sec)
	_show_lamp()


func _show_lamp() -> void:
	lamp.visible = tall == null or not tall.glows()
	lamp.position = LAMP_AT if tall == null else LAMP_FINE_AT * Vector2(-1.0 if tall.left() else 1.0, 1.0)


func show_name(on: bool, player_feet: Vector2 = Vector2.INF) -> void:
	super(on, player_feet)
	tag.show_name(NamesKo.PILGRIM, on and visible and not bubble.talking())
