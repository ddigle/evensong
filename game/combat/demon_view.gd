class_name DemonView
extends SaintView
## The third dungeon's boss (BossSim.DEMON; docs/design/foes.md 8) in borrowed clothes: the saint's figure, warnings and effects, reddened and lit by fire, and
## sounds the game has, until it has its own. Its blows are the saint's kinds (BossSim.like), so what SaintView draws of a fight is right for it.

## PROVISIONAL (borrowed looks, not seen in a window yet).
const TINT: Color = Color(1.0, 0.55, 0.42)
const CROWN_COLOURS: Dictionary[String, Color] = {
	"k": Color8(0x1a, 0x10, 0x10), "g": Color8(0xd9, 0x4a, 0x1a), "s": Color8(0xb0, 0x6a, 0x5a), "S": Color8(0x6e, 0x3c, 0x36),
	"F": Color8(0xff, 0xc4, 0x4a),
}
const SOUNDS: Dictionary[StringName, StringName] = {&"slam": &"saint_slam", &"land": &"boss_erupt"}


func _init() -> void:
	super()
	name = &"Demon"
	light.color = Config.HERETIC_FIRE_LIGHT_COLOR
	ember.color = Config.HERETIC_FIRE_LIGHT_COLOR


func who() -> StringName:
	return BossSim.DEMON


func tint() -> Color:
	return TINT


func flash_sound(what: StringName) -> StringName:
	return SOUNDS.get(what, &"")


func beam_sound() -> StringName:
	return &"boss_volley"
