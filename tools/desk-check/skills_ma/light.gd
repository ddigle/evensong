extends "film.gd"
## The skills whose light lay over whoever cast them, each twice: as it was (_before) and held down in the picture of whole dots (_after, CastFx.for_dots). A place and a
## class a line in light.txt; without --start-map=dungeon it is where the game begins, by the hour asked for,
## and only the first of them.
## The lines "FILM <class>_<skill>_...": what is burnt out of each picture, in % ("white").
const THESE: Dictionary[StringName, Array] = {
	&"paladin": [Skills.BULWARK, Skills.JUDGEMENT],
	&"archer": [Skills.STAR_RAIN],
	&"cleric": [Skills.ROSE_WINDOW, Skills.EVENING_BELL],
	&"miner": [Skills.BRIGHT_VEIN, Skills.UPHEAVAL],
	&"herbalist": [Skills.MOON_CAPS],
}


func _all(p: Player) -> void:
	var place: String = "" if CliOptions.current().start_map == Config.MAP_DUNGEON else "_village"
	for id: StringName in THESE[p.class_id()].slice(0, THESE[p.class_id()].size() if place.is_empty() else 1):
		for dots: bool in [false, true] as Array[bool]:
			CastFx.for_dots = dots
			await _skill(p, Skills.Slot.CHOICE, id, Vector2.UP if id == Skills.UPHEAVAL else Vector2.RIGHT, place + ("_after" if dots else "_before"))
