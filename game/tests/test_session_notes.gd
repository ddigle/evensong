extends "res://tests/base_test.gd"
## The session halves of the playtest's words (12-11): what the HUD of a session's player (the host's own and a client's) says from what
## changes on its machine, where offline the same words come from Main's own steps. One process: main.tscn offline, then made a client
## (NetSession.role, a SessionClient with nothing on the wire) and ticked through Main's session branch (_physics_process).


func run() -> Array[String]:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	var role: int = main.net.role
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	_check_lifted(main, p)
	main.net.client = null
	main.net.role = role
	return failures


## One tick of Main's session branch.
static func _session_tick(main: Main, n: int = 1) -> void:
	for i: int in n:
		main._physics_process(1.0 / Config.NET_TICK_RATE)


static func _clear_notes(main: Main) -> void:
	main.hud._note_texts.clear()
	main.hud._note_until.clear()


## start-3: the host lifts the altar (its state's carrying flag comes to this player): said once as it happens, as offline.
func _check_lifted(main: Main, p: Player) -> void:
	_session_tick(main)
	_clear_notes(main)
	p.set_carrying_altar(true)
	_session_tick(main, 2)
	check_eq(main.hud._note_texts.count(NamesKo.ALTAR_LIFTED), 1, "the altar lifted: said once (%s)" % [main.hud._note_texts])
	p.set_carrying_altar(false)
	_session_tick(main)
	check_eq(main.hud._note_texts.count(NamesKo.ALTAR_LIFTED), 1, "put down: nothing more")
