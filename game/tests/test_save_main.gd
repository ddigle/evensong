extends "res://tests/base_test.gd"
## M13a through main.tscn offline and real processes: the new flags' parsing (and their refusal in a session), a world and a character made,
## quit (written on _exit_tree) and opened again (the content hash saved = loaded; the altar's tier and its light, the boss defeated with its
## pillars as rubble, the collection, a chest, a built piece, the character's class, items, money, worn armour's durability and the relic it
## carries), a character carried from world A into world B (its inventory comes, A's chest does not), several characters (each its class;
## a conflicting --class and a character made without one refused), --no-save, the autosave and F9, the list flags, the play-on claim through
## two Mains (a loaded world == the world that never stopped, after the same "everyone left"), and the real game: made, quit by
## --quit-after, opened again, a broken file refused with code 3 (its backup loads), the class conflict code 2, the lists.

const TICK: float = 1.0 / 60.0
const Runner := preload("res://tests/run_all.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
## Real processes: each one's deadline (s) and the frames it runs.
const PROCESS_DEADLINE_SEC: float = 60.0
const PROCESS_FRAMES: int = 90

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_save_main_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_cli()
	await _check_restart()
	await _check_resume_place()
	await _check_carry()
	await _check_old_arrows()
	await _check_several()
	await _check_no_save()
	await _check_autosave_and_key()
	await _check_play_on()
	await _check_two_windows()
	await _check_altar_restore()
	await _check_guard()
	await _check_pair()
	await _check_collection_carry()
	await _check_choice_kept()
	await _check_choice_door()
	await _check_foes_carried()
	await _check_character_kept()
	await _check_hat_given()
	await _check_cut_write()
	await _check_down_quit()
	await _check_processes()
	SaveWorldTest._remove_dir(_dir)
	return failures


# --- helpers -------------------------------------------------------------------------------------------------------

func _flags(args: Array) -> CliOptions:
	var all: PackedStringArray = ["--save-dir=" + _dir]
	for a: Variant in args:
		all.append(str(a))
	var o: CliOptions = CliOptions.parse(all)
	check(o.errors.is_empty(), "flags %s parse: %s" % [str(args), ", ".join(o.errors)])
	return o


## A Main (main.tscn) opened with `args` (save flags in this test's folder), in the tree, ready.
func _open(args: Array) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = _flags(args)
	add_node(main)
	main.set_physics_process(false)  # stepped here only (deterministic: no real-time frame steps it, from its first frame on)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
	return main


## Quits `main` the way the game does (it leaves the tree: _exit_tree writes) and frees it.
func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


static func _step(main: Main, n: int) -> void:
	for i: int in n:
		main._physics_process(TICK)


## Whether `text` is said, or waits to be (Hud.note_later).
static func _told(main: Main, text: String) -> bool:
	return main.hud.noting(text) or main.hud._kept_back.map(main.hud._words_of).has(text)


func _world_file(name: String) -> String:
	return SaveStore.new(_dir).world_path(name)


func _character_file(name: String) -> String:
	return SaveStore.new(_dir).character_path(name)


## How many of `id` the character file `path` holds (-1: it does not load).
static func _held(path: String, id: StringName) -> int:
	var r: CharacterSave.Result = CharacterSave.load_from(path)
	if not r.ok():
		return -1
	var n: int = 0
	for st: ItemStack in r.character.stacks:
		n += st.count if st != null and st.id == id else 0
	return n


# --- flags ---------------------------------------------------------------------------------------------------------

func _check_cli() -> void:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--world=Home", "--character=Bob_2", "--save-dir=/tmp/x", "--no-save",
		"--list-worlds", "--list-characters", "--test-autosave-ticks=30", "--seed=4"]))
	check(o.errors.is_empty(), "the M13a flags parse: %s" % ", ".join(o.errors))
	check_eq(o.world_name, "home", "--world (lowercased)")
	check_eq(o.character_name, "bob_2", "--character")
	check_eq(o.save_root(), "/tmp/x", "--save-dir")
	check(o.no_save and o.list_worlds and o.list_characters, "--no-save, --list-worlds, --list-characters")
	check_eq(o.test_autosave_ticks, 30, "--test-autosave-ticks")
	check(o.seed_given, "--seed given")
	var plain: CliOptions = CliOptions.parse(PackedStringArray([]))
	check(plain.world_name.is_empty() and plain.character_name.is_empty() and not plain.seed_given and not plain.no_save,
		"no flags: nothing open (today's unsaved start)")
	check_eq(plain.save_root(), Config.SAVE_DIR_DEFAULT, "the default folder")
	check(not plain.quiet_lines and CliOptions.parse(PackedStringArray(["--quiet-lines"])).quiet_lines,
		"perf [17]: the play lines print unless --quiet-lines")
	for bad: String in ["--world=", "--world=con", "--world=a/b", "--world=a.b", "--character=..", "--character=_x", "--save-dir=",
			"--test-autosave-ticks=0", "--world=" + "w".repeat(Config.SAVE_NAME_MAX + 1)]:
		check(not CliOptions.parse(PackedStringArray([bad])).errors.is_empty(), "%s is refused" % bad)
	# M13b: a host saves its world and its character, a client its character; the world is the host's (a client's --world is an error).
	for session: Array in [["--host", "--world=a"], ["--host", "--world=a", "--character=h"], ["--join=127.0.0.1", "--character=b"],
			["--join=127.0.0.1", "--character=b", "--class=archer"]]:
		check(CliOptions.parse(PackedStringArray(session)).errors.is_empty(), "M13b: %s parses (saving in sessions)" % str(session))
	var client_world: CliOptions = CliOptions.parse(PackedStringArray(["--join=127.0.0.1", "--world=a"]))
	check(client_world.errors.size() == 1 and client_world.errors[0].contains("the world is the host's"),
		"M13b: a client's --world is refused (%s)" % ", ".join(client_world.errors))
	check(CliOptions.parse(PackedStringArray(["--host", "--test-duplicate-classes"])).test_duplicate_classes,
		"M13b: --test-duplicate-classes (test only, the host)")
	# M13 review: the list flags only list (a host used to open its port and make the names it was given first).
	for listing: Array in [["--host", "--world=a", "--list-worlds"], ["--join=127.0.0.1", "--list-characters"]]:
		var lo: CliOptions = CliOptions.parse(PackedStringArray(listing))
		check(lo.errors.size() == 1 and lo.errors[0].contains("only list"), "M13 review: %s is refused (%s)" % [str(listing),
			", ".join(lo.errors)])
	var tests: CliOptions = CliOptions.parse(PackedStringArray(["--join=127.0.0.1", "--test-close-after=40", "--test-lag-inventory"]))
	check(tests.errors.is_empty() and tests.test_close_after == 40 and tests.test_lag_inventory,
		"M13 review: --test-close-after and --test-lag-inventory (test only)")
	check(not CliOptions.parse(PackedStringArray(["--test-close-after=0"])).errors.is_empty(), "--test-close-after=0 is refused")


# --- a world and a character over a restart ------------------------------------------------------------------------

func _check_restart() -> void:
	var args: Array = ["--world=keep", "--character=hero", "--class=paladin"]
	var a: Main = await _open(args)
	check(a.loaded == null and FileAccess.file_exists(_world_file("keep")) and FileAccess.file_exists(_character_file("hero")),
		"a new world and character are written at once")
	var p: Player = a.player
	_step(a, 1)  # M13 review: the first tick takes the world's progress as it is (a change after it writes the world)
	# The world: tier 1, the boss killed (its relic carried), the collection, a chest's contents, a built wall.
	var f: BossFight = a.boss_fight()
	var broken: int = BossFight.Pillar.hits_per_state() * 3
	f.set_pillar_hits(1, broken)  # M13 review: the fight broke one pillar (rubble) and cracked another; two stand whole
	f.set_pillar_hits(2, BossFight.Pillar.hits_per_state())
	f.wake([] as Array[Player])
	f.hit(f.sim.hp, p.get_instance_id())
	check(a.world_progress().boss_defeated, "the boss is dead (the world's flag)")
	check(a.world_progress().raise_altar(), "the altar goes up a tier")
	a.world.altar_tier_changed()
	var pillars_before: Array = []
	for q0: BossFight.Pillar in f.pillars:
		pillars_before.append([q0.hits, q0.fallen, a.worlds[Config.MAP_DUNGEON].data.blockers.has(q0.tile)])
	var shape: String = str(pillars_before.slice(0, 3))
	check_eq(shape, str([[0, false, true], [broken, true, false], [BossFight.Pillar.hits_per_state(), false, true]]),
		"after the kill: whole, rubble, cracked")
	_step(a, 1)
	var progressed: WorldSave.Saved = WorldSave.load_from(_world_file("keep"))
	check(progressed.ok() and progressed.maps[Config.MAP_SURFACE].progress.boss_defeated
		and progressed.maps[Config.MAP_SURFACE].progress.altar_tier == 1, "M13 review: the kill and the raise wrote the world at once (progress)")
	a.world_collection().put_test(4, 3)
	a.prayer.prayers = 3  # prayers made (the next one's directions)
	a.world_progress().pass_time(1, 0)  # R92: the second morning, the farmer served on it
	a.world_progress().serve(&"farmer")
	a.world_progress().bought[&"stone"] = 60  # format-29: the day's cells (the merchant's by sales; the favour's count is the farmer's, above)
	a.world_progress().mark(WorldProgress.MARK_LAMPS | 0x80)
	a.world_progress().set_road_place(1, 3)
	a.world_progress().set_road_place(3, 5)  # the fourth road: the cell's high byte
	a.note_collection()
	var spot: Vector2i = a.world.data.altar_rect.position + Vector2i(-6, 6)
	a.world.apply_edit(Building.edit_for(&"stone_wall", spot))
	var chest_at: Vector2i = a.world.data.altar_rect.position + Vector2i(-6, 8)
	for x: int in Config.CHEST_FOOTPRINT.x:
		a.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, chest_at + Vector2i(x, 0), WorldData.PLACEABLE_CHEST))
	a.world.data.chest_at(chest_at).slots[2] = ItemStack.new(&"planks", 9, ItemDB.Grade.NONE)
	# A death: its bag lies in the world (half the stones), the death counter (the next bag's draw) goes up.
	p.inventory.add(&"stone_a", 6)
	p.sim_position = a.world.spawn_point(0) + Vector2(0, 90)
	a._on_died(p)
	p.sim_position = a.world.spawn_point(0)
	var bags: int = a.world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG)
	check(bags == 1 and a.deaths == 1 and p.inventory.count_of(&"stone_a") == 3, "a death bag lies in the world")
	# The character: money, a worn armour, the relic.
	p.inventory.add(ItemDB.MONEY, 37)
	p.inventory.add(Config.BOSS_RELIC, 1)
	p.inventory.wear(ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE, 55))
	_step(a, 30)
	var merchant: Vector2i = Merchant.tile_of(a.world.data)
	var shop_clock: int = a.world_shop().clock
	var drops: int = a.world.data.drops.size()
	var saved_hash: String = a.world.data.content_hash()
	var dungeon_hash: String = a.worlds[Config.MAP_DUNGEON].data.content_hash()
	var inv_before: String = p.inventory.describe()
	_quit(a)
	var on_disk: WorldSave.Saved = WorldSave.load_from(_world_file("keep"))
	check(on_disk.ok() and on_disk.hashes[Config.MAP_SURFACE] == saved_hash, "quitting wrote the world as it was")
	check_eq(on_disk.ticks, 32, "with its 32 ticks of play")
	var first_file: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("keep")))
	check_eq(first_file.get("TALE"), PackedByteArray([1, 1, 6, 0x66, 0x61, 0x72, 0x6D, 0x65, 0x72, 1]), "format-29: the favour done is in the file: TALE, 'farmer' 1")
	check_eq([first_file.get("SOLD"), first_file.get("LIFE")], [PackedByteArray([1, 1, 5, 0x73, 0x74, 0x6F, 0x6E, 0x65, 60, 0]), PackedByteArray([1, 0x82, 0xC0, 0xA0])],
		"format-29: with the money bought today (SOLD) and the day's marks and the pilgrim roads (LIFE: the second's place 3, the fourth's 5)")
	var b: Main = await _open(["--world=keep", "--character=hero"])
	if not check(b.loaded != null and b.player != null, "the world and the character open again"):
		_quit(b)
		return
	check_eq(b.loaded.hashes[Config.MAP_SURFACE], saved_hash, "the saved hash")
	check_eq(b.world.data.content_hash(), saved_hash, "the loaded surface's content hash is the saved one")
	check_eq(b.worlds[Config.MAP_DUNGEON].data.content_hash(), dungeon_hash, "the dungeon's too")
	check_eq(b.world_progress().altar_tier, 1, "the altar's tier survived the restart")
	check_eq(b.world.safe_zone.radius, Config.safe_radius_px_at(1), "its light is tier 1's")
	check(b.world_progress().day == 2 and b.world_progress().day_tier == 1 and b.world_progress().served == ([&"farmer"] as Array[StringName]),
		"R92: the villagers' day and whom it served, no day gone by on loading")
	check(b.world_progress() == b.worlds[Config.MAP_DUNGEON].data.progress, "one progress on both maps again")
	var wp: WorldProgress = b.world_progress()
	check(wp.tales == ({&"farmer": 1} as Dictionary[StringName, int]) and wp.bought == ({&"stone": 60} as Dictionary[StringName, int])
		and wp.marks == (WorldProgress.MARK_LAMPS | 0x80) and wp.road_place(1) == 3 and wp.road_place(0) == -1 and wp.road_place(3) == 5 and wp.road_place(2) == -1
		and wp.road == 0xA0C0,
		"format-29: the farmer's one favour, the money bought today, the day's marks and the pilgrim road survived the restart (%s %s %d %d)" % [
		wp.tales, wp.bought, wp.marks, wp.road])
	var fb: BossFight = b.boss_fight()
	check(b.world_progress().boss_defeated and fb != null and fb.sim.state == BossSim.State.DEAD, "the boss stays dead")
	var pillars_after: Array = []
	if fb != null:
		for q1: BossFight.Pillar in fb.pillars:
			pillars_after.append([q1.hits, q1.fallen, b.worlds[Config.MAP_DUNGEON].data.blockers.has(q1.tile)])
	check_eq(pillars_after, pillars_before, "M13 review: its pillars as the kill left them (standing ones block, rubble does not)")
	check_eq(b.world_collection().count(), 4, "the collection's entries")
	check_eq(b.world_collection().kills, 3, "and its kills")
	check(b.world_collection() == b.worlds[Config.MAP_DUNGEON].data.collection, "one collection on both maps again")
	check_eq(b.world.data.get_value(WorldData.Layer.WALL, spot), Building.edit_for(&"stone_wall", spot).value, "the built wall")
	var chest: WorldData.Chest = b.world.data.chest_at(chest_at)
	check(chest != null and chest.slots[2] != null and chest.slots[2].id == &"planks" and chest.slots[2].count == 9, "the chest's planks")
	var q: Player = b.player
	check_eq(q.class_id(), "paladin", "the character's class")
	check_eq(q.inventory.describe(), inv_before, "every slot as it was")
	check_eq(q.inventory.count_of(ItemDB.MONEY), 37, "its money")
	check_eq(q.inventory.count_of(Config.BOSS_RELIC), 1, "the relic it carries")
	check(q.inventory.armor != null and q.inventory.armor.id == &"armor_t1" and q.inventory.armor.durability == 55,
		"the worn armour and its durability")
	check(q.inventory.has_seen(Config.BOSS_RELIC), "what it has held (recipes stay unlocked)")
	check_eq(q.inventory.count_of(Combat.class_weapon("paladin")), 1, "no second start weapon on loading")
	check(q.vitals.hp == Config.PLAYER_HP_MAX and q.vitals.alive(), "it comes in up and full")
	check(q.sim_position.distance_to(b.world.spawn_point(0)) < 1.0, "at the altar")
	check_eq(b.world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG), 1, "the death bag still lies there")
	check_eq(b.world.data.drops.size(), drops, "with every drop")
	check_eq(b.deaths, 1, "the deaths counted (the next bag's draw goes on)")
	check_eq(Merchant.tile_of(b.world.data), merchant, "the merchant stands where he stood")
	check_eq(b.world_shop().clock, shop_clock, "the shop's restock clock goes on")
	check_eq(b.prayer.prayers, 3, "the prayers made (the next prayer's directions go on)")
	for m: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON]:
		var shown: Dictionary[String, int] = b.worlds[m].view_check()
		check(shown["mismatches"] == 0 and shown["missing"] == 0 and shown["cells"] > 0, "map %d: the loaded world is drawn as its data (%s)" % [m, str(shown)])
	_quit(b)
	var second_file: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("keep")))
	check_eq([second_file.get("SOLD"), second_file.get("TALE"), second_file.get("LIFE")], [first_file.get("SOLD"), first_file.get("TALE"), first_file.get("LIFE")],
		"format-29: quitting again wrote the three sections as they were")


## A character carried from world A into world B: its inventory comes along, A's chest does not.
## loop 12-23: a character left in the dungeon of a world with a Hangul name starts there again (R85); a new world made under the name of a
## deleted one starts it by the altar, without the old world's bag note.
func _check_resume_place() -> void:
	var args: Array = ["--world=우리집", "--character=digger", "--class=miner"]
	var a: Main = await _open(args)
	a.travel(Config.MAP_DUNGEON)
	_step(a, 2)
	_quit(a)
	var b: Main = await _open(args)
	check(b.loaded != null and b.current_map == Config.MAP_DUNGEON, "a Hangul world: back in its dungeon (map %d)" % b.current_map)
	_quit(b)
	var r: CharacterSave.Result = CharacterSave.load_from(_character_file("digger"))
	check(r.ok() and r.character.place_world == "우리집", "the file names it")
	if r.ok():
		r.character.bag_world = "우리집"
		r.character.bag_map = Config.MAP_SURFACE
		r.character.bag_cell = Vector2i(5, 5)
		var f: FileAccess = FileAccess.open(_character_file("digger"), FileAccess.WRITE)
		f.store_buffer(CharacterSave.encode(r.character))
		f.close()
	check(SaveStore.remove(_world_file("우리집")), "the world is deleted")
	var c: Main = await _open(args + ["--seed=7"])
	check(c.loaded == null and c.current_map == Config.MAP_SURFACE, "a new world of that name: by the altar (map %d)" % c.current_map)
	check(not c._bag_note_due, "and no word of a bag it never held")
	_quit(c)


## A world from before the classes had their pages (three rows with no count): its archer is told once that his arrows ask for more now, and not when
## he comes back to it; one of another class is not.
func _check_old_arrows() -> void:
	var a: Main = await _open(["--world=bow", "--character=bowman", "--class=archer"])
	for i: int in [0, 1, 6] as Array[int]:
		a.world_collection().register(Collection.id_at(i))
		a.world_collection().put_count(i, 0)
	_quit(a)
	var said: String = NamesKo.arrows_dimmed(1)
	var told: Array[int] = []
	for who: String in ["digger", "bowman", "bowman"] as Array[String]:
		var b: Main = await _open(["--world=bow", "--character=%s" % who] + (["--class=miner"] if who == "digger" else []))
		_step(b, 2 * Config.COLLECTION_LOOK_TICKS + 1)
		told.append(b.hud._note_texts.count(said))
		_quit(b)
	check_eq(told, [0, 1, 0] as Array[int], "the miner not, the archer once, and not the next time")


func _check_carry() -> void:
	var a: Main = await _open(["--world=alpha", "--character=wanderer", "--class=archer"])
	var chest_at: Vector2i = a.world.data.altar_rect.position + Vector2i(-6, 8)
	for x: int in Config.CHEST_FOOTPRINT.x:
		a.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, chest_at + Vector2i(x, 0), WorldData.PLACEABLE_CHEST))
	a.world.data.chest_at(chest_at).slots[0] = ItemStack.new(&"stone_a", 12, ItemDB.Grade.NONE)
	a.player.inventory.add(&"log", 5)
	_quit(a)
	var b: Main = await _open(["--world=beta", "--seed=2", "--character=wanderer"])
	check(b.loaded == null and b.world.data.world_seed == 2, "world B is a new world of its own seed")
	check_eq(b.player.class_id(), "archer", "the character's class came along")
	check_eq(b.player.inventory.count_of(&"log"), 5, "its inventory came along")
	check_eq(b.player.inventory.count_of(&"stone_a"), 0, "world A's chest did not")
	check(b.world.data.held_chests().is_empty(), "world B's chests hold nothing")
	_quit(b)
	var alpha: WorldSave.Saved = WorldSave.load_from(_world_file("alpha"))
	var held: WorldData.Chest = alpha.maps[Config.MAP_SURFACE].chest_at(chest_at) if alpha.ok() else null
	check(held != null and held.slots[0] != null and held.slots[0].count == 12, "world A's chest still holds its stones")
	var c: CharacterSave.Result = CharacterSave.load_from(_character_file("wanderer"))
	check(c.ok() and c.character.class_id == "archer", "the character file is one (its class)")


## Several characters on one device, each its class for good; a --class against the file, or none for a new one, is refused.
func _check_several() -> void:
	_quit(await _open(["--character=digger", "--class=miner"]))
	_quit(await _open(["--character=healer", "--class=cleric"]))
	var cli: GDScript = load("res://core/cli.gd") as GDScript
	var lines: PackedStringArray = cli.call("list_saves", _flags(["--list-characters", "--list-worlds"]))
	var text: String = "\n".join(lines)
	check(text.contains("character name=digger class=miner") and text.contains("character name=healer class=cleric"),
		"--list-characters lists both with their classes")
	check(text.contains("characters=%d" % SaveStore.new(_dir).character_names().size()), "and counts every character")
	check(text.contains("world name=keep seed=") and text.contains("tier=1 boss=defeated"), "--list-worlds says what each world holds")
	var d: Main = await _open(["--character=digger"])
	check_eq(d.player.class_id(), "miner", "digger plays its miner")
	_quit(d)
	var h: Main = await _open(["--character=healer"])
	check_eq(h.player.class_id(), "cleric", "healer plays its cleric")
	_quit(h)
	var before: PackedByteArray = FileAccess.get_file_as_bytes(_character_file("digger"))
	var refused: Main = await _open(["--character=digger", "--class=paladin"])
	check(refused.player == null and not refused.save_now("key"), "--class against the file: refused, nothing set up or written")
	_quit(refused)
	check_eq(FileAccess.get_file_as_bytes(_character_file("digger")), before, "the character file is untouched")
	var unnamed: Main = await _open(["--character=nobody"])
	check(unnamed.player == null, "a new character without --class: refused")
	_quit(unnamed)
	check(not SaveStore.exists(_character_file("nobody")), "and no file made")
	var seeded: Main = await _open(["--world=keep", "--seed=99"])
	check(seeded.player == null, "a --seed against an existing world: refused")
	_quit(seeded)


func _check_no_save() -> void:
	var m: Main = await _open(["--world=ghost", "--character=shade", "--class=herbalist", "--no-save"])
	check(m.player != null and m.player.class_id() == "herbalist", "--no-save: the world and the character open")
	_step(m, 5)
	check(not m.save_now("key"), "and the key writes nothing")
	_quit(m)
	check(not SaveStore.exists(_world_file("ghost")) and not SaveStore.exists(_character_file("shade")), "nor does quitting")


func _check_autosave_and_key() -> void:
	var m: Main = await _open(["--world=tick", "--character=clock", "--class=miner", "--test-autosave-ticks=20"])
	check_eq(WorldSave.load_from(_world_file("tick")).ticks, 0, "a new world is written at tick 0")
	_step(m, 25)
	m._join_save()  # perf [13]: the autosave writes its files beside the game
	var auto: WorldSave.Saved = WorldSave.load_from(_world_file("tick"))
	check(auto.ok() and auto.ticks == 20, "the autosave wrote at 20 ticks (%d)" % auto.ticks)
	check(FileAccess.file_exists(_world_file("tick") + ".bak"), "keeping the save before it as the backup")
	# perf [13]: what the autosave writes beside the game is, byte for byte, the world as a save made on that tick has it.
	var same: bool = false
	for attempt: int in 3:  # the file's time is the second it was made: once more if the clock turned between the two
		check(m.save_now("autosave"), "the autosave starts")
		var made: PackedByteArray = m.capture_world()
		var under_way: bool = m._save_task >= 0
		m._join_save()
		check(under_way and m._save_task < 0, "perf [13]: it ran beside the game and is done")
		same = FileAccess.get_file_as_bytes(_world_file("tick")) == made
		if same:
			break
	check(same, "perf [13]: the file is the bytes a save on that tick makes")
	check(WorldSave.load_from(_world_file("tick")).ok(), "and it loads")
	m.player.inventory.add(&"stone_a", 3)
	var press: InputEventAction = InputEventAction.new()
	press.action = &"save_now"
	press.pressed = true
	m._unhandled_input(press)
	check_eq(WorldSave.load_from(_world_file("tick")).ticks, 25, "F9 wrote the world at once")
	var c: CharacterSave.Result = CharacterSave.load_from(_character_file("clock"))
	check(c.ok() and c.character.stacks.any(func(st: ItemStack) -> bool: return st != null and st.id == &"stone_a" and st.count == 3),
		"and the character")
	# playtest2 dungeon1-6: the progress, relic and call saves (just after a milestone's notes) say nothing, so the goal stays the newest line;
	# F9 and the autosave still say it.
	for why: String in ["progress", "relic", "call"]:
		m.hud._note_texts.clear()
		m.hud._note_until.clear()
		m.hud.note(NamesKo.BOSS_FELL)
		check(m.save_now(why) and m.hud._note_texts == PackedStringArray([NamesKo.BOSS_FELL]), "a %s save: no note over the milestone's (%s)" % [
			why, m.hud._note_texts])
	m.hud._note_texts.clear()
	m.hud._note_until.clear()
	check(m.save_now("key") and m.hud._note_texts == PackedStringArray(["저장했습니다"]), "F9's save says so")
	m.hud._note_texts.clear()
	m.hud._note_until.clear()
	# perf [13] review (12-12): a save on the tick an autosave started (F9, a progress save) waits for it, then goes over it (the autosave's
	# file is the backup); the HUD says "saved" once.
	var auto_at: int = m.world_ticks
	m.hud._note_texts.clear()
	m.hud._note_until.clear()
	check(m.save_now("autosave") and m._save_task >= 0, "an autosave starts beside the game")
	m.world_ticks += 1  # the second save's world is told from the autosave's by its age
	check(m.save_now("key"), "F9 on the same tick")
	check(m._save_task < 0, "it waited for the autosave first")
	var keyed: WorldSave.Saved = WorldSave.load_from(_world_file("tick"))
	var auto_bak: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(_world_file("tick") + ".bak"))
	check(keyed.ok() and keyed.ticks == auto_at + 1 and auto_bak.ok() and auto_bak.ticks == auto_at,
		"the file has F9's ticks (%d of %d), the backup the autosave's (%d of %d)" % [keyed.ticks, auto_at + 1, auto_bak.ticks, auto_at])
	check_eq(m.hud._note_texts.count("저장했습니다"), 1, "said once (%s)" % [m.hud._note_texts])
	# perf [13]: quitting while an autosave is written: it is finished first, then the quit's save goes over it (the autosave's file is the
	# backup), whether its files were already in place or not.
	var at: int = m.world_ticks
	check(m.save_now("autosave"), "an autosave starts")
	_step(m, 3)
	var quit_at: int = m.world_ticks
	_quit(m)
	var last: WorldSave.Saved = WorldSave.load_from(_world_file("tick"))
	var bak: WorldSave.Saved = WorldSave.read(FileAccess.get_file_as_bytes(_world_file("tick") + ".bak"))
	check(last.ok() and last.ticks == quit_at and bak.ok() and bak.ticks == at,
		"perf [13]: quit during an autosave: the file has the quit's ticks (%d of %d), the backup the autosave's (%d of %d)" % [
			last.ticks, quit_at, bak.ticks, at])


## The claim through two Mains in step: a world saved after everyone left and loaded plays on exactly as the world that never stopped,
## with the same player standing at the altar in both.
func _check_play_on() -> void:
	var a: Main = await _open(["--world=same", "--seed=5"])
	var s: WorldData = a.world.data
	var at: Vector2i = s.altar_rect.position
	var fields: Array[Array] = [[at + Vector2i(-2, 4), Farming.KIND_HEALING, 1, true, false], [at + Vector2i(-1, 4), Farming.KIND_BUFF, 0,
		true, true]]
	Main.put_test_fields(a.world, a.farms[Config.MAP_SURFACE], fields)
	var trees: Array[Vector2i] = Forest.tree_cells(s)
	a.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, trees[0], WorldData.PLACEABLE_STUMP))
	a.forests[Config.MAP_SURFACE].regrow[trees[0]] = 300
	a.forests[Config.MAP_SURFACE].hits[trees[1]] = 2
	a.world_collection().put_test(2, 1)
	_step(a, 120)
	for id: int in a.arenas:
		a.arenas[id].occupied = true
		a.arenas[id].idle_tick()  # everyone left: the same rule a load applies
	var bytes: PackedByteArray = a.capture_world()
	check_eq(SaveStore.write_atomic(_world_file("same2"), bytes), "", "the world written as another")
	var b: Main = await _open(["--world=same2"])
	check(b.loaded != null and b.player.sim_position == a.player.sim_position, "loaded, its player where the other's stands")
	check_eq(SaveWorldTest.differing(b.capture_world(), bytes), PackedStringArray(), "the loaded Main saves the same world")
	for i: int in 600:
		a._physics_process(TICK)
		b._physics_process(TICK)
	var after: PackedByteArray = a.capture_world()
	check_eq(SaveWorldTest.differing(b.capture_world(), after), PackedStringArray(),
		"600 ticks on, the loaded world is the world that never stopped (every section)")
	check_eq(b.world.data.content_hash(), a.world.data.content_hash(), "the same surface hash")
	check_ne(SaveWorldTest.differing(after, bytes, false), PackedStringArray(), "and the world did change meanwhile")
	check(a.forests[Config.MAP_SURFACE].stat("regrown") >= 1 and b.forests[Config.MAP_SURFACE].stat("regrown") >= 1,
		"the stump grew back in both")
	note("play-on through two Mains: %d heretics, %d creatures on the surface after 600 ticks" % [a.arenas[Config.MAP_SURFACE].heretics.size(),
		a.arenas[Config.MAP_SURFACE].herd.list.size()])
	_quit(b)
	_quit(a)


## The game started twice on one world and character: the window that saved last knows the other has gone on, writes nothing over it (not at
## its autosave, not on its way out) and says so. A window whose own save is the last one saves as ever.
func _check_two_windows() -> void:
	var args: Array = ["--world=twice", "--character=two", "--class=paladin"]
	_quit(await _open(args))
	var old: Main = await _open(["--world=twice", "--character=two"])
	var new: Main = await _open(["--world=twice", "--character=two"])
	new.player.inventory.add(&"stone_a", 5)
	check(new.save_now("key") and new.save_now("key"), "the second window saves, and again")
	# A save that counted but was not put in place (its .tmp gone): the file is this game's save before it, and the next save goes on.
	var before: PackedByteArray = FileAccess.get_file_as_bytes(_character_file("two"))
	new.player.inventory.add(&"stone_a", 1)
	check(new.save_now("key"), "a third save")
	var f: FileAccess = FileAccess.open(_character_file("two"), FileAccess.WRITE)
	f.store_buffer(before)
	f.close()
	check(new.save_now("key"), "its own older save there: not another window's")
	_quit(new)
	check_eq(_held(_character_file("two"), &"stone_a"), 6, "what was found in it is in the file")
	var world: String = FileAccess.get_md5(_world_file("twice"))
	check(not old.save_now("key"), "the first window does not save over it")
	check(str(old.hud._note_texts).contains("다른 창"), "and says why: %s" % [old.hud._note_texts])
	check(not old._saved_to_leave("quit", Callable()) and old.pause_menu.is_open() and not old.pause_menu._unsaved_retry.visible,
		"on its way out it asks, and does not offer to try again")
	old.pause_menu.visible = false
	old.get_tree().paused = false
	_quit(old)
	check(_held(_character_file("two"), &"stone_a") == 6 and FileAccess.get_md5(_world_file("twice")) == world, "gone: the newer save stands")


# --- the real game -------------------------------------------------------------------------------------------------

## Runs the game headless with `flags` (after "--"; `frames`: --quit-after, 0 = none) and waits for it. Returns [exit code (-1 killed),
## log text].
func _game(flags: Array, frames: int = PROCESS_FRAMES) -> Array:
	var log_path: String = _dir.path_join("game_%d.log" % Time.get_ticks_usec())
	var args: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path]
	if frames > 0:
		args.append_array(["--quit-after", str(frames)])
	args.append_array(["--", "--no-village"])
	for f: Variant in flags:
		args.append(str(f))
	var pid: int = OS.create_process(OS.get_executable_path(), args, false)
	if not check(pid > 0, "the game started"):
		return [-1, ""]
	var deadline: int = Time.get_ticks_msec() + int(PROCESS_DEADLINE_SEC * 1000.0)
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await tree.create_timer(0.05).timeout
	var code: int = -1
	if OS.is_process_running(pid):
		OS.kill(pid)
		fail("the game did not quit within %.0f s: %s" % [PROCESS_DEADLINE_SEC, str(flags)])
	else:
		code = OS.get_process_exit_code(pid)
	var text: String = FileAccess.get_file_as_string(log_path)
	check(not text.contains("ERROR:"), "no engine error in the game's log (%s)" % str(flags))
	return [code, text]


func _check_processes() -> void:
	var dir: String = _dir.path_join("real")
	var store: SaveStore = SaveStore.new(dir)
	var base: Array = ["--save-dir=" + dir, "--test-no-spawns"]
	var first: Array = await _game(base + ["--world=real", "--character=runner", "--class=cleric", "--give=money:12"])
	var log1: String = first[1]
	check_eq(first[0], 0, "made and quit: exit 0")
	check(log1.contains("EVENSONG_SAVE world new name=real") and log1.contains("EVENSONG_SAVE character new name=runner class=cleric"),
		"the log says it made them")
	check(log1.contains("EVENSONG_SAVE world saved name=real why=quit") and log1.contains("EVENSONG_SAVE character saved name=runner why=quit"),
		"--quit-after wrote both on the way out")
	check(FileAccess.file_exists(store.world_path("real")) and FileAccess.file_exists(store.character_path("runner")), "both files are there")
	var second: Array = await _game(base + ["--world=real", "--character=runner"])
	var log2: String = second[1]
	check_eq(second[0], 0, "opened again: exit 0")
	check(log2.contains("EVENSONG_SAVE world loaded name=real file=real.evw seed=1"), "the world loaded from its file")
	check(log2.contains("EVENSONG_SAVE character loaded name=runner file=runner.json class=cleric") and log2.contains("money=12"),
		"the character loaded with its class and money")
	var good: PackedByteArray = FileAccess.get_file_as_bytes(store.world_path("real"))
	var junk: PackedByteArray = good.slice(0, good.size() / 3)
	SaveWorldTest._write(store.world_path("real"), junk)
	var third: Array = await _game(base + ["--world=real"])
	var log3: String = third[1]
	check_eq(third[0], 0, "a broken file: exit 0")
	check(log3.contains("file=real.evw.bak") and log3.contains("skipped real.evw:"), "its backup loaded, the reason logged")
	check(WorldSave.load_from(store.world_path("real")).path == store.world_path("real"), "and the quit wrote a good file again")
	SaveWorldTest._write(store.world_path("real"), junk)
	SaveWorldTest._write(store.world_path("real") + ".bak", junk)
	var fourth: Array = await _game(base + ["--world=real"])
	var log4: String = fourth[1]
	check_eq(fourth[0], Config.EXIT_SAVE_REFUSED, "nothing loads: exit %d" % Config.EXIT_SAVE_REFUSED)
	check(log4.contains("EVENSONG_SAVE error: world real does not load"), "the refusal is logged")
	check_eq(FileAccess.get_file_as_bytes(store.world_path("real")), junk, "and the broken files are left as they are")
	var fifth: Array = await _game(base + ["--character=runner", "--class=miner"])
	check_eq(fifth[0], 2, "a --class against the character: exit 2")
	check(str(fifth[1]).contains("character runner is a cleric"), "with the reason")
	# M13 review: a count past its stack (a hand edit, or a stack size tuned down since) is fitted, not refused.
	var over: PackedByteArray = "{\"format\": \"evensong-character\", \"version\": 1, \"class\": \"cleric\", \"slots\": [{\"item\": \"money\", \"count\": 251}]}".to_ascii_buffer()
	SaveWorldTest._write(store.character_path("runner"), over)
	var fitted: Array = await _game(base + ["--character=runner"])
	check_eq(fitted[0], 0, "a count past its stack: the character opens (exit 0)")
	check(str(fitted[1]).contains("EVENSONG_SAVE character fitted name=runner") and str(fitted[1]).contains("count 251 cut to its stack's 250")
		and str(fitted[1]).contains("character saved name=runner why=quit class=cleric slots=1 money=250"), "fitted to 250, logged, written so")
	var broken_character: PackedByteArray = "{\"format\": \"evensong-character\", \"version\": 1, \"class\": \"cleric\", \"slots\": [{\"item\": \"money\", \"count\": 0}]}".to_ascii_buffer()
	SaveWorldTest._write(store.character_path("runner"), broken_character)
	SaveWorldTest._write(store.character_path("runner") + ".bak", broken_character)
	var sixth: Array = await _game(base + ["--character=runner"])
	check_eq(sixth[0], Config.EXIT_SAVE_REFUSED, "a character file that does not load: exit %d" % Config.EXIT_SAVE_REFUSED)
	check(str(sixth[1]).contains("character runner does not load") and str(sixth[1]).contains("count must be a whole number 1..250"),
		"with the reason")
	check_eq(FileAccess.get_file_as_bytes(store.character_path("runner")), broken_character, "and the file left as it is")
	# M13 review: the window's close button (--test-close-after: the path a person's close takes; no --quit-after) quits and writes.
	var closing: Array = await _game(base + ["--world=closing", "--character=closer", "--class=miner", "--test-close-after=40"], 0)
	var log_close: String = closing[1]
	check_eq(closing[0], 0, "the close button: exit 0")
	check(log_close.contains("EVENSONG_SAVE close requested role=offline") and log_close.contains("world saved name=closing why=quit")
		and log_close.contains("character saved name=closer why=quit"), "it quit by itself and wrote both on the way out")
	var listed: Array = await _game(["--save-dir=" + dir, "--list-worlds", "--list-characters"], 0)
	var log6: String = listed[1]
	check_eq(listed[0], 0, "the lists: exit 0")
	check(log6.contains("EVENSONG_SAVE world name=real does not load") and log6.contains("EVENSONG_SAVE character name=runner does not load"),
		"they list every save and what it is")


## A file whose surface has no altar (it was carried and no place was known to put it back) opens with the altar put back before the
## player comes: the player stands at it, not at the map's corner.
func _check_altar_restore() -> void:
	var a: Main = await _open(["--world=noaltar"])
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(a.world.data):
		a.world.apply_edit(e)
	a.world.last_altar_rect = Rect2i()  # nowhere known: the file cannot put it back
	var bytes: PackedByteArray = a.capture_world()
	var s: WorldSave.Saved = WorldSave.read(bytes)
	check(s.ok() and not s.maps[Config.MAP_SURFACE].altar_rect.has_area(), "a file whose altar no place could take: %s" % s.error)
	check_eq(SaveStore.write_atomic(_world_file("noaltar2"), bytes), "", "written")
	_quit(a)
	var b: Main = await _open(["--world=noaltar2"])
	check(b.world.data.altar_rect.has_area(), "opened: the altar is back")
	check(b.player.sim_position.distance_to(b.world.data.altar_center_px()) < 64.0, "and the player stands at it")
	check(b.world.safe_zone != null and b.world.is_in_safe_zone(b.world.data.altar_center_px()), "with its light")
	_quit(b)


## Never a file its own reader refuses: a sim in a state the world file cannot hold (a heretic at NaN) or a stack no character file may
## have (money past its stack) is not written, the files there are kept (not rotated into the backup), the error logged. The world and the
## character are one save: when one is refused the other is not written either.
func _check_guard() -> void:
	var a: Main = await _open(["--world=guard", "--character=guardian", "--class=paladin"])
	var world_before: PackedByteArray = FileAccess.get_file_as_bytes(_world_file("guard"))
	var character_before: PackedByteArray = FileAccess.get_file_as_bytes(_character_file("guardian"))
	a.player.inventory.add(&"stone_a", 1)
	var surface: Arena = a.arenas[Config.MAP_SURFACE]
	var h: HereticSim = surface.spawn_heretic(Arena.spawn_feet(surface.spawn_cells[0]))
	h.pos = Vector2(NAN, 0.0)
	check(not a.save_now("key"), "a world its reader would refuse is not written")
	check_eq(FileAccess.get_file_as_bytes(_world_file("guard")), world_before, "the world file there is kept")
	check(not FileAccess.file_exists(_world_file("guard") + ".bak"), "and not rotated into the backup")
	check_eq(FileAccess.get_file_as_bytes(_character_file("guardian")), character_before, "nor is its character written without it")
	surface.heretics.erase(h)
	_step(a, 1)
	a.player.inventory.slots[5] = ItemStack.new(ItemDB.MONEY, Config.STACK_MONEY + 1, ItemDB.Grade.NONE)
	check(not a.save_now("key"), "a character its reader would refuse is not written")
	check_eq(FileAccess.get_file_as_bytes(_character_file("guardian")), character_before, "the character file there is kept")
	check(FileAccess.get_file_as_bytes(_world_file("guard")) == world_before and not FileAccess.file_exists(_world_file("guard") + ".bak"),
		"nor is the world (now whole) written without it")
	a.player.inventory.slots[5] = null
	_quit(a)
	check(_held(_character_file("guardian"), &"stone_a") == 1 and WorldSave.load_from(_world_file("guard")).ticks == 1,
		"once both are whole again the quit writes both")


## The audit's case: a haul goes from the pockets into a chest, then the player leaves while one of the two files cannot be written. Before, the
## other was written alone: the haul was in neither file (or in both). Now the game stays, says so and asks; nothing moves until both can.
func _check_pair() -> void:
	var args: Array = ["--world=pairw", "--character=pairc", "--class=miner"]
	var w: String = _world_file("pairw")
	var c: String = _character_file("pairc")
	var m: Main = await _open(args)
	var chest_at: Vector2i = m.world.data.altar_rect.position + Vector2i(-6, 8)
	for x: int in Config.CHEST_FOOTPRINT.x:
		m.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, chest_at + Vector2i(x, 0), WorldData.PLACEABLE_CHEST))
	m.player.inventory.add(&"stone_a", 60)
	check(m.save_now("key"), "the haul in the pockets is saved")
	for slot: int in Config.INVENTORY_SLOTS:
		if m.player.inventory.stack_at(slot) != null and m.player.inventory.stack_at(slot).id == &"stone_a":
			m.player.inventory.remove(slot, 60)
	m.world.data.chest_at(chest_at).slots[0] = ItemStack.new(&"stone_a", 60, ItemDB.Grade.NONE)
	var menu: PauseMenu = m.pause_menu
	var unsaved: Control = menu.find_child("Unsaved", true, false) as Control
	for blocked: String in [w, c] as Array[String]:
		SaveWorldTest._write((blocked + SaveStore.TMP_EXT).path_join("x"), PackedByteArray([1]))  # it cannot be written
		m.to_title()
		if not check(m.is_inside_tree() and menu.is_open() and unsaved.visible and m.get_tree().paused, "%s: the game stays and asks" % blocked.get_file()):
			return  # the close button below would quit the runner
		check(_held(c, &"stone_a") == 60 and _chest_held(w, chest_at) == 0, "both files are the save before (the haul once)")
		(menu.find_child("Stay", true, false) as Button).pressed.emit()
		check(menu.is_open() and not unsaved.visible, "돌아가기: the pause menu")
		menu.close()
		m.request_close()
		check(m.is_inside_tree() and unsaved.visible, "the window's close button asks too")
		var esc: InputEventAction = InputEventAction.new()
		esc.action = &"ui_cancel"
		esc.pressed = true
		menu._unhandled_input(esc)
		check(not m._closing and not unsaved.visible, "Esc: back, and the next press asks again")
		menu.close()
		SaveWorldTest._remove_dir(blocked + SaveStore.TMP_EXT)
	# 다시 저장하고 나가기 and 저장하지 않고 나가기 (the runner's scene stays: `left` stands for leaving).
	SaveWorldTest._write((w + SaveStore.TMP_EXT).path_join("x"), PackedByteArray([1]))
	var left: Array[bool] = []
	var leave: Callable = func(self_call: Callable) -> void:
		if m._saved_to_leave("quit", self_call.bind(self_call)):
			left.append(m._quit_saved)
	leave.call(leave)
	(menu.find_child("Retry", true, false) as Button).pressed.emit()
	check(unsaved.visible and left.is_empty(), "다시: still blocked, asked again")
	(menu.find_child("LeaveUnsaved", true, false) as Button).pressed.emit()
	check_eq(left, [false] as Array[bool], "저장하지 않고 나가기: it leaves")
	m._leave_anyway = false
	SaveWorldTest._remove_dir(w + SaveStore.TMP_EXT)
	menu.close()
	check(m.can_process() and m.net.can_process(), "the game runs")
	leave.call(leave)
	check_eq(left, [false, true] as Array[bool], "the way free: saved and left")
	check(not m.can_process() and not m.net.can_process(), "and nothing ticks after the files are written (quitting runs one more)")
	m.get_tree().paused = false
	_quit(m)
	check(_held(c, &"stone_a") == 0 and _chest_held(w, chest_at) == 60, "both files are new: the haul is in the chest, once")
	# A client whose session ended has no game to go back to: asked too, without 돌아가기.
	var guest: Main = await _open(["--character=pairg", "--class=miner"])
	guest.net.role = NetSession.Role.CLIENT
	guest.net.over = true
	SaveWorldTest._write((_character_file("pairg") + SaveStore.TMP_EXT).path_join("x"), PackedByteArray([1]))
	guest._on_net_ended("left", NetSession.EXIT_OK)
	check(guest.pause_menu.is_open() and (guest.pause_menu.find_child("Unsaved", true, false) as Control).visible and guest.get_tree().paused
		and not (guest.pause_menu.find_child("Stay", true, false) as Button).visible, "a client that left and cannot write its character is asked")
	SaveWorldTest._remove_dir(_character_file("pairg") + SaveStore.TMP_EXT)
	guest.pause_menu.close()
	_quit(guest)
	# Another program holds the world as the player quits (here something stands where its backup goes): the save waits whole beside it. Opening it
	# meanwhile is refused; the character going to another world brings both into place.
	var again: Main = await _open(args)
	again.world.data.chest_at(chest_at).slots[0] = null
	again.player.inventory.add(&"stone_a", 60)
	DirAccess.remove_absolute(w + SaveStore.BAK_EXT)
	SaveWorldTest._write((w + SaveStore.BAK_EXT).path_join("x"), PackedByteArray([1]))
	_quit(again)
	var refused: Main = await _open(args)
	check(refused.player == null, "while it is held the older files do not open in its place")
	_quit(refused)
	SaveWorldTest._remove_dir(w + SaveStore.BAK_EXT)
	var other: Main = await _open(["--world=pairother", "--character=pairc"])
	check_eq(other.player.inventory.count_of(&"stone_a"), 60, "the character has the haul in another world")
	_quit(other)
	check_eq(_chest_held(w, chest_at), 0, "and the first world's chest does not")
	# An older build cut off between its renames (no file, a whole .tmp): it becomes the file at once, so the next save has nothing to write over.
	DirAccess.remove_absolute(w + SaveStore.BAK_EXT)
	DirAccess.rename_absolute(w, w + SaveStore.TMP_EXT)
	var cut: Main = await _open(args)
	check(cut.loaded != null and FileAccess.file_exists(w) and not FileAccess.file_exists(w + SaveStore.TMP_EXT), "a lone whole .tmp is put in place on opening")
	_quit(cut)


## How many stones the chest at `at` in world file `path` holds (-1: it does not load).
static func _chest_held(path: String, at: Vector2i) -> int:
	var s: WorldSave.Saved = WorldSave.load_from(path)
	if not s.ok():
		return -1
	var st: ItemStack = s.maps[Config.MAP_SURFACE].chest_at(at).slots[0]
	return st.count if st != null else 0


## M13 review (● game-concept §4 "월드마다 독립, 새 월드 = 새 컬렉션"): a veteran character (its file has seen the whole hide and the rare
## material, and it carries a whole hide in) entering a new world registers nothing; a whole hide that comes into its inventory there does.
func _check_collection_carry() -> void:
	var vet: CharacterSave.Sheet = CharacterSave.Sheet.new()
	vet.name = "veteran"
	vet.class_id = "archer"
	vet.stacks[0] = ItemStack.new(&"bow", 1, ItemDB.Grade.NONE)
	vet.stacks[1] = ItemStack.new(&"hide_fine", 2, ItemDB.Grade.NONE)
	vet.seen.assign([&"bow", &"hide_fine", Config.RARE_MATERIAL])
	check_eq(SaveStore.write_atomic(_character_file("veteran"), CharacterSave.encode(vet), false), "", "a veteran's file")
	var m: Main = await _open(["--world=fresh", "--seed=5", "--character=veteran"])
	_step(m, 5)
	check_eq(m.world_collection().count(), 0, "a new world: what the veteran carried in and has seen elsewhere registers nothing")
	check(m.player.inventory.has_seen(Config.RARE_MATERIAL), "its knowledge came along (the recipes stay unlocked)")
	m.player.inventory.add(&"hide_fine", 1)
	_step(m, 1)
	check(m.world_collection().has(&"first_hide_fine") and m.world_collection().count() == 1,
		"a whole hide gained in this world registers its entry")
	_quit(m)
	var fresh: WorldSave.Saved = WorldSave.load_from(_world_file("fresh"))
	check(fresh.ok() and fresh.maps[Config.MAP_SURFACE].collection.count() == 1, "the world file holds that one entry")


## ● R113 (docs/design/spine.md 3): alone, three rows of his class's page put the first choice skill on key 3, five let him choose the second, and each is
## told of once in a world's life. In a session its host does it (tests/test_net_choice.gd).
func _check_choice_door() -> void:
	var paladin: int = Config.CLASSES.find("paladin")
	var first: String = NamesKo.choice_opened(Skills.BULWARK)
	var second: String = NamesKo.choice_more(Skills.JUDGEMENT)
	var a: Main = await _open(["--world=door", "--character=pal", "--class=paladin"])
	var col: Collection = a.world_collection()
	var rows: PackedInt32Array = Collection.page_rows("paladin")
	var home: Vector2 = a.player.sim_position
	for n: int in 5:
		if n == 4:
			a.player.teleport(home + Vector2(0.0, 40.0 * Config.TILE))
		a.hud._note_texts.clear()  # read: which of four makes room for a fifth goes by the clock (Hud._note_to_drop)
		a.hud._note_until.clear()
		col.register(Collection.id_at(rows[n]))
		_step(a, 1)
		check_eq([a.player.skills.door, a.player.skills.choice, col.chosen_at(paladin)], [int(n >= 2) + int(n >= 4), Skills.BULWARK if n >= 2 else &"", int(n >= 2)],
			"%d rows: how many are open, what is on key 3, what the world keeps" % (n + 1))
		check(a.hud.noting(first) == (n == 2) and not a.hud.noting(second), "%d rows: the first told of, once" % (n + 1))
		if n == 3:
			a.toggle_collection()
			check_eq([a.hud.choice.waits(0), a.hud.choice.waits(1), a.hud.choice.next()], [0, 1, Skills.JUDGEMENT], "the second is one row off")
			a.choose_skill(Skills.JUDGEMENT)
			check_eq([Skills.choose_refusal(a.player, Skills.JUDGEMENT, true), a.player.skills.choice], [Skills.WHY_SHUT, Skills.BULWARK], "and may not be chosen yet")
			a.close_collection()
	_step(a, Config.COLLECTION_LOOK_TICKS)
	check(not a.arenas[Config.MAP_SURFACE].in_light(a.player.sim_position) and not _told(a, second), "out of the altar's light the second is not told of yet")
	a.player.teleport(home)
	_step(a, Config.COLLECTION_LOOK_TICKS)
	check(not a.hud.noting(second) and _told(a, second), "in it, where he can choose it, it is, once the rest has been read")
	a.hud._note_texts.clear()
	a.hud._note_until.clear()
	a.hud._calm = Config.NOTE_CALM_TICKS
	_step(a, 1)
	check(a.hud.noting(second), "that is now")
	a.toggle_collection()
	a.choose_skill(Skills.JUDGEMENT)
	a.close_collection()
	check_eq([a.player.skills.choice, col.chosen_at(paladin)], [Skills.JUDGEMENT, 2], "five rows: he takes the second")
	check(a.travel(Config.MAP_DUNGEON), "setup: down the stairs")
	_step(a, Config.COLLECTION_LOOK_TICKS)
	check_eq([Skills.slot_skill(a.player, Skills.Slot.CHOICE), a.player.skills.door, Skills.refusal(a.player, Skills.Slot.CHOICE)], [Skills.JUDGEMENT, 2, ""], "key 3 has it in the dungeon")
	a.player.vitals.life = Vitals.Life.DEAD
	a._on_respawn_due(a.player)
	_step(a, Config.COLLECTION_LOOK_TICKS)
	check_eq([a.current_map, a.player.vitals.life, Skills.slot_skill(a.player, Skills.Slot.CHOICE), a.player.skills.door], [Config.MAP_SURFACE, Vitals.Life.ALIVE, Skills.JUDGEMENT, 2],
		"and when he is back from the dead")
	_quit(a)
	var b: Main = await _open(["--world=door", "--character=pal"])
	_step(b, 1 + Config.COLLECTION_LOOK_TICKS)
	check_eq([b.player.skills.choice, _told(b, first), _told(b, second)], [Skills.JUDGEMENT, false, false], "opened again: what he chose, and nothing told twice")
	# a session: Main opens nothing itself, but says what its host tells it of
	b.net.role = NetSession.Role.HOST
	b.player.skills.door = -1
	b._look_door()
	check(b.player.skills.door == -1 and b.choice_plays(), "in a session the door is the host's to open")
	b.hud._note_texts.clear()
	b.hud._note_until.clear()
	b._tell_choices(0, 2)
	check(b.hud.noting(first) and b._door_more == Skills.JUDGEMENT, "both open at once: the first is told of, the second waits for the altar's light")
	b._door_more = &""
	b.net.role = NetSession.Role.OFFLINE
	b.player.skills.door = 2
	# a world from before the door: its page is full, nothing chosen
	b.world_collection().choose(paladin, 0)
	_quit(b)
	for again: bool in [false, true] as Array[bool]:
		var c: Main = await _open(["--world=door", "--character=pal"])
		_step(c, 1 + Config.COLLECTION_LOOK_TICKS)
		check_eq([c.player.skills.choice, c.world_collection().chosen_at(paladin), _told(c, first), _told(c, second)],
			[Skills.BULWARK, 1, not again, not again], "an old world with five rows, opened%s" % (" again" if again else ""))
		_quit(c)


## format-29: the skill a class chose for key 3 is the world's (its collection's cell, Main.keep_choice), and where the class's page has opened none
## (_check_choice_door) it plays only in a run with --test-choice. Chosen, saved and opened again with the flag it is in the slot; opened without the
## flag the slot is empty, key 3 locked, nothing can be chosen and the cell stays in the file as it was. Each class of a world has its own; none chosen is 0 in the file; what the
## flag puts in by itself is in the slot only and the world's bytes stay what they were; a cell whose number the class has not opens as
## none, with the file's note; in a session nothing is filled or kept.
func _check_choice_kept() -> void:
	var paladin: int = Config.CLASSES.find("paladin")
	var miner: int = Config.CLASSES.find("miner")
	var flag: CliOptions = CliOptions.parse(PackedStringArray(["--test-choice"]))
	var a: Main = await _open(["--world=chosen", "--character=pal", "--class=paladin"])
	_step(a, 1)
	check(a.player.skills.choice == &"" and a.world_collection().chosen() == Collection.new().chosen(), "a new world: nothing chosen, nothing in the slot")
	check(not a.keep_choice(a.player, Skills.JUDGEMENT) and a.player.skills.choice == &"" and a.world_collection().chosen_at(paladin) == 0,
		"without --test-choice nothing is chosen: the slot and the world's cell as they were")
	var plain: PackedByteArray = a.capture_world()
	check_eq(SaveWorldTest.differing(a.capture_world(), plain), PackedStringArray(), "setup: the world's bytes do not move by themselves")
	a._apply_test_options(flag)
	check_eq([a.choice_on, a.player.skills.choice, Skills.slot_skill(a.player, Skills.Slot.CHOICE)], [true, Skills.BULWARK, Skills.BULWARK],
		"--test-choice: the first skill of the class goes into the slot by itself")
	check_eq(SaveWorldTest.differing(a.capture_world(), plain), PackedStringArray(), "and the world's bytes are what they were: the flag leaves nothing in a file")
	check_eq(a.world_collection().chosen_at(paladin), 0, "the paladin's cell with them")
	check(a.save_now("test") and WorldSave.load_from(_world_file("chosen")).maps[Config.MAP_SURFACE].collection.chosen() == Collection.new().chosen(),
		"saved so: every cell 0")
	# Chosen in the panel: the cell, then the slot from it.
	var revision: int = a.world_collection().revision
	a.toggle_collection()
	check(a.hud.choice.visible and a.arenas[Config.MAP_SURFACE].in_light(a.player.sim_position), "setup: the panel is open, in the altar's light")
	check_eq(a.hud.choice.says(a.hud.choice.ids.find(a.hud.choice.next())), NamesKo.CHOICE_ROW_NOW.format({"three": "3"}), "the other row says with what it is changed")
	a.choose_skill(Skills.JUDGEMENT)
	check_eq([a.world_collection().chosen_at(paladin), a.player.skills.choice, a.world_collection().revision], [2, Skills.JUDGEMENT, revision + 1],
		"the judgement chosen: the world's cell holds its number, the slot the skill")
	a.choose_skill(Skills.JUDGEMENT)
	check_eq(a.world_collection().revision, revision + 1, "the same again changes nothing")
	a.close_collection()
	_quit(a)
	var kept: WorldSave.Saved = WorldSave.load_from(_world_file("chosen"))
	check(kept.ok() and kept.fitted.is_empty() and kept.maps[Config.MAP_SURFACE].collection.chosen_at(paladin) == 2
		and kept.maps[Config.MAP_SURFACE].collection.chosen().count(0) == Collection.CLASSES - 1, "quitting wrote it: the paladin's cell 2, every other 0")
	var cells: PackedByteArray = kept.maps[Config.MAP_SURFACE].collection.chosen()
	# Opened again without the flag: his page has opened none. The slot is empty all the while, key 3 locked, the panel shows both shut,
	# nothing can be chosen, and the world's cell goes through the play, a save and the quit as the file had it.
	var b: Main = await _open(["--world=chosen", "--character=pal"])
	_step(b, 1)
	var slots: Array = [b.player.skills.choice]
	check_eq([b.choice_on, b.player.skills.choice, Skills.slot_skill(b.player, Skills.Slot.CHOICE), Skills.refusal(b.player, Skills.Slot.CHOICE)],
		[false, &"", &"", Skills.WHY_SHUT], "opened again without --test-choice: nothing in the slot, key 3 locked")
	check_eq(b.world_collection().chosen(), cells, "the world still has the paladin's judgement")
	b.toggle_collection()
	check_eq([b.hud.choice.visible, b.hud.choice.waits(0), b.hud.choice.waits(1)], [true, 3, 5], "the panel says how far his page is")
	b.choose_skill(Skills.BULWARK)
	check_eq(b.player.skills.choice, &"", "a click on a shut one changes nothing")
	b.close_collection()
	revision = b.world_collection().revision
	for id: StringName in [Skills.BULWARK, Skills.JUDGEMENT, &""]:
		check(not b.keep_choice(b.player, id), "without the flag '%s' is not chosen" % id)
	_step(b, 30)
	slots.append(b.player.skills.choice)
	check(b.world_collection().chosen() == cells and b.world_collection().revision == revision, "the cell and the collection's revision as they were")
	check(b.save_now("test") and WorldSave.load_from(_world_file("chosen")).maps[Config.MAP_SURFACE].collection.chosen() == cells,
		"saved from that run: the paladin's cell is still 2")
	slots.append(b.player.skills.choice)
	_quit(b)
	check_eq(slots, [&"", &"", &""], "and the slot was empty all the while")
	check_eq(WorldSave.load_from(_world_file("chosen")).maps[Config.MAP_SURFACE].collection.chosen(), cells, "after the quit too")
	# With the flag again: the saved choice, not the first of the class.
	var b2: Main = await _open(["--world=chosen", "--character=pal"])
	b2._apply_test_options(flag)
	check_eq([b2.player.skills.choice, Skills.slot_skill(b2.player, Skills.Slot.CHOICE), Skills.refusal(b2.player, Skills.Slot.CHOICE)],
		[Skills.JUDGEMENT, Skills.JUDGEMENT, ""], "opened again with --test-choice: the judgement is in the slot and key 3 plays it")
	# In a session Main itself reads and keeps nothing, flag or not: its host does (tests/test_net_choice.gd).
	b2.net.role = NetSession.Role.HOST
	b2.player.skills.choice = &""
	b2._fill_choice(b2.player)
	check(b2.player.skills.choice == &"" and not b2.keep_choice(b2.player, Skills.BULWARK) and b2.world_collection().chosen_at(paladin) == 2
		and b2.player.skills.choice == &"", "in a session the slot is not filled from the world and nothing is kept")
	# K opens the choice panel there too, and a click asks the host: for the other one, in the light, and only then.
	b2.net.options = CliOptions.new()
	b2.net.host = SessionHost.new(b2.net)
	b2.player.skills.choice = Skills.JUDGEMENT
	b2.net.local_ops.clear()
	b2.toggle_collection()
	check(b2.hud.choice.visible, "K opens the choice panel in a session")
	b2.choose_skill(Skills.BULWARK)
	check(b2.net.local_ops.is_empty(), "no fight here, so no light known: not asked")
	b2.net.host.arenas[b2.current_map] = b2.arenas[b2.current_map]
	b2.choose_skill(Skills.JUDGEMENT)
	check(b2.net.local_ops.is_empty(), "the one it is already: not asked")
	b2.choose_skill(Skills.BULWARK)
	check(b2.net.local_ops.size() == 1 and b2.net.local_ops[0].op == NetProtocol.Op.CHOOSE and b2.net.local_ops[0].slot == 1
		and b2.player.skills.choice == Skills.JUDGEMENT, "the other: the host is asked, and key 3 waits for its word")
	b2.close_collection()
	# The fight shown is the host's here, a client's its mirror's, and only the map on the screen.
	check(b2.arena_here() == b2.net.host.arenas[b2.current_map], "a host's is its session's")
	b2.net.role = NetSession.Role.CLIENT
	b2.net.client = SessionClient.new(b2.net)
	check(b2.arena_here() == null, "a client's: none before the host's word")
	b2.net.client.combat = NetCombat.new()
	b2.net.client.combat.reset(b2.current_map, b2.current_world().data)
	check(b2.arena_here() == b2.net.client.combat.arena and b2.arena_here().casts.mirror, "then its mirror")
	b2.net.client.combat.map = Config.MAP_DUNGEON
	check(b2.arena_here() == null, "not another map's")
	b2.net.client = null
	b2.net.role = NetSession.Role.HOST
	b2.net.host = null
	b2.net.options = null
	# review: what Main asks the host for is a choice the wire has (0 to Collection.CHOICE_MAX). Another number is not sent: past the most
	# it would not decode and the packet it rides in would be refused whole, a negative one would go out as 0.
	b2.net.local_ops.clear()
	for n: int in [-1, Collection.CHOICE_MAX + 1, 255, 256]:
		b2.ask_choice(n)
	check(b2.net.local_ops.is_empty(), "a choice of -1, %d, 255 or 256 is not asked for (%d requests waiting)" % [Collection.CHOICE_MAX + 1, b2.net.local_ops.size()])
	b2.ask_choice(0)
	b2.ask_choice(Collection.CHOICE_MAX)
	var asked: Array[int] = []
	for f: NetProtocol.InputFrame in b2.net.local_ops:
		asked.append(f.slot if f.op == NetProtocol.Op.CHOOSE else -1)
	check_eq(asked, [0, Collection.CHOICE_MAX] as Array[int], "none (0) and the last choice are: a CHOOSE each, the choice in its cell")
	b2.net.local_ops.clear()
	b2.net.role = NetSession.Role.OFFLINE
	b2._fill_choice(b2.player)
	check_eq(b2.player.skills.choice, Skills.JUDGEMENT, "(alone again: from the world)")
	check(not b2.keep_choice(b2.player, Skills.UPHEAVAL) and b2.world_collection().chosen_at(paladin) == 2 and b2.player.skills.choice == Skills.JUDGEMENT,
		"another class's skill is not kept")
	_quit(b2)
	# Another class in the same world: its own cell. One that is the first of its class, chosen in the panel, is kept too.
	var c: Main = await _open(["--world=chosen", "--character=dig", "--class=miner"])
	check_eq([c.player.skills.choice, c.world_collection().chosen_at(miner), c.world_collection().chosen_at(paladin)], [&"", 0, 2],
		"a miner comes to that world: nothing chosen for his class, the paladin's as it was")
	c._apply_test_options(flag)
	check_eq([c.player.skills.choice, c.world_collection().chosen_at(miner)], [Skills.UPHEAVAL, 0], "the flag: the upheaval by itself, his cell still 0")
	c.toggle_collection()
	c.choose_skill(Skills.UPHEAVAL)
	check_eq([c.player.skills.choice, c.world_collection().chosen_at(miner)], [Skills.UPHEAVAL, 1], "chosen in the panel, the same skill is the world's now")
	c.close_collection()
	_quit(c)
	var d: Main = await _open(["--world=chosen", "--character=dig"])
	check_eq([d.player.skills.choice, d.world_collection().chosen_at(miner), d.world_collection().chosen_at(paladin)], [&"", 1, 2],
		"opened again without the flag: nothing in the miner's slot, each class its own cell in the world")
	d._apply_test_options(flag)
	check_eq(d.player.skills.choice, Skills.UPHEAVAL, "with the flag: the miner's upheaval")
	check(d.keep_choice(d.player, Skills.BRIGHT_VEIN) and d.player.skills.choice == Skills.BRIGHT_VEIN and d.world_collection().chosen_at(miner) == 2,
		"the bright vein chosen instead")
	# Back to none, with the flag on: 0 in the world, and the flag puts the first skill of the class into the slot again, in memory only.
	check(d.keep_choice(d.player, &""), "none chosen again")
	check_eq([d.world_collection().chosen_at(miner), d.player.skills.choice, Skills.refusal(d.player, Skills.Slot.CHOICE)], [0, Skills.UPHEAVAL, ""],
		"the world's cell is 0, and with the flag on the first skill of the class is in the slot by itself")
	_quit(d)
	var none: WorldSave.Saved = WorldSave.load_from(_world_file("chosen"))
	check(none.ok() and none.maps[Config.MAP_SURFACE].collection.chosen_at(miner) == 0 and none.maps[Config.MAP_SURFACE].collection.chosen_at(paladin) == 2,
		"saved: the miner's cell 0, the paladin's still 2")
	var e: Main = await _open(["--world=chosen", "--character=pal"])
	e._apply_test_options(flag)
	check_eq(e.player.skills.choice, Skills.JUDGEMENT, "and the paladin, with the flag, finds his judgement there")
	_quit(e)
	# A cell with a number the class has not (a file of a build to come, a hand edit): the file's rule, 0 with its note; with the flag the
	# slot is filled as with none chosen.
	var order: PackedStringArray = []
	var sections: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("chosen")), order)
	var raw: PackedByteArray = SaveWorldTest.map_parts(sections["MAP0"])["raw"]
	var cell: int = SaveWorldTest.collection_at(raw) + 1 + NetProtocol.COLLECTION_CHOSEN_AT + paladin
	check_eq(raw[cell], 2, "setup: the paladin's cell in the file")
	SaveWorldTest._write(_world_file("chosen"), SaveWorldTest._surface_patched(sections, order, cell, Collection.CHOICE_MAX))
	var f: Main = await _open(["--world=chosen", "--character=pal"])
	if check(f.loaded != null and f.player != null, "a world whose paladin chose a third skill, which no class has, opens"):
		check_eq(f.loaded.fitted, PackedStringArray(["surface: 1 chosen skills this game's classes do not have left out"]), "with the file's note")
		check_eq([f.player.skills.choice, f.world_collection().chosen_at(paladin)], [&"", 0], "none chosen: the slot empty, the cell 0")
		f._apply_test_options(flag)
		check_eq([f.player.skills.choice, f.world_collection().chosen_at(paladin)], [Skills.BULWARK, 0], "with the flag: the first of the class, as with none chosen")
	_quit(f)
	# A world older than the cells (a format 6 file has no room for a chosen skill): none chosen, the flag's fill as in a new world, and
	# saved again it is this build's file with every cell 0.
	_quit(await _open(["--world=olden", "--character=pal"]))
	var old_sections: Dictionary[String, PackedByteArray] = SaveWorldTest.as_old(
		SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("olden"))), 6)
	if not check(not old_sections.is_empty(), "setup: the world as a format 6 file held it"):
		return
	SaveWorldTest._write(_world_file("olden"), SaveWorldTest.rebuild(old_sections, WorldSave.TAGS_V6, 6))
	check_eq(FileAccess.get_file_as_bytes(_world_file("olden")).decode_u16(4), 6, "setup: a format 6 file")
	var g: Main = await _open(["--world=olden", "--character=pal"])
	if check(g.loaded != null and g.loaded.ok() and g.player != null, "a format 6 world opens"):
		check(g.player.skills.choice == &"" and g.world_collection().chosen() == Collection.new().chosen()
			and Skills.refusal(g.player, Skills.Slot.CHOICE) == Skills.WHY_LOCKED, "with nothing chosen: key 3 locked")
		g._apply_test_options(flag)
		check_eq([g.player.skills.choice, g.world_collection().chosen_at(paladin)], [Skills.BULWARK, 0], "the flag fills the slot as in a new world")
	_quit(g)
	var lifted: PackedByteArray = FileAccess.get_file_as_bytes(_world_file("olden"))
	var relit: WorldSave.Saved = WorldSave.load_from(_world_file("olden"))
	check(lifted.decode_u16(4) == WorldSave.FORMAT_VERSION and relit.ok() and relit.fitted.is_empty()
		and relit.maps[Config.MAP_SURFACE].collection.chosen() == Collection.new().chosen(), "saved again as this build's file: every cell 0")


## format-29, commit 6: the foes' cells of the world file over a restart of the offline game. What its arenas and its progress hold (the
## elites' rest, a heretic's marks, the third boss's flag, who paid for a call) is written from them and taken back; what nothing here runs
## (the third boss's fight: only a file has it) is handed back as the file had it, and the procession goes on from it. The save's guard (_world_part: never a
## file its own reader would fit) lets every one of them through.
func _check_foes_carried() -> void:
	var a: Main = await _open(["--world=foes", "--character=warden", "--class=paladin"])
	var arena: Arena = a.arenas[Config.MAP_SURFACE]
	var at: Vector2i = a.world.data.altar_rect.position + Vector2i(-9, -9)
	var kinds: Array[StringName] = [HereticSim.PRIEST, HereticSim.ROOT, HereticSim.KNIFE]
	for i: int in kinds.size():
		arena.spawn_heretic(Arena.spawn_feet(at + Vector2i(2 * i, 0)), kinds[i], i < 2)
	var marks: PackedByteArray = [0x01, 0x04, 0x18]  # the priest raised one, the root sank twice, a knife bears a crystal and the torch
	if not check(arena.kinds_on and arena.heretics.size() == 3, "setup: three heretics of the kinds stand on the surface"):
		_quit(a)
		return
	arena.heretics[0].spent = true
	arena.heretics[1].sinks = 2
	arena.heretics[2].bearer = true
	arena.heretics[2].torch = true
	arena.elite_rest = 1234
	var pid: int = arena.heretics[0].id
	var shrines: Array[int] = a.spread.standing_shrines()
	a.world_progress().boss3_defeated = true
	check(a.world_progress().set_paid(WorldProgress.BOSS_SAINT, 0x12) and a.world_progress().set_paid(WorldProgress.BOSS_THIRD, 0x01), "setup: two calls paid for")
	_quit(a)
	var order: PackedStringArray = []
	var first: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("foes")), order)
	var none: Dictionary[String, PackedByteArray] = SaveWorldTest.foes_none()
	if not check(first.has("ARN0") and first.has("PROC") and order == WorldSave.TAGS, "the world was written (the guard let the cells through)"):
		return
	var written: PackedByteArray = []
	for place: int in SaveWorldTest.arena_marks_at(first["ARN0"]):
		written.append(first["ARN0"][place])
	check(written == marks and first["ARN0"].decode_u32(first["ARN0"].size() - 4) == 1234, "the file has the heretics' marks and the elites' rest (%s)" % written)
	check_eq(first["CALL"], PackedByteArray([3, 0, 0, 0x12, 0, 0x01, 0]), "who paid for each call")
	check_eq([first["BOS3"], first["PROC"], first["DGEN"]], [PackedByteArray([1, 0]), none["PROC"], none["DGEN"]],
		"the third boss killed (no fight of its own here), no procession, this game's generator")
	# Only a file has a third boss's fight and a procession: put there by hand, they come back as they were.
	var shrine: int = shrines[0]
	var third: PackedByteArray = [1, 1, 8, 7, 6, 5, 4, 3, 2, 1, 9, 0, 0, 0, 2, 77, 0, 0, 0, 5, 0, 0, 0, 2, 3, 0, 1, 0, 0, 0]
	var walk: PackedByteArray = [1, shrine, pid & 0xFF, (pid >> 8) & 0xFF, 0, 0, 0x60, 0x01, 3, 0]
	var on: PackedByteArray = [1, shrine, pid & 0xFF, (pid >> 8) & 0xFF, 0, 0, 0x63, 0x01, 3, 0]
	var hand: Dictionary[String, PackedByteArray] = first.duplicate()
	hand["BOS3"] = third
	hand["PROC"] = walk
	var night: PackedByteArray = [0, 0, 0, 0]
	night.encode_u32(0, Config.DAY_TICKS + 5)
	hand["TIME"] = night
	SaveWorldTest._write(_world_file("foes"), SaveWorldTest.rebuild(hand, order))
	var b: Main = await _open(["--world=foes", "--character=warden"])
	if not check(b.loaded != null and b.loaded.ok() and b.player != null, "the world with a third boss's fight and a procession opens"):
		_quit(b)
		return
	check_eq(b.loaded.fitted, PackedStringArray(), "with nothing to fit (the spread has the shrine, the surface the priest)")
	check(b.loaded.boss3 != null and b.loaded.boss3.clock == 77 and b.loaded.procession != null and b.loaded.procession.priest == pid
		and b.loaded.procession.prayed == 0x160, "the file's third boss and procession are kept as read")
	var again: Arena = b.arenas[Config.MAP_SURFACE]
	var live: PackedByteArray = []
	for h: HereticSim in again.heretics:
		live.append(WorldSave.heretic_marks(h))
	check(live == marks and again.elite_rest == 1234, "the arena goes on with the marks and the rest (%s, %d)" % [live, again.elite_rest])
	check(b.world_progress().boss3_defeated and b.world_progress().paid == PackedInt32Array([0, 0x12, 0x01]), "the progress with the third boss and the calls")
	_step(b, 3)
	_quit(b)
	var second: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("foes")))
	check_eq([second.get("BOS3"), second.get("PROC"), second.get("CALL"), second.get("DGEN")], [third, on, first["CALL"], none["DGEN"]],
		"quitting wrote the third boss's fight and the calls as the file had them, and the procession three ticks of prayer on")
	var kept: PackedByteArray = []
	var arn: PackedByteArray = second.get("ARN0", PackedByteArray())
	for place: int in SaveWorldTest.arena_marks_at(arn):
		kept.append(arn[place])
	check(kept == marks and arn.size() > 4 and arn.decode_u32(arn.size() - 4) == 1231, "with the marks, and the rest three ticks shorter (%s, %d)" % [
		kept, arn.decode_u32(arn.size() - 4) if arn.size() > 4 else -1])
	var back: WorldSave.Saved = WorldSave.load_from(_world_file("foes"))
	check(back.ok() and back.fitted.is_empty() and back.ticks == 3, "and that file reads exactly, three ticks on")
	await _check_procession_night(PackedByteArray([1, shrine, 0, 0, 0, 0, 0, 0, 0, 0]), pid)


## format-29 (review 6): the file's procession is its night's. Set at dusk, it is alive through that dusk, the night and the dawn, and the
## world written then has it as the file had it; the moment the clock is past its end (a day begins: WorldProgress.day_began, the edge a
## day is counted on) there is none any more, whatever stands on the surface. An edge of the clock, never the hour it is: the dusk is no
## night yet (DayClock.night), and a clock that stands still ends nothing. `walk`: one that has not set out (the elites' rest keeps it), put into
## the world "foes", `pid` a priest there.
func _check_procession_night(walk: PackedByteArray, pid: int) -> void:
	var order: PackedStringArray = []
	var hand: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("foes")), order)
	var dusk: int = Config.DAY_TICKS - Config.DUSK_TICKS
	var cycle: int = DayClock.cycle()
	var time: PackedByteArray = [0, 0, 0, 0]
	time.encode_u32(0, dusk + 5)
	hand["TIME"] = time
	hand["PROC"] = walk
	SaveWorldTest._write(_world_file("foes"), SaveWorldTest.rebuild(hand, order))
	var m: Main = await _open(["--world=foes", "--character=warden"])
	if not check(m.loaded != null and m.loaded.ok() and m.loaded.fitted.is_empty() and m.loaded.procession != null and m.day_clock.ticks == dusk + 5
			and m.day_clock.phase() == DayClock.Phase.DUSK and not m.day_clock.night(), "a world with a procession opens at dusk (no night yet)"):
		_quit(m)
		return
	var none: PackedByteArray = SaveWorldTest.foes_none()["PROC"]
	var proc: Callable = func() -> PackedByteArray: return SaveWorldTest.sections_of(m.capture_world()).get("PROC", PackedByteArray())
	check_eq(proc.call(), walk, "written at once: the procession as the file had it")
	# Every edge of the clock but the last: on in the dusk, the night falls, the dawn comes, the dawn's last tick.
	for row: Array in [[dusk + 5, "on in the dusk"], [Config.DAY_TICKS - 1, "the night falls"], [cycle - Config.DAWN_TICKS - 1, "the dawn comes"],
			[cycle - 2, "the dawn's last tick"]]:
		var from: int = row[0]
		m.day_clock.set_ticks(from)
		_step(m, 1)
		check_eq([m.day_clock.ticks, proc.call()], [from + 1, walk], "%s (tick %d, %s): written, it is the file's procession still" % [row[1],
			m.day_clock.ticks, DayClock.PHASE_NAMES[m.day_clock.phase()]])
	m.day_clock.pinned = true
	_step(m, 2)
	check_eq([m.day_clock.ticks, proc.call()], [cycle - 1, walk], "a clock that stands still on its last tick: nothing ends")
	m.day_clock.pinned = false
	var day: int = m.world_progress().day
	_step(m, 1)
	var arena: Arena = m.arenas[Config.MAP_SURFACE]
	check(m.day_clock.ticks == 0 and m.world_progress().day == day + 1 and arena.heretics.any(func(h: HereticSim) -> bool: return h.id == pid),
		"the clock is past its end: a day begins, and the priest still stands on the surface")
	check_eq(proc.call(), none, "the procession was that night's: none is written from here")
	check(m.loaded.procession == null and arena.heretics.any(func(h: HereticSim) -> bool: return h.torch), "(the torch a heretic carries stays its own)")
	_step(m, 2)
	_quit(m)
	var after: Dictionary[String, PackedByteArray] = SaveWorldTest.sections_of(FileAccess.get_file_as_bytes(_world_file("foes")))
	var kept: PackedByteArray = []
	var arn: PackedByteArray = after.get("ARN0", PackedByteArray())
	for place: int in SaveWorldTest.arena_marks_at(arn):
		kept.append(arn[place])
	var read: WorldSave.Saved = WorldSave.load_from(_world_file("foes"))
	check_eq(after.get("PROC"), none, "quitting wrote no procession")
	check(kept.has(0x18) and read.ok() and read.fitted.is_empty() and read.procession == null,
		"the torch's mark still on its heretic (%s), and that file reads exactly" % kept)


## M13 review: a crash in the very first write of a name leaves only its .tmp (no file, no backup): the name is new again (the .tmp set aside
## as .tmp.broken), not refused for good.
## format-29 (docs/design/format.md "캐릭터 저장 2", the row of commit 3): what a character's file holds beside its bag goes through a run
## and its saves. The recipe kept on the screen ("pinned") is the screen's; the gifts it has had and a later build's keys are the file's
## (Main carries them from save to save; a new one's has the hat's, CharacterSave.give_hat); the hidden hat and a worn piece of another part are
## the inventory's. No key hides a hat, so the file is written by hand.
func _check_character_kept() -> void:
	var a: Main = await _open(["--world=kept", "--character=keeper", "--class=paladin"])
	_step(a, 1)
	_quit(a)
	var path: String = _character_file("keeper")
	var fresh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check_eq([JSON.stringify(fresh.get("worn")), fresh.get("hide_hat"), fresh.get("gifts"), fresh.has("pinned")],
		[JSON.stringify({"hat": null, "gloves": null, "bottom": null, "shoes": null, "cloak": null}), false, ["hat"], false],
		"a new character's file: five parts with nothing on them, the hat shown, no hat owed, nothing kept on the screen")
	var pin: Crafting.Recipe = null
	for r: Crafting.Recipe in Crafting.recipes():
		if pin == null and Crafting.pinnable(r, "paladin") and not r.is_upgrade():
			pin = r
	if not check(pin != null, "setup: a recipe a paladin may keep on the screen"):
		return
	check(not fresh.has("stays"), "nothing said to stay: no word of it in the file")
	var later: Dictionary = {"records": {"leader": [1200, 4294967295]}, "keep": [3, 17]}
	fresh["stays"] = ["stone_a", "an_item_of_later", "planks"]  # the second: one this build has no item for
	fresh["suit"] = {"world": "kept", "map": 0, "x": 60, "y": 50, "at": {"weapon": ["sword_t1", 4], "armor": ["", 9]}}
	fresh["worn"] = {"hat": {"item": "hat_t2", "count": 1, "durability": 31, "rune": 7}}
	fresh["hide_hat"] = true
	fresh["pinned"] = String(pin.id)
	fresh["gifts"] = ["hat", "spring_2"]
	for key: Variant in later:
		fresh[key] = later[key]
	var by_hand: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	by_hand.store_string(JSON.stringify(fresh, "\t", false))
	by_hand.close()
	var b: Main = await _open(["--world=kept", "--character=keeper"])
	_step(b, 1)
	var inv: Inventory = b.player.inventory
	check_eq([b.hud.pinned.id if b.hud.pinned != null else &"", inv.hide_hat, inv.piece(Gear.PART_HAT).durability if inv.piece(Gear.PART_HAT) != null else -1,
		inv.piece(Gear.PART_HAT).rune if inv.piece(Gear.PART_HAT) != null else -1],
		[pin.id, true, 31, 7], "opened: the recipe is on the screen again, the hat hidden, the piece on its part")
	check(b.hud.pin_station == null and b.hud.pin_chests.is_empty() and not b.crafting_open(), "(no panel opened for it: its station is found when one is)")
	check(b.save_now("test"), "a save in play")
	_step(b, 3)
	var mid: CharacterSave.Result = CharacterSave.load_from(path)
	if check(mid.ok() and mid.fitted.is_empty(), "the file it wrote reads with nothing fitted: %s %s" % [mid.error, mid.fitted]):
		check_eq(mid.character.stays, [&"stone_a", &"an_item_of_later", &"planks"] as Array[StringName], "what is to stay in the bag too, a later build's item among it")
		check(mid.character.suit.is_at("kept", 0, Vector2i(60, 50)) and mid.character.suit.slots == ({0: 4, 1: 9} as Dictionary[int, int]) and mid.character.suit.ids[1] == &"", "and the set in the chest")
		check_eq([mid.character.pinned, mid.character.hide_hat, mid.character.gifts, mid.character.kept, mid.character.worn[0].durability if mid.character.worn[0] != null else -1],
			[pin.id, true, PackedStringArray(["hat", "spring_2"]), later, 31], "and holds all of it: the recipe, the hidden hat, the gifts, the later build's keys, the worn hat")
	# The screen lets the recipe go, the hat is shown and taken off: the next file says so, and still carries what is not this build's to change.
	b.hud.pin_saved(null)
	check(b.hud.chest.stays.has(&"planks"), "opened: the panel knows what is to stay")
	b.hud.toggle_stay(&"stone_a")
	check_eq(b.hud.chest.suit.ids, {0: &"sword_t1", 1: &""} as Dictionary[int, StringName], "and which set lies in a chest")
	b.hud.chest.suit.remember("kept", 0, Vector2i(60, 50), 2, &"hat_t1", 3)
	inv.set_hide_hat(false)
	check_eq(Gear.unequip(inv, Gear.PART_HAT), "", "the hat taken off")
	_quit(b)
	var end: CharacterSave.Result = CharacterSave.load_from(path)
	var end_text: String = FileAccess.get_file_as_string(path)
	if check(end.ok() and end.fitted.is_empty(), "quitting wrote a file that reads with nothing fitted: %s %s" % [end.error, end.fitted]):
		check_eq([end.character.pinned, end_text.contains("\"pinned\""), end.character.hide_hat, end.character.worn[0] == null, _held(path, &"hat_t2")],
			[&"", false, false, true, 1], "no recipe kept (no \"pinned\" in the file), the hat shown, nothing on the head, the piece in the bag")
		check_eq([end.character.gifts, end.character.kept], [PackedStringArray(["hat", "spring_2"]), later], "the gifts and the later build's keys as they were")
		check_eq(end.character.stays, [&"an_item_of_later", &"planks"] as Array[StringName], "the stones no longer to stay, the later build's item still")
		check_eq(end.character.suit.slots, {0: 4, 1: 9, 2: 3} as Dictionary[int, int], "the hat put away since is of the set")
		check(end_text.contains("4294967295") and not end_text.contains("4294967295."), "its whole number still whole")
	# A third run that touches nothing: the file's own text again (but its time).
	var c: Main = await _open(["--world=kept", "--character=keeper"])
	_step(c, 1)
	check(c.hud.pinned == null and c.character != null and c.character.gifts.size() == 2, "opened again: nothing on the screen, the gifts known")
	_quit(c)
	check_eq(SaveWorldTest.unsaved(FileAccess.get_file_as_bytes(path)), SaveWorldTest.unsaved(end_text.to_ascii_buffer()), "a run that changes nothing writes the same file")
	_check_stays_read(end_text)


## A "stays" that is wrong is put right with a note, never a refusal; one of the most names writes back as itself; a file of version 1 has none.
func _check_stays_read(text: String) -> void:
	var root: Dictionary = JSON.parse_string(text)
	var many: Array = range(CharacterSave.STAYS_MAX + 2).map(func(i: int) -> String: return "later_%d" % i)
	for row: Array in [["planks", 0, true], [{"planks": 1}, 0, true], [[3, "planks", "Planks", null, ""], 1, true], [["planks", "planks"], 1, false], [[], 0, false],
			[many, CharacterSave.STAYS_MAX, true], [many.slice(2), CharacterSave.STAYS_MAX, false]]:
		root["stays"] = row[0]
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		if check(got.ok(), "stays %s: opened (%s)" % [str(row[0]).left(40), got.error]):
			check_eq([got.character.stays.size(), not got.fitted.is_empty()], [row[1], row[2]], "stays %s: %d kept, %s" % [str(row[0]).left(40), got.character.stays.size(), got.fitted])
			var again: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(got.character))
			check(again.ok() and again.fitted.is_empty() and again.character.stays == got.character.stays and not again.character.kept.has("stays"), "and written back as it was read, nothing to fit")
	root["version"] = 1
	root["stays"] = ["planks"]
	var old: CharacterSave.Result = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
	check(old.ok() and old.character.stays.is_empty() and not old.character.kept.has("stays"), "a file of version 1: not read, not carried (%s)" % old.error)


## A character's file from before the hats (docs/design/gear.md 1): opened it wears one that goes with its armour, that is saved, and a hat thrown
## away since does not come back.
func _check_hat_given() -> void:
	var a: Main = await _open(["--world=given", "--character=old", "--class=miner"])
	_step(a, 1)
	_quit(a)
	var path: String = _character_file("old")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	old["version"] = 1
	for key: String in ["worn", "hide_hat", "gifts"]:
		old.erase(key)
	old["armor"] = {"item": "armor_t2", "count": 1, "durability": 50}
	var before: String = JSON.stringify(old, "\t", false)
	var by_hand: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	by_hand.store_string(before)
	by_hand.close()
	var b: Main = await _open(["--world=given", "--character=old"])
	check_eq(FileAccess.get_file_as_string(path), before, "opened, not saved yet: the file is as it was, so a game cut off here is given the one hat again")
	_step(b, 1)
	var hat: ItemStack = b.player.inventory.piece(Gear.PART_HAT)
	check(hat != null and hat.id == &"hat_t2" and hat.durability == Gear.max_durability(&"hat_t2") and b.player.inventory.armor.durability == 50 and b.player.inventory.has_seen(&"hat_t2"),
		"an old character in silver: the silver hat on, whole, its armour as it was")
	check_eq(Gear.defence(b.player.inventory), 5, "its defence as before")
	_quit(b)
	var mid: CharacterSave.Result = CharacterSave.load_from(path)
	check(mid.ok() and mid.fitted.is_empty() and mid.character.worn[Gear.PART_HAT - 1] != null and mid.character.gifts == PackedStringArray(["hat"]), "saved with it, and that it was given: %s" % mid.error)
	var c: Main = await _open(["--world=given", "--character=old"])
	c.player.inventory.put_on(Gear.PART_HAT, null)
	_quit(c)
	var d: Main = await _open(["--world=given", "--character=old"])
	check(d.player.inventory.piece(Gear.PART_HAT) == null and d.player.inventory.armor != null, "thrown away: not given again")
	# One a build with the wider file saved before there were hats (format 2, "gifts" there and empty): given one too, once.
	var newer: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var on: Dictionary = newer["worn"]
	check_eq([newer["version"], newer["gifts"], on.get("hat")], [float(CharacterSave.VERSION), ["hat"], null], "the file now: no hat on")
	newer["gifts"] = []
	_quit(d)
	by_hand = FileAccess.open(path, FileAccess.WRITE)
	by_hand.store_string(JSON.stringify(newer, "\t", false))
	by_hand.close()
	d = await _open(["--world=given", "--character=old"])
	hat = d.player.inventory.piece(Gear.PART_HAT)
	check(hat != null and hat.id == &"hat_t2" and Gear.defence(d.player.inventory) == 5, "a format 2 file with no gift had: the hat of its armour, its defence as before")
	_quit(d)
	check_eq(CharacterSave.load_from(path).character.gifts, PackedStringArray(["hat"]), "and written down")
	d = await _open(["--world=given", "--character=old"])
	# A guest's new character has no file till the host's kit is there: what is written then owes no hat either.
	d.character = null
	var part: SaveStore.Part = d._character_part("test")
	check(part != null and d.character.gifts == PackedStringArray(["hat"]), "a character first written in a session: no hat owed")
	_quit(d)


func _check_cut_write() -> void:
	var path: String = _world_file("cutw")
	SaveWorldTest._write(path + SaveStore.TMP_EXT, "EVSW cut off".to_ascii_buffer())
	var cpath: String = _character_file("cutc")
	SaveWorldTest._write(cpath + SaveStore.TMP_EXT, "{\"format\": \"evensong-char".to_ascii_buffer())
	var m: Main = await _open(["--world=cutw", "--character=cutc", "--class=miner"])
	check(m.player != null and m.loaded == null and m.character != null, "a lone cut-off .tmp: the world and the character are made new")
	check(WorldSave.load_from(path).ok() and FileAccess.file_exists(path + SaveStore.TMP_EXT + SaveStore.BROKEN_EXT),
		"the world was written, the cut-off write kept as .tmp.broken")
	check(CharacterSave.load_from(cpath).ok() and FileAccess.file_exists(cpath + SaveStore.TMP_EXT + SaveStore.BROKEN_EXT),
		"so was the character")
	check(not SaveStore.new(_dir).world_names().has("cutw.evw.tmp"), "the set-aside file is no save of its own")
	_quit(m)
	# Beside a file or a backup a broken .tmp changes nothing (the M13a reading order).
	SaveWorldTest._write(path + SaveStore.TMP_EXT, "junk".to_ascii_buffer())
	var again: Main = await _open(["--world=cutw"])
	check(again.loaded != null and again.loaded.path == path, "with its file there the junk .tmp is passed over")
	check(again.hud._note_texts.is_empty(), "with nothing to say about it")
	_quit(again)
	# A broken file: its backup opens, the player is told, and the next save keeps the broken one aside.
	var junk: PackedByteArray = FileAccess.get_file_as_bytes(path).slice(0, 500)
	SaveWorldTest._write(path, junk)
	var older: Main = await _open(["--world=cutw"])
	check(older.loaded != null and older.loaded.path == path + SaveStore.BAK_EXT and older.hud._note_texts.size() == 1, "the backup opened, with a note")
	_quit(older)
	check(WorldSave.load_from(path).path == path and FileAccess.get_file_as_bytes(path + SaveStore.BROKEN_EXT) == junk, "saved again, the broken file kept as .broken")


## M13 review (Config.LEAVE_WHILE_DOWN_DIES, ● gameplay-design §2.6): a player who closes the window while down dies (Main._saved_out, what
## request_close runs before it quits): the bag lies in the world, the gear wears, and the files written on the way out hold that. One who
## could not be saved, and so is still in the game, does not.
func _check_down_quit() -> void:
	var m: Main = await _open(["--world=downw", "--character=downc", "--class=paladin"])
	var p: Player = m.player
	p.inventory.add(&"stone_a", 10)
	var weapon_slot: int = Config.START_WEAPON_SLOT
	p.inventory.slots[weapon_slot] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)  # the basic sword it starts with cannot wear
	p.inventory.select(weapon_slot)
	p.sim_position = m.world.spawn_point(0) + Vector2(0, 90)
	check(not m.die_if_down(), "up: nothing happens")
	p.take_hit(Config.PLAYER_HP_MAX * 4)
	check_eq(p.vitals.life, Vitals.Life.DOWN, "the player is down")
	SaveWorldTest._write((_world_file("downw") + SaveStore.TMP_EXT).path_join("x"), PackedByteArray([1]))
	check(not m._saved_out(Callable()) and p.vitals.life == Vitals.Life.DOWN and m.deaths == 0, "it cannot be saved: asked, and still down, not dead")
	m.pause_menu.close()
	SaveWorldTest._remove_dir(_world_file("downw") + SaveStore.TMP_EXT)
	check(m._saved_out(Callable()) and p.vitals.life == Vitals.Life.DEAD, "closing the window while down: it dies")
	m.get_tree().paused = false
	check_eq(m.world.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG), 1, "its bag lies in the world")
	var bag_at: Vector2i = m._bag_cell
	check(p.inventory.count_of(&"stone_a") < 10 and m.deaths == 1, "the bag took part of what it held")
	var worn: ItemStack = p.inventory.stack_at(weapon_slot)
	check_eq(Gear.describe(worn), "sword_t1 96/120", "its gear wore")
	var held: int = p.inventory.count_of(&"stone_a")
	_quit(m)
	var c: CharacterSave.Result = CharacterSave.load_from(_character_file("downc"))
	var w: WorldSave.Saved = WorldSave.load_from(_world_file("downw"))
	var kept: int = 0
	if c.ok():
		for st: ItemStack in c.character.stacks:
			kept += st.count if st != null and st.id == &"stone_a" else 0
	check(c.ok() and kept == held, "the character file holds what the death left (%d)" % kept)
	check(w.ok() and w.maps[Config.MAP_SURFACE].count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG) == 1 and w.deaths == 1,
		"the world file holds the bag and the death")
	# playtest2 menus-1b: where that bag fell goes with the character, is named once after each load into that world, and leaves the file when it is taken.
	check(c.ok() and c.character.bag_world == "downw" and c.character.bag_map == Config.MAP_SURFACE and c.character.bag_cell == bag_at,
		"the character file keeps where its bag fell (%s %d %s)" % [c.character.bag_world, c.character.bag_map, c.character.bag_cell] if c.ok() else "")
	var back: Main = await _open(["--world=downw", "--character=downc", "--class=paladin"])
	_step(back, 1)
	var said: String = Main.bag_words(back.player.sim_position, Config.MAP_SURFACE, bag_at)
	check(back.hud._note_texts.has(said), "loaded again: the bag's note (%s)" % [back.hud._note_texts])
	_step(back, 5)
	check_eq(back.hud._note_texts.count(said), 1, "once")
	var kept_at: Callable = func() -> Array:
		back.save_now("key")
		var now: CharacterSave.Result = CharacterSave.load_from(_character_file("downc"))
		return [now.character.bag_world, now.character.bag_map, now.character.bag_cell] if now.ok() else []
	check_eq(kept_at.call(), ["downw", Config.MAP_SURFACE, bag_at], "named, and it lies there still: kept for the next time")
	back.world.apply_edits(WorldItems.open_bag(back.world.data, back.player.inventory, bag_at).edits)
	check_eq(kept_at.call(), ["", -1, Vector2i.ZERO], "taken up: gone from the file")
	back.player.take_hit(Config.PLAYER_HP_MAX * 4)
	check(back.die_if_down() and back._bag_map == Config.MAP_SURFACE, "another death")
	bag_at = back._bag_cell
	back._on_respawn_due(back.player)
	check(back.player.vitals.alive() and back._bag_map == -1, "up again at the altar, told where it lies")
	check_eq(kept_at.call(), ["downw", Config.MAP_SURFACE, bag_at], "and that one is kept too")
	_quit(back)
	# Another world says nothing of it and keeps it; and where it lies no more (somebody took it while he was away) it is not said.
	var bag_note: Callable = func(main: Main) -> bool:
		return " / ".join(main.hud._note_texts).contains(Main.bag_words(Vector2.ZERO, Config.MAP_DUNGEON, bag_at).get_slice(" · ", 0))
	var other: Main = await _open(["--world=downo", "--character=downc", "--class=paladin"])
	other.save_now("key")
	_quit(other)
	other = await _open(["--world=downo", "--character=downc", "--class=paladin"])
	other.world.data.set_value(WorldData.Layer.PLACEABLE, bag_at, WorldData.PLACEABLE_BAG)  # somebody else's, on that very tile
	_step(other, 2)
	check_eq(bag_note.call(other), false, "another world: not a word of it")
	other.save_now("key")
	_quit(other)
	var home: Main = await _open(["--world=downw", "--character=downc", "--class=paladin"])
	_step(home, 2)
	check_eq(bag_note.call(home), true, "home again: told")
	home.world.apply_edits(WorldItems.open_bag(home.world.data, Inventory.new(), bag_at).edits)
	home.character.bag_world = "downw"
	home.character.bag_map = Config.MAP_SURFACE
	home.character.bag_cell = bag_at
	home.hud._note_texts.clear()
	home.hud._note_until.clear()
	home._take_loaded_bag()
	home._note_loaded_bag()
	check_eq(bag_note.call(home), false, "taken by another: not told")
	_quit(home)
	# loop 12-24: the same for a host that closes its room while down.
	var room: String = "--host=%d" % Runner.free_port(Runner.port_first, Runner.port_last)
	var flags: Array = [room, "--world=downh", "--character=downhc", "--class=paladin", "--test-no-spawns"]
	var h: Main = await _open(flags)
	if check(h.player != null and h.net != null and h.net.role == NetSession.Role.HOST, "a room is open"):
		h.player.inventory.add(&"stone_a", 10)
		h.player.sim_position = h.world.spawn_point(0) + Vector2(0, 90)
		h.player.take_hit(Config.PLAYER_HP_MAX * 4)
		check(h._saved_out(Callable()) and h.player.vitals.life == Vitals.Life.DEAD, "the host leaves while down: it dies")
		h.get_tree().paused = false
		var fell: Vector2i = h._bag_cell
		_quit(h)
		var hc: CharacterSave.Result = CharacterSave.load_from(_character_file("downhc"))
		check(hc.ok() and hc.character.bag_world == "downh" and hc.character.bag_cell == fell, "its file keeps where the bag fell")
		var again: Main = await _open(flags)
		if not check(again.player != null and again.net.role == NetSession.Role.HOST, "the room opens again"):
			return
		check(again.net.collection_grew.is_connected(again._note_entry), "a session's new collection entries reach the notes")
		_step(again, 2)
		check_eq(again.hud._note_texts.count(Main.bag_words(again.player.sim_position, Config.MAP_SURFACE, fell)), 1, "hosted again: told once")
		again.save_now("key")
		var told: CharacterSave.Result = CharacterSave.load_from(_character_file("downhc"))
		check(told.ok() and told.character.bag_cell == fell, "and kept: it lies there still")
		_quit(again)
	# The field is optional and checked: none in an old file, a bad one dropped (never a refusal: it is only a note).
	var sheet: CharacterSave.Sheet = CharacterSave.from_inventory("x", "paladin", Inventory.new())
	check_eq(CharacterSave.read(CharacterSave.encode(sheet)).character.bag_map, -1, "no bag: none written, none read")
	sheet.bag_world = "downw"
	sheet.bag_map = Config.MAP_DUNGEON
	sheet.bag_cell = Vector2i(7, 9)
	var round: CharacterSave.Sheet = CharacterSave.read(CharacterSave.encode(sheet)).character
	check(round.bag_world == "downw" and round.bag_map == Config.MAP_DUNGEON and round.bag_cell == Vector2i(7, 9), "a bag: written and read")
	var bad: String = CharacterSave.encode(sheet).get_string_from_ascii().replace("\"downw\"", "\"../up\"")
	var bad_r: CharacterSave.Result = CharacterSave.read(bad.to_ascii_buffer())
	check(bad_r.ok() and bad_r.character.bag_map == -1, "a bad world name: read, the bag dropped")
	# A world no file keeps (a client that lost its host and went on alone; here a character opened without a world): no death on leaving, or
	# half of what it carried would lie in a bag that is in no file.
	var alone: Main = await _open(["--character=lostc", "--class=paladin"])
	alone.player.inventory.add(&"stone_a", 10)
	alone.player.sim_position = alone.world.spawn_point(0) + Vector2(0, 90)
	alone.player.take_hit(Config.PLAYER_HP_MAX * 4)
	check_eq(alone.player.vitals.life, Vitals.Life.DOWN, "down in a world no file keeps")
	check(not alone.die_if_down(), "leaving there is no death")
	_quit(alone)
	check_eq(_held(_character_file("lostc"), &"stone_a"), 10, "and the character file keeps all it carried")
