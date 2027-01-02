extends "res://tests/base_test.gd"
## playtest: guide (2026-12-11 first-hour playtest): the start weapon in hand, the first hour's next step and a new hand recipe's note, the
## down and dead screens' words, where the bag lies after the respawn, the evening's notes, the dungeon's dark, the rare zone, another player
## going down. View only: no rule is checked here but which words show when.

const C := preload("res://tests/test_combat.gd")
const PM := preload("res://tests/test_prayer_main.gd")
const VIEW: Vector2i = Vector2i(480, 270)


func run() -> Array[String]:
	_check_start_weapon()
	_check_next_step()
	_check_first_keys()
	_check_bag_words()
	_check_words_fit()
	_check_hints()
	_check_mend_row()
	_check_sold_out()
	_check_miner_buys()
	await _check_main()
	return failures


## start-1: the weapon the start gives is in hand; a filled weapon slot (a saved character's) leaves the selection alone.
func _check_start_weapon() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(), "archer", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	p.inventory.clear()
	p.inventory.select(0)
	Main.give_start_weapon(p)
	check(p.inventory.stack_at(Config.START_WEAPON_SLOT) != null and p.inventory.stack_at(Config.START_WEAPON_SLOT).id == &"bow",
		"the bow in the weapon slot")
	check_eq(p.inventory.selected, 0, "a session member's (the host's call): the selection as it was")
	p.inventory.clear()
	Main.give_start_weapon(p, true)
	check_eq(p.inventory.selected, Config.START_WEAPON_SLOT, "start-1 (offline): in hand, so the first click shoots")
	p.inventory.select(2)
	Main.give_start_weapon(p, true)
	check_eq(p.inventory.selected, 2, "a weapon already there: the selection stays")


## A character made just now is told of three keys, each till he has done it once.
func _check_first_keys() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(), "paladin", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	var keys: FirstKeys = FirstKeys.new()
	keys.look(p, 0)
	check_eq(keys.lines().size(), 3, "walk, strike, dodge")
	check_eq(keys.lines()[0], ["WASD", NamesKo.KEYS_WALK, false] as Array, "the four walking keys as one word")
	p.sim_position += Vector2(400.0, 0.0)
	p.walking = true
	keys.look(p, 10)
	check_eq(keys.lines()[0][2], false, "carried to another place: he has not walked")
	for i: int in ceili(FirstKeys.WALK_PX):
		p.sim_position.x += 1.0
		keys.look(p, 20)
	check_eq(keys.lines().map(func(l: Array) -> bool: return l[2]), [true, false, false] as Array, "walked: its line is lit a moment")
	p.walking = false
	keys.look(p, 20 + FirstKeys.DONE_MS)
	check_eq(keys.lines().map(func(l: Array) -> String: return l[1]), [NamesKo.KEYS_STRIKE, NamesKo.KEYS_DODGE] as Array, "and gone")
	p.action_item = &"torch"
	p.action_anim = RigData.Anim.THROW
	keys.look(p, 2000)
	check_eq(keys.lines()[0][2], false, "something set down is no blow")
	p.action_item = &"sword"
	keys.look(p, 2000)
	p.action_anim = -1
	p.vitals.dash_ticks = 1
	keys.look(p, 2000)
	p.vitals.dash_ticks = 0
	check(not keys.over(), "lit first")
	keys.look(p, 2000 + FirstKeys.DONE_MS)
	check(keys.over() and keys.lines().is_empty(), "all three done: nothing more to say")


## How the hotbar is turned: from the second thing in it, beside it and clear of the armour slot, till he has done it a few times.
func _check_turn_hint(main: Main) -> void:
	var h: Hud = main.hud
	var inv: Inventory = main.player.inventory
	var held: Array[ItemStack] = inv.slots.duplicate()
	var was: int = inv.selected
	var drawn: int = h.rev
	h.turn_hint = TurnHint.new()
	check(h.rev > drawn, "told: drawn anew")
	inv.clear()
	check(not h.turn_hint_rect().has_area(), "nothing to pick: not told")
	Main.give_start_weapon(main.player)
	check(not h.turn_hint_rect().has_area(), "nor with the weapon alone")
	inv.slots[0] = ItemStack.new(&"log", 1, ItemDB.Grade.NONE)
	var at: Rect2i = h.turn_hint_rect()
	var bar: Rect2i = Rect2i(Hud.slot_origin(0, inv.hotbar_size, h.view_size()), Vector2i(Hud.SLOT, Hud.SLOT))
	check(at.has_area() and at.end.x < bar.position.x and at.position.y >= bar.position.y and at.end.y <= bar.end.y, "two: left of the first slot, no higher (%s, %s)" % [at, bar])
	check_eq(TurnHint.picture(), TurnHint.MOUSE, "the wheel turns it: the mouse is drawn")
	Pad.on = true
	check_eq(TurnHint.picture(), TurnHint.CROSS, "a controller: its cross")
	var binds: Dictionary[StringName, String] = Pad.binds.duplicate()
	Pad.binds[TurnHint.NEXT] = "b:12"
	var pad_at: Rect2i = h.turn_hint_rect()
	check(TurnHint.picture().is_empty() and TurnHint.keys() == PackedStringArray([Pad.label_of(TurnHint.PREV), Pad.label_of(TurnHint.NEXT)]), "turned by others: they are named")
	check(pad_at.position.x > 0 and pad_at.end.x < bar.position.x, "and they fit there (%s)" % pad_at)
	Pad.binds = binds
	Pad.on = false
	var up: Array[InputEvent] = InputMap.action_get_events(TurnHint.PREV)
	InputMap.action_erase_events(TurnHint.PREV)
	check(TurnHint.picture().is_empty(), "the wheel's one way does something else: the keys are named")
	for e: InputEvent in up:
		InputMap.action_add_event(TurnHint.PREV, e)
	var plate: ItemStack = inv.armor
	inv.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.COMMON)
	check(h.turn_hint_rect().end.x < Hud.armor_slot_origin(inv.hotbar_size, h.view_size()).x, "left of the armour slot too, while it shows")
	inv.armor = plate
	h.set_open(true)
	check(not h.turn_hint_rect().has_area(), "not beside the open bag, where the armour slot is")
	for i: int in TurnHint.TURNS:
		main.select_hotbar(1)
	check(h.turn_hint != null, "turned unseen: not counted")
	h.set_open(false)
	h.collection.visible = true
	check(h.collection.is_open() and not h.turn_hint_rect().has_area(), "nor under the collection window")
	h.collection.visible = false
	main.toggle_hand()
	check(h.crafting.is_open() and not h.turn_hint_rect().has_area(), "nor beside the crafting window, whose list the wheel scrolls")
	main.toggle_hand()
	main.player.vitals.life = Vitals.Life.DOWN
	check(not h.turn_hint_rect().has_area(), "nor while he is down")
	main.player.vitals.life = Vitals.Life.ALIVE
	for i: int in TurnHint.TURNS:
		check(h.turn_hint_rect().has_area(), "still told before turn %d" % (i + 1))
		main.select_hotbar(1)
	check(h.turn_hint == null and not h.turn_hint_rect().has_area(), "turned %d times: known" % TurnHint.TURNS)
	main.select_hotbar(-1)
	var window: Vector2i = MapCam.window
	MapCam.window = Config.WINDOW_SIZE
	MapCam.now = MapCam.MA
	check(SkillRow.on() and h.turn_hint_rect().has_area(), "in the turned look the mouse stays")
	var at_slot: int = inv.selected
	main.select_hotbar(1)
	check(inv.selected != at_slot and h.turn_hint == null and h.turn_hint_rect().has_area(), "and the hotbar turns with nobody counting")
	MapCam.now = MapCam.OLD
	MapCam.window = window
	inv.slots.assign(held)
	inv.select(was)
	inv.changed.emit()


## start-1: the steps from the bag, the counts the recipes'.
func _check_next_step() -> void:
	var craft: String = GameSettings.action_label(&"craft_hand")
	var inv: Inventory = Inventory.new()
	var axe_need: int = Main.hand_input(Forest.AXE).count
	var bench_need: int = Main.hand_input(Crafting.WORKBENCH).count
	check(axe_need == 2 and bench_need == 4, "the recipes: the axe from %d stones, the workbench from %d logs" % [axe_need, bench_need])
	check_eq(Main.next_step(inv), PackedStringArray(["", NamesKo.next_step(NamesKo.NEXT_STONES, 0, axe_need)]), "nothing: pick up stones")
	inv.add(&"stone_b", 1)
	check_eq(Main.next_step(inv)[1], NamesKo.next_step(NamesKo.NEXT_STONES, 1, axe_need), "one: counted")
	check_eq(Main.next_step(inv, false)[1], NamesKo.next_step(NamesKo.NEXT_STONES_OPEN, 1, axe_need), "a world with no village: no village named")
	inv.add(&"stone_c", 1)
	check_eq(Main.next_step(inv), PackedStringArray([craft, NamesKo.NEXT_AXE]), "two of the plain stones (any of them): the axe by hand")
	inv.add(Forest.AXE, 1)
	check_eq(Main.next_step(inv), PackedStringArray(["", NamesKo.next_step(NamesKo.NEXT_LOGS, 0, bench_need)]), "the axe: chop logs")
	inv.add(&"log", bench_need - 1)
	check_eq(Main.next_step(inv)[1], NamesKo.next_step(NamesKo.NEXT_LOGS, bench_need - 1, bench_need), "logs counted")
	check_eq(Main.next_step(inv, true, null, [] as Array[StringName], false, false, true)[1], NamesKo.next_step(NamesKo.NEXT_LOGS_OPEN, bench_need - 1, bench_need),
		"R92: the oak village has trees to fell itself: nobody is sent out of it")
	inv.add(&"log", 1)
	check_eq(Main.next_step(inv), PackedStringArray([craft, NamesKo.NEXT_BENCH]), "enough logs: the workbench by hand")
	inv.clear()
	inv.add(Crafting.WORKBENCH, 1)
	check_eq(Main.next_step(inv), PackedStringArray(["", NamesKo.NEXT_PLACE_BENCH]), "a workbench in the bag: put it down")
	check_eq(Main.next_step(inv, false)[1], NamesKo.NEXT_PLACE_BENCH_OPEN, "no village: no village named here either")
	check_eq(Main.next_step(inv, true, null, [] as Array[StringName], false, false, true)[1], NamesKo.NEXT_PLACE_BENCH_OPEN,
		"R92: the oak village has open grass of its own: beside him")
	var oak: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.OAK)
	var grass: int = 0
	for n: int in Village.rect(oak).get_area():
		var g: Vector2i = Village.rect(oak).position + Vector2i(n % Village.rect(oak).size.x, n / Village.rect(oak).size.x)
		grass += 1 if WorldItems.tile_refusal(oak, g, true).is_empty() else 0
	check(grass > 300, "and it takes a bench there (%d cells)" % grass)
	var at: Vector2i = Vector2i(-1, -1)  # why the line says where: a village tile nothing else keeps a bench from
	var home: WorldData = SurfaceGen.generate(1, Config.MAP_SIZE, Village.Kind.FRONT)
	var ground: Rect2i = Village.rect(home)
	for n: int in ground.get_area():
		var c: Vector2i = ground.position + Vector2i(n % ground.size.x, n / ground.size.x)
		if WorldItems.tile_refusal(home, c, true) == WorldItems.WHY_VILLAGE:
			at = c
			break
	check(at.x >= 0 and NamesKo.NEXT_PLACE_BENCH.contains("마을 밖"), "the village's ground takes no bench, so the line says outside it")
	inv.clear()
	check(Main.next_step(inv).is_empty(), "made and put down: nothing more")
	var logs_only: Inventory = Inventory.new()
	logs_only.add(&"log", bench_need)
	check_eq(Main.next_step(logs_only)[1], NamesKo.NEXT_BENCH, "logs without an axe: the workbench all the same")
	# R91: tier-1 gear is the merchant's from the first minute, so its buyer is still shown the axe and the workbench; silver gear and the rare
	# armour come from a station.
	var past: Dictionary[StringName, bool] = {
		&"sword_t1": false, &"bow_t1": false, &"armor_t1": false, &"sword_t2": true, &"armor_t2": true, &"armor_rare": true}
	for id: StringName in past:
		var made: bool = past[id]
		var bought: Inventory = Inventory.new()
		bought.add(id, 1)
		check_eq(Main.next_step(bought).is_empty(), made, "%s in the bag: %s" % [id, "past the bench" if made else "stones first"])
		if Gear.is_armor(id):
			bought.armor = bought.stack_at(0).copy()
			bought.slots[0] = null
			check_eq(Main.next_step(bought).is_empty(), made, "%s worn: the same" % id)
	_check_tier1_steps()
	_check_tier2_steps()
	_check_silver_row()
	_check_element_row()
	_check_stored_steps()
	# playtest2 start-2: the line names the stones that count (Config.STONES; the mossy and mouldy ones do not).
	for line: String in [NamesKo.NEXT_STONES, NamesKo.NEXT_STONES_OPEN]:  # R83: every stone counts (Config.STONES)
		check(line.contains(NamesKo.ANY_STONE), "'%s' says any stone counts" % line)


## playtest2 dungeon1-2: past the workbench the same line leads to the tier-1 raise (the documented path: the anvil from iron, the leader in
## the dungeon, its relic at the relic bench made at the anvil), each step ending when its state is reached; over at tier 1.
func _check_tier1_steps() -> void:
	var progress: WorldProgress = WorldProgress.new()
	var inv: Inventory = Inventory.new()
	inv.seen[Crafting.WORKBENCH] = true
	check(Main.next_step(inv).is_empty(), "no world progress given: over at the bench, as before")
	var iron_need: int = Main.station_input(Crafting.ANVIL, &"ore_iron").count
	check_eq(iron_need, 2, "the anvil's iron (the recipe's)")
	check_eq(Main.next_step(inv, true, progress), PackedStringArray(["", NamesKo.next_anvil(0, iron_need)]), "the bench down: the anvil, iron 0")
	inv.add(&"ore_iron", 1)
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_anvil(1, iron_need), "iron counted")
	check_eq(Main.tier1_stage(inv, progress), Main.Tier1.ANVIL, "the anvil's stage (the surface's)")
	# loop 12-23: the anvil's other inputs one by one, then its bench, then put down; the miner digs its own iron.
	check_eq(Main.next_step(inv, true, progress, [] as Array[StringName], true)[1], NamesKo.next_anvil(1, iron_need, true), "the miner: from the wall")
	var alone: Callable = func(miner: bool) -> String:
		return Main.next_step(inv, true, progress, [] as Array[StringName], miner, false, false, false, [] as Array[StringName], {} as Dictionary[StringName, Array], false, false)[1]
	check_eq(alone.call(false), NamesKo.next_anvil(1, iron_need, false, false), "no miner about: the merchant alone")
	check(NamesKo.next_anvil(1, iron_need, false, false).contains("%d닢" % Shop.price_of(&"ore_iron")) and not NamesKo.next_anvil(1, iron_need, false, false).contains("광부"), "and his price")
	check_eq(alone.call(true), NamesKo.next_anvil(1, iron_need, true), "who is the miner needs none about")
	check(NamesKo.next_anvil(1, iron_need, true).contains("던전") and not NamesKo.next_anvil(1, iron_need, true).contains("광부"), "and nobody else named")
	inv.add(&"ore_iron", 1)
	var stones: Crafting.Ingredient = Main.station_input(Crafting.ANVIL, Config.MINED_ROCK_ITEM)
	inv.add(&"stone_b", 3)
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_input(NamesKo.NEXT_INPUT, Crafting.ANVIL, NamesKo.stones(), 3, stones.count),
		"iron enough: the stones, any of them")
	inv.add(&"stone_a", stones.count)
	var planks: int = Main.station_input(Crafting.ANVIL, &"planks").count
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_input(NamesKo.NEXT_INPUT, Crafting.ANVIL, NamesKo.item(&"log"), 0, 1),
		"then planks, of a log he has not (%d planks)" % planks)
	inv.add(&"log", 1)
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_input(NamesKo.NEXT_INPUT_PLANKS, Crafting.ANVIL, "", 0, planks), "with it: saw them")
	inv.add(&"planks", planks)
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.NEXT_MAKE_ANVIL, "all there: at the workbench")
	inv.add(Crafting.ANVIL, 1)
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_place(Crafting.ANVIL, true), "made: put it down")
	check_eq(Main.next_step(inv, true, progress, [] as Array[StringName], false, false, true)[1], NamesKo.next_place(Crafting.ANVIL, false), "R92: beside him in the oak village")
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id != &"stone_a":
			inv.slots[i] = null
	check_eq(Main.next_step(inv, true, progress), PackedStringArray(["", NamesKo.next_leader()]), "an anvil seen: the leader")
	_check_weapon_step(inv, progress)
	progress.boss_defeated = true
	check(Main.next_step(inv, true, progress).is_empty(), "the leader down, his relic not in this bag (another's): nothing")
	var away: PackedStringArray = Main.next_step(inv, true, progress, [], false, false, false, true)
	check(away.size() == 2 and away[1].contains(NamesKo.item(&"ore_copper")), "his relic put away in a chest: still the bench's materials (%s)" % [away])
	check_eq(Main.next_step(inv, true, progress, [Crafting.RELIC], false, false, false, true), PackedStringArray(["", NamesKo.NEXT_RELIC_STORED]),
		"with a relic bench: take it out of the chest")
	check_eq(Main.next_step(inv, true, progress, [] as Array[StringName], false, true)[1], NamesKo.NEXT_RELIC_LIES, "on the ground (a full bag): pick it up")
	var spare: Inventory = Crafting.copy_of(inv)
	spare.add(Crafting.ANVIL, 1)
	check_eq(Main.next_step(spare, true, progress, [] as Array[StringName], false, true)[1], NamesKo.NEXT_RELIC_LIES, "before a spare anvil in the bag")
	inv.add(Config.BOSS_RELIC, 1)
	# loop 12-23: the bench takes ingots its anvil lists no row for before the ore was once held, so the line names them.
	var copper: int = Main.station_input(&"relic_bench", &"ingot_copper").count
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"relic_bench", NamesKo.item(&"ore_copper"), 0, copper,
		NamesKo.ORE_SHOP), "the relic in the bag: the bench's copper, bought by who has no pickaxe")
	var digs: Inventory = Crafting.copy_of(inv)
	digs.add(&"pickaxe_t1", 1)
	check(Main.next_step(digs, true, progress)[1].ends_with(NamesKo.ORE_ANYONE), "with one: from the wall too")
	inv.add(&"ore_copper", copper)
	check_eq(Main.next_step(inv, true, progress)[1], NamesKo.next_input(NamesKo.NEXT_INPUT_SMELT, &"relic_bench", NamesKo.item(&"ingot_copper"), 0, copper),
		"the ore there: smelt it")
	inv.add(&"ingot_copper", copper)
	check(Main.next_step(inv, true, progress)[1].contains(NamesKo.item(&"ore_iron")), "then the iron (the ore: %s)" % Main.next_step(inv, true, progress)[1])
	inv.add(&"ingot_iron", 1)
	check(Main.next_step(inv, true, progress)[1].contains(NamesKo.item(&"log")), "then the logs for the planks (%s)" % Main.next_step(inv, true, progress)[1])
	inv.add(&"log", 4)
	check(Main.next_step(inv, true, progress)[1].contains(NamesKo.item(&"planks")), "then the planks")
	inv.add(&"planks", Main.station_input(&"relic_bench", &"planks").count)
	check_eq(Main.next_step(inv, true, progress), PackedStringArray(["", NamesKo.NEXT_RELIC_BENCH]), "all there: the bench at the anvil")
	inv.add(&"relic_bench", 1)
	check_eq(Main.next_step(inv, false, progress)[1], NamesKo.next_place(&"relic_bench", false), "made: put it down")
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == &"relic_bench":
			inv.slots[i] = null
	check_eq(Main.next_step(inv, true, progress), PackedStringArray(["", NamesKo.NEXT_RAISE]), "a relic bench seen: raise the altar")
	# The same character in a new world, where none of the three stands: everything is to be made again, however often it held them elsewhere.
	var none: Array[StringName] = [Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC]
	var old_hand: Inventory = Inventory.new()
	for id: StringName in [Crafting.WORKBENCH, Crafting.ANVIL, &"relic_bench"]:
		old_hand.seen[id] = true
	var young: WorldProgress = WorldProgress.new()
	check_eq(Main.next_step(old_hand, true, young, [], false, false, false, false, none)[1], NamesKo.next_step(NamesKo.NEXT_STONES, 0, Main.hand_input(Forest.AXE).count),
		"a new world: from the stones on")
	var rich: Inventory = Inventory.new()
	rich.seen = old_hand.seen.duplicate()
	rich.add(&"sword_t2", 1)
	check_eq(Main.next_step(rich, true, young, [], false, false, false, false, none), PackedStringArray(["", NamesKo.next_leader()]), "with silver gear: past the stations (R91)")
	rich.add(Config.BOSS_RELIC, 1)
	check(Main.next_step(rich, true, young, [], false, false, false, false, none)[1].contains(NamesKo.stones()) or Main.next_step(rich, true, young, [], false, false, false, false, none)[1].contains("돌"),
		"till the relic is his: then the stations are to be made")
	check_eq(Main.next_step(old_hand, true, young, [Crafting.WORKBENCH], false, false, false, false, [Crafting.ANVIL, Crafting.RELIC] as Array[StringName])[1],
		NamesKo.next_anvil(0, Main.station_input(Crafting.ANVIL, &"ore_iron").count), "a workbench there: the anvil")
	young.boss_defeated = true
	old_hand.add(Config.BOSS_RELIC, 1)
	check(Main.next_step(old_hand, true, young, [Crafting.WORKBENCH, Crafting.ANVIL], false, false, false, false, [Crafting.RELIC] as Array[StringName])[1] != NamesKo.NEXT_RAISE,
		"the relic in the bag and no relic bench: its materials, not the raise")
	# With the relic, and a relic bench that stands: a workbench or an anvil too many in the bag can wait. Without that bench they cannot.
	var many: Inventory = Inventory.new()
	many.add(Config.BOSS_RELIC, 1)
	for id: StringName in [Crafting.WORKBENCH, Crafting.ANVIL]:
		many.add(id, 1)
		check_eq(Main.next_step(many, true, young, [Crafting.RELIC])[1], NamesKo.NEXT_RAISE, "%s too many: the raise all the same" % id)
	check_eq(Main.next_step(many, true, young, [])[1], NamesKo.NEXT_PLACE_BENCH, "no relic bench yet: the workbench is put down")
	many.add(&"relic_bench", 1)
	check_eq(Main.next_step(many, true, young, [Crafting.RELIC])[1], NamesKo.next_place(&"relic_bench", true), "the relic bench taken up again: that one is")
	progress.raise_altar()
	check(Main.next_step(inv, true, progress).is_empty(), "tier 1: over (the second entrance's note leads on)")
	# A workbench in the bag still says to put it down first.
	var fresh: WorldProgress = WorldProgress.new()
	inv.add(Crafting.WORKBENCH, 1)
	check_eq(Main.next_step(inv, true, fresh)[1], NamesKo.NEXT_PLACE_BENCH, "a workbench in the bag: put it down")
	check_eq(Main.next_step(inv, true, fresh, [], false, true)[1], NamesKo.NEXT_RELIC_LIES, "but the leader's relic on the ground comes first")
	check_eq(Main.next_step(Inventory.new(), true, fresh, [], false, true)[1], NamesKo.NEXT_RELIC_LIES, "for a newcomer without a bench too")


## What the row names while the potions are out: the nearest way to armour that what he has now leads to.
func _check_coat_row() -> void:
	var none: Dictionary[StringName, Array] = {}
	var price: int = Shop.price_of(&"armor_t1")
	var inv: Inventory = Inventory.new()
	check_eq(Main.coat_row(inv, none, true, price - 1, 0), "", "nothing towards it: the old words")
	check_eq(Main.coat_row(inv, none, true, price, 0), "철 갑옷이면 덜 아픕니다 · 상인에게 %d닢" % price, "the money for it")
	check_eq(Main.coat_row(inv, none, true, price - 5, 5), NamesKo.HINT_COAT.format({"how": NamesKo.HOW_BAG.format({"n": 5})}), "what the bag brings")
	check_eq(Main.coat_row(inv, none, false, price, 0), "", "he has none left either")
	inv.add(&"ore_iron", 1)
	check_eq(Main.coat_row(inv, none, false, price, 0), "철 갑옷 재료 · 철광석 1/2 · 상인", "one of the two irons: an ore is as good")
	check_eq(Main.coat_row(inv, none, false, price, 0, NamesKo.ORE_IRON_MINER), "철 갑옷 재료 · 철광석 1/2 · 던전 벽", "the miner digs it")
	inv.add(&"ingot_iron", 1)
	check_eq(Main.coat_row(inv, none, true, 0, 0), "철 갑옷 재료 · 구리 광석 0/1 · 상인", "the copper yet, and no pickaxe")
	inv.add(&"pickaxe", 1)
	check_eq(Main.coat_row(inv, none, true, 0, 0), "철 갑옷 재료 · 구리 광석 0/1 · 던전이나 상인", "with one")
	inv.add(&"ore_copper", 1)
	check_eq(Main.coat_row(inv, none, true, price, 0), NamesKo.HINT_COAT.format({"how": NamesKo.HOW_ANVIL}), "all of it: the anvil before the merchant")
	inv.add(&"armor_t1", 1)
	check_eq(Main.coat_row(inv, none, true, price, 0), "", "in the bag already")


## The row under the line: the price, his money and what brings the rest; no wider than the line may be.
func _check_hints() -> void:
	var shop: Shop = Shop.new()
	var e: Main.Errand = Main.Errand.new()
	check_eq(e.hint(), "", "nothing of the merchant's is asked for")
	e.shop = shop
	e.tree = Config.TREE_LOGS * Shop.pays_for(&"log")
	e.herb = Shop.pays_for(&"wild_healing")
	for row: Array in [[&"ore_iron", false, 10, 0, NamesKo.HINT_BUY.format({"price": 10, "money": 10})],
			[&"ore_iron", false, 4, 6, "하나 10닢 · 가진 돈 4닢 · 가방에 팔 것 6닢"], [&"ore_iron", false, 4, 5, "하나 10닢 · 가진 돈 4닢 · 한 그루 베어 팔면 8닢"],
			[&"ore_iron", true, 4, 5, NamesKo.HINT_BUY.format({"price": 10, "money": 4})], [&"sword_t1", true, 25, 5, "하나 30닢 · 가진 돈 25닢 · 가방에 팔 것 5닢"],
			[&"potion_healing", true, 0, 3, "물약은 셋쯤 챙기면 든든합니다 · 없이 가도 됩니다"], [&"potion_healing", true, 4, 9, "물약은 셋쯤 챙기면 든든합니다 · 가방에 팔 것 9닢"],
			[&"potion_healing", true, 40, 0, "물약은 셋쯤 챙기면 든든합니다 · 상인에게 12닢씩"]]:
		var id: StringName = row[0]
		var others: bool = row[1]
		e.money = row[2]
		e.goods = row[3]
		e.ask(id, others)
		check_eq(e.hint(), row[4], "%s, %d and %d" % [id, e.money, e.goods])
	e.ask(&"ore_iron", false)
	e.money = 4
	e.tree = 0
	check_eq(e.hint(), "하나 10닢 · 가진 돈 4닢 · 약초를 팔면 하나 2닢", "no axe: herbs")
	# With herbs for a potion in the bag, not a word of selling them.
	e.brews = true
	check_eq(e.hint(), NamesKo.HINT_BUY.format({"price": 10, "money": 4}), "herbs for a potion: not told to sell them")
	e.goods = 9
	e.ask(&"potion_healing", true)
	check_eq(e.hint(), NamesKo.HINT_POTIONS.format({"how": NamesKo.HOW_WITHOUT}), "nor what the bag brings with them in it")
	e.brews = false
	e.goods = 5
	e.ask(&"ore_iron", false)
	var table: Crafting.Recipe = Crafting.recipe(Crafting.station_icon(Crafting.ALCHEMY))
	check(table != null and table.station == Crafting.WORKBENCH and table.classes.is_empty(), "the table is anyone's to make, at the workbench")
	for potion: StringName in Crafting.HERB_OF:
		var brew: Crafting.Recipe = Crafting.recipe(StringName("%s_%s" % [potion, ItemDB.GRADE_NAMES[ItemDB.Grade.COMMON]]))
		check(brew.inputs[0].item == Crafting.HERB_OF[potion] and brew.inputs[0].count == 2 and brew.station == Crafting.ALCHEMY, "%s: of two, as the row says" % potion)
	check_eq(Main.brew_row(&"potion_buff", true, false), "조제대에서 기운 약초 둘로 기운 물약을 만듭니다", "the table up")
	check_eq([Main.brew_row(&"potion_buff", false, true), Main.brew_row(&"potion_buff", false, false)], [NamesKo.HINT_BREW_PLACE, NamesKo.HINT_BREW_TABLE], "in the bag, and none yet")
	e.herb = 0
	check_eq(e.hint(), NamesKo.HINT_BUY.format({"price": 10, "money": 4}), "he buys neither any more today")
	e.up = false
	check_eq(e.hint(), "", "down in a dungeon there is no merchant")
	# None left of it.
	e.up = true
	shop.stock[&"ore_iron"] = 0
	shop.stock[&"potion_healing"] = 0
	e.back_in = 7
	check(e.must_wait() and e.hint() == NamesKo.hint_back_in(7) and e.hint().contains("7분 뒤"), "sold out: when it comes back (%s)" % e.hint())
	e.back_in = -1
	check(e.hint().contains(NamesKo.HINT_BACK_LATER), "a guest: later (%s)" % e.hint())
	e.ask(&"ore_iron", true)
	check(not e.must_wait() and e.hint() == NamesKo.HINT_OUT, "someone digs it: his are gone")
	e.fell[&"ore_iron"] = NamesKo.bag_where(5, 134, Config.MAP_SURFACE)
	e.ask(&"ore_iron", false)
	check(not e.must_wait() and e.hint() == NamesKo.HINT_FELL.format({"where": "북서쪽 134칸"}), "in the bag he dropped: %s" % e.hint())
	e.up = false
	check(e.hint().contains("134칸"), "down there too")
	e.up = true
	e.money = 99
	e.ask(&"potion_healing", true)
	check_eq(e.hint(), NamesKo.HINT_POTIONS_OUT, "no potions left: go without")
	e.coat = NamesKo.HINT_COAT.format({"how": NamesKo.HOW_ANVIL})
	check_eq(e.hint(), "철 갑옷이면 덜 아픕니다 · 모루에서", "or with armour, for who has none")
	e.up = false
	check_eq(e.hint(), "", "not down there")
	e.up = true
	e.ask(&"", true)
	check_eq(e.hint(), "", "with nothing asked for, not on any line but the leader's")
	e.ready = true
	check_eq(e.hint(), "철 갑옷이면 덜 아픕니다 · 모루에서", "to the leader with his potions: the armour is what is left")
	check(e.advises(), "and it is advice: what the village has for him comes first")
	e.ready = false
	e.coat = ""
	_check_coat_row()
	e.ask(&"dagger_t1", true)
	check(e.wants.is_empty() and e.hint().is_empty(), "the thief's blades he never had: not sold out")
	var widest: Array[String] = [Main.brew_row(&"potion_healing", true, false), NamesKo.HINT_BREW_PLACE, NamesKo.HINT_BREW_TABLE, NamesKo.HINT_POTIONS_OUT, NamesKo.HINT_COAT.format({"how": NamesKo.HOW_BAG.format({"n": 300})}),
		NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"armor_t1", NamesKo.item(&"ore_copper"), 0, 1, NamesKo.ORE_ANYONE), NamesKo.HINT_POTIONS.format({"how": NamesKo.HOW_PRICE.format({"price": Shop.price_of(&"potion_healing")})}), NamesKo.HINT_OUT, NamesKo.hint_back_in(10), NamesKo.hint_back_in(-1),
		NamesKo.HINT_FELL.format({"where": "북서쪽 " + NamesKo.bag_where(-1, 0, Config.MAP_DUNGEON)}), NamesKo.HINT_FELL.format({"where": NamesKo.bag_where(5, 134, 0)})]
	for id: StringName in [&"ore_iron", &"armor_t1"] as Array[StringName]:
		var price: int = Shop.price_of(id)
		for how: String in [NamesKo.HOW_BAG.format({"n": 28}), NamesKo.HOW_TREE.format({"n": 8}), NamesKo.HOW_HERB.format({"n": 2}), NamesKo.HOW_WITHOUT]:
			widest.append(NamesKo.HINT_SHORT.format({"price": price, "money": price - 1, "how": how}))
			widest.append(NamesKo.HINT_BESIDES.format({"price": price, "how": how}))
		widest.append(NamesKo.HINT_BUY.format({"price": price, "money": 999}))
	var nine: WorldProgress = WorldProgress.new()
	nine.people = Config.MAX_PLAYERS
	nine.tales[Belfry.KEY] = Belfry.STAGES * Belfry.SIXTEEN
	for id: StringName in Belfry.ASKS:
		var share: VillagerTalk.Request = Belfry.share(nine, id)
		widest.append(NamesKo.tower_count_row(VillagerTalk.Visit._errand_of(id, share, share.count - 1)))
	for text: String in widest:
		check(not text.contains("{") and UiText.width(text) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half (%d px)" % [text, UiText.width(text)])
	# What the bag brings: no stones, nor more of a lane than he buys today.
	var inv: Inventory = Inventory.new()
	inv.add(Config.STONES[0], 10)
	inv.add(&"log", 3)
	inv.add(&"wild_healing", 2)
	inv.add(&"wild_buff", 1)
	check_eq(Main.sells_for(inv), 3 * Shop.pays_for(&"log") + 3 * Shop.pays_for(&"wild_healing"), "logs and herbs")
	var day: WorldProgress = WorldProgress.new()
	day.bought[&"herb"] = Shop.day_money(day) - 3
	check_eq(Main.sells_for(inv, day), 3 * Shop.pays_for(&"log") + 3, "of the herbs what his day's money still takes, both kinds of one lane")
	shop.clock = Shop.restock_ticks - 90
	check_eq([shop.back_in(), Shop.new().back_in()], [90, Shop.restock_ticks], "till the stock comes back")


## The miner's iron is the merchant's too while he has all that is short: the line stays the miner's, the row names him, his price and what brings it.
func _check_miner_buys() -> void:
	var paid: Callable = func(money: int) -> String: return NamesKo.HINT_BUY.format({"price": 10, "money": money})
	for row: Array in [  # iron and money in the bag, what else in it sells for, the merchant's stock, up on the surface: the row
			[0, 0, 0, 3, true, "상인에게 하나 10닢 · 한 그루 베어 팔면 8닢"], [0, 4, 6, 3, true, "상인에게 하나 10닢 · 가방에 팔 것 6닢"],
			[0, 20, 0, 3, true, paid.call(20)], [1, 10, 0, 1, true, paid.call(10)],
			[0, 20, 0, 1, true, ""], [0, 0, 0, 0, true, ""], [0, 20, 0, 3, false, ""]]:
		var have: int = row[0]
		var e: Main.Errand = Main.Errand.new()
		e.shop = Shop.new()
		e.shop.stock[&"ore_iron"] = row[3]
		e.up = row[4]
		e.money = row[1]
		e.goods = row[2]
		e.tree = Config.TREE_LOGS * Shop.pays_for(&"log")
		var inv: Inventory = Inventory.new()
		inv.add(&"ore_iron", have)
		check_eq([Main.station_step(Crafting.ANVIL, inv, true, {}, true, e), e.hint()], [NamesKo.next_anvil(have, 2, true), row[5]], "the miner's row: %s" % [row])
		var told: String = row[5]
		check(e.advises() == told.is_empty() and not e.must_wait(), "without it the village's row has the place: %s" % [row])


## The merchant has no iron and nobody digs: the line goes on with what else the station takes, and says when only the iron is left.
func _check_sold_out() -> void:
	var e: Main.Errand = Main.Errand.new()
	e.shop = Shop.new()
	e.shop.stock[&"ore_iron"] = 0
	e.back_in = 4
	var inv: Inventory = Inventory.new()
	var rock: Crafting.Ingredient = Main.station_input(Crafting.ANVIL, Config.MINED_ROCK_ITEM)
	var none: Dictionary[StringName, Array] = {}
	check(Main.station_step(Crafting.ANVIL, inv, false, none, false, e).contains(NamesKo.stones()) and e.hint().is_empty(), "the stones meanwhile, no word of the merchant's")
	inv.add(rock.item, rock.count)
	inv.add(&"planks", Main.station_input(Crafting.ANVIL, &"planks").count)
	check_eq([Main.station_step(Crafting.ANVIL, inv, false, none, false, e), e.hint()], [NamesKo.next_anvil(0, 2, false, false), NamesKo.hint_back_in(4)], "all the rest there: the iron, and when")
	check_eq([Main.station_step(Crafting.ANVIL, Inventory.new(), true, none, true, e), e.hint()], [NamesKo.next_anvil(0, 2, true), NamesKo.hint_back_in(4)], "setup: the miner's own line")
	e.wants = &""
	Main.station_step(Crafting.ANVIL, Inventory.new(), true, none, true, e)
	check_eq(e.hint(), "", "the miner digs his: nothing of the merchant")
	check_eq([Main.station_step(Crafting.ANVIL, Inventory.new(), false, none, true, e), e.hint()], [NamesKo.next_anvil(0, 2), NamesKo.HINT_OUT], "someone digs: his are gone, ask the miner")
	e.fell[&"ore_iron"] = "바로 곁"
	check_eq(Main.station_step(Crafting.ANVIL, Inventory.new(), false, none, false, e), NamesKo.next_anvil(0, 2, false, false), "in the bag he dropped: that first")
	e.shop.stock[&"ore_iron"] = 1
	Main.station_step(Crafting.ANVIL, Inventory.new(), false, none, false, e)
	check(e.hint().begins_with("상인에게") or e.hint().begins_with("하나"), "one is in again: the price")
	# Minutes to wait: his weapon needs no anvil, and with it the leader; that too gone, the line says when.
	e.shop.stock[&"ore_iron"] = 0
	e.fell.clear()
	e.money = 24
	var bench: Array[StringName] = [Crafting.WORKBENCH]
	var fresh: WorldProgress = WorldProgress.new()
	var goal: Callable = func(weapon: StringName, digger: bool, shut: Main.Errand) -> String:
		return Main.tier1_step(inv, fresh, bench, false, false, false, [] as Array[StringName], none, digger, weapon, false, shut)[1]
	check_eq([goal.call(&"bow_t1", false, e), e.hint()], [NamesKo.next_weapon(&"bow_t1", true), "상인에게 하나 24닢 · 가진 돈 24닢"], "the merchant's bow meanwhile")
	check_eq([goal.call(&"", false, e), e.wants], [NamesKo.next_leader(), &"potion_healing"], "with it: the leader")
	inv.add(&"potion_healing", Main.LEADER_POTIONS)
	check_eq([goal.call(&"", false, e), e.hint()], [NamesKo.next_leader(), ""], "and his three potions: nothing left to buy, no word of the iron")
	check_eq([goal.call(&"bow_t1", true, e), e.wants], [NamesKo.next_anvil(0, 2), &"ore_iron"], "someone digs: no waiting")
	e.shop.stock[&"bow_t1"] = 0
	check_eq([goal.call(&"bow_t1", false, e), e.hint()], [NamesKo.next_anvil(0, 2, false, false), NamesKo.hint_back_in(4)], "his bow sold too: when")
	# Him dead, or his relic already had: nobody is sent to him.
	e.sent = true
	e.goes = false
	fresh.boss_defeated = true
	check_eq([goal.call(&"", false, e), e.hint(), e.goes], [NamesKo.next_anvil(0, 2, false, false), NamesKo.hint_back_in(4), false], "the leader dead: the anvil, and when")
	e.up = false
	check_eq(goal.call(&"", false, e), NamesKo.next_anvil(0, 2, false, false), "down there too")
	fresh.boss_defeated = false
	inv.add(Config.BOSS_RELIC, 1)
	check_eq(goal.call(&"", false, e), NamesKo.next_anvil(0, 2, false, false), "his relic in the bag")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == Config.BOSS_RELIC), 1)
	check_eq(Main.tier1_step(inv, fresh, bench, false, false, true, [] as Array[StringName], none, false, &"", false, e)[1], NamesKo.next_anvil(0, 2, false, false), "or in a chest")
	# Sent down for him, the iron comes back: he goes on till he is up again.
	e.shop.stock[&"ore_iron"] = 1
	check_eq([goal.call(&"", false, e), e.goes], [NamesKo.next_leader(), true], "down there for him: him still")
	e.sent = false
	check_eq(goal.call(&"", false, e), NamesKo.next_anvil(0, 2, false, false), "down there for something else: the anvil")
	e.sent = true
	e.up = true
	check_eq([goal.call(&"bow_t1", false, e), e.wants], [NamesKo.next_anvil(0, 2, false, false), &"ore_iron"], "the iron is back: the anvil")
	# The relic bench's copper, for who has no pickaxe.
	e.shop.stock[&"ore_copper"] = 0
	var line: String = Main.station_step(&"relic_bench", Inventory.new(), false, none, false, e)
	check(line.contains(NamesKo.item(&"ore_iron")) and e.wants == &"ore_iron", "no copper: its iron first (%s)" % line)


static func box(stacks: Array[ItemStack]) -> WorldData.Chest:
	var c: WorldData.Chest = WorldData.Chest.new()
	for i: int in stacks.size():
		c.slots[i] = stacks[i]
	return c


## A station takes from the chests beside it, so the line counts them: those of the station that uses the thing up, one station's, and only what
## the bag has held once.
func _check_stored_steps() -> void:
	var inv: Inventory = Inventory.new()
	var ore: Crafting.Ingredient = Main.station_input(Crafting.ANVIL, &"ore_iron")
	var rock: Crafting.Ingredient = Main.station_input(Crafting.ANVIL, Config.MINED_ROCK_ITEM)
	var planks: Crafting.Ingredient = Main.station_input(Crafting.ANVIL, &"planks")
	var one: Array[WorldData.Chest] = [box([ItemStack.new(&"ore_iron", ore.count - 1, ItemDB.Grade.COMMON)])]
	var two: Array[WorldData.Chest] = [box([ItemStack.new(&"ore_iron", 1, ItemDB.Grade.COMMON)])]
	var by_bench: Dictionary[StringName, Array] = {Crafting.WORKBENCH: [one, two]}
	check_eq(Main.station_step(Crafting.ANVIL, inv, false, by_bench), NamesKo.next_anvil(0, ore.count), "iron never held: the bench has no row for it, so it is still to be found")
	inv.seen[&"ore_iron"] = true
	check_eq(Main.station_step(Crafting.ANVIL, inv, false, by_bench), NamesKo.next_anvil(ore.count - 1, ore.count), "the chests of one bench, not of two together")
	check_eq(Main.station_step(Crafting.ANVIL, inv, false, {Crafting.ANVIL: [one]} as Dictionary[StringName, Array]), NamesKo.next_anvil(0, ore.count), "not those by an anvil: it is made at the workbench")
	inv.add(&"ore_iron", 1)
	check(Main.station_step(Crafting.ANVIL, inv, false, by_bench) != NamesKo.next_anvil(ore.count, ore.count) and not Main.station_step(Crafting.ANVIL, inv, false, by_bench).contains(NamesKo.item(&"ore_iron")),
		"with one in the bag: enough")
	inv.seen[rock.item] = true
	inv.seen[&"log"] = true
	one[0].slots[1] = ItemStack.new(rock.item, rock.count, ItemDB.Grade.NONE)
	check_eq(Main.station_step(Crafting.ANVIL, inv, false, by_bench), NamesKo.next_input(NamesKo.NEXT_INPUT, Crafting.ANVIL, NamesKo.item(&"log"), 0, 1), "the stones in it too: on to a log")
	one[0].slots[2] = ItemStack.new(&"log", 1, ItemDB.Grade.NONE)
	check_eq(Main.station_step(Crafting.ANVIL, inv, false, by_bench), NamesKo.next_input(NamesKo.NEXT_INPUT_PLANKS, Crafting.ANVIL, "", 0, planks.count), "a log in it: saw it")
	inv.seen[&"planks"] = true
	one[0].slots[3] = ItemStack.new(&"planks", planks.count, ItemDB.Grade.NONE)
	var progress: WorldProgress = WorldProgress.new()
	var stood: Array[StringName] = [Crafting.WORKBENCH]
	check_eq(Main.next_step(inv, true, progress, stood, false, false, false, false, [], by_bench)[1], NamesKo.NEXT_MAKE_ANVIL, "all there: make it")
	# The relic bench is made, and its ingots smelted, at the anvil; its planks are sawn at the workbench.
	var copper: int = Main.station_input(&"relic_bench", &"ingot_copper").count
	inv.seen[&"ore_copper"] = true
	inv.add(Config.BOSS_RELIC, 1)
	stood.append(Crafting.ANVIL)
	var smelt: String = NamesKo.next_input(NamesKo.NEXT_INPUT_SMELT, &"relic_bench", NamesKo.item(&"ingot_copper"), 0, copper)
	var lode: Array[WorldData.Chest] = [box([ItemStack.new(&"ore_copper", 99, ItemDB.Grade.COMMON)])]
	var by_anvil: Dictionary[StringName, Array] = {Crafting.ANVIL: [lode]}
	check_eq(Main.next_step(inv, true, progress, stood, false, false, false, false, [], by_anvil)[1], smelt, "copper ore by the anvil: smelt it")
	check(Main.next_step(inv, true, progress, stood, false, false, false, false, [], {Crafting.WORKBENCH: [lode]} as Dictionary[StringName, Array])[1] != smelt, "by the workbench it is no use")
	progress.raise_altar()
	inv.add(Config.SAINT_RELIC, 1)
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE, Vector2i.ZERO, false, false, [Crafting.RELIC] as Array[StringName], false, false, by_anvil)[1], smelt, "past the first raise too")
	# A log and a workbench beside the anvil: its window makes the relic bench as it is, and the line says no other.
	var sawn: Inventory = Inventory.new()
	var relic: Crafting.Recipe = Crafting.recipe(&"relic_bench")
	for ing: Crafting.Ingredient in relic.inputs:
		sawn.note_seen(ing.item)
		if ing.item != &"planks":
			sawn.add(ing.item, ing.count)
	var saw: Array[WorldData.Chest] = [Crafting.Beside.of(Crafting.WORKBENCH)]
	var four: int = Main.station_input(&"relic_bench", &"planks").count
	for logs: int in [1, 2]:
		sawn.add(&"log", 1)
		for beside: bool in [false, true]:
			var near: Dictionary[StringName, Array] = {}
			var there: Array[WorldData.Chest] = []
			if beside:
				near[Crafting.ANVIL] = [saw]
				there = saw
			var says: String = Main.station_step(&"relic_bench", sawn, false, near)
			var due: String = NamesKo.next_input(NamesKo.NEXT_INPUT, &"relic_bench", NamesKo.item(&"log"), 1, 2) if logs == 1 \
				else NamesKo.NEXT_RELIC_BENCH if beside else NamesKo.next_input(NamesKo.NEXT_INPUT_PLANKS, &"relic_bench", "", 0, four)
			check_eq(says, due, "%d logs, a workbench beside the anvil %s" % [logs, beside])
			check_eq(says == NamesKo.NEXT_RELIC_BENCH, Crafting.refusal(relic, "paladin", sawn, null, null, there).is_empty(), "as its window has it")
	# The same under the saint's line: the silver sword's plank.
	sawn.add(&"ingot_silver", Crafting.recipe(&"sword_t2").inputs[0].count)
	for beside: bool in [false, true]:
		var near: Dictionary[StringName, Array] = {}
		if beside:
			near[Crafting.ANVIL] = [saw]
		var says: String = Main.silver_way(sawn, &"sword_t2", near, Config.MAP_SURFACE)
		check_eq(says, NamesKo.hint_silver_all([&"sword_t2"] as Array[StringName], true) if beside \
			else NamesKo.HINT_SILVER_SHORT.format({"item": NamesKo.item(&"sword_t2"), "more": NamesKo.HOW_MORE.format({"of": NamesKo.item(&"planks"), "have": 0, "need": 1})}), "silver enough and a log, a workbench beside %s" % beside)
	# Which chests: a bench's and an anvil's own, as crafting there finds them.
	var d: WorldData = WorldData.new(Vector2i(40, 20))
	check(Main.chests_by_station([d]).is_empty(), "no station, no chest")
	d.put_placeable(Rect2i(Vector2i(4, 4), Config.WORKBENCH_FOOTPRINT), WorldData.PLACEABLE_WORKBENCH)
	d.put_placeable(Rect2i(Vector2i(20, 4), Config.WORKBENCH_FOOTPRINT), WorldData.PLACEABLE_WORKBENCH)
	d.put_placeable(Rect2i(Vector2i(20, 8), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	var ring: Crafting.Beside = Crafting.Beside.of(Crafting.ANVIL)
	var alone: Dictionary[StringName, Array] = Main.chests_by_station([d])
	check(alone[Crafting.WORKBENCH] == [[ring]] and alone[Crafting.ANVIL] == [saw], "no chest yet: the two that stand together have each other")
	for at: Vector2i in [Vector2i(4, 6), Vector2i(20, 6), Vector2i(32, 15)] as Array[Vector2i]:
		d.put_placeable(Rect2i(at, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
		d.chests[at] = box([])
	var found: Dictionary[StringName, Array] = Main.chests_by_station([d])
	check(found.size() == 2 and found[Crafting.WORKBENCH] == [[d.chests[Vector2i(4, 6)]], [d.chests[Vector2i(20, 6)], ring]] and found[Crafting.ANVIL] == [[d.chests[Vector2i(20, 6)], saw[0]]],
		"a list for each station, the far chest in none (%s)" % [found.keys()])


## QA 12-15 (사람이 정함): past the tier-1 raise the line leads on to the tier-2 raise (the second entrance, the saint, his relic at the relic
## bench); over at tier 2.
## Under the saint's line: what silver is for and how far he is with it, till he had the silver weapon of his own. Up here only once he has ore enough.
func _check_silver_row() -> void:
	var progress: WorldProgress = WorldProgress.new()
	progress.raise_altar()
	var none: Dictionary[StringName, Array] = {}
	var row: Callable = func(inv: Inventory, class_id: String, map: int) -> String:
		var e: Main.Errand = Main.Errand.new()
		e.silver = Main.silver_wanted(inv, class_id)
		Main.tier2_step(inv, progress, map, Vector2i.ZERO, false, false, [] as Array[StringName], false, false, none, false, true, e)
		return e.tells
	for class_id: String in Config.CLASSES:
		var inv: Inventory = Inventory.new()
		var silver: StringName = StringName("%s_t2" % Combat.class_weapon(class_id))
		var need: int = Crafting.recipe(silver).inputs[0].count
		inv.add(StringName("%s_t1" % Combat.class_weapon(class_id)), 1)
		inv.note_seen(&"planks")
		check_eq([row.call(inv, class_id, Config.MAP_SURFACE), row.call(inv, class_id, Config.MAP_DUNGEON2)], ["", NamesKo.HINT_SILVER.format({"have": 0, "need": need})], "%s, iron alone: down there what its walls are good for" % class_id)
		inv.add(&"ore_silver", need - 2)
		inv.add(&"ingot_silver", 1)
		check_eq([row.call(inv, class_id, Config.MAP_SURFACE), row.call(inv, class_id, Config.MAP_DUNGEON2)], ["", NamesKo.HINT_SILVER.format({"have": need - 1, "need": need})], "%s: a bar counts as its ore" % class_id)
		for piece: StringName in [silver, &"armor_t2", &"hat_t2"] as Array[StringName]:
			var far: String = Main.silver_way(Inventory.new(), piece, none, Config.MAP_SURFACE, true)
			check(far.begins_with(NamesKo.both(Main.silver_with(Inventory.new(), piece)) + "의 은광석 0/") and far.contains("타락한 던전에서"), "%s: with nothing else to say, where it is (%s)" % [class_id, far])
			check(UiText.width(far) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half (%d px)" % [far, UiText.width(far)])
		inv.add(&"ore_silver", 1)
		var short: String = "은이 모였습니다 · %s에는 널빤지 0/1" % NamesKo.item(silver)
		check(Crafting.refusal(Crafting.recipe(silver), class_id, inv) == Crafting.WHY_MISSING, "setup: no planks yet")
		check_eq([row.call(inv, class_id, Config.MAP_SURFACE), row.call(inv, class_id, Config.MAP_DUNGEON2)], [short, short], "%s: silver enough, and no plank: not sent to the anvil for nothing" % class_id)
		check(UiText.width(short) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half" % short)
		inv.add(&"planks", 1)
		var says: Array[String] = [row.call(inv, class_id, Config.MAP_SURFACE), row.call(inv, class_id, Config.MAP_DUNGEON2)]
		check(says[0].contains(" · 모루에서 " + NamesKo.item(silver)) and says[1].contains(" · 지상의 모루에서 " + NamesKo.item(silver)), "%s: enough: to the anvil (%s)" % [class_id, says])
		for text: String in says:
			check(UiText.width(text) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half (%d px)" % [text, UiText.width(text)])
		check_eq(Crafting.refusal(Crafting.recipe(silver), class_id, inv), "", "%s: and there it is made of that" % class_id)
		inv.add(silver, 1)
		# He had one: what silver guards him with, the armour and its hat counted as one down there; up here what may be made by now.
		_without(inv, [&"ore_silver", &"ingot_silver"])
		var two: Array[StringName] = [&"armor_t2", &"hat_t2"]
		for have: int in 7:
			var up: String = "은이 모였습니다 · 모루에서 은 갑옷과 모자로" if have == 6 else "은이 모였습니다 · 모루에서 은 갑옷으로" if have >= 4 else ""
			var down: String = "은이 모였습니다 · 지상 모루에서 은 갑옷과 모자로" if have == 6 else "이곳 은광석으로 은 갑옷과 모자도 만듭니다 · %d/6" % have
			check_eq([row.call(inv, class_id, Config.MAP_SURFACE), row.call(inv, class_id, Config.MAP_DUNGEON2)], [up, down], "%s: %d ores for the two" % [class_id, have])
			var last: String = Main.silver_way(inv, &"armor_t2", none, Config.MAP_SURFACE, true)
			check_eq(last, up if have >= 4 else "은 갑옷과 모자의 은광석 %d/6 · 타락한 던전에서" % have, "%s: and with nothing else to say" % class_id)
			for text: String in [up, down, last]:
				check(UiText.width(text) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half (%d px)" % [text, UiText.width(text)])
			if have < 6:
				inv.add(&"ore_silver", 1)
		for piece: StringName in two:
			check(Crafting.craft(Crafting.recipe(piece), class_id, inv, progress).ok(), "%s: of the six the %s" % [class_id, piece])
			check_eq(row.call(inv, class_id, Config.MAP_SURFACE), "은이 모였습니다 · 모루에서 은 모자로" if piece == &"armor_t2" else "", "%s: after the %s" % [class_id, piece])
		check_eq([row.call(inv, class_id, Config.MAP_SURFACE), row.call(inv, class_id, Config.MAP_DUNGEON2)], ["", ""], "%s: he had all three: no more of it" % class_id)
	var rare: Inventory = Inventory.new()
	rare.add(&"bow_t2", 1)
	rare.add(&"armor_rare", 1)
	check_eq(Main.silver_wanted(rare, "archer"), &"hat_t2", "the rare coat is as good: the hat alone")
	rare.add(&"ore_silver", 1)
	check_eq(row.call(rare, "archer", Config.MAP_DUNGEON2), "이곳 벽의 은광석으로 은 모자도 만듭니다 · 1/2", "and its two ores alone")
	var hat: Inventory = Inventory.new()
	hat.add(&"bow_t2", 1)
	hat.add(&"hat_t2", 1)
	hat.add(&"ore_silver", 3)
	check_eq(row.call(hat, "archer", Config.MAP_DUNGEON2), "이곳 벽의 은광석으로 은 갑옷도 만듭니다 · 3/4", "he has the hat: the armour's four alone")
	check(NamesKo.HINT_SILVER_ALL.format({"where": "", "item": NamesKo.with_key(NamesKo.item(&"bow_t2"))}).ends_with("은 활로"), "the particle after ㄹ")


## What the row says of the elements: only to who has a crystal and a plain weapon of his own that takes one; the circle first, and no crystal asked for where
## his older weapon has an element to give.
func _check_element_row() -> void:
	var none: Dictionary[StringName, Array] = {}
	var shop: Shop = Shop.new()
	var stones: Crafting.Ingredient = Crafting.recipe(Main.CIRCLE_ROW).inputs[0]
	for class_id: String in Config.CLASSES:
		var own: StringName = Combat.class_weapon(class_id)
		var iron: StringName = StringName("%s_t1" % own)
		var silver: StringName = StringName("%s_t2" % own)
		var inv: Inventory = Inventory.new()
		var said: Callable = func(circle: bool, up: bool) -> String: return Main.element_way(inv, class_id, none, circle, up, shop)
		inv.add(&"crystal_ice", 1)
		check_eq([said.call(true, true), said.call(false, true)], ["", ""], "%s: no better weapon yet: nothing" % class_id)
		inv.add(iron, 1)
		check_eq([said.call(false, true), said.call(false, false)], [NamesKo.HINT_CIRCLE.format({"short": NamesKo.HOW_MORE.format({"of": NamesKo.ingredient(stones), "have": 0, "need": stones.count})}), ""], "%s: no circle: that first, and up here alone" % class_id)
		inv.add(stones.item, stones.count)
		check_eq(said.call(false, true), NamesKo.HINT_CIRCLE_ALL, "%s: all of it: at the workbench" % class_id)
		inv.add(&"magic_circle", 1)
		check_eq(said.call(false, true), Main.CIRCLE_ROW, "%s: in the bag: put down" % class_id)
		_without(inv, [&"magic_circle"])
		var one: String = NamesKo.HINT_ELEMENT.format({"crystal": "얼음 결정", "weapon": NamesKo.item(iron), "have": 1, "need": 2})
		check_eq([said.call(true, true), said.call(true, false)], [one, one], "%s: one of two" % class_id)
		inv.add(&"money", Shop.price_of(&"crystal_ice"))
		var bought: String = NamesKo.HINT_ELEMENT_ONE.format({"crystal": "얼음 결정", "weapon": NamesKo.item(iron)})
		check_eq([said.call(true, true), said.call(true, false)], [bought, one], "%s: the money for the other: the merchant, up here" % class_id)
		shop.stock[&"crystal_ice"] = 0
		check_eq(said.call(true, true), one, "%s: he has none left" % class_id)
		shop.stock[&"crystal_ice"] = 1
		inv.add(&"crystal_earth", 1)
		check(str(said.call(true, false)).begins_with("땅 결정 1/2"), "%s: as many of each: earth, for the bosses" % class_id)
		inv.add(&"crystal_ice", 2)
		check_eq([said.call(true, true), said.call(true, false)], ["얼음 결정 2/2 · 마법진에서 %s에%s" % [NamesKo.item(iron), "" if class_id == "cleric" else " 입힙니다"], "얼음 결정 2/2 · 지상의 마법진에서 %s에" % NamesKo.item(iron)], "%s: enough of one" % class_id)
		check_eq(Crafting.refusal(Crafting.recipe(Element.variant(iron, Element.ICE)), class_id, inv), "", "%s: and it is made of that" % class_id)
		for text: String in [bought, one, said.call(true, false), said.call(true, true), NamesKo.HINT_CIRCLE_ALL, NamesKo.HINT_CIRCLE.format({"short": NamesKo.HOW_MORE.format({"of": NamesKo.ingredient(stones), "have": 0, "need": stones.count})}), NamesKo.HINT_SILVER_TOO.format({"item": NamesKo.item(&"armor_t2"), "have": 3, "need": 4})] as Array[String]:
			check(UiText.width(text) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half (%d px)" % [text, UiText.width(text)])
		_without(inv, [iron])
		inv.add(Element.variant(iron, Element.ICE), 1)
		check_eq(said.call(true, true), "", "%s: it has one: no more of it" % class_id)
		inv.add(silver, 1)
		var move: String = said.call(true, true)
		check(move.contains("얼음 원소") and move.contains(NamesKo.with_key(NamesKo.item(silver))) and str(said.call(true, false)).is_empty(), "%s: the silver one is plain: over from the iron one, for nothing (%s)" % [class_id, move])
		check(UiText.width(move) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' stays in the middle half (%d px)" % [move, UiText.width(move)])
		_without(inv, [Element.variant(iron, Element.ICE), &"crystal_ice", &"crystal_earth"])
		check_eq(said.call(true, true), "", "%s: no crystal at all" % class_id)


## Where the row says that: under the leader's line after the potions, the armour and the village; and alone, once the line has nothing left.
func _check_aside(main: Main, line: Callable) -> void:
	var bag: Inventory = main.player.inventory
	var had: Array[ItemStack] = _copied(bag)
	var calls: StringName = main._village_calls
	main._village_calls = &""
	_without(bag, [&"crystal_fire", &"crystal_ice", &"crystal_earth", &"potion_healing"])
	var own: StringName = Combat.class_weapon(main.player.class_id())
	for i: int in bag.size():
		if bag.stack_at(i) != null and Gear.base(bag.stack_at(i).id) == own:
			bag.slots[i] = null
	bag.add(StringName("%s_t1" % own), 1)
	bag.add(&"crystal_earth", 2)
	var stands: bool = main._circle_stands
	var fresh: Callable = func() -> Array:
		main._aside_looked = -Main.ERRAND_LOOK_TICKS
		main._circle_stands = true
		main._gone_at = main._ticks_run
		return line.call()
	check(str(fresh.call()[1]).begins_with("물약은 셋쯤"), "the potions first")
	bag.add(&"potion_healing", Main.LEADER_POTIONS)
	var says: String = NamesKo.HINT_ELEMENT_ALL.format({"crystal": "땅 결정", "have": 2, "need": 2, "weapon": NamesKo.item(StringName("%s_t1" % own))})
	check_eq(fresh.call()[1], says, "the potions had: what his crystals are for")
	main._village_calls = &"farmer"
	check_eq(fresh.call()[1], Main.asks_row(&"farmer"), "who asks for something comes before it")
	main._village_calls = calls
	# The line over for good: the row stands alone, and a circle put down since is seen though the line looks no more.
	main._next_done = true
	_without(bag, [&"crystal_earth"])
	bag.add(&"crystal_earth", 1)
	var ground: WorldData = main.world.data
	var on: Rect2i = Rect2i(Vector2i(2, 2), Config.MAGIC_CIRCLE_FOOTPRINT)
	var were: Array[int] = []
	for x: int in on.size.x:
		were.append(ground.get_value(WorldData.Layer.PLACEABLE, on.position + Vector2i(x, 0)))
	ground.put_placeable(on, WorldData.PLACEABLE_CIRCLE)
	main._circle_stands = false
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	main._aside_looked = -Main.ERRAND_LOOK_TICKS
	main._village_calls = &""
	main._update_next_step()
	check(main.hud.next_step.size() == 2 and main.hud.next_step[1].contains("땅 결정") and main.hud.next_hint.is_empty(), "alone, where the line was (%s)" % [main.hud.next_step])
	# No crystal left either: up here the silver he has not got, and only once the way down is open and no vow of his is broken by it.
	_without(bag, [&"crystal_earth", &"ore_silver", &"ingot_silver"])
	var alone: Callable = func() -> String:
		main._aside_looked = -Main.ERRAND_LOOK_TICKS
		main._update_next_step()
		return main.hud.next_step[1] if main.hud.next_step.size() == 2 else ""
	var tier: int = main.world_progress().altar_tier
	main.world_progress().altar_tier = 0
	check(not str(alone.call()).contains("은광석"), "the way down shut: not a word of silver")
	main.world_progress().altar_tier = Config.ENTRANCE2_TIER
	check(str(alone.call()).contains("의 은광석 0/"), "open: what is next of it and where it is (%s)" % alone.call())
	# What lies by the anvil counts for who is alone; in a session his own bag does (a friend's chest is not his to be told of).
	var role: NetSession.Role = main.net.role
	bag.note_seen(&"ore_silver")
	var chest: Array[WorldData.Chest] = [box([ItemStack.new(&"ore_silver", 1, 0)])]
	for alone_here: bool in [true, false]:
		main.net.role = role if alone_here else NetSession.Role.HOST
		main._gone_at = main._ticks_run
		main._station_chests = {Crafting.ANVIL: [chest]}
		main._aside_looked = -Main.ERRAND_LOOK_TICKS
		var counted: String = main._aside(true)
		check(counted.contains("은광석 1/" if alone_here else "은광석 0/"), "one in the chest, %s (%s)" % ["alone" if alone_here else "a session", counted])
	main.net.role = role
	main._station_chests = {}
	main.vow.take(&"remembers_iron", main._vow_world())
	check(Vow.number(&"remembers_iron", "iron", main.player.class_id()) > 0 and not str(alone.call()).contains("은광석"), "held to iron: none of it")
	main.vow.drop()
	main.world_progress().altar_tier = tier
	for x: int in on.size.x:
		ground.set_value(WorldData.Layer.PLACEABLE, on.position + Vector2i(x, 0), were[x])
	main._next_done = false
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	main._village_calls = calls
	main._circle_stands = stands
	main._aside_looked = -Main.ERRAND_LOOK_TICKS
	bag.slots = had


func _check_tier2_steps() -> void:
	var progress: WorldProgress = WorldProgress.new()
	var inv: Inventory = Inventory.new()
	check(Main.tier2_step(inv, progress, Config.MAP_SURFACE).is_empty(), "tier 0: the first hour's steps, not these")
	progress.raise_altar()
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE), PackedStringArray(["", NamesKo.next_enter2(Vector2i.ZERO)]), "tier 1 on the surface: in")
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE, Vector2i(-50, 3))[1], NamesKo.next_enter2(Vector2i(-50, 3)), "on the side it lies")
	check(NamesKo.next_enter2(Vector2i(-50, 3)).begins_with("서쪽 먼 곳") and NamesKo.next_enter2(Vector2i(8, 43)).begins_with("남쪽 먼 곳")
		and NamesKo.next_enter2(Vector2i(1, -5)).begins_with("북쪽 가까운 곳"), "wherever the altar was carried")
	check(NamesKo.next_enter2(Vector2i(-9, 9)).contains("타락한 던전") and NamesKo.NEXT_SAINT.contains("타락한 던전"), "by the name its way in shows")
	check_eq(Main.tier2_step(inv, progress, Config.MAP_DUNGEON2), PackedStringArray(["", NamesKo.NEXT_SAINT]), "in the second dungeon: the saint")
	check(Main.tier2_step(inv, progress, Config.MAP_DUNGEON).is_empty(), "the first dungeon: nothing (the saint is not there)")
	progress.boss2_defeated = true
	check(Main.tier2_step(inv, progress, Config.MAP_SURFACE).is_empty(), "the saint down, his relic not in this bag (another's): nothing")
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE, Vector2i.ZERO, false, true), PackedStringArray(["", NamesKo.NEXT_RELIC_STORED]), "his relic in a chest: take it out")
	inv.add(Config.SAINT_RELIC, 1)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		check_eq(Main.tier2_step(inv, progress, map), PackedStringArray(["", NamesKo.NEXT_RAISE2]), "his relic in the bag: raise (map %d)" % map)
	var no_bench: Array[StringName] = [Crafting.RELIC]
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE, Vector2i.ZERO, false, false, no_bench)[1], Main.station_step(Crafting.station_icon(Crafting.RELIC), inv, false),
		"no relic bench stands: how to make one")
	inv.add(Crafting.station_icon(Crafting.RELIC), 1)
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE, Vector2i.ZERO, false, false, no_bench)[1], NamesKo.next_place(Crafting.station_icon(Crafting.RELIC), false),
		"it is in the bag: put it down")
	inv.add(Crafting.ANVIL, 1)
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE, Vector2i.ZERO, false, false, no_bench)[1], NamesKo.next_place(Crafting.station_icon(Crafting.RELIC), false),
		"not the spare anvil beside it")
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == Crafting.ANVIL:
			inv.remove(i, 1)
	check_eq(Main.tier2_step(inv, progress, Config.MAP_SURFACE)[1], NamesKo.NEXT_RAISE2, "a spare one while another stands: raise")
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == Crafting.station_icon(Crafting.RELIC):
			inv.remove(i, 1)
	progress.altar_tier = Config.ALTAR_TIER_MAX
	check(Main.tier2_step(inv, progress, Config.MAP_SURFACE).is_empty(), "tier 2: over")


## night-6: the bag's way and distance from the respawn's feet, or the map it lies on.
func _check_bag_words() -> void:
	var feet: Vector2 = Arena.spawn_feet(Vector2i(40, 40))
	check_eq(Main.bag_words(feet, Config.MAP_SURFACE, Vector2i(6, 40)), NamesKo.bag_dropped(4, 34), "34 tiles west")
	check_eq(Main.bag_words(feet, Config.MAP_SURFACE, Vector2i(40, 30)), NamesKo.bag_dropped(6, 10), "10 tiles north")
	check_eq(Main.bag_words(feet, Config.MAP_SURFACE, Vector2i(48, 48)), NamesKo.bag_dropped(1, 11), "south-east")
	check_eq(Main.bag_words(feet, Config.MAP_SURFACE, Vector2i(40, 40)), NamesKo.bag_dropped(0, 0), "under the feet: right there")
	# The interact key may be a mouse button: its name takes the right particle.
	for row: Array in [["F", "F로"], ["E", "E로"], ["우클릭", "우클릭으로"], ["휠", "휠로"], ["십자왼", "십자왼으로"], ["마우스 8", "마우스 8로"], ["6", "6으로"], ["N", "N으로"], ["R", "R로"], ["Enter", "Enter로"]]:
		check_eq(NamesKo.with_key(str(row[0])), str(row[1]), "the particle after %s" % row[0])
	for row: Array in [["F", "F를"], ["R", "R을"], ["마우스 8", "마우스 8을"], ["마우스 9", "마우스 9를"], ["휠", "휠을"], ["", "를"]]:
		check_eq(NamesKo.josa(str(row[0]), "을", "를"), str(row[1]), "and the other after %s" % row[0])
	check(Main.bag_words(feet, Config.MAP_SURFACE, Vector2i(6, 40)).contains("서쪽 34칸"), "the words: %s" % Main.bag_words(feet, 0, Vector2i(6, 40)))
	check(Main.bag_words(feet, Config.MAP_DUNGEON, Vector2i(6, 40)).contains(NamesKo.BAG_MAPS[Config.MAP_DUNGEON]),
		"on the dungeon: the map, not a way across maps")


## Before the leader each class is to have its better weapon, unless it had one; what he went in without is what he is told of.
func _check_weapon_step(inv: Inventory, progress: WorldProgress) -> void:
	for c: String in Config.CLASSES:
		var first: Inventory = Inventory.new()
		first.add(Combat.class_weapon(c), 1)
		var want: StringName = Main.weapon_wanted(first, c)
		check(Gear.base(want) == Combat.class_weapon(c) and Gear.tier(want) == 1 and Shop.price_of(want) > 0 and station_makes(want), "%s: %s, from the anvil or the merchant" % [c, want])
		var line: String = Main.next_step(inv, true, progress, [] as Array[StringName], false, false, false, false, [] as Array[StringName],
			{} as Dictionary[StringName, Array], false, true, want)[1]
		check(line == NamesKo.next_weapon(want) and UiText.width(line) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "the line: %s" % line)
		first.seen[want] = true
		check_eq(Main.weapon_wanted(first, c), &"", "%s had one: none" % c)
	var silver: Inventory = Inventory.new()
	silver.add(&"sword_t2", 1)
	check_eq(Main.weapon_wanted(silver, "paladin"), &"", "a silver one does")
	check_eq(Main.weapon_wanted(silver, "archer"), &"bow_t1", "another class's does not")
	var bag: Inventory = Inventory.new()
	bag.add(&"potion_healing", Main.LEADER_POTIONS - 1)
	check_eq(Main.lacks(bag), &"potion_healing", "potions first")
	var asks: Main.Errand = Main.Errand.new()
	check_eq([Main.leader_step(bag, false, asks), asks.wants], [NamesKo.next_leader(), &"potion_healing"], "two potions: the line does not count them, the row under it speaks of them")
	check(not asks.ready, "and of no armour yet")
	check_eq([Main.leader_step(bag, true, asks), asks.wants], [NamesKo.next_leader(), &""], "in his room: no word of them")
	asks.up = false
	Main.leader_step(bag, true, asks)
	check(not asks.ready, "nor down there of an armour")
	asks.up = true
	bag.add(&"potion_healing", 1, ItemDB.Grade.FINE)
	check_eq([Main.leader_step(bag, false, asks), asks.wants], [NamesKo.next_leader(), &""], "three, of any grade: no word of them")
	check(asks.ready, "the armour then")
	bag.remove(bag.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"potion_healing" and s.grade == ItemDB.Grade.FINE), 1)
	check(Main.LEADER_POTIONS == 3 and Shop.price_of(&"potion_healing") > 0 and NamesKo.hold_out(&"potion_healing").contains("셋이면"), "as many as it says, and sold")
	bag.add(&"potion_healing", 1)
	check_eq(Main.lacks(bag), &"armor_t1", "then armour")
	bag.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
	check_eq(Main.lacks(bag), &"", "with both: nothing")
	_check_herbs(bag)


## A herbalist goes to the leader with what two of his mists take: the line, up where the herbs grow; and the word after a fall. `bag`: potions and armour.
func _check_herbs(bag: Inventory) -> void:
	var herb: StringName = Config.HERBALIST_MATERIAL_ITEM
	check(Main.LEADER_HERBS == Skills.signature_cost("herbalist") and Main.LEADER_HERBS * 2 < Config.GATHER_ON_GRASS[herb], "one mist, as the words say, and less than half of what a new world has")
	for c: String in Config.CLASSES:
		check_eq(Main.herbs_for(c), Main.LEADER_HERBS if c == "herbalist" else 0, "%s's herbs" % c)
	check_eq(Main.lacks(bag, Main.LEADER_HERBS), herb, "after a fall: the herbs before nothing")
	var e: Main.Errand = Main.Errand.new()
	var none: Inventory = Inventory.new()
	check_eq(Main.leader_step(none, false, e), NamesKo.next_leader(), "another class: the leader")
	e.herbs = Main.LEADER_HERBS
	bag.add(herb, Main.LEADER_HERBS - 1, ItemDB.Grade.FINE)
	check_eq([Main.leader_step(bag, false, e), e.wants, e.tells], [NamesKo.next_herbs(2, 3), &"", NamesKo.hint_herbs()], "two of any grade: one more")
	check_eq(Main.leader_step(bag, true, e), NamesKo.next_leader(), "in his room: no more of it")
	e.up = false
	check_eq(Main.leader_step(bag, false, e), NamesKo.next_leader(), "nor down where none grow")
	e.up = true
	e.tells = ""
	bag.add(herb, 1)
	check_eq([Main.leader_step(bag, false, e), e.tells], [NamesKo.next_leader(), ""], "three: the leader")
	check_eq(Main.lacks(bag, Main.LEADER_HERBS), &"", "and nothing lacks")
	# The potions come before the herbs: with fewer than three he is told of both under the leader's line.
	var poor: Inventory = Inventory.new()
	poor.add(&"potion_healing", Main.LEADER_POTIONS - 1)
	e.herbs_had = false
	check_eq([Main.leader_step(poor, false, e), e.wants, e.tells], [NamesKo.next_leader(), &"potion_healing", NamesKo.hint_herbs_too()], "two potions, no herbs: the leader, and a word of both")
	e.tells = ""
	poor.add(herb, Main.LEADER_HERBS)
	check_eq([Main.leader_step(poor, false, e), e.wants, e.tells], [NamesKo.next_leader(), &"potion_healing", ""], "the herbs in his bag: the potions alone")
	none.add(herb, Main.LEADER_HERBS + 1)
	check(Main.sells_for(none, null, Main.LEADER_HERBS) == Shop.pays_for(herb) and Main.sells_for(none) > Main.sells_for(none, null, Main.LEADER_HERBS), "short of money for a potion he is not told to sell them")
	check(NamesKo.next_herbs(2, 3).contains(NamesKo.skill(Skills.HEALING_MIST)), "the line names what takes them")
	check(Main.LEADER_HERBS == 3 and NamesKo.hint_herbs_too().contains("셋"), "as many as it says")
	for words: String in [NamesKo.next_herbs(2, 3), NamesKo.hint_herbs(), NamesKo.hint_herbs_too(), NamesKo.hold_out(herb)]:
		check(not words.contains("{") and UiText.width(words) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2, "'%s' fits (%d px)" % [words, UiText.width(words)])


static func station_makes(item: StringName) -> bool:
	return Crafting.recipes_for(Crafting.ANVIL).any(func(r: Crafting.Recipe) -> bool: return r.output == item)


## The new lines fit the 480 px view (the next step with its key and plate, the notes, the down and dead lines).
func _check_words_fit() -> void:
	var lines: PackedStringArray = [NamesKo.next_step(NamesKo.NEXT_STONES, 1, 2), NamesKo.next_step(NamesKo.NEXT_LOGS, 3, 4),
		NamesKo.next_step(NamesKo.NEXT_STONES_OPEN, 0, 2),
		NamesKo.NEXT_PLACE_BENCH, NamesKo.NEW_RECIPE % "작업대 · 괭이 · 물뿌리개", NamesKo.down_line(true), NamesKo.down_line(false), NamesKo.down_line(false, true),
		NamesKo.DEAD_BAG, NamesKo.DUSK_FIRST, NamesKo.DUSK_SAFE, NamesKo.DUSK_SAFE_BELOW, NamesKo.DARK_FIRST, NamesKo.rare_zone(), NamesKo.friend_down("herbalist"), NamesKo.friend_down("herbalist", true, true),
		NamesKo.bag_dropped(5, 120), NamesKo.bag_dropped(-1, 0, Config.MAP_DUNGEON2), NamesKo.DOWN % 30,
		NamesKo.plot_waits([&"inn", &"smithy", &"lamps1", &"mill", &"house_w", &"house_e", &"lamps2"] as Array[StringName]),
		NamesKo.plot_waits_for(&"smithy", &"bag", Vector2(-1, 1)), NamesKo.plot_waits_for(&"smithy", &"altar", Vector2(-1, 1)),
		NamesKo.DROPS_MOVED, NamesKo.plot_waits_for(&"smithy", &"wall", Vector2(-1, 1)), NamesKo.plot_waits_for(&"smithy", &"", Vector2(-1, 1)),
		NamesKo.road_out(Vector2(-1, 1)), NamesKo.next_enter2(Vector2i(-9, 9)), NamesKo.NEXT_SAINT, NamesKo.NEXT_RAISE2, NamesKo.RELIC_FELL]
	for text: String in lines:
		check(not text.contains("{") and UiText.width(text) <= VIEW.x - 8, "'%s' fits (%d px)" % [text, UiText.width(text)])
	# The next step's line at its widest leaves the corners' notes some room on a short note's row (playtest2 dungeon1-2: every step).
	for text: String in [NamesKo.next_step(NamesKo.NEXT_STONES, 10, 10), NamesKo.next_step(NamesKo.NEXT_STONES_OPEN, 10, 10),
			NamesKo.NEXT_STONES.format({"gate": "남서쪽", "have": 10, "need": 10}), NamesKo.NEXT_LOGS.format({"gate": "남서쪽", "have": 10, "need": 10}),
			NamesKo.NEXT_AXE, NamesKo.next_step(NamesKo.NEXT_LOGS, 10, 10), NamesKo.NEXT_BENCH, NamesKo.NEXT_PLACE_BENCH, NamesKo.NEXT_PLACE_BENCH_OPEN,
			NamesKo.next_step(NamesKo.NEXT_LOGS_OPEN, 10, 10), NamesKo.next_anvil(10, 10, true), NamesKo.NEXT_MAKE_ANVIL,
			NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"relic_bench", NamesKo.item(&"ore_copper"), 2, 2, NamesKo.ORE_ANYONE),
			NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"relic_bench", NamesKo.item(&"ore_iron"), 2, 2, NamesKo.ORE_IRON),
			NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"relic_bench", NamesKo.item(&"ore_copper"), 2, 2, NamesKo.ORE_SHOP),
			NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"relic_bench", NamesKo.item(&"ore_iron"), 2, 2, NamesKo.ORE_SHOP),
			NamesKo.next_anvil(10, 10, false, false),
			NamesKo.next_input(NamesKo.NEXT_INPUT, Crafting.ANVIL, NamesKo.stones(), 10, 10),
			NamesKo.next_input(NamesKo.NEXT_INPUT_SMELT, &"relic_bench", NamesKo.item(&"ingot_copper"), 2, 2),
			NamesKo.next_input(NamesKo.NEXT_INPUT_PLANKS, Crafting.ANVIL, "", 2, 2), NamesKo.next_place(&"relic_bench", true),
			NamesKo.next_place_bench_green(), NamesKo.next_place(&"relic_bench", true, true),
			NamesKo.next_place(&"relic_bench", false), NamesKo.NEXT_RELIC_LIES, NamesKo.NEXT_RELIC_LIES_FULL, NamesKo.NEXT_RELIC_STORED, NamesKo.next_enter2(Vector2i(-9, 9)), NamesKo.NEXT_SAINT,
			NamesKo.next_enter(Config.MAP_DUNGEON3, Vector2i(-90, 90)), NamesKo.next_demon(), NamesKo.NEXT_RAISE3,
			NamesKo.next_anvil(10, 10), NamesKo.next_leader(), NamesKo.next_leader("북서쪽"), NamesKo.next_leader("", "북서쪽"), NamesKo.next_anvil(10, 10, true, true, "북서쪽"), NamesKo.NEXT_RELIC_BENCH, NamesKo.NEXT_RAISE]:
		check(not text.contains("{") and UiText.width(text) + 2 * Hud.NEXT_STEP_PAD <= VIEW.x / 2,
			"the next step '%s' stays in the middle half (%d px)" % [text, UiText.width(text)])


## Down there the miner's line says on which side of him the iron nearest to the stairs lies, till it is mined; then the next.
func _check_iron_way(main: Main) -> void:
	var p: Player = main.player
	var stood: Vector2 = p.sim_position
	var d: WorldData = p.data
	var dist: Dictionary[Vector2i, int] = Arena.arrival_distances(d)
	var steps: Callable = func(c: Vector2i) -> int:
		var least: int = 1 << 20
		for off: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, 2)] as Array[Vector2i]:
			var far: int = dist.get(c + off, 1 << 20)
			least = mini(least, far)
		return least
	var first: Vector2i = Mining.nearest(d, Walls.ORE_IRON)
	var all: Array[Vector2i] = Walls.ore_cells(d).filter(func(c: Vector2i) -> bool: return Walls.ore_at(d, c) == Walls.ORE_IRON and Walls.hardness(d, c) <= Config.HARDNESS_CAP_MINER)
	var fewest: int = 1 << 20
	for c: Vector2i in all:
		var n: int = steps.call(c)
		fewest = mini(fewest, n)
	var of_first: int = steps.call(first)
	check(all.has(first) and of_first == fewest, "the nearest iron, %d steps from the stairs (the fewest %d)" % [of_first, fewest])
	var tile: Vector2 = (Vector2(first) + Vector2(0.5, 0.5)) * Config.TILE
	for row: Array in [[Vector2(20, 0), "서쪽"], [Vector2(20, 9), "서쪽"], [Vector2(20, 20), "북서쪽"], [Vector2(0, -9), "남쪽"]]:
		var off: Vector2 = row[0]
		var side: String = row[1]
		p.sim_position = tile + off * Config.TILE
		check_eq(Main.station_step(Crafting.ANVIL, Inventory.new(), true, {}, true, main._errand()), NamesKo.next_anvil(0, 2, true, true, side), "the iron from %s" % off)
	check(not Main.station_step(Crafting.ANVIL, Inventory.new(), false, {}, true, main._errand()).contains("쪽"), "to who cannot mine it: no side")
	d.set_value(WorldData.Layer.ORE, first, Walls.ORE_NONE)
	var next: Vector2i = Mining.nearest(d, Walls.ORE_IRON)
	check(next != first and next != Walls.NO_CELL, "that one mined: another")
	p.sim_position = (Vector2(first + next) / 2.0 + Vector2(0.5, 0.5)) * Config.TILE  # between the two: they lie on opposite sides
	check_eq(main._way_to_iron(), NamesKo.side(Procession.compass(Vector2(next - first))), "and the line goes over to it")
	d.set_value(WorldData.Layer.ORE, first, Walls.ORE_IRON)
	p.sim_position = stood


## Into the leader's room: the line is the leader's. A fall there (seconds after it too) is spoken of, up again on the surface, of each thing once.
func _check_leader_met(main: Main) -> void:
	var p: Player = main.player
	var stood: Vector2 = p.sim_position
	var room: BossRoom.Layout = main.boss_fight().room
	clear_notes(main)
	# Till he has been in the room the line says on which side it lies, and no more; near an edge between two sides it keeps to the one it told.
	var home: Vector2 = room.home_feet()
	var met: bool = main._leader_met
	main._leader_met = true  # or the line speaks of a weapon first
	main._leader_seen = false
	main._leader_side = -1
	for row: Array in [[Vector2(30, 0), "서쪽"], [Vector2(30, 14), "서쪽"], [Vector2(30, 20), "북서쪽"], [Vector2(30, 14), "북서쪽"], [Vector2(0, 20), "북쪽"]]:
		var off: Vector2 = row[0]
		var side: String = row[1]
		p.sim_position = home + off * Config.TILE
		main._update_next_step()
		check_eq(main.hud.next_step[1], NamesKo.next_leader("", side), "the room from %s" % off)
	check(main.hud.next_step[1].begins_with("북쪽 깊은 곳"), "as words: %s" % main.hud.next_step[1])
	p.sim_position = home + Vector2(13, 0) * Config.TILE  # its corner on his screen, he not in it
	main._update_next_step()
	check(not room.holds(p.sim_position) and main.hud.next_step[1] == NamesKo.next_leader("", "서쪽"), "before its door: still told")
	p.sim_position = Arena.spawn_feet(room.doors[0])
	main._update_next_step()
	var wall: float = room.floor_px().end.x  # the room's own east side
	for row: Array in [[Main.SIDE_AGAIN - 1, ""], [Main.SIDE_AGAIN + 1, "서쪽"], [Main.SIDE_AGAIN - 1, "서쪽"]]:
		var off: int = row[0]
		var side: String = row[1]
		p.sim_position = Vector2(wall + off * Config.TILE, home.y)
		main._update_next_step()
		check_eq(main.hud.next_step[1], NamesKo.next_leader("", side), "been in its door, %d tiles off it: not told close by, told again farther off" % off)
	main._leader_met = false
	var until: int = main._leader_until
	p.sim_position = room.floor_px().get_center()
	main._watch_leader()
	check(not main._leader_met and main._leader_until == until, "by him while he sleeps: he has not met him")
	main._leader_met = met
	var sim: BossSim = main.boss_fight().sim
	check_eq(sim.state, BossSim.State.SLEEP, "asleep so far")
	sim.state = BossSim.State.CHASE
	main._watch_leader()
	check(main._leader_met, "in his room with him up: met")
	main._update_next_step()
	check_eq(main.hud.next_step, PackedStringArray(["", NamesKo.next_leader()]), "in his room: the leader")
	check_eq(main.hud.next_hint, "", "no word of potions")
	p.sim_position = stood
	main._ticks_run += Main.LEADER_FALL_TICKS + 1
	main._update_next_step()
	check_eq(main.hud.next_step, PackedStringArray(["", NamesKo.next_leader("", main._way_to_leader())]), "away from it: counted again")
	main._ticks_run -= Main.LEADER_FALL_TICKS + 1
	main._watch_leader()
	p.vitals.life = Vitals.Life.DOWN
	main._watch_leader()
	p.vitals.life = Vitals.Life.ALIVE
	main._watch_leader()
	check(main.hud._note_texts.is_empty(), "down there: nothing yet")
	var map: int = main.current_map
	main.current_map = Config.MAP_SURFACE
	p.inventory.add(&"potion_healing", Main.LEADER_POTIONS)
	main._watch_leader()
	check_eq(main.hud._note_texts, PackedStringArray([NamesKo.hold_out(&"potion_healing")]), "up again: what he went in without")
	for lack: Array in [[&"potion_healing", ""], [&"armor_t1", NamesKo.hold_out(Main.LACK_DODGE)], [&"armor_t1", NamesKo.LACKS_ARMOR], [&"armor_t1", ""], [&"", ""]]:
		var had: int = main.hud._note_texts.size()
		main._leader_lack = lack[0]
		main._leader_fell = true
		main._watch_leader()
		var said: String = main.hud._note_texts[0] if main.hud._note_texts.size() > had else ""
		check_eq(said, lack[1], "each once ('%s'), to get out of the signs before any armour" % lack[0])
	clear_notes(main)
	main._leader_told.clear()
	main.first_dodge.knows = true
	main._leader_lack = &""
	main._leader_fell = true
	main._watch_leader()
	check(main.hud._note_texts.is_empty(), "who got out of one is not told to")
	main.first_dodge = FirstDodge.new()
	clear_notes(main)
	for i: int in p.inventory.size():
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == &"potion_healing":
			p.inventory.slots[i] = null
	main.current_map = map
	sim.state = BossSim.State.SLEEP


## A sign of the leader's under him: a word over his own head while it lies there, again with the next one, till he dashes out of one or has seen it a while.
func _check_first_dodge(main: Main) -> void:
	var p: Player = main.player
	var stood: Vector2 = p.sim_position
	var map: int = main.current_map
	var f: BossFight = main.boss_fight()
	var b: BossSim = f.sim
	var was: Array = [b.state, b.state_ticks, b.attack, b.pos, b.phase]
	main.current_map = Config.MAP_DUNGEON
	var here: Vector2 = f.room.floor_px().get_center()
	var under: Vector2 = here + Vector2(0, 24)
	var beside: Vector2 = here + Vector2(0, -90)
	b.pos = here
	for attack: int in BossSim.LEADER_ATTACKS:
		var kind: String = BossSim.ATTACK_NAMES[attack]
		main.first_dodge = FirstDodge.new()
		p.sim_position = under
		main._watch_leader()
		check(not _word_over(p), "%s: nothing yet, no word" % kind)
		f.begin_attack(attack, p, [p])
		p.sim_position = beside
		main._watch_leader()
		check(not _word_over(p), "%s: beside it, no word" % kind)
		p.sim_position = under
		main._watch_leader()
		check(_word_over(p) and p.head_name.text == NamesKo.get_out() and not p.head_name.text.contains("{"), "%s: under it, the word" % kind)
		p.sim_position = beside
		main._watch_leader()
		check(not _word_over(p) and not main.first_dodge.knows, "%s: walked out of it, the word goes, but he may not know how" % kind)
		p.sim_position = under
		main._watch_leader()
		check(_word_over(p), "%s: under one again, again" % kind)
		b.state = BossSim.State.CHASE
		f.circles.clear()
		p.sim_position = beside
		main._watch_leader()
		check(_word_over(p), "%s: it landed on him, it stays" % kind)
		for i: int in FirstDodge.SHOWN_TICKS:
			main._watch_leader()
		p.sim_position = under
		f.begin_attack(attack, p, [p])
		main._watch_leader()
		check(not _word_over(p), "%s: seen for a while, no more" % kind)
		p.vitals.dash_ticks = Config.DASH_TICKS
		main._watch_leader()
		check(main.first_dodge.knows, "%s: a dash later on counts too" % kind)
		p.vitals.dash_ticks = 0
		main.first_dodge = FirstDodge.new()
		main._watch_leader()
		p.vitals.dash_ticks = Config.DASH_TICKS
		main._watch_leader()
		p.vitals.dash_ticks = 0
		main._watch_leader()
		check(main.first_dodge.knows and not _word_over(p), "%s: he dashed, he knows" % kind)
		f.circles.clear()
		b.state = BossSim.State.CHASE
	check(UiText.width(NamesKo.hold_out(Main.LACK_DODGE)) <= VIEW.x - 8, "the note fits")
	b.state = was[0]
	b.state_ticks = was[1]
	b.attack = was[2]
	b.pos = was[3]
	b.phase = was[4]
	p.sim_position = stood
	main.first_dodge = FirstDodge.new()
	main._watch_leader()
	main.current_map = map


## The saint's slam or beam under him: the same word, to who got out of the leader's signs too, only while it lies there, till a dash has taken him out of one.
func _check_first_slam(main: Main) -> void:
	var p: Player = main.player
	var stood: Vector2 = p.sim_position
	var map: int = main.current_map
	var had: Arena = main.arenas.get(Config.MAP_DUNGEON2)
	var a: Arena = preload("res://tests/test_boss2.gd").saint_on()
	var f: BossFight = a.boss
	main.arenas[Config.MAP_DUNGEON2] = a
	main.current_map = Config.MAP_DUNGEON2
	main.first_dodge.knows = true
	f.wake([p] as Array[Player])
	var under: Vector2 = f.sim.pos + Vector2(24, 0)
	var beside: Vector2 = f.sim.pos + Vector2(70, 40)
	for attack: int in [BossSim.Attack.SLAM, BossSim.Attack.CROSS] as Array[int]:
		var kind: String = BossSim.ATTACK_NAMES[attack]
		main.first_slam = FirstDodge.new(true)
		p.sim_position = under
		main._watch_leader()
		check(not _word_over(p), "%s: nothing yet, no word" % kind)
		f.sim.crosses = 0
		f.begin_attack(attack, p, [p] as Array[Player])
		p.sim_position = beside
		main._watch_leader()
		check(not _word_over(p), "%s: beside it, no word" % kind)
		p.sim_position = under
		main._watch_leader()
		check(_word_over(p) and p.head_name.text == NamesKo.get_out(), "%s: under it, the word" % kind)
		p.sim_position = beside
		main._watch_leader()
		check(not _word_over(p) and not main.first_slam.knows, "%s: walked out of it: he may not know how" % kind)
		p.sim_position = under
		p.vitals.dash_ticks = 2
		main._watch_leader()
		check(_word_over(p) and not main.first_slam.knows, "%s: a dash that leaves him in it teaches nothing" % kind)
		p.vitals.dash_ticks = 0
		p.sim_position = beside
		main._watch_leader()
		check(main.first_slam.knows and not _word_over(p), "%s: out of it by a dash: he knows" % kind)
		p.sim_position = under
		main._watch_leader()
		check(not _word_over(p), "%s: and is not told again" % kind)
		main.first_slam = FirstDodge.new(true)
		main._watch_leader()
		f.sim.state = BossSim.State.CHASE
		f.beams.clear()
		main._watch_leader()
		check(not _word_over(p), "%s: it has struck: the word goes with it" % kind)
		f.begin_attack(attack, p, [p] as Array[Player])
		for i: int in FirstDodge.SHOWN_TICKS:
			main._watch_leader()
		check(not _word_over(p), "%s: seen for a while, no more" % kind)
		f.sim.state = BossSim.State.CHASE
		f.beams.clear()
	main.first_slam = FirstDodge.new(true)
	f.begin_attack(BossSim.Attack.SCATTER, p, [p] as Array[Player])
	f.circles[0].pos = under
	main._watch_leader()
	check(not _word_over(p), "what falls here and there: no word")
	f.circles.clear()
	f.sim.state = BossSim.State.CHASE
	main.world_progress().boss2_defeated = true
	f.begin_attack(BossSim.Attack.SLAM, p, [p] as Array[Player])
	main._watch_leader()
	check(not _word_over(p), "it has fallen once: who calls it back knows")
	main.world_progress().boss2_defeated = false
	p.sim_position = stood
	main.first_slam = FirstDodge.new(true)
	main.first_dodge = FirstDodge.new()
	if had != null:
		main.arenas[Config.MAP_DUNGEON2] = had
	else:
		main.arenas.erase(Config.MAP_DUNGEON2)
	main.current_map = map
	main._watch_leader()


## What a friend calls down on him the first time is said to do him no harm (FriendSkill); not his own, not where a foe's sign lies too.
func _check_friend_skill(main: Main) -> void:
	var p: Player = main.player
	var stood: Vector2 = p.sim_position
	var map: int = main.current_map
	main.current_map = Config.MAP_DUNGEON
	var a: Arena = main.arena_here()
	var keep: Array = [a.strikes, a.casts.list, a.bombs]
	var friend: Player = Player.new()
	add_node(friend)
	var him: int = friend.get_instance_id()
	var here: Vector2 = main.boss_fight().room.floor_px().get_center()
	p.sim_position = here
	var clear: Callable = func() -> void:
		a.strikes = [] as Array[Arena.Strike]
		a.casts.list = [] as Array[ChoiceCasts.Cast]
		a.bombs = [] as Array[Arena.Flask]
		main.friend_skill = FriendSkill.new()
		main._watch_leader()
	clear.call()
	check(not _says_friend(main), "nothing comes down: no word")
	a.add_strike(Arena.StrikeKind.ROCKS, here, 28.0, 45, 10, 0, p.get_instance_id())
	check(not _says_friend(main), "his own rocks: no word")
	a.add_strike(Arena.StrikeKind.ROCKS, here + Vector2(60, 0), 28.0, 45, 10, 0, him)
	check(not _says_friend(main), "a friend's beside him: no word")
	a.add_strike(Arena.StrikeKind.ARROWS, here + Vector2(20, 0), 28.0, 45, 10, 0, him)
	check(_says_friend(main), "a friend's on him: the word")
	a.strikes.clear()
	p.sim_position = here + Vector2(0, 60)
	check(_says_friend(main), "it landed, he went: it stays to be read")
	for i: int in FriendSkill.SHOWN_TICKS:
		main._watch_leader()
	check(not _word_over(p), "till it was there for a while")
	p.sim_position = here
	a.add_strike(Arena.StrikeKind.ARROWS, here, 28.0, 45, 10, 0, him)
	check(not _says_friend(main), "once is enough")
	for class_id: String in Config.CHOICE_SKILLS:
		for id: StringName in Config.CHOICE_SKILLS[class_id]:
			clear.call()
			friend.sim_position = here
			var c: ChoiceCasts.Cast = ChoiceCasts.Cast.new()
			c.skill = id
			c.owner_id = him
			c.from = here
			c.dir = Vector2.RIGHT if ChoiceCasts.runs(id) else Vector2.ZERO
			c.spots = [here]
			ChoiceCasts._measure(c)
			a.casts.list.append(c)
			check_eq(_says_friend(main), id != Skills.BULWARK, "%s of a friend's: the word, but for the shelter" % id)
			main.friend_skill = FriendSkill.new()
			c.done = c.spots.size()
			check(not _says_friend(main), "%s: it has come down before he came" % id)
	clear.call()
	a.add_strike(Arena.StrikeKind.ROCKS, here, 28.0, 45, 10, 0, him)
	check(_says_friend(main), "the word again")
	var bomb: Arena.Flask = Arena.Flask.new()
	bomb.origin = here + Vector2(80, 0)
	bomb.target = here
	a.bombs.append(bomb)
	check(not _says_friend(main), "a foe's fire comes there too: hushed")
	a.bombs.clear()
	check(_says_friend(main), "and back when it is gone")
	main.first_dodge.shown = false
	p.vitals.hp = 0
	p.vitals.life = Vitals.Life.DEAD
	check(not _says_friend(main), "nobody to tell")
	p.vitals.life = Vitals.Life.ALIVE
	p.vitals.hp = Config.PLAYER_HP_MAX
	check(UiText.width(NamesKo.FRIEND_SKILL) <= VIEW.x / 2, "it fits over a head")
	clear.call()
	a.strikes = keep[0]
	a.casts.list = keep[1]
	a.bombs = keep[2]
	friend.queue_free()
	p.sim_position = stood
	main.current_map = map
	main._watch_leader()


static func _says_friend(main: Main) -> bool:
	main._watch_leader()
	return _word_over(main.player) and main.player.head_name.text == NamesKo.FRIEND_SKILL


static func _word_over(p: Player) -> bool:
	return p.head_name != null and p.head_name.visible


# --- main.tscn ---------------------------------------------------------------------------------------------------------------------

## His weapon is broken and he has no other: the row says so before what it else would, with what the repair takes.
func _check_mend_row() -> void:
	var none: Dictionary[StringName, Array] = {}
	for c: String in Config.CLASSES:
		for t: int in [1, 2, 3]:
			var id: StringName = StringName("%s_t%d" % [Combat.class_weapon(c), t])
			var r: Crafting.Recipe = Crafting.recipes()[Crafting.recipes().find_custom(func(o: Crafting.Recipe) -> bool: return o.repair == id)]
			var inv: Inventory = Inventory.new()
			inv.add(Combat.class_weapon(c), 1)
			check_eq(Main.mend_way(inv, c, none, true), "", "%s: the first one never breaks" % c)
			var piece: ItemStack = ItemStack.new(Element.variant(id, "earth") if t < 3 else id, 1, 0)
			inv.slots[5] = piece
			piece.durability = 1
			check_eq(Main.mend_way(inv, c, none, true), "", "%s: nor worn to the last" % id)
			piece.durability = 0
			var short: String = Main.mend_way(inv, c, none, true)
			check(short.begins_with("부서진 %s 고치기 · " % NamesKo.item(id)) and short.ends_with(" 0/%d" % r.inputs[0].count), "%s: broken, and no bar (%s)" % [id, short])
			var built: String = Main.mend_way(inv, c, none, false)
			check(built.ends_with("모루를 만들어 고치기"), "no anvil: %s" % built)
			var chest: Array[WorldData.Chest] = [box([ItemStack.new(r.inputs[0].item, r.inputs[0].count, 0)])]
			inv.note_seen(r.inputs[0].item)
			check(Main.mend_way(inv, c, {Crafting.ANVIL: [chest]}, true).ends_with("부서졌습니다 · 모루에서 고치기"), "what lies by the anvil counts")
			inv.add(r.inputs[0].item, r.inputs[0].count)
			var says: String = Main.mend_way(inv, c, none, true)
			check(says.ends_with("부서졌습니다 · 모루에서 고치기"), "enough for it: %s" % says)
			for text: String in [short, built, says]:
				check(not text.contains("{") and UiText.width(text) <= 240, "'%s' fits (%d px)" % [text, UiText.width(text)])
			inv.slots[6] = ItemStack.new(StringName("%s_t1" % Combat.class_weapon(c)), 1, 0)
			check_eq(Main.mend_way(inv, c, none, true), "", "%s: a whole one in the bag to go on with" % id)
			inv.slots[6] = null
			check_eq(Main.mend_way(inv, c, none, true, &"remembers_iron").is_empty(), t >= 2, "%s: not one his vow forbids" % id)
	var other: Inventory = Inventory.new()
	other.add(&"bow_t1", 1)
	other.slots[0].durability = 0
	check_eq(Main.mend_way(other, "paladin", none, true), "", "another class's: not his to fight with")


## In the game: under the line in the place of what stood there, and alone once the line is over; mended, all as it was.
func _check_mend_told(main: Main) -> void:
	var bag: Inventory = main.player.inventory
	var had: Array[ItemStack] = _copied(bag)
	main._next_done = false
	main._update_next_step()
	check(main.hud.next_step.size() == 2, "setup: a line stands")
	var was: PackedStringArray = [main.hud.next_step[1] if main.hud.next_step.size() == 2 else "", main.hud.next_hint]
	var id: StringName = StringName("%s_t1" % Combat.class_weapon(main.player.class_id()))
	bag.slots[6] = ItemStack.new(id, 1, 0)
	bag.slots[6].durability = 0
	var standing: Array[StringName] = main._standing.duplicate()
	for done: bool in [false, true]:
		main._next_done = done
		main._update_next_step()
		var row: String = main.hud.next_hint if not main._next_done else main.hud.next_step[1]
		check(row.contains("부서"), "%s: %s / %s" % ["alone" if done else "under the line", main.hud.next_step, main.hud.next_hint])
	main._next_done = false
	main._standing.assign(standing)
	bag.slots = had
	main._update_next_step()
	check_eq(PackedStringArray([main.hud.next_step[1] if main.hud.next_step.size() == 2 else "", main.hud.next_hint]), was, "mended: as it was")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	for id: int in main.arenas:
		main.arenas[id].spawning = false
	var p: Player = main.player
	check_eq(p.inventory.selected, Config.START_WEAPON_SLOT, "offline: the new player holds its weapon")
	await _check_next_step_line(main)
	_check_mend_told(main)
	_check_recipe_note(main)
	_check_turn_hint(main)
	_check_down_words(main)
	_check_death_words(main)
	_check_evening(main)
	_check_rain(main)
	_check_dark(main)
	_check_zone(main)
	_check_friend_down(main)
	_check_friends_away(main)
	_check_shot_marks(main)
	_check_session_friend(main)


static func shown(main: Main) -> PackedStringArray:
	return main.hud._note_texts


## In the game: the row follows the money; the dungeon's side, off the screen alone; iron that fell with him is looked for in his bag till it is taken.
func _check_live_hint(main: Main) -> void:
	var hud: Hud = main.hud
	var p: Player = main.player
	var bag: Inventory = p.inventory
	var shop: Shop = main.world_shop()
	var stood: Vector2 = p.sim_position
	check(shop != null, "setup: a merchant")
	var had: Array[ItemStack] = _copied(bag)
	bag.add(ItemDB.MONEY, 12)
	PM.step_main(main, 1)
	check_eq(hud.next_hint, NamesKo.HINT_BUY.format({"price": 10, "money": 12}), "iron, and the money for it")
	var w: int = hud._next_step_width()
	check(hud.next_step_rows() == 2 and hud.pin_at(w).y >= hud.next_step_at(w).y + 2 * UiText.LINE, "the pinned recipe under both rows")
	var way_in: Vector2 = Vector2(SurfaceGen.entrance_rect(main.world.data).get_center()) * Config.TILE
	for row: Array in [[Vector2(20, 0), "서쪽"], [Vector2(-20, 0), "동쪽"], [Vector2(0, 20), "북쪽"], [Vector2(0, -8), "남쪽"], [Vector2(0, 10), ""], [Vector2(12, -4), ""]]:
		var off: Vector2 = row[0]
		p.sim_position = way_in + off * Config.TILE
		check_eq(main._way_down(), row[1], "the way in from %s" % off)
	p.sim_position = stood
	# He dies with two, one of which goes with the bag he drops, and the merchant has none.
	var ground: WorldData = main.world.data
	bag.add(&"ore_iron", 2)
	PM.step_main(main, 1)
	shop.stock[&"ore_iron"] = 0
	ground.chests.clear()
	p.take_hit(Config.PLAYER_HP_MAX * 2)
	tick_player(main, p, Config.GIVE_UP_HOLD_TICKS, true)
	var spot: Vector2i = main._bag_cell
	main._update_next_step()  # dead: what he held before is still in mind
	tick_player(main, p, Config.RESPAWN_TICKS)
	check(p.vitals.alive() and bag.count_of(&"ore_iron") == 1 and main._bag_map == -1, "setup: up again, one of the two gone")
	PM.step_main(main, Main.STATIONS_LOOK_TICKS)
	var there: Callable = func() -> String:
		return NamesKo.HINT_FELL.format({"where": Main.bag_place(p.sim_position, Config.MAP_SURFACE, Config.MAP_SURFACE, spot)})
	check_eq([hud.next_step[1], hud.next_hint], [NamesKo.next_anvil(1, 2, false, false), there.call()], "sold out: the bag")
	# In a session the respawn is seen by his life alone (_watch_respawn); a loaded character's bag is asked about once.
	var forget: Callable = func() -> void:
		main._fell_ores = []
		main._fell_map = -1
		main._bag_map = Config.MAP_SURFACE
		main._bag_cell = spot
		main._update_next_step()
	forget.call()
	check(not hud.next_hint.contains("가방에"), "setup: forgotten (%s)" % hud.next_hint)
	main._ores_held[&"ore_iron"] = 2
	main._life_seen = Vitals.Life.DEAD
	main._watch_respawn()
	main._update_next_step()
	check_eq([main._fell_ores, hud.next_hint], [[&"ore_iron"] as Array[StringName], there.call()], "in a session: the bag")
	forget.call()
	main._bag_note_due = true
	main._note_loaded_bag()
	main._update_next_step()
	check_eq(hud.next_hint, there.call(), "loaded with a bag lying there")
	for id: int in ground.drops.keys():
		if ground.drops[id].pos / Config.TILE == spot:
			ground.drops.erase(id)
	ground.put_placeable(Rect2i(spot, Vector2i.ONE), WorldData.PLACEABLE_NONE)
	PM.step_main(main, Main.ERRAND_LOOK_TICKS + 1)
	check(main._fell_ores.is_empty() and not hud.next_hint.contains("가방에"), "taken: no more word of it (%s, %s)" % [hud.next_step, hud.next_hint])
	bag.slots = had
	had = _copied(bag)
	_check_sent_down(main)
	# A guest sees only his own map: of a bag in the dungeon he believes what he knew, and down there he does not hear of the merchant's stock.
	main._fell_map = Config.MAP_DUNGEON
	main._fell_ores = [&"ore_iron"]
	check(main._fell_with(&"ore_iron", true) and not main._fell_with(&"ore_iron", false), "a guest up here: still there; alone: seen to be gone")
	main.net.role = NetSession.Role.CLIENT
	main._fell_ores = [&"ore_iron"]
	var told: Main.Errand = main._errand()
	check(told.fell.has(&"ore_iron"), "a guest's errand has the bag down there")
	check(told.shop == shop and not told.way.is_empty() == not main._way_down().is_empty(), "his merchant and his way")
	main.net.role = NetSession.Role.OFFLINE
	main._fell_ores = []
	shop.refill()
	# What the merchant still pays for logs today, when that is less than a tree's.
	var short: Main.Errand = Main.Errand.new()
	short.shop = shop
	short.ask(&"ore_iron", false)
	for i: int in bag.size():
		if bag.stack_at(i) != null and (bag.stack_at(i).id == &"log" or bag.stack_at(i).def().kind == ItemDB.Kind.GATHERABLE):
			bag.slots[i] = null
	var day: WorldProgress = main.sale_day()
	var spent: Dictionary[StringName, int] = day.bought.duplicate()
	day.bought[Shop.lane_of(&"log")] = Shop.day_money(day) - 2
	main._worth_looked = -Main.ERRAND_LOOK_TICKS
	bag.add(Forest.AXE, 1)
	check(main._errand_hint(short).contains(NamesKo.HOW_TREE.format({"n": 2})), "two of a tree's eight: %s" % short.hint())
	day.bought = spent
	bag.slots = had
	PM.step_main(main, 1)


static func _copied(bag: Inventory) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	out.assign(bag.slots.map(func(s: ItemStack) -> ItemStack: return s.copy() if s != null else null))
	return out


## The leader's relic in the bag of one who never made a station: those that stand here, whoever put them down, are not to be made again.
func _check_others_stations(main: Main) -> void:
	var bag: Inventory = main.player.inventory
	var had: Array[ItemStack] = _copied(bag)
	var seen: Dictionary = bag.seen.duplicate()
	var met: Array[StringName] = main._next_met.duplicate()
	var bench_at: Vector2i = Vector2i(6, 2)
	bag.clear()
	bag.seen.clear()
	main._next_met.clear()
	main.world.data.set_value(WorldData.Layer.PLACEABLE, bench_at, WorldData.PLACEABLE_WORKBENCH)
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	PM.step_main(main, 1)
	check(main._standing.has(Crafting.WORKBENCH) and main._standing.has(Crafting.ANVIL) and main._next_met.is_empty(), "setup: both stand, and a newcomer is told of the first things (%s)" % main.hud.next_step)
	bag.add(Config.BOSS_RELIC, 1)
	PM.step_main(main, 1)
	check(main.hud.next_step.size() == 2 and main.hud.next_step[1].contains(NamesKo.item(&"relic_bench")), "with the relic: on to the relic bench (%s)" % main.hud.next_step)
	main.world.data.set_value(WorldData.Layer.PLACEABLE, bench_at, WorldData.PLACEABLE_NONE)
	bag.clear()
	for i: int in had.size():
		bag.slots[i] = had[i]
	bag.seen.assign(seen)
	main._next_met.assign(met)
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	PM.step_main(main, 1)


## The merchant's iron is out: when it comes back, as a host knows and a guest does not; with his weapon got, the leader, and down there he is not called
## back, a guest neither, whose merchant is as he left him.
func _check_sent_down(main: Main) -> void:
	var hud: Hud = main.hud
	var p: Player = main.player
	var bag: Inventory = p.inventory
	var shop: Shop = main.world_shop()
	var progress: WorldProgress = WorldProgress.of(main.world.data)
	var weapon: StringName = Main.weapon_wanted(bag, p.class_id())
	var line: Callable = func(role: NetSession.Role = NetSession.Role.OFFLINE) -> Array:
		main.net.role = role
		main._update_next_step()
		main.net.role = NetSession.Role.OFFLINE
		return [hud.next_step[1], hud.next_hint]
	var had: Array[ItemStack] = _copied(bag)
	for id: StringName in [Config.MINED_ROCK_ITEM, &"planks"] as Array[StringName]:
		bag.add(id, Main.station_input(Crafting.ANVIL, id).count)
	bag.add(&"potion_healing", Main.LEADER_POTIONS)
	var anvil: String = NamesKo.next_anvil(0, 2, false, false)
	var minutes: String = NamesKo.hint_back_in(ceili(shop.back_in(main.world_collection()) / 3600.0))
	check(not weapon.is_empty() and Shop.offer_of(weapon) != null and shop.left_of(&"ore_iron") == 0 and minutes.contains("분 뒤"), "setup: iron out, his weapon sold (%s)" % minutes)
	check_eq(line.call()[0], NamesKo.next_weapon(weapon, true), "the weapon first")
	shop.stock[weapon] = 0
	check_eq([line.call(), line.call(NetSession.Role.HOST), line.call(NetSession.Role.CLIENT)], [[anvil, minutes], [anvil, minutes], [anvil, NamesKo.hint_back_in(-1)]],
		"that out too: alone and as a host in so many minutes, a guest not when")
	bag.seen[weapon] = true
	var leader: String = NamesKo.next_leader(main._way_down())
	check_eq([line.call()[0], main._sent_down], [leader, true], "his weapon had: the leader")
	_check_why(main, line)
	var met: bool = main._leader_met
	_check_both_told(main, line)
	main._leader_met = true  # the row's other words alone
	_check_aside(main, line)
	main._leader_met = met
	check(main.travel(Config.MAP_DUNGEON), "setup: down")
	leader = NamesKo.next_leader("", main._way_to_leader())
	var guests: String = NamesKo.next_leader()  # no fight here in this session made of a role alone: no side
	check_eq([line.call()[0], line.call(NetSession.Role.CLIENT)[0]], [leader, guests], "down there")
	main._sent_down = false
	check_eq(line.call(NetSession.Role.CLIENT)[0], guests, "a guest who was not sent: the merchant as he left him")
	shop.stock[&"ore_iron"] = 3
	check_eq([line.call(NetSession.Role.CLIENT)[0], line.call()[0]], [guests, leader], "the iron comes back while they are there: him still")
	progress.boss_defeated = true
	check_eq(line.call()[0], anvil, "he is dead: the anvil")
	progress.boss_defeated = false
	check(main.travel(Config.MAP_SURFACE), "setup: up")
	main._sent_down = true
	check_eq(line.call()[0], anvil, "up again, and iron to be had: the anvil")
	shop.stock[&"ore_iron"] = 0
	progress.boss_defeated = true
	check_eq(line.call(), [anvil, minutes], "he is dead and the iron out: when it is back")
	progress.boss_defeated = false
	bag.seen.erase(weapon)
	bag.slots = had


## A herbalist up there with the leader's line, short of potions and of herbs: the row says the one and then the other, a guest's as well; the potions had, the
## line is the herbs'.
func _check_why(main: Main, line: Callable) -> void:
	var bag: Inventory = main.player.inventory
	var ran: int = main._ticks_run
	var met: bool = main._leader_met
	main._leader_met = false
	var turns: Callable = func(n: int) -> Array:
		var out: Array = []
		for turn: int in n:
			main._ticks_run = turn * Main.HINT_TURN_TICKS
			out.append(str(line.call()[1]).left(6))
		return out
	var why: String = NamesKo.HINT_WHY_LEADER
	check_eq(turns.call(3), [why.left(6), why.left(6), why.left(6)], "nothing else to say: what he is to be beaten for")
	_without(bag, [&"potion_healing"])
	main._ticks_run = 0
	var stood: Vector2 = main.player.sim_position
	var way_in: Vector2 = Vector2(SurfaceGen.entrance_rect(main.player.data).get_center()) * Config.TILE
	main.player.sim_position = way_in + Vector2(0.0, 20.0) * Config.TILE  # the way in is not on his screen
	var said: Array = line.call()
	check_eq([said[1], main.hud.next_hint_other.left(6)], [why, "물약은 셋쯤"], "short of potions: the two by turns, as wide as the wider")
	check_eq(turns.call(4), [why.left(6), "물약은 셋쯤", why.left(6), "물약은 셋쯤"], "turn about")
	check_eq(main.hud.next_hint_other, why, "the other of the two")
	main.player.sim_position = way_in + Vector2(0.0, 3.0) * Config.TILE
	check_eq(turns.call(3), ["물약은 셋쯤", "물약은 셋쯤", "물약은 셋쯤"], "the way in before him: the potions alone")
	bag.add(&"potion_healing", Main.LEADER_POTIONS)
	check_eq(turns.call(2), [why.left(6), why.left(6)], "he has them: what it is for, to the last")
	_without(bag, [&"potion_healing"])
	main.player.sim_position = stood
	main._leader_met = true
	check_eq(turns.call(3), ["물약은 셋쯤", "물약은 셋쯤", "물약은 셋쯤"], "been in his room with him up: no more of it")
	main._leader_met = met
	main._ticks_run = ran
	bag.add(&"potion_healing", Main.LEADER_POTIONS)
	clear_notes(main)


func _check_both_told(main: Main, line: Callable) -> void:
	var p: Player = main.player
	var bag: Inventory = p.inventory
	var had: Array[ItemStack] = _copied(bag)
	var seen: Dictionary = bag.seen.duplicate()
	var was: String = p.character.class_id
	var ran: int = main._ticks_run
	var calls: StringName = main._village_calls
	p.character.class_id = "herbalist"
	main._village_calls = &""
	var weapon: StringName = Main.weapon_wanted(bag, "herbalist")
	_without(bag, [&"potion_healing", Config.HERBALIST_MATERIAL_ITEM])
	bag.add(Config.HERBALIST_MATERIAL_ITEM, Main.LEADER_HERBS)
	line.call()
	check(not main._herbs_had, "three before he is sent to the leader: sold, he still is to hear of them")
	bag.seen[weapon] = true
	var met: bool = main._leader_met
	main._leader_met = true  # the row's other words alone; not before, or he would be sent without a weapon
	_without(bag, [Config.HERBALIST_MATERIAL_ITEM])
	var leader: String = NamesKo.next_leader(main._way_down())
	for role: NetSession.Role in [NetSession.Role.OFFLINE, NetSession.Role.HOST, NetSession.Role.CLIENT]:
		main._ticks_run = 0
		var first: Array = line.call(role)
		var wide: int = main.hud._next_step_width()
		main._ticks_run = Main.HINT_TURN_TICKS
		var then: Array = line.call(role)
		check(wide == main.hud._next_step_width() and wide >= UiText.width(str(first[1])) and wide >= UiText.width(str(then[1])), "role %d: one plate for both (%d px)" % [role, wide])
		main._ticks_run = 2 * Main.HINT_TURN_TICKS
		check(str(first[0]) == leader and str(first[1]).begins_with("물약은 셋쯤"), "role %d: the potions first (%s)" % [role, first])
		check_eq([then, line.call(role)], [[leader, NamesKo.hint_herbs_too()], first], "role %d: then the herbs, and the potions again" % role)
		main._leader_met = false
		var stood: Vector2 = p.sim_position
		p.sim_position = Vector2(SurfaceGen.entrance_rect(p.data).get_center() + Vector2i(0, 20)) * Config.TILE  # the way in is not on his screen
		var three: Array[String] = []
		for turn: int in 3:
			main._ticks_run = turn * Main.HINT_TURN_TICKS
			three.append(str(line.call(role)[1]))
			check(UiText.width(three[turn]) <= main.hud._next_step_width(), "turn %d has room" % turn)
		check(three.has(NamesKo.HINT_WHY_LEADER) and three.has(str(first[1])) and three.has(str(then[1])), "role %d, not been to him: all three in their turns (%s)" % [role, three])
		p.sim_position = stood
		main._leader_met = true
	bag.add(&"potion_healing", Main.LEADER_POTIONS)
	check_eq([line.call(), line.call(NetSession.Role.CLIENT)], [[NamesKo.next_herbs(0, 3), NamesKo.hint_herbs()], [NamesKo.next_herbs(0, 3), NamesKo.hint_herbs()]], "three potions: the herbs")
	bag.add(Config.HERBALIST_MATERIAL_ITEM, Main.LEADER_HERBS)
	check_eq(line.call(), [leader, NamesKo.HINT_BREW_TABLE], "all three: the leader, and he could brew them himself")
	bag.add(&"alchemy_table", 1)
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	check_eq(line.call(), [leader, NamesKo.HINT_BREW_PLACE], "the table is made: to be put down")
	_without(bag, [&"alchemy_table"])
	_check_table_told(main, func() -> String: return line.call()[1])
	# It stands: what the herbs in the bag make, while he has none of that, and short of healing ones that before a word of the merchant's.
	var free: Vector2i = Vector2i(9, 2)
	var stood: int = p.data.get_value(WorldData.Layer.PLACEABLE, free)
	p.data.set_value(WorldData.Layer.PLACEABLE, free, WorldData.PLACEABLE_ALCHEMY)
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	check_eq(line.call(), [leader, ""], "it stands, and he has healing potions: nothing of it")
	bag.add(&"wild_poison", Config.POTION_HERBS)
	check_eq(line.call(), [leader, Main.brew_row(&"potion_poison", true, false)], "herbs for one he has none of")
	bag.add(&"potion_poison", 1)
	check_eq(line.call(), [leader, ""], "that one brewed")
	_without(bag, [&"wild_poison", &"potion_poison", &"potion_healing"])
	for turn: int in 2:
		main._ticks_run = turn * Main.HINT_TURN_TICKS
		check_eq([line.call(), main.hud.next_hint_other], [[leader, Main.brew_row(&"potion_healing", true, false)], ""], "turn %d, no potions: to brew them, not to buy them" % turn)
	main._ticks_run = ran
	bag.add(&"potion_healing", Main.LEADER_POTIONS)
	p.data.set_value(WorldData.Layer.PLACEABLE, free, stood)
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	bag.seen.erase(&"planks")
	check_eq(line.call(), [leader, ""], "before he has sawn a plank, not a word of it")
	var worn: ItemStack = bag.armor
	bag.armor = null
	bag.add(&"ore_copper", 1)  # no iron: with that his anvil comes first
	check_eq(line.call(), [leader, NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"armor_t1", NamesKo.item(&"ore_iron"), 0, 2, NamesKo.ORE_SHOP)], "no armour, and some of it there: what is short yet")
	bag.armor = worn
	_without(bag, [&"ore_copper"])
	_without(bag, [Config.HERBALIST_MATERIAL_ITEM])  # a mist takes them
	check_eq([line.call(), line.call(NetSession.Role.CLIENT)], [[leader, ""], [leader, ""]], "spent: he is not sent for them again")
	_without(bag, [&"potion_healing"])
	main._ticks_run = Main.HINT_TURN_TICKS
	check(str(line.call()[1]).begins_with("물약은 셋쯤") and main.hud.next_hint_other.is_empty(), "nor does the row speak of them, nor keep room")
	main._herbs_had = false
	p.character.class_id = was
	main._village_calls = calls
	main._ticks_run = ran
	bag.seen.assign(seen)
	bag.slots = had
	main._leader_met = met


## A table he has not got: so many turns of the row a day, on so many days, and after that no more.
func _check_table_told(main: Main, row: Callable) -> void:
	var p: WorldProgress = main.world_progress()
	var today: int = p.day
	main._table_said.clear()
	row.call()
	check_eq(main._table_said, {today: 1} as Dictionary[int, int], "a tick of it counted")
	main._table_said[today] = Main.TABLE_TURNS * Main.HINT_TURN_TICKS - 1
	check_eq([row.call(), row.call()], [NamesKo.HINT_BREW_TABLE, ""], "its turns of today had")
	for day: int in range(1, Main.TABLE_DAYS):
		p.day = today + day
		check_eq(row.call(), NamesKo.HINT_BREW_TABLE, "day %d: again" % day)
	p.day += 1
	check_eq(row.call(), "", "the day after those: no more")
	main._potion_asked = &"potion_buff"
	check_eq(main._brew_says(), NamesKo.HINT_BREW_TABLE, "asked for a potion: it is said all the same")
	main._potion_asked = &""
	p.day = today
	main._table_said.clear()


static func _without(bag: Inventory, ids: Array[StringName]) -> void:
	for i: int in bag.size():
		if bag.stack_at(i) != null and bag.stack_at(i).id in ids:
			bag.slots[i] = null


static func clear_notes(main: Main) -> void:
	main.hud._note_texts.clear()
	main.hud._note_until.clear()


func _check_next_step_line(main: Main) -> void:
	PM.step_main(main, 1)
	var hud: Hud = main.hud
	var stones: String = NamesKo.NEXT_STONES if Village.present(main.world.data) else NamesKo.NEXT_STONES_OPEN
	check_eq(hud.next_step, PackedStringArray(["", NamesKo.next_step(stones, 0, 2)]), "the first look: the next step shows")
	check(hud.next_step_shown(), "and is drawn")
	hud.set_open(true)
	check(not hud.next_step_shown(), "not over the open bag")
	hud.set_open(false)
	hud.show_boss(0.5, 0, false)
	check(not hud.next_step_shown(), "nor with a boss bar up")
	hud.show_boss(-1.0, 0, false)
	hud.show_record(PackedStringArray(["a", "b", "c"]))
	check(hud.record_now().size() == 3 and not hud.next_step_shown(), "nor with a won fight's record there")
	hud.prayer_sent = 0
	check(hud.record_now().is_empty(), "a prayer has the place before the record")
	hud.prayer_sent = -1
	hud._record_until = 1
	check(hud.next_step_shown(), "back when its time is over")
	# Won lying down: its time starts once the player is up to read it.
	main.player.vitals.life = Vitals.Life.DOWN
	hud.show_record(PackedStringArray(["a", "b", "c"]))
	hud._text_key()
	check(hud.record_now().is_empty() and hud._record_until == 0, "down: the record waits")
	main.player.vitals.life = Vitals.Life.ALIVE
	hud._text_key()
	var left: int = hud._record_until - Time.get_ticks_msec()
	check(hud.record_now().size() == 3 and left > Config.RECORD_MS - 1000 and left <= Config.RECORD_MS, "up again: all its time from now (%d)" % left)
	hud._record_until = 1
	# The line stays where it is, whatever is said: the notes stand under it.
	clear_notes(main)
	var w: int = 120
	check_eq(hud.next_step_at(w).y, Hud.NEXT_STEP_TOP, "no note: at the top")
	hud.note("이단의 제단이 무너졌습니다: 입구의 오염이 멈추고 이단이 뜸해집니다")
	check_eq(hud.next_step_at(w).y, Hud.NEXT_STEP_TOP, "a long note: still at the top")
	var line_end: int = Hud.NEXT_STEP_TOP - Hud.PLATE_UP + hud.next_step_rows() * (UiText.LINE + 1)
	check(Hud.note_plate(hud.notes_at(), "가", false).position.y > line_end, "the note clear under its plate")
	var step: PackedStringArray = hud.next_step
	hud.next_step = PackedStringArray()
	check_eq(hud.notes_at().y, Hud.NEXT_STEP_TOP, "no line: the note at the top")
	hud.next_step = step
	# A warning goes by its own colours till it goes; the same words said again as a note are one.
	hud.warn(NamesKo.DUSK)
	hud.note("짧음")
	check_eq([hud._note_warns.keys(), hud._note_texts[1]], [[NamesKo.DUSK], NamesKo.DUSK], "it is a note too")
	hud._note_until[1] = 1
	hud._text_key()
	hud.note("또")
	check(hud._note_warns.is_empty(), "gone with it")
	for n: int in NamesKo.TOLD_WARNS:
		check(NamesKo.TOLD.has(n), "a warning with words")
	# In the dark before a map is there its time stands still.
	var till: PackedInt64Array = hud._note_until.duplicate()
	hud.later(250)
	check_eq(hud._note_until[0] - till[0], 250, "what is said in the dark waits")
	clear_notes(main)
	# Off the surface it hides; a workbench made and put down ends it for good.
	main.travel(Config.MAP_DUNGEON)
	PM.step_main(main, 1)
	check(hud.next_step.is_empty(), "in the dungeon: no surface step")
	main.travel(Config.MAP_SURFACE)
	PM.step_main(main, 1)
	check(not hud.next_step.is_empty(), "back up: again")
	main.player.inventory.add(Crafting.WORKBENCH, 1)
	PM.step_main(main, 1)
	check_eq(hud.next_step[1], NamesKo.NEXT_PLACE_BENCH if Village.kind_of(main.world.data) == Village.Kind.FRONT else NamesKo.NEXT_PLACE_BENCH_OPEN, "a workbench in the bag: put it down")
	for i: int in main.player.inventory.size():
		var s: ItemStack = main.player.inventory.stack_at(i)
		if s != null and s.id == Crafting.WORKBENCH:
			main.player.inventory.remove(i, 1)
	main.world.data.set_value(WorldData.Layer.PLACEABLE, Vector2i(2, 2), WorldData.PLACEABLE_WORKBENCH)  # it stands in this world now
	PM.step_main(main, 1)
	# playtest2 dungeon1-2: put down, the line goes on to the tier-1 raise (it ended here before).
	var iron: int = Main.station_input(Crafting.ANVIL, &"ore_iron").count
	check_eq(hud.next_step, PackedStringArray(["", NamesKo.next_anvil(main.player.inventory.count_of(&"ore_iron"), iron, false, false)]),
		"put down: the anvil next")
	# Iron in a chest beside that bench counts, in the dungeon too; not in a session, where the bench takes from the bag alone.
	var bag: Inventory = main.player.inventory
	var ground: WorldData = main.world.data
	var beside: Vector2i = Vector2i(2, 4)
	bag.seen[&"ore_iron"] = true
	ground.put_placeable(Rect2i(beside, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_CHEST)
	ground.chests[beside] = box([ItemStack.new(&"ore_iron", 1, ItemDB.Grade.COMMON)])
	var counted: String = NamesKo.next_anvil(bag.count_of(&"ore_iron") + 1, iron, false, false)
	PM.step_main(main, Main.STATIONS_LOOK_TICKS)
	check_eq(hud.next_step[1], counted, "iron in the chest beside the bench: counted")
	main.travel(Config.MAP_DUNGEON)
	PM.step_main(main, Main.STATIONS_LOOK_TICKS)
	check_eq(hud.next_step[1], counted, "down in the dungeon too")
	main.travel(Config.MAP_SURFACE)
	main.world_progress().altar_tier = 1
	bag.add(Config.SAINT_RELIC, 1)
	PM.step_main(main, 1)
	check_eq(hud.next_step[1], counted, "past the first raise, no anvil standing: the same")
	main.world_progress().altar_tier = 0
	for i: int in bag.size():
		if bag.stack_at(i) != null and bag.stack_at(i).id == Config.SAINT_RELIC:
			bag.slots[i] = null
	check(not main._station_chests.is_empty(), "setup: a chest by the bench")
	main.net.role = NetSession.Role.HOST
	main._gone_at = -Main.STATIONS_LOOK_TICKS
	main._station_chests = {}
	main._stations_gone()
	check(not main._station_chests.is_empty(), "in a session: the chest too")
	check(not main._digger_about(), "nobody there who digs iron")
	var other: NetMember = NetMember.new()
	other.class_id = Mining.MINER_CLASS
	main.net.members[7] = other
	check(main._digger_about(), "one who does")
	main.net.members.erase(7)
	main.net.role = NetSession.Role.OFFLINE
	_check_live_hint(main)
	ground.chests.erase(beside)
	ground.put_placeable(Rect2i(beside, Config.CHEST_FOOTPRINT), WorldData.PLACEABLE_NONE)
	bag.seen.erase(&"ore_iron")
	PM.step_main(main, Main.STATIONS_LOOK_TICKS)
	main.travel(Config.MAP_DUNGEON)
	PM.step_main(main, 1)
	check_eq(hud.next_step, PackedStringArray(["", NamesKo.next_anvil(main.player.inventory.count_of(&"ore_iron"), iron, false, false)]),
		"R84: in the dungeon the anvil's step too (its iron is mined there)")
	main.player.inventory.add(Crafting.ANVIL, 1)
	PM.step_main(main, 1)
	check_eq(hud.next_step[1], NamesKo.next_place(Crafting.ANVIL, false), "an anvil made: put it down")
	for i: int in main.player.inventory.size():
		var made: ItemStack = main.player.inventory.stack_at(i)
		if made != null and made.id == Crafting.ANVIL:
			main.player.inventory.remove(i, 1)
	main.world.data.set_value(WorldData.Layer.PLACEABLE, Vector2i(4, 2), WorldData.PLACEABLE_ANVIL)
	PM.step_main(main, 1)
	check_eq(hud.next_step, PackedStringArray(["", NamesKo.next_weapon(Main.weapon_wanted(main.player.inventory, main.player.class_id()))]),
		"an anvil put down: a better weapon, in the dungeon too")
	_check_iron_way(main)
	_check_leader_met(main)
	_check_first_dodge(main)
	_check_first_slam(main)
	_check_friend_skill(main)
	_check_others_stations(main)
	# loop 12-23: the leader's relic on the ground (the bag was full) is said once, and stays the line until it is taken up.
	clear_notes(main)
	var full: Inventory = main.player.inventory
	var before: Array[ItemStack] = full.slots.duplicate()
	for i: int in full.size():
		if full.stack_at(i) == null:
			full.slots[i] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	main.world_progress().boss_defeated = true
	var down: WorldData = main.current_world().data
	var lying: WorldData.Drop = WorldData.Drop.new(down.new_drop_id(), Config.BOSS_RELIC, 1, 0, Vector2i(main.player.sim_position))
	down.drops[lying.id] = lying
	PM.step_main(main, 2)
	check_eq(hud.next_step[1], NamesKo.NEXT_RELIC_LIES_FULL, "a full bag: make room and pick the relic up")
	check(shown(main).count(NamesKo.RELIC_FELL) == 1, "told once that it fell: %s" % [shown(main)])
	full.slots[full.size() - 1] = ItemStack.new(Crafting.WORKBENCH, 1, ItemDB.Grade.NONE)
	PM.step_main(main, 1)
	check(hud.next_step.size() == 2 and hud.next_step[1] == NamesKo.NEXT_RELIC_LIES_FULL, "a spare workbench in the bag, down here: still the relic (%s)" % hud.next_step)
	down.drops.erase(lying.id)
	full.slots.assign(before)
	# In a storage chest up in the village it is still his to raise the altar with: the line goes on (it went blank), whatever map he is on.
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[3] = ItemStack.new(Config.BOSS_RELIC, 1, ItemDB.Grade.NONE)
	main.world.data.chests[Vector2i(3, 3)] = chest
	PM.step_main(main, 1)
	check(hud.next_step.size() == 2 and hud.next_step[1].contains(NamesKo.item(&"relic_bench")), "put away in a chest: on with the relic bench (%s)" % hud.next_step)
	# A guest down here: his copy of the surface has the altar as it was when he left; whether it stands is whether anybody carries it.
	var role: int = main.net.role
	var as_left: Rect2i = main.world.data.altar_rect
	main.net.role = NetSession.Role.CLIENT
	main.world.data.altar_rect = Rect2i()
	check(main._altar_ground().altar_rect.has_area(), "put down again since: it stands, whatever his copy has")
	check_eq(SurfaceGen.opened_by(main._altar_ground(), Config.ENTRANCE3_TIER), SurfaceGen.opened_by(main.world.data, Config.ENTRANCE3_TIER), "no third way down up there: none on the raise's card")
	var corner: int = main.world.data.get_value(WorldData.Layer.PLACEABLE, Vector2i(1, 1))
	main.world.data.set_value(WorldData.Layer.PLACEABLE, Vector2i(1, 1), WorldData.PLACEABLE_ENTRANCE3)
	check_eq(SurfaceGen.opened_by(main._altar_ground(), Config.ENTRANCE3_TIER), [Config.MAP_DUNGEON3], "one up there: on it")
	main.world.data.set_value(WorldData.Layer.PLACEABLE, Vector2i(1, 1), corner)
	main.world.data.altar_rect = as_left
	var friend: NetMember = NetMember.new()
	friend.player = Player.new()
	friend.player.carrying_altar = true
	main.net.members[5] = friend
	check(not main._altar_ground().altar_rect.has_area(), "lifted since: carried, whatever his copy has")
	main.net.members.erase(5)
	friend.player.free()
	# The relic on a map he is not on: the host's word for it, with the line he has alone.
	main.world.data.chests.erase(Vector2i(3, 3))
	main.net.client = SessionClient.new(main.net)
	main.net.client.hour = NetProtocol.WorldState.new()
	main._relic_stands = true
	var lines: Array[PackedStringArray] = []
	for where: int in [0, WorldProgress.RELIC_STORED, WorldProgress.RELIC_LIES] as Array[int]:
		main.net.client.hour.relics = where
		main._update_next_step()
		lines.append(hud.next_step)
	check_eq(lines, [PackedStringArray(), PackedStringArray(["", NamesKo.NEXT_RELIC_STORED]), PackedStringArray(["", NamesKo.NEXT_RELIC_LIES])] as Array[PackedStringArray],
		"a guest below, the relic in nobody's sight, in a chest up there, on the ground of another map")
	main.net.client = null
	main.net.role = role
	main._relic_stands = false
	main.world.data.chests[Vector2i(3, 3)] = chest
	check(main._altar_ground() == main.world.data, "alone: the surface itself")
	# Brought from another world (R56), this one's leader alive: the same.
	main.world_progress().boss_defeated = false
	PM.step_main(main, Main.STATIONS_LOOK_TICKS + 1)
	check(hud.next_step.size() == 2 and hud.next_step[1].contains(NamesKo.item(&"relic_bench")), "a relic of another world in a chest, the leader alive: the same (%s)" % hud.next_step)
	# Somebody else's relic bench stands up there: nothing to make, on to the raise.
	var bench: Vector2i = Vector2i(5, 5)
	var under: int = main.world.data.get_value(WorldData.Layer.PLACEABLE, bench)
	main.world.data.set_value(WorldData.Layer.PLACEABLE, bench, WorldData.PLACEABLE_RELIC)
	PM.step_main(main, Main.STATIONS_LOOK_TICKS + 1)
	check(hud.next_step.size() == 2 and hud.next_step[1] == NamesKo.NEXT_RELIC_STORED, "another's relic bench stands: take the relic there (%s)" % hud.next_step)
	main.world.data.set_value(WorldData.Layer.PLACEABLE, bench, under)
	PM.step_main(main, Main.STATIONS_LOOK_TICKS + 1)
	check(hud.next_step.size() == 2 and hud.next_step[1].contains(NamesKo.item(&"relic_bench")), "taken away again: one is to be made (%s)" % hud.next_step)
	main.world_progress().boss_defeated = true
	main.world.data.chests.erase(Vector2i(3, 3))
	PM.step_main(main, 1)
	check(hud.next_step.is_empty(), "in nobody's chest nor bag: nothing (%s)" % hud.next_step)
	main.world_progress().boss_defeated = false
	main.travel(Config.MAP_SURFACE)
	main.world_progress().altar_tier = 1
	PM.step_main(main, 1)
	check_eq(hud.next_step, PackedStringArray(["", NamesKo.next_enter2(main._entrance2_way())]), "QA 12-15: tier 1, on to the second entrance")
	check(not main._next_done, "tier 1: not over")
	var side: String = NamesKo.entrance2_side(main._entrance2_way())
	var stood: Rect2i = main.world.last_altar_rect
	main.world.last_altar_rect = Rect2i()
	check_eq(NamesKo.entrance2_side(main._entrance2_way()), side, "got while someone carries the altar: the same side")
	main.world.last_altar_rect = stood
	var p: Player = main.player
	var here: Vector2 = p.sim_position
	var way_in: Vector2 = Vector2(SurfaceGen.entrance2_rect(main.world.data).get_center()) * Config.TILE
	var told: Array[String] = []
	for off: Vector2 in [Vector2(30, 0), Vector2(20, 0), Vector2(18, 8), Vector2(16, 12), Vector2(18, 7), Vector2(-20, 0)] as Array[Vector2]:
		p.sim_position = way_in + off * Config.TILE
		told.append(NamesKo.entrance2_side(main._entrance2_way()))
	check_eq(told, ["서쪽 먼 곳", "서쪽 가까운 곳", "서쪽 가까운 곳", "북서쪽 가까운 곳", "북서쪽 가까운 곳", "동쪽 가까운 곳"], "from where he stands, the side kept over its edge")
	p.sim_position = here
	main.world_progress().altar_tier = Config.ALTAR_TIER_MAX
	PM.step_main(main, 1)
	check(hud.next_step.is_empty() and main._next_done, "tier 2: over")
	# No step is left: what the village has for him today is the line itself, till he has heard of it, and not below.
	main._village_calls = &"smith"
	main._update_next_step()
	check(hud.next_step == PackedStringArray(["", Main.asks_row(&"smith")]) and hud.next_hint.is_empty(), "tier 2: the smith asks (%s)" % hud.next_step)
	main._village_calls = VillagerTalk.Visit.LAMPS
	main._update_next_step()
	check(hud.next_step == PackedStringArray(["", NamesKo.HINT_LAMPS]), "the evening of the lamps (%s)" % hud.next_step)
	main.travel(Config.MAP_DUNGEON)
	main._update_next_step()
	check(hud.next_step.is_empty(), "below: nothing")
	main.travel(Config.MAP_SURFACE)
	main._village_calls = &""
	main._update_next_step()
	check(hud.next_step.is_empty(), "nothing asked: nothing")
	main.world_progress().altar_tier = 0
	clear_notes(main)
	await await_frames(1)


## start-1: the first stones unlock the axe: one note, once (the start's own recipes are known at the first look).
func _check_recipe_note(main: Main) -> void:
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	PM.step_main(main, 1)
	clear_notes(main)
	main.hud._kept_back.clear()
	p.inventory.add(&"stone_a", 1)
	PM.step_main(main, 1)
	check_eq(shown(main).size(), 0, "not at once: what came with it is read first")
	main.hud.say_kept_back()
	var said: PackedStringArray = shown(main)
	check(said.size() == 1 and said[0] == NamesKo.NEW_RECIPE % NamesKo.item(Forest.AXE), "the first stone: the axe's recipe is new (%s)" % [said])
	p.inventory.add(&"stone_b", 1)
	PM.step_main(main, 2)
	check(shown(main).size() == 1 and main.hud._kept_back.is_empty(), "the next stone: nothing new")
	clear_notes(main)
	p.inventory.add(&"log", 1)
	PM.step_main(main, 1)
	var kept: Array[Array] = main.hud._kept_back.duplicate()
	main.hud.say_kept_back()
	said = shown(main)
	check(said.size() == 1 and said[0].contains(NamesKo.item(Crafting.WORKBENCH)), "the first log: one note for its recipes (%s)" % [said])
	clear_notes(main)
	var had: bool = p.inventory.seen.has(Crafting.WORKBENCH)
	p.inventory.note_seen(Crafting.WORKBENCH)
	main.hud._kept_back = kept
	main.hud.say_kept_back()
	check(not had and shown(main).is_empty() and main.hud._kept_back.is_empty(), "a bench made before it was said: no word of them any more")
	p.inventory.seen.erase(Crafting.WORKBENCH)
	for id: StringName in [&"ore_iron", &"crystal_ice", &"crystal_fire"] as Array[StringName]:
		p.inventory.add(id, 1)
		PM.step_main(main, 1)
		main.hud.say_kept_back()
		said = shown(main)
		check_eq(said, PackedStringArray([NamesKo.NEW_RECIPE % "마법진 (작업대)"]) if id == &"crystal_ice" else PackedStringArray(),
			"%s: of what the stations make only the circle is told, by the first crystal alone" % id)
		clear_notes(main)


## night-7: the down screen's prompt and line say whether anyone could come.
func _check_down_words(main: Main) -> void:
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	main.hud.down_alone = false
	p.take_hit(Config.PLAYER_HP_MAX * 2)
	# playtest2 dungeon2-2: from the blow itself (the frame drawn before the next tick's look), not a tick later.
	check(main.hud.down_alone, "alone: the first frame down says nobody is near")
	PM.step_main(main, 1)
	check_eq(p.vitals.life, Vitals.Life.DOWN, "setup: down")
	check_eq(main.prompt_for(p)[1], NamesKo.DOWN_WAKE, "alone: F held wakes at the altar")
	check(main.hud.down_alone, "and the line says nobody is near")
	var a: Player = main.add_ally("cleric", false)
	PM.step_main(main, 1)
	check_eq(main.prompt_for(p)[1], NamesKo.DOWN_GIVE_UP, "with someone on the map: giving up")
	check(not main.hud.down_alone, "and the line says a friend can raise him")
	check_eq(Hud.down_seconds(p.vitals), ceili(float(Config.DOWN_TICKS - p.vitals.life_ticks) / Config.NET_TICK_RATE), "the seconds left")
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	PM.step_main(main, 1)
	check(main.prompt_for(p)[1] == NamesKo.DOWN_WAKE and main.hud.down_alone, "the friend down too: nobody can come")
	PM.clear_allies(main)
	a = null
	clear_notes(main)


## night-6: a death with materials says a bag fell, and the respawn where it lies; a death with nothing to drop says neither.
func _check_death_words(main: Main) -> void:
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 6))
	p.inventory.add(&"log", 8)
	var spot: Vector2i = Aim.feet_cell(p.sim_position)
	p.take_hit(Config.PLAYER_HP_MAX * 2)
	tick_player(main, p, Config.GIVE_UP_HOLD_TICKS, true)
	check_eq(p.vitals.life, Vitals.Life.DEAD, "setup: F held gives up")
	check(main.hud.dead_bag, "the dead screen: a bag fell")
	clear_notes(main)
	tick_player(main, p, Config.RESPAWN_TICKS)
	check(p.vitals.alive(), "setup: respawned")
	check(not main.hud.dead_bag, "the line goes with the respawn")
	var said: PackedStringArray = shown(main)
	check(main.world.data.get_value(WorldData.Layer.PLACEABLE, spot) == WorldData.PLACEABLE_BAG and said.size() == 1
		and said[0] == Main.bag_words(p.sim_position, Config.MAP_SURFACE, spot), "the respawn says where the bag is (%s)" % [said])
	clear_notes(main)
	p = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 6))
	_no_torches(p)  # R82: the start torches would drop
	p.take_hit(Config.PLAYER_HP_MAX * 2)
	tick_player(main, p, Config.GIVE_UP_HOLD_TICKS, true)
	check(p.vitals.life == Vitals.Life.DEAD and not main.hud.dead_bag, "nothing to drop: no bag line")
	tick_player(main, p, Config.RESPAWN_TICKS)
	check(p.vitals.alive() and shown(main).is_empty(), "nor a bag note (%s)" % [shown(main)])
	clear_notes(main)


## Player `p`'s own ticks (no keys but F held with `interact`) and the combat's, `n` times (test_combat's way).
static func tick_player(main: Main, p: Player, n: int, interact: bool = false) -> void:
	for t: int in n:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, Vector2(16, 0), false, false, false, 1.0 / Config.NET_TICK_RATE, false, interact)
		main.step_combat(1.0 / Config.NET_TICK_RATE)


## start-7: the evening and the morning, only when the clock gets there in play; the world's first evening says more.
func _check_evening(main: Main) -> void:
	clear_notes(main)
	main.day_clock.pinned = false
	main.world_ticks = 100
	main.day_clock.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
	main._show_daylight()
	clear_notes(main)
	main.step_day()
	check_eq(shown(main), PackedStringArray([NamesKo.DUSK_FIRST, NamesKo.DUSK_SAFE]), "the first evening: what the night does")
	clear_notes(main)
	main._first_dusk_said = false
	main.current_map = Config.MAP_DUNGEON
	main._note_daylight(DayClock.Phase.DAY, DayClock.Phase.DUSK)
	main.current_map = Config.MAP_SURFACE
	check_eq(shown(main), PackedStringArray([NamesKo.DUSK_FIRST, NamesKo.DUSK_SAFE_BELOW]), "down there: whose altar it is")
	clear_notes(main)
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main._show_daylight()
	clear_notes(main)
	main.step_day()
	check_eq(shown(main), PackedStringArray([NamesKo.DAWN]), "the morning: its own line alone")
	clear_notes(main)
	if Weather.kind_of(main.world.data.world_seed, 2, 0) == Weather.Kind.FOG:
		main.hud.say_kept_back()
		check(shown(main).size() == 1 and shown(main)[0].contains("둥글게"), "in fog, once that is read: a ring of mushrooms (WildGrowth.ring): %s" % shown(main))
		clear_notes(main)
	main.hud._kept_back.clear()
	main.world_ticks = DayClock.cycle() + 100
	main.day_clock.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
	main._show_daylight()
	clear_notes(main)
	main.step_day()
	check_eq(shown(main), PackedStringArray([NamesKo.DUSK]), "a later evening: short")
	clear_notes(main)
	# A session's client keeps no world age (world_ticks 0): its next evening is short too, not the first evening's words again.
	main.world_ticks = 0
	main.day_clock.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
	main._show_daylight()
	clear_notes(main)
	main.step_day()
	check_eq(shown(main), PackedStringArray([NamesKo.DUSK]), "no world age (a client's): the first evening's words once a run")
	clear_notes(main)
	main.day_clock.pin("night")
	main._show_daylight()
	check(shown(main).is_empty(), "a pinned clock says nothing")
	main.day_clock.pin("day")
	main._show_daylight()
	clear_notes(main)


## The first rain he stands in, once: neither in the dungeon nor in a fight.
func _check_rain(main: Main) -> void:
	var rains: Array[Vector2i] = []
	var day: int = 1
	while rains.is_empty():
		day += 1
		rains = Weather.rains(main.world.data.world_seed, day)
	var was: int = main.world.data.progress.day
	main.world.data.progress.day = day
	main.day_clock.pinned = false
	main.day_clock.set_ticks((rains[0].x + rains[0].y) / 2)
	main._rain_said = false
	main.travel(Config.MAP_SURFACE)
	main.hud.fighting = false
	clear_notes(main)
	check(main.world.fields.crops.is_empty(), "setup: nothing is sown")
	main._note_weather()
	check(not shown(main).has(NamesKo.RAIN_FIRST), "with nothing sown it has nothing to say yet")
	var sown: Vector2i = Vector2i(main.player.sim_position / Config.TILE) + Vector2i(3, 0)
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, sown, Farming.Field.new(1, 0).value()))
	check(not main.world.fields.crops.is_empty(), "setup: now something is")
	for row: Array in [[Config.MAP_DUNGEON, false, false], [Config.MAP_SURFACE, true, false], [Config.MAP_SURFACE, false, true], [Config.MAP_SURFACE, false, false]] as Array[Array]:
		var map: int = row[0]
		main.travel(map)
		main.hud.fighting = row[1]
		clear_notes(main)
		main._note_weather()
		check_eq(shown(main).has(NamesKo.RAIN_FIRST), row[2], "the rain is told of: map %d, in a fight %s" % [map, row[1]])
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, sown, 0))
	main.world.data.progress.day = was
	main.day_clock.pin("day")
	main._show_daylight()
	clear_notes(main)


## R82: takes the start torches (Main.give_start_torches) out of `p`'s inventory.
static func _no_torches(p: Player) -> void:
	for i: int in p.inventory.size():
		var st: ItemStack = p.inventory.stack_at(i)
		if st != null and st.id == &"torch":
			p.inventory.remove(i, st.count)


## dungeon1-1: the first trip down without a torch says it is dark; once a map; not with a torch.
func _check_dark(main: Main) -> void:
	PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	main._dark_noted.clear()
	clear_notes(main)
	main.player.inventory.add(&"torch", 2)
	main.travel(Config.MAP_DUNGEON)
	check(not shown(main).has(NamesKo.DARK_FIRST), "with torches: nothing")
	main.travel(Config.MAP_SURFACE)
	main.spawn("paladin")
	_no_torches(main.player)  # R82: a new character's start torches
	main.travel(Config.MAP_DUNGEON)
	check(shown(main).has(NamesKo.DARK_FIRST), "without: it is dark, the merchant sells them")
	clear_notes(main)
	main.travel(Config.MAP_SURFACE)
	main.travel(Config.MAP_DUNGEON)
	check(not shown(main).has(NamesKo.DARK_FIRST), "the second time: nothing")
	main.travel(Config.MAP_SURFACE)
	clear_notes(main)


## night-13: the rare zone's first entry names it, once.
func _check_zone(main: Main) -> void:
	var z: RareZone = main.world.data.rare_zone
	if not check(z != null and z.radius > 0, "setup: the world has its rare zone"):
		return
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	main._zone_noted = false
	PM.step_main(main, 1)
	clear_notes(main)
	p.teleport(Arena.spawn_feet(z.center))
	PM.step_main(main, 1)
	check(shown(main).has(NamesKo.rare_zone()), "in the zone: its name")
	clear_notes(main)
	p.teleport(Arena.spawn_feet(main.world.data.altar_rect.position + Vector2i(1, 4)))
	PM.step_main(main, 1)
	p.teleport(Arena.spawn_feet(z.center))
	PM.step_main(main, 1)
	check(shown(main).is_empty(), "the second time: nothing")


## together-2: another player on the map going down is said, once, wherever he lies.
func _check_friend_down(main: Main) -> void:
	PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	var a: Player = main.add_ally("archer", false)
	PM.step_main(main, 1)
	clear_notes(main)
	a.teleport(a.sim_position + Vector2(30 * Config.TILE, 0))
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	PM.step_main(main, 1)
	check_eq(shown(main), PackedStringArray([NamesKo.friend_down("archer")]), "far off and down: said")
	PM.step_main(main, 3)
	check_eq(shown(main).size(), 1, "once")
	check_eq(main.hud.friend_marks.friends, [a] as Array[Player], "and marked (FriendMarks) while down")
	var view: Vector2 = Vector2(480, 270)
	for at: Vector2 in [Vector2(5000, 135), Vector2(-900, -4000), Vector2(240, 280), Vector2(-3, 100)] as Array[Vector2]:
		var mark: Vector2 = FriendMarks.edge(at, view)
		check(not FriendMarks.seen(at, view) and Rect2(FriendMarks.INSET, view - 2.0 * FriendMarks.INSET).grow(0.01).has_point(mark)
			and (mark - view / 2.0).normalized().dot((at - view / 2.0).normalized()) > 0.999, "a friend at %s of the picture: the mark at %s" % [at, mark])
	for top: Vector2 in [Vector2(240, 135), Vector2(8, 12), Vector2(470, 260), Vector2(240, -4)] as Array[Vector2]:
		var mark: Vector2 = FriendMarks.over(top, view)
		check(Rect2(Vector2.ZERO, view).grow(-FriendMarks.RADIUS).has_point(mark), "over what ends at %s of the picture: whole in it, at %s" % [top, mark])
	check(FriendMarks.over(Vector2(240, 135), view).y + FriendMarks.TIP <= 135.0 - 1.0, "and its point stays off that")
	PM.clear_allies(main)
	PM.step_main(main, 1)
	check(main.hud.friend_marks.friends.is_empty(), "gone: no mark")
	clear_notes(main)


## Friends on their feet out of the picture have a point at its edge (FriendMarks.points_in), each way one, who is low before the others.
func _check_friends_away(main: Main) -> void:
	var me: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	var marks: FriendMarks = main.hud.friend_marks
	var was: Callable = marks.eye
	var view: Vector2 = Vector2(640, 360)
	marks.eye = func(p: Vector2) -> Vector2: return view / 2.0 + p - me.sim_position
	var all: Array[Player] = []
	for i: int in 5:
		all.append(main.add_ally("archer", false))
	var put: Callable = func(off: Array[Vector2]) -> void:
		for i: int in all.size():
			all[i].teleport(me.sim_position + off[i])
			all[i].position = me.sim_position + off[i]
		PM.step_main(main, 1)
	put.call([Vector2(40, 0), Vector2(0, -900), Vector2(700, 0), Vector2(900, 20), Vector2(-500, 0)] as Array[Vector2])
	check(marks.standing.size() == 5 and marks.friends.is_empty() and not marks.standing.has(me), "all but the player himself are told of (%d)" % marks.standing.size())
	var got: Dictionary[Player, Vector2] = marks.points_in(view)
	check_eq(got.keys(), [all[4], all[2], all[1]] as Array[Player], "one in sight has none; of two the same way the nearer has it")
	for p: Player in got:
		var way: Vector2 = p.position - me.sim_position
		check((got[p] - view / 2.0).normalized().dot(way.normalized()) > 0.999 and Rect2(FriendMarks.INSET, view - 2.0 * FriendMarks.INSET).grow(0.6).has_point(got[p]), "at the edge on their side (%s for %s)" % [got[p], way])
	all[3].vitals.hp = LowHp.AT
	got = marks.points_in(view)
	check(got.has(all[3]) and not got.has(all[2]), "one who is low goes before one who is nearer")
	all[3].take_hit(Config.PLAYER_HP_MAX * 2)
	PM.step_main(main, 1)
	got = marks.points_in(view)
	check(marks.friends.has(all[3]) and not marks.standing.has(all[3]) and not got.has(all[2]) and got.has(all[4]), "one who lies there has the lamp, and it stands for all that way")
	me.take_hit(Config.PLAYER_HP_MAX * 2)
	PM.step_main(main, 1)
	check(marks.friends.is_empty() and marks.standing.size() == 4, "lying there himself he sees where the others are")
	PM.clear_allies(main)
	PM.step_main(main, 1)
	check(marks.standing.is_empty() and marks.points_in(view).is_empty(), "alone: none")
	marks.eye = was
	clear_notes(main)


## docs/design/foes.md 2: a crossbow or a root winding up a shot at the player is told to the picture's edge marks, nothing else is.
func _check_shot_marks(main: Main) -> void:
	var d: WorldData = preload("res://tests/test_combat.gd").open_world(Vector2i(60, 20))
	var feet: Vector2 = Vector2(400.0, 160.0)
	var wall: Vector2i = Vector2i(30, 9)
	# [kind, elite, how far off, how far beside the player it aims, ticks into its attack, a wall between, warned of]
	for row: Array in [[HereticSim.ROOT, false, 150.0, 0.0, 1, false, true], [HereticSim.CROSSBOW, false, 110.0, 0.0, 1, false, true],
			[HereticSim.CROSSBOW, false, 112.0, 24.0, 1, false, false], [HereticSim.CROSSBOW, false, 112.0, 0.0, 1, true, false],
			[HereticSim.ROOT, false, 300.0, 0.0, 1, false, false], [HereticSim.KNIFE, false, 20.0, 0.0, 1, false, false],
			[HereticSim.ROOT, false, 150.0, 43.0, 1, false, false], [HereticSim.ROOT, true, 150.0, 43.0, 1, false, true],
			[HereticSim.CROSSBOW, false, 110.0, 0.0, -1, false, false], [HereticSim.CROSSBOW, true, 110.0, 0.0, -1, false, true],
			[HereticSim.CROSSBOW, true, 110.0, 0.0, -21, false, false]]:
		var kind: StringName = row[0]
		var elite: bool = row[1]
		var off: float = row[2]
		var beside: float = row[3]
		var into: int = row[4]
		var walled: bool = row[5]
		var h: HereticSim = HereticSim.new()
		h.make(kind, elite)
		h.pos = feet + Vector2(off, 0.0)
		h.state = HereticSim.State.ATTACK
		h.state_ticks = into if into > 0 else h.telegraph() - into  # below 0: ticks after its first shot
		h.attack_dir = (feet + Vector2(0.0, beside) - h.pos).normalized()
		for y: int in 3:
			d.set_value(WorldData.Layer.WALL, wall + Vector2i(0, y), Walls.pack(Walls.KIND_STONE if walled else Walls.KIND_NONE, 0))
		check_eq(not ShotMarks.aiming_at([h] as Array[HereticSim], feet, d).is_empty(), row[6], "an ember: %s" % str(row))
	var wide: HereticSim = HereticSim.new()
	wide.make(HereticSim.CROSSBOW, true)
	wide.pos = feet + Vector2(110.0, 0.0)
	wide.state = HereticSim.State.ATTACK
	wide.state_ticks = 1
	wide.attack_dir = (feet + Vector2(0.0, 32.0) - wide.pos).normalized()
	for trick: bool in [false, true]:
		wide.trick = trick
		check_eq(not ShotMarks.aiming_at([wide] as Array[HereticSim], feet, d).is_empty(), trick, "aimed beside him: only the wide bow's side bolt comes at him (%s)" % trick)
	var view: Vector2 = Vector2(480.0, 270.0)
	var middle: Vector2 = view / 2.0
	var bar: Rect2 = Hud.bar_covers(Config.HOTBAR_SLOTS, Vector2i(view))
	check(bar.position.y >= 240.0 and bar.position.y <= 246.0 and bar.has_point(Vector2(240.0, 262.0)) and bar.end.y == view.y, "what the slots cover: %s" % bar)
	check(ShotMarks.seen(Vector2(240.0, 60.0), view, bar) and ShotMarks.seen(Vector2(40.0, 255.0), view, bar), "seen in the picture: none")
	check(not ShotMarks.seen(Vector2(240.0, 252.0), view, bar), "behind the slots: not seen")
	for row: Array in [[Vector2(-200.0, 135.0), middle, Vector2(16.0, 135.0)], [Vector2(900.0, 135.0), middle, Vector2(464.0, 135.0)],
			[Vector2(240.0, -90.0), middle, Vector2(240.0, 54.0)], [Vector2(240.0, 400.0), middle, Vector2(240.0, 198.0)],
			[Vector2(280.0, 400.0), Vector2(280.0, 135.0), Vector2(280.0, 198.0)], [Vector2(-60.0, 100.0), Vector2(30.0, 100.0), Vector2(14.0, 100.0)]]:
		var at: Vector2 = row[0]
		var from: Vector2 = row[1]
		check_eq(ShotMarks.marks_at([at], from, view)[0], row[2], "a foe at %s, the player at %s: on the way to him" % [at, from])
	for all: PackedVector2Array in [PackedVector2Array([Vector2(230, 400), Vector2(240, 400), Vector2(250, 400)]), PackedVector2Array([Vector2(900, 380), Vector2(905, 384), Vector2(895, 400)]),
			PackedVector2Array([Vector2(-300, -170), Vector2(-300, -168)])]:
		var marks: PackedVector2Array = ShotMarks.marks_at(all, middle, view)
		for m: int in marks.size():
			for n: int in m:
				check(marks[m].distance_to(marks[n]) >= ShotMarks.RADIUS * 1.6, "side by side they stand apart: %s" % marks)
	check(ShotMarks.marks_at(PackedVector2Array([Vector2(230, 400), Vector2(240, 400), Vector2(250, 400)]), middle, view)[1].x == 240.0, "about where they would")
	var cold: Image = ShotMarks.picture(Vector2.DOWN, 0.0).get_image()
	var c: int = cold.get_width() / 2
	check(cold.get_pixel(c, c).is_equal_approx(ShotMarks.COLD) and cold.get_pixel(c, c + ShotMarks.RADIUS) == ShotMarks.RIM and cold.get_pixel(c, c + ShotMarks.RADIUS + ShotMarks.POINT).a > 0.5
		and cold.get_pixel(c, 0).a == 0.0, "a heart, a rim, a point on his side")
	check(main.hud.shot_marks.get_index() > main.hud.friend_marks.get_index(), "over a downed friend's lamp")
	PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	PM.step_main(main, 1)
	var a: Arena = main.arenas[main.current_map]
	var near: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(20.0, 0.0), HereticSim.CROSSBOW)
	near.state = HereticSim.State.ATTACK
	near.state_ticks = 1
	near.attack_dir = Vector2.LEFT
	main._note_shots()
	check(main.hud.shot_marks.foes.has(near), "Main hands the HUD who aims at the player")
	a.remove_heretics([near.id] as Array[int])


## together-2, night-7 in a session (as a client has it: the members on its map, their vitals from the host's states): a member far off going
## down is said; the downed local player with a member up is told a friend can come, with every member down that nobody can.
func _check_session_friend(main: Main) -> void:
	var p: Player = PM.place(main, "paladin", main.world.data.altar_rect.position + Vector2i(1, 4))
	var other: Player = Player.new()
	other.local_input = false
	other.setup(main.world.data, "cleric", p.sim_position + Vector2(25 * Config.TILE, 0))
	main.world.entities.add_child(other)
	var me: NetMember = NetMember.new()
	me.slot = 0
	me.player = p
	var them: NetMember = NetMember.new()
	them.slot = 1
	them.player = other
	var role: NetSession.Role = main.net.role
	main.net.role = NetSession.Role.CLIENT
	main.net.members = {0: me, 1: them}
	main.net.local = me
	main._guide_tick()
	clear_notes(main)
	other.take_hit(Config.PLAYER_HP_MAX * 2)
	main._guide_tick()
	check_eq(shown(main), PackedStringArray([NamesKo.friend_down("cleric")]), "session: a member down 25 tiles off is said")
	other.vitals = Vitals.new()
	main._guide_tick()
	p.take_hit(Config.PLAYER_HP_MAX * 2)
	main._guide_tick()
	check(not main.hud.down_alone and main.prompt_for(p)[1] == NamesKo.DOWN_GIVE_UP, "session: a member up on the map: a friend can come")
	other.take_hit(Config.PLAYER_HP_MAX * 2)
	main._guide_tick()
	check(main.hud.down_alone and main.prompt_for(p)[1] == NamesKo.DOWN_WAKE, "session: every member down: nobody can")
	check_eq(shown(main)[0], NamesKo.friend_down("cleric", false), "down yourself: the friend's note says only who fell, not to come")
	# loop 12-23: the blow comes with a host state after Main's tick: the frame drawn next asks again (it had the last down's answer).
	other.vitals = Vitals.new()
	main.hud.rev += 1
	main.hud._process(0.0)
	check(not main.hud.down_alone, "session: the first frame drawn says a friend can come")
	other.take_hit(Config.PLAYER_HP_MAX * 2)
	main.hud.rev += 1
	main.hud._process(0.0)
	check(main.hud.down_alone, "and that nobody can, once nobody is up")
	main.net.role = role
	main.net.members = {}
	main.net.local = null
	other.get_parent().remove_child(other)
	other.free()
	clear_notes(main)
