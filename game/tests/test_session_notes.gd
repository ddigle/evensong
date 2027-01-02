extends "res://tests/base_test.gd"
## The session halves of the playtest's words (12-11): what the HUD of a session's player (the host's own and a client's) says from what
## changes on its machine, where offline the same words come from Main's own steps. One process: main.tscn offline, then made a client
## (NetSession.role, a SessionClient with nothing on the wire) and ticked through Main's session branch (_physics_process).

const SaveWorldTest := preload("res://tests/test_save_world.gd")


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
	_check_calm(main)
	_check_daylight(main)
	_check_room(main, p)
	_check_bag(main, p)
	_check_call(main, p)
	_check_named(main, p)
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


## Others gain a name of deeds (NetSession.deeds_told), the room full: one line however many they are, once nothing else is said.
func _check_others_named(main: Main, classes: PackedStringArray) -> void:
	for id: StringName in NamesKo.VOWS:
		for class_id: String in Config.CLASSES:
			var one: String = NamesKo.others_named([["가".repeat(Config.SAVE_NAME_MAX), class_id, id]])
			check(UiText.width(one) <= Hud.note_room(Vector2i(480, 270)), "%s: one line (%d of %d)" % [one, UiText.width(one), Hud.note_room(Vector2i(480, 270))])
	var most: String = NamesKo.others_named([["가".repeat(Config.SAVE_NAME_MAX), "herbalist", &"few_wounds"], [], [], [], [], [], [], []])
	check(UiText.width(most) <= Hud.note_room(Vector2i(480, 270)), "%s: one line" % most)
	var names: Dictionary[int, String] = main.net.names
	main.net.names = {1: "안나", 2: "bob"}
	main.hud._kept_back.clear()
	_clear_notes(main)
	main.hud.note("다른 말")
	main._on_deeds_told([] as Array[int])
	check(main.hud._kept_back.is_empty(), "only the list changed: nothing to say")
	main._on_deeds_told([1] as Array[int])
	main._on_deeds_told([2, 3] as Array[int])
	main._on_deeds_told([1] as Array[int])
	main.hud.say_kept_back()
	check_eq(main.hud._note_texts, PackedStringArray(["다른 말"]), "not over what is being said")
	check_eq(main.hud._kept_back.size(), 1, "and one line waits, not one each")
	_clear_notes(main)
	main.hud.say_kept_back()
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.OTHERS_NAMED.format({"who": "안나", "n": 3})]), "three of them, in one line")
	_clear_notes(main)
	main._on_deeds_told([2] as Array[int])
	main.hud.say_kept_back()
	check_eq(main.hud._note_texts, PackedStringArray(["bob 님이 이름을 얻었습니다 · 지도자를 꺾은 %s" % NamesKo.item(Vow.iron(classes[2]))]), "the next one alone, those before him said")
	_clear_notes(main)
	main._on_deeds_told([1] as Array[int])
	var role: NetSession.Role = main.net.role
	main.net.role = NetSession.Role.OFFLINE
	main.hud.say_kept_back()
	check(main.hud._note_texts.is_empty() and main.hud._kept_back.is_empty(), "the room is closed: nobody is told of any more")
	main.net.role = role
	main.net.names = names


## The name over an elite near a guest is the one of its two tricks the host's record says, as alone (Main._update_trick_names).
func _check_named(main: Main, p: Player) -> void:
	main.net.client._combat_on(Config.MAP_SURFACE, main.world)
	var a: Arena = main.net.client.combat.arena
	var h: HereticSim = HereticSim.new()
	h.id = 9
	h.make(HereticSim.CROSSBOW, true)
	h.pos = p.sim_position + Vector2(40.0, 0.0)
	a.heretics.append(h)
	for trick: bool in [false, true]:
		h.trick = trick
		main.net.client.combat_view.sync([p] as Array[Player], true)
		main._update_trick_names()
		var node: Heretic = main.net.client.combat_view.heretics.get(h.id, null)
		check(node != null and node.trick_name != null and node.trick_name.visible and node.trick_name.text == NamesKo.trick(h), "a guest sees its name (its other trick: %s)" % trick)
	main.net.client.drop_combat()
	main.net.client.combat = null
	main._update_trick_names()  # with nothing left to name
	var guest: SessionClient = main.net.client
	main.net.client = null
	main.net.role = NetSession.Role.HOST
	main.net.options = CliOptions.current()
	main.net.host = SessionHost.new(main.net)
	main.net.host.arenas[Config.MAP_SURFACE] = main.arenas[Config.MAP_SURFACE]
	main.net.host.views[Config.MAP_SURFACE] = main.combat_views[Config.MAP_SURFACE]
	main.arenas[Config.MAP_SURFACE].heretics.append(h)
	main.combat_views[Config.MAP_SURFACE].sync([p] as Array[Player], true)
	main._update_trick_names()
	var hosts: Heretic = main.combat_views[Config.MAP_SURFACE].heretics.get(h.id, null)
	check(hosts != null and hosts.trick_name != null and hosts.trick_name.visible, "and so does the host")
	main.arenas[Config.MAP_SURFACE].heretics.erase(h)
	main.net.host = null
	main.net.options = null
	main.net.role = NetSession.Role.CLIENT
	main.net.client = guest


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
## it opened (the next step's line; a note to who is down in the first dungeon, where that line is empty) and, later, what waits there, as offline.
func _check_entrance2(main: Main) -> void:
	check(SurfaceGen.entrance2_rect(main.world.data).has_area(), "the surface has the second entrance")
	_clear_notes(main)
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main._on_altar_raised(Config.ENTRANCE2_TIER, 0)
	var way: Vector2i = main._entrance2_way()
	check(main.hud.next_step == PackedStringArray(["", NamesKo.next_enter2(way)]) and not main.hud._note_texts.has(NamesKo.entrance2_open(way)), "up here the next step says where (%s, %s)" % [
		main.hud.next_step, main.hud._note_texts])
	_clear_notes(main)
	main.hud._calm = Config.NOTE_CALM_TICKS
	main._guide_tick()
	check(main.hud._note_texts.has(NamesKo.ENTRANCE2_HOLDS), "then what waits there (%s)" % [main.hud._note_texts])
	_clear_notes(main)
	main.player.data = main.worlds[Config.MAP_DUNGEON].data
	main._on_altar_raised(Config.ENTRANCE2_TIER, 0)
	main.player.data = main.world.data
	check(main.hud._note_texts.has(NamesKo.entrance2_open(way)), "to who is below a note says where (%s)" % [main.hud._note_texts])
	main.hud._kept_back.clear()
	main.world_progress().altar_tier = 0


## Playtest 12-11 (dungeon1-2, dungeon1-4, dungeon1-12) in a session: the host drains its boss's events in net/, so the fight this machine
## draws (the host's own, a client's mirror: here a mirror) says it as it changes: back home whole after blows landed, the first pillar a miner
## cracks in a fight; the leader's death from the world's flag (the saint's way, _say_saint_fell). Review (12-12): through the session branch
## (the client's mirror where SessionBots.boss_here finds it: this machine on the dungeon), so the branch's call is what is tested.
func _check_boss(main: Main) -> void:
	var data: WorldData = main.worlds[Config.MAP_DUNGEON].data
	var combat: NetCombat = NetCombat.new()
	combat.map = Config.MAP_DUNGEON
	combat.arena = Arena.mirror(data)
	var ma: Arena = combat.arena
	ma.boss = BossFight.mirror(ma, main.arenas[Config.MAP_DUNGEON].boss.site(), false)
	var me: NetMember = NetMember.new()
	me.slot = 0
	me.player = main.player
	me.map_id = Config.MAP_DUNGEON
	main.net.local = me
	combat.known = true
	main.net.client.combat = combat
	main.current_map = Config.MAP_DUNGEON
	var f: BossFight = ma.boss
	var b: BossSim = f.sim
	check(main.boss_fight() == f, "the mirror is the fight this machine draws")
	var said: Callable = func() -> int:
		return main.hud._note_texts.count(NamesKo.PILLAR_DEBRIS) + main.hud._note_texts.count(NamesKo.boss_reset(BossSim.LEADER))
	_clear_notes(main)
	_session_tick(main)
	b.state = BossSim.State.CHASE
	_session_tick(main)
	b.state = BossSim.State.RETURN
	b.state = BossSim.State.SLEEP
	_session_tick(main)
	check_eq(said.call(), 0, "woke and went home whole: nothing said (%s)" % [main.hud._note_texts])
	b.state = BossSim.State.CHASE
	_session_tick(main)
	b.hp = b.hp_max - 40
	_session_tick(main)
	f.set_pillar_state(0, 1, -1, false)
	_session_tick(main)
	f.set_pillar_state(1, 1, -1, false)
	_session_tick(main)
	check_eq(main.hud._note_texts.count(NamesKo.PILLAR_DEBRIS), 1, "the first pillar cracked in the fight: said once")
	b.state = BossSim.State.RETURN
	_session_tick(main)
	b.state = BossSim.State.SLEEP
	b.hp = b.hp_max
	_session_tick(main)
	check_eq(main.hud._note_texts.count(NamesKo.boss_reset(BossSim.LEADER)), 1, "back home whole after blows landed: said (%s)" % [main.hud._note_texts])
	b.state = BossSim.State.CHASE
	_session_tick(main)
	f.set_pillar_state(2, 1, -1, false)
	_session_tick(main)
	check_eq(main.hud._note_texts.count(NamesKo.PILLAR_DEBRIS), 2, "a new fight: its first pillar said again")
	check(not " ".join(main.hud._note_texts).contains("배입니다"), "woken by one: nothing of its strength")
	for n: int in [2, 4, 9] as Array[int]:
		b.state = BossSim.State.SLEEP
		b.hp_max = b.own_hp_for(1)
		_session_tick(main)
		_clear_notes(main)
		b.state = BossSim.State.CHASE
		b.hp_max = b.own_hp_for(n)
		b.hp = b.hp_max
		_session_tick(main)
		_session_tick(main)
		check_eq(main.hud._note_texts.count(NamesKo.boss_grown(BossSim.LEADER, n, 1.0 + 0.8 * (n - 1))), 1, "woken by %d: said once (%s)" % [n, main.hud._note_texts])
	_clear_notes(main)
	b.state = BossSim.State.SLEEP
	_session_tick(main)
	check(not " ".join(main.hud._note_texts).contains("배입니다"), "asleep again, for nine as it was: not said")
	b.state = BossSim.State.CHASE
	_session_tick(main)
	check_eq(main.hud._note_texts.count(NamesKo.boss_grown(BossSim.LEADER, 9, 7.4)), 1, "woken by the same nine again: said again")
	b.state = BossSim.State.SLEEP
	b.hp_max = b.own_hp_for(2)
	_session_tick(main)
	b.state = BossSim.State.CHASE
	_session_tick(main)
	_clear_notes(main)
	b.hp_max = b.own_hp_for(3)
	_session_tick(main)
	_session_tick(main)
	check_eq(main.hud._note_texts.count(NamesKo.boss_grown(BossSim.LEADER, 3, 2.6)), 1, "a third joins the fight: said again (%s)" % [main.hud._note_texts])
	main._watched_fight = null
	_clear_notes(main)
	_session_tick(main)
	_session_tick(main)
	check(not " ".join(main.hud._note_texts).contains("배입니다"), "come upon it already awake: only what comes after is said")
	b.state = BossSim.State.SLEEP
	b.hp_max = b.own_hp_for(1)
	b.hp = b.hp_max
	main.current_map = Config.MAP_SURFACE
	main.net.client.combat = null
	main.net.local = null
	_session_tick(main)
	_clear_notes(main)
	main.net.client.tally_msgs = 1
	main._say_saint_fell()
	main.world.data.progress.defeat_boss()
	main._say_saint_fell()
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.BOSS_FELL]), "the leader's death (the world message's flag): said")


## A boss called back (NetProtocol.Note.CALL_*), as this machine reads it; and the guest's own file, written once his payment is paid back.
func _check_call(main: Main, p: Player) -> void:
	var me: NetMember = NetMember.new()
	me.slot = 1
	me.player = p
	me.map_id = Config.MAP_SURFACE
	var other: NetMember = NetMember.new()
	other.slot = 2
	other.class_id = "archer"
	main.net.local = me
	main.net.members[1] = me
	main.net.members[2] = other
	var said: Callable = func(note: int, n: int, cell: Vector2i = Walls.NO_CELL) -> PackedStringArray:
		_clear_notes(main)
		main._on_told(note, cell, n, Config.MAP_DUNGEON)
		return main.hud._note_texts.duplicate()
	var friend: String = NamesKo.friend_name("", "archer")
	check_eq(said.call(NetProtocol.Note.CALL_STANDS, 1), PackedStringArray([NamesKo.told(NetProtocol.Note.CALL_STANDS, 1, Config.MAP_DUNGEON)]), "one's own call")
	var theirs: PackedStringArray = said.call(NetProtocol.Note.CALL_STANDS, 2)
	check(theirs.size() == 2 and theirs.has(NamesKo.told(NetProtocol.Note.CALL_STANDS, 2, Config.MAP_DUNGEON, friend)) and theirs.has(NamesKo.CALL_EACH),
		"another's: who, and that each pays for his own (%s)" % [theirs])
	var share: PackedStringArray = said.call(NetProtocol.Note.CALL_SHARE_LEFT, 2)
	check(share.size() == 1 and share[0].contains(NamesKo.class_name_of("archer")), "a share left: the class of the number, not the player of that slot (%s)" % [share])
	var awake: Vector2i = Vector2i(Crafting.CALL_WHYS.find(Crafting.WHY_CALL_AWAKE), 0)
	var not_mine: PackedStringArray = said.call(NetProtocol.Note.CALL_REFUSED, 2, awake)
	check(not_mine.is_empty() and main.hud.refused_now() != NamesKo.refusal(Crafting.WHY_CALL_AWAKE, "recipe"), "another's refusal: nothing")
	said.call(NetProtocol.Note.CALL_REFUSED, 1, awake)
	check_eq(main.hud.refused_now(), NamesKo.refusal(Crafting.WHY_CALL_AWAKE, "recipe"), "his own: why")
	main.hud.clear_refusal()
	var full: int = SessionHost.LATE_WHYS.find(Potions.WHY_FULL_HP)
	said.call(NetProtocol.Note.CAME_TO_NOTHING, 2, Vector2i(full, 0))
	check(main.hud.refused_now().is_empty(), "another's bottle that did nothing: nothing")
	said.call(NetProtocol.Note.CAME_TO_NOTHING, 1, Vector2i(full, 0))
	check_eq(main.hud.refused_now(), NamesKo.refusal(Potions.WHY_FULL_HP), "his own: why")
	check(SessionHost.late_number("a new one") == SessionHost.LATE_UNKNOWN and SessionHost.LATE_WHYS.size() < SessionHost.LATE_UNKNOWN,
		"one the host has no number for has none that a later build could give another")
	said.call(NetProtocol.Note.CAME_TO_NOTHING, 1, Vector2i(SessionHost.LATE_UNKNOWN, 0))
	check_eq(main.hud.refused_now(), NamesKo.REFUSED_ANY, "a reason of a later build: the plain words")
	main.hud.clear_refusal()
	said.call(NetProtocol.Note.CAME_TO_NOTHING, 1, Vector2i(SessionHost.LATE_WHYS.find(Skills.WHY_RESOURCE), Skills.Slot.SIGNATURE + 1))
	check(main.hud.refused_now().is_empty() and main.hud._skill_text == NamesKo.skill_refusal(Skills.WHY_RESOURCE, p.class_id()) and main.hud._skill_text_refused
		and p.skills.shows_refusal(Skills.Slot.SIGNATURE), "a skill's: on the skill row's line (%s)" % main.hud._skill_text)
	for why: String in SessionHost.LATE_WHYS:
		check(NamesKo.refusal(why) != NamesKo.REFUSED_ANY or NamesKo.skill_refusal(why, "") != NamesKo.SKILL_REFUSED_ANY, "'%s' has words" % why)
	_clear_notes(main)
	main._fell_said_ms.fill(-Main.FELL_SAID_MS - 1)  # the leader's first fall was said a moment ago here
	main._on_told(NetProtocol.Note.CALL_WON, Walls.NO_CELL, 0, Config.MAP_DUNGEON)
	main._say_fall(BossSim.LEADER)
	check_eq(main.hud._note_texts.size(), 1, "its fall is said once, seen or told")
	_clear_notes(main)
	main._fell_said_ms.fill(-Main.FELL_SAID_MS - 1)
	var seen: BossFight = BossFight.mirror(Arena.mirror(main.worlds[Config.MAP_DUNGEON].data), main.arenas[Config.MAP_DUNGEON].boss.site(), false)
	seen.sim.state = BossSim.State.DEAD
	seen.called = true
	main._say_watched_fall(seen, false)
	main._on_told(NetProtocol.Note.CALL_WON, Walls.NO_CELL, 0, Config.MAP_DUNGEON)
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.told(NetProtocol.Note.CALL_WON, 0, Config.MAP_DUNGEON)]), "seen before it is told: once too")
	main.net.members.clear()
	main.net.local = null
	# An open bench follows what the host's word changes: the row comes with the first word of a host, here.
	var progress: WorldProgress = main.world_progress()
	progress.fights.clear()  # this world was played alone: a guest has none
	var bench: Crafting.StationAt = Crafting.StationAt.new()
	bench.kind = Crafting.RELIC
	main.open_crafting(bench)
	main._redraw_chest()
	var rows: int = main.hud.crafting.recipes.size()
	progress.heard_calls = 0
	progress.revision += 1
	main._redraw_chest()
	check(main.crafting_open() and main.hud.crafting.recipes.size() == rows + 1 + Config.VOWS.keys().filter(func(id: StringName) -> bool: return Vow.boss_of(id) == Config.CALL_LEADER).size() and main.hud.crafting.recipes.has(Crafting.recipe(Config.CALL_LEADER)),
		"an open bench is drawn again (%d, %d)" % [rows, main.hud.crafting.recipes.size()])
	main.close_crafting()
	# His file: once when he has paid, once when he is paid back.
	main._character_live = true
	main.character_name = "guest"
	progress.set_paid(WorldProgress.BOSS_LEADER, 1 << Config.CLASSES.find(p.class_id()) | 1 << Config.CLASSES.find("archer"))
	main._calls_owed = -1
	main._tick_progress_saves()
	check_eq([main._calls_owed, main._call_save_in], [1, 0], "come in with it paid: nothing to write")
	main._calls_owed = 0
	main._tick_progress_saves()
	check_eq([main._calls_owed, main._call_save_in], [1, Main.CALL_SAVE_TICKS - 1], "paid now: written shortly after")
	var dir: String = OS.get_temp_dir().path_join("evensong_test_notes_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	main.saves = SaveStore.new(dir)
	main.save_writes = true
	for i: int in 2 * Main.CALL_SAVE_TICKS:
		main._tick_progress_saves()
	check_eq([main._calls_owed, main._call_save_in], [1, 0], "once")
	check(FileAccess.file_exists(main.saves.character_path("guest")), "and it is written")
	progress.set_paid(WorldProgress.BOSS_LEADER, 0)
	main._tick_progress_saves()
	check_eq([main._calls_owed, main._call_save_in], [0, Main.CALL_SAVE_TICKS - 1], "paid back: the same")
	for i: int in Main.CALL_SAVE_TICKS:
		main._tick_progress_saves()
	check_eq(main._call_save_in, 0, "and once")
	main._character_live = false
	main.character_name = ""
	main.save_writes = false
	main.saves = null
	SaveWorldTest._remove_dir(dir)


## start-7, night-8: a session's evening and morning say what they mean (since 2-4a a client runs the host's hour from its world message, and
## the session branch shows it: _show_daylight). The morning's word comes a moment after the host's own dawn (Main._look_for_morning).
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
	var p: WorldProgress = main.world_progress()
	main.net.client.hour.day = p.day
	main.day_clock.set_ticks(0)
	p.begin_day(p.day + 1)
	_session_tick(main, Main.MORNING_WAIT_TICKS + 2)
	check(main.hud._note_texts.is_empty(), "the clock is past the dawn: the host's word of the new day is waited for (%s)" % [main.hud._note_texts])
	main.net.client.hour.day = p.day
	_session_tick(main, Main.MORNING_WAIT_TICKS - 1)
	check(main.hud._note_texts.is_empty(), "and a second more, for what the morning brought (%s)" % [main.hud._note_texts])
	_session_tick(main, Main.MORNING_WAIT_TICKS)
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.DAWN]), "the morning is said, once")
	# loop 12-23: a guest that comes in during the evening or the night is told so once; by day nothing.
	for row: Array in [[dusk + 10, [NamesKo.DUSK_FIRST, NamesKo.DUSK_SAFE]], [Config.DAY_TICKS + 10, [NamesKo.NIGHT_JOINED, NamesKo.DUSK_SAFE]],
			[DayClock.cycle() - 10, [NamesKo.DAWN_JOINED, NamesKo.DUSK_SAFE]], [10, []]]:
		_clear_notes(main)
		main._day_phase_logged = -1
		var hour: int = row[0]
		var want: Array = row[1]
		main.day_clock.set_ticks(hour)
		_session_tick(main, 2)
		check_eq(Array(main.hud._note_texts), want, "a guest's first look at hour %d" % hour)
	main.net.client.hour = null


## together-7 (v21, NetSession.room_changed): who came in or left is said, by name or else by class; the pause menu lists the room.
func _check_room(main: Main, p: Player) -> void:
	_clear_notes(main)
	main._on_room_changed(true, "bob", "archer")
	main._on_room_changed(false, "", "cleric")
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.room_left("", "cleric"), NamesKo.room_joined("bob", "archer")]),
		"in, then out (the newest on top)")
	check_eq(NamesKo.room_left("", "cleric"), "인도자 님이 나갔습니다", "no name: the class says who")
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
		main.net.deeds[slot] = &"first_leader"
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
	_check_others_named(main, classes)
	# Another's name hangs over its head, not over the empty ground once it is dead.
	var friend: NetMember = NetMember.new()
	friend.player = add_node(Player.new()) as Player
	friend.map_id = me.map_id
	friend.player.sim_position = p.sim_position
	main.net.members = {0: me, 1: friend}
	main.net.names[1] = "안나"
	main._update_head_names()
	check(friend.player.head_name != null and friend.player.head_name.visible, "a friend beside: the name")
	friend.player.vitals.life = Vitals.Life.DEAD
	main._update_head_names()
	check(friend.player.head_name != null and not friend.player.head_name.visible, "dead: no name over the empty ground")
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
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_BAG))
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
	# A friend took it up while he was dead: nothing sends him back to an empty tile.
	main._on_death_bag(Config.MAP_SURFACE, cell)
	p.vitals.life = Vitals.Life.DEAD
	_session_tick(main)
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_NONE))
	_clear_notes(main)
	p.vitals.life = Vitals.Life.ALIVE
	_session_tick(main)
	check(main.hud._note_texts.is_empty(), "taken up by a friend: not said (%s)" % [main.hud._note_texts])
	main._on_death_bag(-1, Vector2i.ZERO)
	check(not main.hud.dead_bag, "no bag fell: no line")
	# loop 12-24: due and not up again: the altar is being carried, said once the host's answer is overdue.
	p.vitals.life = Vitals.Life.DEAD
	p.vitals.life_ticks = Config.RESPAWN_TICKS
	_session_tick(main, Main.RESPAWN_LATE_TICKS + 2)
	check(not main.hud.dead_waits, "the altar stands here: nothing said of it")
	var altar: Rect2i = main.world.data.altar_rect
	main.world.data.altar_rect = Rect2i()
	main._respawn_due = 0
	_session_tick(main)
	check(not main.hud.dead_waits, "just due: the count as always")
	_session_tick(main, Main.RESPAWN_LATE_TICKS + 1)
	check(main.hud.dead_waits, "a second later: it waits for the altar")
	main.world.data.altar_rect = altar
	check(UiText.width(NamesKo.DEAD_WAITS) <= Config.VIEW_SIZE.x - 16, "its line fits the view (%d px)" % UiText.width(NamesKo.DEAD_WAITS))
	p.vitals.life = Vitals.Life.ALIVE
	p.vitals.life_ticks = 0
	_session_tick(main)
	check(not main.hud.dead_waits, "up again: gone")
	# loop 12-24: a new entry of the world's collection is said in a session as it is alone.
	_clear_notes(main)
	main._note_entry(&"take_lamp_fox", 3)
	check_eq(main.hud._note_texts, PackedStringArray(["컬렉션 3/%d · %s" % [main.world_collection().there_are(), NamesKo.entry(&"take_lamp_fox")]]), "a new entry is said")
	_clear_notes(main)
	p.vitals.life = Vitals.Life.DEAD
	_session_tick(main)
	_clear_notes(main)
	p.vitals.life = Vitals.Life.ALIVE
	_session_tick(main)
	check(main.hud._note_texts.is_empty(), "and nothing at the respawn")

## Review finding (confirmed): a client's surface clock runs from host_now(), the newest host tick heard plus its own ticks since; a state batch
## that comes late (heard after the client ran past its tick) pulls it back a tick or two, so near the dusk the phase went day, dusk, day, dusk
## and the evening was said twice. SessionClient._run_clock holds it for a small step back (Config.NET_CLOCK_HOLD_TICKS). Review (12-12): the
## host's hour message at the phase's edge itself, heard in the frame of the late batch, held too (and the morning's, whose clock wraps to 0);
## a longer step back of a new hour message still sets it.
func _check_clock_hold() -> void:
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	for edge: int in [dusk, DayClock.cycle()]:
		var after: int = DayClock.phase_at(edge % DayClock.cycle())
		for with_hour: bool in [false, true]:
			var c: SessionClient = _clock_client()
			var s: NetSession = c.s
			var w: NetProtocol.WorldState = NetProtocol.WorldState.new()
			w.tick = 1000
			w.clock = edge - 1000 + 900  # the edge at host tick 1100 (the dawn's end: the host's clock wraps to 0 there)
			c.hour = w
			c._heard(1095)
			var phases: Array[int] = []
			var host_ticks: Array[int] = []
			for i: int in 12:
				s.tick += 1
				if i == 6:
					c._heard(1098)  # a batch the host sent at 1098 comes now, when this client is at 1101 by its own count
					if with_hour:  # and the host's message of the edge's hour (sent at 1100) in the same frame (on_tally)
						var at_edge: NetProtocol.WorldState = NetProtocol.WorldState.new()
						at_edge.tick = 1100
						at_edge.clock = edge % DayClock.cycle()
						c.hour = at_edge
				c._run_clock()
				host_ticks.append(c.host_now())
				if phases.is_empty() or phases.back() != s.day.phase():
					phases.append(s.day.phase())
			var what: String = "%s%s" % [DayClock.PHASE_NAMES[after], " with its hour message" if with_hour else ""]
			check(host_ticks[6] < host_ticks[5], "%s: the late batch pulls host_now back (%s)" % [what, host_ticks])
			check_eq(phases, [DayClock.phase_at(edge - 1), after] as Array[int], "%s: but the clock does not step back across the edge" % what)
			s.queue_free()
	var c2: SessionClient = _clock_client()
	var w2: NetProtocol.WorldState = NetProtocol.WorldState.new()
	w2.tick = 1000
	w2.clock = dusk
	c2.hour = w2
	c2._heard(1000)
	c2.s.tick += 10
	c2._run_clock()
	var shown: int = c2.s.day.ticks
	var again: NetProtocol.WorldState = NetProtocol.WorldState.new()
	again.tick = c2.host_now()
	again.clock = shown - 30  # the host's own hour (a rejoin's, a correction): taken as it is
	c2.hour = again
	c2._run_clock()
	check_eq(c2.s.day.ticks, shown - 30, "a new hour message still sets it")
	var pinned: NetProtocol.WorldState = NetProtocol.WorldState.new()
	pinned.tick = c2.host_now()
	pinned.clock = shown - 33
	pinned.pinned = true  # --time on the host: its clock as it is
	c2.hour = pinned
	c2._run_clock()
	check(c2.s.day.ticks == shown - 33 and c2.s.day.pinned, "a pinned one too, a small step back as well")
	c2.s.queue_free()


## A client with nothing on the wire and its session's clock (no ticks of its own: the test steps NetSession.tick).
func _clock_client() -> SessionClient:
	var s: NetSession = add_node(NetSession.new()) as NetSession
	s.set_physics_process(false)
	s.set_process(false)
	s.day = DayClock.new()
	return SessionClient.new(s)


## In a fight what can wait does (Hud.calm): after it, one at a time with a pause before each, the oldest first and the entries in one line. A warning and
## what he is to do now come at once.
func _check_calm(main: Main) -> void:
	var hud: Hud = main.hud
	hud._kept_back.clear()
	hud._prompt_told.clear()
	hud.show_prompt("")
	_clear_notes(main)
	var calms: Callable = func(ticks: int, foes: bool = false) -> Array[String]:
		for i: int in ticks:
			hud.calm(foes)
		return Array(Array(hud._note_texts), TYPE_STRING, &"", null)
	var none: Array[String] = []
	calms.call(1, true)
	calms.call(2)
	main._note_entry(&"take_lamp_fox", 3)  # the last blow's: counted a tick after nobody is left
	calms.call(1, true)
	hud.note_later("이름")
	main._note_entry(&"take_ash_owl", 4)
	hud.show_prompt("F", NamesKo.PROMPT_SHRINE)
	check_eq(calms.call(Config.NOTE_CALM_TICKS * 2, true), none, "nothing of it over the fight")
	hud.warn("철 검이 곧 부서집니다")
	hud.show_prompt("F", NamesKo.PROMPT_PILLAR)
	check_eq(calms.call(1, true), [NamesKo.PILLAR_DEBRIS, "철 검이 곧 부서집니다"] as Array[String], "a warning and what he must know now: at once")
	calms.call(Config.NOTE_CALM_TICKS * 2)
	check_eq(hud._note_texts.size(), 2, "it is over, and those two still to be read")
	_clear_notes(main)
	check_eq(calms.call(Config.NOTE_CALM_TICKS - 1), none, "then a pause")
	calms.call(1, true)
	check_eq(calms.call(Config.NOTE_CALM_TICKS - 1), none, "a new one from the last blow on")
	var both: String = "컬렉션 4/%d · %s 외 하나" % [main.world_collection().there_are(), NamesKo.entry(&"take_lamp_fox")]
	check_eq(calms.call(1), [both] as Array[String], "the oldest first: two entries in one line")
	check(hud._note_until[0] - Time.get_ticks_msec() <= Config.NOTE_MS, "as long as an entry's note always stays")
	calms.call(Config.NOTE_CALM_TICKS * 2)
	check_eq(hud._note_texts.size(), 1, "the next not over it")
	_clear_notes(main)
	main.player.vitals.life = Vitals.Life.DOWN
	check_eq(calms.call(Config.NOTE_CALM_TICKS * 2), none, "nor to who is down")
	main.player.vitals.life = Vitals.Life.ALIVE
	check_eq(calms.call(1), ["이름"] as Array[String], "but once he is up")
	_clear_notes(main)
	check_eq(calms.call(Config.NOTE_CALM_TICKS * 2), none, "each once")
	check(hud._kept_back.is_empty(), "and none left")
	hud.note("다른 말")
	hud.show_prompt("F", NamesKo.PROMPT_SHRINE)
	check_eq(hud._note_texts.size(), 1, "what the shrine does: not over another")
	_clear_notes(main)
	hud.show_prompt("F", NamesKo.PROMPT_SHRINE)
	check_eq(hud._note_texts, PackedStringArray([NamesKo.SHRINE_STOPS]), "but as he stands by it with nobody after him and nothing else to read")
	_clear_notes(main)
	main._note_entry(&"take_lamp_fox", 3)
	check_eq(hud._note_texts.size(), 1, "with no fight on an entry is said as it comes")
	_clear_notes(main)
	for id: StringName in NamesKo.ENTRIES:
		var ids: Array[StringName] = [id]
		ids.resize(10)
		var words: String = NamesKo.entries_new(ids, Collection.total(), Collection.total())
		check(UiText.width(words) <= Hud.note_room(Vector2i(480, 270)), "'%s' in one line" % words)
