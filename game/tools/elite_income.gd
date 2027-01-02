extends SceneTree
## The most money an hour the elites give (Config.HERETIC_ELITE_REST_TICKS): each foe falls the tick it comes, so this is a ceiling nobody reaches. The
## party stands where it arrives, above ground in the ash; the shrine of the first dungeon is whole; of the surface it is
## the night's share of an hour (by day no elite comes). The real game offline, nothing written.
##   godot --headless --path game --script res://tools/elite_income.gd -- [--places=surface,dungeon,dungeon2,dungeon3] [--players=1,2,3,4,5]
##         [--seeds=1,2,3,4,5,6,7,8] [--maps=old|new] [--rest=30] [--rest-pct=0] [--tier=0]
## --maps: without it the map a new world of this build gets: the old one where the pictures of the new village are missing. --rest: tries another rest (seconds), --rest-pct: one that is this many percent longer for each player after the first
## (up to HERETIC_PLAYERS_MAX, five: more are as five, like their foes). --tier: the altar's (from Config.ENTRANCE2_TIER on the night has
## its packs of hounds, none of them an elite). Prints the party's money an hour, the mean of the seeds
## with the lowest and the highest, and over that of the first number of players: what one has who takes it all.

const HOUR: int = 60 * 60 * 60
const PLACES: Dictionary[String, int] = {"surface": Config.MAP_SURFACE, "dungeon": Config.MAP_DUNGEON, "dungeon2": Config.MAP_DUNGEON2, "dungeon3": Config.MAP_DUNGEON3}

var places: PackedStringArray = PackedStringArray(PLACES.keys())
var players: PackedStringArray = ["1", "2", "3", "4", "5"]
var seeds: PackedStringArray = ["1", "2", "3", "4", "5", "6", "7", "8"]
var maps: String = "new" if Village.new_kind == Village.Kind.RIVER else "old"
var tier: int = 0
var rest_sec: int = Config.HERETIC_ELITE_REST_TICKS / 60
var rest_pct: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--places":
				places = value.split(",", false)
			"--players":
				players = value.split(",", false)
			"--seeds":
				seeds = value.split(",", false)
			"--maps":
				maps = value
			"--tier":
				if not value.is_valid_int() or value.to_int() < 0 or value.to_int() > Config.ALTAR_TIER_MAX:
					_wrong("%s: 0 to %d" % [arg, Config.ALTAR_TIER_MAX])
					return
				tier = value.to_int()
			"--rest", "--rest-pct":
				if not value.is_valid_int() or value.to_int() < 0:
					_wrong("%s: a whole number, 0 or more" % arg)
					return
				if arg.begins_with("--rest="):
					rest_sec = value.to_int()
				else:
					rest_pct = value.to_int()
			_:
				_wrong("there is no %s" % arg)
				return
	if not maps in ["old", "new"]:
		_wrong("--maps=%s: old or new" % maps)
		return
	if places.is_empty() or players.is_empty() or seeds.is_empty():
		_wrong("--places, --players and --seeds need one or more")
		return
	for place: String in places:
		if not PLACES.has(place):
			_wrong("--places=%s is not one of %s" % [place, ", ".join(PackedStringArray(PLACES.keys()))])
			return
	for n: String in players + seeds:
		if not n.is_valid_int() or n.to_int() < 1:
			_wrong("%s is no number of players, nor a seed" % n)
			return
	_go.call_deferred()


func _wrong(why: String) -> void:
	push_error("elite_income: " + why)
	quit(2)


func _go() -> void:
	for place: String in places:
		var alone: float = 0.0
		for n: String in players:
			var got: PackedInt32Array = []
			for s: String in seeds:
				got.append(await _hour(PLACES[place], n.to_int(), s.to_int()))
			var sum: int = 0
			for money: int in got:
				sum += money
			var mean: float = float(sum) / got.size()
			got.sort()
			if n == players[0]:
				alone = mean
			print("EVENSONG_INCOME %s %s players=%s rest=%d+%d%%: %d an hour (%d to %d), %+d%%" % [maps, place, n, rest_sec, rest_pct, roundi(mean), got[0], got[-1],
				roundi((mean / alone - 1.0) * 100.0) if alone > 0.0 else 0])
	quit(0)


func _hour(map: int, many: int, world_seed: int) -> int:
	Village.new_kind = Village.Kind.RIVER if maps == "new" else Village.Kind.OAK  # a new map brings the wide dungeons
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--world=Income", "--no-save", "--seed=%d" % world_seed,
		"--save-dir=" + OS.get_temp_dir().path_join("evensong_income_%d" % OS.get_process_id())] + (["--third-dungeon"] if map == Config.MAP_DUNGEON3 else [])))
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(main)
	await process_frame
	if map != Config.MAP_SURFACE:
		main.travel(map)
	var a: Arena = main.arenas[map]
	if tier > 0:
		main.world_progress().altar_tier = tier
	a.day.pin("night")
	if map == Config.MAP_SURFACE and a.spawns_now() and not a.spawn_cells.is_empty():  # out by the ash, away from the light
		main.player.teleport(Arena.spawn_feet(a.spawn_cells[a.spawn_cells.size() / 2]))
	var party: Array[Player] = [main.player]
	for i: int in many - 1:
		var p: Player = Player.new()
		p.setup(a.data, "paladin", main.player.sim_position)
		party.append(p)
	var rest: int = rest_sec * 60 * (100 + rest_pct * (mini(many, Config.HERETIC_PLAYERS_MAX) - 1)) / 100
	var money: int = 0
	a.elite_rest = 0
	for t: int in HOUR:
		a.heretics.clear()
		for p: Player in party:
			p.vitals.hp = Config.PLAYER_HP_MAX
		a.step(party)
		for h: HereticSim in a.heretics:
			if h.elite:
				a.elite_rest = rest
				for row: Array in Config.THIRD_ELITE_DROPS if h.deep() else Config.CORRUPTED_ELITE_DROPS if h.corrupted() else Config.HERETIC_ELITE_DROPS:
					if row[0] == ItemDB.MONEY:
						var count: int = row[1]
						money += count
	for i: int in many - 1:
		party[i + 1].free()
	root.remove_child(main)
	main.free()
	return money * Config.NIGHT_TICKS / (Config.DAY_TICKS + Config.NIGHT_TICKS) if map == Config.MAP_SURFACE else money
