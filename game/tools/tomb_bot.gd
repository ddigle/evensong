extends "res://tools/fight_bot.gd"
## The second dungeon's sealed tomb (Tomb, Config.TOMB_*) and one player alone who opens it, standing before it: won, its root is dead. Nobody else is about.
##   godot --headless --path game --script res://tools/tomb_bot.gd -- (fight_bot.gd's flags) [--first=root|near]
## --first: whom he goes for (root: the root as soon as it is up, near: whoever is nearest)

var _root_first: bool = false


func title() -> String:
	return "tomb"


func own_flag(flag: String, value: String) -> bool:
	_root_first = value == "root"
	return flag == "--first" and value in ["root", "near"]


func map() -> int:
	return Config.MAP_DUNGEON2


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	if a.tomb == null:
		return "no tomb"
	p.teleport(Arena.spawn_feet(Vector2i(a.tomb.rect.position.x + 1, a.tomb.rect.end.y)))
	a.tomb.press(a, p)
	a.tomb.sure -= Tomb.SURE_FROM_TICKS
	for e: EditLog.WorldEdit in a.tomb.press(a, p):
		EditLog.apply_to_data(a.data, e)
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	bot.first = a.tomb.root if _root_first else null
	bot.stay = Arena.spawn_feet(Vector2i(a.tomb.rect.position.x + 1, a.tomb.rect.end.y))  # out of the room nobody more comes


func won(a: Arena) -> bool:
	return a.data.get_value(WorldData.Layer.PLACEABLE, a.tomb.rect.position) == WorldData.PLACEABLE_TOMB_EMPTY
