extends "res://tools/fight_bot.gd"
## The second dungeon's sealed tomb (Tomb, Config.TOMB_*) and one player alone who opens it, standing before it: won, its root is dead. Nobody else is about.
##   godot --headless --path game --script res://tools/tomb_bot.gd -- (fight_bot.gd's flags) [--first=root|near] [--stays]
## Its lines end with what the tomb's vow asks (Config.VOWS &"unburied", Main._watch_tomb_vow): the blows he took since it opened, and when he first left
## its room and doorway (seconds; -1: never).
## --first: whom he goes for (root: the root as soon as it is up, near: whoever is nearest), --stays: he keeps to its room and doorway, as one with the vow does

var _root_first: bool = false
var _stays: bool = false
var _ticks: int = 0
var _left: float = -1.0


func title() -> String:
	return "tomb"


func own_flag(flag: String, value: String) -> bool:
	if flag == "--stays":
		_stays = true
		return true
	_root_first = value == "root"
	return flag == "--first" and value in ["root", "near"]


func map() -> int:
	return Config.MAP_DUNGEON2


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	if a.tomb == null:
		return "no tomb"
	_ticks = 0
	_left = -1.0
	p.teleport(Arena.spawn_feet(Vector2i(a.tomb.rect.position.x + 1, a.tomb.rect.end.y)))
	a.tomb.press(a, p)
	a.tomb.sure -= Tomb.SURE_FROM_TICKS
	for e: EditLog.WorldEdit in a.tomb.press(a, p):
		EditLog.apply_to_data(a.data, e)
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	bot.first = a.tomb.root if _root_first else null
	bot.within = a.tomb.floor.grow(1) if _stays else Rect2i()
	_ticks += 1
	if _left < 0.0 and not a.tomb.floor.grow(1).has_point(Aim.feet_cell(bot.player().sim_position)):
		_left = _ticks / float(Config.NET_TICK_RATE)
	bot.fight.note = "blows=%d left=%.1f" % [bot.player().blows_taken, _left]
	bot.stay = Arena.spawn_feet(Vector2i(a.tomb.rect.position.x + 1, a.tomb.rect.end.y))  # out of the room nobody more comes


func won(a: Arena) -> bool:
	return a.data.get_value(WorldData.Layer.PLACEABLE, a.tomb.rect.position) == WorldData.PLACEABLE_TOMB_EMPTY
