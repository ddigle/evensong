extends SceneTree
## The first dungeon's chapel (Chapel, Config.CHAPEL_*), the real game offline, nothing written: one player alone, in sight of those at prayer,
## goes straight for the priest, then for the nearest, and swings; never dodges, drinks or uses a skill (a person does better).
##   godot --headless --path game --script res://tools/chapel_bot.gd -- [--classes=paladin,archer] [--gears=basic,iron] [--seeds=1,2,3,4,5,6,7,8]
## (Two seeds whose rooms are alike round where he starts give the same fight.) Lived or not, for how long, and when (seconds) the prayer was seen, broken off or done. "late": not over after 90 seconds.

const TICK: float = 1.0 / 60.0

var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = ["basic", "iron"]
var seeds: PackedStringArray = ["1", "2", "3", "4", "5", "6", "7", "8"]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: PackedStringArray = arg.get_slice("=", 1).split(",", false)
		match arg.get_slice("=", 0):
			"--classes":
				classes = value
			"--gears":
				gears = value
			"--seeds":
				seeds = value
			_:
				_wrong("there is no %s" % arg)
				return
	if classes.is_empty() or gears.is_empty() or seeds.is_empty():
		_wrong("--classes, --gears and --seeds need one or more")
		return
	for c: String in classes:
		if not c in Config.CLASSES:
			_wrong("--classes=%s is not one of %s" % [c, ", ".join(Config.CLASSES)])
			return
	for gear: String in gears:
		if gear != "basic" and not Config.READY_GEAR.has(gear):
			_wrong("--gears=%s is not one of basic, %s" % [gear, ", ".join(Config.READY_GEAR.keys())])
			return
	for text: String in seeds:
		if not text.is_valid_int():
			_wrong("--seeds=%s: whole numbers" % text)
			return
	_go.call_deferred()


func _wrong(why: String) -> void:
	push_error("chapel_bot: " + why)
	quit(2)


func _go() -> void:
	for gear: String in gears:
		for c: String in classes:
			var out: PackedStringArray = []
			for s: String in seeds:
				out.append(await _fight(c, gear, s.to_int()))
			print("EVENSONG_CHAPEL %s %s: %s" % [gear, c, " | ".join(out)])
	quit(0)


func _fight(c: String, gear: String, world_seed: int) -> String:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=ChapelBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % c,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_chapel_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	main.travel(Config.MAP_DUNGEON)
	var p: Player = main.player
	p.local_input = false
	if gear != "basic":
		Main.ready_kit(p, gear)
	else:
		for i: int in p.inventory.hotbar_size:
			if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == Combat.class_weapon(c):
				p.inventory.select(i)
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	var out: String = "no chapel"
	if a.chapel != null:
		a.heretics.clear()
		p.teleport(a.chapel.gather_for_test(a))
		out = _go_at(main, a, p, c)
	root.remove_child(main)
	main.free()
	return out


func _go_at(main: Main, a: Arena, p: Player, c: String) -> String:
	var priest: HereticSim = a.chapel.priest
	var t: int = 0
	var way: PackedVector2Array = []
	var said: PackedStringArray = []
	while p.vitals.alive() and t < 90 * 60 and a.chapel.gathered():
		a.spawn_timer = 1  # nobody but those of the chapel
		var near: HereticSim = null
		for h: HereticSim in a.heretics:
			if h.alive() and (near == null or h.pos.distance_to(p.sim_position) < near.pos.distance_to(p.sim_position)):
				near = h
		if priest.alive() and priest.pos.distance_to(p.sim_position) < 120.0:
			near = priest
		var go: Vector2i = Vector2i.ZERO
		var hit: bool = false
		var aim: Vector2 = p.sim_position
		if near != null:
			aim = Combat.body_point(near.pos)
			var v: Vector2 = near.pos - p.sim_position
			hit = v.length() <= (150.0 if c == "archer" else 18.0)
			if not Combat.line_clear(a.data, Combat.body_point(p.sim_position), aim):  # round the corner
				hit = false
				if t % 20 == 0 or way.is_empty():
					var to: Vector2i = Aim.feet_cell(near.pos)
					way = Movement.way_to(a.data, p.sim_position, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == to, 900)
				go = Movement.along(way, p.sim_position)
			elif not hit:
				go = Vector2i(int(signf(v.x)) if absf(v.x) > 4 else 0, int(signf(v.y)) if absf(v.y) > 4 else 0)
		p.tick_controls(go, aim, true, hit and t % 6 == 0, hit, TICK)
		main.step_combat(TICK)
		for e: StringName in a.chapel.take_events():
			said.append("%s@%d" % [e, t / 60])
		t += 1
	return "%s %ds hp=%d %s" % ["down" if not p.vitals.alive() else ("late" if a.chapel.gathered() else "lived"), t / 60, p.vitals.hp, ",".join(said)]
