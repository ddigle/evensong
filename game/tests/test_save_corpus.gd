extends "res://tests/base_test.gd"
## Save corpus (tests/fixtures/saves/<format version>/, README there; made by tools/save-corpus with the build of the commit that shipped
## each world format, and the character file before and after its colours): the human keeps worlds and characters between builds. Each
## world and character, copied into a fresh save folder, opens in this build through main.tscn and gives back what the build that wrote
## it saw (<commit>_expect.json, save_corpus_state.gd: the inventory, armour and selected slot, what it has held, the class and colours,
## every touched tile (built walls, door, floor pieces, lantern, chest and workbench, fields, chopped trees, purified ground, mined and
## cracked dungeon walls, the altar's old and new place), the chest's items, the drops and the death bag, the fields' growth and water,
## the trees' axe hits and regrowth, the altar's tier and place, the bosses and their pillars, the heretics, the spread's sources and
## their random states (as the file has them), the clock, the deaths). It reads with only the fit notes its expect lists ("fitted":
## {"world": [...], "character": [...]}, none when absent): a tuned 임시값 that cuts an old file's value is written there with the cut
## value (README). Then saved again by this build (that reads with nothing fitted) and opened again it is the same (every map's content
## hash, the whole description, the random states). The corpus has a world of every format this build reads and a character of its
## version.

const State := preload("res://tests/save_corpus_state.gd")
const SaveWorldTest := preload("res://tests/test_save_world.gd")
const ROOT: String = "res://tests/fixtures/saves"
const NAME: String = "corpus"
## The world format that brought the second dungeon (world_save.gd, R75): a file before it gets the second entrance, one more spread
## source, when it opens.
const DUNGEON2_FORMAT: int = 4
## format-29: the world format that brought the wider cells (docs/design/format.md): a file before it opens with none of them set
## (NO_WIDER_CELLS: what save_corpus_state.gd says of a game without them).
const WIDER_FORMAT: int = 7
const NO_WIDER_CELLS: Dictionary = {"marked": [], "hide_hat": false, "worn": [], "pinned": "", "gifts": [], "kept": {}, "boss3_defeated": false,
	"paid": [0, 0, 0], "bought": [], "tales": [], "marks": 0, "road": 0, "served_unknown": "[]", "counts": [],
	"chosen": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "boss3": [], "procession": []}
## A character from before the hats is given one as it opens (CharacterSave.give_hat). Every committed one of them wears the iron armour.
const HAT_GIVEN: Dictionary = {"worn": [[0, "hat_t1", 1, 0, 100]], "gifts": ["hat"]}

var _dir: String = ""


## A fixture's files: its expect (as JSON gives it back), the world's bytes and the character's.
class Fixture:
	extends RefCounted
	var want: Dictionary = {}
	var world: PackedByteArray = PackedByteArray()
	var character: PackedByteArray = PackedByteArray()


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_save_corpus_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_check_comparisons()
	var versions: Array[int] = []
	var characters: Array[int] = []
	var last: String = ""
	var last_version: int = 0
	for v: String in DirAccess.get_directories_at(ROOT):
		if not v.is_valid_int():
			continue
		var tags: PackedStringArray = []
		for f: String in DirAccess.get_files_at(ROOT.path_join(v)):
			if f.ends_with("_expect.json"):
				tags.append(f.trim_suffix("_expect.json"))
		tags.sort()
		for tag: String in tags:
			var base: String = ROOT.path_join(v).path_join(tag)
			var fixture: Fixture = _fixture(base)
			var problems: PackedStringArray = await _problems("%s/%s" % [v, tag], v.to_int(), fixture.want, fixture.world,
				fixture.character)
			check(problems.is_empty(), "%s/%s opens as the build that wrote it saw it, and again after this build saved it:\n\t%s"
				% [v, tag, "\n\t".join(problems)])
			var sheet: Dictionary = JSON.parse_string(fixture.character.get_string_from_utf8())
			var character_version: float = sheet.get("version", 0.0)
			characters.append(roundi(character_version))
			last = base
			last_version = v.to_int()
		if not tags.is_empty():
			versions.append(v.to_int())
	for want: int in range(WorldSave.FORMAT_VERSION_MIN, WorldSave.FORMAT_VERSION + 1):
		check(versions.has(want), "the corpus has a world of format %d (a new format adds its folder: tools/save-corpus)" % want)
	check(characters.has(CharacterSave.VERSION),
		"the corpus has a character of version %d (a new version adds a fixture: tools/save-corpus)" % CharacterSave.VERSION)
	if not last.is_empty():
		await _check_fit_listed(last_version, last)
	SaveWorldTest._remove_dir(_dir)
	return failures


## What fixture `what` (world format `version`; `want` its expect, the files as bytes) does not give back, a line each: its files read as
## they are (only the fit notes `want` lists), open through Main as the build that wrote them saw them (the spread's random states as the
## file has them), and survive this build's own save (which reads with nothing fitted).
func _problems(what: String, version: int, want: Dictionary, world_bytes: PackedByteArray, character_bytes: PackedByteArray) \
		-> PackedStringArray:
	var out: PackedStringArray = []
	if world_bytes.decode_u16(4) != version:
		out.append("the world file is of format %d, not %d" % [world_bytes.decode_u16(4), version])
	var s: WorldSave.Saved = WorldSave.read(world_bytes)
	var c: CharacterSave.Result = CharacterSave.read(character_bytes)
	if not s.ok() or not c.ok():
		out.append("the world and the character read: %s %s" % [s.error, c.error])
		return out
	var fitted: Dictionary = want.get("fitted", {})
	var world_listed: Array = fitted.get("world", [])
	var character_listed: Array = fitted.get("character", [])
	out.append_array(fit_problems("the world", world_listed, s.fitted))
	out.append_array(fit_problems("the character", character_listed, c.fitted))
	var dir: String = _dir.path_join(what.replace("/", "_"))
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
	if a.loaded == null or a.player == null:
		_quit(a)
		out.append("this build does not open the world and the character")
		return out
	var first: Dictionary = State.describe(a, cells)
	if version < WIDER_FORMAT:
		var none_set: Dictionary = NO_WIDER_CELLS.merged(HAT_GIVEN, true)
		for line0: String in State.differences(none_set, first):
			out.append("a file from before the wider cells (format-29) opens with none set but the hat it is given: " + line0)
		var had: Array = want["seen"]
		had.append("hat_t1")
		had.sort()
	var grow: Dictionary = {"/spread/sources": 1} if version < DUNGEON2_FORMAT else {}
	for line: String in State.differences(want, first, "", PackedStringArray(["/made", "/fitted"]), grow):
		out.append("keeps " + line)
	var states: Dictionary = _spread_states(a)
	if s.spread != null:
		for r: WorldSave.SpreadSourceRecord in s.spread.sources:
			var key: String = _source_key(r.kind, r.cell)
			if not states.has(key) or states[key] != r.rng_state:
				out.append("spread source %s's random state: want %d, got %s" % [key, r.rng_state, str(states.get(key))])
	var hashes: Dictionary = _hashes(a)
	_quit(a)
	var again: PackedByteArray = FileAccess.get_file_as_bytes(store.world_path(NAME))
	var s2: WorldSave.Saved = WorldSave.read(again)
	if again.decode_u16(4) != WorldSave.FORMAT_VERSION or not s2.ok() or not s2.fitted.is_empty():
		out.append("saved again it is this build's format %d, read with nothing fitted: format %d %s %s"
			% [WorldSave.FORMAT_VERSION, again.decode_u16(4), s2.error, " ".join(s2.fitted)])
	var character_again: PackedByteArray = FileAccess.get_file_as_bytes(store.character_path(NAME))
	var c2: CharacterSave.Result = CharacterSave.read(character_again)
	if not c2.ok() or not c2.fitted.is_empty():
		out.append("the character saved again reads with nothing fitted: %s %s" % [c2.error, " ".join(c2.fitted)])
	var sheet_again: Dictionary = {}
	var parsed: Variant = JSON.parse_string(character_again.get_string_from_utf8())
	if typeof(parsed) == TYPE_DICTIONARY:
		sheet_again = parsed
	var sheet_version: float = sheet_again.get("version", 0.0)
	if roundi(sheet_version) != CharacterSave.VERSION:
		out.append("the character saved again is this build's version %d: version %d" % [CharacterSave.VERSION, roundi(sheet_version)])
	# Saved by this build and opened again: the same.
	var b: Main = await _open(dir)
	if b.loaded == null or b.player == null:
		_quit(b)
		out.append("it does not open again after this build saved it")
		return out
	for line2: String in State.differences(first, State.describe(b, cells)):
		out.append("after saving again: " + line2)
	var hashes2: Dictionary = _hashes(b)
	if hashes2 != hashes:
		out.append("every map's content hash after saving again: %s, was %s" % [hashes2, hashes])
	var states2: Dictionary = _spread_states(b)
	if states2 != states:
		out.append("the spread's random states after saving again: %s, was %s" % [states2, states])
	_quit(b)
	# format-29: this build's second save of it is its first, byte for byte (the world's sections, but for the time it was saved; the character's
	# text, but for that line).
	var third: PackedByteArray = FileAccess.get_file_as_bytes(store.world_path(NAME))
	var changed: PackedStringArray = SaveWorldTest.differing(third, again)
	if not changed.is_empty():
		out.append("saved a second time by this build the world file differs in %s" % ", ".join(changed))
	if SaveWorldTest.unsaved(FileAccess.get_file_as_bytes(store.character_path(NAME))) != SaveWorldTest.unsaved(character_again):
		out.append("saved a second time by this build the character file differs")
	return out


## The fit notes a read gave (`got`) against those its expect lists (`listed`, JSON text), a line for each one not listed and each listed
## one not given (stale: the 임시값 went back, so the expect's cut value is stale too).
static func fit_problems(what: String, listed: Array, got: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for note: String in got:
		if not listed.has(note):
			out.append("%s reads with \"%s\", which its expect's fitted does not list" % [what, note])
	for v: Variant in listed:
		if not got.has(str(v)):
			out.append("%s: its expect's fitted lists \"%s\", which the read did not give" % [what, str(v)])
	return out


## The two comparisons the fixtures lean on, on made-up values: fit notes against the listed ones, and a list a later build grows.
func _check_comparisons() -> void:
	check_eq(fit_problems("w", [], PackedStringArray(["a"])).size(), 1, "a fit note the expect does not list is a problem")
	check(fit_problems("w", ["a"], PackedStringArray(["a"])).is_empty(), "a listed fit note is not")
	check_eq(fit_problems("w", ["a", "b"], PackedStringArray(["a"])).size(), 1, "a listed note the read does not give is (stale)")
	var want: Dictionary = {"l": [1, 2]}
	var none: PackedStringArray = PackedStringArray()
	var one: Dictionary = {"/l": 1}
	check(State.differences(want, {"l": [1, 2]}).is_empty(), "the same list: no difference")
	check_eq(State.differences(want, {"l": [1, 2, 3]}).size(), 1, "one more where nothing may grow: a difference")
	check(State.differences(want, {"l": [1, 2, 3]}, "", none, one).is_empty(), "one more where the test lets it grow by one: none")
	check_eq(State.differences(want, {"l": [1, 2, 3, 4]}, "", none, one).size(), 1, "two more where it grows by one: a difference")
	check_eq(State.differences(want, {"l": [1, 2]}, "", none, one).size(), 1, "none more where it grows by one: a difference")
	check_eq(State.differences(want, {"l": [1, 9, 3]}, "", none, one).size(), 1, "what the file's build saw stays the start")


## #179 review: a tuned 임시값 that cuts an old file's value (here the character's money, past its stack, in fixture `base` of world format
## `version`) is written into the fixture's expect (README): the note under "fitted" and the cut value. Not written: the note and the
## value are each a problem (the values are still compared); written: none.
func _check_fit_listed(version: int, base: String) -> void:
	var fixture: Fixture = _fixture(base)
	var sheet: Dictionary = JSON.parse_string(fixture.character.get_string_from_utf8())
	var full: int = ItemDB.get_def(&"money").stack_max
	var found: bool = false
	var slots: Array = sheet["slots"]
	for st: Variant in slots:
		if typeof(st) == TYPE_DICTIONARY:
			var d: Dictionary = st
			if d.get("item") == "money":
				d["count"] = full + 1
				found = true
	if not check(found, "the last fixture's character has money"):
		return
	var bytes: PackedByteArray = JSON.stringify(sheet, "\t").to_utf8_buffer()
	var before: PackedStringArray = CharacterSave.read(fixture.character).fitted  # what the expect may list already (a tuning before)
	var notes: PackedStringArray = []
	for n: String in CharacterSave.read(bytes).fitted:
		if not before.has(n):
			notes.append(n)
	if not check(notes.size() == 1, "money past its stack is one more fit note: %s" % " | ".join(notes)):
		return
	var want: Dictionary = fixture.want
	var plain: PackedStringArray = await _problems("fit_plain", version, want, fixture.world, bytes)
	var text: String = "\n".join(plain)
	check(plain.size() == 2 and text.contains(notes[0]) and text.contains("/slots/") and text.contains("got %d" % full),
		"its expect does not list it: the note and the cut money are the problems:\n\t%s" % "\n\t".join(plain))
	var fitted: Dictionary = want.get("fitted", {})
	var listed_before: Array = fitted.get("character", [])
	fitted["character"] = listed_before + [notes[0]]
	want["fitted"] = fitted
	var rows: Array = want["slots"]
	for row: Array in rows:
		if row[1] == "money":
			row[2] = full
	var listed: PackedStringArray = await _problems("fit_listed", version, want, fixture.world, bytes)
	check(listed.is_empty(), "the note and the cut money in its expect: it opens as written:\n\t%s" % "\n\t".join(listed))


## The fixture's files at `base` (<folder>/<commit>).
static func _fixture(base: String) -> Fixture:
	var f: Fixture = Fixture.new()
	f.want = JSON.parse_string(FileAccess.get_file_as_string(base + "_expect.json"))
	f.world = FileAccess.get_file_as_bytes(base + "_world.evw")
	f.character = FileAccess.get_file_as_bytes(base + "_character.json")
	return f


## Each spread source's random state in `main` by _source_key (none without a spread).
static func _spread_states(main: Main) -> Dictionary:
	var out: Dictionary = {}
	if main.spread != null:
		for src: CorruptionSpread.Source in main.spread.sources:
			out[_source_key(src.kind, src.rect.position)] = src.rng.state
	return out


static func _source_key(kind: int, cell: Vector2i) -> String:
	return "%d@%d,%d" % [kind, cell.x, cell.y]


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
