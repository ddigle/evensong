extends "res://tests/base_test.gd"
## docs/design/gear-late.md "철 무기의 이름" (FirstDeed): the five that count and what ends like them and does not, the weapon that must be in hand, the names on
## iron and on silver, the one the card tells of next, the character's file, and the line on earth at the leader's door.

const SaveWorldTest := preload("res://tests/test_save_world.gd")
const TICK: float = 1.0 / 60.0
const A: StringName = FirstDeed.AMBUSH
const C: StringName = FirstDeed.CHAPEL
const L: StringName = FirstDeed.LEADER
const P: StringName = FirstDeed.PROCESSION
const S: StringName = FirstDeed.SHRINES
const FEW: StringName = &"few_wounds"

var _dir: String = ""


func run() -> Array[String]:
	_dir = OS.get_temp_dir().path_join("evensong_test_first_deed_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_check_names()
	_check_next()
	_check_words()
	await _check_dungeon()
	await _check_surface()
	await _check_shown()
	await _check_last_blow()
	await _check_door()
	await _check_session()
	SaveWorldTest._remove_dir(_dir)
	return failures


func _classes() -> Array[String]:
	var out: Array[String] = []
	out.assign(Config.CLASS_WEAPONS.keys())
	out.append(Thief.ID)
	return out


static func _iron(class_id: String) -> StringName:
	return StringName(String(Combat.class_weapon(class_id)) + "_t1")


func _check_names() -> void:
	check_eq(Config.FIRST_NAMES.size(), 5, "five of them")
	for id: StringName in Config.FIRST_NAMES:
		check(NamesKo.VOWS.has(id) and not NamesKo.vow_asks(id, "paladin").is_empty() and not Config.VOWS.has(id) and not Config.DAY_NAMES.values().has(id), "%s: a word, what it is, and no vow" % id)
	for class_id: String in _classes():
		ItemDB.set_trial(class_id == Thief.ID)
		var iron: StringName = _iron(class_id)
		var silver: StringName = Vow.silver(class_id)
		check(ItemDB.has(iron) and Vow.is_iron(iron, class_id) and Vow.is_iron(Element.variant(iron, Element.EARTH), class_id), "%s: his iron one, an element on it or not" % class_id)
		for other: StringName in [silver, Combat.class_weapon(class_id), &"armor_t1", &"", &"planks"] as Array[StringName]:
			check(not Vow.is_iron(other, class_id), "%s: not %s" % [class_id, other])
		var v: Vow = Vow.new()
		check_eq(v.goes_by(iron, class_id), &"", "no deed: no name")
		check(v.done_first(A) and not v.done_first(A), "once")
		check_eq([v.goes_by(iron, class_id), v.goes_by(silver, class_id)], [A, A], "%s: iron and silver go by it" % class_id)
		v.taken = FEW
		v.keep()
		check_eq([v.goes_by(iron, class_id), v.goes_by(silver, class_id)], [A, FEW], "%s: a vow's name is the silver one's alone" % class_id)
		v.done_first(L)
		check_eq([v.goes_by(iron, class_id), v.goes_by(silver, class_id)], [L, L], "the last done")
		v.turn(iron, class_id)
		check_eq([v.goes_by(iron, class_id), v.names], [A, [FEW, L, A] as Array[StringName]], "turned on the iron one: the other of its own")
		var seen: Array[StringName] = []
		for i: int in 3:
			v.turn(silver, class_id)
			seen.append(v.goes_by(silver, class_id))
		check_eq(seen, [FEW, L, A] as Array[StringName], "turned on the silver one: each has its turn")
		v.names.assign([FEW, L, A])
		v.turn(iron, class_id)
		check_eq([v.goes_by(iron, class_id), v.names], [L, [FEW, A, L] as Array[StringName]], "%s: a vow's name in front is not the iron one's to turn" % class_id)
		check(v.goes_by(&"planks", class_id).is_empty() and v.goes_by(Combat.class_weapon(class_id), class_id).is_empty(), "nothing else goes by one")
	ItemDB.set_trial(false)
	check(not Vow.is_iron(&"sword_t1", "archer"), "not another class's")


func _check_next() -> void:
	var none: Array[StringName] = []
	var up: int = Config.MAP_SURFACE
	var down: int = Config.MAP_DUNGEON
	check_eq([FirstDeed.next(none, up, true, 3), FirstDeed.next(none, up, false, 3), FirstDeed.next(none, up, false, 0)], [P, A, A], "above: the procession tonight, else what is below")
	check_eq([FirstDeed.next(none, down, true, 3), FirstDeed.next([A], down, true, 3), FirstDeed.next([A, C], down, true, 3)], [A, C, L], "below: what waits there, the leader last")
	check_eq([FirstDeed.next([P], up, false, 3), FirstDeed.next([P], up, false, 1), FirstDeed.next([P], up, true, 3)], [S, S, S], "the shrines once a procession was stopped, however many stand")
	for some: int in [1, 2, 3]:
		for map: int in [up, down]:
			var told: Array[StringName] = []
			while not FirstDeed.next(told, map, false, some).is_empty():
				told.append(FirstDeed.next(told, map, false, some))
			check(told.size() == 5 and told.find(P) < told.find(S), "%d stand: who does as the card says loses none: %s" % [some, told])
	for told: Array[StringName] in [none, [A] as Array[StringName], [A, C] as Array[StringName], [A, C, L] as Array[StringName]] as Array[Array]:
		check(FirstDeed.next(told, up, false, 0) not in [P, S], "he broke them all first: the procession is not told of any more")
	check_eq([FirstDeed.next([A, C, L], up, false, 1), FirstDeed.next([A, C, L], down, false, 2)], [P, P], "nothing else left: the procession, whenever it comes")
	check_eq([FirstDeed.next([A, C, L], up, false, 0), FirstDeed.next([A, C, L, P], down, false, 0)], [&"", &""], "without a shrine neither can be done here any more")
	check_eq([FirstDeed.next(Config.FIRST_NAMES, up, true, 3), FirstDeed.next([A, C, L, P], down, false, 2)], [&"", S], "all done: none; one left: that")
	check_eq(FirstDeed.next([FEW, &"of_later"], up, false, 0), A, "other names are none of these")


func _check_words() -> void:
	for id: StringName in Config.FIRST_NAMES:
		var asks: String = NamesKo.vow_asks(id, "paladin")
		check_eq(UiText.wrap(NamesKo.FIRST_NEXT.format({"asks": asks}), InfoCard.row_width()).size(), 1, "%s: next, on one row" % id)
		check(UiText.width(NamesKo.FIRST_MADE.format({"asks": asks})) <= Hud.note_room(Vector2i(480, 270)), "%s: as the weapon is made, one line" % id)
	check(UiText.width(NamesKo.leader_earth(false)) <= Hud.note_room(Vector2i(480, 270)), "the line at the leader's door too")
	for class_id: String in _classes():
		ItemDB.set_trial(class_id == Thief.ID)
		var iron: StringName = _iron(class_id)
		var silver: StringName = Vow.silver(class_id)
		var p: Player = Player.new()
		p.setup(WorldData.new(), class_id, Vector2.ZERO)
		p.third_on = true  # the longest its card gets
		var row: WornPanel = WornPanel.new()
		row.visible = true
		row._who = p
		row._weapon = ItemStack.new(iron, 1, 0)
		check(not row.named().has_area(), "%s: no deed and none to tell of: no card" % class_id)
		row.next_deed = A
		check(row.named().has_area() and row.called(row._weapon) == NamesKo.item(iron, 0), "%s: one to tell of: a card, its own name" % class_id)
		row._weapon = ItemStack.new(silver, 1, 0)
		check(not row.named().has_area(), "%s: the silver one gets none that way" % class_id)
		for id: StringName in Config.FIRST_NAMES:
			row.vow.names.assign([id])
			for item: StringName in [iron, silver, Element.variant(iron, Element.EARTH), Element.variant(silver, Element.ICE)] as Array[StringName]:
				row._weapon = ItemStack.new(item, 1, 0)
				check(row.called(row._weapon).begins_with(NamesKo.VOWS[id]) and UiText.width(row.called(row._weapon)) <= WornPanel.NAME_ROOM, "%s in its row" % row.called(row._weapon))
				check(UiText.width(NamesKo.FIRST_NAMED.format({"weapon": NamesKo.item_of_deed(item, 0, id, class_id)})) <= Hud.note_room(Vector2i(480, 270)), "%s: said in one line" % item)
		# The card of the one in his hand: the next deed stands on it. Set beside another in his hand it may go, but only after the third blow's line.
		var bag: Inventory = p.inventory
		for id: StringName in Config.FIRST_NAMES:
			for worn: bool in [false, true]:
				for rival: StringName in [&"", Combat.class_weapon(class_id), silver] as Array[StringName]:
					bag.slots.fill(null)
					bag.slots[0] = ItemStack.new(Element.variant(iron, Element.FIRE), 1, 0)
					if worn:
						bag.slots[0].durability = bag.slots[0].max_durability() / 2
					bag.slots[1] = ItemStack.new(rival, 1, 0) if not rival.is_empty() else null
					bag.selected = 1
					var beside: InfoCard.Content = InfoCard.of_gear(bag.slots[0], bag, p, [] as Array[WorldData.Chest], id)
					check(beside.says(NamesKo.FIRST_NEXT.format({"asks": NamesKo.vow_asks(id, class_id)})) or not beside.says(InfoCard.third_line(bag.slots[0], p)),
						"%s %s, %s in hand: the third blow's line goes before %s" % [iron, "worn" if worn else "whole", rival, id])
					bag.selected = 0
					var card: InfoCard.Content = InfoCard.of_gear(bag.slots[0], bag, p, [] as Array[WorldData.Chest], id)
					check(card.says(NamesKo.FIRST_NEXT.format({"asks": NamesKo.vow_asks(id, class_id)})), "%s %s beside %s: its card tells of %s" % [iron, "worn" if worn else "whole", rival, id])
					check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BAG_MAX_H - 2 * UiText.LINE, "%s: and is no taller than it may be" % iron)
		bag.slots[0] = ItemStack.new(silver, 1, 0)
		check(not InfoCard.of_gear(bag.slots[0], bag, p, [] as Array[WorldData.Chest], A).says(NamesKo.FIRST_NEXT.format({"asks": NamesKo.vow_asks(A, class_id)})), "%s: not on the silver one's" % class_id)
		# The card of the weapon's row: all five known, the longest there is.
		var v: Vow = Vow.new()
		v.names.assign(Config.FIRST_NAMES)
		var last: InfoCard.Content = InfoCard.of_names(v, ItemStack.new(iron, 1, 0), class_id, &"")
		check(last.says(NamesKo.FIRST_DONE.format({"asks": NamesKo.vow_asks(S, class_id)})) and last.says(NamesKo.hint("rename")), "%s: what was done, and how to turn" % class_id)
		var bare: InfoCard.Content = InfoCard.of_names(Vow.new(), ItemStack.new(iron, 1, 0), class_id, A)
		check(bare.says(NamesKo.FIRST_NEXT.format({"asks": NamesKo.vow_asks(A, class_id)})) and not bare.says(NamesKo.hint("rename")), "%s: no name yet: only what gives one" % class_id)
		row.free()
		p.free()
	ItemDB.set_trial(false)


func _open(flags: PackedStringArray = ["--test-no-spawns"]) -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + _dir, "--world=Firsts", "--character=Smith", "--class=paladin", "--seed=1"]) + flags)
	add_node(main)
	main.set_physics_process(false)
	await await_frames(1)
	main.player.local_input = false
	main.ensure_combat(Config.MAP_DUNGEON)
	return main


func _quit(main: Main) -> void:
	main.get_parent().remove_child(main)
	main.free()


func _hold(main: Main, item: StringName) -> void:
	main.player.inventory.slots[main.player.inventory.selected] = ItemStack.new(item, 1, 0)


func _said(main: Main, text: String) -> int:
	return Array(main.hud._note_texts).count(text)


func _word(id: StringName, item: StringName = &"sword_t1") -> String:
	return NamesKo.FIRST_NAMED.format({"weapon": NamesKo.item_of_deed(item, 0, id, "paladin")})


## How often the name of deed `id` is told: not while a note stands or the fight's record does, before a boss or to who is down; then once, and alone.
func _told(main: Main, id: StringName) -> int:
	var hud: Hud = main.hud
	var early: int = _said(main, _word(id))
	hud._note_texts.clear()
	hud._note_until.clear()
	hud.note("a note", 4000)
	hud._record_until = 1  # read, if there was one
	main._physics_process(TICK)
	early += _said(main, _word(id))
	hud._note_texts.clear()
	hud._note_until.clear()
	hud.show_record(PackedStringArray(["a record"]))
	main._physics_process(TICK)
	early += _said(main, _word(id))
	hud._record_until = Time.get_ticks_msec() + 60000
	main._physics_process(TICK)
	early += _said(main, _word(id))
	hud._record_until = 1
	hud.boss_ratio = 0.5
	hud.say_kept_back()
	hud.boss_ratio = -1.0
	early += _said(main, _word(id))
	var life: Vitals.Life = main.player.vitals.life
	main.player.vitals.life = Vitals.Life.DOWN
	hud.say_kept_back()
	main.player.vitals.life = life
	early += _said(main, _word(id))
	check_eq(early, 0, "%s: not told over what came with it" % id)
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._since_fight = Config.NOTE_CALM_TICKS
	hud._calm = Config.NOTE_CALM_TICKS  # the pause before it is over
	main._physics_process(TICK)
	var told: int = _said(main, _word(id))
	hud._note_texts.clear()
	hud._note_until.clear()
	hud._calm = Config.NOTE_CALM_TICKS
	main._physics_process(TICK)
	return told + _said(main, _word(id))


## Goes to test room `room` with `item` in hand (the room itself gives him his iron weapon).
func _go(main: Main, room: String, item: StringName) -> void:
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=" + room])))
	main.player.inventory.slots.fill(null)
	_hold(main, item)


## Fights the ambush of test room "ambush" out with `item` in hand: each falls as it comes.
func _beat(main: Main, a: Arena, item: StringName) -> void:
	var before: int = a.ambush.beaten
	a.ambush.places[0].rest = 0
	_go(main, "ambush", item)
	for t: int in 20 * 60:
		main.player.vitals.hp = Config.PLAYER_HP_MAX
		main._physics_process(TICK)
		if a.ambush.beaten > before:
			main._physics_process(TICK)  # the look at what was done comes before the arenas' step: a tick later
			return
		for h: HereticSim in a.heretics:
			if h.alive() and a.ambush.came.has(h):
				a.hit_heretic(h, 999, main.player.get_instance_id())
	check(false, "setup: the ambush was beaten")


## The three below, each to its true end in the game: with another weapon no name, with the iron one its name, once; then the file.
func _check_dungeon() -> void:
	var main: Main = await _open([])
	var a: Arena = main.arenas[Config.MAP_DUNGEON]
	main.travel(Config.MAP_DUNGEON)
	main._physics_process(TICK)
	a.heretics.clear()
	_beat(main, a, &"sword")
	check(main.vow.names.is_empty(), "with the plain sword: no name")
	_beat(main, a, &"sword_t2")
	check(main.vow.names.is_empty(), "nor with the silver one")
	_beat(main, a, &"sword_t1")
	check_eq([main.vow.names, _told(main, A)], [[A] as Array[StringName], 1], "with the iron one: its name, said")
	check(main._vow_unsaved or main.character.vow.names.has(A), "and for the file at once, not at the next save")
	check(main.hud.next_deed == C, "and the next to tell of")
	_beat(main, a, &"sword_t1")
	check_eq(main.vow.names, [A] as Array[StringName], "once")
	# The rest of one gave up because every way in was shut: beaten, and no name.
	main.vow.names.clear()
	a.ambush.beaten += 1
	a.ambush.shut_out = Config.AMBUSH_SHUT_OUT
	main._physics_process(TICK)
	check(main.vow.names.is_empty(), "who shut them out has beaten nobody")
	a.ambush.shut_out = 0
	# What the arena has only from later on had not been at nought before: nothing was done.
	var chapel: Chapel = a.chapel
	a.chapel = null
	main._physics_process(TICK)
	a.chapel = chapel
	main._physics_process(TICK)
	check(main.vow.names.is_empty(), "a chapel come to be known is none broken off")

	# The chapel: prayed to the end it is nothing; the priest dead before that it is.
	a.heretics.clear()
	a.chapel._over()
	_go(main, "chapel", &"sword_t1")
	main._physics_process(TICK)
	main._physics_process(TICK)
	check(a.chapel.prayed > 0, "setup: they pray, and he saw it")
	a.chapel.prayed = Config.CHAPEL_PRAYER_TICKS
	main._physics_process(TICK)
	main._physics_process(TICK)
	check(a.chapel.prayed == -1 and main.vow.names.is_empty(), "the prayer done: nothing")
	a.heretics.clear()
	a.chapel._over()
	_go(main, "chapel", &"sword_t1")
	main._physics_process(TICK)
	main._physics_process(TICK)
	# A bottle in his hand as it ends: the sword beside it is the weapon he has.
	main.player.inventory.slots[main.player.inventory.selected] = ItemStack.new(&"potion_healing", 1, 0)
	var beside: int = (main.player.inventory.selected + 1) % main.player.inventory.hotbar_size
	main.player.inventory.slots[beside] = ItemStack.new(&"sword_t1", 1, 0)
	main.player.inventory.slots[beside].durability = 0
	a.hit_heretic(a.chapel.priest, 999, main.player.get_instance_id())
	main._physics_process(TICK)
	main._physics_process(TICK)
	check_eq([a.chapel.broken, main.vow.names], [1, [C] as Array[StringName]], "broken off, a bottle in his hand and the sword broken: it counts")

	# The leader: the first time and called back.
	a.heretics.clear()
	main.player.inventory.slots.fill(null)
	_hold(main, &"sword")
	var f: BossFight = a.boss
	main.player.teleport(f.sim.home + Vector2(0, 60))
	f.wake([main.player] as Array[Player])
	f.frozen = true
	main._physics_process(TICK)
	f.hit(f.sim.hp, main.player.get_instance_id())
	main._physics_process(TICK)
	check_eq([f.defeated(), main.vow.names], [true, [C] as Array[StringName]], "the leader with the plain sword: no name")
	main.player.teleport(f.sim.home + Vector2(0, 2000))
	main.player.inventory.add(ItemDB.MONEY, 80)
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.RELIC
	main.open_crafting(at)
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(Config.CALL_LEADER)))
	main.close_crafting()
	_hold(main, &"sword_t1_earth")
	main.player.teleport(f.sim.home + Vector2(0, 60))
	f.wake([main.player] as Array[Player])
	f.frozen = true
	main._physics_process(TICK)
	f.hit(f.sim.hp, main.player.get_instance_id())
	main._physics_process(TICK)
	var waits: Array = main.hud._kept_back.map(main.hud._words_of).filter(func(t: String) -> bool: return not t.begins_with("컬렉션"))
	check_eq([main.vow.names, waits], [[C, L] as Array[StringName], [_word(C), _word(L)]], "called back and beaten in iron: his name, without the element's")
	main.hud._kept_back.remove_at(0)
	check_eq(_told(main, L), 1, "and told of when his fall and its record have been read")

	# In a session these arenas are nobody's (what is told counts there: _check_session), and what was won meanwhile is not made up for after it.
	var role: NetSession.Role = main.net.role
	main.net.role = NetSession.Role.HOST
	main._watch_firsts()
	a.ambush.beaten += 1
	main._watch_firsts()
	main.net.role = role
	main._watch_firsts()
	check_eq(main.vow.names, [C, L] as Array[StringName], "nothing counts there, nor afterwards")
	check(main.save_now("test"), "saved")
	_quit(main)
	main = await _open()
	check_eq([main.vow.names, main.vow.goes_by(&"sword_t1", "paladin")], [[C, L] as Array[StringName], L], "opened again: both, the last one shown")
	main.vow.names.clear()
	main.save_now("test")
	_quit(main)


## The two above: the priest's death stops a procession for a name, the morning does not; the last shrine and not the ones before it.
func _check_surface() -> void:
	var main: Main = await _open([])
	var a: Arena = main.arenas[Config.MAP_SURFACE]
	main.day_clock.set_ticks(DayClock.ticks_for("night"))
	_hold(main, &"sword_t1")
	main._physics_process(TICK)
	check(a.procession != null and FirstDeed.shrines(a) > 1, "setup: a surface with its shrines")
	_go(main, "procession", &"sword_t1")
	main._physics_process(TICK)
	check(a.procession.priest != null and FirstDeed.tonight(a, 1, true), "setup: they come by")
	a.procession.night_over()
	main._physics_process(TICK)
	main._physics_process(TICK)
	check(main.vow.names.is_empty() and a.procession.beaten == 0, "their night over: nothing")
	a.heretics.clear()
	_go(main, "procession", &"sword_t1")
	main._physics_process(TICK)
	a.heretics.clear()
	main._physics_process(TICK)
	main._physics_process(TICK)
	check(a.procession.priest == null and a.procession.beaten == 0 and main.vow.names.is_empty(), "the priest gone from the map alive: nothing")
	_go(main, "procession", &"sword_t1")
	main._physics_process(TICK)
	var priest: HereticSim = a.procession.priest
	if check(priest != null, "setup: they come by again"):
		a.hit_heretic(priest, 9999, main.player.get_instance_id())
		a.hit_heretic(priest, 9999, main.player.get_instance_id())
	for i: int in 5:
		main._physics_process(TICK)
	check_eq([a.procession.beaten, main.vow.names, _told(main, P)], [1, [P] as Array[StringName], 1], "the priest felled: the name")
	check(not FirstDeed.tonight(a, 1, true), "and none comes any more tonight")

	var up: Array[int] = a.spread.standing_shrines()
	for i: int in up.size():
		check(not main.vow.names.has(S), "%d of %d still stand: not yet" % [up.size() - i, up.size()])
		for e: EditLog.WorldEdit in a.damage_ash_shrine(up[i], Config.ASH_SHRINE_HP):
			main.world.apply_edit(e)
		main._physics_process(TICK)
	check_eq([main.vow.names, _told(main, S)], [[P, S] as Array[StringName], 1], "the last one down: the name")
	main.vow.names.clear()
	main._look_for_next()
	check_eq(main.hud.next_deed, A, "without a shrine the card tells of what is below")
	check(main.save_now("test"), "saved")
	_quit(main)
	# Opened again with none standing: that was done before, and is no news.
	main = await _open()
	_hold(main, &"sword_t1")
	for i: int in 3:
		main._physics_process(TICK)
	check(FirstDeed.shrines(main.arenas[Config.MAP_SURFACE]) == 0 and main.vow.names.is_empty(), "a world whose shrines lie in ruins: no name for it")
	_quit(main)
	SaveWorldTest._remove_dir(_dir)
	# Which evening: the day one comes, till the evening has begun; then only one that was called.
	main = await _open()
	a = main.arenas[Config.MAP_SURFACE]
	var day: int = 1
	while not Procession.comes(main.world_seed(), day):
		day += 1
	check(FirstDeed.tonight(a, day, false) and not FirstDeed.tonight(a, day, true) and not FirstDeed.tonight(a, day + 1, false), "the day it comes, till dusk")
	check(not FirstDeed.tonight(null, day, false), "no surface: none")
	_quit(main)


## As the iron weapon is made, in the gear window, over the hotbar; a click turns the name of the weapon that is shown.
func _check_shown() -> void:
	var main: Main = await _open()
	var bag: Inventory = main.player.inventory
	bag.add(&"ingot_iron", 6)
	bag.add(&"planks", 4)
	main._look_for_next()
	var made: String = NamesKo.FIRST_MADE.format({"asks": NamesKo.vow_asks(main.hud.next_deed, "paladin")})
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	main.open_crafting(at)
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(&"sword_t1")))
	check(bag.count_of(&"sword_t1") == 1 and _said(main, made) == 1, "made: told that what he does first with it is its name: %s" % [main.hud._note_texts])
	for day: int in [0, 0, 1, 1] as Array[int]:
		main.world_progress().day += day
		bag.add(&"ingot_iron", 2)
		bag.add(&"planks", 1)
		bag.slots[bag.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"sword_t1")] = null
		main.hud._note_texts.clear()
		main.hud.crafting.hammer = null
		main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(&"sword_t1")))
		check(bag.count_of(&"sword_t1") == 1 and _said(main, made) == day, "another, %d days on: told once a day: %s" % [day, main.hud._note_texts])
	main.world_progress().day += 1
	main.vow.names.assign([A])
	main.hud._note_texts.clear()
	main.hud.crafting.hammer = null  # the first has cooled
	main.craft_row(main.hud.crafting.recipes.find(Crafting.recipe(&"sword_t1")))
	check(bag.count_of(&"sword_t1") == 2 and not Array(main.hud._note_texts).any(func(t: String) -> bool: return t.contains(NamesKo.FIRST_MADE.get_slice("{", 0))), "with a name already: not again")
	main.close_crafting()
	main.vow.names.clear()
	bag.slots.fill(null)
	_hold(main, &"sword_t1")
	main.hud.set_open(true)
	main.hud._process(TICK)
	var row: Rect2i = main.hud.worn.named()
	check(row.has_area(), "no name yet: the weapon's row has a card")
	main.hud.hover_at(Vector2(row.get_center()))
	var next: String = NamesKo.FIRST_NEXT.format({"asks": NamesKo.vow_asks(main.hud.next_deed, "paladin")})
	check(main.hud.card_now().says(next), "it tells what gives one")
	main.hud.hover_at(Vector2(-1, -1))
	check(main.hud.card_now().says(next), "and so does the weapon's own, in hand")
	main.vow.names.assign([A, FEW, C])
	main.hud._process(TICK)
	main.hud._part_clicked(Vector2(row.get_center()))
	check_eq([main.vow.goes_by(&"sword_t1", "paladin"), main.vow.names], [A, [FEW, C, A] as Array[StringName]], "a click takes the other of the iron one's")
	main.hud._held_key = "x"
	main.hud._text_key()
	check_eq(main.hud._held_name, NamesKo.item_of_deed(&"sword_t1", 0, A, "paladin"), "taken in hand it is called by it")
	bag.slots.fill(null)
	main.turn_name()
	check_eq(main.vow.names, [FEW, C, A] as Array[StringName], "with no weapon at all there is nothing to turn")
	main.vow.names.clear()
	_quit(main)


## An elite falls to him with nobody else about: the entry it fills is counted a tick later, and is said all the same only after a pause (Hud.calm).
func _check_last_blow() -> void:
	var main: Main = await _open()
	main.travel(Config.MAP_DUNGEON)
	var a: Arena = main.arena_here()
	a.heretics.clear()
	var elite: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(40, 0), HereticSim.KNIFE, true)
	elite.state = HereticSim.State.CHASE
	main._physics_process(TICK)
	check(main.hud.fighting, "setup: he is after him")
	a.hit_heretic(elite, 100000, main.player.get_instance_id())
	var says: String = NamesKo.entries_new([&"elite_down"], 1, main.world_collection().there_are())
	var early: int = 0
	for i: int in Config.NOTE_CALM_TICKS - 10:
		main._physics_process(TICK)
		early += _said(main, says)
		main.hud._note_texts.clear()  # whatever else comes is read at once
		main.hud._note_until.clear()
	check(not elite.alive() and main.world_collection().has(&"elite_down"), "he fell, and is in the collection")
	check(early == 0 and main.hud.notes_or_will(says), "which is still to be said (%d)" % early)
	var told: int = 0
	for i: int in 60:
		main._physics_process(TICK)
		told += _said(main, says)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
	check_eq(told, 1, "and is, once")
	_quit(main)
	SaveWorldTest._remove_dir(_dir)


## Near the sleeping leader's room, once, and only who has a weapon it could be put on and no earth.
func _check_door() -> void:
	for row: Array in [[[&"sword_t1"], 1], [[&"sword"], 0], [[&"sword_t1_earth"], 0], [[&"sword_t1_fire", &"sword_t1_earth"], 0], [[&"sword_t1_fire"], 1], [[&"bow_t1"], 0], [[&"sword_t1", Main.CIRCLE_ROW], 1]]:
		var things: Array = row[0]
		var times: int = row[1]
		var words: String = NamesKo.leader_earth(things.has(Main.CIRCLE_ROW))  # a circle made already: not told to make one
		var main: Main = await _open()
		var f: BossFight = main.arenas[Config.MAP_DUNGEON].boss
		main.player.inventory.slots.fill(null)
		for i: int in things.size():
			var id: StringName = things[i]
			main.player.inventory.slots[i] = ItemStack.new(id, 1, 0)
		main.travel(Config.MAP_DUNGEON)
		main._physics_process(TICK)
		main.player.teleport(f.sim.home + Vector2(0, 60))
		for id: StringName in Element.CRYSTALS:
			main.player.inventory.seen.erase(id)
		main._watch_leader()
		check_eq(_said(main, words), 0, "%s: nor at his door who has never had a crystal" % [things])
		main.player.teleport(f.sim.home + Vector2(0, 2000))
		main.player.inventory.seen[&"crystal_ice"] = true
		main._watch_leader()
		check_eq(_said(main, words), 0, "%s: not on the way" % [things])
		main.player.teleport(f.sim.home + Vector2(0, 60))
		main.hud.fighting = true
		main._watch_leader()
		check_eq(_said(main, words), 0, "%s: not with a foe after him" % [things])
		for i: int in 3:
			main._physics_process(TICK)
		check_eq(_said(main, words), times, "%s: at his door" % [things])
		if times > 0:
			main.hud._note_texts.clear()
			main.player.teleport(f.sim.home + Vector2(0, 2000))
			main._physics_process(TICK)
			main.player.teleport(f.sim.home + Vector2(0, 60))
			main._physics_process(TICK)
			check_eq(_said(main, words), 0, "once")
			main.hud.calm(true)
			main.hud.note_later("a word")
			main.travel(Config.MAP_SURFACE)
			main.hud._note_texts.clear()
			main.hud._note_until.clear()
			for i: int in Config.NOTE_CALM_TICKS + 1:
				main._guide_tick()
			check_eq(_said(main, "a word"), 1, "what waited for the end of a fight is said past the stairs too")
			main.hud.note_later("another")
			main.player.vitals.life = Vitals.Life.DEAD
			main._on_respawn_due(main.player)
			main.hud._note_texts.clear()
			main.hud._note_until.clear()
			for i: int in Config.NOTE_CALM_TICKS + 1:
				main._guide_tick()
			check_eq([main.player.vitals.alive(), _said(main, "another")], [true, 1], "and to who died and stood up again")
		_quit(main)
		SaveWorldTest._remove_dir(_dir)


## In a session, on a guest's machine (as tests/test_session_notes.gd: main.tscn made a client with nothing on the wire): what he is told gives him the name
## if he is near and has his iron one. That the words come to those they should: tests/test_net_names.gd.
func _check_session() -> void:
	var main: Main = await _open()
	main.set_physics_process(false)
	var p: Player = main.player
	p.local_input = false
	var land: WorldData = main.world.data
	var below: WorldData = main.worlds[Config.MAP_DUNGEON].data
	var site: BossFight.Site = main.arenas[Config.MAP_DUNGEON].boss.site()
	var me: NetMember = NetMember.new()
	me.slot = 1
	me.player = p
	me.class_id = p.class_id()
	main.net.role = NetSession.Role.CLIENT
	main.net.client = SessionClient.new(main.net)
	main.net.members = {1: me}
	main.net.local = me
	var combat: NetCombat = NetCombat.new()
	combat.known = true
	main.net.client.combat = combat
	var go: Callable = func(data: WorldData) -> void:
		p.data = data
		me.map_id = data.map_id
		main.current_map = data.map_id
		combat.map = data.map_id
		combat.arena = Arena.mirror(data)
	var stand: Vector2 = p.sim_position
	var here: Vector2i = Aim.feet_cell(stand)
	var far: Vector2i = here + Vector2i(ceili(FirstDeed.NEAR_PX / Config.TILE) + 1, 0)
	var had: Callable = func(what: Callable) -> Array[StringName]:
		main.vow.names.clear()
		what.call()
		return main.vow.names.duplicate()
	go.call(below)
	_hold(main, &"sword_t1")
	var told: Callable = func(note: int, cell: Vector2i, map: int) -> void: main._on_told(note, cell, 0, map)
	for row: Array in [[NetProtocol.Note.CHAPEL_BROKEN, C], [NetProtocol.Note.AMBUSH_BEATEN, A]]:
		var id: StringName = row[1]
		check_eq(had.call(told.bind(row[0], here, Config.MAP_DUNGEON)), [id] as Array[StringName], "%s: near" % id)
		check_eq(had.call(told.bind(row[0], far, Config.MAP_DUNGEON)), [] as Array[StringName], "%s: too far off" % id)
		check_eq(had.call(told.bind(row[0], here, Config.MAP_DUNGEON2)), [] as Array[StringName], "%s: another map's" % id)
	go.call(main.worlds[Config.MAP_DUNGEON2].data)
	check_eq(had.call(told.bind(NetProtocol.Note.AMBUSH_BEATEN, here, Config.MAP_DUNGEON2)), [] as Array[StringName], "the second dungeon's ambush is another thing")
	go.call(below)
	main._prayer_ours = true
	check_eq(had.call(told.bind(NetProtocol.Note.CHAPEL_BROKEN, far, Config.MAP_DUNGEON)), [] as Array[StringName], "who was there as they were seen and has left since")
	_hold(main, &"sword_t2")
	check_eq(had.call(told.bind(NetProtocol.Note.CHAPEL_BROKEN, here, Config.MAP_DUNGEON)), [] as Array[StringName], "not with the silver one")
	_hold(main, &"sword_t1")
	combat.arena.boss = BossFight.mirror(combat.arena, site, false)
	var f: BossFight = combat.arena.boss
	for row: Array in [["near", 60.0, BossSim.LEADER, 1], ["too far off", FirstDeed.NEAR_PX + 1.0, BossSim.LEADER, 0], ["the saint", 60.0, BossSim.SAINT, 0]]:
		var off: float = row[1]
		var who: StringName = row[2]
		f.sim.pos = p.sim_position + Vector2(off, 0.0)
		var won: Array[StringName] = had.call(func() -> void: main._on_fight_won(FightRecord.new(), who))
		check_eq(won.size(), row[3], "the fight won, %s: %s" % [row[0], won])
	go.call(land)
	# The procession's end is told in the same words whatever ended it: he has it if its priest is seen to fall near him, now or a moment later.
	for row: Array in [["he lies there", 0, 40.0, true, 1], ["he is seen to fall a moment later", 20, 40.0, true, 1], ["he lives: something else stopped them", 0, 40.0, false, 0],
			["he fell far off", 0, FirstDeed.NEAR_PX + 1.0, true, 0], ["another falls later", FirstDeed.PRIEST_LATE_TICKS, 40.0, true, 0]]:
		var later: int = row[1]
		var away: float = row[2]
		var falls: bool = row[3]
		combat.arena.heretics.clear()
		var h: HereticSim = HereticSim.new()
		h.make(HereticSim.PRIEST, true)
		h.torch = true
		h.pos = p.sim_position + Vector2(away, 0.0)
		combat.arena.heretics.append(h)
		var got: Array[StringName] = had.call(func() -> void:
			main._on_told(NetProtocol.Note.PROCESSION_STOPPED, far, 0, Config.MAP_SURFACE)
			main._ticks_run += later
			h.state = HereticSim.State.DEAD if falls else h.state
			main._watch_firsts()
			main._watch_firsts())
		check_eq(got.size(), row[4], "the procession, %s: %s" % [row[0], got])
		main._firsts._priest_until = 0
	combat.arena.heretics.clear()
	# The last of the shrines, for who stood near one of them as it broke, whichever; nothing below, nor while one stands.
	var stands: Array[Vector2i] = []
	for y: int in land.size.y:
		for x: int in land.size.x:
			if land.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_ASH_SHRINE:
				stands.append(Vector2i(x, y))
	check(stands.size() > 1 and FirstDeed.shrines_on(land) == stands.size() and FirstDeed.shrines(main.arenas[Config.MAP_SURFACE]) == stands.size(), "%d stand, the host's count and the map's" % stands.size())
	# What the card tells of next: a procession that is called, a shrine once one was stopped.
	main.day_clock.pinned = false
	main.day_clock.set_ticks(Config.DAY_TICKS + 10)
	main._on_told(NetProtocol.Note.PROCESSION_COMES, Walls.NO_CELL, 0, Config.MAP_SURFACE)
	main.vow.names.clear()
	main._look_for_next()
	check_eq(main.hud.next_deed, P, "one is on its way")
	main._on_told(NetProtocol.Note.PROCESSION_DONE, far, 0, Config.MAP_SURFACE)
	main._look_for_next()
	check_eq(main.hud.next_deed, A, "it is over for tonight")
	var stood: Vector2 = p.sim_position
	for by: int in range(-1, stands.size()):  # the one he was near, -1: none
		main._firsts.by_shrine = false
		for cell: Vector2i in stands:
			land.set_value(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_ASH_SHRINE)
		for i: int in stands.size():
			var last: bool = i == stands.size() - 1
			var broke: Callable = main._note_broken.bind(WorldData.PLACEABLE_ASH_SHRINE_BROKEN, stands[i])
			land.set_value(WorldData.Layer.PLACEABLE, stands[i], WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
			p.sim_position = WayMap.middle_of(stands[i]) + Vector2(FirstDeed.NEAR_PX + (-1.0 if i == by else 1.0), 0)
			if last:
				p.data = below
				check_eq(had.call(broke), [] as Array[StringName], "the last one, and he is below")
				p.data = land
			check_eq(had.call(broke), ([S] if last and by >= 0 else []) as Array[StringName], "shrine %d of %d, near number %d" % [i + 1, stands.size(), by + 1])
	p.sim_position = stood
	main.vow.names.assign([A, C, L])
	main._look_for_next()
	check(main.hud.next_deed.is_empty(), "no shrine, no procession: nothing left to tell of")
	main._vow_unsaved = false
	main.vow.names.clear()
	main.hud._kept_back.clear()
	main._done_first(C)
	check(main._vow_unsaved and main.hud._kept_back.size() == 1, "for his file, and to be told once it is quiet")
	main.net.client = null
	main.net.local = null
	main.net.members = {}
	main.net.role = NetSession.Role.OFFLINE
	_quit(main)
