extends SceneTree
## The last one of a fight who runs for help in the first dungeon (Runner, Config.RUNNER_*), the real game offline, nothing written: one player alone
## goes from one heretic to the nearest next for so many minutes, straight at it and swinging; never dodges, drinks or uses a skill, and is well again
## the moment he falls; his gear never breaks and there is no boss. (A person digs, loots and rests between: fewer fights an hour.)
##   godot --headless --path game --script res://tools/runner_bot.gd -- [--classes=paladin,archer] [--gears=basic,iron] [--seeds=1,2] [--minutes=60] [--maps=old|new] [--ends=0]
## --ends=N: instead of the hours N ends of a fight in each world: a full dungeon, two fallen, the plain knife beside him the last one; for a minute.
## How often one ran, was caught, came to the other, turned round; how many he called; how often the player fell, and how often within a minute of a run.

const TICK: float = 1.0 / 60.0

var classes: PackedStringArray = Config.CLASSES.duplicate()
var gears: PackedStringArray = ["iron"]
var seeds: PackedStringArray = ["1", "2"]
var minutes: int = 60
var maps: String = "old"
var ends: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--classes":
				classes = value.split(",", false)
			"--gears":
				gears = value.split(",", false)
			"--seeds":
				seeds = value.split(",", false)
			"--minutes":
				minutes = value.to_int()
			"--maps":
				maps = value
			"--ends":
				ends = value.to_int()
			_:
				_wrong("there is no %s" % arg)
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
	if minutes < 1 or not maps in ["old", "new"] or classes.is_empty() or gears.is_empty() or seeds.is_empty():
		_wrong("--minutes: 1 or more; --maps: old or new; --classes, --gears and --seeds need one or more")
		return
	_go.call_deferred()


func _wrong(why: String) -> void:
	push_error("runner_bot: " + why)
	quit(2)


func _go() -> void:
	for gear: String in gears:
		for c: String in classes:
			for s: String in seeds:
				print("EVENSONG_RUNNER %s %s seed=%s: %s" % [gear, c, s, await _play(c, gear, s.to_int())])
	quit(0)


func _play(c: String, gear: String, world_seed: int) -> String:
	Village.new_kind = Village.Kind.RIVER if maps == "new" else Village.Kind.OAK  # a new map brings the wide dungeons
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=RunnerBot", "--no-save", "--seed=%d" % world_seed, "--class=%s" % c,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_runner_bot_%d" % OS.get_process_id())]))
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
	a.boss = null  # his room is on the way to some
	var way: PackedVector2Array = []
	var fell: int = 0
	var going: Vector2i = Vector2i(-1, -1)
	var again: int = 0
	var was: Vector2 = Vector2.ZERO
	var moved: int = 0
	var struck: int = 0  # when the one he goes for last lost HP
	var whom: int = 0
	var left: int = 0
	var fell_after: int = 0
	var ran_at: int = -100000
	var ran: int = 0
	var worst: int = 0
	for t: int in (ends if ends > 0 else minutes) * 60 * 60:
		if ends > 0 and t % 3600 == 0:
			_end_of_fight(a, p, world_seed * 1000 + t / 3600)
		if t % 3600 == 0:  # as if mended
			for st: ItemStack in [p.inventory.armor, p.inventory.selected_stack()]:
				if st != null:
					st.durability = st.max_durability()
		var near: HereticSim = null
		for h: HereticSim in a.heretics:
			if h.alive() and not h.praying and (near == null or (h.errand and not near.errand)
					or h.errand == near.errand and h.pos.distance_to(p.sim_position) < near.pos.distance_to(p.sim_position)):
				near = h
		var go: Vector2i = Vector2i.ZERO
		var hit: bool = false
		var aim: Vector2 = p.sim_position
		if near != null:
			aim = Combat.body_point(near.pos)
			hit = near.pos.distance_to(p.sim_position) <= (90.0 if c == "archer" and t - struck < 300 else 18.0) and Combat.line_clear(a.data, Combat.body_point(p.sim_position), aim)
			var to: Vector2i = Aim.feet_cell(near.pos)
			if not hit and (to != going or t >= again):  # by the middles of the tiles, its own first: nothing to hang on
				going = to
				again = t + 120
				way = Movement.way_to(a.data, p.sim_position, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == to, 8000)
				way.insert(0, WayMap.middle_of(Vector2i((p.sim_position / Config.TILE).floor())))
			if near.id != whom or near.hp != left:
				struck = t
			whom = near.id
			left = near.hp
			if not hit:
				go = Movement.along(way, p.sim_position)
				if p.sim_position.distance_to(was) > Config.TILE / 2.0:
					moved = t
					was = p.sim_position
				elif t - moved > 60:  # hung on a corner: put on its way's next tile
					var i: int = 0
					while i < way.size() - 1 and way[i].distance_to(p.sim_position) < Config.TILE / 2.0:
						i += 1
					if not way.is_empty():
						p.sim_position = way[i]
					again = 0
					moved = t
			else:
				moved = t
		p.tick_controls(go, aim, true, hit and t % 6 == 0, hit, TICK)
		main.step_combat(TICK)
		var from: int = Time.get_ticks_usec()
		if a.runner != null and a.runner._seeker != null:
			a.runner.step(a)
			worst = maxi(worst, Time.get_ticks_usec() - from)
		if _n(a, "runners") > ran:
			ran = _n(a, "runners")
			ran_at = t
		if not p.vitals.alive():
			fell += 1
			fell_after += int(t - ran_at < 60 * 60)
			p.vitals.life = Vitals.Life.ALIVE
			p.vitals.hp = Config.PLAYER_HP_MAX
	var out: String = "%d min: ran %d, caught %d, came %d (called %d), turned %d; fell %d, %d within a minute of a run; killed %d; worst look %d us" % [minutes, ran, _n(a, "runners_caught"),
		_n(a, "runners_came"), _n(a, "runners_called"), _n(a, "runners_turned"), fell, fell_after, _n(a, "killed"), worst]
	root.remove_child(main)
	main.free()
	return out


## The dungeon filled as it fills by itself, one of them a plain knife with the player two tiles off, two dead beside them.
func _end_of_fight(a: Arena, p: Player, turn: int) -> void:
	a.heretics.clear()
	a.runner = Runner.new()
	a.elite_rest = 0
	a.next_id = turn * 20 + 1
	a.rng.seed = turn
	var nobody: Array[Player] = []
	for i: int in 40:
		if a.alive_heretics() < a.cap() - 2:
			a.try_spawn(nobody)
	var h: HereticSim = null
	for o: HereticSim in a.heretics:
		if o.kind == HereticSim.KNIFE and not o.elite and h == null:
			h = o
	if h == null:
		h = a.heretics[0]
		h.kind = HereticSim.KNIFE
		h.elite = false
		h.hp = h.max_hp()
	p.revive_now()
	p.vitals.hp = Config.PLAYER_HP_MAX * 6 / 10
	for i: int in 16:
		var at: Vector2 = h.pos + Vector2(2.0 * Config.TILE, 0.0).rotated(TAU * i / 16.0)
		if Movement.can_stand(a.data, at) and Combat.line_clear(a.data, Combat.body_point(at), Combat.body_point(h.pos)):
			p.sim_position = at
			break
	a.runner._fallen = {-1: [0, h.pos], -2: [0, h.pos]}


static func _n(a: Arena, key: String) -> int:
	var v: int = a.stats.get(key, 0)
	return v
