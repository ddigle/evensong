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
	_check_entrance2(main)
	_check_boss(main)
	_check_daylight(main)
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


## 2-4b opens the second entrance in sessions too: the raise to its tier (GameWorld.altar_raised, here or by anyone in the session) says where
## it opened and what waits there, as offline.
func _check_entrance2(main: Main) -> void:
	check(SurfaceGen.entrance2_rect(main.world.data).has_area(), "the surface has the second entrance")
	_clear_notes(main)
	main._on_altar_raised(Config.ENTRANCE2_TIER, 0)
	check(main.hud._note_texts.has(NamesKo.ENTRANCE2_HOLDS), "the raise that opens it says what waits there (%s)" % [main.hud._note_texts])


## Playtest 12-11 (dungeon1-2, dungeon1-4, dungeon1-12) in a session: the host drains its boss's events in net/, so the fight this machine
## draws (the host's own, a client's mirror: here a mirror) says it as it changes: back home whole after blows landed, the first pillar a miner
## cracks in a fight; the leader's death from the world's flag (the saint's way, _say_saint_fell).
func _check_boss(main: Main) -> void:
	var data: WorldData = main.worlds[Config.MAP_DUNGEON].data
	var ma: Arena = Arena.mirror(data)
	ma.boss = BossFight.mirror(ma, main.arenas[Config.MAP_DUNGEON].boss.site(), false)
	var f: BossFight = ma.boss
	var b: BossSim = f.sim
	_clear_notes(main)
	main._watch_boss(f)
	b.state = BossSim.State.CHASE
	main._watch_boss(f)
	b.state = BossSim.State.RETURN
	b.state = BossSim.State.SLEEP
	main._watch_boss(f)
	check(main.hud._note_texts.is_empty(), "woke and went home whole: nothing said (%s)" % [main.hud._note_texts])
	b.state = BossSim.State.CHASE
	main._watch_boss(f)
	b.hp = b.hp_max - 40
	main._watch_boss(f)
	f.set_pillar_state(0, 1, -1, false)
	main._watch_boss(f)
	f.set_pillar_state(1, 1, -1, false)
	main._watch_boss(f)
	check_eq(main.hud._note_texts.count(NamesKo.PILLAR_DEBRIS), 1, "the first pillar cracked in the fight: said once")
	b.state = BossSim.State.RETURN
	main._watch_boss(f)
	b.state = BossSim.State.SLEEP
	b.hp = b.hp_max
	main._watch_boss(f)
	check_eq(main.hud._note_texts.count(NamesKo.boss_reset(false)), 1, "back home whole after blows landed: said (%s)" % [main.hud._note_texts])
	b.state = BossSim.State.CHASE
	main._watch_boss(f)
	f.set_pillar_state(2, 1, -1, false)
	main._watch_boss(f)
	check_eq(main.hud._note_texts.count(NamesKo.PILLAR_DEBRIS), 2, "a new fight: its first pillar said again")
	_clear_notes(main)
	main.net.client.tally_msgs = 1
	main._say_saint_fell()
	main.world.data.progress.defeat_boss()
	main._say_saint_fell()
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.BOSS_FELL]), "the leader's death (the world message's flag): said")


## start-7, night-8: a session's evening and morning say what they mean (since 2-4a a client runs the host's hour from its world message, and
## the session branch shows it: _show_daylight). Already so; pinned here.
func _check_daylight(main: Main) -> void:
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	main.net.client.hour = NetProtocol.WorldState.new()
	main.day_clock.set_ticks(dusk - 1)
	_session_tick(main)
	_clear_notes(main)
	main.day_clock.set_ticks(dusk)
	_session_tick(main)
	check(main.hud._note_texts.has(NamesKo.DUSK_FIRST) or main.hud._note_texts.has(NamesKo.DUSK), "the evening is said (%s)" %
		[main.hud._note_texts])
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	_session_tick(main)
	_clear_notes(main)
	main.day_clock.set_ticks(0)
	_session_tick(main)
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.DAWN]), "the morning is said")
	main.net.client.hour = null

