extends "res://tests/base_test.gd"
## M12a through main.tscn offline: the dungeon's arena has the boss fight from the world seed (the surface's none), the world's progress is one
## object on both maps' data, the fight's view (the boss, a node per pillar), --test-boss next to the arena (asleep) and inside it (awake),
## the HUD's boss bar (in its room while it is awake, else none), a kill through the local player's sword (the relic in the inventory,
## the world's flag, the log), the relic bench's altar upgrade through the crafting panel (tier 1: the light, the zone, the raised altar's picture, the row
## refused after), --test-pillar-hits and --test-altar-tier, the new flags' and bot commands' parsing, the bot's boss commands.

const TICK: float = 1.0 / 60.0


func run() -> Array[String]:
	_check_cli_and_bot()
	await _check_main()
	await _check_host_lost_dead()
	return failures


## Audit 2: a client that loses its host after the leader died plays on with the pillars as the host's fight left them (its mirror: standing,
## cracked, rubble), not every one laid down as for a boss dead by the flag (BossFight.setup). The mirror's state is set after the snapshot, as
## pillar events would (the snapshot's site is stale by then).
func _check_host_lost_dead() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	main.set_physics_process(false)
	await await_frames(2)
	var data: WorldData = main.worlds[Config.MAP_DUNGEON].data
	data.progress.defeat_boss()
	var site: BossFight.Site = main.arenas[Config.MAP_DUNGEON].boss.site()
	# A client's state: no offline arena on the dungeon, the host's fight mirrored on its data (dead), the three signals not connected.
	main.arenas.erase(Config.MAP_DUNGEON)
	var ma: Arena = Arena.mirror(data)
	ma.boss = BossFight.mirror(ma, site, true)
	var mirror: BossFight = ma.boss
	var hits: Array[int] = [9, 4, 0, 3]
	for i: int in mini(hits.size(), mirror.pillars.size()):
		mirror.set_pillar_state(i, hits[i], -1, hits[i] >= BossFight.Pillar.hits_per_state() * 3)
	var before: Array = []
	for pl: BossFight.Pillar in mirror.pillars:
		before.append([pl.hits, pl.fallen, data.blockers.has(pl.tile)])
	check(mirror.pillars.size() >= 3 and str(before[2]) == str([0, false, true]), "host lost: the mirror has standing pillars (%s)" % str(before))
	var p: Player = main.player
	for pair: Array in [[p.died, main._on_died], [p.respawn_due, main._on_respawn_due], [p.hurt, main._on_hurt]]:
		var sig: Signal = pair[0]
		var to: Callable = pair[1]
		sig.disconnect(to.bind(p))
	main.net.role = NetSession.Role.CLIENT
	main._on_net_ended("lost the host", NetSession.EXIT_FAILED)
	var f: BossFight = main.arenas[Config.MAP_DUNGEON].boss if main.arenas.has(Config.MAP_DUNGEON) else null
	if not check(f != null and f != mirror and f.sim != null and not f.sim.alive(), "host lost: an offline fight, the boss dead"):
		main.get_parent().remove_child(main)
		main.free()
		return
	var after: Array = []
	for pl2: BossFight.Pillar in f.pillars:
		after.append([pl2.hits, pl2.fallen, data.blockers.has(pl2.tile)])
	check_eq(after, before, "host lost: the pillars as the host's fight left them")
	main.get_parent().remove_child(main)
	main.free()


func _check_cli_and_bot() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--test-boss", "--test-boss-hp=5", "--test-boss-attack=burn",
		"--test-pillar-hits=1:4,3:9", "--test-altar-tier=1"]))
	check(o.errors.is_empty(), "good flags: %s" % ", ".join(o.errors))
	var outside: bool = o.test_boss_at == null
	check(o.test_boss and outside, "--test-boss: next to the arena")
	check_eq(o.test_boss_hp, 5, "--test-boss-hp")
	check_eq(o.test_boss_attack, "burn", "--test-boss-attack")
	check_eq(o.test_pillar_hits, {0: 4, 2: 9} as Dictionary[int, int], "--test-pillar-hits")
	check_eq(o.test_altar_tier, 1, "--test-altar-tier")
	var o2: CliOptions = CliOptions.parse(PackedStringArray(["--test-boss=0,3"]))
	var at_off: bool = o2.test_boss_at == Vector2i(0, 3)
	check(o2.errors.is_empty() and at_off, "--test-boss=dx,dy")
	for bad: String in ["--test-boss=1", "--test-boss=x,2", "--test-boss-hp=0", "--test-boss-hp=x", "--test-boss-attack=bite",
			"--test-pillar-hits=0:1", "--test-pillar-hits=1", "--test-pillar-hits=9:1", "--test-altar-tier=4", "--test-altar-tier=-1"]:
		check(not CliOptions.parse(PackedStringArray([bad])).errors.is_empty(), "%s is refused" % bad)
	check_eq(NetBot.new().parse("aimboss;bossfight:60;bossfight:60,20;waitboss:awake;waitboss:dead,300"), "", "the bot's boss commands parse")
	for bad2: String in ["aimboss:1", "bossfight", "bossfight:0", "bossfight:x", "waitboss", "waitboss:angry", "waitboss:dead,0"]:
		check_ne(NetBot.new().parse(bad2), "", "%s is refused" % bad2)
	var bot: NetBot = NetBot.new()
	bot.parse("waitboss:awake,30;aimboss;bossfight:5,20")
	bot.boss_state = "sleep"
	bot.step(Vector2.ZERO)
	check(bot.index == 0, "waitboss waits")
	bot.boss_state = "awake"
	bot.boss_aim = Vector2(100, 0)
	bot.step(Vector2.ZERO)
	check_eq(bot.index, 1, "awake: waitboss is over")
	var b: NetBot.Action = bot.step(Vector2.ZERO)
	check(b.aiming and b.mouse == Vector2(100, 0), "aimboss aims at it")
	check_eq(b.dir, Vector2i(1, 0), "bossfight walks up past its px")
	var c: NetBot.Action = bot.step(Vector2(90, 0))
	check(c.use_held, "and swings within it")
	bot.boss_aim = null
	bot.step(Vector2(90, 0))
	check(bot.finished, "dead: on to the next (the end)")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.arenas[Config.MAP_SURFACE].spawning = false
	main.arenas[Config.MAP_DUNGEON].spawning = false
	var f: BossFight = main.boss_fight()
	check(f != null and f.sim != null, "offline: the dungeon's arena has the boss fight")
	check(main.arenas[Config.MAP_SURFACE].boss == null, "the surface's none")
	check_eq(f.room.describe(), BossRoom.for_seed(CliOptions.current().world_seed).describe(), "its room from the world seed")
	check(main.world.data.progress != null and main.world.data.progress == main.worlds[Config.MAP_DUNGEON].data.progress,
		"one progress on both maps")
	var view: CombatView = main.combat_views[Config.MAP_DUNGEON]
	check(view.boss_view != null, "the dungeon's view draws the fight")
	check_eq(view.boss_view.pillar_nodes.size(), f.pillars.size(), "a node per pillar")
	check(view.boss_view.boss != null and view.boss_view.boss.get_parent() == main.worlds[Config.MAP_DUNGEON].entities,
		"the boss among the dungeon's entities")
	check_eq(main.worlds[Config.MAP_DUNGEON].data.content_hash(), DungeonGen.GOLDEN_HASH, "the dungeon still hashes golden")
	# --test-boss: next to the arena, asleep.
	main.spawn("paladin")
	var p: Player = main.player
	p.local_input = false
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--test-boss"])))
	check_eq(main.current_map, Config.MAP_DUNGEON, "in the dungeon")
	check(not f.room.holds(p.sim_position), "outside its room")
	var near_door: int = 99
	for d: Vector2i in f.room.doors:
		near_door = mini(near_door, BossRoom.cheb(d, Aim.feet_cell(p.sim_position)))
	check_eq(near_door, 1, "beside a doorway")
	for t: int in 30:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, p.sim_position, false, false, false, TICK)
		main.step_combat(TICK)
		main._show_boss_bar()
	check_eq(f.sim.state, BossSim.State.SLEEP, "it sleeps")
	check(main.hud.boss_ratio < 0.0, "no boss bar")
	# Inside: it wakes; the bar shows.
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--test-boss=0,3"])))
	check(f.room.holds(p.sim_position), "in its room")
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, p.sim_position, false, false, false, TICK)
	main.step_combat(TICK)
	main._show_boss_bar()
	check(f.sim.awake(), "awake")
	check_eq(main.hud.boss_ratio, 1.0, "the bar: full")
	check_eq(main.hud.boss_phase, 1, "phase 1")
	# Playtest 12-11 (dungeon1-4): out in the corridor within its sight the bar stays; out of its sight it goes. A blow, then home: whole
	# again, said; home again without a blow since: nothing.
	p.teleport(Arena.spawn_feet(Main.outside_door(f.room, main.worlds[Config.MAP_DUNGEON].data)))
	main._show_boss_bar()
	check(not f.room.holds(p.sim_position) and main.hud.boss_ratio > 0.0, "out in the corridor within its sight: the bar stays")
	p.teleport(f.sim.pos + Vector2(0, f.sim.own("sight_px") + 40))
	main._show_boss_bar()
	check(main.hud.boss_ratio < 0.0, "out of its sight and its room: no bar")
	main._log_boss(main.arenas[Config.MAP_DUNGEON])
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	f.hit(10, p.get_instance_id())
	f.reset("home")
	main._log_boss(main.arenas[Config.MAP_DUNGEON])
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.boss_reset(BossSim.LEADER)]), "home after a blow: said")
	f.reset("home")
	main._log_boss(main.arenas[Config.MAP_DUNGEON])
	check_eq(main.hud._note_texts.size(), 1, "home again with no blow since: nothing more")
	# A tier-1 sword through Main: its damage on the boss and its wear (the M7a swing rule, as on a heretic).
	f.frozen = true
	p.teleport(f.sim.pos + Vector2(0, 18))
	p.inventory.add(&"sword_t1", 1)
	var t1_slot: int = -1
	for s1: int in p.inventory.size():
		var st1: ItemStack = p.inventory.stack_at(s1)
		if st1 != null and st1.id == &"sword_t1":
			t1_slot = s1
	p.inventory.select(t1_slot)
	var t1: ItemStack = p.inventory.stack_at(t1_slot)
	var dur: int = t1.durability
	var hp_before: int = f.sim.hp
	for t1t: int in 60:  # the swing's whole action (0.8 s), so the next press starts a new one
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, f.aim_point(), true, t1t == 0, t1t == 0, TICK)
		main.step_combat(TICK)
	check_eq(hp_before - f.sim.hp, Gear.attack_damage(t1, Combat.attack_for(&"sword_t1").damage), "main: a tier-1 sword's damage on the boss")
	check_eq(t1.durability, dur - Config.GEAR_WEAR_PER_ATTACK, "main: it wears one swing's wear")
	# A kill through the local player's sword: the relic, the flag.
	f.sim.hp = 1
	main.hud._text_key()  # the HUD's look at the bag before (a frame's)
	var sword: int = -1
	for s: int in p.inventory.size():
		var st: ItemStack = p.inventory.stack_at(s)
		if st != null and st.id == &"sword":
			sword = s
	p.inventory.select(sword)
	for t2: int in 60:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, f.aim_point(), true, t2 == 0, t2 == 0, TICK)
		main.step_combat(TICK)
		main._show_boss_bar()
		if not f.sim.alive():
			break
	check(not f.sim.alive(), "main: the sword killed it")
	check_eq(p.inventory.count_of(Config.BOSS_RELIC), 1, "main: the relic in the inventory")
	check(main.world_progress().boss_defeated, "main: the world's flag")
	check(main.hud.boss_ratio < 0.0, "main: dead, no bar")
	# Playtest 12-11 (dungeon1-2): the fall and the relic are said (the relic newest, what it is for); a click with it in hand says where
	# it is used.
	main.hud._text_key()
	check(main.hud._note_texts.has(NamesKo.BOSS_FELL) and main.hud._note_texts[0] == NamesKo.RELIC_GOT[Config.BOSS_RELIC]
		and main.hud._note_until[0] - Time.get_ticks_msec() > Config.NOTE_MS, "the fall and the relic said (%s)" % ", ".join(main.hud._note_texts))
	main.hud._text_key()
	check_eq(main.hud._note_texts.count(NamesKo.RELIC_GOT[Config.BOSS_RELIC]), 1, "once")
	check(main.hud.record_now().size() == 3 and main.hud.record_now()[0].begins_with(NamesKo.boss(BossSim.LEADER)), "the fight's record is told (%s)" % main.hud.record_now())
	var relic_slot: int = -1
	for s3: int in p.inventory.size():
		var st3: ItemStack = p.inventory.stack_at(s3)
		if st3 != null and st3.id == Config.BOSS_RELIC:
			relic_slot = s3
	p.inventory.select(relic_slot)
	for t3: int in 63:  # the killing swing ends first
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(0, 16), t3 >= 60, t3 == 60, t3 == 60, TICK)
		main.step_combat(TICK)
	check_eq(main.hud.refused_now(), NamesKo.RELIC_USE, "a click with the relic says where it is used")
	p.inventory.select(sword)
	# The relic bench's upgrade through the panel.
	main.travel(Config.MAP_SURFACE)
	var at: Vector2i = main.world.data.altar_rect.position + Vector2i(-1, 5)
	for x: int in Config.RELIC_BENCH_FOOTPRINT.x:
		main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at + Vector2i(x, 0), WorldData.PLACEABLE_RELIC))
	p.teleport(Arena.spawn_feet(at + Vector2i(1, 1)))
	var station: Crafting.StationAt = Crafting.station_near(main.world.data, p.sim_position)
	check(station != null and station.kind == Crafting.RELIC, "at the relic bench")
	main.open_crafting(station)
	var row: int = -1
	for i: int in main.hud.crafting.recipes.size():
		if main.hud.crafting.recipes[i].is_upgrade():
			row = i
	check(row >= 0, "the upgrade row shows (the relic was held)")
	check(main.hud.crafting.progress == main.world_progress(), "the panel checks it against the world's progress")
	var zone_before: float = main.world.safe_zone.radius
	main.craft_row(row)
	check_eq(main.world_progress().altar_tier, 1, "main: tier 1")
	check_eq(p.inventory.count_of(Config.BOSS_RELIC), 0, "main: the relic spent")
	check_eq(main.world.safe_zone.radius, float(9 * Config.TILE), "main: the zone 9 tiles (was %d)" % roundi(zone_before))
	check_eq(main.world.altar.tier, 1, "main: the altar raised")
	check_eq(SessionHost.altar_picture(main.world), Village.layout(Village.Kind.OAK).altars["1"]["base"], "main: the raised altar's picture")
	check_eq(main.world.lighting.altar_light.zone.radius, float(9 * Config.TILE), "main: the light is the zone")
	check(not main.crafting_open() and main.world.raise_view != null, "main: the panel closed, the ring of light runs (2-3)")
	# The click on that row closed the panel within its own press: the tick after it still reads the button, and uses nothing with it.
	check(p.make_frame(Vector2i.ZERO, p.sim_position + Vector2(20, 0), true, true, true).op == NetProtocol.Op.NONE, "main: the raise's click is no use of the item in hand")
	check_eq(Crafting.refusal(Crafting.recipe(Config.ALTAR_UPGRADE), "paladin", p.inventory, main.world_progress(), main.world.data),
		Crafting.WHY_TIER_PAST, "main: its recipe is refused now")
	# --test-pillar-hits and --test-altar-tier on the world as Main has it.
	main.put_test_boss(CliOptions.parse(PackedStringArray(["--test-pillar-hits=1:3,2:9"])))
	check_eq(f.pillars[0].look(), 1, "--test-pillar-hits: cracked")
	check(f.pillars[1].fallen and not main.worlds[Config.MAP_DUNGEON].data.blockers.has(f.pillars[1].tile), "--test-pillar-hits: 9 = rubble")
	# The seal's note points from where the altar stands, or stood: raised again with it in hand.
	var west: Vector2i = SurfaceGen.entrance2_rect(main.world.data).get_center() - main.world.data.altar_rect.get_center()
	var says: String = NamesKo.entrance2_open(west)
	# The next step's line says where it is from now on, so the raise has one note; what waits there comes when that one has been read.
	check(west.x < -24 and main.hud.next_step == PackedStringArray(["", NamesKo.next_enter2(west)]), "the second entrance is in the west, the next step says so (%s)" % main.hud.next_step)
	check(main.hud._note_texts.has(NamesKo.altar_raised(1)) and not main.hud._note_texts.has(says) and not main.hud._note_texts.has(NamesKo.ENTRANCE2_HOLDS),
		"no note says it again (%s)" % ", ".join(main.hud._note_texts))
	main.hud.say_kept_back()
	check(not main.hud._note_texts.has(NamesKo.ENTRANCE2_HOLDS), "what waits there: not over the raise's own")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.hud._record_until = 1  # the fight's, read
	main.hud.say_kept_back()
	# Playtest 12-11 (dungeon1-8): it stays the goal's time.
	check(main.hud._note_texts == PackedStringArray([NamesKo.ENTRANCE2_HOLDS]) and main.hud._note_until[0] - Time.get_ticks_msec() > Config.NOTE_MS,
		"then, by itself and for longer (%s)" % ", ".join(main.hud._note_texts))
	# Where the line has nothing of it (in the first dungeon as another raises it) or a vow's has its place, a note does: the newest, for longer.
	for there: String in ["below", "a vow's line"]:
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.hud.tomb_line = "a vow" if there == "a vow's line" else ""
		if there == "below":
			p.data = main.worlds[Config.MAP_DUNGEON].data
		main._on_altar_raised(1, 0)
		p.data = main.world.data
		check(main.hud._note_texts == PackedStringArray([says, NamesKo.altar_raised(1)]) and main.hud._note_until[0] - Time.get_ticks_msec() > Config.NOTE_MS,
			"%s: a note says it (%s)" % [there, ", ".join(main.hud._note_texts)])
	main.hud.tomb_line = ""
	main.hud._kept_back.clear()
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main.world_progress().altar_tier = 0
	main.world.altar_tier_changed()
	p.inventory.add(Config.BOSS_RELIC, 1)
	main.pick_up_altar(p)
	main.open_crafting(station)
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(Config.ALTAR_UPGRADE)))
	check(p.carrying_altar and main.world_progress().altar_tier == 1 and main.hud.next_step == PackedStringArray(["", NamesKo.next_enter2(west)]),
		"raised while carried: the same side (%s)" % main.hud.next_step)
	# Notes beside an open panel (K, a station) are read whole: they run under neither the panel nor its card.
	for pair: Array in [[true, "오염이 제단 빛 가까이 번져 옵니다"], [true, NamesKo.STEADY_ARMOR_NOTE],
			[false, NamesKo.altar_raised(1)], [true, NamesKo.ALTAR_TOP], [false, NamesKo.plot_waits([&"inn", &"smithy"] as Array[StringName])],
			[true, str(NamesKo.RELIC_GOT[Config.SAINT_RELIC])], [false, str(NamesKo.RELIC_GOT[Config.SAINT_RELIC])]]:
		var k: bool = pair[0]
		var text: String = pair[1]
		if k:
			main.toggle_collection()
		else:
			main.open_crafting(station)
		main.hud._note_texts = PackedStringArray([text])
		main.hud._note_until = PackedInt64Array([Time.get_ticks_msec() + Config.NOTE_MS])
		main.hud._refresh_card()
		var panel: Rect2i = CollectionPanel.panel_rect_for(main.hud.view_size()) if k else main.hud.crafting.panel_rect()
		var rows: PackedStringArray = main.hud.note_rows()[0]
		check_eq(" ".join(rows), text, "all of it is there, in %d rows" % rows.size())
		var at_note: Rect2i = Rect2i(main.hud.notes_at(), Vector2i(0, rows.size() * (UiText.LINE + 1) - 1))
		for line: String in rows:
			at_note.size.x = maxi(at_note.size.x, UiText.width(line))
		check(main.hud.card.visible and not at_note.intersects(main.hud.card.rect) and not at_note.intersects(panel),
			"%s open: '%s' at %s is clear of the card %s and the panel %s" % ["K" if k else "the bench", text, at_note, main.hud.card.rect, panel])
		main.close_collection()
		main.close_crafting()
	# The mouse on a stack in the grid: its card stands at the bottom left, and all the notes that may show stand over it, on the screen.
	main.open_crafting(station)
	main.hud.hover_at(Vector2(Hud.slot_origin(p.inventory.selected, p.inventory.hotbar_size, main.hud.view_size())) + Vector2(5, 5))
	for i: int in Config.NOTES_SHOWN:
		main.hud.note(NamesKo.STEADY_ARMOR_NOTE)
	main.hud._refresh_card()
	var all: Rect2i = Rect2i(main.hud.notes_at(), Vector2i(UiText.width(NamesKo.STEADY_ARMOR_NOTE), Config.NOTES_SHOWN * (UiText.LINE + 1)))
	check(main.hud.card.visible and main.hud.card.rect.position.x == InfoCard.MARGIN and not all.intersects(main.hud.card.rect)
		and Rect2i(Vector2i.ZERO, main.hud.view_size()).encloses(all), "a stack's card %s: the notes %s clear of it, on the screen" % [main.hud.card.rect, all])
	main.close_crafting()
