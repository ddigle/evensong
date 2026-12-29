extends "res://tools/fight_bot.gd"
## The first dungeon's chapel (Chapel, Config.CHAPEL_*): one player alone in sight of those at prayer goes for the priest once he is near him, else for the
## nearest. Won: nobody of them is left.
##   godot --headless --path game --script res://tools/chapel_bot.gd -- (fight_bot.gd's flags)
## (Two seeds whose rooms are alike round where he starts give the same fight.) Its lines end with when (seconds) the prayer was seen, broken off or done.


func title() -> String:
	return "chapel"


func map() -> int:
	return Config.MAP_DUNGEON


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	if a.chapel == null:
		return "no chapel"
	p.teleport(a.chapel.gather_for_test(a))
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	bot.first = a.chapel.priest
	for e: StringName in a.chapel.take_events():
		bot.fight.note += "%s@%d " % [e, bot.fight.seconds]


func won(a: Arena) -> bool:
	return not a.chapel.gathered()
