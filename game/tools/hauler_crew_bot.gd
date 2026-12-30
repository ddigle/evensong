extends "res://tools/hauler_bot.gd"
## The one who carries the load of the day (hauler_bot.gd) and several who go after him together, from the dungeon's stairs:
##   godot --headless --path game --script res://tools/hauler_crew_bot.gd -- --classes=paladin,archer[,...] (hauler_bot.gd's flags) [--ahead=middle|room]
## --classes: who they are, all of them in every chase. --ahead: the last of them already waits half way along his way, or where it ends, and goes after him
## once he sees him. A line a chase: caught, gone, or down when all of them are; how often he turned, and where he was then (% of his way).

const PartyBot = preload("res://tools/party_bot.gd")

var ahead: String = ""


func title() -> String:
	return "crew%d%s" % [classes.size(), "" if ahead.is_empty() else "+" + ahead]


func own_flag(flag: String, value: String) -> bool:
	if flag == "--ahead":
		ahead = value
		return value in ["middle", "room"]
	return super(flag, value)


func _go() -> void:
	for hand: String in hands:
		for gear: String in gears:
			var n: int = 0
			var caught: int = 0
			for s: String in seeds:
				var f: PlayerBot.Fight = await _chase(hand, gear, s.to_int())
				if f == null:
					quit(1)
					return
				print(f.line("%s hand=%s" % [title(), hand]))
				n += int(not _no_way)
				caught += int(f.result == "won")
			print("\n%s, %s, %s, %s: caught %d of %d\n" % [title(), ",".join(classes), gear, hand, caught, n])
	quit(0)


func _chase(hand: String, gear: String, world_seed: int) -> PlayerBot.Fight:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = PlayerBot.flags(classes[0], PackedStringArray(["--world=CrewBot", "--no-save", "--seed=%d" % world_seed, "--weather=clear",
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_crew_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	main.travel(map())
	main.ensure_combat(map())
	var a: Arena = main.arenas[map()]
	a.spawning = false
	a.herd = null
	a.heretics.clear()
	a.elite_rest = 0
	var players: Array[Player] = [main.player]
	for c: String in classes.slice(1):
		var ally: Player = PartyBot.joined(main, c)
		ally.action_impact.connect(PartyBot.lands.bind(main, a, ally))
		players.append(ally)
	var why: String = ""
	for p: Player in players:
		if why.is_empty():
			why = PlayerBot.dress(p, gear, {&"potion_healing": potions, &"potion_poison": poison if p.class_id() == Potions.HERB_CLASS else 0,
				Config.HERBALIST_MATERIAL_ITEM: herbs if p.class_id() == Potions.HERB_CLASS else 0})
	if why.is_empty():
		why = set_up(a, main.player, world_seed)
	var door: Vector2 = main.player.sim_position
	var bots: Array[Chaser] = []
	for i: int in players.size():
		var p: Player = players[i]
		p.vitals.hp = Config.PLAYER_HP_MAX
		p.vitals.stamina = Config.STAMINA_MAX
		var at: Vector2 = _by(a, door, i)
		var bot: Chaser = player(main, a, p, hand, gear, world_seed) as Chaser
		if i > 0 and i == players.size() - 1 and not ahead.is_empty() and a.hauler.way != null:
			at = Arena.spawn_feet(a.hauler.way.middle if ahead == "middle" else a.hauler.way.end)
			bot.stay = at
			bot.seeks_from = max_seconds * Config.NET_TICK_RATE
		if at == Vector2.INF and why.is_empty():
			why = "no place for %d" % i
		p.teleport(at)
		bot.react = react
		bot.minds = minds
		bot.cares = minds
		bots.append(bot)
	if not why.is_empty():
		_wrong("%s seed %d: %s" % [gear, world_seed, why])
		return null
	var turned_at: String = ""
	for t: int in max_seconds * Config.NET_TICK_RATE:
		if players[0].vitals.alive():
			each_tick(a, bots[0])  # what hauler_bot.gd writes of him
		for bot: Chaser in bots:
			bot.him = a.hauler.him
			bot.way_tiles = 20000
			if a.hauler.him != null and a.hauler.him.flees and bot.seeks_from > t and bot._clear(a.hauler.him.pos) and bot.player().sim_position.distance_to(a.hauler.him.pos) < Config.HAULER_SEES_PX:
				bot.seeks_from = 0
				bot.stay = Vector2.INF
			bot.play()
		for e: EditLog.WorldEdit in a.step(main.players_on(map())):
			main.current_world().apply_edit(e)
		if a.stat("haulers_turned") > 0 and turned_at.is_empty():
			turned_at = str(_far)
		if bots[0].over(won(a), _no_way or a.stat("haulers_gone") > 0 or players.all(func(p: Player) -> bool: return not p.vitals.alive())):
			break
	if players[0].vitals.alive():
		each_tick(a, bots[0])
	var fight: PlayerBot.Fight = bots[0].fight
	fight.note += " turnedat=%s downs=%d noway=%d gone=%d" % [turned_at, players.filter(func(p: Player) -> bool: return not p.vitals.alive()).size(), int(_no_way), a.stat("haulers_gone")]
	root.remove_child(main)
	main.free()
	return fight


## The `i`th place by the stairs he came down (0: his own).
static func _by(a: Arena, door: Vector2, i: int) -> Vector2:
	var n: int = 0
	for ring: float in [0.0, 18.0, 30.0]:
		for turn: int in (8 if ring > 0.0 else 1):
			var feet: Vector2 = door + Vector2(ring, 0).rotated(turn * TAU / 8.0)
			if ring == 0.0 or Movement.can_stand(a.data, feet) and Combat.line_clear(a.data, Combat.body_point(door), Combat.body_point(feet)):
				if n == i:
					return feet
				n += 1
	return Vector2.INF
