extends "res://tests/base_test.gd"
## NewMap: the one word that says what a game gets where nobody says, on both its sides whichever of them is the usual one (tests/run_all.gd --usual=<old|new>
## runs everything on one). What the flags name; the seed of a start without one; the figure in the character maker; and that a world saved before keeps
## its map and what goes with it: the oak village its look, a river village the usual look of a new map. The tomb's vow goes by the dungeons alone.

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const TallTest := preload("res://tests/test_tall.gd")
const WORLD_SEED: int = 3
const TOMB: StringName = &"unburied"


func run() -> Array[String]:
	var was: bool = NewMap.usual
	var kind: int = Village.new_kind
	_check_said()
	_check_seed()
	_check_tomb()
	_check_aside()
	_check_saint()
	await _check_maker()
	await _check_saved()
	NewMap.usual = was
	Village.new_kind = kind
	return failures


static func _flags(said: Array) -> CliOptions:
	return CliOptions.parse(PackedStringArray(said))


func _check_said() -> void:
	var named: Array[int] = []
	for said: Array in [[], ["--seed=3"], ["--map=old"], ["--map=new"], ["--no-village"], ["--village=near"], ["--map=old", "--look=old"]] as Array[Array]:
		var o: CliOptions = _flags(said)
		check(o.errors.is_empty(), "%s: %s" % [said, o.errors])
		named.append(NewMap.named(o))
	check_eq(named, [-1, -1, Village.Kind.OAK, Village.Kind.RIVER, Village.Kind.NONE, Village.Kind.NEAR, Village.Kind.OAK], "the village the flags name; none where they name none")
	for usual: bool in [false, true] as Array[bool]:
		NewMap.usual = usual
		var turned: Array[bool] = []
		for said: Array in [[[], []], [["--look=ma"], []], [["--look=old"], []], [[], ["--look=ma"]], [[], ["--look=old"]], [["--look=old"], ["--look=ma"]]] as Array[Array]:
			var first: Array = said[0]
			var then: Array = said[1]
			turned.append(NewMap.turned([_flags(first), _flags(then)] as Array[CliOptions]))
		check_eq(turned, [usual, true, false, true, false, false], "the usual look is %s; the first that says something counts" % ["the turned one" if usual else "the old one"])


func _check_seed() -> void:
	var picks: QuietRooms.Picks = QuietRooms.of(Config.DEFAULT_SEED, DungeonSet.WIDE.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)
	check(picks.chapel.has_area() and picks.altar.has_area() and picks.buried.has_area() and not picks.ambushes.is_empty(), "a game started without a seed has all the rooms there are in its wide dungeon")


func _check_tomb() -> void:
	var old: Dictionary[Vector2i, int] = {}
	var classes: PackedStringArray = Config.CLASSES + PackedStringArray([Thief.ID])
	for wide: bool in [false, true] as Array[bool]:
		Vow.wide = wide
		for i: int in classes.size():
			var id: String = classes[i]
			for pack: int in Config.TOMB_TURNS.size():
				var r: FightRecord = FightRecord.new()
				r.pack = pack
				var most: int = Vow.blows(TOMB, id, r)
				if not wide:
					var mine: Dictionary = Config.VOW_CLASS[TOMB].get(id, {})
					var its: Dictionary = Config.TOMB_VOW_BLOWS.get(pack, {})
					check_eq(most, its.get(id, its.get("", mine.get("blows", Config.VOWS[TOMB]["blows"]))), "%s, pack %d: a narrow dungeon's number" % [id, pack])
					old[Vector2i(i, pack)] = most
					continue
				var own: Dictionary = Config.WIDE_TOMB_VOW_BLOWS.get(pack, {})
				var first: Dictionary = Config.WIDE_TOMB_VOW_BLOWS.get(0, {}) if not Config.TOMB_VOW_BLOWS.has(pack) else {}  # who has no number of his own with it has the first's
				check_eq(most, own.get(id, own.get("", first.get(id, old[Vector2i(i, pack)]))), "%s, pack %d: a wide dungeon's number, or the other's where none was measured" % [id, pack])
	Vow.wide = false


## In wide dungeons a class's own numbers (Config.WIDE_VOW_CLASS) go before those it has everywhere, and nobody else's change; what is asked of him says so.
func _check_aside() -> void:
	const ASIDE: StringName = &"stepped_aside"
	var want: Dictionary[String, Vector2i] = {"paladin": Vector2i(5, 4), "miner": Vector2i(4, 3), "herbalist": Vector2i(4, 3), "archer": Vector2i(4, 4), "cleric": Vector2i(5, 5), Thief.ID: Vector2i(5, 4)}
	var ticks: int = Config.VOWS[ASIDE]["ticks"]
	for id: String in want:
		for wide: bool in [false, true] as Array[bool]:
			Vow.wide = wide
			var near: int = want[id].y if wide else want[id].x
			check_eq([Vow.number(ASIDE, "near", id), Vow.number(ASIDE, "ticks", id), Vow.number(&"few_wounds", "blows", id)], [near, ticks, 1], "%s, wide %s: slipped past, the time, and the other vow" % [id, wide])
			var r: FightRecord = FightRecord.new()
			r.ticks = 60
			r.add(7, FightRecord.Did.NEAR, near - 1)
			var short: String = Vow.missed(ASIDE, r, 7, id)
			r.add(7, FightRecord.Did.NEAR, 1)
			check_eq([short, Vow.missed(ASIDE, r, 7, id)], ["near", ""], "%s, wide %s: one fewer is not enough, and so many are" % [id, wide])
			check(NamesKo.vow_now(ASIDE, r, 7, id).contains("%d/%d" % [near, near]), "%s, wide %s: his line: %s" % [id, wide, NamesKo.vow_now(ASIDE, r, 7, id)])
	Vow.wide = false


## The saint's three: each class's number in narrow dungeons and in wide ones, what breaks it at each, and what he is told. None of a wide dungeon's is 0, which would
## ask nothing; the vows of the day have no numbers of a dungeon's.
func _check_saint() -> void:
	const WANT: Dictionary[StringName, Dictionary] = {
		&"short_night": {"paladin": [100, 95], "archer": [100, 81], "cleric": [88, 84], "miner": [98, 98], "herbalist": [117, 110], "thief": [98, 98]},
		&"dry_flask": {"paladin": [2, 2], "archer": [2, 1], "cleric": [2, 1], "miner": [3, 2], "herbalist": [4, 3], "thief": [2, 2]},
		&"remembers_iron": {"paladin": [3, 3], "archer": [4, 1], "cleric": [3, 1], "miner": [4, 4], "herbalist": [6, 5], "thief": [3, 3]}}
	for vow: StringName in WANT:
		var what: String = "ticks" if vow == &"short_night" else "blows"
		for id: String in WANT[vow]:
			for wide: bool in [false, true] as Array[bool]:
				Vow.wide = wide
				var row: Array = WANT[vow][id]
				var most: int = row[int(wide)]
				check_eq(Vow.number(vow, what, id), most * (60 if what == "ticks" else 1), "%s, %s, wide %s" % [vow, id, wide])
				var r: FightRecord = FightRecord.new()
				if what == "ticks":
					r.ticks = most * 60
				else:
					r.add(7, FightRecord.Did.BLOWS, most)
				var held: String = Vow.broken(vow, r, 7, id)
				if what == "ticks":
					r.ticks += 1
				else:
					r.add(7, FightRecord.Did.BLOWS, 1)
				check_eq([held, Vow.broken(vow, r, 7, id)], ["", what], "%s, %s, wide %s: so much is kept, one more breaks it" % [vow, id, wide])
				check(NamesKo.vow_asks(vow, id).contains("%d%s" % [most, "초" if what == "ticks" else "번"]), "%s, %s, wide %s: the card: %s" % [vow, id, wide, NamesKo.vow_asks(vow, id)])
	for vow: StringName in Config.WIDE_VOW_CLASS:
		for id: String in Config.WIDE_VOW_CLASS[vow]:
			var own: Dictionary = Config.WIDE_VOW_CLASS[vow][id]
			check(own.values().all(func(n: int) -> bool: return n > 0), "%s, %s: a 0 would ask nothing" % [vow, id])
	for vow: StringName in Config.DAY_VOWS:
		var both: Array = []
		for wide: bool in [false, true] as Array[bool]:
			Vow.wide = wide
			both.append(["blows", "near", "ticks", "dry", "iron", "bare"].map(func(k: String) -> int: return Vow.number(vow, k, "archer")))
		check_eq(both[0], both[1], "%s: the day's asks the same in any dungeon" % vow)
	Vow.wide = false


## The figure he will be in the world he would begin: his tall one only on a new map in the turned look, and only if his class has one.
func _check_maker() -> void:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = {"paladin": TallTest.whole(), "archer": null}
	for row: Array in [[Village.Kind.RIVER, true, true], [Village.Kind.OAK, true, false], [Village.Kind.RIVER, false, false]] as Array[Array]:
		Village.new_kind = row[0]
		NewMap.usual = row[1]
		var t: TitleMenu = TitleMenu.new()
		t.options_override = _flags(["--title", "--no-save"])
		add_node(t)
		await await_frames(1)
		var seen: Array[bool] = []
		for id: String in ["paladin", "archer", "paladin"] as Array[String]:
			t.set_new_class(id)
			seen.append(t._preview.tall != null)
			for shown: Label in [t._hair_label, t._outfit_label] as Array[Label]:
				check((shown.get_parent() as Control).visible != seen[-1], "%s: colours to pick for the small body alone (● R128)" % id)
			check(is_equal_approx(t._preview.scale.x * (TallSheet.DOT if seen[-1] else 0.5), 1.0), "%s: a px of the menu's for each dot of it" % id)
		if row[2]:
			t.show_screen(TitleMenu.Screen.NEW_CHARACTER)
			var steps: Dictionary[int, bool] = {}
			for i: int in 90:
				t._process(1.0 / 30.0)
				t._preview.tall.show_now()
				steps[t._preview.tall._shown] = true
			check(t._preview.tall.seen_move() == TallSheet.WALK and steps.size() == 4, "it walks on its spot (%s, %s)" % [t._preview.tall.seen_move(), steps.keys()])
			t._preview.tall.take(TallTest.doing())
			t._peek.play(&"sword")
			t._preview.tall.show_now()
			check(t._preview.tall.seen_move() == &"sword" and t._stage.custom_minimum_size == TitleMenu.STAGE_TALL, "and strikes a blow, with room for its blade (%s)" % t._preview.tall.seen_move())
			t._peek.hush()
		t.new_hair = 2
		check(t.start_flags("w", 5).hair == 2, "%s: what was picked is written all the same" % [row])
		check_eq(seen, [row[2], false, row[2]], "%s: his tall figure, and the small body of a class that has none" % [row])
		t.get_parent().remove_child(t)
		t.free()
	# The window stands in the middle of the screen: as wide for every class, or their buttons go from under the mouse.
	TallSheet._known = {}
	for id: String in Config.CLASSES:
		TallSheet._known[id] = TallTest.whole()
	Village.new_kind = Village.Kind.RIVER
	NewMap.usual = true
	var wide: TitleMenu = TitleMenu.new()
	wide.options_override = _flags(["--title", "--no-save"])
	add_node(wide)
	wide.set_anchors_preset(Control.PRESET_TOP_LEFT)
	wide.size = Vector2(Config.VIEW_SIZE)
	wide.show_screen(TitleMenu.Screen.NEW_CHARACTER)
	var first: Rect2 = Rect2()
	for id: String in Config.CLASSES:
		wide.pick_class(id)
		await await_frames(2)
		var at: Rect2 = (wide._screens[TitleMenu.Screen.NEW_CHARACTER].get_child(0) as Control).get_global_rect()
		first = at if not first.has_area() else first
		check(at == first and at.size.x <= Config.VIEW_SIZE.x, "%s: the window stays where it was (%s, %s)" % [id, at, first])
		_check_left(wide._peek, id, at)
	wide.get_parent().remove_child(wide)
	wide.free()
	TallSheet._known = kept


## What the weapon leaves in the air is a fight's (SwingArc): from the tick it lands, of the blows and the skills that leave it there, and gone when he walks again. All of it is inside the window,
## each of the weapon's blows.
func _check_left(peek: ClassPeek, id: String, window: Rect2) -> void:
	const LEAVES: Dictionary[String, Array] = {"paladin": [&"sword", &"", &"crushing_blow", &""], "miner": [&"pickaxe", &"heavy_strike", &"heavy_strike", &"heavy_strike"],
		"herbalist": [&"sickle", &"", &"", &""]}
	peek.set_process(false)
	for i: int in 4:
		peek.play(peek._what(i))
		var seen: Array[StringName] = []
		for tick: float in [peek._land - 1.0, peek._land] as Array[float]:
			peek._tick = tick
			peek._show()
			seen.append(peek.arc.weapon if peek.arc.visible else &"")
		check_eq(seen, [&"", LEAVES.get(id, [&"", &"", &"", &""])[i]], "%s's %s: what it leaves before it lands, and then" % [id, peek._what(i)])
		for blow: StringName in (SwingArc.TIPS[seen[1]].keys() if SwingArc.TIPS.has(seen[1]) else [peek.arc.blow] if not seen[1].is_empty() else []):
			var at: Rect2 = Rect2(peek.figure.global_position, Vector2.ZERO)
			for n: int in SwingArc.STEPS.size() * 2:
				for v: Vector2 in SwingArc.band(seen[1], blow, peek.arc.side, n / 2, n % 2):
					at = at.expand(peek.figure.global_position + v * TallSheet.DOT * peek.figure.scale)
			check(window.encloses(at), "%s's %s, %s: inside the window (%s, %s)" % [id, seen[1], blow, at, window])
		peek.hush()
		check(not peek.arc.visible, "%s's %s: nothing of it is left" % [id, peek._what(i)])
	peek.set_process(true)


func _check_saved() -> void:
	var dir: String = OS.get_temp_dir().path_join("evensong_test_new_map_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var store: SaveStore = SaveStore.new(dir)
	for name: String in ["Oak", "River"] as Array[String]:
		var by: DungeonSet = DungeonSet.WIDE if name == "River" else DungeonSet.OLD
		var maps: Dictionary[int, WorldData] = {
			Config.MAP_SURFACE: NewWorldsTest.new_world(WORLD_SEED, Village.Kind.RIVER if name == "River" else Village.Kind.OAK),
			Config.MAP_DUNGEON: DungeonGen.generate(WORLD_SEED, by.sizes[Config.MAP_DUNGEON])}
		SaveWorldTest._write(store.world_path(name), WorldSave.capture(SaveWorldTest.Rig.on_maps(maps, WORLD_SEED).live()))
	for row: Array in [
			["Oak", true, [], MapCam.OLD, MapCam.OLD], ["River", true, [], MapCam.MA, MapCam.MA], ["River", true, ["--look=old"], MapCam.LAND, MapCam.CAVE],
			["River", false, [], MapCam.LAND, MapCam.CAVE], ["Oak", false, ["--look=ma"], MapCam.OLD, MapCam.OLD]] as Array[Array]:
		var name: String = row[0]
		NewMap.usual = row[1]
		Village.new_kind = Village.Kind.RIVER if NewMap.usual else Village.Kind.OAK
		var said: Array = row[2]
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = _flags(["--save-dir=" + dir, "--world=" + name, "--test-no-spawns", "--no-save"] + said)
		add_node(main)
		main.set_physics_process(false)
		await await_frames(1)
		var what: String = "%s, new maps %s, %s" % [name, "usual" if NewMap.usual else "not usual", said]
		check_eq(Vow.wide, name == "River", "%s: the tomb's vow goes by its own dungeons" % what)
		Vow.wide = not Vow.wide
		main._on_local_player_ready(main.player)
		check_eq(Vow.wide, name == "River", "%s: and a guest's by those of the world he came into" % what)
		check(main.loaded != null and Village.kind_of(main.world.data) == (Village.Kind.RIVER if name == "River" else Village.Kind.OAK), "%s: opened with its own village" % what)
		check_eq(main.hud._note_texts.has(NamesKo.VILLAGE_UNDRAWN), name == "River" and not Town3D.is_drawn(Village.Kind.RIVER), "%s: told that its village has no picture here" % name)
		check_eq(main.worlds[Config.MAP_DUNGEON].data.size, (DungeonSet.WIDE if name == "River" else DungeonSet.OLD).sizes[Config.MAP_DUNGEON], "%s: and its own dungeon" % what)
		var above: MapCam = row[3]
		var below: MapCam = row[4]
		check(MapCam.of(main.world.data) == above and MapCam.of(main.worlds[Config.MAP_DUNGEON].data) == below, "%s: seen as it should be" % what)
		main.get_parent().remove_child(main)
		main.free()
		check(not Vow.wide, "and not after it")
	MapCam.asked = false
	SaveWorldTest._remove_dir(dir)
