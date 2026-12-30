extends "res://tests/base_test.gd"
## docs/design/gear-late.md "빈손으로 다시" (Afresh): who begins and where, what ends it, the days and the names, the character's file, and the three places that
## tell of it (the notes, the gear window, the menu's new world).

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const ONCE: StringName = &"empty_handed"
const FAST: StringName = &"unstopped"
const PORT: int = 24873

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_afresh_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_check_who()
	_check_record()
	_check_file()
	_check_words()
	await _check_run()
	await _check_late()
	await _check_had_it()
	await _check_not_begun()
	await _check_ended()
	_check_menu()
	SaveWorldTest._remove_dir(_dir)
	return failures


## A character who has had the saint's relic in its hands and has nothing now (`class_id`'s).
func _sheet(class_id: String = "paladin") -> CharacterSave.Sheet:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "runner"
	c.class_id = class_id
	c.seen = [&"stone_a", Afresh.relic()]
	return c


func _check_who() -> void:
	check_eq([Config.AFRESH_BOSS, Afresh.relic()], [Config.CALL_SAINT, Config.SAINT_RELIC], "the saint's fall ends it, and who had his relic knows him")
	var c: CharacterSave.Sheet = _sheet()
	check(Afresh.knows(c) and Afresh.empty(c), "setup: he knows him and has nothing")
	c.seen = [Config.BOSS_RELIC, &"ingot_silver"]
	check(not Afresh.knows(c), "the leader's relic and silver: not the saint")
	c.stacks[4] = ItemStack.new(Config.SAINT_RELIC, 1, 0)
	check(Afresh.knows(c) and not Afresh.empty(c), "the relic in his bag: he knows him, and is not empty-handed")
	c = _sheet()
	c.stacks[Config.START_WEAPON_SLOT] = ItemStack.new(Combat.class_weapon("paladin"), 1, 0)
	c.stacks[6] = ItemStack.new(&"torch", Config.START_TORCHES, 0)
	check(Afresh.empty(c), "what a new character starts with is nothing")
	c.stacks[5] = ItemStack.new(&"torch", 1, 0)
	check(not Afresh.empty(c), "a torch more is something")
	for thing: Array in [[&"money", 1], [&"stone_a", 1], [&"sword_t1", 1], [&"bow", 1]]:
		var id: StringName = thing[0]
		var count: int = thing[1]
		c = _sheet()
		c.stacks[20] = ItemStack.new(id, count, 0)
		check(not Afresh.empty(c), "%s in the bag: not empty-handed" % id)
	c = _sheet()
	c.armor = ItemStack.new(&"armor_t1", 1, 0)
	check(not Afresh.empty(c), "a coat on: not empty-handed")
	c = _sheet()
	c.worn[0] = ItemStack.new(&"hat_t1", 1, 0)
	check(not Afresh.empty(c), "a hat on: not empty-handed")
	var p: WorldProgress = WorldProgress.new()
	p.defeat_boss()
	check(not Afresh.fell(p), "the leader fell: not yet")
	p.defeat_boss2()
	check(Afresh.fell(p), "the saint fell")


func _check_record() -> void:
	var most: int = Config.AFRESH_NAMES[FAST]
	check(Config.AFRESH_NAMES[ONCE] == 0 and most > 1, "one name for doing it, one for doing it in few days")
	var v: Vow = Vow.new()
	v.names = [&"few_wounds"]
	v.afresh = "w"
	check(v.done_afresh(most + 1) and v.names == ([&"few_wounds", ONCE] as Array[StringName]) and v.fewest == most + 1 and v.afresh.is_empty(), "a day too many: the first name, his record, and it is over")
	check(not v.done_afresh(most + 5) and v.fewest == most + 1, "slower: no name, the record stands")
	check(v.done_afresh(most) and v.shown() == FAST and v.fewest == most, "in time: the other name, shown at once")
	check(not v.done_afresh(2) and v.fewest == 2 and v.names.size() == 3, "both names had: the record goes on")
	v = Vow.new()
	check(v.done_afresh(WorldProgress.DAY_MAX) and v.fewest == CharacterSave.FIT_MAX, "more days than a file may hold")
	v = Vow.new()
	check(v.done_afresh(1) and v.known() == ([ONCE, FAST] as Array[StringName]), "at once in time: both")


func _check_file() -> void:
	var c: CharacterSave.Sheet = _sheet()
	check(not CharacterSave.encode(c).get_string_from_ascii().contains("deeds"), "nothing of it: no word in the file")
	c.vow.afresh = "home"
	c.vow.fewest = 7
	c.vow.names = [ONCE]
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	if not check(back.ok() and back.fitted.is_empty(), "it opens: %s %s" % [back.error, back.fitted]):
		return
	for v: Vow in [back.character.vow, c.vow.copy()] as Array[Vow]:
		check_eq([v.afresh, v.fewest, v.names], ["home", 7, c.vow.names], "as it was")
	check(CharacterSave.without_world(CharacterSave.encode(c), "other").is_empty(), "another world deleted: the file is as it was")
	var less: CharacterSave.Result = CharacterSave.read(CharacterSave.without_world(CharacterSave.encode(c), "home"))
	check(less.ok() and less.character.vow.afresh.is_empty() and less.character.vow.fewest == 7, "its world deleted: the run is over, the record stays")
	var root: Dictionary = JSON.parse_string(CharacterSave.encode(c).get_string_from_ascii())
	for bad: Dictionary in [{"fewest": 0}, {"fewest": -2}, {"fewest": "two"}, {"fewest": 1.5}, {"afresh": "home"}, {"afresh": {}}, {"afresh": {"world": "a/b"}}] as Array[Dictionary]:
		root["deeds"] = bad
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		check(got.ok() and got.character.vow.fewest == 0 and got.character.vow.afresh.is_empty() and got.fitted.size() == 1, "deeds %s: opened without it, with a note (%s)" % [bad, got.fitted])


func _check_words() -> void:
	var room: int = Hud.note_room(Vector2i(480, 270))
	for text: String in [NamesKo.afresh_begun(), NamesKo.AFRESH_OVER.format({"why": NamesKo.AFRESH_SESSION}), NamesKo.AFRESH_OVER.format({"why": NamesKo.AFRESH_ELSEWHERE}), NamesKo.afresh_done(120, 121), NamesKo.afresh_done(121, 120)] as Array[String]:
		check(UiText.width(text) <= room, "'%s': %d of %d px" % [text, UiText.width(text), room])
	check(NamesKo.afresh_done(4, 0) == NamesKo.afresh_done(4, 4) and not NamesKo.afresh_done(4, 0).contains("기록"), "the first time, or as fast as ever: the days alone")
	check(NamesKo.afresh_done(4, 6).contains("전 기록 6일") and NamesKo.afresh_done(6, 4).contains("가장 빠른 기록 4일"), "faster: than what; slower: than what")
	for fewest: int in [0, 99]:
		check(UiText.width(NamesKo.afresh_offer(fewest)) <= TitleMenu.TEXT_WIDTH and not NamesKo.afresh_offer(fewest).contains("{"), "the menu's line on one line: %s" % NamesKo.afresh_offer(fewest))
	var title: int = UiText.width(NamesKo.WORN_TITLE) + 6
	check(title + UiText.width(NamesKo.AFRESH_NOW.format({"n": 999})) <= WornPanel.WIDTH - 2 * WornPanel.PAD - InfoCard.RIM, "beside the gear window's title, on whatever day")
	for id: StringName in Config.AFRESH_NAMES:
		for class_id: String in Config.CLASS_WEAPONS:
			var v: Vow = Vow.new()
			v.fewest = 12
			for other: StringName in Config.VOWS.keys() + Config.DAY_NAMES.values() + Config.AFRESH_NAMES.keys():
				v.names.append(other)
			v.names.erase(id)
			v.names.append(id)
			var weapon: ItemStack = ItemStack.new(Vow.silver(class_id), 1, 0)
			var card: InfoCard.Content = InfoCard.of_names(v, weapon, class_id)
			check(card.says(NamesKo.AFRESH_FEWEST.format({"n": 12})) and InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BAG_MAX_H, "%s for the %s: its card with every other name fits (%d)" % [id, class_id,
				InfoCard.height_of(card, InfoCard.rows_of(card).size())])
			check(UiText.width(NamesKo.item_of_deed(weapon.id, 0, id, class_id)) <= WornPanel.NAME_ROOM, "%s: in the weapon's row" % NamesKo.item_of_deed(weapon.id, 0, id, class_id))
			check(not NamesKo.vow_asks(id, class_id).contains("{"), "all of it said: %s" % NamesKo.vow_asks(id, class_id))


func _write(c: CharacterSave.Sheet) -> void:
	var path: String = SaveStore.new(_dir).character_path(c.name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(CharacterSave.encode(c))
	f.close()


func _read() -> CharacterSave.Sheet:
	return CharacterSave.load_from(SaveStore.new(_dir).character_path("runner")).character


func _open(world: String, who: String = "runner", class_id: String = "", flags: PackedStringArray = []) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir, "--world=" + world, "--character=" + who, "--test-no-spawns", "--seed=7"] + ([] if class_id.is_empty() else ["--class=" + class_id])) + flags)
	add_node(main)
	await _pass(main, 4)
	main.player.local_input = false
	return main


## `n` frames and as many steps of the rules: a machine that draws quickly runs none between two frames.
func _pass(main: Main, n: int) -> void:
	var to: int = main._ticks_run + n
	await await_frames(n)
	for i: int in 60:
		if main._ticks_run >= to:
			break
		await tree.physics_frame


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _said(main: Main, text: String) -> int:
	return Array(main.hud._note_texts).filter(func(t: String) -> bool: return t.contains(text)).size()


## What is said of the run's end, in its order: each by itself, as soon as what stands has been read.
func _told(main: Main) -> Array[String]:
	var out: Array[String] = []
	for i: int in 4:
		var now: Array = Array(main.hud._note_texts).filter(func(t: String) -> bool: return t.begins_with("빈손으로 ") or t.contains("은 무기의 새 이름"))
		check(now.size() <= 1, "one at a time (%s)" % [main.hud._note_texts])
		out.append_array(now)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.hud.say_kept_back()
	return out


## Begun, left and come back to, done; and again, slower and faster.
func _check_run() -> void:
	_write(_sheet())
	var main: Main = await _open("first")
	var inv: Inventory = main.player.inventory
	check(main.vow.afresh == "first" and _said(main, NamesKo.afresh_begun()) == 1, "empty-handed in a world made now: begun, and told once (%s)" % main.hud._note_texts)
	check(inv.count_of(Combat.class_weapon("paladin")) == 1 and inv.count_of(&"torch") == Config.START_TORCHES and inv.selected == Config.START_WEAPON_SLOT, "with what a new character has, the weapon in hand: %s" % inv.describe())
	check(_read().vow.afresh == "first", "in his file at once")
	main.world_progress().day = 3
	main.hud.set_open(true)
	await _pass(main, 2)
	check(main.hud.worn.visible and main.hud.worn.run_said() == NamesKo.AFRESH_NOW.format({"n": 3}), "the bag open: the gear window says which day it is ('%s')" % main.hud.worn.run_said())
	main.hud.set_open(false)
	main.hud._note_texts.clear()
	await _pass(main, 3)
	check(main.hud._note_texts.is_empty(), "no word of a day gone by")
	_quit(main)
	main = await _open("first")
	check(main.vow.afresh == "first" and _said(main, "빈손") == 0 and main.world_progress().day == 3, "come back to it: it goes on, unsaid")
	main.world_progress().defeat_boss()
	await _pass(main, 2)
	check(main.vow.afresh == "first" and _said(main, "빈손") == 0, "the leader fell: it goes on")
	main.world_progress().day = 12
	main.world_progress().defeat_boss2()
	main.hud.note(NamesKo.SAINT_FELL)  # as his fight says it
	await _pass(main, 3)
	check(main.vow.afresh.is_empty() and main.vow.fewest == 12 and main.vow.names == ([ONCE] as Array[StringName]), "the saint fell on the twelfth day: done, a name (%s)" % [main.vow.names])
	check(main.hud.noting(NamesKo.SAINT_FELL) and _said(main, "빈손") == 0, "his fall is said, and not the run's end over it (%s)" % main.hud._note_texts)
	check_eq(_told(main), [NamesKo.afresh_done(12, 0), NamesKo.AFRESH_NAMED.format({"weapon": NamesKo.item_of_deed(&"sword_t2", 0, ONCE, "paladin")})], "told, one after the other: the days and the name")
	main.hud.set_open(true)
	await _pass(main, 2)
	check(main.hud.worn.visible and main.hud.worn.run_said().is_empty(), "the gear window says no day any more")
	var kept: Vow = _read().vow
	check(kept.afresh.is_empty() and kept.fewest == 12 and kept.names == main.vow.names, "and in his file")
	_quit(main)
	for row: Array in [["second", 15, 12, 1], ["third", 6, 6, 2], ["fourth", 5, 5, 2]]:
		var world: String = row[0]
		var day: int = row[1]
		var c: CharacterSave.Sheet = _sheet()
		c.vow = _read().vow
		var before: int = c.vow.fewest
		_write(c)
		main = await _open(world)
		check(main.vow.afresh == world, "%s: begun again" % world)
		main.hud._note_texts.clear()
		main.world_progress().day = day
		main.world_progress().defeat_boss2()
		await _pass(main, 3)
		var told: Array[String] = _told(main)
		check_eq([main.vow.fewest, main.vow.names.size(), told[0], told.size()], [row[2], row[3], NamesKo.afresh_done(day, before), 2 if world == "third" else 1], "%s: done on day %d (%s)" % [world, day, told])
		_quit(main)


## The game was closed as the saint fell: the world's file has it, the character's not yet. Opened again, it is done then.
func _check_late() -> void:
	var c: CharacterSave.Sheet = _sheet()
	c.vow.afresh = "fourth"  # he fell there on the fifth day
	_write(c)
	var main: Main = await _open("fourth")
	check(main.vow.fewest == 5 and _read().vow.fewest == 5 and _read().vow.afresh.is_empty(), "opened with the saint fallen: done, and in his file")
	check_eq(_told(main).slice(0, 1), [NamesKo.afresh_done(5, 0)], "and told")
	_quit(main)


## Who really had the relic and gave it to the altar: his file still says so, and the next new world begins it.
func _check_had_it() -> void:
	var main: Main = await _open("beaten", "runner2", "archer")
	var inv: Inventory = main.player.inventory
	check(not inv.has_seen(Afresh.relic()), "setup: he never had it")
	inv.clear()
	inv.add(Afresh.relic(), 1)
	inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null)] = null
	main.save_now("test")
	_quit(main)
	var c: CharacterSave.Sheet = CharacterSave.load_from(SaveStore.new(_dir).character_path("runner2")).character
	check(c != null and Afresh.knows(c) and Afresh.empty(c), "gone from his bag, his file knows it")
	main = await _open("beaten2", "runner2")
	check(main.vow.afresh == "beaten2", "and the next world begins it")
	_quit(main)


func _check_not_begun() -> void:
	var strange: CharacterSave.Sheet = _sheet()
	strange.seen = [&"stone_a"]
	var laden: CharacterSave.Sheet = _sheet()
	laden.stacks[3] = ItemStack.new(&"stone_a", 2, 0)
	for row: Array in [["who never beat him", strange], ["with two stones", laden]]:
		var c: CharacterSave.Sheet = row[1]
		_write(c)
		var main: Main = await _open("none_%d" % c.seen.size())
		check(main.vow.afresh.is_empty() and _said(main, "빈손") == 0 and main.player.inventory.count_of(&"torch") == 0 and main.player.inventory.count_of(Combat.class_weapon("paladin")) == 0,
			"%s: not begun, no word, and nothing given (%s)" % [row[0], main.player.inventory.describe()])
		_quit(main)
	var other: Main = await _open("lived_in", "Builder", "archer")
	_quit(other)
	_write(_sheet())
	var there: Main = await _open("lived_in")
	check(there.vow.afresh.is_empty() and _said(there, "빈손") == 0 and there.player.inventory.count_of(&"torch") == 0, "a world that was there already: not begun")
	_quit(there)
	var new_one: Main = await _open("newcomer", "newcomer", "miner")
	check(new_one.vow.afresh.is_empty() and _said(new_one, "빈손") == 0, "a character made just now: not begun")
	_quit(new_one)


func _check_ended() -> void:
	var c: CharacterSave.Sheet = _sheet()
	c.vow.afresh = "elsewhere"
	c.vow.fewest = 9
	c.stacks[3] = ItemStack.new(&"stone_a", 2, 0)
	_write(c)
	var main: Main = await _open("visit")
	check(main.vow.afresh.is_empty() and main.vow.fewest == 9 and _said(main, NamesKo.AFRESH_ELSEWHERE) == 1, "in another world: over, and why (%s)" % main.hud._note_texts)
	await _pass(main, 2)
	check(_read().vow.afresh.is_empty() and _read().vow.fewest == 9, "and in his file")
	# A session.
	main.vow.afresh = main.world_name
	main.hud._note_texts.clear()
	main.net.role = NetSession.Role.HOST
	main._watch_afresh()
	main.net.role = NetSession.Role.OFFLINE
	check(main.vow.afresh.is_empty() and _said(main, NamesKo.AFRESH_SESSION) == 1, "in a session: over, and why (%s)" % main.hud._note_texts)
	_quit(main)
	# The world of his run opened as a room, the saint fallen in it by then: over by that, and nothing done.
	c.vow.afresh = "fourth"
	_write(c)
	main = await _open("fourth", "runner", "", PackedStringArray(["--host=%d" % PORT]))
	for i: int in 600:
		if main.net.role == NetSession.Role.HOST and main.vow.afresh.is_empty():
			break
		await await_frames(1)
	check(main.net.role == NetSession.Role.HOST and Afresh.fell(main.world_progress()), "setup: he hosts the world the saint fell in")
	check_eq([main.vow.afresh, main.vow.fewest, _said(main, NamesKo.AFRESH_SESSION), _said(main, "이겼습니다")], ["", 9, 1, 0], "a room of it: over (%s)" % main.hud._note_texts)
	_quit(main)
	c.vow.afresh = "visit"
	_write(c)
	main = await _open("visit")
	# He dies: it goes on.
	main.vow.afresh = main.world_name
	main.hud._note_texts.clear()
	main.player.vitals.life = Vitals.Life.DOWN
	main.player.vitals.die_now()
	await _pass(main, 2)
	check(main.vow.afresh == main.world_name and _said(main, "빈손") == 0, "a death does not end it")
	_quit(main)
	# The world he ran in was deleted from the folder, and one of its name is made: with full hands that is no run.
	c.vow.afresh = "again"
	_write(c)
	main = await _open("again")
	check(main.vow.afresh.is_empty() and _said(main, "빈손") == 0, "a new world of the old one's name: the old run is over, without a word")
	_quit(main)
	c.vow.afresh = "old_run"
	c.stacks[3] = ItemStack.new(Combat.class_weapon("paladin"), 1, 0)
	c.stacks[4] = ItemStack.new(&"torch", 1, 0)
	_write(c)
	main = await _open("new_run")
	check(main.vow.afresh == "new_run" and _said(main, "빈손") == 1 and _said(main, NamesKo.afresh_begun()) == 1, "empty-handed into another new one: that is the run now, one line (%s)" % main.hud._note_texts)
	check(main.player.inventory.count_of(Combat.class_weapon("paladin")) == 1 and main.player.inventory.count_of(&"torch") == 1, "who brought his first weapon and a torch gets no second: %s" % main.player.inventory.describe())
	_quit(main)


func _check_menu() -> void:
	TitleMenu._booted = true  # the runner's own flags must not forward it to the game
	var t: TitleMenu = TitleMenu.new()
	t.options_override = CliOptions.parse(PackedStringArray(["--title", "--save-dir=" + _dir]))
	add_node(t)
	for row: Array in [[true, 0, false], [true, 7, false], [true, 7, true], [false, 0, false]]:
		var knows: bool = row[0]
		var fewest: int = row[1]
		var hosting: bool = row[2]
		var c: CharacterSave.Sheet = _sheet()
		c.vow.fewest = fewest
		if not knows:
			c.seen.clear()
		_write(c)
		t.picked_character = "runner"
		t.hosting = hosting
		t.show_screen(TitleMenu.Screen.NEW_WORLD)
		var shown: bool = knows and not hosting
		check_eq([t._world_afresh.visible, t._world_afresh.text], [shown, NamesKo.afresh_offer(fewest) if shown else ""], "a new world for one who %s, record %d, %s" % ["beat him" if knows else "did not", fewest, "a room" if hosting else "alone"])
	t.picked_character = "nobody"
	t.hosting = false
	t.show_screen(TitleMenu.Screen.NEW_WORLD)
	check(not t._world_afresh.visible, "a character made just now: no line")
	t.get_parent().remove_child(t)
	t.free()
