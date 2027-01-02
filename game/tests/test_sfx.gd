extends "res://tests/base_test.gd"
## 2-3 sound round 2 (● game-concept §13 R59; view only): the table (every event has files, each measured, its gain never past the peak; every
## file used and named in the licence file; every event asked for in the code is in the table and the other way round), the voices (one
## moment is one sound, an event's share, who gives way), the world's edits, each kind's warning and act, a priest's shield, the healing
## zones, the arrows (a client's too), both bosses, the actions, the bag, and in main.tscn the prayer, the altar, nightfall, travel and
## refusals. What it sounds like is the person's to judge (--sfx-tour).

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const B := preload("res://tests/test_boss.gd")
const B2 := preload("res://tests/test_boss2.gd")
const T := preload("res://tests/test_tall.gd")
const TICK: float = 1.0 / 60.0
## The folders whose scripts ask for sounds.
const CODE: PackedStringArray = ["res://view3d", "res://actors", "res://combat", "res://core", "res://items", "res://net", "res://ui", "res://world"]

var _nodes: Array[Node] = []
var _sfx: Sfx = null


func run() -> Array[String]:
	_check_table()
	_check_files()
	_check_names()
	_check_silent()
	_sfx = Sfx.new()
	add_node(_sfx)
	_check_closed()
	_check_voices()
	_check_settle()
	_check_edits()
	_check_purify()
	_check_actions()
	_check_shown()
	_check_strokes()
	_check_at_once()
	_check_bag()
	_check_kinds()
	_check_pack()
	_check_held()
	_check_shield()
	_check_refused()
	_check_skills()
	_check_zones()
	_check_arrows()
	_check_leader()
	_check_saint()
	await _check_tour()
	_put_back()
	_sfx.get_parent().remove_child(_sfx)
	_sfx.free()
	await _check_main()
	await _check_exit()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## soak-1211: a game that quits while sounds play leaves nothing behind (tests/fixtures/sfx_exit.gd in a child process, EXIT_RUNS times:
## before Sfx stopped its voices and let the audio thread take them on the way out, about half of such runs printed "resources still in use at
## exit"). That line comes after the engine closed its --log-file, so the child's console output (both pipes) is read, not a log file.
## Ten runs: without the fix 8 of 20 children leaked (review), so six let a regression through about one time in twenty (0.6^6), ten about
## one in 170 (0.6^10); a child is about two seconds.
const EXIT_RUNS: int = 10
const EXIT_DEADLINE_MSEC: int = 30000


func _check_exit() -> void:
	var clean: int = 0
	for i: int in EXIT_RUNS:
		var child: Dictionary = OS.execute_with_pipe(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--script", "res://tests/fixtures/sfx_exit.gd"], false)
		if not check(not child.is_empty(), "sfx exit child %d started" % i):
			return
		var pid: int = child["pid"]
		var out: FileAccess = child["stdio"]
		var err: FileAccess = child["stderr"]
		var text: String = ""
		var deadline: int = Time.get_ticks_msec() + EXIT_DEADLINE_MSEC
		while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
			text += _drain(out) + _drain(err)
			await tree.create_timer(0.05).timeout
		if OS.is_process_running(pid):
			OS.kill(pid)
			fail("sfx exit child %d still running after %d ms" % [i, EXIT_DEADLINE_MSEC])
			continue
		text += _drain(out) + _drain(err)
		out.close()
		err.close()
		check(text.contains("EVENSONG_SFX_EXIT quit"), "sfx exit child %d quit while its sounds played" % i)
		if check(not text.contains("still in use") and not text.contains("leaked at exit"),
				"sfx exit child %d: no playback left at exit (%s)" % [i, text.get_slice("WARNING:", 1).strip_edges().left(120)]):
			clean += 1
	note("sound exit: %d of %d children quit clean" % [clean, EXIT_RUNS])


## What a child's pipe holds now (it does not wait for more).
static func _drain(pipe: FileAccess) -> String:
	var bytes: PackedByteArray = PackedByteArray()
	while true:
		var part: PackedByteArray = pipe.get_buffer(4096)
		if part.is_empty():
			break
		bytes.append_array(part)
	return bytes.get_string_from_utf8()


## The tour applies the saved settings (this person's volume, keys): back to what every game started by flags has, for the rest
## of this file and the next ones (as test_menu leaves them).
static func _put_back() -> void:
	GameSettings.new().apply()


func cleanup() -> void:
	_put_back()
	super.cleanup()


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	_nodes.append(p)
	return p


## The events heard since the last forget(), in the order they first sounded.
func heard() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_sfx.played.keys())
	return out


func forget(s: Sfx = _sfx) -> void:
	s.played.clear()
	s.left_out = 0
	s._last.clear()
	for v: Sfx.Voice in s._voices + s._ui:
		v.until_ms = -1


func count(ev: StringName) -> int:
	return _sfx.played.get(ev, 0)


# --- the table ---------------------------------------------------------------------------------------------------------------

func _check_table() -> void:
	var labels: Dictionary[String, StringName] = {}
	var low: float = 0.0
	var low_at: String = ""
	for ev: StringName in SfxTable.EVENTS:
		check(SfxTable.voices(ev) >= 1 and SfxTable.weight(ev) in [0, 1, 2], "%s: voices and weight" % ev)
		check(not SfxTable.label(ev).is_empty() and not labels.has(SfxTable.label(ev)), "%s: a name of its own in the tour" % ev)
		labels[SfxTable.label(ev)] = ev
		check(SfxTable.level(ev) <= -15.0 and SfxTable.level(ev) >= -40.0, "%s: a level between a step and a boss's death" % ev)
		for f: String in SfxTable.files(ev):
			if not check(SfxLevels.OF.has(f), "%s: %s is measured (tools/sfx/measure.py)" % [ev, f]):
				continue
			var m: Vector4 = SfxLevels.OF[f]
			var gain: float = SfxTable.gain_db(ev, f)
			check(m.y + gain <= Sfx.PEAK_MAX_DB + 0.01, "%s: %s stays under the peak" % [ev, f])
			check(m.w > m.z and m.z < 0.4, "%s: %s starts soon" % [ev, f])
			var short: float = m.x + gain - SfxTable.level(ev)
			if short < low:
				low = short
				low_at = "%s %s" % [ev, f]
	check(low > -3.0, "every file reaches its event's level within 3 dB (the farthest off: %s %.1f dB)" % [low_at, low])
	for table: Dictionary in [SfxTable.GAP_MS, SfxTable.GROUPS]:
		for key: StringName in table:
			check(SfxTable.EVENTS.has(key), "%s is an event" % key)
	for ev: StringName in SfxTable.TUNED:
		check(SfxTable.EVENTS.has(ev), "%s is an event" % ev)
	note("%d events, %d files, the tour takes %d s" % [SfxTable.EVENTS.size(), SfxLevels.OF.size(), roundi(_tour_sec())])


static func _tour_sec() -> float:
	var sum: float = 0.0
	for ev: StringName in SfxTable.EVENTS:
		sum += SfxTour.seconds_of(ev)
	return sum


## art/sfx holds exactly the files the table uses, and its licence file names each.
func _check_files() -> void:
	var used: Dictionary[String, bool] = {}
	for ev: StringName in SfxTable.EVENTS:
		for f: String in SfxTable.files(ev):
			used[f] = true
			check(ResourceLoader.exists(Sfx.DIR + f + ".ogg"), "%s.ogg is there" % f)
	var license: String = FileAccess.get_file_as_string(Sfx.DIR + "LICENSE.txt")
	for f: String in DirAccess.get_files_at(Sfx.DIR):
		if not f.ends_with(".ogg"):
			continue
		var name: String = f.get_basename()
		check(used.has(name), "%s is used (a file nobody hears is not kept)" % f)
		check(license.contains(name) or license.contains(_family(name)), "%s: the licence file says where it is from" % f)


## The licence file's older lines name whole families ("footstep_*").
static func _family(name: String) -> String:
	for family: String in ["footstep_", "impact", "knifeSlice", "handleCoins", "handleSmallLeather", "pluck_", "glass_00", "switch_"]:
		if name.begins_with(family):
			return family + "*"
	return "cloth1 - cloth4" if name.begins_with("cloth") else name


## Every &"name" the code hands to Sfx is an event, and every event is named somewhere outside the table.
func _check_names() -> void:
	var asked: RegEx = RegEx.create_from_string("Sfx\\.(?:play|ui|later)\\([^&)]*&\"([a-z_0-9]+)\"(?: if [^&]*else &\"([a-z_0-9]+)\")?")
	var text: String = ""
	var n: int = 0
	for dir: String in CODE:
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd") or f == "sfx_table.gd":
				continue
			var code: String = FileAccess.get_file_as_string(dir.path_join(f))
			text += code
			for m: RegExMatch in asked.search_all(code):
				for g: int in [1, 2]:
					if not m.get_string(g).is_empty():
						n += 1
						check(SfxTable.EVENTS.has(StringName(m.get_string(g))), "%s asks for %s: in the table" % [f, m.get_string(g)])
	check(n > 40, "the code's calls are found (%d)" % n)
	for ev: StringName in SfxTable.EVENTS:
		check(text.contains("&\"%s\"" % ev), "%s is asked for somewhere" % ev)


# --- the voices ---------------------------------------------------------------------------------------------------------------

## Without an Sfx in the tree every call does nothing (tests, tools).
func _check_silent() -> void:
	Sfx.play(&"hit", Vector2.ZERO)
	Sfx.ui(&"select")
	Sfx.refuse()
	Sfx.later(0.1, &"note")
	check(Sfx._live == null, "no Sfx: nothing to play on, nothing wrong")


func _check_closed() -> void:
	check(not _sfx.open, "closed until a frame was drawn")
	Sfx.play(&"hit", Vector2.ZERO)
	check(_sfx.played.is_empty(), "the world being set up is silent")
	_sfx.open = true
	Sfx.play(&"no_such_event", Vector2.ZERO)
	Sfx.play(&"", Vector2.ZERO)
	check(_sfx.played.is_empty(), "an unknown event is nothing")


func _check_voices() -> void:
	_sfx.clock_ms = 1000
	for i: int in 9:
		Sfx.play(&"hound_growl", Vector2(i * 10, 0))
	check(count(&"hound_growl") == 1 and _sfx.left_out == 8, "nine at one moment: one sound")
	for i: int in 20:
		_sfx.clock_ms += 170
		Sfx.play(&"hound_growl", Vector2.ZERO)
		var busy: int = 0
		for v: Sfx.Voice in _sfx._voices:
			busy += 1 if v.busy(_sfx.clock_ms) and v.ev == &"hound_growl" else 0
		check(busy <= SfxTable.voices(&"hound_growl"), "a pack growls with no more than its voices (%d)" % busy)
	# one moment heard near and far: the nearer place
	forget()
	var cam: Camera2D = Camera2D.new()
	add_node(cam)
	cam.make_current()
	Sfx.play(&"hit", Vector2(300, 0))
	Sfx.play(&"hit", Vector2(30, 0))
	var at: float = -1.0
	for v: Sfx.Voice in _sfx._voices:
		if v.ev == &"hit" and v.busy(_sfx.clock_ms):
			at = v.world.global_position.x
	check(count(&"hit") == 1 and at == 30.0, "far, then near at one moment: the one sound is the near one (%s)" % at)
	Sfx.play(&"death", Vector2(Sfx.REACH_PX + 10.0, 0))
	check_eq(count(&"death"), 0, "past its reach: not at all")
	# a boss's warning again while the first still sounds, from farther off: heard (its one voice goes there)
	forget()
	Sfx.play(&"boss_warn_fire", Vector2(20, 0))
	_sfx.clock_ms += 1050
	Sfx.play(&"boss_warn_fire", Vector2(90, 0))
	check_eq(count(&"boss_warn_fire"), 2, "the boss's next fire warning is heard from farther off too")
	# an event with one file, at a place and flat: the place's player gets back what the two ears split
	_sfx.clock_ms += 5000
	Sfx.play(&"water", Vector2.ZERO)
	_sfx.clock_ms += 5000
	Sfx.ui(&"water")
	var placed: float = NAN
	var flat: float = NAN
	for v: Sfx.Voice in _sfx._voices + _sfx._ui:
		if v.ev == &"water" and v.world != null:
			placed = v.world.volume_db
		elif v.ev == &"water":
			flat = v.flat.volume_db
	check(is_equal_approx(placed - flat, Sfx.MIDDLE_DB), "as loud in the world as flat (%s, %s)" % [placed, flat])
	cam.enabled = false
	# a full house: the small give way to the weighty, never the other way
	forget()
	_sfx.clock_ms = 100000
	var kinds: Array[StringName] = []
	for ev: StringName in SfxTable.EVENTS:
		if SfxTable.weight(ev) == 2:
			kinds.append(ev)
	for i: int in Sfx.VOICES:
		Sfx.play(kinds[i], Vector2.ZERO)
		_sfx._voices[i].until_ms = _sfx.clock_ms + 5000
	_sfx.clock_ms += 100
	Sfx.play(&"step_grass", Vector2.ZERO)
	check_eq(count(&"step_grass"), 0, "a step does not cut a warning")
	Sfx.play(kinds[Sfx.VOICES], Vector2.ZERO)
	check_eq(count(kinds[Sfx.VOICES]), 1, "another warning takes the oldest's voice")
	# a held key knocks, it does not drum
	forget()
	for i: int in 60:
		_sfx.clock_ms += 16
		Sfx.refuse()
	check(count(&"refuse") in [2, 3], "a second of refused presses: two or three soft knocks (%d)" % count(&"refuse"))
	_sfx.clock_ms += 5000
	forget()
	var bus: int = AudioServer.get_bus_index(GameSettings.SFX_BUS)
	var effects: int = AudioServer.get_bus_effect_count(bus)
	Sfx._limit_bus()
	check(effects == 1 and AudioServer.get_bus_effect_count(bus) == 1 and AudioServer.get_bus_effect(bus, 0) is AudioEffectHardLimiter,
		"one limiter on the effects' bus")


## soak-1211 review: on the way out a voice counts as sounding by the clock its sound was timed with (`clock_ms` when it runs: a movie being
## recorded, a test), as Sfx.play times it, not by the real one. A fresh Sfx outside the tree: nothing plays, only `until_ms` says busy.
func _check_settle() -> void:
	var s: Sfx = Sfx.new(false)
	var real: int = Time.get_ticks_msec()
	s._voices[0].until_ms = real  # over by the real clock
	s.clock_ms = real / 2  # but the movie's clock is behind: still sounding there
	check(s._settle_voices(), "leaving: a voice still sounding by its own clock (behind the real one) is waited for")
	s._voices[0].until_ms = real + 100000  # not over by the real clock
	s.clock_ms = real + 200000  # over by the movie's clock
	check(not s._settle_voices(), "leaving: a voice over by its own clock (ahead of the real one) is not waited for")
	s.free()


# --- the world, the actions, the bag ----------------------------------------------------------------------------------------------

func edit_of(d: WorldData, layer: int, c: Vector2i, value: int) -> StringName:
	var was: int = d.get_value(layer, c)
	var e: EditLog.WorldEdit = EditLog.WorldEdit.new(layer, c, value)
	EditLog.apply_to_data(d, e)
	return SfxEars.edit_event(d, e, was)


func _check_edits() -> void:
	var d: WorldData = C.open_world()
	var c: Vector2i = Vector2i(5, 5)
	var wall: int = WorldData.Layer.WALL
	var piece: int = WorldData.Layer.PLACEABLE
	var field: int = WorldData.Layer.VEGETATION
	check_eq(edit_of(d, wall, c, Walls.KIND_DOOR), &"build_wood", "a door built")
	check_eq(edit_of(d, wall, c, Walls.KIND_DOOR_OPEN), &"door_open", "opened")
	check_eq(edit_of(d, wall, c, Walls.KIND_DOOR), &"door_close", "closed")
	check_eq(edit_of(d, wall, c, 0), &"demolish", "taken down")
	check_eq(edit_of(d, wall, c, Walls.KIND_STONE), &"build_stone", "a stone wall")
	check_eq(edit_of(d, wall, c, Walls.KIND_STONE), &"", "the same value again: nothing")
	edit_of(d, wall, c, 0)
	d.set_value(wall, c, Walls.KIND_ROCK)
	check_eq(edit_of(d, wall, c, 0), &"rock_break", "bare rock breaks")
	d.set_value(wall, c, Walls.KIND_ROCK)
	d.set_value(WorldData.Layer.ORE, c, 1)
	check_eq(edit_of(d, wall, c, 0), &"ore_break", "rock with ore in it")
	check_eq(edit_of(d, WorldData.Layer.ORE, c, 0), &"", "its ore's own edit: the same moment")
	check_eq(edit_of(d, WorldData.Layer.FLOOR_PIECE, c, 1), &"build_stone", "a floor laid (of stone)")
	check_eq(edit_of(d, WorldData.Layer.FLOOR_PIECE, c, 0), &"demolish", "and lifted")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_TREE), &"", "a tree grows back: silent")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_STUMP), &"tree_fall", "a tree falls")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_TORCH), &"torch", "a torch")
	check_eq(edit_of(d, piece, c, 0), &"demolish", "taken away")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_ASH_SHRINE), &"", "the generator's shrine: silent")
	check_eq(edit_of(d, piece, c, WorldData.PLACEABLE_ASH_SHRINE_BROKEN), &"shrine_break", "a shrine breaks")
	check_eq(edit_of(d, WorldData.Layer.CORRUPTION, c, 1), &"", "the corruption creeps: silent")
	check_eq(edit_of(d, WorldData.Layer.CORRUPTION, c, 0), &"", "purified: heard as it brightens (_check_purify)")
	var dry: Farming.Field = Farming.Field.new(1, 0, false)
	check_eq(edit_of(d, field, c, dry.value()), &"plant", "a seed goes in")
	check_eq(edit_of(d, field, c, Farming.Field.new(1, 0, true).value()), &"", "watered: the can's own sound")
	var ripe: Farming.Field = Farming.Field.new(1, 0, true)
	while not ripe.ripe() and ripe.stage < 20:
		ripe.stage += 1
	check_eq(edit_of(d, field, c, ripe.value()), &"", "it grows: silent")
	check_eq(edit_of(d, field, c, Farming.Field.new(Farming.KIND_NONE, 0, true).value()), &"harvest", "harvested")
	var dropped: EditLog.WorldEdit = EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), &"log", 3, ItemDB.Grade.NONE, Vector2i(88, 88)))
	check_eq(SfxEars.edit_event(d, dropped, 0), &"drop", "an item falls to the ground")
	check_eq(SfxEars.edit_event(d, dropped, 1), &"", "the rest of one picked up: it lay there")
	check_eq(SfxEars.edit_event(d, EditLog.WorldEdit.drop_remove(dropped.drop_id), 0), &"", "picked up: the bag's sound")


## Purified ground is heard as it brightens: at once, a raised altar's as its ring of light comes by; cleared away it is silent.
func _check_purify() -> void:
	var view: PurifyView = PurifyView.new()
	add_node(view)
	view.auto_tick = false
	forget()
	view.flash([Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i])
	view.advance(1)
	check_eq(count(&"purify"), 1, "two tiles at one moment: one sound")
	forget()
	view.flash([Vector2i(1, 1)] as Array[Vector2i])
	view.wait_for(func(_c: Vector2i) -> int: return 20, 0)
	view.advance(20)
	check_eq(count(&"purify"), 0, "it waits for the ring: nothing yet")
	view.advance(1)
	check_eq(count(&"purify"), 1, "the ring is there: heard")
	forget()
	view.flash([Vector2i(1, 2)] as Array[Vector2i])
	view.wait_for(func(_c: Vector2i) -> int: return 20, 0)
	view.clear()
	check(count(&"purify") == 0 and view.flashes.is_empty(), "another map: gone, unheard")


func _check_actions() -> void:
	check_eq(Sfx.action_event(RigData.Anim.SWORD, &"sword"), &"sword", "a sword")
	check_eq(Sfx.action_event(RigData.Anim.SWORD), &"sword", "another machine's player (its item unknown here)")
	check_eq(Sfx.action_event(RigData.Anim.WATERING, &"watering_can"), &"water", "the watering can")
	check_eq(Sfx.action_event(RigData.Anim.PICKAXE, Mining.PICKAXE, false), &"pickaxe_swing", "a pickaxe at no wall: a weapon's swing")
	check_eq(Sfx.action_event(RigData.Anim.AXE, Forest.AXE, false), &"swing", "an axe at nothing")
	check_eq(Sfx.action_event(RigData.Anim.AXE, Forest.AXE, true), &"axe", "an axe at a tree")
	check_eq(Sfx.action_event(RigData.Anim.MAGIC, &"potion_healing"), &"drink", "a potion drunk")
	check_eq(Sfx.action_event(RigData.Anim.MAGIC, Purify.HOLY_WATER), &"pour", "holy water")
	check_eq(Sfx.action_event(RigData.Anim.WALK), &"", "walking")
	for skill: StringName in Config.SKILLS:
		var row: Dictionary = Config.SKILLS[skill]
		var anim: int = row["anim"]
		check(Sfx.HEARD_WHERE_THEY_LAND.has(skill) != (not Sfx.action_event(anim, skill).is_empty()), "%s: heard once" % skill)


## What a hand does is heard as it comes down: whatever file it has is at its loudest within BY_HAND_TICKS of where it is begun.
const BY_HAND: Array[StringName] = [&"sword", &"sword_side", &"sword_thrust", &"sickle", &"pickaxe_swing", &"pickaxe", &"axe", &"hoe", &"bow", &"magic", &"throw", &"hit", &"hit_second"]
const BY_HAND_TICKS: int = 4


func _check_at_once() -> void:
	for ev: StringName in BY_HAND:
		for f: String in SfxTable.files(ev):
			var s: AudioStreamPlayback = (load(Sfx.DIR + f + ".ogg") as AudioStream).instantiate_playback()
			s.start(SfxTable.starts(f))
			var loudest: int = 0
			var most: float = 0.0
			var n: int = int(AudioServer.get_mix_rate() / Config.NET_TICK_RATE)
			for t: int in 40:
				var sum: float = 0.0
				for v: Vector2 in s.mix_audio(1.0, n):
					sum += v.length_squared()
				if sum > most:
					most = sum
					loudest = t
			check(most > 0.0 and loudest <= BY_HAND_TICKS, "%s: %s is at its loudest %d ticks on" % [ev, f, loudest])


## A sword's three blows in turn are heard as what is seen of them: a sheet without one of them shows, and sounds, a cut, as a small body does.
func _check_strokes() -> void:
	var known: Dictionary[String, TallSheet] = TallSheet._known.duplicate()
	for row: Array in [[["side", "thrust"], [&"sword", &"sword_side", &"sword_thrust", &"sword"]], [["side"], [&"sword", &"sword_side", &"sword", &"sword"]], [[], [&"sword", &"sword", &"sword", &"sword"]]]:
		var has: Array = row[0]
		var moves: Dictionary[String, Array] = {"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], "sword": [6, 0.0, 0.0]}
		for move: String in has:
			moves[move] = [6, 0.0, 0.0]
		var of: Dictionary = T.said(moves)
		TallSheet._known["paladin"] = null if has.is_empty() else TallSheet.made(T.picture(of), of, "test")
		for friend: bool in [false, true]:
			var p: Player = player(B.open_dungeon(), "paladin", Arena.spawn_feet(Vector2i(20, 20)))
			add_node(p)
			p.character.be_tall(not has.is_empty())
			check((p.character.tall != null) != has.is_empty(), "setup: as tall as his sheet lets him")
			p.held_from_state = friend
			p.state_held = &"sword"
			p.inventory.clear()
			p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
			p.inventory.select(0)
			p.show_state(p.sim_position, RigData.Dir.EAST, false)
			var all: Array[StringName] = []
			for blow: int in 4:
				forget()
				for t: int in 48:
					if friend:
						p.show_state(p.sim_position, RigData.Dir.EAST, false, false, RigData.Anim.SWORD, t)
					else:
						p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(80, 0), true, true, false, Config.NET_TICK, false, false, false, -1)
				check(_sfx.played.size() == 1, "one sound a blow (%s)" % [heard()])
				all.append_array(heard())
			check_eq(all, row[1], "a sheet with %s, a friend's %s" % [has, friend])
	TallSheet._known = known


## Another machine's player: the held item says when its action lands and what is heard, the tiles before it whether a pickaxe meets something,
## the skill events whether it was a cast.
func _check_shown() -> void:
	check_eq(Sfx.action_event(RigData.Anim.MAGIC, &"sword"), &"", "a paladin's cast: no bolt of light")
	check_eq(Sfx.action_event(RigData.Anim.MAGIC, &"holy_light"), &"magic", "a cleric's shot")
	var d: WorldData = B.open_dungeon()
	var p: Player = player(d, "archer", Arena.spawn_feet(Vector2i(20, 20)))
	add_node(p)
	var rows: Array[Array] = [[&"bow", RigData.Anim.BOW, &"bow", Combat.impact_tick(&"bow"), false],
		[&"pickaxe", RigData.Anim.PICKAXE, &"pickaxe_swing", Mining.impact_tick(), false], [&"pickaxe", RigData.Anim.PICKAXE, &"pickaxe", Mining.impact_tick(), true]]
	p.held_from_state = true
	for row: Array in rows:
		var held: StringName = row[0]
		var anim: int = row[1]
		var ev: StringName = row[2]
		var at: int = row[3]
		var rock: bool = row[4]
		d.set_value(WorldData.Layer.WALL, Vector2i(21, 20), Walls.pack(Walls.KIND_ROCK, 0) if rock else 0)
		p.state_held = held
		p.show_state(p.sim_position, RigData.Dir.EAST, false)
		var at_tick: int = -1
		forget()
		for t: int in 48:
			p.show_state(p.sim_position, RigData.Dir.EAST, false, false, anim, t)
			at_tick = t if count(ev) > 0 and at_tick < 0 else at_tick
		var drawn: int = 1 if anim == RigData.Anim.BOW else 0  # the string, as it begins
		check(at_tick == at and _sfx.played.size() == 1 + drawn and count(&"bow_draw") == drawn, "%s of another machine's player, rock %s: heard at %d, as it lands at %d (%s)" % [ev, rock,
			at_tick, at, heard()])
	p.character.class_id = "cleric"
	p.state_held = &"potion_healing"
	for drinks: bool in [true, false]:
		p.told_drinks = drinks
		p.show_state(p.sim_position, RigData.Dir.EAST, false)
		forget()
		for t: int in 48:
			p.show_state(p.sim_position, RigData.Dir.EAST, false, false, Config.DRINK_ANIM, t)
		check_eq([count(&"drink"), _sfx.played.size()], [1, 1] if drinks else [0, 0], "a friend with a bottle in his hand, who is told to drink %s: %s" % [drinks, heard()])
	var nc: NetCombat = NetCombat.new()
	var b: NetCombat.BurstTrack = NetCombat.BurstTrack.new()
	b.owner = 2
	b.kind = Arena.BurstKind.SLAM
	b.tick = 100
	nc.bursts[1] = b
	check(nc.casts(2, 90.0, 110.0) and not nc.casts(1, 90.0, 110.0) and not nc.casts(2, 101.0, 130.0), "a slam of slot 2 at tick 100")
	check_eq([nc.cast_at(2, 90.0, 110.0), nc.cast_at(1, 90.0, 110.0)], [100, -1], "and when it was")
	for kind: int in [Arena.ZoneKind.BLESSING, Arena.ZoneKind.MIST]:
		var z: NetCombat.ZoneTrack = NetCombat.ZoneTrack.new()
		z.kind = kind
		z.owner = 3
		z.tick = 200
		nc.zones[kind] = z
		for row: Array in [[260, false], [267, true]]:
			var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
			e.kind = NetProtocol.ShotEvent.Kind.BURST
			e.sub = Arena.BurstKind.HEAL
			e.owner = 3
			e.tick = row[0]
			nc.bursts.clear()
			nc._on_skill_event(e)
			check_eq(nc.casts(3, 250.0, 270.0), row[1], "zone %d up: a heal at tick %d is a cast" % [kind, e.tick])
		nc.zones.clear()


func _check_bag() -> void:
	var one: Dictionary[StringName, int] = {&"log": 3}
	var more: Dictionary[StringName, int] = {&"log": 4}
	var made: Dictionary[StringName, int] = {&"log": 1, &"planks": 2}
	check_eq(Sfx.bag_event(one, more, &""), &"pickup", "picked up")
	check_eq(Sfx.bag_event(more, one, &""), &"", "used: heard by what used it")
	check_eq(Sfx.bag_event(one, more, Sfx.AT_SHOP), &"coins", "at the merchant")
	check_eq(Sfx.bag_event(more, one, Sfx.AT_CHEST), &"chest_move", "into the chest")
	for kind: StringName in [Crafting.HAND, Crafting.WORKBENCH, Crafting.ANVIL, Crafting.ALCHEMY, Crafting.RELIC]:
		check(Sfx.CRAFT_EVENTS.has(kind) and Sfx.bag_event(one, made, kind) == Sfx.CRAFT_EVENTS[kind], "made at %s" % kind)
	# the recipes that only take: a repair rings (all at the anvil), the altar's upgrade has its own sound (none there)
	check_eq(Sfx.bag_event(more, one, Crafting.ANVIL), &"craft_anvil", "repaired at the anvil")
	check_eq(Sfx.bag_event(more, one, Crafting.RELIC), &"", "a relic given to the altar")
	for r: Crafting.Recipe in Crafting.recipes():
		if r.is_repair() or r.is_upgrade():
			check((r.station == Crafting.ANVIL) == r.is_repair(), "%s: at the anvil only when it is a repair" % r.id)


# --- the fights ---------------------------------------------------------------------------------------------------------------

## A view on `a`, its first look taken.
func view_on(a: Arena, players: Array[Player]) -> CombatView:
	var root: Node2D = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	root.add_child(entities)
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, entities)
	forget()
	view.sync(players)
	check(_sfx.played.is_empty(), "the first look only remembers: %s" % [heard()])
	return view


## `n` ticks of `a`, looked at every one.
func watch(a: Arena, view: CombatView, players: Array[Player], n: int) -> void:
	for i: int in n:
		K.ticks(a, players, 1)
		_sfx.clock_ms += 17
		view.sync(players)


func _check_kinds() -> void:
	var acts: Dictionary[StringName, Array] = {
		HereticSim.KNIFE: [&"knife_ready", &"knife_swing"], HereticSim.CROSSBOW: [&"crossbow_wind", &"crossbow"],
		HereticSim.FIREBOMB: [&"bomb_light", &"bomb_throw", &"fire_burst"], HereticSim.FLAGELLANT: [&"whip_ready", &"whip_charge"],
		HereticSim.HOUND: [&"hound_growl", &"hound_lunge"], HereticSim.BLOATED: [&"swell", &"body_burst"],
		HereticSim.ROOT: [&"root_ready", &"spit"],
	}
	for kind: StringName in acts:
		var d: WorldData = C.open_world(Vector2i(40, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)), kind)
		var p: Player = player(d, "paladin", h.pos + Vector2(18 if kind == HereticSim.KNIFE or kind == HereticSim.BLOATED else 60, 0))
		var ps: Array[Player] = [p]
		var view: CombatView = view_on(a, ps)
		for i: int in 400:
			watch(a, view, ps, 1)
			p.vitals.hp = Config.PLAYER_HP_MAX
			if heard().has(acts[kind][-1]):
				break
		var got: Array[StringName] = heard()
		for ev: StringName in acts[kind]:
			check(got.has(ev), "%s: %s is heard (%s)" % [kind, ev, got])
		check(got.find(acts[kind][0]) < got.find(acts[kind][1]), "%s: the warning comes first" % kind)
		view.get_parent().queue_free()
	# the ground's breath: once for all its pools, a bloated one's pool lies down unheard here
	var db: WorldData = C.open_world(Vector2i(40, 20))
	var ab: Arena = K.kind_arena(db)
	var pb: Player = player(db, "paladin", C.feet(Vector2i(12, 10)))
	var one: Array[Player] = [pb]
	var bv: CombatView = view_on(ab, one)
	ab.add_pool(pb.sim_position + Vector2(40, 0), 22.0, 300, 30, 1)
	watch(ab, bv, one, 2)
	check_eq(count(&"swell"), 0, "a pool that lies at once")
	for i: int in 3:
		ab.add_pool(pb.sim_position + Vector2(40, 40 * i), Config.BREATH_POOL_PX, 300, 30, 1, false, Config.BREATH_RISE_TICKS)
	watch(ab, bv, one, Config.BREATH_RISE_TICKS + 60)
	check_eq(count(&"swell"), 1, "the ground's breath is heard once: %s" % [heard()])
	bv.get_parent().queue_free()
	# the priest works on another heretic
	var dp: WorldData = C.open_world(Vector2i(40, 20))
	var ap: Arena = K.kind_arena(dp)
	var priest: HereticSim = ap.spawn_heretic(C.feet(Vector2i(12, 10)), HereticSim.PRIEST)
	var hurt: HereticSim = ap.spawn_heretic(C.feet(Vector2i(14, 10)))
	hurt.hp = 5
	var pp: Player = player(dp, "paladin", priest.pos + Vector2(96, 0))
	var party: Array[Player] = [pp]
	var pv: CombatView = view_on(ap, party)
	for i: int in 300:
		watch(ap, pv, party, 1)
		pp.vitals.hp = Config.PLAYER_HP_MAX
		if count(&"priest_cast") > 0:
			break
	check(heard().find(&"priest_chant") >= 0 and heard().find(&"priest_chant") < heard().find(&"priest_cast"), "the priest: chant, then cast %s" % [heard()])
	# a hidden map is silent, and what went on there is not caught up on
	pv.entities.visible = false
	forget()
	ap.add_burst(Arena.BurstKind.SLAM, priest.pos, 20.0)
	pv.sync(party)
	pv.entities.visible = true
	pv.sync(party)
	check_eq(count(&"slam"), 0, "what happened on a hidden map")
	pv.get_parent().queue_free()


## An elite hound on its way growls now and then (Roamers.growls), and is heard from farther off than it is.
func _check_pack() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 10)), HereticSim.HOUND, true)
	var none: Array[Player] = []
	var view: CombatView = view_on(a, none)
	h.pace = Config.ROAM_PACE
	h.march = PackedVector2Array([C.feet(Vector2i(50, 10))])
	watch(a, view, none, 2 * Config.ROAM_GROWL_TICKS)
	check_eq(count(&"hound_growl"), 2, "a walking elite hound growls every %d ticks" % Config.ROAM_GROWL_TICKS)
	h.march.clear()
	watch(a, view, none, 2 * Config.ROAM_GROWL_TICKS)
	check_eq(count(&"hound_growl"), 2, "standing it is silent")
	view.get_parent().queue_free()


## Foes a talent holds still: one sound for all of them, and none for a stun of another kind.
func _check_held() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var none: Array[Player] = []
	var them: Array[HereticSim] = [a.spawn_heretic(C.feet(Vector2i(12, 10))), a.spawn_heretic(C.feet(Vector2i(14, 10))), a.spawn_heretic(C.feet(Vector2i(16, 10)))]
	var view: CombatView = view_on(a, none)
	_look(view, none)
	forget()
	for h: HereticSim in them:
		a.stun_heretic(h, 40)
	_look(view, none)
	check_eq(count(&"talent_held"), 0, "a stun of a skill's: none")
	for i: int in them.size():
		a.stun_heretic(them[i], 40)
		them[i].by_talent = true
		watch(a, view, none, 8)
	check_eq(count(&"talent_held"), 1, "three held one after another: once (%s)" % [heard()])
	view.get_parent().queue_free()


## A priest's shield: a blow it holds, the one that breaks it, the piercing arrow, running out, a poison's tick.
func _check_shield() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var none: Array[Player] = []
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(12, 10)))
	var view: CombatView = view_on(a, none)
	_shield(h, view)
	a.hit_heretic(h, 12)
	_look(view, none)
	check(heard() == [&"shield_hit"] and h.hp == h.max_hp(), "a blow the shield holds: %s" % [heard()])
	watch(a, view, none, Config.HIT_FLASH_TICKS - 2)
	check_eq(count(&"shield_hit"), 1, "once")
	h.poison_ticks = 1
	h.poison_timer = 1
	h.poison_damage = 1
	watch(a, view, none, 1)
	check(h.shield == 3 and h.flash_ticks > 0 and count(&"shield_hit") == 1, "a poison's tick on it shows nothing and is silent (%d)" % h.shield)
	forget()
	a.hit_heretic(h, h.shield)
	_look(view, none)
	check_eq(heard(), [&"shield_break"] as Array[StringName], "the blow that takes the last of it")
	_shield(h, view)
	a.hit_heretic(h, h.shield + 4)
	_look(view, none)
	check(count(&"shield_break") == 1 and count(&"hit") == 1 and heard().size() == 2, "one that goes through: both %s" % [heard()])
	_shield(h, view)
	a.pierce_shield(h)
	a.hit_heretic(h, 5)
	view.sync(none)
	check(count(&"shield_break") == 1 and count(&"hit") == 1, "the piercing arrow breaks it, one sound: %s" % [_sfx.played])
	_shield(h, view)
	h.shield_ticks = 3
	a.hit_heretic(h, 1)
	_look(view, none)
	forget()
	watch(a, view, none, 5)
	check(h.shield == 0 and heard().is_empty(), "it runs out: silent %s" % [heard()])
	view.get_parent().queue_free()


func _shield(h: HereticSim, view: CombatView) -> void:
	h.flash_ticks = 0
	h.shield = 16
	h.shield_ticks = 600
	var none: Array[Player] = []
	view.sync(none)
	_sfx.clock_ms += 3000
	forget()


## Every burst, strike and zone a skill leaves is heard once, when it shows.
func _check_skills() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var none: Array[Player] = []
	var view: CombatView = view_on(a, none)
	for kind: int in Arena.BurstKind.values():
		if kind == Arena.BurstKind.WORKED:
			continue  # heard by its station (tests/test_bench_work.gd)
		forget()
		_sfx.clock_ms += 3000
		a.add_burst(kind, Vector2(160, 160), 20.0)
		view.sync(none)
		_sfx.clock_ms += 300
		view.sync(none)
		check(SfxEars.BURSTS.has(kind) and heard() == [SfxEars.BURSTS[kind]] and count(SfxEars.BURSTS[kind]) == 1,
			"burst %s is heard once: %s" % [Arena.BurstKind.find_key(kind), heard()])
	var p: Player = player(d, "miner", C.feet(Vector2i(12, 10)))
	for id: StringName in Config.CHOICE_ROWS:
		forget()
		_sfx.clock_ms += 3000
		p.action_target = p.sim_position + Vector2(60, 0)
		p.skills.choice = id
		if id == Skills.STAR_RAIN:
			for i: int in 6:
				a.casts.note(p.get_instance_id(), a.spawn_heretic(p.action_target))
		var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
		view.sync(none)
		var up: Array[StringName] = []
		if SfxEars.CAST_STARTS.has(id):
			up.append(SfxEars.CAST_STARTS[id])
		check(heard() == up, "%s: before its blow only what goes up: %s" % [id, heard()])
		for i: int in c.lands_at(c.spots.size() - 1) + 1:
			a.casts.step()
			_sfx.clock_ms += 17
			view.sync(none)
		var last: StringName = SfxEars.CAST_ENDS.get(id, SfxEars.CASTS[id])
		check(count(SfxEars.CASTS[id]) == maxi(Skills.num_i(id, "tolls"), 3 if id == Skills.STAR_RAIN else 1) and (last == SfxEars.CASTS[id] or count(last) == 1), "%s: heard once (a bell at each toll, three of six stars), and its last blow: %s" % [id, _sfx.played])
		a.casts.clear()
		for file: String in SfxTable.files(SfxEars.CASTS[id]):
			for heals: StringName in [&"heal", &"blessing", &"mist"] as Array[StringName]:
				check(not SfxTable.files(heals).has(file), "%s strikes: it is not heard as %s, which heals" % [id, heals])
	forget()
	_sfx.clock_ms += 3000
	var healed: Player = player(d, "miner", p.action_target)
	healed.vitals.hp = 20
	a.casts.begin(Skills.ROSE_WINDOW, p, 1)
	for i: int in Skills.num_i(Skills.ROSE_WINDOW, "heal_every"):
		a.casts.step([healed] as Array[Player])
	view.sync(none)
	check(healed.vitals.hp > 20 and count(&"heal") == 0, "a window's heal is a soft beat, not the cleric's chime: %s" % [heard()])
	a.casts.clear()
	forget()
	_sfx.clock_ms += 3000
	a.casts.begin(Skills.BULWARK, p, 1).broken.append(p.sim_position)
	view.sync(none)
	view.sync(none)
	check_eq(count(&"shot_wall"), 1, "what breaks on a bulwark is heard, once")
	a.casts.clear()
	for by: String in ["wall", "bulwark"] as Array[String]:
		forget()
		_sfx.clock_ms += 3000
		var spit: BossFight.Bolt = BossFight.Bolt.new()
		spit.id = 77
		spit.pos = p.sim_position
		a.spits.append(spit)
		view.sync(none)
		spit.done = true
		spit.stopped_by = by
		a.spits.clear()
		view.sync(none)
		check_eq(count(&"spit_hit"), 1 if by == "wall" else 0, "a spit stopped by a %s: %s" % [by, heard()])
	for by: String in ["wall", "player", "spent", "light"] as Array[String]:
		forget()
		_sfx.clock_ms += 3000
		var bolt: BossFight.Bolt = BossFight.Bolt.new()
		bolt.id = 78
		bolt.pos = p.sim_position
		a.bolts.append(bolt)
		view.sync(none)
		bolt.done = true
		bolt.stopped_by = by
		a.bolts.clear()
		view.sync(none)
		check_eq(count(&"shot_wall"), 1 if by == "wall" else 0, "a crossbow's stopped by a %s: %s" % [by, heard()])
		check_eq(count(&"light_stops"), 1 if by == "light" else 0, "and by the light as the light's: %s" % [heard()])
	a.safe = SafeZone.new(p.sim_position, 40.0)
	for lit: bool in [true, false]:
		forget()
		_sfx.clock_ms += 3000
		var charger: HereticSim = a.spawn_heretic(p.sim_position + Vector2(48.0 if lit else 90.0, 0.0), HereticSim.FLAGELLANT)
		charger.attack_dir = Vector2.LEFT
		charger.state = HereticSim.State.ATTACK
		charger.state_ticks = charger.telegraph() + 5
		view.sync(none)
		charger.state = HereticSim.State.CHASE
		charger.attack_dir = Vector2.DOWN
		charger.state_ticks = 0
		view.sync(none)
		check_eq(count(&"light_stops"), int(lit), "a charge that ends %s: %s" % ["at the light" if lit else "elsewhere", heard()])
		a.heretics.erase(charger)
	a.safe = null
	check(SfxTable.level(&"light_stops") < SfxTable.level(&"light_wall") and SfxTable.level(&"light_stops") < SfxTable.level(&"shot_wall")
			and SfxTable.gap_ms(&"light_stops") >= 500, "that one is the softest and not often")
	for kind: int in Arena.StrikeKind.values():
		check(SfxEars.STRIKES.has(kind), "strike %d has its call" % kind)
	for kind: int in Arena.ZoneKind.values():
		check(SfxEars.ZONES.has(kind), "zone %d has its sound" % kind)
	for kind: StringName in Config.HERETIC_KINDS:
		check(SfxEars.WARN.has(kind), "%s has a warning" % kind)
	var ours: Array[StringName] = []
	for made: Dictionary in [SfxEars.CASTS, SfxEars.CAST_STARTS, SfxEars.CAST_ENDS, SfxEars.STRIKES, SfxEars.ZONES, SfxEars.SKILL_SHOTS] as Array[Dictionary]:
		ours.append_array(made.values())
	for kind: Arena.BurstKind in [Arena.BurstKind.TAUNT, Arena.BurstKind.SLAM, Arena.BurstKind.HEAL, Arena.BurstKind.OATH, Arena.BurstKind.HOLY, Arena.BurstKind.RAIN,
			Arena.BurstKind.ROCKS, Arena.BurstKind.CRUSH, Arena.BurstKind.HEAVY, Arena.BurstKind.SWEEP] as Array[Arena.BurstKind]:
		ours.append(SfxEars.BURSTS[kind])
	for foes: StringName in SfxEars.WARN.values() + SfxEars.BOSS_WARN.values():
		for skill: StringName in ours:
			check(not Array(SfxTable.files(foes)).any(func(f: String) -> bool: return SfxTable.files(skill).has(f)), "%s warns: it is no sound of %s, a player's skill" % [foes, skill])
	view.get_parent().queue_free()


## The blessing heals twice a second: a soft sound once a second, its last beat too; the cleric's own heal in it keeps its chime.
func _check_zones() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = player(d, "cleric", C.feet(Vector2i(12, 10)))
	var party: Array[Player] = [p]
	p.vitals.hp = 20
	var view: CombatView = view_on(a, party)
	var long: int = Skills.num_i(Skills.BLESSING, "duration_ticks")
	var beat: int = Skills.num_i(Skills.BLESSING, "interval_ticks")
	a.add_zone(Arena.ZoneKind.BLESSING, p.sim_position, 64.0, long, beat, 5, p.get_instance_id())
	watch(a, view, party, beat + beat / 2)
	check(count(&"heal_pulse") == 1 and count(&"heal") == 0, "its first beat: %s" % [_sfx.played])
	a.add_burst(Arena.BurstKind.HEAL, p.sim_position, Config.SKILL_HEAL_SHOW_RADIUS_PX, p.get_instance_id(), p.get_instance_id())
	watch(a, view, party, long - beat - beat / 2 + 5)
	check(a.zones.is_empty() and p.vitals.hp == 20 + 5 * (long / beat), "it healed to its end (%d HP)" % p.vitals.hp)
	check(count(&"heal") == 1, "the heal cast in it, and no beat, has the chime: %s" % [_sfx.played])
	check_between(count(&"heal_pulse"), long / beat / 2, long / beat / 2 + 1, "every other beat is heard")
	# the last beat comes on the tick the zone ends
	a.add_zone(Arena.ZoneKind.MIST, p.sim_position, 32.0, beat, beat, 4, p.get_instance_id())
	_sfx.clock_ms += 3000
	forget()
	watch(a, view, party, beat + 2)
	check(count(&"heal_pulse") == 1 and count(&"heal") == 0, "a zone's last beat is a beat: %s" % [_sfx.played])
	view.get_parent().queue_free()


## The archer's two skill arrows over the bow, an arrow in a wall; and a client, whose mirror is told by the host's shot events alone.
func _check_arrows() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for y: int in 20:
		C.wall(d, Vector2i(16, y))
	var a: Arena = K.kind_arena(d)
	a.logging = true
	var p: Player = player(d, "archer", C.feet(Vector2i(12, 10)))
	var party: Array[Player] = [p]
	var view: CombatView = view_on(a, party)
	var client: NetCombat = NetCombat.new()
	client.reset(d.map_id, d)
	client.sample(0.0, 0.0)
	var far: CombatView = view_on(client.arena, [] as Array[Player])
	for row: Array in [[&"bow", &""], [Skills.PIERCING_ARROW, &"arrow_pierce"], [Skills.FAN_SHOT, &"arrow_fan"], [&"holy_light", &""]]:
		var item: StringName = row[0]
		var breaks: StringName = &"light_wall" if item == &"holy_light" else &"shot_wall"
		var ev: StringName = row[1]
		for who: String in ["the host", "a client, another's", "a client, its own"]:
			var mirrored: bool = who != "the host"
			client.local_slot = 255 if who.ends_with("own") else -1  # its own are drawn at once, the others' a buffer behind
			forget()
			for i: int in 60:
				a.now += 1
				if i == 1 and item == Skills.PIERCING_ARROW:
					a.skill_shot(p, item, 0, 5, 240.0, Skills.num_f(item, "speed"), true)
				elif i == 1 and item == Skills.FAN_SHOT:
					a.fan_shot(p, item, 0, 5, Skills.num_i(item, "arrows"), Skills.num_i(item, "spread_aim"), 200.0, Skills.num_f(item, "speed"))
				elif i == 1:
					a.player_attack(p, item, 0, party)
				a.step(party)
				_sfx.clock_ms += 17
				if not mirrored:
					view.sync(party)
				var told: NetProtocol.ShotEvents = NetProtocol.ShotEvents.new()
				told.map = d.map_id
				told.events.assign(a.shot_events)
				a.shot_events.clear()
				client.on_shots(told)
				client.sample(a.now, 4.0)
				if mirrored:
					far.sync([] as Array[Player])
			check(count(breaks) > 0, "%s (%s): the wall is heard: %s" % [item, who, _sfx.played])
			check(ev.is_empty() and heard().size() == 1 or count(ev) == 1, "%s (%s): let go, heard once: %s" % [item, who, _sfx.played])
			view.sync(party)
			far.sync([] as Array[Player])
	forget()
	for id: int in [-1, 0, -1, -2, -3, 0, -3]:  # a guest's own, out of sight in between till the host tells of it (NetCombat.OwnTrack)
		client.arena.shots.clear()
		if id < 0:
			var s: Arena.Shot = Arena.Shot.new()
			s.id = id
			s.item = Skills.PIERCING_ARROW
			client.arena.shots.append(s)
		far.ears.hear(client.arena, true)
		_sfx.clock_ms += 500
	check_eq(count(&"arrow_pierce"), 3, "three of a guest's own, two of them seen twice: each heard once: %s" % [_sfx.played])
	forget()
	for id: int in [-4, 0, -4, -5, -6, 0, -6, -4, 7]:  # and what stays on the ground
		client.arena.strikes.clear()
		client.arena.zones.clear()
		client.arena.casts.list.clear()
		if id != 0:
			var st: Arena.Strike = Arena.Strike.new()
			st.id = id * 10
			client.arena.strikes.append(st)
			far.ears.hear(client.arena, true)
			var z: Arena.Zone = Arena.Zone.new()
			z.id = id * 10 - 1
			client.arena.zones.append(z)
			var c: ChoiceCasts.Cast = client.arena.casts.plan(Skills.BULWARK, p, p.sim_position)
			c.id = id * 10 - 2
			client.arena.casts.list.append(c)
		far.ears.hear(client.arena, true)
		_sfx.clock_ms += 500
	check_eq([count(&"rain_call"), count(&"blessing"), count(&"oath")], [4, 4, 4], "a guest's own back in sight is heard no second time: %s" % [_sfx.played])
	client.arena.strikes.clear()
	client.arena.zones.clear()
	client.arena.casts.list.clear()
	view.get_parent().queue_free()
	far.get_parent().queue_free()


## A blow that does nothing to a rare one rings as it does off a pillar, once; a snare that may not be thrown at it only shows its mark.
func _check_refused() -> void:
	var holder: Node2D = Node2D.new()
	add_node(holder)
	var v: CreatureView = CreatureView.new()
	holder.add_child(v)
	var c: CreatureSim = CreatureSim.new()
	c.kind = &"lamp_fox"
	c.hp = c.hp_max()
	c.show_refused(7)
	forget()
	v.show_sim(c)
	check_eq(count(&"clink"), 0, "what was struck before it was first seen is not heard")
	for by: int in [7, 0, 7]:
		c.refused_ticks = 0
		v.show_sim(c)
		forget()
		c.show_refused(by)
		for i: int in 3:
			v.show_sim(c)
			c.refused_ticks -= 1
		check_eq(count(&"clink"), int(by != 0), "refused for %s: %s" % ["a blow" if by != 0 else "a snare", heard()])
	# one blow over two of them: one ring
	var v2: CreatureView = CreatureView.new()
	holder.add_child(v2)
	var c2: CreatureSim = CreatureSim.new()
	c2.id = 2
	c2.kind = &"ash_owl"
	c2.hp = c2.hp_max()
	c.refused_ticks = 0
	for refused: bool in [false, true]:
		forget()
		if refused:
			c.show_refused(7)
			c2.show_refused(7)
		v.show_sim(c)
		v2.show_sim(c2)
	check_eq(count(&"clink"), 1, "two at once: %s" % [heard()])
	holder.queue_free()


func _check_leader() -> void:
	var d: WorldData = B.open_dungeon()
	var pillars: Array[Vector2i] = [Vector2i(17, 12)]
	var a: Arena = B.fight_on(d, B.test_room(pillars))
	var f: BossFight = a.boss
	var p: Player = player(d, "paladin", B.near_home(a, Vector2(24, 0)))
	var party: Array[Player] = [p]
	var view: CombatView = view_on(a, party)
	f.wake(party)
	_look(view, party)
	check(heard().has(&"boss_wake"), "it wakes: %s" % [heard()])
	for row: Array in [[BossSim.Attack.CLEAVE, &"boss_warn_cleave", &"boss_cleave"], [BossSim.Attack.VOLLEY, &"boss_warn_fire", &"boss_volley"],
			[BossSim.Attack.BURN, &"boss_warn_fire", &"boss_erupt"]]:
		var what: int = row[0]
		_attack(a, view, party, what)
		var got: Array[StringName] = heard()
		check(got.find(row[1]) >= 0 and got.find(row[1]) < got.find(row[2]), "attack %d: %s then %s: %s" % [row[0], row[1], row[2], got])
	_check_turns(a, view, party, &"boss_phase", &"boss_death")


func _check_saint() -> void:
	var pillars: Array[Vector2i] = [Vector2i(25, 15)]
	var a: Arena = B2.saint_on(pillars)
	var f: BossFight = a.boss
	var p: Player = player(a.data, "miner", B.near_home(a, Vector2(30, 0)))
	var party: Array[Player] = [p]
	var view: CombatView = view_on(a, party)
	f.wake(party)
	_look(view, party)
	check(heard().has(&"saint_wake"), "the saint wakes: %s" % [heard()])
	for row: Array in [[BossSim.Attack.SCATTER, &"saint_warn_scatter", &"pool_land"], [BossSim.Attack.CROSS, &"saint_warn_cross", &"saint_light"],
			[BossSim.Attack.SLAM, &"saint_warn_slam", &"saint_slam"]]:
		var what: int = row[0]
		_attack(a, view, party, what)
		var got: Array[StringName] = heard()
		check(got.find(row[1]) >= 0 and got.find(row[1]) < got.find(row[2]), "attack %d: %s then %s: %s" % [row[0], row[1], row[2], got])
	# its pillar: cracks, leans, lands; another's blow rings off
	forget()
	var pillar: BossFight.Pillar = f.pillars[0]
	pillar.refused_ticks = 20
	_look(view, party)
	check(heard().has(&"clink"), "a blow that is not a miner's: %s" % [heard()])
	for i: int in 200:
		if not pillar.whole():
			break
		f.blow(0, p.get_instance_id(), true)
		_look(view, party)
	check(count(&"pillar_crack") > 0 and count(&"pillar_fall") == 1, "it cracks, then leans: %s" % [heard()])
	f.sim.recover = 9999
	watch(a, view, party, 90)
	check_eq(count(&"pillar_land"), 1, "and lands: %s" % [heard()])
	_check_turns(a, view, party, &"saint_phase", &"saint_death")


func _look(view: CombatView, party: Array[Player]) -> void:
	_sfx.clock_ms += 500
	view.sync(party)


## One attack from its start to a second after its blow.
func _attack(a: Arena, view: CombatView, party: Array[Player], what: int) -> void:
	for p: Player in party:
		p.vitals.hp = Config.PLAYER_HP_MAX
	_sfx.clock_ms += 5000
	forget()
	a.boss.sim.recover = 9999
	a.boss.begin_attack(what, party[0], party)
	for i: int in BossSim.attack_int(what, "telegraph") + 60:
		a.boss.sim.recover = 9999
		watch(a, view, party, 1)
		party[0].vitals.hp = Config.PLAYER_HP_MAX


## Half its HP, then none.
func _check_turns(a: Arena, view: CombatView, party: Array[Player], half: StringName, dead: StringName) -> void:
	_sfx.clock_ms += 5000
	forget()
	var b: BossSim = a.boss.sim
	b.hp -= 1
	_look(view, party)
	check(heard().has(&"boss_hit") or heard().has(&"ward_hit"), "a blow on it: %s" % [heard()])
	b.phase = 2
	_look(view, party)
	check(heard().has(half), "%s: %s" % [half, heard()])
	b.hp = 0
	b.state = BossSim.State.DEAD
	_look(view, party)
	check(heard().has(dead), "%s: %s" % [dead, heard()])
	view.get_parent().queue_free()


# --- the tour and the game ------------------------------------------------------------------------------------------------------

func _check_tour() -> void:
	check(CliOptions.parse(PackedStringArray(["--sfx-tour"])).sfx_tour, "--sfx-tour parses")
	check_eq(CliOptions.parse(PackedStringArray(["--sfx-tour=note,hit"])).sfx_tour_only, [&"note", &"hit"] as Array[StringName], "only those named")
	check(not CliOptions.parse(PackedStringArray(["--sfx-tour=nothing"])).errors.is_empty(), "no such sound")
	var tour: SfxTour = (load(SfxTour.SCENE) as PackedScene).instantiate() as SfxTour
	add_node(tour)
	await await_frames(1)
	check(tour.at == 0 and tour.sfx.played.has(tour.events[0]), "it starts with the first event")
	tour.sfx.clock_ms = 0
	var guard: int = 0
	while not tour.over() and guard < 20000:
		tour.sfx.clock_ms += 100
		tour._process(0.1)
		guard += 1
	for ev: StringName in SfxTable.EVENTS:
		check(tour.sfx.played.has(ev), "the tour plays %s" % ev)
	check_eq(tour.sfx.played.get(&"lamp_lit", 0), SfxScene.LAMP_STEPS.size(), "the lamps up their scale")
	check_eq(tour.sfx.played.get(&"hammer_hit", 0), SfxScene.HAMMER_STEPS.size(), "and the blows at the anvil up theirs")
	for ev: StringName in [&"hit_second", &"hit_second_3"]:
		check_eq(tour.sfx.played.get(ev, 0), 3, "%s between two as ever" % ev)
		check_eq(SfxTour.SCALES[ev][0] + int(SfxTable.semitones(ev)), int(SfxTable.semitones(&"hit")), "%s: and those are as ever" % ev)
	check_between(guard * 0.1, 60.0, 240.0, "and takes less than four minutes")
	tour.go(3)
	tour.mark()
	check_eq(tour.marked, [tour.events[3]] as Array[StringName], "a marked event is kept for the end's list")
	tour.get_parent().remove_child(tour)
	tour.free()
	_sfx._enter_tree()


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	var s: Sfx = main.get_node(^"Sfx") as Sfx
	var scene: SfxScene = main.get_node(^"SfxScene") as SfxScene
	_sfx = s
	check(s.open and scene != null, "the game has both")
	for m: int in main.arenas:
		main.arenas[m].spawning = false
	main.spawn("cleric")
	var p: Player = main.player
	p.local_input = false
	var r: Rect2i = main.world.data.altar_rect
	p.teleport(Arena.spawn_feet(Vector2i(r.position.x + 1, r.end.y)))
	s.clock_ms = 1000000
	# a world just loaded or joined (not the one of the last look) is told its tier
	scene._data = null
	forget()
	var tier: int = main.world_progress().altar_tier
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main.world.altar_tier_changed()
	main.world.altar_moved.emit()
	scene._physics_process(TICK)
	main.world.altar_tier_changed()
	scene._physics_process(TICK)
	check(s.played.is_empty(), "told its altar's tier, nothing was raised: %s" % [heard()])
	main.world_progress().altar_tier = tier
	scene._physics_process(TICK)
	forget()
	# a refused key
	p.skill_refused.emit(0, Skills.HOLY_BURST, Skills.WHY_COOLDOWN)
	check_eq(count(&"refuse"), 1, "a refused skill knocks: %s" % [heard()])
	s.clock_ms += 1000
	p.potion_refused.emit("drink", "no")
	check_eq(count(&"refuse"), 2, "a refused potion too")
	for i: int in 6:
		s.clock_ms += 1000
		p.dash_refused.emit()
	check_eq(count(&"refuse"), 3, "Space hammered without the stamina: one knock while the line stands")
	main.hud._breathless_until = 0
	s.clock_ms += 1000
	p.dash_refused.emit()
	check_eq(count(&"refuse"), 4, "and one more once it is gone")
	# another map; awake at the altar after a death (the view is still far from there)
	forget()
	scene._map = Config.MAP_DUNGEON
	scene._physics_process(TICK)
	check_eq(count(&"stairs"), 1, "to another map: %s" % [heard()])
	p.vitals.life = Vitals.Life.DEAD
	scene._physics_process(TICK)
	s.clock_ms += 5000
	p.vitals.life = Vitals.Life.ALIVE
	scene._physics_process(TICK)
	scene._physics_process(TICK)
	check(count(&"revive") == 1 and count(&"stairs") == 1, "awake again, once: %s" % [s.played])
	# nightfall and dawn, once each
	main.day_clock.pinned = false
	main.day_clock.set_ticks(Config.DAY_TICKS - 1)
	scene._physics_process(TICK)
	forget()
	main.day_clock.set_ticks(Config.DAY_TICKS)
	for i: int in 5:
		s.clock_ms += 1000
		scene._physics_process(TICK)
	check_eq(count(&"nightfall"), 1, "nightfall, once")
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	for i: int in 5:
		s.clock_ms += 1000
		scene._physics_process(TICK)
	check_eq(count(&"dawn"), 1, "dawn, once")
	# loop 12-23: a session's too (the host's own clock; a guest's from the first hour it hears, which itself makes no sound)
	var role: NetSession.Role = main.net.role
	var client: SessionClient = main.net.client
	for as_role: NetSession.Role in [NetSession.Role.HOST, NetSession.Role.CLIENT] as Array[NetSession.Role]:
		main.net.role = as_role
		var what: String = "a guest" if as_role == NetSession.Role.CLIENT else "the host"
		main.day_clock.set_ticks(Config.DAY_TICKS)  # night already
		forget()
		if as_role == NetSession.Role.CLIENT:
			main.net.client = SessionClient.new(main.net)
			s.clock_ms += 1000
			scene._physics_process(TICK)
			main.net.client.hour = NetProtocol.WorldState.new()
			for i: int in 3:
				s.clock_ms += 1000
				scene._physics_process(TICK)
			check_eq(count(&"nightfall"), 0, "a guest that joins at night: no gong for a dusk it missed")
		main.day_clock.set_ticks(DayClock.cycle() - 1)
		s.clock_ms += 1000
		scene._physics_process(TICK)
		main.day_clock.set_ticks(Config.DAY_TICKS - 1)
		s.clock_ms += 1000
		scene._physics_process(TICK)
		forget()
		main.day_clock.set_ticks(Config.DAY_TICKS)
		for i: int in 3:
			s.clock_ms += 1000
			scene._physics_process(TICK)
		check_eq(count(&"nightfall"), 1, "%s hears nightfall, once" % what)
	main.net.role = role
	main.net.client = client
	scene._physics_process(TICK)
	# a prayer's lamps
	var pr: Prayer = main.shown_prayer()
	if check(pr != null, "the surface has its prayer"):
		forget()
		pr.phase = Prayer.Phase.TURNS
		scene._physics_process(TICK)
		check_eq(count(&"prayer_start"), 1, "a prayer starts: %s" % [heard()])
		for i: int in pr.lamps.size():
			s.clock_ms += 900
			pr.lamps[i] = Prayer.Lamp.OUT if i == 2 else Prayer.Lamp.LIT
			scene._physics_process(TICK)
		check(count(&"lamp_lit") == pr.lamps.size() - 1 and count(&"lamp_out") == 1, "each lamp, lit or failed: %s" % [s.played])
		s.clock_ms += 900
		pr.phase = Prayer.Phase.IDLE
		scene._physics_process(TICK)
		check_eq(count(&"prayer_end"), 1, "and its end")
	# the altar lifted, set down, raised; the far seal after it
	forget()
	var was: Rect2i = main.world.data.altar_rect
	main.world.altar_moved.emit()
	check_eq(count(&"altar_set"), 1, "the altar set down")
	main.world.data.altar_rect = Rect2i()
	main.world.altar_moved.emit()
	check_eq(count(&"altar_lift"), 1, "and lifted")
	main.world.data.altar_rect = was
	check(SurfaceGen.entrance2_rect(main.world.data).has_area(), "the world has its sealed entrance")
	for turn: Array in [[1, false, 1], [2, false, 0], [2, true, 1], [3, true, 0]]:  # to which tier, with a third way down or not, how many seals break
		var raised: int = turn[0]
		if turn[1] and not SurfaceGen.entrance3_rect(main.world.data).has_area():
			for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance3_spot(main.world.data), WorldData.PLACEABLE_ENTRANCE3):
				main.world.apply_edit(e)
			check(SurfaceGen.entrance3_rect(main.world.data).has_area(), "a third way down")
		s.clock_ms += 3000
		forget()
		main.world_progress().altar_tier = raised
		main.world.altar_tier_changed()
		main.world.show_altar_raise()
		main.world.hold_altar_raise(24)  # as Main's camera does for an altar off the screen
		scene._physics_process(TICK)
		check(main.world.altar.tier == mini(raised - 1, Altar.TIER_ART.size() - 1), "raised to %d: the old picture meanwhile" % raised)
		check(main.world.raise_view.age < 0 and count(&"altar_raise") == 0, "raised to %d: it waits for the camera %s" % [raised, heard()])
		main.world.raise_view.advance(-main.world.raise_view.age)
		scene._physics_process(TICK)
		scene._physics_process(TICK)
		check(count(&"altar_raise") == 1 and count(&"seal_break") == 0, "and is heard with its light: %s" % [heard()])
		await main.get_tree().create_timer(SfxScene.SEAL_AFTER + 0.2).timeout
		check_eq(count(&"seal_break"), turn[2], "then the far seal breaks, on its tier only (%s)" % [turn])
	# a door in the shown world, not in the hidden one
	forget()
	var c: Vector2i = Vector2i(r.position.x - 3, r.end.y + 2)
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.KIND_DOOR))
	s.clock_ms += 1000
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.KIND_DOOR_OPEN))
	check(count(&"build_wood") == 1 and count(&"door_open") == 1, "a door built and opened: %s" % [heard()])
	main.world.visible = false
	s.clock_ms += 1000
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.KIND_DOOR))
	check_eq(count(&"door_close"), 0, "a map nobody here looks at is silent")
	main.world.visible = true
	forget()
	check(not main.world.apply_edit(EditLog.WorldEdit.new(main.world.data.layers.size(), c, 1)) and s.played.is_empty(),
		"an edit on a layer that is none: refused, silent, no error")
	var bag_at: Vector2i = Vector2i(r.position.x - 3, r.end.y + 3)
	var lying: WorldData.Drop = WorldData.Drop.new(main.world.data.new_drop_id(), &"log", 5, ItemDB.Grade.NONE, bag_at * Config.TILE)
	main.world.apply_edit(EditLog.WorldEdit.drop_put(lying))
	check_eq(count(&"drop"), 1, "an item put on the ground")
	s.clock_ms += 1000
	lying.count = 2
	main.world.apply_edit(EditLog.WorldEdit.drop_put(lying))
	check_eq(count(&"drop"), 1, "some of it picked up: not again")
	# a joined client's bag is empty until the host's first message
	var own: Inventory = main.hud.inventory
	main.hud.inventory = Inventory.new()
	main.hud._sounds()
	forget()
	main.hud.inventory.add(&"bow", 1)
	main.hud.inventory.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
	main.hud._sounds()
	check(heard().is_empty(), "what it holds when it joins is not picked up: %s" % [heard()])
	main.hud.inventory.add(&"log", 1)
	main.hud._sounds()
	check_eq(heard(), [&"pickup"] as Array[StringName], "what comes after is")
	main.hud.inventory = own
	main.hud._sounds()
	_check_main_refusals(main, s, r)
	forget()
	main.hud.note("a note")
	check_eq(count(&"note"), 1, "a note in the HUD")
	main.hud._sounds()
	s.clock_ms += 1000
	p.inventory.add(&"log", 1)
	main.hud._sounds()
	check_eq(count(&"pickup"), 1, "one more in the bag: %s" % [heard()])


## Refused keys: the HUD says why with one knock, offline and in a session (Main._on_request_made, as this machine foresees the host); a tool's
## swing is heard itself.
func _check_main_refusals(main: Main, s: Sfx, altar: Rect2i) -> void:
	var p: Player = main.player
	var d: WorldData = main.world.data
	var held: Array[ItemStack] = p.inventory.slots.duplicate()
	p.inventory.slots.fill(null)
	p.inventory.add(&"stone_a", 1)
	main.open_crafting(Crafting.hand_station(main.current_map))
	s.clock_ms += 1000
	forget()
	check(not main.hud.crafting.recipes.is_empty(), "one stone: what stones make is shown")
	main.craft_row(0)
	check(heard() == [&"refuse"] and not main.hud.refused_now().is_empty(), "a craft without its inputs: %s" % [heard()])
	main.close_crafting()
	p.inventory.slots.assign(held)
	main.setup_prayer()
	s.clock_ms += 1000
	forget()
	p.skills.zeal_pct = 10
	p.skills.zeal_from_prayer = true
	p.skills.zeal_ticks = 600
	var t: Prayer.Tapped = main.prayer_tap(p)
	check(t != null and not t.ok() and count(&"refuse") == 1, "F at the altar, refused: %s %s" % [t.why if t != null else "?", s.played])
	p.skills.zeal_ticks = 0
	s.clock_ms += 1000
	forget()
	p.carrying_altar = true
	check(not main.travel(Config.MAP_DUNGEON) and count(&"refuse") == 1, "the stairs with the altar in hand")
	p.carrying_altar = false
	# a session's requests
	var at: Vector2i = Vector2i(altar.position.x - 12, altar.end.y + 8)
	p.teleport(Arena.spawn_feet(at))
	var c: Vector2i = at + Vector2i.LEFT
	for layer: int in [WorldData.Layer.WALL, WorldData.Layer.PLACEABLE, WorldData.Layer.VEGETATION, WorldData.Layer.FLOOR_PIECE]:
		d.set_value(layer, c, 0)
	for drop: WorldData.Drop in d.drops_at(c):
		d.drops.erase(drop.id)
	var put: EditLog.WorldEdit = EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), &"log", 1, ItemDB.Grade.NONE,
		c * Config.TILE + Vector2i(8, 8)))
	EditLog.apply_to_data(d, put)
	check_eq(_asked(main, s, NetProtocol.Op.PICKUP, c), 0, "a log, and room for it: nothing is refused")
	p.inventory.slots.fill(null)
	p.inventory.add(&"stone_a", 100000)
	check_eq(_asked(main, s, NetProtocol.Op.PICKUP, c), 1, "a log, and a full bag")
	EditLog.apply_to_data(d, EditLog.WorldEdit.drop_remove(put.drop_id))
	d.set_value(WorldData.Layer.WALL, c, Walls.KIND_ROCK)
	check_eq(_asked(main, s, NetProtocol.Op.DEMOLISH, c), 1, "a natural wall is not taken down")
	p.inventory.slots.fill(null)
	p.inventory.add(Farming.HOE, 1)
	main.hud._refused_until = 0
	check_eq(_asked(main, s, NetProtocol.Op.USE, c, RigData.Anim.HOE), 0, "a hoe against it: the swing is heard, no knock")
	check(not main.hud.refused_now().is_empty(), "and the HUD says why")
	d.set_value(WorldData.Layer.WALL, c, 0)
	# the sickle at a crop that is not ripe: field work, refused; with a heretic on it a blow, and nothing is said against it
	var floor_was: int = d.get_value(WorldData.Layer.FLOOR, c)
	d.set_value(WorldData.Layer.FLOOR, c, Terrain.SOIL)
	d.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_BUFF, 0).value())
	p.inventory.slots.fill(null)
	p.inventory.add(Farming.SICKLE, 1)
	var fight: Arena = main.arena_here()
	var foes: Array[HereticSim] = fight.heretics.duplicate()
	fight.heretics.clear()
	p.action_anim = RigData.Anim.SICKLE
	p.action_item = Farming.SICKLE
	p.action_cell = c
	p.action_aim = Combat.aim_code(Arena.spawn_feet(c) - p.sim_position)
	for stands: bool in [false, true]:
		if stands:
			fight.spawn_heretic(Arena.spawn_feet(c))
		main.hud.clear_refusal()
		_asked(main, s, NetProtocol.Op.USE, c, RigData.Anim.SICKLE, p.action_aim)
		check_eq(main.hud.refused_now().is_empty(), stands, "the sickle at a young crop, a heretic on it: %s ('%s')" % [stands, main.hud.refused_now()])
		check_eq(main._at_arms(p), stands, "and he is at arms: %s" % stands)
	p.action_anim = -1
	fight.heretics.assign(foes)
	d.set_value(WorldData.Layer.VEGETATION, c, 0)
	d.set_value(WorldData.Layer.FLOOR, c, floor_was)
	p.inventory.slots.assign(held)


## The knocks of the local player's request `op` on tile `c` in a session, aimed along `aim`.
func _asked(main: Main, s: Sfx, op: int, c: Vector2i, anim: int = -1, aim: int = 0) -> int:
	s.clock_ms += 1000
	forget()
	var f: NetProtocol.InputFrame = Main.request(op)
	f.cell = c
	f.anim = anim
	f.aim = aim
	main._on_request_made(f)
	return count(&"refuse")
