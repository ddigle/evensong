extends SceneTree
## One player alone (player_bot.gd) against one pack of three hounds (Config.HERETIC_KINDS hound), in the second dungeon or above ground at night, out
## of the light, with nobody else about: they come together from one side, 100 to 130 px off, and have seen him. The real game offline, nothing written.
##   godot --headless --path game --script res://tools/hound_bot.gd -- [--where=dungeon2|night] [--hands=novice,ordinary] [--classes=paladin,archer]
##         [--gears=basic,iron,silver] [--seeds=1,2,3,4] [--potions=3] [--poison=0] [--react=15] [--stats]
## One "EVENSONG_BOT" line a fight, then a table for each hand. --potions: healing potions, --poison: the herbalist's own; --react: how many
## ticks he takes to see what is coming, --stats: what the arena counted, a line a fight.

const PlayerBot = preload("res://tools/player_bot.gd")
const MAX_TICKS: int = 120 * Config.NET_TICK_RATE

var where: String = "dungeon2"
var hands: PackedStringArray = ["novice", "ordinary"]
var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = ["basic", "iron", "silver"]
var seeds: PackedStringArray = ["1", "2", "3", "4"]
var potions: int = 3
var poison: int = 0
var react: int = PlayerBot.REACT


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--where":
				where = value
			"--hands":
				hands = value.split(",", false)
			"--classes":
				classes = value.split(",", false)
			"--gears":
				gears = value.split(",", false)
			"--seeds":
				seeds = value.split(",", false)
			"--potions":
				potions = value.to_int()
			"--poison":
				poison = value.to_int()
			"--react":
				react = value.to_int()
			"--stats":
				pass
			_:
				_wrong("there is no %s" % arg)
				return
	var known: Dictionary[String, Array] = {"--where": ["dungeon2", "night"], "--hands": PlayerBot.HANDS.keys(), "--classes": Config.CLASSES, "--gears": ["basic"] + Config.READY_GEAR.keys()}
	var given: Dictionary[String, PackedStringArray] = {"--where": [where], "--hands": hands, "--classes": classes, "--gears": gears}
	for arg: String in given:
		for one: String in given[arg]:
			if not known[arg].has(one):
				_wrong("%s=%s is not one of %s" % [arg, one, ", ".join(known[arg])])
				return
	_go.call_deferred()


func _wrong(why: String) -> void:
	push_error("hound_bot: " + why)
	quit(2)


func _go() -> void:
	for hand: String in hands:
		var fights: Array[PlayerBot.Fight] = []
		for gear: String in gears:
			for c: String in classes:
				for s: String in seeds:
					var f: PlayerBot.Fight = await _fight(hand, c, gear, s.to_int())
					if f == null:
						quit(1)
						return
					print(f.line("hounds@%s hand=%s" % [where, hand]))
					fights.append(f)
		print("\nthree hounds, %s, %s (react %d), %d potions, %d poison, %d seeds\n%s\n" % [where, hand, react, potions, poison, seeds.size(), PlayerBot.table(fights)])
	quit(0)


func _fight(hand: String, c: String, gear: String, world_seed: int) -> PlayerBot.Fight:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=HoundBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % c, "--time=night", "--weather=clear",
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_hound_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	if where == "dungeon2":
		main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(main.current_map)
	var a: Arena = main.arenas[main.current_map]
	var p: Player = main.player
	a.spawning = false
	a.herd = null
	a.heretics.clear()
	var why: String = PlayerBot.dress(p, gear, {&"potion_healing": potions, &"potion_poison": poison if c == Potions.HERB_CLASS else 0})
	if why.is_empty() and not _place(a, p, world_seed):
		why = "no ground for them"
	if not why.is_empty():
		push_error("hound_bot: %s %s seed %d: %s" % [c, gear, world_seed, why])
		return null
	var bot: PlayerBot = PlayerBot.new(main, a, p, hand, gear, world_seed)
	bot.react = react
	for t: int in MAX_TICKS:
		bot.step()
		if bot.over(a.alive_heretics() == 0):
			break
	if OS.get_cmdline_user_args().has("--stats"):
		print("EVENSONG_BOT stats %s" % a.stats)
	root.remove_child(main)
	main.free()
	return bot.fight


## Him on some open ground and the pack in his sight, the same for every class, gear and hand of one seed.
func _place(a: Arena, p: Player, world_seed: int) -> bool:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([world_seed, where])
	for turn: int in 4000:
		var at: Vector2 = Arena.spawn_feet(Vector2i(rng.randi_range(6, a.data.size.x - 7), rng.randi_range(6, a.data.size.y - 7)))
		var first: Vector2 = at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(100.0, 130.0)
		if not _open(a, at, at) or not _open(a, first, at) or where == "night" and a.in_light(at.move_toward(a.safe.center, 160.0)):
			continue
		var pack: PackedVector2Array = [first]
		for i: int in 40:
			var to: Vector2 = first + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 48.0)
			if pack.size() < 3 and _open(a, to, at) and to.distance_to(at) >= 80.0 and Array(pack).all(func(o: Vector2) -> bool: return o.distance_to(to) >= 14.0):
				pack.append(to)
		if pack.size() < 3:
			continue
		p.teleport(at)
		for to: Vector2 in pack:
			var h: HereticSim = a.spawn_heretic(to, HereticSim.HOUND)
			h.alert_by = p.get_instance_id()
			h.alert_ticks = Config.HERETIC_ALERT_TICKS
		return true
	return false


static func _open(a: Arena, feet: Vector2, seen_from: Vector2) -> bool:
	return Movement.can_stand(a.data, feet) and not (a.boss != null and a.boss.room.holds(feet)) \
		and Combat.line_clear(a.data, Combat.body_point(seen_from), Combat.body_point(feet))
