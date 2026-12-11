extends "res://tests/base_test.gd"
## Save corpus (tests/fixtures/saves/<format version>/, README there; made by tools/save-corpus with the build of the commit that shipped
## each world format, and the character file before and after its colours): the human keeps worlds and characters between builds. Each
## world and character, copied into a fresh save folder, opens in this build through main.tscn and gives back what the build that wrote
## it saw (<commit>_expect.json, save_corpus_state.gd: the inventory, armour and selected slot, what it has held, the class and colours,
## every touched tile (built walls, door, floor pieces, lantern, chest and workbench, fields, chopped trees, purified ground, mined and
## cracked dungeon walls, the altar's old and new place), the chest's items, the drops and the death bag, the fields' growth and water,
## the trees' axe hits and regrowth, the altar's tier and place, the bosses and their pillars, the heretics, the spread's sources, the
## clock, the deaths), reading with nothing fitted; then saved again by this build and opened again it is the same (every map's content
## hash and the whole description).

const State := preload("res://tests/save_corpus_state.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const ROOT: String = "res://tests/fixtures/saves"
const NAME: String = "corpus"

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_save_corpus_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var versions: Array[int] = []
	var dirs: PackedStringArray = DirAccess.get_directories_at(ROOT)
	for v: String in dirs:
		if not v.is_valid_int():
			continue
		var tags: PackedStringArray = []
		for f: String in DirAccess.get_files_at(ROOT.path_join(v)):
			if f.ends_with("_expect.json"):
				tags.append(f.trim_suffix("_expect.json"))
		tags.sort()
		for tag: String in tags:
			await _check_fixture(v.to_int(), tag)
		if not tags.is_empty():
			versions.append(v.to_int())
	for want: int in range(WorldSave.FORMAT_VERSION_MIN, WorldSave.FORMAT_VERSION + 1):
		check(versions.has(want), "the corpus has a world of format %d (a new format adds its folder: tools/save-corpus)" % want)
	SaveWorldTest._remove_dir(_dir)
	return failures


## One fixture: its files read as they are, open through Main as the build that wrote them saw them, and survive this build's own save.
func _check_fixture(version: int, tag: String) -> void:
	var base: String = ROOT.path_join(str(version)).path_join(tag)
	var what: String = "%d/%s" % [version, tag]
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "_expect.json"))
	var world_bytes: PackedByteArray = FileAccess.get_file_as_bytes(base + "_world.evw")
	var character_bytes: PackedByteArray = FileAccess.get_file_as_bytes(base + "_character.json")
	check_eq(world_bytes.decode_u16(4), version, "%s: the world file is of format %d" % [what, version])
	var s: WorldSave.Saved = WorldSave.read(world_bytes)
	if not check(s.ok() and s.fitted.is_empty(), "%s: the world reads, nothing fitted: %s %s" % [what, s.error, " ".join(s.fitted)]):
		return
	var c: CharacterSave.Result = CharacterSave.read(character_bytes)
	if not check(c.ok() and c.fitted.is_empty(), "%s: the character reads, nothing fitted: %s %s" % [what, c.error, " ".join(c.fitted)]):
		return
	var dir: String = _dir.path_join(tag)
	SaveWorldTest._remove_dir(dir)
	var store: SaveStore = SaveStore.new(dir)
	SaveWorldTest._write(store.world_path(NAME), world_bytes)
	SaveWorldTest._write(store.character_path(NAME), character_bytes)
	var cells: Array = []
	var maps: Dictionary = want["maps"]
	for m: String in maps:
		var map_want: Dictionary = maps[m]
		var rows: Array = map_want["cells"]
		for row: Array in rows:
			var x: float = row[0]
			var y: float = row[1]
			cells.append([m.to_int(), roundi(x), roundi(y)])
	# Opened by this build: what the build that wrote it saw.
	var a: Main = await _open(dir)
	if not check(a.loaded != null and a.player != null, "%s: this build opens the world and the character" % what):
		_quit(a)
		return
	var first: Dictionary = State.describe(a, cells)
	for line: String in State.differences(want, first, "", PackedStringArray(["/made"])):
		check(false, "%s keeps %s" % [what, line])
	var hashes: Dictionary = _hashes(a)
	_quit(a)
	var again: PackedByteArray = FileAccess.get_file_as_bytes(store.world_path(NAME))
	check_eq(again.decode_u16(4), WorldSave.FORMAT_VERSION, "%s: saved again in this build's format" % what)
	# Saved by this build and opened again: the same.
	var b: Main = await _open(dir)
	if not check(b.loaded != null and b.player != null, "%s: opens again after this build saved it" % what):
		_quit(b)
		return
	var second: Dictionary = State.describe(b, cells)
	for line2: String in State.differences(first, second):
		check(false, "%s after saving again: %s" % [what, line2])
	check_eq(_hashes(b), hashes, "%s: every map's content hash after saving again" % what)
	_quit(b)


## The content hash of every map of `main` (by map id).
static func _hashes(main: Main) -> Dictionary:
	var out: Dictionary = {}
	for m: int in main.worlds:
		out[m] = main.worlds[m].data.content_hash()
	return out


## A Main (main.tscn) opening the corpus world and character in save folder `dir`, stepped only by hand (test_save_main's way).
func _open(dir: String) -> Main:
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=" + NAME, "--character=" + NAME]))
	check(o.errors.is_empty(), "the flags parse: %s" % ", ".join(o.errors))
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = o
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	if main.player != null:
		main.player.local_input = false
	return main


## Quits `main` the way the game does (it leaves the tree: _exit_tree writes both files) and frees it.
func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()
