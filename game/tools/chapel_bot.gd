extends "res://tools/fight_bot.gd"
## The first dungeon's chapel (Chapel, Config.CHAPEL_*): one player alone in sight of those at prayer goes for the priest once he is near him, else for the
## nearest. Won: nobody of them is left.
##   godot --headless --path game --script res://tools/chapel_bot.gd -- (fight_bot.gd's flags)
## A seed whose dungeon has none is left out (new maps: 1, 10 and 23). (Two seeds whose rooms are alike round where he starts give the same fight.) Its lines end with when (seconds) the prayer was seen, broken off or done.


var _said: Array[int] = []


func title() -> String:
	return "chapel"


func map() -> int:
	return Config.MAP_DUNGEON


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	if a.chapel == null:
		left_out = "its first dungeon has no chapel"
		return ""
	p.teleport(a.chapel.gather_for_test(a))
	_said.clear()
	a.told.connect(func(note: int, _cell: Vector2i, _n: int) -> void: _said.append(note))
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	bot.first = a.chapel.priest
	for note: int in _said:
		var word: String = NetProtocol.Note.find_key(note)
		bot.fight.note += "%s@%d " % [word.to_lower().trim_prefix("chapel_"), bot.fight.seconds]
	_said.clear()


func won(a: Arena) -> bool:
	return not a.chapel.gathered()
