extends SceneTree
## 2-3: one player alone against one pack of three hounds in the second dungeon (Config.HERETIC_KINDS hound), to tune their bite. The real game offline,
## nothing written. The bot goes at the nearest and swings: it never dodges, drinks or uses a skill, so a person does better.
##   godot --headless --path game --script res://tools/hound_bot.gd -- [--classes=paladin,archer] [--gears=basic,iron,silver] [--seeds=1,2,3,4]

var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = ["basic", "iron", "silver"]
var seeds: PackedStringArray = ["1", "2", "3", "4"]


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
	push_error("hound_bot: " + why)
	quit(2)


func _go() -> void:
	for gear: String in gears:
		for c: String in classes:
			var out: PackedStringArray = []
			for text: String in seeds:
				var s: int = text.to_int()
				var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
				main.save_flags = CliOptions.parse(PackedStringArray(["--world=HoundBot", "--no-save", "--seed=%d" % s, "--class=%s" % c, "--save-dir=" + OS.get_temp_dir().path_join("evensong_hound_bot_%d" % OS.get_process_id())]))
				main.process_mode = Node.PROCESS_MODE_DISABLED
				root.add_child(main)
				await process_frame
				main.travel(Config.MAP_DUNGEON2)
				var p: Player = main.player
				p.local_input = false
				if gear != "basic":
					Main.ready_kit(p, gear)
				var a: Arena = main.arenas[Config.MAP_DUNGEON2]
				a.heretics.clear()
				a.next_id = s * 3
				var n: int = 0
				for far: float in [100.0, 90.0, 80.0, 70.0, 60.0]:
					for i: int in 16:
						var at: Vector2 = p.sim_position + Vector2(far, 0).rotated(TAU * (i + s * 4) / 16.0)
						if n < 3 and Movement.can_stand(a.data, at) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(p.sim_position)):
							a.spawn_heretic(at, HereticSim.HOUND)
							n += 1
				var t: int = 0
				while p.vitals.alive() and t < 60 * 60 and a.alive_heretics() > 0:
					a.spawn_timer = 1
					var near: HereticSim = null
					for h: HereticSim in a.heretics:
						if h.alive() and (near == null or h.pos.distance_to(p.sim_position) < near.pos.distance_to(p.sim_position)):
							near = h
					var v: Vector2 = near.pos - p.sim_position
					var hit: bool = v.length() <= (150.0 if c == "archer" else 18.0)
					var go: Vector2i = Vector2i.ZERO if hit else Vector2i(int(signf(v.x)) if absf(v.x) > 4 else 0, int(signf(v.y)) if absf(v.y) > 4 else 0)
					p.tick_controls(go, Combat.body_point(near.pos), true, hit and t % 6 == 0, hit, 1.0 / 60.0)
					main.step_combat(1.0 / 60.0)
					t += 1
				out.append("%s %ds hp=%d left=%d of %d" % ["won" if a.alive_heretics() == 0 else "down", t / 60, p.vitals.hp, a.alive_heretics(), n])
				root.remove_child(main)
				main.free()
			print("EVENSONG_HOUNDS %s %s: %s" % [gear, c, " | ".join(out)])
	quit(0)
