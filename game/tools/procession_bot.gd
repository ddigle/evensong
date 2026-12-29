extends "res://tools/fight_bot.gd"
## The heretics' procession (Procession, Config.PROCESSION_*) and one player alone who waits where the priest will pray, and goes for him once he is
## near: won, the prayer is stopped; down, he fell or it was said to its end (the line's hp tells which). Nobody else is about.
##   godot --headless --path game --script res://tools/procession_bot.gd -- (fight_bot.gd's flags)

var _said: Array[StringName] = []


func title() -> String:
	return "procession"


func set_up(a: Arena, p: Player, world_seed: int) -> String:
	max_seconds = 240
	_said.clear()
	a.day.pin("night")
	for day: int in range(Config.PROCESSION_FROM_DAY, Config.PROCESSION_FROM_DAY + Config.PROCESSION_EVERY_DAYS + 2):
		if a.procession.source < 0:
			a.procession.call_up(a.spread, world_seed, day)
	if a.procession.source >= 0:
		a.procession._set_out(a, [] as Array[Player])
	if a.procession.way.is_empty():
		return "no procession comes"
	p.teleport(a.procession.place)
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	a.spawning = true  # or the arena steps no procession either
	a.spawn_timer = 2
	if a.procession.source >= 0:
		bot.stay = a.procession.place
	bot.first = a.procession.priest


func won(a: Arena) -> bool:
	_said.append_array(a.procession.take_events())
	return _said.has(&"stopped")


func lost(p: Player) -> bool:
	return not p.vitals.alive() or _said.has(&"done")
