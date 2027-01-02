extends "res://tests/base_test.gd"
## docs/design/gear-late.md "오늘의 차림" (DayVow): which is the day's and for whom, its row at the relic bench, the two fights followed from their beginning to
## their end (Main._watch_day_vow), what it gives and when, and the character's file.

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const TICK: float = 1.0 / 60.0
const IRON_AMBUSH: StringName = &"ambush_in_iron"
const BARE_AMBUSH: StringName = &"ambush_bare"
const IRON_PACK: StringName = &"pack_in_iron"
const BARE_PACK: StringName = &"pack_bare"
const DRY_PACK: StringName = &"pack_dry"  # off: only who had taken it has it still

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_day_vow_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_table()
	_check_pick()
	_check_suits()
	_check_file()
	await _check_bench()
	await _check_told()
	await _check_ambush()
	await _check_bare()
	await _check_bare_pack()
	await _check_pack()
	await _check_begun_before()
	await _check_open_bench()
	await _check_no_dungeon()
	await _check_dens()
	SaveWorldTest._remove_dir(_dir)
	return failures


func _classes() -> Array[String]:
	var out: Array[String] = [Thief.ID]
	out.append_array(Config.CLASS_WEAPONS.keys())
	return out


func _check_table() -> void:
	var ids: Array = Config.DAY_VOWS.keys()
	var all: Array[Crafting.Recipe] = Crafting.recipes().slice(0, Crafting.index_of(&"ingot_third")).filter(func(r: Crafting.Recipe) -> bool: return not r.for_him() and not Config.SILVER_TOOL_BASE.has(r.output))  # the talents', the names' and the silver axe's came after them
	check_eq(all.slice(-ids.size()).map(func(r: Crafting.Recipe) -> StringName: return r.id), ids, "their rows come after every other, whose index a CRAFT sends")
	var inv: Inventory = Inventory.new()
	for id: StringName in ids:
		var r: Crafting.Recipe = Crafting.recipe(id)
		check(r.day and r.vow == id and r.station == Crafting.RELIC and r.inputs.is_empty() and not ItemDB.has(r.output) and r.sets_fight(), "%s: a row that takes nothing and makes nothing" % id)
		check(Element.CRYSTALS.has(r.icon()) and r.icon() == Vow.gives(id) and ItemIcons.texture_for(r.icon()) != null, "%s: shown by what it gives" % id)
		check(not Crafting.pinnable(r, "paladin") and not Crafting.makes_many(r) and Crafting.refusal(r, "paladin", inv).is_empty() and Crafting.stores(r, [WorldData.Chest.new(1)]).is_empty(), "%s: not pinned, not several, never short of anything" % id)
		check([Config.DAY_AMBUSH, Config.DAY_PACK].has(Vow.boss_of(id)) and Vow.of_day(id) and not Config.VOWS.has(id), "%s: a fight of the second dungeon's" % id)
		var asked: Array = NamesKo.DAY_HOWS.keys().filter(func(what: String) -> bool: return Vow.number(id, what, "paladin") > 0)
		check(asked.size() == 1 and NamesKo.vow_asks(id, "paladin").begins_with(NamesKo.DAY_HOWS[asked[0]]), "%s: one thing asked, and said" % id)
		for class_id: String in _classes():
			ItemDB.set_trial(class_id == Thief.ID)
			var card: InfoCard.Content = InfoCard.of_recipe(r, class_id, inv, null)
			var bare: bool = Vow.number(id, "bare", class_id) > 0
			check(card.says(NamesKo.DAY_BARE_WARNS) == bare and card.says(NamesKo.DAY_BARE_BREAKS) == bare, "%s for the %s: what it costs to go bare, and that it breaks" % [id, class_id])
			check(card.says(NamesKo.recipe_does(r, class_id)) and InfoCard.height_of(card, InfoCard.rows_of(card).size()) + (0 if bare else 2 * UiText.LINE) <= InfoCard.BESIDE_MAX_H, "%s for the %s: its card has room for what he holds and has done" % [id, class_id])
		ItemDB.set_trial(false)
	var days: Array[StringName] = DayVow.offered()
	for i: int in days.size():
		var next: StringName = days[(i + 1) % days.size()]
		check(Vow.boss_of(next) != Vow.boss_of(days[i]), "%s: the next day's is another fight" % days[i])
	check(not days.any(func(id: StringName) -> bool: return Vow.number(id, "dry", "paladin") > 0) and days.has(BARE_PACK) and days.has(BARE_AMBUSH), "none without a bottle any more: %s" % [days])
	for said: String in [NamesKo.DAY_BARE_WARNS, NamesKo.DAY_BARE_BREAKS, NamesKo.DAY_BARE_TAKEN, NamesKo.DAY_BARE_DRESSED, NamesKo.VOW_STRIP, NamesKo.VOW_WEAR] as Array[String]:
		check(UiText.width(said) <= Hud.note_room(Vector2i(480, 270)), "said on one line: %s" % said)
		for at: int in said.length():
			check(UiText.FONT.has_char(said.unicode_at(at)), "a sign the font has: %s" % said[at])
	for id: StringName in days:
		var most: String = NamesKo.day_now(id, "paladin", [&"armor_rare", 0, &"hat_t2", 0])
		check(UiText.width(most) < 280, "%s: its line fits between the corners (%d: %s)" % [id, UiText.width(most), most])
	check(Crafting.shown_recipes(Crafting.RELIC, inv).all(func(r: Crafting.Recipe) -> bool: return not r.day), "none is shown but by the panel's own word")
	check(Vow.number(&"of_later", "iron", "paladin") == 0 and Vow.boss_of(&"of_later").is_empty() and Vow.gives(&"few_wounds").is_empty(), "nothing of one that is none")


func _check_pick() -> void:
	var ids: Array = DayVow.offered()
	var any: Callable = func(_id: StringName) -> bool: return true
	for s: int in [1, 77, 12345]:
		var seen: Array[StringName] = []
		for turn: int in range(1, 2 * ids.size() + 1):
			seen.append(DayVow.pick(s, turn * Config.DAY_EVERY, any))
			for day: int in Config.DAY_EVERY:
				check_eq(DayVow.pick(s, turn * Config.DAY_EVERY + day, any), seen[-1], "seed %d turn %d: the same all its days" % [s, turn])
		for i: int in seen.size() - 1:
			check(seen[i] != seen[i + 1], "seed %d: not the same twice running" % s)
		check(ids.all(func(id: StringName) -> bool: return seen.count(id) == 2), "seed %d: each has its turn" % s)
		var other: StringName = DayVow.pick(s, 3 * Config.DAY_EVERY, func(id: StringName) -> bool: return id != seen[2])
		check(other != seen[2] and not other.is_empty(), "seed %d: one he cannot keep: another" % s)
		check(DayVow.pick(s, 3, func(_id: StringName) -> bool: return false).is_empty(), "seed %d: none he can keep: none" % s)
	# A row taken out of the days stays in the table: only no day is its own any more.
	var table: Dictionary[StringName, Dictionary] = Config.DAY_VOWS.duplicate(true)
	table[BARE_PACK]["off"] = 1
	var left: Array[StringName] = DayVow.offered(table)
	check(left.size() == ids.size() - 1 and not left.has(BARE_PACK) and ids.size() == Config.DAY_VOWS.keys().filter(func(id: StringName) -> bool: return not Config.DAY_VOWS[id].has("off")).size(), "one off: the others are offered")
	var days: Array = range(1, 2 * left.size() + 1).map(func(turn: int) -> StringName: return DayVow.pick(77, turn * Config.DAY_EVERY, any, left))
	check(left.all(func(id: StringName) -> bool: return days.count(id) == 2), "and each of them has its turn: %s" % [days])
	check(DayVow.pick(77, 1, any, [] as Array[StringName]).is_empty(), "all off: none")


static func _gear(id: StringName, durability: int = -1) -> ItemStack:
	var s: ItemStack = ItemStack.new(id, 1, 0)
	if durability >= 0:
		s.durability = durability
	return s


func _check_suits() -> void:
	for class_id: String in _classes():
		ItemDB.set_trial(class_id == Thief.ID)
		var iron: ItemStack = _gear(StringName(String(Combat.class_weapon(class_id)) + "_t1"))
		var silver: ItemStack = _gear(StringName(String(Vow.silver(class_id)) + "_fire"))
		var coat: ItemStack = _gear(&"armor_t1_earth")
		for row: Array in [[[], false, false], [[iron, coat], false, false], [[silver], false, false], [[silver, iron], false, false], [[silver, coat], true, false], [[silver, _gear(&"hat_t1")], true, false],
				[[silver, iron, coat], true, true], [[silver, iron, _gear(&"armor_t1", 0)], false, false], [[silver, iron, _gear(&"armor_t2"), _gear(&"hat_t1")], true, false]]:
			var some: Array = row[0]
			var has: Array[ItemStack] = []
			has.assign(some)
			check_eq([DayVow.suits(BARE_AMBUSH, class_id, has), DayVow.suits(IRON_PACK, class_id, has)], [row[1], row[2]], "%s with %s" % [class_id, has.map(func(s: ItemStack) -> StringName: return s.id)])
		ItemDB.set_trial(false)
	# Wherever it lies within reach: in the bag, on him, in a chest by the bench, in the chest of the set he put away, there still.
	var inv: Inventory = Inventory.new()
	inv.slots[3] = _gear(&"sword_t2")
	inv.slots[4] = ItemStack.new(&"stone_a", 5, 0)
	inv.put_on(Gear.PART_HAT, _gear(&"hat_t2"))
	var by_it: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	by_it.slots[0] = _gear(&"sword_t1")
	var far: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	far.slots[5] = _gear(&"armor_t1")
	far.slots[6] = _gear(&"armor_rare")
	var away: Suit = Suit.new()
	away.remember("w", 0, Vector2i.ZERO, Gear.PART_TOP + 1, &"armor_t1", 5)
	var names: Callable = func(has: Array[ItemStack]) -> Array: return has.map(func(s: ItemStack) -> StringName: return s.id)
	check_eq(names.call(DayVow.owned(inv, [by_it], away, far)), [&"sword_t2", &"hat_t2", &"sword_t1", &"armor_t1"], "all he can put on, and no more of that chest than his")
	check_eq(names.call(DayVow.owned(inv, [by_it], away, far, true)), [&"sword_t2", &"hat_t2", &"sword_t1", &"armor_t1", &"armor_rare"], "alone all of that chest is his")
	check_eq(DayVow.owned(inv, [by_it, far], away, far).size(), 5, "a chest by the bench: all of it, once")
	far.slots[5] = null
	check_eq(names.call(DayVow.owned(inv, [], away, far)), [&"sword_t2", &"hat_t2"], "gone from there: not his to put on")


func _check_file() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "Vower"
	c.class_id = "paladin"
	for i: int in 4:
		check(not c.vow.keep_day("home", i + 1), "day %d: no name yet" % (i + 1))
	check_eq([c.vow.days, c.vow.next_name(), c.vow.shown()], [4, 5, &""], "four of five")
	check(c.vow.keep_day("home", 9) and c.vow.shown() == Config.DAY_NAMES[5] and c.vow.next_name() == 12, "the fifth, days between them or not: a name")
	check(c.vow.done_lately("home", 9) and c.vow.done_lately("home", 9 + Config.DAY_EVERY - 1) and not c.vow.done_lately("home", 9 + Config.DAY_EVERY) and not c.vow.done_lately("away", 9), "done for so many days, in that world")
	check(not c.vow.done_lately("home", 9 - Config.DAY_EVERY), "a world put back to days before: no longer")
	# The most a file may hold, of days and of names: one more leaves it one that opens.
	var full: Vow = Vow.new()
	full.days = CharacterSave.FIT_MAX
	for i: int in CharacterSave.GIFTS_MAX:
		full.names.append(StringName("later_%d" % i))
	full.keep_day("home", WorldProgress.DAY_MAX)
	check(full.day_done == CharacterSave.FIT_MAX, "a day no file may hold")
	full.take(&"few_wounds", "home")
	full.keep()
	check(full.days == CharacterSave.FIT_MAX and full.names.size() == CharacterSave.GIFTS_MAX and full.taken.is_empty(), "no more than the file may hold: %d days, %d names" % [full.days, full.names.size()])
	full.days = 4
	check(not full.keep_day("home", 2) and full.days == 5 and full.names.size() == CharacterSave.GIFTS_MAX, "a day's name has no room either")
	c.vow.take(DRY_PACK, "home")
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	if not check(back.ok() and back.fitted.is_empty(), "it opens: %s %s" % [back.error, back.fitted]):
		return
	for v: Vow in [back.character.vow, c.vow.copy()] as Array[Vow]:
		check_eq([v.names, v.taken, v.days, v.day_world, v.day_done], [c.vow.names, DRY_PACK, 5, "home", 9], "as it was")
	check(CharacterSave.without_world(CharacterSave.encode(c), "other").is_empty(), "another world deleted: the file is as it was")
	var less: CharacterSave.Result = CharacterSave.read(CharacterSave.without_world(CharacterSave.encode(c), "home"))
	check(less.ok() and less.character.vow.days == 5 and less.character.vow.day_world.is_empty() and less.character.vow.taken.is_empty(), "its world deleted: a new one of its name has its own day, the days done stay")
	c.vow.drop()
	less = CharacterSave.read(CharacterSave.without_world(CharacterSave.encode(c), "home"))
	check(less.ok() and less.character.vow.day_world.is_empty() and less.character.vow.names.size() == 1, "with none held too")
	var root: Dictionary = JSON.parse_string(CharacterSave.encode(c).get_string_from_ascii())
	for row: Array in [[{"days": -1}, 0], [{"days": "five"}, 0], [{"days": 3, "today": 4}, 3], [{"days": 3, "today": {"world": "home"}}, 3], [{"days": 3, "today": {"day": 4}}, 3], [{"days": 2, "today": {"world": "../x", "day": 4}}, 2]]:
		root["deeds"] = row[0]
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		if check(got.ok(), "deeds %s: opened (%s)" % [row[0], got.error]):
			check_eq([got.character.vow.days, got.character.vow.day_world, got.fitted.is_empty()], [row[1], "", false], "deeds %s: what reads of it, and a note" % [row[0]])


func _open(name: String) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir, "--world=" + name, "--character=Dresser", "--class=paladin", "--test-no-spawns", "--seed=7"]))  # a world with a pack (DungeonSet.WIDE)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main.ensure_combat(Config.MAP_DUNGEON2)
	main.vow = Vow.new()
	main.hud.vow = main.vow
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	main.player.inventory.clear()
	for part: int in Gear.PARTS.size():
		main.player.inventory.put_on(part, null)
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _said(main: Main, text: String) -> bool:
	return Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains(text))


func _day_rows(main: Main) -> Array[Crafting.Recipe]:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	main.open_crafting(at)
	return main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.day)


## Turns the days till the row is that of `id`, and takes it.
func _take(main: Main, id: StringName, hushed: bool = true) -> bool:
	if main.current_map != Config.MAP_SURFACE:
		main.travel(Config.MAP_SURFACE)
	for i: int in Config.DAY_VOWS.size():
		var rows: Array[Crafting.Recipe] = _day_rows(main)
		if rows.size() == 1 and rows[0].vow == id:
			main.craft_row(main.hud.crafting.recipes.find(rows[0]))
			main.close_crafting()
			if hushed:
				main.hud._note_texts.clear()
			return check(main.vow.taken == id and not main.vow.begun, "setup: %s is taken" % id)
		main.close_crafting()
		main.world_progress().day += Config.DAY_EVERY
	return check(false, "setup: %s has its day" % id)


## Beside the bench the prompt says that there is one to be taken, till its window was open that day: no note, no row.
func _check_told() -> void:
	var main: Main = await _open("Told")
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	at.map = Config.MAP_SURFACE
	at.rect = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i(2, 0), Config.RELIC_BENCH_FOOTPRINT)
	var anvil: Crafting.StationAt = Crafting.StationAt.new()
	anvil.kind = Crafting.ANVIL
	anvil.map = at.map
	anvil.rect = at.rect
	var plain: String = NamesKo.station_prompt(Crafting.RELIC)
	var told: String = NamesKo.station_prompt(Crafting.RELIC, 0, 0, true)
	check(told.contains(NamesKo.DAY_ROW) and told != plain, "its words")
	var says: Callable = func() -> String:
		main._ticks_run += Main.ERRAND_LOOK_TICKS
		return main._prompt_at(at, p)
	inv.add(&"sword_t2", 1)
	inv.put_on(Gear.PART_TOP, null)
	check_eq(says.call(), plain, "nothing to change into: none to be taken")
	# the coat that makes one his lies in the chest by the bench, whose window was not open yet
	var d: WorldData = main.world.data
	var cell: Vector2i = at.rect.position + Vector2i(0, 2)
	for spot: Rect2i in [at.rect, Rect2i(cell, Config.CHEST_FOOTPRINT)] as Array[Rect2i]:
		d.put_placeable(spot, WorldData.PLACEABLE_RELIC if spot == at.rect else WorldData.PLACEABLE_CHEST)
	var chest: WorldData.Chest = d.chest_at(cell)
	chest.slots[0] = _gear(&"armor_t2")
	check(main._craft_chests(at).has(chest), "setup: a chest by the bench")
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER - 1
	check_eq(says.call(), plain, "the second dungeon is shut")
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	check_eq(says.call(), told, "one to be taken")
	check_eq(main._prompt_at(at, p), told, "the tick after as well, without another look")
	check(not main._prompt_at(anvil, p).contains(NamesKo.DAY_ROW), "the bench's alone")
	main.fresh_rows._fresh[&"few_wounds"] = Crafting.RELIC
	check_eq(says.call(), NamesKo.station_prompt(Crafting.RELIC, 0, main.fresh_rows.count(Crafting.RELIC)), "a new row before it")
	main.fresh_rows._fresh.clear()
	check_eq(says.call(), told, "and then it")
	main.open_crafting(at)
	check_eq(main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.day).size(), 1, "its window has the row")
	main.close_crafting()
	main.fresh_rows._fresh.clear()
	check_eq([main._prompt_at(at, p), says.call()], [plain, plain], "he has had it in view: no more that day")
	main.world_progress().day += Config.DAY_EVERY
	check_eq(says.call(), told, "another day's again")
	main.vow.take(BARE_PACK, main.world_name)
	check_eq(says.call(), plain, "one is taken")
	main.vow.drop()
	check_eq(says.call(), told, "setup: none again")
	_quit(main)


func _check_bench() -> void:
	var main: Main = await _open("Bench")
	var inv: Inventory = main.player.inventory
	var p: WorldProgress = main.world_progress()
	p.altar_tier = 0
	inv.add(&"sword_t2", 1)
	check(_day_rows(main).is_empty(), "the second dungeon is shut: none")
	p.altar_tier = Config.ENTRANCE2_TIER
	inv.clear()
	inv.add(&"sword_t1", 1)
	inv.put_on(Gear.PART_TOP, _gear(&"armor_t1"))
	check(_day_rows(main).is_empty(), "iron is his best: none")
	inv.add(&"sword_t2", 1)
	inv.add(ItemDB.MONEY, 80)
	var seen: Array[StringName] = []
	for i: int in DayVow.offered().size():
		var rows: Array[Crafting.Recipe] = _day_rows(main)
		if check(rows.size() == 1 and main.hud.crafting.recipes[-1] == rows[0], "day %d: one row, the last" % p.day):
			seen.append(rows[0].vow)
			check_eq(_day_rows(main)[0], rows[0], "day %d: looked at again it is the same" % p.day)
		p.day += Config.DAY_EVERY
	seen.sort()
	var ids: Array[StringName] = DayVow.offered()
	ids.sort()
	check_eq(seen, ids, "every one has its day")
	inv.put_on(Gear.PART_TOP, null)
	check(_day_rows(main).is_empty(), "no coat and no hat: none in iron, and nothing to take off")
	inv.add(&"armor_t2", 1)
	for i: int in ids.size():
		var rows: Array[Crafting.Recipe] = _day_rows(main)
		check(rows.size() == 1 and Vow.number(rows[0].vow, "bare", "paladin") > 0, "a silver coat: none in iron")
		p.day += Config.DAY_EVERY

	# Taken in silver: what to leave behind for one in iron; for the bare one when to undress, and nothing is to be left behind.
	inv.put_on(Gear.PART_TOP, _gear(&"armor_t1"))
	for id: StringName in [IRON_AMBUSH, BARE_PACK] as Array[StringName]:
		main.hud._note_texts.clear()
		if check(_take(main, id, false), "setup: %s taken" % id):
			check_eq([_said(main, "오늘의 차림이 깨집니다 · 은 검, 은 갑옷을 두고 가세요"), _said(main, NamesKo.DAY_BARE_TAKEN), _said(main, "두고 가세요")], [id == IRON_AMBUSH, id == BARE_PACK, id == IRON_AMBUSH],
				"%s: what to do is said as he takes it (%s)" % [id, main.hud._note_texts])
		main.vow.drop()

	# Taken: nothing goes, it is said, and the row says it is held.
	var row: Crafting.Recipe = _day_rows(main)[0]
	var panel: CraftingPanel = main.hud.crafting
	panel.selected = panel.recipes.find(row)
	check(panel.card(main.player).says(NamesKo.hint("day")), "its card: what a click does")
	inv.put_on(Gear.PART_HAT, _gear(&"hat_t2"))
	for id: StringName in DayVow.offered():
		panel.selected = panel.recipes.find(row)
		panel.recipes[panel.selected] = Crafting.recipe(id)
		var card: InfoCard.Content = panel.card(main.player)
		var bare: bool = Vow.number(id, "bare", "paladin") > 0
		check_eq([card.says(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(Vow.holding(IRON_AMBUSH, main.player))})), card.says(NamesKo.DAY_BARE_WARNS), card.says(NamesKo.DAY_BARE_BREAKS)], [not bare, bare, bare],
			"%s: what breaks it now, or what it costs; not what he wears at the bench" % id)
		check(card.says(NamesKo.recipe_does(Crafting.recipe(id), "paladin")) and card.says(NamesKo.day_count(main.vow)) != bare and InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: with all of it, it is no taller than a card may be" % id)
		panel.recipes[panel.selected] = row
	inv.put_on(Gear.PART_HAT, null)
	var bag: Array = inv.slots.map(func(s: ItemStack) -> String: return "" if s == null else "%s %d" % [s.id, s.count])
	main.craft_row(panel.selected)
	check_eq([main.vow.taken, main.vow.world, main.vow.begun], [row.vow, main.world_name, false], "taken")
	check_eq(inv.slots.map(func(s: ItemStack) -> String: return "" if s == null else "%s %d" % [s.id, s.count]), bag, "nothing goes in and nothing comes out")
	check(_said(main, NamesKo.day_now(row.vow, "paladin", [])) and _said(main, "다시 걸 수 있습니다"), "said: %s" % str(main.hud._note_texts))
	check(panel.recipes.has(row) and panel.card(main.player).says(NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe")), "its row stays and says so")
	main.craft_row(panel.recipes.find(row))
	check(main.vow.taken == row.vow and main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe"), "pressed again: refused")
	# A boss's goes over it, and it never over a boss's, another world's too.
	p.defeat_boss()
	check(_day_rows(main).size() == 1 and panel.vows.has(&"few_wounds"), "held, a boss's may be taken")
	var called: bool = p.boss2_defeated
	for id: StringName in [BARE_PACK, IRON_PACK]:
		main.vow.taken = id
		for beaten: bool in [false, true]:
			p.boss2_defeated = beaten  # then he may be called with the vow that asks for iron
			check_eq(main._plain_wanted(), id == IRON_PACK or p.can_call(Config.CALL_SAINT), "%s held, the saint beaten %s: whether the chest speaks of a plain set" % [id, beaten])
			main.net.role = NetSession.Role.HOST
			check_eq(main._plain_wanted(), id == IRON_PACK or p.can_call(Config.CALL_SAINT), "%s, the saint beaten %s, in a session too" % [id, beaten])
			main.net.role = NetSession.Role.OFFLINE
	p.boss2_defeated = called
	main.vow.taken = row.vow
	main.arenas.erase(Config.MAP_DUNGEON)
	main.ensure_combat(Config.MAP_DUNGEON)
	main.arenas[Config.MAP_DUNGEON].boss.sim.state = BossSim.State.DEAD
	_day_rows(main)
	main.craft_row(panel.recipes.find(Crafting.recipe(&"few_wounds")))
	check(main.vow.taken == &"few_wounds" and _said(main, NamesKo.DAY_LET_GO), "taken, and the day's let go of: %s" % str(main.hud._note_texts))
	check(_day_rows(main).is_empty(), "a boss's is held: the day's has no row")
	main.vow.world = "elsewhere"
	check(_day_rows(main).is_empty(), "nor when that was paid for in another world")
	main.vow.take(&"unburied", main.world_name)
	main.hud._note_texts.clear()
	check_eq(_day_rows(main).size(), 1, "the tomb's was not paid for: the day's may be taken in its place")
	var today: StringName = _day_rows(main)[0].vow
	main.craft_row(panel.recipes.find(Crafting.recipe(today)))
	check(main.vow.taken == today and _said(main, NamesKo.VOW_LET_GO_TOMB), "and he is told: %s" % str(main.hud._note_texts))
	main._take_vow(Crafting.recipe(&"unburied"))
	check(main.vow.taken == &"unburied" and _said(main, NamesKo.DAY_LET_GO), "and the other way about")
	main.vow.drop()
	check_eq(_day_rows(main).size(), 1, "it is over: the day's again")
	inv.clear()
	inv.add(&"sword_t2", 1)
	inv.add(&"hat_t1", 1)
	check(_day_rows(main).size() == 1 and panel.recipes.size() > 1 and not panel.selected_recipe().day and not panel.selected_recipe().tomb, "no money for a call: the window does not open on a row that costs nothing")
	# Done today, here.
	main.vow.keep_day(main.world_name, p.day)
	check(_day_rows(main).is_empty(), "done: no more today")
	p.day += Config.DAY_EVERY - 1
	check(_day_rows(main).is_empty(), "nor till its days are over, and nothing stands in its place")
	p.day -= Config.DAY_EVERY - 1
	p.day += Config.DAY_EVERY
	check_eq(_day_rows(main).size(), 1, "tomorrow there is another")
	# Every ambush room rests: its days have a pack.
	for place: Ambush.Place in main.arenas[Config.MAP_DUNGEON2].ambush.places:
		place.rest = 60
	for i: int in Config.DAY_VOWS.size():
		check(_day_rows(main).all(func(r: Crafting.Recipe) -> bool: return Vow.boss_of(r.vow) == Config.DAY_PACK), "no ambush to be had: none asked for")
		p.day += Config.DAY_EVERY
	# Held, the rooms at rest: it is still its row that is shown.
	main.vow.drop()
	for place: Ambush.Place in main.arenas[Config.MAP_DUNGEON2].ambush.places:
		place.rest = 0
	if _take(main, BARE_AMBUSH):
		for place: Ambush.Place in main.arenas[Config.MAP_DUNGEON2].ambush.places:
			place.rest = 60
		inv.slots.fill(null)
		check_eq(_day_rows(main).map(func(r: Crafting.Recipe) -> StringName: return r.vow), [BARE_AMBUSH], "the one he holds stays the day's")
	# One held since before it went off: the day's row is another, which goes over it.
	inv.add(&"sword_t2", 1)
	inv.add(&"hat_t1", 1)
	main.vow.take(DRY_PACK, main.world_name)
	var instead: Array[Crafting.Recipe] = _day_rows(main)
	if check(instead.size() == 1 and DayVow.offered().has(instead[0].vow) and main.vow.taken == DRY_PACK, "held though off: it stays his, and the day has a row"):
		main.craft_row(panel.recipes.find(instead[0]))
		check_eq(main.vow.taken, instead[0].vow, "and that may be taken for it")
	_quit(main)


## He steps on the middle of an ambush room that may be sprung.
func _spring(main: Main) -> Ambush:
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	if main.current_map != Config.MAP_DUNGEON2:
		main.travel(Config.MAP_DUNGEON2)
	a.elite_rest = 0
	a.spawning = true
	for place: Ambush.Place in a.ambush.places:
		place.rest = 0
	main.player.teleport(Arena.spawn_feet(a.ambush.places[0].floor.get_center()))
	main.camera.follow()
	for i: int in 4:
		main._physics_process(TICK)
	return a.ambush


## All of it comes, one after the other, and falls as it comes.
func _beat(main: Main) -> void:
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	for i: int in 40:
		a.ambush.next_in = mini(a.ambush.next_in, 1)
		for h: HereticSim in a.heretics.duplicate():
			a.hit_heretic(h, 9999)
		main._physics_process(TICK)
		if not a.ambush.on:
			main._physics_process(TICK)  # his vow is looked at before the arena's step
			return
	check(false, "setup: the ambush is over")


func _check_ambush() -> void:
	var main: Main = await _open("Ambush")
	var p: Player = main.player
	var inv: Inventory = p.inventory
	inv.add(&"sword_t2", 1)
	inv.add(&"sword_t1", 1)
	inv.put_on(Gear.PART_TOP, _gear(&"armor_t1"))
	if not _take(main, IRON_AMBUSH):
		_quit(main)
		return
	# On the way: told once as he comes down, a line only near a room that can be sprung, and what breaks it now in it.
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	var room: Rect2i = a.ambush.places[0].floor
	main.travel(Config.MAP_DUNGEON2)
	main._watch_day_vow()
	var silver: Array = [&"sword_t2", 0]
	check(_said(main, NamesKo.day_now(IRON_AMBUSH, "paladin", silver)) and NamesKo.day_now(IRON_AMBUSH, "paladin", silver).contains(NamesKo.item(&"sword_t2")), "told as he comes down, with the silver he has: %s" % str(main.hud._note_texts))
	check(main.hud.tomb_line.is_empty(), "and no line by the stairs")
	main.hud._note_texts.clear()
	p.teleport(Arena.spawn_feet(room.position))
	main._watch_day_vow()
	check(main.hud.tomb_line == NamesKo.day_now(IRON_AMBUSH, "paladin", silver) and main.hud._note_texts.is_empty(), "at the room: its line, and not told twice")
	inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t2")] = null
	main._watch_day_vow()
	check(main.hud.tomb_line == NamesKo.day_now(IRON_AMBUSH, "paladin", []) and main.hud.tomb_line.contains(NamesKo.DAY_HOWS["iron"]), "put away: what it asks (%s)" % main.hud.tomb_line)
	check(UiText.width(main.hud.tomb_line) < 280, "it fits between the corners")
	for place: Ambush.Place in a.ambush.places:
		place.rest = 60
	main.hud.tomb_line = ""
	main._watch_day_vow()
	check(main.hud.tomb_line.is_empty() and not main.vow.begun, "a room at rest: none")

	# Won: what it gives, once.
	var fire: int = inv.count_of(&"crystal_fire")
	_spring(main)
	check(a.ambush.on and main.vow.begun and main._day_on and not main.hud.tomb_line.is_empty(), "sprung: it has begun")
	_beat(main)
	check_eq([main.vow.taken, main.vow.days, main.vow.day_world, main.vow.day_done], [&"", 1, main.world_name, main.world_progress().day], "won: done today")
	check(inv.count_of(&"crystal_fire") == fire + 1 and _said(main, NamesKo.day_kept(IRON_AMBUSH, false)), "its crystal (%s)" % str(main.hud._note_texts))
	main._join_save(false)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(SaveStore.new(_dir).character_path("Dresser"))
	var file: CharacterSave.Result = CharacterSave.read(bytes)
	check(file.ok() and file.character.vow.days == 1 and bytes.get_string_from_ascii().count("crystal_fire") > 0, "in the file at once, with its crystal: closing the game gives no second one (%s)" % file.error)
	check(main.hud.tomb_line.is_empty() and main.vow.names.is_empty(), "no line any more, no name yet")
	_spring(main)
	_beat(main)
	check(inv.count_of(&"crystal_fire") == fire + 1 and main.vow.days == 1, "another ambush gives nothing more")

	# What breaks it, and that it may be taken again on the same day.
	inv.add(&"sword_t2", 1)
	var worn: int = inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t2")
	var kept: ItemStack = inv.slots[worn]
	for how: String in ["held", "worn", "fell", "gone", "closed"]:
		inv.slots[worn] = kept
		main.world_progress().day += Config.DAY_EVERY
		if not _take(main, BARE_AMBUSH if how == "worn" else IRON_AMBUSH):
			break
		var coat: ItemStack = inv.put_on(Gear.PART_TOP, null) if how == "worn" else inv.armor
		var day: int = main.world_progress().day
		inv.slots[worn] = null
		p.bottles_used += 1  # on his way: none of the fight's
		main._watch_day_vow()
		_spring(main)
		check(main.vow.begun and main._day_on, "%s: setup, begun" % how)
		main.hud._note_texts.clear()
		match how:
			"held":
				inv.slots[worn] = kept
			"worn":
				inv.put_on(Gear.PART_TOP, coat)
			"fell":
				p.vitals.life = Vitals.Life.DOWN
			"gone":
				main.travel(Config.MAP_SURFACE)
			"closed":
				main._day_on = false  # opened again from the file: only "begun" is in it
		main._watch_day_vow()
		p.vitals.life = Vitals.Life.ALIVE
		var why: String = NamesKo.VOW_WHY["gone" if how == "closed" else how].format({"held": NamesKo.held([&"sword_t2", 0]), "worn": "철 갑옷을"})
		check(main.vow.taken.is_empty() and main.vow.days == 1 and _said(main, NamesKo.DAY_BROKEN.format({"why": why})), "%s: broken, and why: %s" % [how, str(main.hud._note_texts)])
		inv.slots[worn] = kept
		a.heretics.clear()
		a.ambush.emptied()
		for place: Ambush.Place in a.ambush.places:
			place.rest = 0
		check(_take(main, BARE_AMBUSH if how == "worn" else IRON_AMBUSH) and main.world_progress().day == day, "%s: taken again the same day" % how)
		main.vow.drop()

	# The last ones could not get in: neither won nor broken. A bag with no room; the fifth, its name.
	inv.slots[worn] = kept
	main.world_progress().day += Config.DAY_EVERY
	main.vow.days = 4
	if _take(main, IRON_AMBUSH):
		inv.slots[worn] = null
		_spring(main)
		a.ambush.waiting.clear()
		a.ambush.shut_out = Config.AMBUSH_SHUT_OUT
		for i: int in 2:
			main._physics_process(TICK)
		check(main.vow.taken == IRON_AMBUSH and not main.vow.begun and main.vow.days == 4 and _said(main, NamesKo.DAY_UNDECIDED), "kept out: it does not count, and holds (%s)" % str(main.hud._note_texts))
		for i: int in inv.size():
			if inv.slots[i] == null or inv.slots[i].id == &"crystal_fire":
				inv.slots[i] = ItemStack.new(&"pickaxe_t1", 1, 0)
		var lay: int = a.data.drops.size()
		_spring(main)
		_beat(main)
		var fires: Array = a.data.drops.values().filter(func(d: WorldData.Drop) -> bool: return d.item == &"crystal_fire" and d.cell() == Aim.feet_cell(p.sim_position))
		check(main.vow.days == 5 and fires.size() == 1 and a.data.drops.size() > lay and _said(main, NamesKo.day_kept(IRON_AMBUSH, true)), "no room: at his feet (%s)" % str(main.hud._note_texts))
		check(main.vow.shown() == Config.DAY_NAMES[5] and _said(main, NamesKo.VOWS[Config.DAY_NAMES[5]]), "the fifth: a name")
	_quit(main)


## A new pack stands in the second dungeon, far from him; nobody moves but by the test.
func _pack(main: Main) -> Roamers:
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	if main.current_map != Config.MAP_DUNGEON2:
		main.travel(Config.MAP_DUNGEON2)
	var r: Roamers = a.roamers
	a.heretics.clear()
	r.lead = a.spawn_heretic(Arena.spawn_feet(r.stops[0].get_center()), HereticSim.HOUND, true)
	r.others.clear()
	for i: int in Config.ROAM_PACK:
		r.others.append(a.spawn_heretic(Arena.spawn_feet(r.stops[0].get_center() + Vector2i(i + 1, 0)), HereticSim.HOUND, false))
	r.packs += 1
	r.den = Roamers.dens(a.data, r.stops)[0] if Roamers.may_come(a.data) else Rect2i()
	return r


## In armour to the room or the pack, and there out of it: only a fight that began with none on counts, and it is broken by putting any on.
func _check_bare() -> void:
	var main: Main = await _open("Bare")
	var p: Player = main.player
	var inv: Inventory = p.inventory
	inv.add(&"sword_t2", 1)
	inv.put_on(Gear.PART_TOP, _gear(&"armor_t2"))
	inv.put_on(Gear.PART_HAT, _gear(&"hat_t1", 0))
	if not _take(main, BARE_AMBUSH):
		_quit(main)
		return
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	main.travel(Config.MAP_DUNGEON2)
	main._watch_day_vow()
	check(_said(main, "벗을 것: 은 갑옷 등 2개"), "told as he comes down, a broken hat with it: %s" % [main.hud._note_texts])
	p.teleport(Arena.spawn_feet(a.ambush.places[0].floor.position))
	main._watch_day_vow()
	check(main.hud.tomb_line.contains("벗을 것: 은 갑옷 등 2개"), "and by the room (%s)" % main.hud.tomb_line)

	# Its marks: on what he wears till the fight, on all armour in the bag in it; and no armour is better for him, in the bag or a chest.
	main._watch_firsts()
	var kinds: int = 0
	for id: StringName in ItemDB.ids():
		var s: ItemStack = ItemStack.new(id, 1, ItemDB.normalize_grade(id))
		main.hud.mark_vow(BARE_AMBUSH, false)
		check(main.hud.vow_mark(s).is_empty() and main.hud.vow_against(s) == Gear.is_armor(id), "%s: carried it does nothing" % id)
		main.hud.mark_vow(BARE_AMBUSH, true)
		check_eq(main.hud.vow_mark(s), NamesKo.VOW_WEAR if Gear.is_armor(id) else "", "%s: in the fight" % id)
		kinds += int(Gear.is_armor(id))
	check(kinds > 4, "there are such pieces: %d" % kinds)
	main._watch_firsts()
	check_eq([main.hud.vow_mark(inv.armor), main.hud.vow_mark(inv.piece(Gear.PART_HAT)), main.hud.vow_mark(inv.slots[0])], [NamesKo.VOW_STRIP, NamesKo.VOW_STRIP, ""], "what he wears is marked")
	inv.slots[5] = _gear(&"armor_rare")
	var shut: bool = main.hud.open
	main.hud.open = true
	check(main.hud.better_slots().is_empty(), "no better coat for him now")
	main.vow.taken = &""
	main._watch_firsts()
	inv.put_on(Gear.PART_TOP, null)
	check_eq(main.hud.better_slots(), [5], "setup: it is one without the vow")
	inv.put_on(Gear.PART_TOP, _gear(&"armor_t2"))
	main.vow.taken = BARE_AMBUSH
	main.hud.open = shut

	# Sprung with it on: that one is none, he is told once, and taking it off in it does not help; the next one counts.
	main.hud._note_texts.clear()
	_spring(main)
	check(a.ambush.on and not main.vow.begun and main.vow.taken == BARE_AMBUSH and _said(main, NamesKo.DAY_BARE_DRESSED), "in armour: it does not begin (%s)" % [main.hud._note_texts])
	main.hud._note_texts.clear()
	var top: ItemStack = inv.put_on(Gear.PART_TOP, null)
	var hat: ItemStack = inv.put_on(Gear.PART_HAT, null)
	_beat(main)
	check(main.vow.taken == BARE_AMBUSH and not main.vow.begun and main.vow.days == 0 and not _said(main, "차림"), "won: nothing for it, and not said again (%s)" % [main.hud._note_texts])
	a.heretics.clear()
	inv.slots[6] = top
	_spring(main)
	p.bottles_used += 1
	main._physics_process(TICK)
	check(main.vow.begun and main.hud.tomb_line.contains(NamesKo.DAY_HOWS["bare"]), "bare: begun, with armour in the bag and a drink in it (%s)" % main.hud.tomb_line)
	main._watch_firsts()
	check_eq(main.hud.vow_mark(top), NamesKo.VOW_WEAR, "the coat in the bag is marked now")
	var earth: int = inv.count_of(&"crystal_earth")
	_beat(main)
	check(main.vow.taken.is_empty() and main.vow.days == 1 and inv.count_of(&"crystal_earth") == earth + 1, "won: its crystal (%s)" % [main.hud._note_texts])

	# The hat on again in the last tick: broken, though it is won.
	main.world_progress().day += Config.DAY_EVERY
	if _take(main, BARE_AMBUSH):
		a.heretics.clear()
		_spring(main)
		check(main.vow.begun, "setup: begun")
		inv.put_on(Gear.PART_HAT, hat)
		_beat(main)
		check(main.vow.taken.is_empty() and main.vow.days == 1 and _said(main, NamesKo.DAY_BROKEN.format({"why": "철 모자를 입었습니다"})), "a broken hat too: %s" % [main.hud._note_texts])
	_quit(main)


## A pack may see him first: he still has till the first blow at it to take it off.
func _check_bare_pack() -> void:
	var main: Main = await _open("BarePack")
	var p: Player = main.player
	var inv: Inventory = p.inventory
	inv.add(&"sword_t2", 1)
	inv.put_on(Gear.PART_TOP, _gear(&"armor_t2"))
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	for how: String in ["in time", "too late", "at one blow"]:
		main.world_progress().day += Config.DAY_EVERY
		inv.put_on(Gear.PART_TOP, _gear(&"armor_t2"))
		if not _take(main, BARE_PACK):
			break
		var days: int = main.vow.days
		var r: Roamers = _pack(main)
		r.lead.pos = p.sim_position + Vector2(200, 0)
		main._watch_day_vow()
		main.hud._note_texts.clear()
		if how != "at one blow":
			r.lead.has_target = true
			for i: int in 3:
				main._watch_day_vow()
			check(not main.vow.begun and main.vow.taken == BARE_PACK and main.hud.tomb_line.contains("벗을 것: 은 갑옷") and main.hud._note_texts.is_empty(), "%s: after him, still in armour: the line (%s)" % [how, main.hud.tomb_line])
		if how == "too late":
			a.hit_heretic(r.others[0], 1)
			main._watch_day_vow()
			check(_said(main, NamesKo.DAY_BARE_DRESSED) and not main.vow.begun, "%s: he struck one of them in armour" % how)
			inv.put_on(Gear.PART_TOP, null)
		elif how == "in time":
			inv.put_on(Gear.PART_TOP, null)
			main._watch_day_vow()
			check(main.vow.begun and main._day_on, "%s: off, and it begins" % how)
		a.hit_heretic(r.lead, 9999)
		r.step(a, [p] as Array[Player])
		main._watch_day_vow()
		check_eq([main.vow.days, main.vow.taken, _said(main, NamesKo.DAY_BARE_DRESSED)], [days + 1, &"", false] if how == "in time" else [days, BARE_PACK, true], "%s: whether it was kept (%s)" % [how, main.hud._note_texts])
		if how != "in time":
			inv.put_on(Gear.PART_TOP, null)
			r = _pack(main)
			r.lead.has_target = true
			main._watch_day_vow()
			check(main.vow.begun, "%s: the next pack counts" % how)
			main.vow.drop()
			main._watch_day_vow()
	_quit(main)


## Vow `id` was taken before it went off (no bench has it any more).
func _hold(main: Main, id: StringName) -> void:
	main.travel(Config.MAP_SURFACE)
	main.vow.drop()
	main._watch_day_vow()
	main.vow.take(id, main.world_name)
	main._vow_told = 0


## The one without a bottle, held from before: it is still kept and still broken as it was.
func _check_pack() -> void:
	var main: Main = await _open("Pack")
	var p: Player = main.player
	p.inventory.add(&"sword_t2", 1)
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	if not check(a.roamers.stops.size() > 1, "setup: this world has a pack"):
		_quit(main)
		return
	_hold(main, DRY_PACK)
	p.vitals.buff_ticks = 600
	var r: Roamers = _pack(main)
	p.teleport(DungeonGen.arrival_point(a.data))
	main._watch_day_vow()
	var hears: bool = DayVow.near(DRY_PACK, DayFights.of(a), p.sim_position, 0)
	check(not main.vow.begun and main.hud.tomb_line.is_empty() != hears, "nobody has seen him: not begun")
	r.lead.pos = p.sim_position + Vector2(200, 0)
	main._watch_day_vow()
	check(main.hud.tomb_line.contains("지금 어김"), "it is heard: the line, and the drink that still works (%s)" % main.hud.tomb_line)
	p.vitals.buff_ticks = 0
	r.others[0].has_target = true
	main._watch_day_vow()
	check(main.vow.begun and main._day_on, "one of them is after him: begun")
	r.others[0].has_target = false
	for i: int in 3:
		main._watch_day_vow()
	check(main._day_on and main.vow.taken == DRY_PACK and not main.hud.tomb_line.is_empty(), "they lost him: still the same fight")
	p.vitals.buff_ticks = 60
	main._watch_day_vow()
	check_eq(main.vow.taken, DRY_PACK, "what works on him is not what he drank")
	p.vitals.buff_ticks = 0
	# Given up (walled in): no end of it. The next one's leader falls, the other alive.
	r._over()
	main.hud._note_texts.clear()
	main._watch_day_vow()
	check(main.vow.taken == DRY_PACK and not main.vow.begun and _said(main, NamesKo.DAY_UNDECIDED), "a pack no more: neither won nor broken")
	r = _pack(main)
	r.lead.has_target = true
	main._watch_day_vow()
	check(main.vow.begun, "another: begun again")
	var ice: int = p.inventory.count_of(&"crystal_ice")
	var packs: int = r.beaten
	main.hud._note_texts.clear()
	a.hit_heretic(r.lead, 9999)
	r.step(a, [p] as Array[Player])
	check(r.beaten == packs + 1 and r.lead == null, "the leader fell: one beaten")
	main._watch_day_vow()
	check(main.vow.taken.is_empty() and main.vow.days == 1 and p.inventory.count_of(&"crystal_ice") == ice + 1, "won")
	check(_said(main, "무리의 굴:") and _said(main, "오늘의 차림을 해냈습니다"), "where they come from and what he did, both still to be read: %s" % [main.hud._note_texts])
	# Struck down before any of them saw him: won all the same, and not in what it forbids.
	for drinks: bool in [false, true]:
		main.world_progress().day += Config.DAY_EVERY
		p.vitals.buff_ticks = 0
		_hold(main, DRY_PACK)
		r = _pack(main)
		main._watch_day_vow()
		p.vitals.buff_ticks = 60 if drinks else 0
		a.hit_heretic(r.lead, 9999)
		r.step(a, [p] as Array[Player])
		main._watch_day_vow()
		check_eq([main.vow.taken, main.vow.days], [&"", 2], "at one blow, %s" % ("a drink working: broken" if drinks else "won"))
	# And what he uses in it.
	p.vitals.buff_ticks = 0
	_hold(main, DRY_PACK)
	r = _pack(main)
	r.lead.has_target = true
	main._watch_day_vow()
	p.bottles_used += 1
	main._watch_day_vow()
	check(main.vow.taken.is_empty() and main.vow.days == 2 and _said(main, NamesKo.VOW_WHY["drank"]), "a drink: broken (%s)" % [main.hud._note_texts])
	_quit(main)


## The packs' dens cleansed one after another: the last of them gone, their vow is no row any more, and one held goes without a word once no pack is about.
func _check_dens() -> void:
	var main: Main = await _open("Dens")
	main.player.inventory.add(&"sword_t2", 1)
	main.player.inventory.add(&"armor_t2", 1)
	var d: WorldData = main.worlds[Config.MAP_DUNGEON2].data
	var dens: Array[Rect2i] = Roamers.dens(d, QuietRooms.roams(d.world_seed, d.size, d.map_id))  # not the tomb's room
	if not check(dens.size() > 1 and Roamers.may_come(d), "setup: dens") or not _take(main, BARE_PACK):
		_quit(main)
		return
	var half_a_second: Callable = func() -> void:
		for i: int in Main.DAY_MARK_LOOK_TICKS:
			main._ticks_run += 1
			main._watch_day_vow()
	var r: Roamers = _pack(main)
	for i: int in dens.size():
		half_a_second.call()
		check(main.vow.taken == BARE_PACK and Roamers.may_come(d), "%d of %d cleansed: still his" % [i, dens.size()])
		for y: int in range(dens[i].position.y, dens[i].end.y):
			for x: int in range(dens[i].position.x, dens[i].end.x):
				d.set_value(WorldData.Layer.CORRUPTION, Vector2i(x, y), 0)
	check(not Roamers.may_come(d), "setup: all cleansed")
	main.hud._note_texts.clear()
	half_a_second.call()
	check(main.vow.taken == BARE_PACK, "one is about still: he may win it")
	r.lead = null
	r.others.clear()
	main.vow.begun = false
	main._day_on = false
	main._vow_unsaved = false
	half_a_second.call()
	check(main.vow.taken.is_empty() and main._vow_unsaved, "none about, none to come: let go of")
	check(main.hud._note_texts.is_empty() and main.vow.days == 0, "without a word, and it is no day of his (%s)" % [main.hud._note_texts])
	for i: int in Config.DAY_VOWS.size():
		check(_day_rows(main).all(func(row: Crafting.Recipe) -> bool: return Vow.boss_of(row.vow) == Config.DAY_AMBUSH), "no pack is asked for here any more")
		main.world_progress().day += Config.DAY_EVERY
	# Nor is an ambush's let go of while its rooms rest.
	if _take(main, BARE_AMBUSH):
		for place: Ambush.Place in main.arenas[Config.MAP_DUNGEON2].ambush.places:
			place.rest = 60
		half_a_second.call()
		check(main.vow.taken == BARE_AMBUSH, "an ambush's waits for its rooms")
	# Held from yesterday, nobody below yet since the game was opened.
	main.vow.take(BARE_PACK, main.world_name)
	main.travel(Config.MAP_SURFACE)
	main.arenas.erase(Config.MAP_DUNGEON2)
	half_a_second.call()
	check(main.vow.taken.is_empty(), "known before he goes down")
	main.vow.take(BARE_PACK, "elsewhere")
	half_a_second.call()
	check_eq(main.vow.taken, BARE_PACK, "another world's is that world's")
	main.vow.drop()
	_quit(main)


## The relic bench stands beside him where he is: the rows, and the day's taken while he fights below.
func _take_here(main: Main, id: StringName) -> void:
	var rows: Array[Crafting.Recipe] = _day_rows(main)
	if check(rows.size() == 1 and rows[0].vow == id, "setup: %s may be taken here (%s)" % [id, rows.map(func(r: Crafting.Recipe) -> StringName: return r.vow)]):
		main.craft_row(main.hud.crafting.recipes.find(rows[0]))
	main.close_crafting()
	main.hud._note_texts.clear()


## Turns the days till vow `id` is the day's.
func _turn_to(main: Main, id: StringName) -> void:
	for i: int in Config.DAY_VOWS.size():
		if main._day_vow() != id:
			main.world_progress().day += Config.DAY_EVERY


## A fight begun before the vow was taken counts for nothing, whatever becomes of it, and not a word is said of it; the next one does.
func _check_begun_before() -> void:
	var main: Main = await _open("Before")
	var p: Player = main.player
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	p.inventory.add(&"sword_t2", 1)
	p.inventory.add(&"armor_t2", 1)
	# The ambush: three of the four fallen, then taken. And broken in the middle of one, taken again.
	for broken: bool in [false, true]:
		_turn_to(main, BARE_AMBUSH)
		if broken:
			main.travel(Config.MAP_DUNGEON2)
			_take_here(main, BARE_AMBUSH)
		_spring(main)
		p.inventory.put_on(Gear.PART_TOP, _gear(&"armor_t2"))
		main._physics_process(TICK)
		p.inventory.put_on(Gear.PART_TOP, null)
		check(a.ambush.on and main.vow.taken.is_empty(), "setup: an ambush, no vow on it (broken %s)" % broken)
		_take_here(main, BARE_AMBUSH)
		main._watch_day_vow()
		check(main.vow.taken == BARE_AMBUSH and not main.vow.begun and main.hud._note_texts.size() == 1, "broken %s: taken in the middle of it, it has not begun (%s)" % [broken, main.hud._note_texts])
		main.hud._note_texts.clear()
		_beat(main)
		main._physics_process(TICK)
		check(main.vow.taken == BARE_AMBUSH and not main.vow.begun and main.vow.days == int(broken) and not _said(main, "다짐"), "broken %s: won, and no word of it (%s)" % [broken, main.hud._note_texts])
		a.heretics.clear()
		_spring(main)
		check(main.vow.begun, "broken %s: the next one counts" % broken)
		_beat(main)
		check(main.vow.taken.is_empty() and main.vow.days == int(broken) + 1, "broken %s: and is won" % broken)
		main.world_progress().day += Config.DAY_EVERY
	# Another of the day's in place of the one whose fight is on: that fight is not the new one's.
	_turn_to(main, BARE_AMBUSH)
	_take_here(main, BARE_AMBUSH)
	_spring(main)
	check(main.vow.begun and main._day_on, "setup: begun")
	_turn_to(main, BARE_PACK)
	main.hud._note_texts.clear()
	_take_here(main, BARE_PACK)
	main._watch_day_vow()
	check(main.vow.taken == BARE_PACK and not main.vow.begun and not main._day_on and not _said(main, NamesKo.DAY_UNDECIDED), "another taken in the fight: nothing is on (%s)" % str(main.hud._note_texts))
	main.vow.drop()
	a.ambush.emptied()
	# The pack: hurt, short of one, or whole though after him already, as he takes it.
	var tick: Array[Player] = [p]
	for how: String in ["hurt", "short", "whole"]:
		main.world_progress().day += Config.DAY_EVERY
		var r: Roamers = _pack(main)
		var days: int = main.vow.days
		var lead: HereticSim = r.lead
		lead.pos = p.sim_position + Vector2(200, 0)
		lead.has_target = true
		match how:
			"hurt":
				a.hit_heretic(lead, lead.hp - 1)
			"short":
				a.hit_heretic(r.others[0], 9999)
				r.step(a, tick)
				check(r.others.size() == Config.ROAM_PACK - 1, "setup: one less of them")
		main.travel(Config.MAP_SURFACE)
		if not _take(main, BARE_PACK):
			break
		main.travel(Config.MAP_DUNGEON2)
		lead.pos = p.sim_position + Vector2(200, 0)
		main._watch_day_vow()
		main.hud._note_texts.clear()
		main.hud.tomb_line = ""
		main._watch_day_vow()
		check_eq([main.vow.begun, main.hud.tomb_line.is_empty()], [how == "whole", how != "whole"], "%s: whether it has begun, and a line" % how)
		a.hit_heretic(lead, 9999)
		r.step(a, tick)
		main._watch_day_vow()
		var words: Array = Array(main.hud._note_texts).filter(func(t: String) -> bool: return not t.begins_with("무리의 굴:"))  # that is said whatever he took
		check_eq([main.vow.days, words.is_empty()], [days + int(how == "whole"), how != "whole"], "%s: whether it was kept, and a word (%s)" % [how, main.hud._note_texts])
		if how == "whole":
			break
		r = _pack(main)
		a.hit_heretic(r.others[0], 1)
		main._watch_day_vow()
		check(main.vow.begun, "%s: the next pack counts, from the first blow on" % how)
		a.hit_heretic(r.lead, 9999)
		r.step(a, tick)
		main._watch_day_vow()
		check_eq(main.vow.days, days + 1, "%s: and is won" % how)
	_quit(main)


## The bench stays open while the world goes on: a row that is not the day's any more takes nothing.
func _check_open_bench() -> void:
	var main: Main = await _open("Open")
	var p: Player = main.player
	p.inventory.add(&"sword_t2", 1)
	p.inventory.add(&"sword_t1", 1)  # and with this and the coat he can keep them all: no two days the same
	p.inventory.add(&"armor_t1", 1)
	if not _take(main, BARE_PACK):
		_quit(main)
		return
	main.world_progress().day += Config.DAY_EVERY  # the next day's is another
	var r: Roamers = _pack(main)
	r.lead.has_target = true
	main._watch_day_vow()
	var rows: Array[Crafting.Recipe] = _day_rows(main)
	check(main.vow.begun and rows.size() == 1 and rows[0].vow != BARE_PACK, "setup: yesterday's is fought for, today's row on the open bench")
	main.arenas[Config.MAP_DUNGEON2].hit_heretic(r.lead, 9999)
	r.step(main.arenas[Config.MAP_DUNGEON2], [p] as Array[Player])
	main._watch_day_vow()
	check(main.vow.days == 1 and main.crafting_open() and main.hud.crafting.recipes.all(func(x: Crafting.Recipe) -> bool: return not x.day), "kept: the open bench has no more for today")
	main._take_day(rows[0])
	check(main.vow.taken.is_empty(), "nor does that row give another")
	# A dawn over the open bench: yesterday's row brings up today's.
	main.world_progress().day += Config.DAY_EVERY
	rows = _day_rows(main)
	main.world_progress().day += Config.DAY_EVERY
	main.craft_row(main.hud.crafting.recipes.find(rows[0]))
	var now: Array[Crafting.Recipe] = main.hud.crafting.recipes.filter(func(x: Crafting.Recipe) -> bool: return x.day)
	check(main.vow.taken.is_empty() and now.size() == 1 and now[0] != rows[0], "yesterday's row pressed after the dawn: today's is there instead")
	main.craft_row(main.hud.crafting.recipes.find(now[0]))
	check(main.vow.taken == now[0].vow, "and may be taken")
	# Broken with the bench open: it may be taken again at once.
	main._vow_broken("gone", null)
	main.craft_row(main.hud.crafting.recipes.find(now[0]))
	check(main.vow.taken == now[0].vow, "broken: taken again without shutting the bench (%s)" % main.hud.refused_now())
	_quit(main)


## A guest who lost his host plays on alone in a world whose dungeons he never had.
func _check_no_dungeon() -> void:
	var main: Main = await _open("Lost")
	main.player.inventory.add(&"sword_t2", 1)
	main.player.inventory.add(&"armor_t2", 1)
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		var old: GameWorld = main.worlds[map]
		main.arenas.erase(map)
		main.combat_views.erase(map)
		main.worlds.erase(map)
		old.get_parent().remove_child(old)
		old.free()
		main.add_dungeon(false, map)
		check(main.worlds[map].data == null, "setup: dungeon %d has nothing in it" % map)
		main.hud.chest.suit.remember(main.world_name, Config.MAP_DUNGEON, Vector2i.ZERO, Gear.PART_TOP + 1, &"armor_t1", 5)
		check(_day_rows(main).is_empty() == (map == Config.MAP_DUNGEON2) and main.crafting_open(), "dungeon %d never seen: the bench opens" % map)
		main.close_crafting()
	main.vow.take(DRY_PACK, main.world_name)
	main._watch_day_vow()
	check(not main.vow.begun, "the vow he came with waits")
	_quit(main)
