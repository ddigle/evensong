extends "res://tests/base_test.gd"
## docs/design/gear-late.md "나", the first piece (Vow): the bench's rows (the plain call first, a vow's under it, in a session too (tests/test_vow_session.gd), none once done), a CRAFT index
## that means what it did, what breaks a vow and when, the name it leaves on the silver weapon, and the character's file.

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const TICK: float = 1.0 / 60.0
const FEW: StringName = &"few_wounds"
const ASIDE: StringName = &"stepped_aside"
const TOMB: StringName = &"unburied"

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_vow_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_dir)
	_check_table()
	_check_rules()
	for wide: bool in [true, false] as Array[bool]:  # the tomb's has numbers of its own in wide dungeons
		Vow.wide = wide
		_check_words()
	_check_file()
	await _check_named()
	await _check_seen()
	await _check_played()
	await _check_saint()
	await _check_lowered()
	await _check_marks()
	await _check_again()
	await _check_tomb()
	SaveWorldTest._remove_dir(_dir)
	return failures


func _check_table() -> void:
	var all: Array[Crafting.Recipe] = Crafting.recipes().slice(0, Crafting.index_of(&"ingot_third")).filter(func(r: Crafting.Recipe) -> bool: return not r.day and not r.for_him() and not Config.SILVER_TOOL_BASE.has(r.output))  # those came after: test_day_vow
	var first: int = all.size() - Config.VOWS.size() - all.filter(func(r: Crafting.Recipe) -> bool: return r.moves()).size()
	for i: int in all.size():
		var after: bool = i >= first + Config.VOWS.size()
		check(all[i].vow.is_empty() == (i < first or after) and all[i].moves() == after, "row %d (%s): the vows' come after every other, whose index a CRAFT sends, and the moved elements after them" % [i, all[i].id])
	for id: StringName in Config.VOWS:
		var r: Crafting.Recipe = Crafting.recipe(id)
		if Vow.boss_of(id) == Config.TOMB_ROOT:
			check(r.vow == id and r.tomb and r.call.is_empty() and r.station == Crafting.RELIC, "%s: the tomb's" % id)
			check(r.inputs.is_empty(), "%s: for nothing" % id)
			check(not Crafting.pinnable(r, "paladin") and not Crafting.makes_many(r) and NamesKo.VOWS.has(id) and NamesKo.VOW_ASKS.has(id), "%s: its words" % id)
			continue
		var plain: Crafting.Recipe = Crafting.recipe(Vow.boss_of(id))
		check(r != null and r.vow == id and r.call == plain.id and r.station == plain.station, "%s: calls its boss" % id)
		check_eq([r.inputs.size(), r.inputs[0].item, r.inputs[0].count], [1, plain.inputs[0].item, plain.inputs[0].count], "%s: at the plain call's price" % id)
		check(not Crafting.pinnable(r, "paladin") and NamesKo.VOWS.has(id) and NamesKo.VOW_ASKS.has(id), "%s: its words" % id)


func _classes() -> Array[String]:
	var out: Array[String] = [Thief.ID]
	out.append_array(Config.CLASS_WEAPONS.keys())
	return out


func _check_rules() -> void:
	var r: FightRecord = FightRecord.new()
	var most: int = Vow.number(FEW, "blows", "paladin")
	check(most > 0 and Vow.number(FEW, "near", "paladin") == 0 and Vow.number(&"of_later", "blows", "paladin") == 0, "its numbers; none of what it does not ask")
	r.add(7, FightRecord.Did.BLOWS, most)
	r.add(8, FightRecord.Did.BLOWS, 99)
	check_eq([Vow.broken(FEW, r, 7, "paladin"), Vow.missed(FEW, r, 7, "paladin")], ["", ""], "as many blows as it allows, and another's are his")
	r.add(7, FightRecord.Did.BLOWS)
	check_eq([Vow.broken(FEW, r, 7, "paladin"), Vow.missed(FEW, r, 7, "paladin")], ["blows", "blows"], "one more")
	r.ticks = Vow.number(ASIDE, "ticks", "paladin")
	check_eq([Vow.broken(ASIDE, r, 7, "paladin"), Vow.missed(ASIDE, r, 7, "paladin")], ["", "near"], "in time: what is still to be done breaks nothing till it is won")
	r.add(7, FightRecord.Did.NEAR, Vow.number(ASIDE, "near", "paladin"))
	check_eq(Vow.missed(ASIDE, r, 7, "paladin"), "", "done at the last tick")
	r.ticks += 1
	check_eq(Vow.broken(ASIDE, r, 7, "paladin"), "ticks", "a tick late")
	for class_id: String in _classes():
		ItemDB.set_trial(class_id == Thief.ID)  # his blades are in his own game's table only
		var silver: StringName = Vow.silver(class_id)
		check(ItemDB.has(silver) and Vow.names_it(silver, class_id, FEW) and Vow.names_it(StringName(String(silver) + "_fire"), class_id, FEW), "%s: his silver one, an element on it or not" % class_id)
		for other: StringName in [StringName(String(Combat.class_weapon(class_id)) + "_t1"), &"armor_t2", &"hat_t2", &"planks", &""] as Array[StringName]:
			check(not Vow.names_it(other, class_id, FEW), "%s: not %s" % [class_id, other])
	check(not Vow.names_it(&"sword_t2", "archer", FEW), "not another class's")
	ItemDB.set_trial(false)


func _check_words() -> void:
	var bloated: FightRecord = FightRecord.new()
	bloated.pack = Config.TOMB_TURNS.find([HereticSim.BLOATED])
	if not Vow.wide:
		check_eq([Vow.blows(TOMB, "miner", bloated), Vow.blows(TOMB, "archer", bloated), Vow.blows(TOMB, "miner", FightRecord.new()), Vow.blows(TOMB, "miner"), Vow.blows(&"remembers_iron", "miner", bloated)], [1, 2, 5, 5, 4],
			"the tomb's vow with the bloated in it, with the hounds, at the bench; no boss's goes by that")
	var bar: int = Hud.BOSS_BAR.x + 60
	for id: StringName in Config.VOWS:
		for class_id: String in _classes():
			var r: FightRecord = FightRecord.new()
			var line: String = NamesKo.vow_now(id, r, 1, class_id)
			check(UiText.width(line) <= bar and not line.contains("{"), "%s: the line under the bar is no wider than it and its signs (%d: %s)" % [id, UiText.width(line), line])
			for text: String in [NamesKo.vow_asks(id, class_id), NamesKo.recipe_does(Crafting.recipe(id), class_id)] as Array[String]:
				check(not text.is_empty() and not text.contains("{") and not text.contains(" 0"), "%s: %s" % [id, text])
			# A name and no more, for the weapon he has and never another: whose and which.
			var put_on: String = "%s에 '%s' 이름만 붙습니다" % [NamesKo.item(Vow.silver(class_id)), NamesKo.VOWS[id]]
			check(NamesKo.recipe_does(Crafting.recipe(id), class_id).contains(put_on) and NamesKo.vow_does(NamesKo.VOW_DOES_SHORT, Crafting.recipe(id), class_id).contains("'%s' 이름만 붙" % NamesKo.VOWS[id]), "%s: %s" % [id, put_on])
			for why: String in NamesKo.VOW_WHY:
				check(not NamesKo.vow_broken(id, why, r, 1, class_id).contains("{"), "%s broken: %s" % [id, NamesKo.vow_broken(id, why, r, 1, class_id)])
			if Vow.boss_of(id) == Config.TOMB_ROOT:
				for turn: int in Config.TOMB_TURNS.size():
					r.pack = turn
					var most: int = Vow.blows(id, class_id, r)
					check(most > 0 and (Vow.wide or most <= Vow.number(id, "blows", class_id)) and (NamesKo.vow_asks(id, class_id).contains("%d번" % most) or NamesKo.vow_asks(id, class_id).contains("(%s %d, " % [NamesKo.VOW_PACKS.get(turn, ""), most]))
						and NamesKo.vow_now(id, r, 1, class_id).contains("0/%d" % most)
						and NamesKo.vow_broken(id, "blows", r, 1, class_id).contains("%d번째" % (most + 1)), "%s, the %s, pack %d: %d in its card, on its line and as it breaks" % [id, class_id, turn, most])
				check(range(1, Config.TOMB_TURNS.size()).all(func(turn: int) -> bool: return NamesKo.VOW_PACKS.has(turn)), "a word for each of them")
			var taken: String = NamesKo.VOW_TAKEN_TOMB if Vow.boss_of(id) == Config.TOMB_ROOT else NamesKo.VOW_TAKEN
			check(UiText.width(taken.format({"asks": NamesKo.vow_asks(id, class_id)})) <= Hud.note_room(Vector2i(480, 270)), "%s: said on one line" % id)
			for said: String in [line, NamesKo.VOW_TAKEN, NamesKo.VOW_KEPT, NamesKo.VOW_BROKEN, NamesKo.recipe_does(Crafting.recipe(id), class_id)] as Array[String]:
				for at: int in said.length():
					check(UiText.FONT.has_char(said.unicode_at(at)), "a sign the font has: %s" % said[at])
			var card: InfoCard.Content = InfoCard.of_recipe(Crafting.recipe(id), class_id, Inventory.new(), null)
			check(card.title.ends_with(NamesKo.recipe_label(Crafting.recipe(id))), "%s: the card goes by its row's name: %s" % [id, card.title])
			check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: its card is no taller than the others" % id)
		check(not NamesKo.VOWS[id].ends_with("은"), "%s 은 검: not the same sound twice" % NamesKo.VOWS[id])
	for id: StringName in Config.DAY_NAMES.values():
		check(not NamesKo.VOWS[id].ends_with("은") and NamesKo.vow_asks(id, "paladin").contains(str(Config.DAY_NAMES.find_key(id))), "%s: a name, and for how many days" % id)
	check_eq(NamesKo.item_of_deed(&"sword_t2", 0, FEW, "paladin"), NamesKo.VOWS[FEW] + " " + NamesKo.item(&"sword_t2", 0), "the silver sword by its deed")
	check_eq(NamesKo.item_of_deed(&"sword_t2", 0, &"of_later", "paladin"), NamesKo.item(&"sword_t2", 0), "one this build has no word for: the sword's own name")


func _check_file() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "Vower"
	c.class_id = "paladin"
	check(not CharacterSave.encode(c).get_string_from_ascii().contains("deeds"), "none: no word of it in the file")
	c.vow.names = [&"of_later", FEW, &"of_later_too"] as Array[StringName]
	c.vow.take(ASIDE, "home")
	c.vow.begun = true
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	if not check(back.ok() and back.fitted.is_empty(), "it opens: %s %s" % [back.error, back.fitted]):
		return
	var v: Vow = back.character.vow
	check_eq([v.names, v.taken, v.world, v.begun], [c.vow.names, ASIDE, "home", true], "as it was written, a later build's among them")
	check(v.shown() == FEW and not back.character.kept.has("deeds"), "the last one this build knows is shown")
	# The world it was taken in is deleted: a new one of its name is no place for it. What was done stays his.
	check(CharacterSave.without_world(CharacterSave.encode(c), "other").is_empty(), "another world deleted: the file is as it was")
	var less: CharacterSave.Result = CharacterSave.read(CharacterSave.without_world(CharacterSave.encode(c), "home"))
	check(less.ok() and less.fitted.is_empty() and less.character.vow.taken.is_empty() and less.character.vow.names == c.vow.names, "its world deleted: the vow goes with it (%s)" % [less.fitted])
	c.vow.names.clear()
	check(not CharacterSave.without_world(CharacterSave.encode(c), "home").get_string_from_ascii().contains("deeds"), "with nothing done: no word of it is left")
	c.vow.names = [&"of_later", FEW, &"of_later_too"] as Array[StringName]
	var root: Dictionary = JSON.parse_string(CharacterSave.encode(c).get_string_from_ascii())
	for row: Array in [[3, 0], [{"names": "few_wounds"}, 0], [{"names": [FEW, 4, "Few", FEW, ""]}, 1], [{"names": [FEW], "taken": 7}, 1],
			[{"names": [FEW], "taken": {"vow": ASIDE}}, 1], [{"taken": {"vow": ASIDE, "world": "home", "begun": "yes"}}, 0], [{"taken": {"vow": "", "world": "home"}}, 0]]:
		root["deeds"] = row[0]
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		if check(got.ok(), "deeds %s: opened (%s)" % [row[0], got.error]):
			check_eq([got.character.vow.names.size(), got.character.vow.taken, got.fitted.is_empty()], [row[1], &"", false], "deeds %s: what reads of it, and a note" % [row[0]])


## The weapon's row in the worn gear's panel: by its deed, and a click (the controller's too) takes the next of its names.
func _check_named() -> void:
	var v: Vow = Vow.new()
	v.names.assign([&"of_later", FEW, ASIDE, &"of_later_too"])
	var seen: Array[StringName] = []
	for i: int in 3:
		seen.append(v.shown())
		v.turn(&"sword_t2", "paladin")
	check_eq([seen, v.names.size(), v.names.has(&"of_later")], [[ASIDE, FEW, ASIDE] as Array[StringName], 4, true], "each has its turn, a later build's stay")
	for class_id: String in _classes():
		ItemDB.set_trial(class_id == Thief.ID)
		for item: StringName in [Vow.silver(class_id), StringName(String(Vow.silver(class_id)) + "_earth")] as Array[StringName]:
			for id: StringName in Config.VOWS.keys() + Config.DAY_NAMES.values():
				var row: WornPanel = WornPanel.new()
				var p: Player = Player.new()
				p.setup(WorldData.new(), class_id, Vector2.ZERO)
				row.visible = true
				row._who = p
				row._weapon = ItemStack.new(item, 1, 0)
				check(not row.named().has_area() and row.called(row._weapon) == NamesKo.item(item, 0), "%s: no deed: its own name" % item)
				row.vow.names.assign([id])
				check(row.named().has_area() and row.called(row._weapon).begins_with(NamesKo.VOWS[id]) and UiText.width(row.called(row._weapon)) <= WornPanel.NAME_ROOM,
					"%s by %s in its row: %s" % [item, id, row.called(row._weapon)])
				row._weapon = ItemStack.new(StringName(String(Combat.class_weapon(class_id)) + "_t1"), 1, 0)
				check(not row.named().has_area(), "%s: the iron one is not" % class_id)
				row.free()
				p.free()
	ItemDB.set_trial(false)
	var main: Main = await _open()
	main.vow.names.assign([FEW])
	main.player.inventory.slots[main.player.inventory.selected] = ItemStack.new(&"sword_t2", 1, 0)
	main.hud.set_open(true)
	main.hud._process(TICK)
	var at: Vector2 = Vector2(main.hud.worn.named().get_center())
	main.hud.hover_at(at)
	check(main.hud.card_now() != null and main.hud.card_now().says(NamesKo.DEED_DONE.format({"asks": NamesKo.vow_asks(FEW, "paladin")})) and not main.hud.card_now().says(NamesKo.hint("rename")), "one name: what it was, none to choose")
	main.vow.names.assign([FEW, ASIDE])
	check(main.hud.card_now().says(NamesKo.hint("rename")) and main.hud.card_now().says(NamesKo.DEED_OTHERS % NamesKo.VOWS[FEW]), "two: the other, and how")
	main.hud._process(TICK)
	var drawn: String = main.hud.worn._seen
	check(main.hud._part_clicked(at) and main.vow.shown() == FEW, "a click takes the other")
	main.hud._process(TICK)
	check(main.hud.worn._seen != drawn and main.hud.worn.called(main.hud.worn._weapon).begins_with(NamesKo.VOWS[FEW]), "and its row is drawn again")
	check(main.hud.pad_targets().has(main.hud.worn.named()), "the controller can stand on it")
	Pad.on = true
	main.hud._pad_stand(main.hud.worn.named())
	main.hud.pad_click(false)
	Pad.on = false
	check_eq(main.vow.shown(), ASIDE, "and its press is a click")
	check(main.save_now("test"), "saved")
	_quit(main)
	main = await _open()
	check_eq(main.hud.vow.shown(), ASIDE, "opened again: the one chosen")
	main.vow.names.clear()
	main.save_now("test")
	_quit(main)


func _hands(main: Main, id: StringName) -> InfoCard.Content:
	var inv: Inventory = main.player.inventory
	for slot: int in inv.size():
		inv.slots[slot] = null
	if not id.is_empty():
		inv.slots[inv.selected] = ItemStack.new(id, 1, 0)
	main._watch_firsts()
	main._look_for_next()
	main.hud.set_open(true)
	main.hud._process(TICK)
	var row: Rect2i = main.hud.worn.named()
	if not row.has_area():
		return null
	main.hud.hover_at(Vector2(row.get_center()))
	var card: InfoCard.Content = main.hud.card_now()
	main.hud.set_open(false)
	return card


## The row under the next step's line, once he had all of the silver: the name he can go for now with its price, a talent that is open before it, and the elites
## on the way to one where they are; nothing of what he has not begun.
func _check_row(main: Main) -> void:
	var bag: Inventory = main.player.inventory
	var were: Array[ItemStack] = bag.slots.duplicate()
	var had: Talents = main.talents
	var stood: bool = main._relic_stands
	for i: int in bag.size():
		bag.slots[i] = null
	bag.add(&"sword_t2", 1)
	main.vow = Vow.new()
	main.talents = Talents.new()
	main._relic_stands = true
	var price: int = Main.call_price(FEW)
	check(price == 40 and Main.call_price(&"short_night") == 80 and Main.call_price(TOMB) == 0 and Main.call_price(Config.DAY_NAMES[5]) == 0, "what each costs (%d)" % price)
	bag.add(ItemDB.MONEY, 14)
	check_eq(main._after_silver(true), "은 검의 새 이름 · 성물 제작대 · 14/40닢", "not the money for it: what to save for")
	main.talents.felled[HereticSim.ROOT] = 1
	check_eq(main._after_silver(true), NamesKo.talent_count(HereticSim.ROOT, 1), "but the elites he began with come before that")
	main.talents.felled.clear()
	bag.add(ItemDB.MONEY, price - 14)
	check_eq(main._after_silver(true), "은 검의 새 이름 · 성물 제작대의 다짐 · 40닢", "the money: the name, and what it costs")
	main._relic_stands = false
	main.talents.felled[HereticSim.ROOT] = 1
	check_eq(main._after_silver(true), NamesKo.talent_count(HereticSim.ROOT, 1), "no relic bench: the elites he began with")
	main._relic_stands = true
	var at: WorldData = main.player.data
	main.player.data = main.worlds[Config.MAP_DUNGEON2].data
	main.talents.felled[HereticSim.BLOATED] = 2
	check_eq(main._after_silver(false), NamesKo.talent_count(HereticSim.BLOATED, 2), "down there: the kind he has the most of")
	main.hud.note(NamesKo.talent_count(HereticSim.BLOATED, 2))
	check_eq(main._after_silver(false), "", "its note stands and says the same: the row waits")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	check_eq(main._after_silver(false), NamesKo.talent_count(HereticSim.BLOATED, 2), "the note is gone: the row")
	main.talents.felled.clear()
	check_eq(main._after_silver(false), "", "none felled: not a word")
	main.player.data = at
	main.talents.felled[HereticSim.HOUND] = Config.TALENT_ELITES
	check(str(main._after_silver(true)).contains("새 이름"), "a talent open, and nothing to pay for it with: the name")
	bag.add(&"ore_silver", 1)
	bag.add(&"crystal_ice", 1)
	bag.add(&"crystal_fire", 1)
	check_eq(main._after_silver(true), "타락한 개 재능을 모루에서 은 무기에 새깁니다", "both there: the talent first")
	bag.stack_at(0).rune = Talents.FANGS
	check(str(main._after_silver(true)).contains("새 이름"), "cut in: the name")
	main.vow.names.assign([Config.FIRST_NAMES[0]])
	check(str(main._after_silver(true)).contains("새 이름"), "a name of his iron days: of the vows he was not told yet")
	main.vow.names.append(ASIDE)
	check_eq(main._after_silver(true), "", "one by a vow: no more of it here")
	_check_next(main)
	for class_id: String in Config.CLASSES:
		var weapon: String = NamesKo.item(Vow.silver(class_id))
		for id: StringName in Config.VOWS:
			for named: bool in [false, true] as Array[bool]:
				_fits(NamesKo.hint_name(weapon, Main.call_price(id), 0, named))
				_fits(NamesKo.hint_name(weapon, Main.call_price(id), 0, named, 8))
				_fits(NamesKo.hint_name(weapon, Main.call_price(id), maxi(Main.call_price(id) - 1, 0), named))
	for kind: StringName in Talents.KINDS:
		_fits(NamesKo.hint_talent(kind))
		_fits(NamesKo.talent_count(kind, 1))
	main.talents = had
	main._relic_stands = stood
	bag.slots = were


## With one name by a vow: the next is told of after everything else, and not on a day he tried.
func _check_next(main: Main) -> void:
	var bag: Inventory = main.player.inventory
	var seen: Dictionary[StringName, bool] = bag.seen.duplicate()
	var tried: String = main._tried_on
	var row: Callable = func(empty: int = Main.TOWER_ROW_AFTER) -> String:
		main._row_empty = empty
		main._aside_looked = main._ticks_run
		return main._next_name_says(main.player.data.map_id)
	main.talents.felled.clear()
	bag.add(&"armor_t2", 1)
	bag.add(&"hat_t2", 1)
	_money(bag, 50)
	main._tried_on = ""
	main.vow.names.assign([ASIDE])
	check_eq(row.call(), "은 검의 다음 이름 · 성물 제작대의 다짐 · 40닢", "the whole suit, a name, and nothing else to say: the next, in the words of the first")
	check_eq(row.call(Main.TOWER_ROW_AFTER - 1), "", "the row is silent for a moment between two of its words: not yet")
	_money(bag, 14)
	check_eq(row.call(), "은 검의 다음 이름 · 성물 제작대 · 결정 2개", "short of it, with crystals: those will do")
	for i: int in bag.size():
		if bag.stack_at(i) != null and Element.CRYSTALS.has(bag.stack_at(i).id):
			bag.remove(i, 99)
	check_eq(row.call(), "은 검의 다음 이름 · 성물 제작대 · 14/40닢", "short of it: what to save for")
	_money(bag, 50)
	main.talents.felled[HereticSim.ROOT] = 1
	check_eq(row.call(), "", "elites to count: those, though he has the money")
	main.talents.felled[HereticSim.ROOT] = Config.TALENT_ELITES
	check(not str(row.call()).is_empty(), "their talent is open: again")
	main._relic_stands = false
	check_eq(row.call(), "", "no relic bench")
	main._relic_stands = true
	bag.seen.erase(&"hat_t2")
	check_eq(row.call(), "", "never had the silver hat: that is told of")
	bag.add(&"hat_t2", 1)
	main.vow.names.assign([Config.FIRST_NAMES[0]])
	check_eq(row.call(), "", "a name of his iron days alone: _after_silver has the word")
	main.vow.names.assign(Config.VOWS.keys())
	check_eq(row.call(), "", "all of them: no more of it")
	main.vow.names.assign([ASIDE])
	main._take_vow(Crafting.recipe(Config.CALL_LEADER))
	check_eq(row.call(), "", "he was called back today, without a vow even: not again")
	main._tried_on = main._vow_day() + " before"
	check(not str(row.call()).is_empty(), "another day: again")
	main.vow.take(FEW, main._vow_world())
	main.hud.held_vow = FEW
	check_eq(row.call(), "", "he holds one")
	main.hud.held_vow = &""
	main._vow_broken("fell", null)
	check_eq(row.call(), "", "it broke today: the door of his room has the word")
	main._tried_on = ""
	check(not str(row.call()).is_empty(), "the day after: again")
	main._tried_on = tried
	bag.seen = seen


func _money(bag: Inventory, n: int) -> void:
	for i: int in bag.size():
		if bag.stack_at(i) != null and bag.stack_at(i).id == ItemDB.MONEY:
			bag.slots[i] = null
	bag.add(ItemDB.MONEY, n)


func _fits(row: String) -> void:
	check(UiText.width(row) + 2 * Hud.NEXT_STEP_PAD <= 240, "'%s' stays in the middle half (%d px)" % [row, UiText.width(row)])


## What he holds is to be read wherever he is: on its own row at the bench and no other, in the card of "내 장비", and as he comes to the boss's room. And what gives
## the silver weapon its next name.
func _check_seen() -> void:
	for class_id: String in _classes():
		ItemDB.set_trial(class_id == Thief.ID)
		var every: Array[StringName] = Config.VOWS.keys()
		every.append_array(Config.DAY_VOWS.keys())
		var v: Vow = Vow.new()
		v.names.assign(Config.FIRST_NAMES + Array(Config.VOWS.keys()) + Config.DAY_NAMES.values() + Array(Config.AFRESH_NAMES.keys()))
		v.fewest = 99
		for id: StringName in every:
			var line: String = NamesKo.vow_on(id, class_id)
			check(line.contains(NamesKo.vow_asks(id, class_id)) and not line.contains("{"), "%s for the %s: %s" % [id, class_id, line])
			for item: StringName in [Vow.silver(class_id), StringName(String(Combat.class_weapon(class_id)) + "_t1")] as Array[StringName]:
				var card: InfoCard.Content = InfoCard.of_names(v, ItemStack.new(item, 1, 0), class_id, Config.FIRST_NAMES[0] if item != Vow.silver(class_id) else &"", id)
				check(card.says(line) and InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BAG_MAX_H, "%s: in the longest card there is, no taller than one may be (%s %d, says %s)" % [line, item, InfoCard.height_of(card, InfoCard.rows_of(card).size()), card.says(line)])
		for id: StringName in Array(Config.VOWS.keys()) + Config.DAY_NAMES.values():
			var next: String = InfoCard.next_name(Vow.silver(class_id), class_id, id)
			check(next.contains(NamesKo.VOWS[id]) and UiText.wrap(next, InfoCard.row_width()).size() <= 2, "the next: %s" % next)
			check(InfoCard.next_name(StringName(String(Combat.class_weapon(class_id)) + "_t1"), class_id, id).is_empty() and InfoCard.next_name(&"ingot_silver", class_id, id).is_empty(), "%s: of the silver weapon alone" % id)
	ItemDB.set_trial(false)

	var main: Main = await _open("Seen")
	main.vow = Vow.new()
	main.hud.vow = main.vow
	var p: WorldProgress = main.world_progress()
	check(_hands(main, &"sword_t2") == null, "nothing beaten: no card")
	p.defeat_boss()
	var f: BossFight = main.arenas[Config.MAP_DUNGEON].boss
	f.sim.state = BossSim.State.DEAD
	var card: InfoCard.Content = _hands(main, &"sword_t2")
	check(card != null and card.says(NamesKo.next_name(FEW, "paladin")) and not card.says(NamesKo.hint("rename")), "the leader beaten: what gives its first name")
	main.vow.names.assign([FEW])
	check(_hands(main, &"sword_t2").says(NamesKo.next_name(ASIDE, "paladin")), "one kept: the other")
	main.vow.names.assign([FEW, ASIDE])
	check(main._next_silver().is_empty(), "both kept, and no way down yet: none")
	p.altar_tier = Config.ENTRANCE2_TIER
	main.ensure_combat(Config.MAP_DUNGEON2)
	check_eq(main._next_silver(), TOMB, "the way down is open: the tomb's")
	main.vow.names.append(TOMB)
	check_eq(main._next_silver(), Config.DAY_NAMES[5], "then the day's, so many times")
	main.net.role = NetSession.Role.HOST
	check_eq(main._next_silver(), Config.DAY_NAMES[5], "which a session counts too")
	main.net.role = NetSession.Role.OFFLINE
	main.vow.days = 12
	check(main._next_silver().is_empty(), "all of those: none till the saint is beaten")
	p.defeat_boss2()
	main.arenas[Config.MAP_DUNGEON2].boss.sim.state = BossSim.State.DEAD
	check_eq(main._next_silver(), &"short_night", "then his")

	_check_row(main)

	# Held: its row and the gear window's card, whatever is in hand.
	main.vow = Vow.new()
	main.hud.vow = main.vow
	_call(main, FEW)
	main.open_crafting(_bench())
	var says: Dictionary[StringName, bool] = {}
	for r: Crafting.Recipe in main.hud.crafting.recipes:
		if r.call == Config.CALL_LEADER:
			main.hud.crafting.selected = main.hud.crafting.recipes.find(r)
			says[r.vow] = main.hud.crafting.card(main.player).says(NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe"))
			check(says[r.vow] or main.hud.crafting.card(main.player).says(NamesKo.refusal(Crafting.WHY_CALL_PAID, "recipe")), "%s: else that it is paid" % r.id)
	check_eq(says, {&"": false, FEW: true, ASIDE: false} as Dictionary[StringName, bool], "of the call's rows his alone says it is taken")
	var money: int = main.player.inventory.count_of(ItemDB.MONEY)
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(FEW)))
	check(main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe") and main.player.inventory.count_of(ItemDB.MONEY) == money, "pressed again: refused, nothing paid")
	main.close_crafting()
	var line: String = NamesKo.vow_on(FEW, "paladin")
	for item: StringName in [&"sword_t2", &"sword_t1", &"pickaxe_t1", &""] as Array[StringName]:
		card = _hands(main, item)
		check(card != null and card.says(line) and not card.says(NamesKo.next_name(FEW, "paladin")), "'%s' in hand: the card says what he took" % item)
	main.vow.world = "elsewhere"
	check(_hands(main, &"pickaxe_t1") == null, "not one of another world's")
	main.vow.world = main.world_name

	# At the room: what it asks, once each time he goes there.
	var by_room: Vector2 = Vector2(f.room.floor_px().position) - Vector2(0, 2 * Config.TILE)
	var asks: String = NamesKo.VOW_TAKEN.format({"asks": NamesKo.vow_asks(FEW, "paladin")})
	for visit: int in 2:
		main.travel(Config.MAP_DUNGEON)
		for where: Array in [[by_room - Vector2(0, 40 * Config.TILE), false], [by_room, true], [by_room, false]]:
			var at: Vector2 = where[0]
			main.player.teleport(at)
			main.hud._note_texts.clear()
			main.hud._note_until.clear()
			main._watch_vow(f)
			check_eq(_said(main, asks), where[1], "visit %d at %s: told what it asks" % [visit, at])
		main.travel(Config.MAP_SURFACE)
	main.vow.drop()
	card = _hands(main, &"sword_t2")
	check(card != null and not card.says(line) and card.says(NamesKo.next_name(FEW, "paladin")), "over: the next again")
	_quit(main)


func _open(name: String = "Vows", class_id: String = "paladin") -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir, "--world=" + name, "--character=" + name, "--class=" + class_id, "--test-no-spawns"]))
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main.ensure_combat(Config.MAP_DUNGEON)
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _bench() -> Crafting.StationAt:
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	return at


## Opens the relic bench's panel and makes its row `id`.
func _call(main: Main, id: StringName) -> void:
	main.player.inventory.add(ItemDB.MONEY, 80)
	main.open_crafting(_bench())
	var row: int = main.hud.crafting.recipes.find(Crafting.recipe(id))
	if check(row >= 0, "setup: %s has a row" % id):
		main.craft_row(row)
	main.close_crafting()


## The leader wakes to him, held still, and one step passes.
func _wake(main: Main, f: BossFight) -> void:
	f.wake([main.player] as Array[Player])
	f.frozen = true
	main._physics_process(TICK)


func _said(main: Main, text: String) -> bool:
	return Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains(text))


## The saint's: what may not be used, what may not be had, and that he is told of it in time.
func _check_saint() -> void:
	const DRY: StringName = &"dry_flask"
	const IRON: StringName = &"remembers_iron"
	var main: Main = await _open()
	main.vow = Vow.new()
	main.hud.vow = main.vow
	main.ensure_combat(Config.MAP_DUNGEON2)
	var f: BossFight = main.arenas[Config.MAP_DUNGEON2].boss
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var far: Vector2 = Vector2(f.room.floor_px().position) - Vector2(0, 40 * Config.TILE)
	var by_room: Vector2 = Vector2(f.room.floor_px().position) - Vector2(0, 2 * Config.TILE)
	main.world_progress().defeat_boss2()
	f.sim.state = BossSim.State.DEAD
	for part: int in Gear.PARTS.size():
		inv.put_on(part, null)
	for slot: int in inv.size():
		inv.slots[slot] = null

	# What is held against each, and in the card of its row.
	check_eq([Vow.holding(DRY, p), Vow.holding(IRON, p)], [[], []], "nothing")
	for item: StringName in [&"sword_t2", &"pickaxe_t2", &"armor_t2_fire", &"hat_t2", &"armor_rare"] as Array[StringName]:
		inv.slots[9] = ItemStack.new(item, 1, 0)
		check_eq([Vow.holding(IRON, p), Vow.holding(DRY, p), Vow.holding(FEW, p)], [[item, 0], [], []], "%s in the bag: the iron one's" % item)
	inv.slots[9] = ItemStack.new(&"ingot_silver", 5, 0)
	inv.slots[8] = ItemStack.new(&"sword_t1", 1, 0)
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t1", 1, 0))
	check_eq(Vow.holding(IRON, p), [], "iron gear, and silver that is no gear yet")
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
	check_eq(Vow.holding(IRON, p), [&"hat_t2", 0], "what he wears")
	p.meal.soup = 600
	check_eq(Vow.holding(DRY, p), [Meal.SOUP, 600], "a soup still working")
	p.vitals.buff_ticks = 120
	check_eq(Vow.holding(DRY, p), [&"buff", 120], "a drink's")
	for id: StringName in [DRY, IRON] as Array[StringName]:
		inv.add(ItemDB.MONEY, 80)
		var card: InfoCard.Content = InfoCard.of_recipe(Crafting.recipe(id), "paladin", inv, main.world_progress(), null, p)
		check(card.says(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(Vow.holding(id, p))})), "%s: its card says what breaks it now" % id)
		check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: and is no taller for it" % id)

	check_eq(main._vows_open(), [FEW, ASIDE, &"short_night", DRY, IRON] as Array[StringName], "none held, none kept: all are offered")

	# Told as he takes it, comes to the dungeon and to the room; then it breaks as he wakes the saint.
	_call(main, IRON)
	var told: String = NamesKo.would_break([&"hat_t2", 0])
	check(main.vow.taken == IRON and _said(main, told), "told as he takes it")
	main.travel(Config.MAP_DUNGEON2)
	p.teleport(far)
	for where: Array in [[far, true, "in the dungeon"], [far, false, "not twice"], [by_room, true, "at the room"], [far, false, "gone back a little"], [by_room, false, "still not twice"]]:
		var at: Vector2 = where[0]
		p.teleport(at)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._watch_vow(f)
		check_eq(_said(main, told), where[1], "told %s" % where[2])
	# Home to put it away, and back with another piece still on him: told again, there and at the room.
	main.travel(Config.MAP_SURFACE)
	main._physics_process(TICK)
	inv.put_on(Gear.PART_HAT, null)
	inv.slots[9] = ItemStack.new(&"armor_t2", 1, 0)
	told = NamesKo.would_break([&"armor_t2", 0])
	main.travel(Config.MAP_DUNGEON2)
	for at: Vector2 in [far, by_room] as Array[Vector2]:
		p.teleport(at)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main._physics_process(TICK)
		check(_said(main, told), "come back with another: told at %s (%s)" % [at, str(main.hud._note_texts)])
	inv.slots[9] = null
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
	f.wake([p] as Array[Player])
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._watch_vow(f)
	check(main.vow.taken.is_empty() and _said(main, NamesKo.held([&"hat_t2", 0])), "it breaks, and why: %s" % str(main.hud._note_texts))
	_fell(main, f)

	# Put away in time: kept. The vow of the leader waits for its own fight, and takes the saint's rows away till then.
	inv.put_on(Gear.PART_HAT, null)
	_call(main, IRON)
	_wake(main, f)
	check(main.vow.taken == IRON and main.hud.vow_line.begins_with(NamesKo.VOWS[IRON]), "iron alone: it holds (%s)" % main.hud.vow_line)
	inv.slots[9] = ItemStack.new(&"sword_t2", 1, 0)
	_fell(main, f)
	check(main.vow.names.is_empty() and main.vow.taken.is_empty(), "silver in the tick he falls: broken")
	inv.slots[9] = null
	_call(main, IRON)
	_wake(main, f)
	_fell(main, f)
	check_eq([main.vow.names, main._tried_on], [[IRON] as Array[StringName], main._vow_day()], "kept")
	main.arenas[Config.MAP_DUNGEON].boss.called = true
	main.vow.take(FEW, main.world_name)
	check_eq(main._vows_open(), [FEW, ASIDE] as Array[StringName], "one held on the leader: none of the saint's")
	main.arenas[Config.MAP_DUNGEON].boss.called = false
	check(main._vows_open().has(DRY) and main.vow.taken.is_empty(), "the leader is called no more: it is over")

	# Nothing drunk: what works on from before breaks it, and what is used in the fight, by the real way.
	_call(main, DRY)
	check(_said(main, NamesKo.held([&"buff", p.vitals.buff_ticks])), "told how long it works on")
	p.vitals.clear_effects()
	p.meal.soup = 0
	_wake(main, f)
	check_eq(main.vow.taken, DRY, "nothing works on: it holds")
	for id: StringName in [DRY, IRON] as Array[StringName]:
		for class_id: String in _classes():
			var blows: String = "%d번" % Vow.number(id, "blows", class_id)
			check(NamesKo.vow_asks(id, class_id).contains(blows) and NamesKo.vow_now(id, f.record, 1, class_id).contains("0/%d" % Vow.number(id, "blows", class_id))
				and NamesKo.vow_now(id, f.record, 1, class_id).count("·") == 2, "%s, %s: both it asks, in the card and under the bar" % [id, class_id])
	# What is refused is not used; the holy water poured is.
	inv.slots[7] = ItemStack.new(&"mushroom_soup", 1, 0)
	p.action_slot = 7
	p.meal.soup = Config.SOUP_AGAIN_TICKS + 1
	var used: int = p.bottles_used
	main.potion_impact(p, &"mushroom_soup", Config.DRINK_ANIM)
	check(p.bottles_used == used and inv.stack_at(7) != null, "a soup refused: not used")
	p.meal.soup = 0
	inv.slots[7] = ItemStack.new(Purify.HOLY_WATER, 1, 0)
	var foul: Vector2i = Vector2i(p.sim_position / Config.TILE)
	main.current_world().data.set_value(WorldData.Layer.CORRUPTION, foul, 1)
	main.holy_water_impact(p, foul)
	check(p.bottles_used == used + 1 and inv.stack_at(7) == null, "holy water poured: used")
	main.holy_water_impact(p, foul)
	check_eq(p.bottles_used, used + 1, "none left to pour: not used")
	main._watch_vow(f)
	check(main.vow.taken.is_empty() and _said(main, NamesKo.VOW_WHY["drank"]), "holy water: broken")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	_fell(main, f)

	# A drink says that it was drunk, not that it works on.
	_call(main, DRY)
	_wake(main, f)
	inv.slots[7] = ItemStack.new(&"potion_buff", 1, ItemDB.Grade.COMMON)
	p.action_slot = 7
	p.action_grade = ItemDB.Grade.COMMON
	main.potion_impact(p, &"potion_buff", Config.DRINK_ANIM)
	main._watch_vow(f)
	check(p.vitals.buffed() and main.vow.taken.is_empty() and _said(main, NamesKo.VOW_WHY["drank"]), "a strengthening one: broken by the drinking (%s)" % str(main.hud._note_texts))
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	p.vitals.clear_effects()
	_fell(main, f)
	_call(main, DRY)
	_wake(main, f)
	p.vitals.hp = 40
	inv.slots[7] = ItemStack.new(&"potion_healing", 1, ItemDB.Grade.COMMON)
	p.action_slot = 7
	p.action_grade = ItemDB.Grade.COMMON
	main.potion_impact(p, &"potion_healing", Config.DRINK_ANIM)
	check(inv.stack_at(7) == null, "setup: drunk")
	main._watch_vow(f)
	check(main.vow.taken.is_empty() and _said(main, NamesKo.VOW_WHY["drank"]), "a potion: broken")
	_fell(main, f)
	_quit(main)


## One that was taken, and written in his file, before its number came down (here: in a narrow dungeon's world, which then is a wide one): it holds as he comes back, on
## his way and by the room, for the number is read in the fight alone; there the new one counts. And the day's, which has no such number, holds too.
func _check_lowered() -> void:
	const IRON: StringName = &"remembers_iron"
	var main: Main = await _open("Lowered", "archer")
	main.ensure_combat(Config.MAP_DUNGEON2)
	var f: BossFight = main.arenas[Config.MAP_DUNGEON2].boss
	var p: Player = main.player
	for part: int in Gear.PARTS.size():
		p.inventory.put_on(part, null)
	for slot: int in p.inventory.size():
		p.inventory.slots[slot] = null
	main.world_progress().defeat_boss2()
	f.sim.state = BossSim.State.DEAD
	for hit: int in [1, 2] as Array[int]:
		Vow.wide = false
		_call(main, IRON)
		check_eq([main.vow.taken, Vow.number(IRON, "blows", p.class_id())], [IRON, 4], "setup: taken by the old number")
		var sheet: CharacterSave.Sheet = CharacterSave.Sheet.new()
		sheet.name = "Vower"
		sheet.class_id = "archer"
		sheet.vow.take(IRON, main.world_name)
		Vow.wide = true
		var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(sheet))
		check(back.ok() and back.fitted.is_empty(), "his file opens with nothing put right: %s %s" % [back.error, back.fitted])
		main.vow = back.character.vow
		main.hud.vow = main.vow
		for i: int in 3:
			main._watch_vow(f)
		check_eq([main.vow.taken, main.vow.begun], [IRON, false], "the number came down: it holds, and has not begun")
		_wake(main, f)
		main._watch_vow(f)
		check(main.vow.taken == IRON and main.hud.vow_line.contains("0/1"), "awake: by the new number: %s" % main.hud.vow_line)
		f.record.add(p.get_instance_id(), FightRecord.Did.BLOWS, hit)
		main._watch_vow(f)
		check_eq(main.vow.taken, IRON if hit == 1 else &"", "%d taken of the 1 there may be" % hit)
		_fell(main, f)
		check_eq(main.vow.names.has(IRON), hit == 1, "and so the name")
		main.vow.names.clear()
	for id: StringName in Config.DAY_VOWS:
		Vow.wide = false
		main.vow.take(id, main.world_name)
		Vow.wide = true
		main._watch_vow(f)
		check_eq(main.vow.taken, id, "%s, the day's: no boss's fight is its own" % id)
	Vow.wide = false
	_quit(main)


static func _broke(inv: Inventory) -> void:
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == ItemDB.MONEY:
			inv.slots[i] = null


## A vow that broke, taken again by the door of its boss's room once he lies dead: when F is for it, what comes before it, and what the two presses do.
func _check_again() -> void:
	var main: Main = await _open("Again")
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var f: BossFight = main.arenas[Config.MAP_DUNGEON].boss
	main.vow = Vow.new()
	main.hud.vow = main.vow
	main.world_progress().defeat_boss()
	f.sim.state = BossSim.State.DEAD
	_broke(inv)
	_call(main, FEW)
	main.travel(Config.MAP_DUNGEON)
	var d: WorldData = p.data
	var door: Vector2i = f.room.doors[0]
	var out: Vector2i = door
	for way: Vector2i in DungeonGen.STEPS:
		if not f.room.walk.has_point(door + way) and not Arena.terrain_blocked(d, door + way):
			out = door + way
	check(out != door, "setup: a way in")
	var by_door: Vector2 = Arena.spawn_feet(out)
	var inside: Vector2 = Arena.spawn_feet(door)
	var far: Vector2 = Arena.spawn_feet(f.room.home_tile)
	var does: Callable = func() -> FKey.Does: return main._pressed(p, Aim.target_cell(p.sim_position, p.aim_sector))
	_wake(main, f)
	for blow: int in Vow.number(FEW, "blows", "paladin") + 1:
		f.record.add(p.get_instance_id(), FightRecord.Did.BLOWS, 1)
	main._watch_vow(f)
	check([main.vow.taken, main.vow.again] == [&"", FEW], "broken, and known for it (%s)" % main.vow.again)
	p.teleport(by_door)
	check_ne(does.call(), FKey.Does.AGAIN, "while he lives: no")
	_fell(main, f)
	d.drops.clear()
	check_ne(does.call(), FKey.Does.AGAIN, "the moment he falls: no")
	for i: int in Config.VOW_AGAIN_TICKS:
		main.vow.rest(f, main.world_name)
	check_eq(does.call(), FKey.Does.AGAIN, "a while after, by the door: yes")
	for at: Vector2 in [inside, far] as Array[Vector2]:
		p.teleport(at)
		check_ne(does.call(), FKey.Does.AGAIN, "within: no, a pillar would stand up on him")
	p.teleport(by_door)
	var left: WorldData.Drop = WorldData.Drop.new(9001, &"ore_iron", 1, 0, Vector2i(far))
	d.drops[left.id] = left
	check_ne(does.call(), FKey.Does.AGAIN, "something lies in there yet: no")
	d.drops.erase(left.id)
	var feet: WorldData.Drop = WorldData.Drop.new(9002, &"ore_iron", 1, 0, Vector2i(Vector2(out * Config.TILE) + Vector2.ONE * Config.TILE / 2.0))
	d.drops[feet.id] = feet
	check_eq(does.call(), FKey.Does.PICK_UP, "what lies at his feet first")
	d.drops.erase(feet.id)
	# The two presses, and short of money.
	_broke(inv)
	inv.add(ItemDB.MONEY, 39)
	main.pick_up()
	check(f.defeated() and not f.called and main._again_sure == 0 and inv.count_of(ItemDB.MONEY) == 39, "a coin short: nothing")
	inv.add(&"crystal_fire", 2)
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_AGAIN[0].format({"row": NamesKo.VOW_ROWS[FEW], "price": "결정 2개"}), "with two crystals: those")
	main.pick_up()
	check(main._again_sure > 0 and not f.called, "and the press is taken")
	main._again_sure = 0
	_broke(inv)
	inv.add(ItemDB.MONEY, 40)
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_AGAIN[0].format({"row": NamesKo.VOW_ROWS[FEW], "price": "40닢"}), "the prompt says what it costs")
	main.hud._note_texts.clear()
	main.pick_up()
	check(not f.called and inv.count_of(ItemDB.MONEY) == 40 and _said(main, NamesKo.vow_asks(FEW, "paladin")), "the first says what is asked")
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_AGAIN[1].format({"price": "40닢"}), "and the prompt that the next one pays")
	main.pick_up()
	check(not f.called, "held, or twice in a blink: one press")
	main._again_sure = Config.TOMB_SURE_TICKS - Tomb.SURE_FROM_TICKS - 1
	main.pick_up()
	check(f.called and f.sim.alive() and inv.count_of(ItemDB.MONEY) == 0 and main.vow.taken == FEW and main.vow.again.is_empty(), "the second pays: he stands there again, and the vow is on him")
	check(not _said(main, "한 번 더 누르세요"), "and it asks for no more presses (%s)" % [main.hud._note_texts])
	check_ne(does.call(), FKey.Does.AGAIN, "and no more of it")
	# Kept this time: nothing to take again. Another world's is not this one's, and no file carries it.
	_wake(main, f)
	_fell(main, f)
	check([main.vow.names, main.vow.again] == [[FEW] as Array[StringName], &""], "kept: no word of it (%s)" % [main.vow.names])
	main.vow.take(ASIDE, "elsewhere")
	main.vow.broke()
	for i: int in Config.VOW_AGAIN_TICKS:
		main.vow.rest(f, main.world_name)
	p.teleport(by_door)
	d.drops.clear()
	check(main.vow.again == ASIDE and not main._vow_again() and main.vow.copy().again.is_empty(), "another world's: not here")
	for id: StringName in [FEW, ASIDE, &"short_night", &"dry_flask", &"remembers_iron"] as Array[StringName]:
		for text: String in [NamesKo.PROMPT_AGAIN[0].format({"row": NamesKo.VOW_ROWS[id], "price": "결정 4개"}), NamesKo.PROMPT_AGAIN[1].format({"price": "결정 4개"}), NamesKo.PROMPT_AGAIN[2].format({"price": "결정 4개"})]:
			check(UiText.width(text) <= 240, "'%s' is no wider than the longest prompts (%d)" % [text, UiText.width(text)])
	_quit(main)


## The boss of `f` falls to the player, and the step after sees it.
## What breaks his vow is marked where it lies and says so on its card: what he carries for as long as he holds the vow, what he uses in its fight only.
func _check_marks() -> void:
	const DRY: StringName = &"dry_flask"
	const IRON: StringName = &"remembers_iron"
	var main: Main = await _open("Marks")
	var p: Player = main.player
	var inv: Inventory = p.inventory
	inv.slots.fill(null)
	for part: int in Gear.PARTS.size():
		inv.put_on(part, null)
	var hud: Hud = main.hud
	var world: String = main._vow_world()

	# One rule for the mark and for what breaks it, whatever the item; a bottle is what counts as used, wherever that is counted.
	var carried: int = 0
	var used: int = 0
	for id: StringName in ItemDB.ids():
		var s: ItemStack = ItemStack.new(id, 1, ItemDB.normalize_grade(id))
		inv.slots[9] = s
		hud.mark_vow(IRON, false)
		var breaks: bool = not Vow.holding(IRON, p).is_empty()
		check_eq(hud.vow_mark(s), NamesKo.VOW_CARRIED if breaks else "", "%s: marked as it breaks the iron one" % id)
		hud.mark_vow(IRON, true)
		check_eq(hud.vow_mark(s), NamesKo.VOW_CARRIED if breaks else "", "%s: in its fight too" % id)
		hud.mark_vow(DRY, false)
		check(hud.vow_mark(s).is_empty(), "%s: carried it does nothing to the dry one" % id)
		hud.mark_vow(DRY, true)
		var bottle: bool = ItemDB.get_def(id).kind in [ItemDB.Kind.POTION, ItemDB.Kind.FOOD] or id == &"holy_water"
		check_eq(hud.vow_mark(s), NamesKo.VOW_USED if bottle else "", "%s: used in its fight it does" % id)
		hud.mark_vow(&"few_wounds", true)
		check(hud.vow_mark(s).is_empty(), "%s: nothing to one of blows" % id)
		carried += int(breaks)
		used += int(bottle)
	check(carried > 20 and used > 5, "there are such things: %d and %d" % [carried, used])
	inv.slots[9] = null

	# What the game tells the HUD: his own vow, here; its fight; and that it is drawn again as that begins.
	var sword: ItemStack = ItemStack.new(&"sword_t2", 1, 0)
	var potion: ItemStack = ItemStack.new(&"potion_healing", 1, 1)
	for row: Array in [[IRON, world, false, true, false], [IRON, "Another", false, false, false], [DRY, world, false, false, false], [DRY, world, true, false, true],
			[&"ambush_in_iron", world, false, true, false], [&"pack_dry", world, true, false, true], [&"", world, false, false, false]]:
		var id: StringName = row[0]
		var where: String = row[1]
		var fight: bool = row[2]
		main.vow.take(id, where)
		main.vow.begun = fight
		var rev: int = hud.rev
		main._watch_firsts()
		check_eq([not hud.vow_mark(sword).is_empty(), not hud.vow_mark(potion).is_empty()], [row[3], row[4]], "%s in %s, its fight %s" % row.slice(0, 3))
		check(hud.rev > rev, "%s in %s, its fight %s: drawn again" % row.slice(0, 3))
		rev = hud.rev
		main._watch_firsts()
		check_eq(hud.rev, rev, "and not each tick")

	# The slot beside the hotbar: the worn piece that breaks it before one that is nearer to breaking; a click there takes that one off.
	main.vow.take(IRON, world)
	main._watch_firsts()
	inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t1", 1, 0, 5))
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
	check_eq([hud.slot_piece().id, Gear.frailest(inv).id], [&"hat_t2", &"armor_t1"], "the silver hat over the worn iron top")
	hud.set_open(true)
	hud._refresh_worn()
	check_eq([hud.worn.marked(inv.piece(Gear.PART_HAT)), hud.worn.marked(inv.piece(Gear.PART_TOP))], [NamesKo.VOW_CARRIED, ""], "and in the worn gear's panel")
	# Nothing that breaks it is shown as better gear, here or in a chest; with no vow it is.
	inv.slots[0] = ItemStack.new(&"sword_t1", 1, 0)
	inv.slots[10] = ItemStack.new(&"sword_t2", 1, 0)
	inv.slots[11] = ItemStack.new(&"armor_t1", 1, 0)
	inv.select(0)
	var coat: ItemStack = inv.piece(Gear.PART_TOP)
	inv.put_on(Gear.PART_TOP, null)
	var box: ChestPanel = hud.chest
	var was: WorldData.Chest = box.chest
	box.chest = WorldData.Chest.new()
	box.chest.slots.assign([ItemStack.new(&"sword_t2", 1, 0), ItemStack.new(&"armor_t1", 1, 0)])
	box.inventory = inv
	box.class_id = "paladin"
	check_eq([hud.better_slots(), box.better(0), box.better(1)], [[11] as Array[int], false, true], "in the vow: the iron coat only")
	main.vow.drop()
	main._watch_firsts()
	check_eq([hud.better_slots(), box.better(0), box.better(1)], [[10, 11] as Array[int], true, true], "without: the silver sword too")
	main.vow.take(IRON, world)
	main._watch_firsts()
	box.chest = was
	inv.slots[10] = null
	inv.slots[11] = null
	inv.put_on(Gear.PART_TOP, coat)
	var at: Vector2 = Vector2(Hud.armor_slot_origin(inv.hotbar_size, hud.view_size())) + Vector2(5, 5)
	hud.hover_at(at)
	check(hud.card_now().icon == &"hat_t2" and _last(hud.card_now()) == NamesKo.VOW_CARRIED, "its card, and why")
	# The top that this hides is told of all the same as it comes to its last quarter, and as it breaks.
	var top: ItemStack = inv.piece(Gear.PART_TOP)
	top.durability = top.max_durability() / 4 + 1
	hud._watch_wear()
	for left: int in [top.max_durability() / 4, 0]:
		hud._note_texts.clear()
		top.durability = left
		hud._watch_wear()
		check(hud.slot_piece().id == &"hat_t2" and _said(main, NamesKo.gear_low(&"armor_t1") if left > 0 else NamesKo.gear_broke(&"armor_t1", false)), "the hidden top at %d is told of: %s" % [left, hud._note_texts])
	hud._part_clicked(at)
	check(inv.piece(Gear.PART_HAT) == null and inv.count_of(&"hat_t2") == 1, "a click takes the hat off")
	check(hud.slot_piece() == top and hud.card_now().icon == &"armor_t1" and not hud.card_now().says(NamesKo.VOW_CARRIED), "at once the worn top is there again, as before")
	main.vow.drop()
	main._watch_firsts()
	inv.put_on(Gear.PART_HAT, ItemStack.new(&"hat_t2", 1, 0))
	check_eq(hud.slot_piece().id, &"armor_t1", "and with no vow, whatever is silver")

	# Last on the card, wherever that is shown, and it fits: every piece there is, new and worn, beside silver and beside iron.
	main.vow.take(IRON, world)
	main._watch_firsts()
	var tallest: int = 0
	for hand: StringName in [&"sword_t1", &"sword_t2_fire"] as Array[StringName]:
		inv.slots.fill(null)
		inv.select(0)
		inv.slots[0] = ItemStack.new(hand, 1, 0)
		inv.put_on(Gear.PART_TOP, ItemStack.new(&"armor_t1" if hand == &"sword_t1" else &"armor_t2_ice", 1, 0))
		inv.put_on(Gear.PART_HAT, null)
		for id: StringName in ItemDB.ids():
			var s: ItemStack = ItemStack.new(id, 1, ItemDB.normalize_grade(id))
			if not Vow.breaks_carried(IRON, "paladin", s):
				continue
			for left: int in [s.max_durability(), s.max_durability() / 5]:
				s.durability = left
				inv.slots[12] = s
				hud.hover_at(Vector2(Hud.slot_origin(12, inv.hotbar_size, hud.view_size())) + Vector2(5, 5))
				var bag: InfoCard.Content = hud.card_now()
				var sale: InfoCard.Content = hud._vowed(InfoCard.of_sale(s, inv, p, main.world_progress()), s)
				var chest: InfoCard.Content = InfoCard.of_gear(s, inv, p)
				chest.line(NamesKo.hint("store"), UiText.DIM)
				hud._vowed(chest, s)
				for c: InfoCard.Content in [bag, sale, chest] as Array[InfoCard.Content]:
					var h: int = InfoCard.height_of(c, InfoCard.rows_of(c).size())
					tallest = maxi(tallest, h)
					check(_last(c) == NamesKo.VOW_CARRIED and h <= InfoCard.BAG_MAX_H, "%s, %d left: why, last, in %d px" % [id, left, h])
	note("the tallest card that says so: %d px of %d" % [tallest, InfoCard.BAG_MAX_H])
	var there: InfoCard.Content = InfoCard.of_gear(ItemStack.new(&"sword_t2", 1, 0), inv, p)
	check(not there.says(NamesKo.VOW_CARRIED), "a chest's own sword breaks nothing where it lies")

	# All of them are named as he can still leave them, those alike together; where there is one row for it, the first and how many more.
	inv.slots.fill(null)
	inv.put_on(Gear.PART_TOP, null)
	var pieces: Array[StringName] = [&"sword_t2", &"pickaxe_t2", &"sword_t2_fire", &"armor_t2", &"hat_t2", &"hat_t2_ice"]
	var said: Array[String] = ["은 검을 두고 가세요", "은 검, 은 곡괭이를 두고 가세요", "은 검 2개, 은 곡괭이를 두고 가세요", "은 검 2개, 은 곡괭이, 은 갑옷을 두고 가세요",
		"은 검 2개, 은 곡괭이 등 5개를 두고 가세요", "은 검 2개, 은 곡괭이 등 6개를 두고 가세요"]
	var short: Array[String] = ["은 검", "은 검 등 2개", "은 검 등 3개", "은 검 등 4개", "은 검 등 5개", "은 검 등 6개"]
	for i: int in pieces.size():
		inv.slots[i] = ItemStack.new(pieces[i], 1, 0)
		var what: Array = Vow.holding(IRON, p)
		check(NamesKo.would_break(what).ends_with(" · " + said[i]), "%d: %s" % [i + 1, NamesKo.would_break(what)])
		check_eq(NamesKo.held(what), short[i], "%d in a row's room" % (i + 1))
	hud._note_texts.clear()
	main._tell_vow()
	main._tell_vow()
	check_eq(Array(hud._note_texts).filter(func(t: String) -> bool: return t.contains(said[-1])).size(), 1, "said once while it stands")
	check(_said(main, said[-1]), "said so: %s" % str(hud._note_texts))

	# The longest there are still fit the notes and the bench's card.
	var long: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if Vow.breaks_carried(IRON, "paladin", ItemStack.new(id, 1, ItemDB.normalize_grade(id))):
			long.append(id)
	long.sort_custom(func(a: StringName, b: StringName) -> bool: return UiText.width(NamesKo.item(a)) > UiText.width(NamesKo.item(b)))
	var kinds: Array[StringName] = []
	for id: StringName in long:
		if not kinds.any(func(k: StringName) -> bool: return Element.plain(k) == Element.plain(id)):
			kinds.append(id)
	var worst: Array = [kinds[0], 0, kinds[0], 0, kinds[1], 0, kinds[1], 0, kinds[2], 0, kinds[2], 0]
	var room: int = Hud.note_room(Vector2i(480, 270))
	note("the longest: %s (%d px of %d)" % [NamesKo.would_break(worst), UiText.width(NamesKo.would_break(worst)), room])
	check(UiText.wrap(NamesKo.would_break(worst), room).size() <= 2, "in two rows of the notes at the most")
	inv.slots.fill(null)
	for i: int in 6:
		inv.slots[i] = ItemStack.new(kinds[i / 2], 1, 0)
	inv.slots[7] = ItemStack.new(ItemDB.MONEY, 80, 0)
	main.world_progress().defeat_boss2()
	main.ensure_combat(Config.MAP_DUNGEON2)
	main.arenas[Config.MAP_DUNGEON2].boss.sim.state = BossSim.State.DEAD
	main.vow.drop()
	main._vows_open()  # the bench lets go of it too
	var row: InfoCard.Content = InfoCard.of_recipe(Crafting.recipe(IRON), "paladin", inv, main.world_progress(), null, p)
	note("the bench's: %d px of %d, its card %d of %d" % [UiText.width(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(worst)})), InfoCard.row_width(), InfoCard.height_of(row, InfoCard.rows_of(row).size()), InfoCard.BESIDE_MAX_H])
	check(row.says(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(worst)})) and InfoCard.height_of(row, InfoCard.rows_of(row).size()) <= InfoCard.BESIDE_MAX_H, "and the bench's card is no taller for it")
	await _quit(main)


## The last line of card `c`.
func _last(c: InfoCard.Content) -> String:
	var row: Array = c.blocks[-1]
	return str(row[0][0])


func _fell(main: Main, f: BossFight) -> void:
	f.hit(f.sim.hp, main.player.get_instance_id())
	main._log_boss(main.arenas[Config.MAP_DUNGEON2 if f.saint() else Config.MAP_DUNGEON])


func _check_played() -> void:
	var main: Main = await _open()
	var f: BossFight = main.arenas[Config.MAP_DUNGEON].boss
	var p: Player = main.player
	var id: int = p.get_instance_id()
	main.travel(Config.MAP_DUNGEON)
	p.teleport(f.sim.home + Vector2(0, 60))
	_wake(main, f)
	f.hit(f.sim.hp, id)
	main._physics_process(TICK)
	check(f.defeated() and main.vow.names.is_empty() and main.vow.taken.is_empty(), "the first kill is no vow's")
	p.teleport(f.sim.home + Vector2(0, 2000))
	p.inventory.add(ItemDB.MONEY, 40)
	main.open_crafting(_bench())
	var panel: CraftingPanel = main.hud.crafting
	var at: int = panel.recipes.find(Crafting.recipe(Config.CALL_LEADER))
	check_eq([panel.recipes[at + 1].vow, panel.recipes[at + 2].vow, panel.recipes.filter(func(r: Crafting.Recipe) -> bool: return not r.vow.is_empty()).size()], [FEW, ASIDE, 2],
		"its vows stand under the plain call, once each")
	check(panel.selected <= at, "a vow is never the row it opens on")
	main.close_crafting()
	var role: NetSession.Role = main.net.role
	main.net.role = NetSession.Role.CLIENT
	check_eq(main._vows_open(), Config.VOWS.keys().filter(func(v: StringName) -> bool: return v != TOMB), "in a session too")
	main.net.role = role
	_call(main, Config.CALL_LEADER)
	check(f.called and main.vow.taken.is_empty(), "called without one")
	_wake(main, f)
	check_eq(main.hud.vow_line, "", "nothing to say under the bar")
	main._tried_on = ""
	var bag: Inventory = p.inventory
	p.inventory = Inventory.new()
	p.teleport(f.sim.home + Vector2(0, 2000))
	main._on_died(p)
	check_eq(main._tried_on, "", "he fell elsewhere")
	p.teleport(f.sim.home + Vector2(0, 30))
	main._on_died(p)
	check_eq(main._tried_on, main._vow_day(), "he fell to a called boss: no more of names today (_check_next)")
	p.inventory = bag
	p.teleport(f.sim.home + Vector2(0, 60))
	f.hit(f.sim.hp, id)
	main._physics_process(TICK)
	check(main.vow.names.is_empty(), "won without one: no name")

	# Broken: at the blow too many, while the fight goes on; it does not come back in the same call.
	p.teleport(f.sim.home + Vector2(0, 2000))
	_call(main, FEW)
	check(f.called and main.vow.taken == FEW and main.vow.world == main.world_name and not main.vow.begun, "called with one")
	check(_said(main, NamesKo.vow_asks(FEW, "paladin")), "what it asks is said")
	main._physics_process(TICK)
	check_eq([main.vow.taken, main.hud.vow_line], [FEW, ""], "he sleeps: it waits, and the call itself breaks nothing")
	p.teleport(f.sim.home + Vector2(0, 60))
	_wake(main, f)
	var most: int = Vow.number(FEW, "blows", "paladin")
	check(main.vow.begun and main.hud.vow_line.contains("0/%d" % most), "it has begun: %s" % main.hud.vow_line)
	f.record.add(id, FightRecord.Did.BLOWS, most)
	main._physics_process(TICK)
	check(main.vow.taken == FEW and main.hud.vow_line.contains("%d/%d" % [most, most]), "the last it allows: %s" % main.hud.vow_line)
	var plate: Rect2i = Hud.note_plate(main.hud.vow_line_at(), main.hud.vow_line, true)
	check(plate.position.y > Hud.BOSS_BAR_TOP + Hud.BOSS_BAR.y and not plate.intersects(Hud.note_plate(main.hud.notes_at(), "가".repeat(40), false)),
		"the line's plate stands between his bar and the notes'")
	f.record.add(id, FightRecord.Did.BLOWS)
	main._physics_process(TICK)
	check(main.vow.taken.is_empty() and main.hud.vow_line.is_empty() and f.called and f.sim.awake(), "broken, the fight goes on")
	check(_said(main, "%d번째로 맞았습니다" % (most + 1)), "and why is said: %s" % str(main.hud._note_texts))
	f.hit(f.sim.hp, id)
	main._physics_process(TICK)
	check(main.vow.names.is_empty() and main.hud.vow.shown().is_empty(), "won after that: no name")

	# The fight starts over: broken. So it is when he falls, and when the game was left in the middle of it.
	for how: String in ["reset", "fell", "left"]:
		p.teleport(f.sim.home + Vector2(0, 2000))
		_call(main, FEW)
		main._physics_process(TICK)  # the call's own save
		main._join_save()
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		p.teleport(f.sim.home + Vector2(0, 60))
		_wake(main, f)
		check_eq(main.vow.taken, FEW, "%s: setup" % how)
		if how == "reset":
			f.reset("test")
			main._physics_process(TICK)
		elif how == "fell":
			var life: Vitals.Life = p.vitals.life
			p.vitals.life = Vitals.Life.DOWN
			main._watch_vow(f)
			p.vitals.life = life
		else:
			main._join_save()
			check(not _said(main, "저장"), "left: it is written as the fight begins, and nothing said of it")
			main.vow = Vow.new()
			main._quit_saved = true  # closed by force: only what the fight's first tick wrote
			_quit(main)
			main = await _open()
			f = main.arenas[Config.MAP_DUNGEON].boss
			p = main.player
			id = p.get_instance_id()
			check(main.vow.taken == FEW and main.vow.begun and f.called, "left: opened again, he still waits and it had begun")
			main._log_boss(main.arenas[Config.MAP_DUNGEON])
		check(main.vow.taken.is_empty() and f.called, "%s: broken, the call is not lost" % how)
		if main.current_map != Config.MAP_DUNGEON:
			main.travel(Config.MAP_DUNGEON)
		p.teleport(f.sim.home + Vector2(0, 60))
		_wake(main, f)
		f.hit(f.sim.hp, id)
		main._physics_process(TICK)
		check(main.vow.names.is_empty(), "%s: won after that: no name" % how)

	# Another world's: nothing here touches it, and a plain call leaves it alone.
	main.vow.take(FEW, "elsewhere")
	p.teleport(f.sim.home + Vector2(0, 2000))
	_call(main, Config.CALL_LEADER)
	p.teleport(f.sim.home + Vector2(0, 60))
	_wake(main, f)
	f.hit(f.sim.hp, id)
	main._physics_process(TICK)
	check(main.vow.taken == FEW and main.vow.names.is_empty(), "taken in another world: it is still that one's")

	# Kept: the name, at once and in the file; its row is gone. Another class called him: the second to pay takes a vow as the first would.
	p.teleport(f.sim.home + Vector2(0, 2000))
	var progress: WorldProgress = main.world_progress()
	check(progress.pay_call(Config.CALL_LEADER, "archer") and f.called, "an archer called him")
	_call(main, FEW)
	check_eq([progress.call_refusal(Config.CALL_LEADER, "paladin"), main.vow.taken], [Crafting.WHY_CALL_PAID, FEW], "the second pays, with a vow")
	check(_said(main, NamesKo.vow_asks(FEW, "paladin")), "what it asks is said to him too")
	p.teleport(f.sim.home + Vector2(0, 60))
	_wake(main, f)
	f.record.add(id, FightRecord.Did.BLOWS, most)
	f.hit(f.sim.hp, id)
	main._physics_process(TICK)
	check_eq([main.vow.names, main.vow.taken, main.hud.vow.shown(), main.hud.vow_line], [[FEW] as Array[StringName], &"", FEW, ""], "kept")
	check(_said(main, NamesKo.item_of_deed(&"sword_t2", 0, FEW, "paladin")), "and said: %s" % str(main.hud._note_texts))
	p.teleport(f.sim.home + Vector2(0, 2000))
	main.open_crafting(_bench())
	check_eq(main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return not r.vow.is_empty()).map(func(r: Crafting.Recipe) -> StringName: return r.vow), [ASIDE],
		"the one done has no row more")
	main.close_crafting()
	check(main.save_now("test"), "saved")
	_quit(main)
	main = await _open()
	check_eq([main.vow.names, main.hud.vow.shown()], [[FEW] as Array[StringName], FEW], "opened again: his silver sword still goes by it")
	# A blow in the very tick he falls counts: the record is whole only then.
	f = main.arenas[Config.MAP_DUNGEON].boss
	p = main.player
	main.vow = Vow.new()
	main.travel(Config.MAP_DUNGEON)
	p.teleport(f.sim.home + Vector2(0, 2000))
	_call(main, FEW)
	p.teleport(f.sim.home + Vector2(0, 60))
	_wake(main, f)
	f.record.add(p.get_instance_id(), FightRecord.Did.BLOWS, most)
	main._physics_process(TICK)
	p.blows_taken += 1
	f.hit(f.sim.hp, p.get_instance_id())
	main._log_boss(main.arenas[Config.MAP_DUNGEON])
	check(main.vow.names.is_empty() and main.vow.taken.is_empty(), "a blow too many in the tick he falls: broken")
	_quit(main)


## Before the tomb of the second dungeon, looking at it.
func _at_tomb(main: Main) -> Tomb:
	if main.current_map != Config.MAP_DUNGEON2:
		main.travel(Config.MAP_DUNGEON2)
	var t: Tomb = main.arenas[Config.MAP_DUNGEON2].tomb
	main.player.teleport(Arena.spawn_feet(Vector2i(t.rect.position.x + 1, t.rect.end.y)))
	main.player.aim_sector = Aim.SECTOR_OFFSETS.find(Vector2i(0, -1))
	main._physics_process(TICK)
	return t


func _set_tomb(main: Main, to: int) -> void:
	var w: GameWorld = main.worlds[Config.MAP_DUNGEON2]
	w.apply_edits(Tomb.edits(Tomb.on(w.data), to))


func _tomb_is(main: Main) -> int:
	var d: WorldData = main.worlds[Config.MAP_DUNGEON2].data
	return d.get_value(WorldData.Layer.PLACEABLE, Tomb.on(d).position)


## The relic bench's row pressed on the surface, the tomb shut.
func _vows(main: Main) -> void:
	_set_tomb(main, WorldData.PLACEABLE_TOMB_SEALED)
	if main.current_map != Config.MAP_SURFACE:
		main.travel(Config.MAP_SURFACE)
	main.vow.drop()
	main.open_crafting(_bench())
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(TOMB)))
	main.close_crafting()
	main.hud._note_texts.clear()
	main.hud._note_until.clear()


## F twice at the shut tomb.
func _open_tomb(main: Main) -> void:
	_at_tomb(main)
	main.pick_up()
	for i: int in Tomb.SURE_FROM_TICKS + 1:
		main._physics_process(TICK)
	main.pick_up()
	main._physics_process(TICK)
	check_eq(_tomb_is(main), WorldData.PLACEABLE_TOMB_OPEN, "setup: the tomb is opened")


## The root dies: the tomb's next look finds it empty.
func _win_tomb(main: Main) -> void:
	var a: Arena = main.arenas[Config.MAP_DUNGEON2]
	if a.tomb.root == null:
		a.tomb.root = a.spawn_heretic(Arena.spawn_feet(a.tomb.floor.position), HereticSim.ROOT, true)
	a.hit_heretic(a.tomb.root, 9999)
	for i: int in 2:
		main._physics_process(TICK)


## The tomb's: the bench's row costs nothing and leaves the tomb as it is; nothing counts till the tomb is opened with him in its room, and what breaks it, keeps it
## and leaves it alone.
func _check_tomb() -> void:
	var main: Main = await _open()
	main.ensure_combat(Config.MAP_DUNGEON2)
	main.vow = Vow.new()
	main.hud.vow = main.vow
	var row: Crafting.Recipe = Crafting.recipe(TOMB)
	var p: Player = main.player
	var inv: Inventory = p.inventory
	var panel: CraftingPanel = main.hud.crafting
	var most: int = Vow.number(TOMB, "blows", "paladin")
	main.world_progress().defeat_boss()
	inv.clear()
	inv.add(&"crystal_ice", 9)
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER - 1
	main.open_crafting(_bench())
	check(not panel.recipes.has(row), "the second dungeon is not open yet: no row")
	main.close_crafting()
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	check_eq(_tomb_is(main), WorldData.PLACEABLE_TOMB_SEALED, "setup: never opened yet")
	for state: int in [WorldData.PLACEABLE_TOMB_OPEN, WorldData.PLACEABLE_TOMB_EMPTY, WorldData.PLACEABLE_TOMB_SEALED]:
		_set_tomb(main, state)
		main.open_crafting(_bench())
		check(panel.recipes.has(row), "tomb %d: its row" % state)
		main.close_crafting()
	var deep: GameWorld = main.worlds[Config.MAP_DUNGEON2]
	var stands: Rect2i = Tomb.on(deep.data)
	for y: int in range(stands.position.y, stands.end.y):
		for x: int in range(stands.position.x, stands.end.x):
			deep.data.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), 0)
	main.open_crafting(_bench())
	check(not Tomb.on(deep.data).has_area() and not panel.recipes.has(row) and not panel.recipes.is_empty(), "a world with no tomb: no row")
	main.close_crafting()
	deep.apply_edits(Tomb.edits(stands, WorldData.PLACEABLE_TOMB_SEALED))
	check(row.inputs.is_empty() and UiText.width(NamesKo.VOW_FREE) <= panel.arrow_at(0).x - panel.input_slot(0).x, "it says that it takes nothing, clear of the arrow")
	check(NamesKo.recipe_label(row) == NamesKo.recipe(row) and NamesKo.recipe(row).contains("무덤") and NamesKo.PROMPT_TOMB[0].contains("무덤"), "one word for it at both places")
	check(NamesKo.recipe_does(row, "paladin").contains("타락한 던전의 무덤이 열릴 때부터") and not NamesKo.used_at(&"crystal_ice").contains(NamesKo.station(Crafting.RELIC)), "its card says where and from when; a crystal's says nothing of it")
	main.open_crafting(_bench())
	panel.selected = panel.recipes.find(row)
	check(panel.card(p).says(NamesKo.hint("day")), "nothing is asked for it: %s" % str(panel.card(p).blocks))
	check(panel.recipes.any(func(r: Crafting.Recipe) -> bool: return r.vow == FEW), "setup: the leader's vows are there")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._vow_unsaved = false
	main.craft_row(panel.selected)
	check_eq([inv.count_of(&"crystal_ice"), _tomb_is(main)], [9, WorldData.PLACEABLE_TOMB_SEALED], "no crystal goes and the tomb is as it was")
	check_eq([main.vow.taken, main.vow.world, main.vow.begun, main._vow_unsaved], [TOMB, main.world_name, false, true], "taken, and his file is to know")
	var empty: String = NamesKo.VOW_TOMB_COST.format({"n": Config.TOMB_CRYSTALS})
	check(_said(main, "무덤이 열릴 때부터 셉니다") and not _said(main, NamesKo.VOW_SHARE) and not _said(main, empty), "said: %s" % str(main.hud._note_texts))
	check(UiText.width(empty) <= Hud.note_room(Vector2i(480, 270)), "on one line: %s" % empty)
	_set_tomb(main, WorldData.PLACEABLE_TOMB_EMPTY)
	main.vow.drop()
	main._take_vow(row)
	check(main.vow.taken == TOMB and _said(main, empty), "an empty one: and what it takes to open it again")
	_set_tomb(main, WorldData.PLACEABLE_TOMB_SEALED)
	check(panel.recipes.has(row) and panel.recipes.any(func(r: Crafting.Recipe) -> bool: return r.vow == FEW), "its row stays, and a boss's may be taken in its place")
	main.craft_row(panel.recipes.find(row))
	check(main.vow.taken == TOMB and main.hud.refused_now() == NamesKo.refusal(Crafting.WHY_VOW_HELD, "recipe"), "pressed again: refused")
	main.close_crafting()
	inv.clear()

	# On his way: hit, on the surface and below, and a called leader falls to him meanwhile.
	p.blows_taken += 5
	main._physics_process(TICK)
	check(main.vow.taken == TOMB and main.hud.tomb_line.is_empty(), "hit on the surface: it holds")
	var leader: BossFight = main.arenas[Config.MAP_DUNGEON].boss
	leader.sim.state = BossSim.State.DEAD
	main.world_progress().pay_call(Config.CALL_LEADER, "paladin")
	main.travel(Config.MAP_DUNGEON)
	p.teleport(leader.sim.home + Vector2(0, 60))
	_wake(main, leader)
	leader.record.add(p.get_instance_id(), FightRecord.Did.BLOWS, 9)
	main._physics_process(TICK)
	leader.hit(leader.sim.hp, p.get_instance_id())
	main._physics_process(TICK)
	main._vow_unfought(Config.MAP_DUNGEON)
	check(leader.defeated() and main.vow.taken == TOMB and not main.vow.begun and main.vow.names.is_empty(), "a boss's fight is not its fight")
	main.hud.show_record(PackedStringArray())
	var t: Tomb = _at_tomb(main)
	p.blows_taken += 5
	main._physics_process(TICK)
	check_eq(main.hud.tomb_line, NamesKo.vow_now(TOMB, FightRecord.new(), 0, "paladin"), "in its room, still shut: it holds, none counted")
	check(main.hud.tomb_line.ends_with(NamesKo.VOW_ROOM) and not NamesKo.vow_now(FEW, FightRecord.new(), 0, "paladin").contains(NamesKo.VOW_ROOM), "and says that leaving breaks it, which no boss's does")
	check(main.hud.tomb_line_at().x > 100 and UiText.width(main.hud.tomb_line) < 280, "(it fits between the corners: %d px)" % UiText.width(main.hud.tomb_line))
	p.teleport(Vector2(t.floor.position * Config.TILE) - Vector2(0, 9 * Config.TILE))
	main._physics_process(TICK)
	check(main.hud.tomb_line.is_empty() and main.vow.taken == TOMB, "out again before it is opened: no line, and it holds")

	# Opened: the line in the next step's place, and the blow too many.
	_open_tomb(main)
	check(main.vow.begun and main._tomb_on, "it has begun")
	main.hud.show_next_step("다음 할 일")
	check(main.hud.tomb_line_shown() and not main.hud.next_step_shown() and main.hud.tomb_line_at().y == Hud.NEXT_STEP_TOP, "its line stands where the next step did")
	var drawn: String = main.hud.boss_key()
	p.blows_taken += most
	main._physics_process(TICK)
	main._physics_process(TICK)  # the arena counts it, then it is looked at
	check(main.vow.taken == TOMB and main.hud.tomb_line.contains("%d/%d" % [most, most]), "the last it allows: %s" % main.hud.tomb_line)
	check(main.hud.boss_key() != drawn, "and the new number is drawn at once")
	p.teleport(Vector2((t.floor.position + Vector2i(1, -1)) * Config.TILE) + Vector2(8, 12))
	main._physics_process(TICK)
	check_eq(main.vow.taken, TOMB, "in its doorway: still there")
	p.blows_taken += 1
	main._physics_process(TICK)
	main._physics_process(TICK)
	main.hud.show_next_step("다음 할 일")
	check(main.vow.taken.is_empty() and main.hud.tomb_line.is_empty() and main.hud.next_step_shown() and _said(main, "%d번째로 맞았습니다" % (most + 1)), "one more: broken, and why: %s" % str(main.hud._note_texts))
	check_eq(_tomb_is(main), WorldData.PLACEABLE_TOMB_OPEN, "the fight goes on")
	_at_tomb(main)
	_win_tomb(main)
	check(_tomb_is(main) == WorldData.PLACEABLE_TOMB_EMPTY and main.vow.names.is_empty(), "won after that: no name")

	# With other packs in it other numbers: on the line before it is opened and in the fight, and one more breaks it.
	for turn: int in Config.TOMB_TURNS.size():
		_vows(main)
		main.world_progress().tales[Tomb.KEY] = turn
		t = _at_tomb(main)
		var with: FightRecord = FightRecord.new()
		with.pack = turn
		most = Vow.blows(TOMB, "paladin", with)
		check(main.hud.tomb_line.contains("0/%d" % most), "pack %d: %d of them at most: %s" % [turn, most, main.hud.tomb_line])
		_open_tomb(main)
		check(main.vow.begun and t.record.pack == turn, "pack %d: begun, and its record knows" % turn)
		p.blows_taken += most
		main._physics_process(TICK)
		main._physics_process(TICK)
		check(main.vow.taken == TOMB and main.hud.tomb_line.contains("%d/%d" % [most, most]), "pack %d: the last it allows: %s" % [turn, main.hud.tomb_line])
		p.blows_taken += 1
		main._physics_process(TICK)
		main._physics_process(TICK)
		check(main.vow.taken.is_empty() and _said(main, "%d번째로 맞았습니다" % (most + 1)), "pack %d: one more: %s" % [turn, str(main.hud._note_texts)])
		_set_tomb(main, WorldData.PLACEABLE_TOMB_EMPTY)
		main.travel(Config.MAP_SURFACE)
	main.world_progress().tales.erase(Tomb.KEY)

	# Opened while he was not in its room, or empty as he comes: that is none of it, whatever he does there, and it waits for the next opening.
	for state: int in [WorldData.PLACEABLE_TOMB_OPEN, WorldData.PLACEABLE_TOMB_EMPTY]:
		_vows(main)
		_set_tomb(main, state)
		t = _at_tomb(main)
		check_eq([main.vow.taken, main.vow.begun, main.hud.tomb_line], [TOMB, false, NamesKo.VOW_TOMB_NEXT], "tomb %d as he comes: not begun, and told so" % state)
		p.blows_taken += 9
		main._physics_process(TICK)
		if state == WorldData.PLACEABLE_TOMB_OPEN:
			_win_tomb(main)
		main.travel(Config.MAP_SURFACE)
		main._physics_process(TICK)
		check(main.vow.taken == TOMB and main.vow.names.is_empty() and main.hud.tomb_line.is_empty() and not _said(main, "다짐"),
			"tomb %d: held still, and no word of it (%s)" % [state, str(main.hud._note_texts)])
	check(UiText.width(NamesKo.VOW_TOMB_NEXT) < 280, "(that line fits too)")

	# Left, fallen, and closed in the middle of it.
	for how: String in ["left", "fell", "map", "closed"]:
		_vows(main)
		_open_tomb(main)
		check_eq([main.vow.taken, main.vow.begun], [TOMB, true], "%s: setup, begun" % how)
		if how == "left":
			p.teleport(Vector2(t.floor.position * Config.TILE) - Vector2(0, 9 * Config.TILE))
			main._physics_process(TICK)
		elif how == "fell":
			var life: Vitals.Life = p.vitals.life
			p.vitals.life = Vitals.Life.DOWN
			main._watch_tomb_vow(WorldData.PLACEABLE_TOMB_OPEN)
			p.vitals.life = life
			main._watch_tomb_vow(WorldData.PLACEABLE_TOMB_OPEN)
		elif how == "map":
			main.travel(Config.MAP_SURFACE)
			main._physics_process(TICK)
		elif how == "closed":
			main._join_save()
			main.vow = Vow.new()
			main._quit_saved = true  # closed by force: only what the fight's first tick wrote
			_quit(main)
			main = await _open()
			main.ensure_combat(Config.MAP_DUNGEON2)
			p = main.player
			inv = p.inventory
			check_eq([main.vow.taken, main.vow.begun, _tomb_is(main)], [TOMB, true, WorldData.PLACEABLE_TOMB_OPEN], "closed: opened again, it had begun")
			main._physics_process(TICK)
		check(main.vow.taken.is_empty() and main.vow.names.is_empty() and not main._tomb_on, "%s: over" % how)
		check(_said(main, NamesKo.VOW_WHY["fell" if how == "fell" else "left"]), "%s: said why: %s" % [how, str(main.hud._note_texts)])

	# One paid for in another world is not given up for one that costs nothing; the day's from there is.
	_set_tomb(main, WorldData.PLACEABLE_TOMB_SEALED)
	for row_of: StringName in [FEW, TOMB, &"pack_dry"] as Array[StringName]:
		main.vow.take(row_of, "elsewhere")
		check_eq(main._vows_open().has(TOMB), row_of != FEW, "%s held from another world: whether the tomb's may be taken" % row_of)
	main.vow.drop()

	# A leader's vow is not the tomb's.
	main.world_progress().pay_call(Config.CALL_LEADER, "paladin")
	main.vow.take(FEW, main.world_name)
	main.open_crafting(_bench())
	check(not main.hud.crafting.recipes.has(row), "one vow at a time")
	main.close_crafting()
	_set_tomb(main, WorldData.PLACEABLE_TOMB_SEALED)
	_open_tomb(main)
	p.blows_taken += 9
	main._physics_process(TICK)
	check(main.vow.taken == FEW and not main.vow.begun and main.hud.tomb_line.is_empty(), "nor counted at the tomb")
	_win_tomb(main)
	check(main.vow.taken == FEW and main.vow.names.is_empty(), "nor kept there")
	main.vow.drop()

	# A blow too many in the tick the root falls; then kept, with the last it allows in that tick.
	for over: int in [1, 0]:
		_vows(main)
		_open_tomb(main)
		p.blows_taken += most + over
		_win_tomb(main)
		check_eq([main.vow.taken, main.vow.names], [&"", ([] if over == 1 else [TOMB]) as Array[StringName]], "%d over in the last tick" % over)
	check(_said(main, NamesKo.item_of_deed(&"sword_t2", 0, TOMB, "paladin")), "its name is said: %s" % str(main.hud._note_texts))
	for i: int in 3:
		main._physics_process(TICK)
	main._join_save()
	main.vow = Vow.new()
	main._quit_saved = true
	_quit(main)
	main = await _open()
	check_eq(main.vow.names, [TOMB] as Array[StringName], "and was written at once")
	main.open_crafting(_bench())
	check(not main.hud.crafting.recipes.has(row), "done: no row more")
	main.close_crafting()
	# A boss's taken while the tomb's is held.
	main.vow = Vow.new()
	main.vow.take(TOMB, main.world_name)
	main._take_vow(Crafting.recipe(FEW))
	check(main.vow.taken == FEW and _said(main, NamesKo.VOW_LET_GO_TOMB), "the tomb's is let go, and he is told")
	_quit(main)
