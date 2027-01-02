extends "res://tools/hauler_bot.gd"
## The one who carries the load of the day (hauler_bot.gd) and several who go after him together, from the dungeon's stairs:
##   godot --headless --path game --script res://tools/hauler_crew_bot.gd -- --classes=paladin,archer[,...] (hauler_bot.gd's flags) [--ahead=middle|room]
## --classes: who they are, all of them in every chase. --ahead: the last of them already waits half way along his way, or where it ends, and goes after him
## once he sees him, or once he has turned on somebody. A line a chase: won (caught) or not (gone=1: he got away; noway=1: that world has no way for him; else
## all of them are down); turnedat: where he first turned (% of his way); all_taken, falls: what all of them lost, and how often one fell. The rest of the line is
## the first one's. Of fight_bot.gd's flags it heeds --hands, --gears, --seeds, --potions, --poison, --herbs, --react, --minds, --over, --closes, --leads, --taunts, --runes, --element and --guard. Who falls is out, as in party_bot.gd.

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
			print("\n%s, %s, %s, %s, %s: caught %d of %d\n%s\n" % [title(), PlayerBot.seen_as(), ",".join(classes), gear, hand, caught, n, PlayerBot.said()])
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
	var door: Vector2 = main.player.sim_position
	for i: int in range(1, players.size()):
		players[i].teleport(door)  # all on one place while it fills: he comes only where nobody sees him
	for p: Player in players:
		for c: Dictionary in p.respawn_due.get_connections():  # nobody comes back at the altar: the map would go with him
			var back: Callable = c["callable"]
			p.respawn_due.disconnect(back)
	crew = players
	var why: String = ""
	for p: Player in players:
		if why.is_empty():
			why = PlayerBot.dress(p, gear, {&"potion_healing": potions, &"potion_poison": poison if p.class_id() == Potions.HERB_CLASS else 0,
				Config.HERBALIST_MATERIAL_ITEM: herbs if p.class_id() == Potions.HERB_CLASS else 0})
		if why.is_empty():
			why = _cut(p)
	if why.is_empty():
		why = set_up(a, main.player, world_seed)
	if not why.is_empty():
		_wrong("%s seed %d: %s" % [gear, world_seed, why])
		return null
	var falls: Array[int] = [0]
	var bots: Array[Chaser] = []
	for i: int in players.size():
		var p: Player = players[i]
		p.vitals.hp = Config.PLAYER_HP_MAX
		p.vitals.stamina = Config.STAMINA_MAX
		p.hurt.connect(func(_amount: int, down: bool) -> void: falls[0] += int(down))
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
		if not closes.is_empty():
			bot.closes = closes == "on"
		bot.leads = leads
		bot.taunts = "ready" if taunts else "never"
		bot.casts_over = over
		bots.append(bot)
	if not why.is_empty():
		_wrong("%s seed %d: %s" % [gear, world_seed, why])
		return null
	var turned_at: String = ""
	var got: int = 0
	for t: int in max_seconds * Config.NET_TICK_RATE:
		var him: HereticSim = a.hauler.him
		if him != null and a.hauler.way != null and a.hauler.does != Hauler.Does.FIGHTS:
			var start: Vector2 = Arena.spawn_feet(a.hauler.way.start)
			got = maxi(got, roundi(100.0 * start.distance_to(him.pos) / maxf(start.distance_to(Arena.spawn_feet(a.hauler.way.end)), 1.0)))
		for bot: Chaser in bots:
			bot.him = him
			bot.way_tiles = 20000
			if him != null and bot.seeks_from > t and (a.hauler.does == Hauler.Does.FIGHTS or him.flees and bot._clear(him.pos) and bot.player().sim_position.distance_to(him.pos) < Config.HAULER_SEES_PX):
				bot.seeks_from = 0
				bot.stay = Vector2.INF
			bot.play()
		for e: EditLog.WorldEdit in a.step(main.players_on(map())):
			main.current_world().apply_edit(e)
		if a.stat("haulers_turned") > 0 and turned_at.is_empty():
			turned_at = str(got)
		if bots[0].over(won(a), _no_way or a.stat("haulers_gone") > 0 or players.all(func(p: Player) -> bool: return not p.vitals.alive())):
			break
	var fight: PlayerBot.Fight = bots[0].fight
	fight.note = "got=%d turnedat=%s noway=%d gone=%d falls=%d all_taken=%d" % [got, turned_at, int(_no_way), a.stat("haulers_gone"), falls[0],
		bots.reduce(func(sum: int, bot: Chaser) -> int: return sum + bot.fight.taken, 0)]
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
