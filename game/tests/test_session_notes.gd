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
	_check_room(main, p)
	_check_bag(main, p)
	main.net.client = null
	main.net.role = role
	_check_clock_hold()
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


## together-7 (v21, NetSession.room_changed): who came in or left is said, by name or else by class; the pause menu lists the room.
func _check_room(main: Main, p: Player) -> void:
	_clear_notes(main)
	main._on_room_changed(true, "bob", "archer")
	main._on_room_changed(false, "", "cleric")
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.room_left("", "cleric"), NamesKo.room_joined("bob", "archer")]),
		"in, then out (the newest on top)")
	check_eq(NamesKo.room_left("", "cleric"), "성직자 님이 나갔습니다", "no name: the class says who")
	var me: NetMember = NetMember.new()
	me.slot = 0
	me.player = p
	me.class_id = p.class_id()
	main.net.members = {0: me}
	main.net.local = me
	main.net.names = {0: "fern"}
	main.pause_menu.open()
	check(main.pause_menu._room.visible and main.pause_menu._room.text.contains(NamesKo.room_line("fern", p.class_id(), true)),
		"the pause menu lists the room ('%s')" % main.pause_menu._room.text)
	main.pause_menu.close()
	# A full room of the longest names still fits the screen, the host's addresses under it too.
	var classes: PackedStringArray = ["paladin", "miner", "archer", "cleric", "herbalist", "paladin", "miner", "archer", "cleric"]
	for slot: int in Config.MAX_PLAYERS:
		var o: NetMember = me if slot == 0 else NetMember.new()
		o.slot = slot
		o.class_id = classes[slot]
		main.net.members[slot] = o
		main.net.names[slot] = char(0x61 + slot).repeat(Config.SAVE_NAME_MAX)
	var view: Vector2 = Vector2(Config.VIEW_SIZE)
	var options: CliOptions = main.net.options
	main.net.options = CliOptions.new()
	for role: NetSession.Role in [NetSession.Role.CLIENT, NetSession.Role.HOST]:
		main.net.role = role  # the host's menu has its addresses under the list
		main.pause_menu.open()
		var need: Vector2 = main.pause_menu._menu.get_combined_minimum_size()
		note("a full room (%s): the pause menu needs %s of %s" % [role, need, view])
		check(need.x <= view.x and need.y <= view.y, "a full room's list fits the screen (%s of %s)" % [need, view])
		main.pause_menu.close()
	main.net.role = NetSession.Role.CLIENT
	main.net.options = options
	main.net.members = {}
	main.net.local = null
	main.net.names = {}
	main.pause_menu.open()
	check(not main.pause_menu._room.visible, "nobody known: no list")
	main.pause_menu.close()
	_clear_notes(main)


## night-6 (v21, NetSession.death_bag): the host says where the local player's bag fell: the dead screen's line, then the respawn's note.
func _check_bag(main: Main, p: Player) -> void:
	var cell: Vector2i = main.world.data.altar_rect.position + Vector2i(-20, 3)
	_session_tick(main)
	main._on_death_bag(Config.MAP_SURFACE, cell)
	check(main.hud.dead_bag, "the dead screen says a bag fell")
	p.vitals.life = Vitals.Life.DEAD
	_session_tick(main)
	_clear_notes(main)
	p.vitals.life = Vitals.Life.ALIVE
	_session_tick(main)
	check(not main.hud.dead_bag and main.hud._note_texts.has(Main.bag_words(p.sim_position, Config.MAP_SURFACE, cell)),
		"up again: where it lies (%s)" % [main.hud._note_texts])
	_session_tick(main, 2)
	check_eq(main.hud._note_texts.size(), 1, "once")
	main._on_death_bag(-1, Vector2i.ZERO)
	check(not main.hud.dead_bag, "no bag fell: no line")
	p.vitals.life = Vitals.Life.DEAD
	_session_tick(main)
	_clear_notes(main)
	p.vitals.life = Vitals.Life.ALIVE
	_session_tick(main)
	check(main.hud._note_texts.is_empty(), "and nothing at the respawn")

## Review finding (confirmed): a client's surface clock runs from host_now(), the newest host tick heard plus its own ticks since; a state batch
## that comes late (heard after the client ran past its tick) pulls it back a tick or two, so near the dusk the phase went day, dusk, day, dusk
## and the evening was said twice. SessionClient._run_clock holds it for a small step back (Config.NET_CLOCK_HOLD_TICKS); a new hour message
## still sets it.
func _check_clock_hold() -> void:
	var s: NetSession = add_node(NetSession.new()) as NetSession
	s.set_physics_process(false)
	s.set_process(false)
	s.day = DayClock.new()
	var c: SessionClient = SessionClient.new(s)
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	var w: NetProtocol.WorldState = NetProtocol.WorldState.new()
	w.tick = 1000
	w.clock = dusk - 1000 + 900  # the dusk at host tick 1100
	c.hour = w
	c._heard(1095)
	var phases: Array[int] = []
	var host_ticks: Array[int] = []
	for i: int in 12:
		s.tick += 1
		if i == 6:
			c._heard(1098)  # a batch the host sent at 1098 comes now, when this client is at 1101 by its own count
		c._run_clock()
		host_ticks.append(c.host_now())
		if phases.is_empty() or phases.back() != s.day.phase():
			phases.append(s.day.phase())
	check(host_ticks[6] < host_ticks[5], "the late batch pulls host_now back (%s)" % [host_ticks])
	check_eq(phases, [DayClock.Phase.DAY, DayClock.Phase.DUSK] as Array[int], "but the clock does not step back across the dusk")
	var shown: int = s.day.ticks
	var again: NetProtocol.WorldState = NetProtocol.WorldState.new()
	again.tick = c.host_now()
	again.clock = shown - 30  # the host's own hour (a rejoin's, a correction): taken as it is
	c.hour = again
	c._run_clock()
	check_eq(s.day.ticks, shown - 30, "a new hour message still sets it")
