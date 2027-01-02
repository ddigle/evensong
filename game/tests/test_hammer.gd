extends "res://tests/base_test.gd"
## The one more blow after a repair at the anvil (items/hammer.gd, Main.craft_row; docs/design/gear.md "망치질"): when it counts, what it gives, that
## no press of it makes or spends anything, and where the uses that do not wear stay (the bag, the maps, a death, a chest, a save; not a drop).

const PM := preload("res://tests/test_prayer_main.gd")
const Combats := preload("res://tests/test_combat.gd")
const REPAIR: StringName = &"repair_sword_t1"


func run() -> Array[String]:
	_check_moment()
	_check_wear()
	_check_card()
	_check_every_card()
	await _check_main()
	for role: NetSession.Role in [NetSession.Role.HOST, NetSession.Role.CLIENT] as Array[NetSession.Role]:
		await _check_session(role)
	return failures


func _check_moment() -> void:
	check(Hammer.judge(0) == Hammer.Blow.NONE and Hammer.judge(Config.HAMMER_GRACE_TICKS - 1) == Hammer.Blow.NONE, "a double click is no blow")
	check(Hammer.judge(Config.HAMMER_GRACE_TICKS) == Hammer.Blow.EARLY and Hammer.judge(Config.HAMMER_FROM_TICKS - 1) == Hammer.Blow.EARLY, "early")
	check(Hammer.judge(Config.HAMMER_FROM_TICKS) == Hammer.Blow.HIT and Hammer.judge(Config.HAMMER_UNTIL_TICKS - 1) == Hammer.Blow.HIT, "the moment")
	check_eq(Hammer.judge(Config.HAMMER_UNTIL_TICKS), Hammer.Blow.LATE, "late")
	var lag: int = Config.HAMMER_LAG_TICKS
	check(not Hammer.allows(Config.HAMMER_FROM_TICKS - lag - 1) and Hammer.allows(Config.HAMMER_FROM_TICKS - lag) and Hammer.allows(Config.HAMMER_UNTIL_TICKS + lag - 1)
		and not Hammer.allows(Config.HAMMER_UNTIL_TICKS + lag), "a host takes one the link moved by so much and no more")
	var hits: int = 0
	for t: int in range(Config.HAMMER_GRACE_TICKS, Config.HAMMER_TICKS):
		hits += int(Hammer.judge(t) == Hammer.Blow.HIT)
	check(hits * 3 >= Config.HAMMER_TICKS - Config.HAMMER_GRACE_TICKS, "a press at any time at all meets it one time in three or more (%d ticks)" % hits)
	var h: Hammer = Hammer.new(Crafting.recipe(REPAIR), ItemStack.new(&"sword_t1", 1, 0))
	var n: int = 1
	while h.step():
		n += 1
		check(h.glow() == 1.0 or Hammer.judge(h.ticks) != Hammer.Blow.HIT, "brightest all through the moment (%d)" % h.ticks)
	check_eq(n, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS, "left alone it cools, then rests as after a blow")
	check(h.blow == Hammer.Blow.LATE and h.strike() == Hammer.Blow.NONE, "it was late: a press then does nothing")


func _check_wear() -> void:
	var inv: Inventory = Inventory.new()
	inv.add(&"sword_t1", 1)
	var s: ItemStack = inv.stack_at(0)
	s.tempered = 2
	for left: int in [120, 120, 119]:
		Gear.wear_weapon(inv, 0, &"sword_t1")
		check_eq(s.durability, left, "two uses for nothing, then as ever")
	inv.armor = ItemStack.new(&"armor_t1", 1, 0)
	inv.armor.tempered = 1
	for left: int in [100, 99]:
		Gear.wear_armor(inv)
		check_eq(inv.armor.durability, left, "a hit on the armour the same")
	s.tempered = 3
	inv.select(0)
	inv.armor.durability = 0
	check_eq(Gear.wear_on_death(inv, Gear.in_use(inv, "paladin")), 1, "a death")
	check(s.durability == 119 - Gear.death_wear_points(&"sword_t1") and s.tempered == 3, "is no use of it: it wears")
	check_eq(s.copy().tempered, 3, "a copy is the same")
	# format-29: a chest's cell holds them (Storage.moved), and so does a save (the character file's "tempered").
	var chest: WorldData.Chest = WorldData.Chest.new()
	check(Storage.store(chest, inv, 0).ok(), "into a chest")
	check(chest.slots.any(func(c: ItemStack) -> bool: return c != null and c.tempered == 3), "the chest's piece has its uses")
	check(Storage.take(chest, inv, 0).ok(), "and back")
	var left: int = 119 - Gear.death_wear_points(&"sword_t1")
	check(inv.stack_at(0).durability == left and inv.stack_at(0).tempered == 3, "the durability came back, and the uses with it")
	var read: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(CharacterSave.from_inventory("a", "paladin", inv)))
	check(read.ok() and read.character.stacks[0].durability == left and read.character.stacks[0].tempered == 3, "a save read back: the same, its uses too (%s)" % read.error)


## Every piece of gear, with every element, for the five classes, beside what they may wear or fight with, uses that do not wear on it or not:
## its card in the bag, a chest, at the merchant's and in the armour's slot is no taller than there is room for, and says its uses on the row of
## its durability.
func _check_every_card() -> void:
	var data: WorldData = Combats.open_world(Vector2i(40, 20))
	var tallest: int = 0
	var cards: int = 0
	for class_id: String in ["paladin", "archer", "cleric", "miner", "herbalist"]:
		var who: Player = Player.new()
		who.setup(data, class_id, Vector2(160, 160))
		who.third_on = true
		for id: StringName in ItemDB.ids():
			var full: int = Gear.max_durability(id)
			if full <= 0:
				continue
			var line: String = "%s" % Gear.base(id)
			for beside: StringName in ([&"", &"hat_t1_earth", &"hat_t2_ice"] if Gear.part_of(id) == Gear.PART_HAT else [&"", &"armor_t1_earth", &"armor_t2_ice", &"armor_rare_fire"] if Gear.is_armor(id) else [&"", Gear.base(id), StringName(line + "_t1_earth"), StringName(line + "_t2_ice")]) as Array[StringName]:
				for uses: int in [0, 1, Config.HAMMER_KEEPS] as Array[int]:
					var s: ItemStack = ItemStack.new(id, 1, 0, full)
					s.tempered = uses
					var inv: Inventory = Inventory.new()
					if not String(beside).is_empty():
						var other: ItemStack = ItemStack.new(beside, 1, 0)
						if other.max_durability() > 0:
							other.durability = 43
						if Gear.is_armor(id):
							inv.wear(other)
						else:
							inv.slots[0] = other
					var bag: InfoCard.Content = InfoCard.of_gear(s, inv, who)
					bag.line(NamesKo.hint("swap"))
					if Gear.is_armor(id):
						bag.line(NamesKo.hint("wear"))
					var chest: InfoCard.Content = InfoCard.of_gear(s, inv, who)
					chest.line(NamesKo.hint("take"))
					var all: Array[InfoCard.Content] = [bag, chest, InfoCard.of_sale(s, inv, who)]
					if Gear.is_armor(id):
						all.append(InfoCard.of_armor(s, NamesKo.WEAR_FROM_BAG, inv))
					for c: InfoCard.Content in all:
						var h: int = InfoCard.height_of(c, InfoCard.rows_of(c).size())
						tallest = maxi(tallest, h)
						cards += 1
						check(h <= InfoCard.BAG_MAX_H, "%s (%s, beside %s, %d uses): %d px" % [id, class_id, beside, uses, h])
						check(uses == 0 or InfoCard.rows_of(c).any(func(row: Array) -> bool: return row.size() == 2 and str(row).contains("%d/%d" % [full, full]) and str(row).contains(NamesKo.tempered(uses))),
							"%s (%s, beside %s): its %d uses on the row of its durability" % [id, class_id, beside, uses])
		who.free()
	note("the tallest of %d cards of gear: %d px of %d" % [cards, tallest, InfoCard.BAG_MAX_H])


func _check_card() -> void:
	for id: StringName in Config.GEAR_DURABILITY:
		var s: ItemStack = ItemStack.new(id, 1, 0)
		check(not InfoCard.of_stack(s).says(NamesKo.tempered(10)), "%s: nothing said without" % id)
		s.tempered = 10
		var c: InfoCard.Content = InfoCard.of_stack(s)
		check(c.says(NamesKo.tempered(10)), "%s's card says it" % id)
		s.durability = 0  # a death's wear may break one with uses left
		check(not InfoCard.of_stack(s).says(NamesKo.tempered(10)), "%s broken: not that it does not wear" % id)
		check(UiText.width(NamesKo.hammered(id)) <= UiText.width(NamesKo.STEADY_ARMOR_NOTE), "%s's note is a short one" % id)
		var h: Hammer = Hammer.new(Crafting.recipe(StringName("repair_%s" % id)), s)
		var beside: InfoCard.Content = InfoCard.of_hammer(h)
		check(InfoCard.height_of(beside, InfoCard.rows_of(beside).size()) <= InfoCard.BESIDE_MAX_H, "%s: the card beside the panel fits" % id)


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)  # the ticks are counted here
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	p.gear_on = true
	main.arenas[Config.MAP_SURFACE].spawning = false
	var inv: Inventory = p.inventory
	inv.clear()
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	at.map = main.current_map
	at.rect = _anvil(main, p)
	# Two worn swords: the blows meant for the first never mend the second.
	inv.add(&"ingot_iron", 20)
	for left: int in [50, 60]:
		inv.add_stack(ItemStack.new(&"sword_t1", 1, 0, left))
	var first: ItemStack = inv.stack_at(1)
	var second: ItemStack = inv.stack_at(2)
	main.open_crafting(at)
	var panel: CraftingPanel = main.hud.crafting
	var row: int = panel.recipes.find(Crafting.recipe(REPAIR))
	if not check(row >= 0, "the anvil's repair row"):
		return
	for early: int in [0, Config.HAMMER_GRACE_TICKS - 1, Config.HAMMER_FROM_TICKS - 1, Config.HAMMER_UNTIL_TICKS, Config.HAMMER_TICKS - 1,
			Config.HAMMER_TICKS, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS - 1]:
		first.durability = 50
		var iron: int = inv.count_of(&"ingot_iron")
		var told: InfoCard.Content = panel.card()
		check(told.says(NamesKo.hammer_then()) and InfoCard.height_of(told, InfoCard.rows_of(told).size()) <= InfoCard.BESIDE_MAX_H,
			"the repair's own card tells of it before, and fits")
		main.craft_row(row)
		check(first.durability == 120 and panel.hammer != null and panel.hammer.piece == first, "the worse sword mended, its metal hot")
		check(panel.card().says(NamesKo.HAMMER_MENDED), "the card says it is mended whatever comes")
		var words: Array[String] = [NamesKo.HAMMER_NOW]
		words.append_array(NamesKo.HAMMER_ENDS.values())
		for word: String in words:
			check(panel.head_room(word) >= CraftingPanel.HEAD_GAP, "'%s' fits the anvil's narrowest header" % word)
		PM.step_main(main, early)
		main.hud.refused_now()
		main.craft_row(row)
		check(main.hud.refused_now().is_empty(), "a poor blow (%d) is no refusal" % early)
		check(first.tempered == 0 and second.durability == 60 and inv.count_of(&"ingot_iron") == iron - 2, "nor spends or mends anything")
		for i: int in Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS:
			PM.step_main(main, 1)
		check(panel.hammer == null and main.crafting_open(), "it cooled")
	first.durability = 50
	main.craft_row(row)
	PM.step_main(main, Config.HAMMER_FROM_TICKS)
	await await_frames(1)
	main.craft_row(row)
	check(first.tempered == Config.HAMMER_KEEPS and main.hud._note_texts.has(NamesKo.hammered(&"sword_t1")), "in time: it does not wear for a while, and the note says so")
	check_eq(panel.hammer.blow, Hammer.Blow.HIT, "the panel shows it")
	PM.step_main(main, 5)
	main.craft_row(row)
	check(second.durability == 60, "a press too many right after: the second sword waits")
	PM.step_main(main, Config.HAMMER_REST_TICKS)
	check(panel.hammer == null, "then the row is the second sword's")
	main.craft_row(row)
	check(second.durability == 120 and panel.hammer != null and panel.hammer.piece == second, "mended by the next press")
	var other: int = panel.recipes.find(Crafting.recipe(&"ingot_iron"))
	if other < 0:
		inv.add(&"ore_iron", 1)
		panel.refresh()
		other = panel.recipes.find(Crafting.recipe(&"ingot_iron"))
	main.craft_row(other)
	check(panel.hammer == null, "another row pressed: that is made, the metal is left")
	first.durability = 50
	main.craft_row(panel.recipes.find(Crafting.recipe(REPAIR)))
	main.close_crafting()
	check(panel.hammer == null, "the panel closed: over")
	_check_tune(main, at, first)
	_check_new(main, at)
	# The reward goes where he goes.
	first.tempered = Config.HAMMER_KEEPS
	inv.select(1)
	inv.move(1, 4)
	check(main.travel(Config.MAP_DUNGEON), "down into the dungeon")
	check_eq(inv.stack_at(4).tempered, Config.HAMMER_KEEPS, "moved in the bag and in the dungeon: still there")
	check(main.travel(Config.MAP_SURFACE), "and up")
	# Struck down with it in hand, dead, risen: it wore as ever, and the uses are still there.
	inv.select(4)
	first.durability = 120
	p.take_hit(9999)
	check(not p.vitals.alive() and p.down_gear.has(first), "down with it in hand")
	main._on_died(p)
	main._on_respawn_due(p)
	check(p.vitals.alive() and p.inventory == inv and inv.stack_at(4) == first and first.tempered == Config.HAMMER_KEEPS, "risen at the altar: still there")
	check_eq(first.durability, 120 - Gear.death_wear_points(&"sword_t1"), "and the death wore it")
	first.durability = 120
	var armor: ItemStack = ItemStack.new(&"armor_t1", 1, 0)
	armor.tempered = 4
	inv.slots[5] = armor
	check(Gear.equip(inv, 5).is_empty() and inv.armor.tempered == 4 and Gear.unequip(inv).is_empty() and inv.slots.has(armor), "armour put on and taken off")
	# The dungeon's own blow spends one.
	inv.select(4)
	Gear.wear_weapon(inv, 4, &"sword_t1")
	check(first.tempered == Config.HAMMER_KEEPS - 1 and first.durability == 120, "a use is one of them")
	# Put down and picked up it is a new stack: gone.
	main.drop_selected()
	check(inv.stack_at(4) == null and not inv.slots.has(first), "put down")
	check(main.pick_up() and not main.crafting_open(), "picked up")
	var back: int = inv.slots.find_custom(func(st: ItemStack) -> bool: return st != null and st.id == &"sword_t1" and st.durability == 120 and st.tempered == 0 and st != second)
	check(back >= 0, "the sword is back, without them")
	main.get_parent().remove_child(main)
	main.free()


## Blows in time one after another ring up SfxScene.HAMMER_STEPS and stay on the last; a miss, or the window closed, starts them again; one let cool does not.
func _check_tune(main: Main, at: Crafting.StationAt, piece: ItemStack) -> void:
	var sfx: Sfx = Sfx._live
	var was_open: bool = sfx.open
	sfx.open = true
	sfx.clock_ms = Time.get_ticks_msec()
	var row: Crafting.Recipe = Crafting.recipe(REPAIR)
	main.player.inventory.add(&"ingot_iron", 60)
	main.open_crafting(at)
	var panel: CraftingPanel = main.hud.crafting
	var heard: Array[int] = []
	var thrown: Array[int] = []
	for what: String in ["hit", "hit", "cool", "hit", "hit", "hit", "miss", "hit", "hit", "close", "hit"] as Array[String]:
		if what == "close":
			main.close_crafting()
			main.open_crafting(at)
			continue
		piece.durability = 30
		panel.refresh()
		sfx.clock_ms += 5000
		main.craft_row(panel.recipes.find(row))
		PM.step_main(main, Config.HAMMER_FROM_TICKS if what == "hit" else Config.HAMMER_GRACE_TICKS)
		var pairs: int = Feel._live.played.get(&"hammer_pair", 0)
		if what != "cool":
			main.craft_row(panel.recipes.find(row))
		if what == "hit":
			thrown.append(Feel._live.played.get(&"hammer_pair", 0) - pairs)
			check_eq(Array(main.hud._note_texts).count(NamesKo.hammered(&"sword_t1")), 1, "one note, however many were struck")
		if what == "hit":
			for v: Sfx.Voice in sfx._ui:
				if v.ev == &"hammer_hit" and v.from_ms == sfx.clock_ms:
					heard.append(roundi(12.0 * log(v.flat.pitch_scale) / log(2.0) - SfxTable.semitones(&"hammer_hit")))
		PM.step_main(main, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
	check_eq(heard, [0, 2, 4, 7, 7, 0, 2, 0] as Array[int], "the notes of the blows in time")
	check_eq(thrown, [0, 1, 2, 3, 3, 0, 1, 0] as Array[int], "and the pairs of sparks each throws over the first's")
	sfx.clock_ms = -1
	sfx.open = was_open
	main.close_crafting()
	piece.durability = 120
	piece.tempered = 0


## A new piece is as hot as a mended one, whatever it is; nothing else is. The blow is on that very piece, makes no other, and left alone costs nothing.
func _check_new(main: Main, at: Crafting.StationAt) -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		check_eq(Hammer.heats(r), r.station == Crafting.ANVIL and not r.for_him() and Gear.max_durability(r.output) > 0, "%s: hot or not" % r.id)
	var inv: Inventory = main.player.inventory
	var kept: Array[ItemStack] = inv.slots.duplicate()
	var panel: CraftingPanel = main.hud.crafting
	var told: PackedStringArray = []
	for r: Crafting.Recipe in Crafting.recipes():
		if not Hammer.heats(r) or r.is_repair() or Config.THIEF_GEAR.has(r.output):
			continue
		inv.clear()
		for i: Crafting.Ingredient in r.inputs:
			inv.add(i.item, 3 * i.count, i.grade)
		main.open_crafting(at)
		panel.selected = panel.recipes.find(r)
		if panel.card(main.player).says(NamesKo.HAMMER_AFTER_MADE):
			told.append(r.id)
		inv.add(r.output, 1)
		var older: ItemStack = inv.slots[inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == r.output)]
		var row: int = panel.recipes.find(r)
		if not check(row >= 0, "setup: a row for %s" % r.id):
			continue
		panel.selected = row
		var card: InfoCard.Content = panel.card(main.player)
		check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s: its card fits" % r.id)
		for t: int in [Config.HAMMER_FROM_TICKS - 1, Config.HAMMER_UNTIL_TICKS, Config.HAMMER_FROM_TICKS]:
			var n: int = main._pieces(r.output)
			var had: Array[ItemStack] = Gear.all_of(inv)
			main.craft_row(row)
			if not check(main._pieces(r.output) == n + 1 and panel.hammer != null and panel.hammer.piece != older and had.has(panel.hammer.piece) == r.forges  # silver forged anew is the very piece
					and Gear.holds(inv, panel.hammer.piece), "%s: made, and it is the new one that is hot" % r.id):
				break
			var made: ItemStack = panel.hammer.piece
			check(panel.card().says(NamesKo.HAMMER_MADE) and not panel.card().says(NamesKo.HAMMER_MENDED), "%s: the card says it is made whatever comes" % r.id)
			var left: int = inv.count_of(r.inputs[0].item)
			PM.step_main(main, t)
			main.craft_row(row)
			check_eq([made.tempered, older.tempered], [Config.HAMMER_KEEPS if t == Config.HAMMER_FROM_TICKS else 0, 0], "%s: a press %d ticks on" % [r.id, t])
			check(main._pieces(r.output) == n + 1 and inv.count_of(r.inputs[0].item) == left, "%s: which makes and spends nothing" % r.id)
			PM.step_main(main, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
			check(panel.hammer == null, "%s: it cooled, the next press makes the next" % r.id)
		main.close_crafting()
	check(told.has(&"sword_t1") and told.has(&"armor_t1"), "the first gear's cards tell of the blow before it: %s" % " ".join(told))
	inv.clear()
	inv.add(&"ore_iron", 3)
	inv.add(&"planks", 8)
	inv.add(&"ingot_copper", 3)
	inv.add(&"ingot_iron", 3)
	main.open_crafting(at)
	for id: StringName in [&"ingot_iron", &"relic_bench"] as Array[StringName]:
		main.craft_row(panel.recipes.find(Crafting.recipe(id)))
		check(panel.hammer == null, "%s: no gear, not hot" % id)
	main.craft_row(panel.recipes.find(Crafting.recipe(&"sword_t1")))
	main.close_crafting()
	check(panel.hammer == null and inv.count_of(&"sword_t1") == 1, "the panel closed: over, the sword his")
	inv.slots.assign(kept)


## The same in a session: hot as it is asked for, though the bag has none yet; the host puts the uses on the one it made, and on none it did not make.
func _check_new_asked(main: Main, m: NetMember, s: NetSession, role: NetSession.Role, who: String) -> void:
	var bag: Inventory = m.player.inventory
	var panel: CraftingPanel = main.hud.crafting
	var r: Crafting.Recipe = Crafting.recipe(&"sword_t1")
	for how: String in ["made", "refused"]:
		bag.clear()
		bag.add(&"sword_t1", 1)
		var older: ItemStack = bag.stack_at(0)
		older.tempered = 4
		for i: Crafting.Ingredient in r.inputs:
			bag.add(i.item, i.count)
		_answer(main, m, role)
		_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
		main.craft_row(panel.recipes.find(r))
		check(panel.hammer != null and panel.hammer.recipe == r, "%s, new, %s: hot as it is asked for" % [who, how])
		if how == "refused":
			for slot: int in range(1, bag.size()):
				bag.slots[slot] = null
		_run(main, m, role)
		_wait(main, s, Config.HAMMER_FROM_TICKS + 5)
		main.hud._note_texts.clear()
		main.craft_row(panel.recipes.find(r))
		check_eq(_run(main, m, role), 1, "%s, new, %s: the blow is sent" % [who, how])
		_wait(main, s, 1)
		var uses: Array = Gear.all_of(main.player.inventory).filter(func(x: ItemStack) -> bool: return x != null and x.id == &"sword_t1").map(func(x: ItemStack) -> int: return x.tempered)
		check_eq(uses, [4, Config.HAMMER_KEEPS] if how == "made" else [4], "%s, new, %s: on the one made, not on the one he had" % [who, how])
		check_eq(main.hud._note_texts.has(NamesKo.hammered(&"sword_t1")), how == "made", "%s, new, %s: the note" % [who, how])
	_wait(main, s, Main.BLOW_WAIT_TICKS + Config.HAMMER_REST_TICKS)
	main.hud.clear_refusal()


## The same row in a session, on the host's own machine and on a guest's: Main asks (NetSession.local_ops), the host answers (SessionHost.run_frame) and
## a guest's bag is what the host sends. The machine that shows the metal judges; nothing but a hit is sent.
func _check_session(role: NetSession.Role) -> void:
	var who: String = "host's own" if role == NetSession.Role.HOST else "guest"
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	main.arenas[Config.MAP_SURFACE].spawning = false
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	at.map = main.current_map
	at.rect = _anvil(main, p)
	var s: NetSession = NetSession.new()
	add_node(s)
	s.set_physics_process(false)
	s.world = main.world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	_host = SessionHost.new(s)
	s.host = _host
	var m: NetMember = s.add_member(2, 7, "paladin", p.sim_position, RigData.Dir.NORTH)
	if role == NetSession.Role.HOST:
		m.remove_player()
		m.player = p
	main.net.role = role
	var bag: Inventory = m.player.inventory  # the one that counts
	bag.clear()
	bag.add(&"ingot_iron", 20)
	for left: int in [50, 60]:
		bag.add_stack(ItemStack.new(&"sword_t1", 1, 0, left))
	var first: ItemStack = bag.stack_at(1)
	var second: ItemStack = bag.stack_at(2)
	_answer(main, m, role)
	var panel: CraftingPanel = main.hud.crafting
	main.open_crafting(at)
	var row: int = panel.recipes.find(Crafting.recipe(REPAIR))
	if not check(row >= 0 and panel.card().says(NamesKo.hammer_then()), "%s: the repair's card tells of the blow" % who):
		return
	# Nothing but the repair is sent for a press that is no hit.
	for t: int in [0, Config.HAMMER_GRACE_TICKS - 1, Config.HAMMER_GRACE_TICKS, Config.HAMMER_FROM_TICKS - 1, Config.HAMMER_UNTIL_TICKS, Config.HAMMER_TICKS + 1]:
		first.durability = 50
		_answer(main, m, role)
		var iron: int = bag.count_of(&"ingot_iron")
		main.craft_row(row)
		check(panel.hammer != null and panel.hammer.recipe == Crafting.recipe(REPAIR), "%s: hot as it is asked for" % who)
		check_eq(_run(main, m, role), 1, "%s: one request" % who)
		check(first.durability == 120 and bag.count_of(&"ingot_iron") == iron - 2, "%s: the host mended it" % who)
		_wait(main, s, t)
		main.craft_row(row)
		check_eq(_run(main, m, role), 0, "%s: a press %d ticks on: nothing is sent" % [who, t])
		_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
		check(panel.hammer == null and first.tempered == 0 and second.durability == 60 and bag.count_of(&"ingot_iron") == iron - 2, "%s: it cooled, nothing more came of it" % who)
	# In time: the uses come from the host, and the note with them.
	first.durability = 50
	first.tempered = 3
	_answer(main, m, role)
	main.craft_row(row)
	_wait(main, s, 7)  # the frame it goes out on is the first of the ticks both count, however long it waited here
	_run(main, m, role)
	check_eq(panel.hammer.ticks, 0, "%s: counted from the frame it went out on" % who)
	var iron_left: ItemStack = bag.slots[0]
	bag.slots[0] = null  # the iron was enough for that one repair: a blow needs none
	_answer(main, m, role)
	_wait(main, s, Config.HAMMER_FROM_TICKS)
	main.hud._note_texts.clear()
	main.craft_row(row)
	check_eq(panel.hammer.blow, Hammer.Blow.HIT, "%s: the panel shows the hit at once" % who)
	_wait(main, s, 1)
	check(first.tempered == 3 and not main.hud._note_texts.has(NamesKo.hammered(&"sword_t1")), "%s: the note waits for the host" % who)
	main.hud.clear_refusal()
	check_eq(_run(main, m, role), 1, "%s: the blow is sent" % who)
	check_eq(main.hud.refused_now(), "", "%s: and is no refusal here" % who)
	_wait(main, s, 1)
	check(first.tempered == Config.HAMMER_KEEPS and p.inventory.stack_at(1).tempered == Config.HAMMER_KEEPS and main.hud._note_texts.has(NamesKo.hammered(&"sword_t1")),
		"%s: the uses are made up, his bag has them, the note says so (%s)" % [who, m.ops_refused])
	bag.slots[0] = iron_left
	_answer(main, m, role)
	main.craft_row(row)
	check(_run(main, m, role) == 0 and second.durability == 60, "%s: a press too many right after: the second sword waits" % who)
	_wait(main, s, Config.HAMMER_REST_TICKS)
	main.craft_row(row)
	_run(main, m, role)
	check(second.durability == 120 and second.tempered == 0, "%s: then it is mended" % who)
	# The panel closed and opened again: that is a repair, whatever time it is.
	first.durability = 50
	_answer(main, m, role)
	main.close_crafting()
	_wait(main, s, Config.HAMMER_FROM_TICKS)
	main.open_crafting(at)
	main.craft_row(row)
	_run(main, m, role)
	check(first.durability == 120 and second.tempered == 0, "%s: closed and opened, the next press mends the next piece" % who)
	# What this machine sees will be refused is not hot.
	_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
	first.durability = 50
	bag.slots[0] = null
	_answer(main, m, role)
	main.craft_row(row)
	check(panel.hammer == null, "%s: no iron, nothing hot" % who)
	_run(main, m, role)
	check_eq(main.hud.refused_now().is_empty(), false, "%s: and it is told why" % who)
	_check_new_asked(main, m, s, role, who)
	_check_made(main, m, s, role, who)
	_check_taken_up(main, m, s, role, who)
	_check_many(main, m, s, role, who)
	main.net.role = NetSession.Role.OFFLINE
	main.get_parent().remove_child(main)
	main.free()


var _host: SessionHost = null


## `n` ticks of the panel here and of the host's clock.
func _wait(main: Main, s: NetSession, n: int) -> void:
	for i: int in n:
		s.tick += 1
		main._ticks_run += 1
		main._check_crafting()


## What is said of a first piece (the first silver's bell and sparks, what gives the iron weapon a name) comes with the piece, not with the press: never of
## one the host did not make, nor of the next one.
func _check_made(main: Main, m: NetMember, s: NetSession, role: NetSession.Role, who: String) -> void:
	var bag: Inventory = m.player.inventory
	var said: Callable = func() -> int: return Array(main.hud._note_texts).filter(func(t: String) -> bool: return t == NamesKo.first_silver(&"armor_t2") or t == NamesKo.first_silver(&"armor_t3") or t.contains(NamesKo.FIRST_MADE.get_slice("{", 0))).size()
	main.vow.names.clear()
	for id: StringName in [&"sword_t1", &"armor_t2", &"armor_t3"] as Array[StringName]:
		var r: Crafting.Recipe = Crafting.recipe(id)
		for how: String in ["made", "again", "made late", "refused", "none to make it of"]:
			if how != "again":
				bag.clear()
				bag.put_on(Gear.PART_TOP, null)
			for i: Crafting.Ingredient in r.inputs:
				if how != "none to make it of":
					bag.add(i.item, i.count)
			_answer(main, m, role)
			main.hud._note_texts.clear()
			main.hud._note_until.clear()
			main._names_said.clear()
			main.vow.names.assign([FirstDeed.AMBUSH] if how == "again" else [])
			main.craft_row(main.hud.crafting.recipes.find(r))
			_wait(main, s, Main.BLOW_WAIT_TICKS / 2 if how == "made late" else 2)
			check_eq(said.call(), 0, "%s, %s %s: nothing before the host's answer" % [who, id, how])
			if how == "refused":  # what it is made of is gone by the time the host has the request
				bag.clear()
				check_eq([_run(main, m, role), bag.count_of(id)], [1, 0], "%s, %s: the host is asked and makes none" % [who, id])
				_wait(main, s, Main.BLOW_WAIT_TICKS)
				bag.add(id, 1)  # and one comes to him later, by another way
			_run(main, m, role)
			_wait(main, s, 1)
			check_eq(said.call(), int(how.begins_with("made")), "%s, %s %s: %s" % [who, id, how, main.hud._note_texts])
			check_eq(Gear.all_of(bag).filter(func(it: ItemStack) -> bool: return it != null and it.id == id).size(), {"made": 1, "again": 2, "made late": 1, "refused": 1}.get(how, 0), "%s, %s %s: what the host made" % [who, id, how])
			_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
			check_eq(said.call(), int(how.begins_with("made")), "%s, %s %s: once" % [who, id, how])
			_run(main, m, role)  # what he made goes on (Main._watch_up)
			_wait(main, s, 1)
			check_eq(bag.armor != null, id == &"armor_t2" and how != "none to make it of" and how != "refused", "%s, %s %s: worn, or not" % [who, id, how])


## A better weapon of his made in a session: it changes places with the old one by the requests a click makes, and that is said once the bag shows it.
func _check_taken_up(main: Main, m: NetMember, s: NetSession, role: NetSession.Role, who: String) -> void:
	var bag: Inventory = m.player.inventory
	var id: StringName = StringName("%s_t1" % Combat.class_weapon(main.player.class_id()))
	var plain: StringName = Combat.class_weapon(main.player.class_id())
	var r: Crafting.Recipe = Crafting.recipe(id)
	for where: String in ["on the hotbar", "in the bag"]:
		bag.clear()
		bag.put_on(Gear.PART_TOP, null)
		bag.slots[3] = ItemStack.new(plain, 1, 0)
		bag.select(1)
		for i: int in bag.hotbar_size:
			if bag.slots[i] == null and where == "in the bag":
				bag.slots[i] = ItemStack.new(&"stone_a", 1, 0)
		for i: Crafting.Ingredient in r.inputs:
			bag.slots[bag.slots.find(null, bag.hotbar_size)] = ItemStack.new(i.item, i.count, 0)
		_answer(main, m, role)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
		main.craft_row(main.hud.crafting.recipes.find(r))
		_wait(main, s, 2 * Main.UP_AFTER_TICKS)
		check_eq(main.net.local_ops.map(func(f: NetProtocol.InputFrame) -> int: return f.op), [NetProtocol.Op.CRAFT], "%s, %s: the host is slow: nothing is put on that is not there" % [who, where])
		_run(main, m, role)
		_wait(main, s, Main.UP_AFTER_TICKS - 1)
		check_eq([bag.slots[3].id, main.net.local_ops.size()], [plain, 0], "%s, %s: made, not up yet" % [who, where])
		_wait(main, s, 2)
		check_eq(main.net.local_ops.size(), 2 if where == "on the hotbar" else 1, "%s, %s: asked for" % [who, where])
		check(not main.hud._note_texts.has(NamesKo.taken_up(id, 3)), "%s, %s: no word before it is there" % [who, where])
		_run(main, m, role)
		_wait(main, s, 1)
		check(bag.slots[3] != null and bag.slots[3].id == id and bag.slots.find_custom(func(it: ItemStack) -> bool: return it != null and it.id == plain) >= bag.hotbar_size and bag.selected == 1,
			"%s, %s: it is where the old one was, that is in the bag, and he holds what he held (%s)" % [who, where, bag.describe()])
		check(main.hud._note_texts.count(NamesKo.taken_up(id, 3)) == 1 and main._up_asked.is_empty(), "%s, %s: said (%s)" % [who, where, main.hud._note_texts])
		_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
		# The one more blow, with the changes of place asked for just before it: on the piece where it is by then.
		var i: int = bag.slots.find_custom(func(it: ItemStack) -> bool: return it != null and it.id == plain)
		bag.slots[i] = null
		bag.slots[3] = ItemStack.new(plain, 1, 0)
		for of: Crafting.Ingredient in r.inputs:
			bag.slots[bag.slots.find(null, bag.hotbar_size)] = ItemStack.new(of.item, of.count, 0)
		_answer(main, m, role)
		main.craft_row(main.hud.crafting.recipes.find(r))
		_run(main, m, role)
		_wait(main, s, Main.UP_AFTER_TICKS + 1)
		_wait(main, s, Config.HAMMER_FROM_TICKS + 4 - main.hud.crafting.hammer.ticks)
		main.craft_row(main.hud.crafting.recipes.find(r))
		_run(main, m, role)
		check(bag.slots[3].id == id and bag.slots[3].tempered == Config.HAMMER_KEEPS and main.player.inventory.slots[3].tempered == Config.HAMMER_KEEPS,
			"%s, %s: struck in the slot it went to (%s)" % [who, where, bag.describe()])
		_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
	# An armour whose own words are heard as it goes on: those alone, and struck on him.
	var silver: Crafting.Recipe = Crafting.recipe(&"armor_t2")
	bag.clear()
	for of: Crafting.Ingredient in silver.inputs:
		bag.add(of.item, of.count)
	main.hud._armor_told.erase(&"armor_t2")
	main.hud._armor_worn.erase(&"armor_t2")
	_answer(main, m, role)
	main.craft_row(main.hud.crafting.recipes.find(silver))
	_run(main, m, role)
	_wait(main, s, Main.UP_AFTER_TICKS + 1)
	_run(main, m, role)
	main.hud._watch_armor()  # it looks before the next step does
	_wait(main, s, 1)
	check(bag.armor != null and main.hud._note_texts.has(NamesKo.STEADY_ARMOR_NOTE) and not main.hud._note_texts.has(NamesKo.taken_up(&"armor_t2")), "%s: what it does, not twice that it is on (%s)" % [who, main.hud._note_texts])
	_wait(main, s, Config.HAMMER_FROM_TICKS + 4 - main.hud.crafting.hammer.ticks)
	main.craft_row(main.hud.crafting.recipes.find(silver))
	_run(main, m, role)
	check_eq(bag.armor.tempered, Config.HAMMER_KEEPS, "%s: struck on him" % who)
	_wait(main, s, Config.HAMMER_TICKS + Config.HAMMER_REST_TICKS)
	bag.put_on(Gear.PART_TOP, null)
	bag.clear()


## Shift with the click in a session: as many are asked for as it would make now, of what is made in numbers; never another than it goes on to alone.
func _check_many(main: Main, m: NetMember, s: NetSession, role: NetSession.Role, who: String) -> void:
	var bag: Inventory = m.player.inventory
	var panel: CraftingPanel = main.hud.crafting
	for row: Array in [[&"ingot_iron", 1, 1], [&"ingot_iron", 3, 3], [&"ingot_iron", 7, Config.CRAFT_MANY], [&"sword_t1", 3, 1], [&"ingot_iron", 0, 0]]:
		var id: StringName = row[0]
		var enough: int = row[1]
		var makes: int = row[2]
		var r: Crafting.Recipe = Crafting.recipe(id)
		bag.clear()
		for i: Crafting.Ingredient in r.inputs:
			bag.add(i.item, enough * i.count)
		_answer(main, m, role)
		panel.refresh()
		panel.selected = panel.recipes.find(r)
		check_eq(Crafting.makes_many(r) and panel.card().says(NamesKo.hint("craft_many")) or panel.card().says(NamesKo.hint("craft_or_many")), makes > 0 and id != &"sword_t1", "%s, %s: the card tells of it" % [who, row])
		main.craft_many(panel.selected)
		check_eq([_run(main, m, role), bag.count_of(id), main.player.inventory.count_of(id)], [maxi(makes, 1), makes * r.out_count, makes * r.out_count], "%s, %s: asked for, made, in his bag" % [who, row])
		main.hud.clear_refusal()
		_wait(main, s, Config.HAMMER_REST_TICKS)
	# What another took out meanwhile is not made, and nothing else for it.
	var iron: Crafting.Recipe = Crafting.recipe(&"ingot_iron")
	bag.clear()
	for i: Crafting.Ingredient in iron.inputs:
		bag.add(i.item, 5 * i.count)
	_answer(main, m, role)
	panel.refresh()
	main.craft_many(panel.recipes.find(iron))
	var sent: int = main.net.local_ops.size()
	bag.clear()
	for i: Crafting.Ingredient in iron.inputs:
		bag.add(i.item, 2 * i.count)
	check_eq(sent, Config.CRAFT_MANY, "setup: %s: five asked for" % who)
	_run(main, m, role)
	check_eq(bag.count_of(&"ingot_iron"), 2 * iron.out_count, "%s: two were left to make" % who)


## What waits here goes out (NetSession.request_made) and the host runs it; a guest's bag is then what the host sends. How many requests went.
func _run(main: Main, m: NetMember, role: NetSession.Role) -> int:
	var n: int = main.net.local_ops.size()
	for f: NetProtocol.InputFrame in main.net.local_ops:
		f.map = Config.MAP_SURFACE
		main._on_request_made(f)
		for t: int in Config.NET_OP_INTERVAL_TICKS:
			m.refill_ops()
		m.player.begin_tick()
		_host.run_frame(m, f)
	main.net.local_ops.clear()
	_answer(main, m, role)
	return n


## A guest's bag here is the host's as its inventory message tells it; the host's own is that bag.
func _answer(main: Main, m: NetMember, role: NetSession.Role) -> void:
	if role == NetSession.Role.CLIENT:
		SessionClient.take_inventory(main.player.inventory, NetProtocol.decode_inventory(NetProtocol.encode_inventory(m.player.inventory, 1)), 0)


## An anvil on the ground beside `p`.
func _anvil(main: Main, p: Player) -> Rect2i:
	var c: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i(1, 0)
	var r: Rect2i = Rect2i(c, Vector2i(2, 1))
	for x: int in 2:
		var cell: Vector2i = c + Vector2i(x, 0)
		for layer: int in [WorldData.Layer.WALL, WorldData.Layer.VEGETATION, WorldData.Layer.FLOOR_PIECE]:
			main.world.data.set_value(layer, cell, 0)
		main.world.data.set_value(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_ANVIL)
	return r
