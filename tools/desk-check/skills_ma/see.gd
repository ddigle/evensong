extends "film.gd"
## The skills whose solids stood before whoever cast them, aimed down the picture and to its left: in what stands before the player there is a hole, as in a house
## (casts/solid.gdshader). The wall of light and the rocks beside them, that only touch it, are to stay as they are. A class a line in see.txt.
const THESE: Dictionary[StringName, Array] = {
	&"paladin": [Skills.JUDGEMENT, Skills.BULWARK],
	&"miner": [Skills.UPHEAVAL],
	&"herbalist": [Skills.MOON_CAPS],
}


func _all(p: Player) -> void:
	for id: StringName in THESE[p.class_id()]:
		for side: Vector2 in [Vector2.DOWN, Vector2.LEFT] as Array[Vector2]:
			await _skill(p, Skills.Slot.CHOICE, id, side)
