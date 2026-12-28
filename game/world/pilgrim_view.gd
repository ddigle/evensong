class_name PilgrimView
extends VillagerView
## How the pilgrim looks (Pilgrim): a PLACEHOLDER till he has sheets of his own: the miller's, in a dusky cloth, with a small lamp he carries.

## PROVISIONAL (by eye): the cloth's tint, the lamp's reach (px), strength and place from his feet.
const CLOTH: Color = Color(0.66, 0.68, 0.86)
const LAMP_PX: int = 48
const LAMP: float = 0.7
const LAMP_AT: Vector2 = Vector2(0.0, -14.0)

var lamp: PointLight2D


func _init() -> void:
	super(&"miller")
	id = &"pilgrim"
	name = &"Pilgrim"
	body.modulate = CLOTH
	lamp = TorchLight.small(LAMP_PX, LAMP, LAMP_AT)
	add_child(lamp)


func show_name(on: bool, player_feet: Vector2 = Vector2.INF) -> void:
	super(on, player_feet)
	tag.show_name(NamesKo.PILGRIM, on and visible and not bubble.talking())
