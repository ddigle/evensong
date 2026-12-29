extends SceneTree
## The heretics' procession (Procession, Config.PROCESSION_*), the real game offline, nothing written: one player alone waits where the priest will
## pray, goes for him once he is near, else for the nearest, and swings; never dodges, drinks or uses a skill (a person does better).
##   godot --headless --path game --script res://tools/procession_bot.gd -- [--classes=paladin,archer] [--gears=basic,iron] [--seeds=1,2,3,4,5,6,7,8]
## Lived or not, for how long, and when (seconds) the priest prayed, was stopped or was done. "late": not over after two minutes.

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
	push_error("procession_bot: " + why)
	quit(2)


func _go() -> void:
	for gear: String in gears:
		for c: String in classes:
			var out: PackedStringArray = []
			for s: String in seeds:
				out.append(await _fight(c, gear, s.to_int()))
			print("EVENSONG_PROCESSION %s %s: %s" % [gear, c, " | ".join(out)])
	quit(0)


func _fight(c: String, gear: String, world_seed: int) -> String:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=ProcessionBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % c,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_procession_bot_%d" % OS.get_process_id())]))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	main.day_clock.pin("night")
	var p: Player = main.player
	p.local_input = false
	if gear != "basic":
		Main.ready_kit(p, gear)
	else:
		for i: int in p.inventory.hotbar_size:
			if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == Combat.class_weapon(c):
				p.inventory.select(i)
	for i: int in 5:
		main.step_combat(TICK)
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	a.heretics.clear()
	a.elite_rest = 0
	var day: int = Config.PROCESSION_FROM_DAY
	while not Procession.comes(main.world_seed(), day):
		day += 1
	a.procession.call_up(a.spread, main.world_seed(), day)
	var out: String = _meet(main, a, p, c)
	root.remove_child(main)
	main.free()
	return out


func _meet(main: Main, a: Arena, p: Player, c: String) -> String:
	var t: int = 0
	var stood: bool = false
	var said: PackedStringArray = []
	while p.vitals.alive() and t < 120 * 60 and a.procession.source >= 0:
		a.spawn_timer = 1  # nobody but the procession
		if a.procession.under_way() and not stood:
			stood = true
			p.teleport(a.procession.place)
		var priest: HereticSim = a.procession.priest
		var near: HereticSim = null
		for h: HereticSim in a.heretics:
			var far: float = h.pos.distance_to(p.sim_position)
			if h.alive() and far < 260.0 and (near == null or far < near.pos.distance_to(p.sim_position)):
				near = h
		if priest != null and priest.alive() and priest.pos.distance_to(p.sim_position) < 90.0:
			near = priest
		var go: Vector2i = Vector2i.ZERO
		var hit: bool = false
		var aim: Vector2 = p.sim_position
		if near != null:
			aim = Combat.body_point(near.pos)
			var v: Vector2 = near.pos - p.sim_position
			hit = v.length() <= (150.0 if c == "archer" else 18.0)
			if not hit:
				go = Vector2i(int(signf(v.x)) if absf(v.x) > 4 else 0, int(signf(v.y)) if absf(v.y) > 4 else 0)
		p.tick_controls(go, aim, true, hit and t % 6 == 0, hit, TICK)
		main.step_combat(TICK)
		for e: StringName in a.procession.take_events():
			said.append("%s@%d" % [e, t / 60])
		t += 1
	return "%s %ds hp=%d %s" % ["down" if not p.vitals.alive() else ("late" if a.procession.source >= 0 else "lived"), t / 60, p.vitals.hp, ",".join(said)]
