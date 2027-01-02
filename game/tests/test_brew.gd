extends "res://tests/test_hammer.gd"
## The stir at the alchemy table (items/brew.gd, Main.craft_row; docs/design/gear.md "젓기"): when it counts, the herb it leaves and that no potion is ever had for
## nothing, that no press of it costs anything or keeps one from brewing on, one pot for what is made in one go, and the same through a host.

const BREW: StringName = &"potion_healing_common"
const HERB: StringName = &"wild_healing"


func run() -> Array[String]:
	_check_pot()
	_check_herbs()
	await _check_main()
	for role: NetSession.Role in [NetSession.Role.HOST, NetSession.Role.CLIENT] as Array[NetSession.Role]:
		await _check_session(role)
	return failures


func _check_pot() -> void:
	var of: Array = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return Brew.simmers(r))
	check_eq(of.size(), Crafting.HERB_OF.size() * 2, "the potions, both grades, and nothing else")
	check(of.all(func(r: Crafting.Recipe) -> bool: return not Hammer.heats(r)), "none of them is the anvil's")
	var pot: Brew = Brew.new(Crafting.recipe(BREW))
	var n: int = 1
	while pot.step():
		check(pot.bright() == (pot.glow() == 1.0), "brightest when it counts (%d)" % pot.ticks)
		n += 1
	check(n == Config.HAMMER_TICKS and pot.blow == Hammer.Blow.NONE, "left alone it goes cold, and is not called late")
	pot = Brew.new(Crafting.recipe(BREW))
	pot.ticks = Config.HAMMER_FROM_TICKS
	pot.one_more()
	check(pot.potions == 2 and not pot.bright(), "one more in it: it heats anew")


## Whatever he brews and however he stirs, in the order of `pots`: the herbs that come back.
func _check_herbs() -> void:
	for r: Crafting.Recipe in Crafting.recipes():
		if not Brew.simmers(r):
			continue
		var herb: Crafting.Ingredient = r.inputs[0]
		for pots: Array in [[1, 1, 1, 1, 1, 1], [3, 3], [5, 1], [5, 5, 5], [2, 2, 2], [1, 5], [4, 5, 3]] as Array[Array]:
			var inv: Inventory = Inventory.new()
			var stirred: int = 0
			var made: int = 0
			var back: int = 0
			for n: int in pots:
				var had: int = inv.count_of(herb.item)
				var left: bool = Brew.leaves(r, inv, stirred, n)
				stirred = Brew.counted(stirred, n, left)
				made += n
				back += int(left)
				check_eq(inv.count_of(herb.item) - had, int(left), "%s %s: one of a stir, and it is in the bag" % [r.id, pots])
			check(back <= made / Config.STIR_POTIONS and made * herb.count - back > made, "%s %s: %d back of %d potions, and each has cost more than one" % [r.id, pots, back, made])
			if pots.max() <= 1 or pots == [3, 3]:
				check_eq(back, 2, "%s %s: every third" % [r.id, pots])
			check(inv.slots.all(func(s: ItemStack) -> bool: return s == null or s.grade == herb.grade), "%s: of the grade it asks for" % r.id)
	# Bought, brewed, stirred and sold again it makes no money (test_shop.gd walks the rest).
	for potion: StringName in Crafting.HERB_OF:
		var herb: StringName = Crafting.HERB_OF[potion]
		var asked: int = Shop.price_of(herb)
		if asked > 0:
			check(Config.STIR_POTIONS * Config.SHOP_BUYS[potion] <= (Config.STIR_POTIONS * Config.POTION_HERBS - 1) * asked, "%s: no money of the merchant's own herbs" % potion)
	check(UiText.width(NamesKo.STIR_THEN) <= InfoCard.row_width(), "the card's row: %d px" % UiText.width(NamesKo.STIR_THEN))
	# No room: it waits for the next stir.
	var full: Inventory = Inventory.new()
	for i: int in full.size():
		full.slots[i] = ItemStack.new(&"sword_t1", 1, 0)
	var r: Crafting.Recipe = Crafting.recipe(BREW)
	check(not Brew.leaves(r, full, 2, 1), "a full bag")
	var kept: int = Brew.counted(2, 1, false)
	full.slots[3] = null
	check(Brew.leaves(r, full, kept, 1) and Brew.counted(kept, 1, true) <= Config.STIR_POTIONS - 1, "and with room: the next one leaves it")


var _at: Crafting.StationAt = null


func _table(class_id: String = "paladin") -> Main:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)  # the ticks are counted here
	var p: Player = PM.place(main, class_id, main.world.data.altar_rect.position + Vector2i(1, 4))
	main.arenas[Config.MAP_SURFACE].spawning = false
	_at = Crafting.StationAt.new()
	_at.kind = Crafting.ALCHEMY
	_at.map = main.current_map
	_at.rect = Rect2i(Aim.feet_cell(p.sim_position) + Vector2i(-1, -1), Config.ALCHEMY_FOOTPRINT)
	main.world.data.put_placeable(_at.rect, WorldData.PLACEABLE_ALCHEMY)
	return main


func _row(main: Main) -> int:
	var panel: CraftingPanel = main.hud.crafting
	panel.selected = panel.recipes.find(Crafting.recipe(BREW))
	return panel.selected


func _to(main: Main, ticks: int) -> void:
	while main.hud.crafting.hammer != null and main.hud.crafting.hammer.ticks < ticks:
		main._check_crafting()


func _check_main() -> void:
	var main: Main = await _table()
	var panel: CraftingPanel = main.hud.crafting
	var inv: Inventory = main.player.inventory
	inv.clear()
	inv.add(HERB, 20, ItemDB.Grade.COMMON)
	main.open_crafting(_at)
	var at: int = _row(main)
	if not check(at >= 0, "the potion's row"):
		return
	check(panel.card(main.player).says(NamesKo.STIR_THEN), "the card tells of it first")
	# Every potion's card beside the panel, hot and not, short of what he takes along and not: no taller than there is room for, and the stir's row on it.
	var tallest: int = 0
	for herb: StringName in Crafting.HERB_OF.values():
		for grade: int in [ItemDB.Grade.COMMON, ItemDB.Grade.FINE]:
			inv.add(herb, 20, grade)
	panel.refresh()
	for wanted: int in [0, 3]:
		for k: int in panel.recipes.size():
			var r: Crafting.Recipe = panel.recipes[k]
			if not Brew.simmers(r) or not Crafting.refusal(r, main.player.class_id(), inv, main.world_progress(), main.world.data, panel.chests).is_empty():
				continue
			panel.loadout.trips.clear()
			for trip: int in 3 if wanted > 0 else 0:
				panel.loadout.trips.append({r.output: Vector2i(wanted, 0)})
			for pot: Brew in [null, Brew.new(r)] as Array[Brew]:
				panel.hammer = pot
				panel.selected = k
				var c: InfoCard.Content = panel.card(main.player)
				tallest = maxi(tallest, InfoCard.height_of(c, InfoCard.rows_of(c).size()))
				check(c.says(NamesKo.STIR_THEN), "%s: its card has the stir" % r.id)
	check(tallest > 0 and tallest <= InfoCard.BESIDE_MAX_H, "no taller than there is room for (%d)" % tallest)
	panel.hammer = null
	inv.clear()
	inv.add(HERB, 20, ItemDB.Grade.COMMON)
	panel.refresh()
	at = _row(main)
	# Three, each stirred at its brightest.
	for n: int in 3:
		main.craft_row(at)
		check(panel.hammer is Brew and inv.count_of(&"potion_healing") == n + 1, "brewed, and it simmers")
		_to(main, Config.HAMMER_FROM_TICKS)
		main.craft_row(at)
		check(inv.count_of(&"potion_healing") == n + 1 and panel.stirs == n + 1, "stirred: no potion more")
		var word: String = panel._pot_word(panel.hammer as Brew)
		check(word == (NamesKo.STIR_LEFT if n == 2 else NamesKo.stir_done(n + 1)) and panel.head_room(word) >= CraftingPanel.HEAD_GAP, "the header says so: '%s'" % word)
	check_eq(inv.count_of(HERB), 20 - 6 + 1, "a herb is left of the three")
	check(panel.stirred == 0 and main.hud._note_texts.has(NamesKo.herb_left(HERB)), "said, and counted anew")
	# Quickly one after the other: each press makes one, into one pot.
	main.craft_row(at)
	main._check_crafting()
	main.craft_row(at)
	_to(main, 15)
	main.craft_row(at)
	check(inv.count_of(&"potion_healing") == 6 and (panel.hammer as Brew).potions == 3, "a quick hand brews as it did")
	_to(main, Config.HAMMER_UNTIL_TICKS)
	main.craft_row(at)
	check(inv.count_of(&"potion_healing") == 7 and panel.stirred == 0, "too late to stir: one more, and nothing lost")
	# A batch is one pot, and Shift with the press that stirs makes none.
	panel.hammer = null
	main.craft_many(at)
	var made: int = inv.count_of(&"potion_healing")
	check(made > 7 and (panel.hammer as Brew).potions == made - 7, "a batch: one pot of %d" % (made - 7))
	var herbs: int = inv.count_of(HERB)
	_to(main, Config.HAMMER_FROM_TICKS)
	main.craft_many(at)
	check(inv.count_of(&"potion_healing") == made and inv.count_of(HERB) == herbs + int(made - 7 >= Config.STIR_POTIONS), "stirred once: one herb at most")
	# Left alone, and closed on.
	while panel.hammer != null:
		main._check_crafting()
	inv.add(HERB, 10, ItemDB.Grade.COMMON)
	main.craft_row(at)
	for i: int in Config.HAMMER_TICKS:
		main._check_crafting()
	check(panel.hammer == null, "left alone: cold")
	main.craft_row(at)
	main.close_crafting()
	check(panel.hammer == null and inv.count_of(&"potion_healing") == made + 2, "closed on: the potion is his")
	main.get_parent().remove_child(main)
	main.free()


func _check_session(role: NetSession.Role) -> void:
	var who: String = "host's own" if role == NetSession.Role.HOST else "guest"
	var main: Main = await _table()
	var p: Player = main.player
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
	bag.add(HERB, 30, ItemDB.Grade.COMMON)
	_answer(main, m, role)
	var panel: CraftingPanel = main.hud.crafting
	main.open_crafting(_at)
	var row: int = _row(main)
	if not check(row >= 0, "%s: the potion's row" % who):
		return
	var note: String = NamesKo.herb_left(HERB)
	for n: int in 3:
		main.craft_row(row)
		check_eq(_run(main, m, role), 1, "%s: one request" % who)
		_wait(main, s, Config.HAMMER_FROM_TICKS + 2)
		main.hud.clear_refusal()
		main.craft_row(row)
		check_eq(_run(main, m, role), 1, "%s: and the stir" % who)
		check_eq(main.hud.refused_now(), "", "%s: no refusal" % who)
		_wait(main, s, 2)
		check(bag.count_of(&"potion_healing") == n + 1 and m.stirred == (n + 1) % 3 and panel.stirred == m.stirred, "%s: both count the same (%d, %s)" % [who, m.stirred, m.ops_refused])
		check_eq(main.hud._note_texts.has(note), n == 2, "%s: the herb's note with the herb" % who)
	check(bag.count_of(HERB) == 30 - 6 + 1 and p.inventory.count_of(HERB) == 25, "%s: a herb is left, in his bag too" % who)
	_wait(main, s, Config.HAMMER_REST_TICKS)
	# A batch is one pot there as well.
	main.craft_many(row)
	var n: int = _run(main, m, role)
	check(n == Config.CRAFT_MANY and m.pot == n and (panel.hammer as Brew).potions == n, "%s: %d asked for, one pot" % [who, n])
	_wait(main, s, Config.HAMMER_FROM_TICKS + 2)
	main.craft_many(row)
	check_eq(_run(main, m, role), 1, "%s: stirred once" % who)
	_wait(main, s, 2)
	check(bag.count_of(HERB) == 25 - 2 * n + 1 and m.stirred == 2 and panel.stirred == 2, "%s: one herb of it" % who)
	# What its sender's machine cannot have judged so gives nothing.
	_wait(main, s, Config.HAMMER_REST_TICKS)
	main.craft_row(row)
	_run(main, m, role)
	var herbs: int = bag.count_of(HERB)
	for t: int in [1, Config.HAMMER_TICKS]:
		_wait(main, s, t)
		m.pot = 1
		var f: NetProtocol.InputFrame = Main.craft_request(Crafting.index_of(BREW), true)
		f.recipe = Crafting.index_of(BREW)
		_host._strike(m, f, Crafting.recipe(BREW))
		check(bag.count_of(HERB) == herbs and m.pot == 0, "%s: not in its moment: nothing" % who)
	_host._strike(m, Main.craft_request(Crafting.index_of(BREW), true), Crafting.recipe(BREW))
	check_eq(bag.count_of(HERB), herbs, "%s: nor with nothing in the pot" % who)
	# The host counts fewer than this machine, whatever became of one: nothing is said, and both come together again.
	m.stirred = 0
	panel.stirred = 2
	panel.hammer = null
	main.hud._note_texts.clear()
	var burst: Arena = main.arenas[Config.MAP_SURFACE]
	_host.arenas[Config.MAP_SURFACE] = burst
	for turn: int in 3:
		_wait(main, s, Config.HAMMER_REST_TICKS)
		main.craft_row(row)
		_run(main, m, role)
		_wait(main, s, Config.HAMMER_FROM_TICKS + 2)
		burst.bursts.clear()
		main.craft_row(row)
		_run(main, m, role)
		var told: Array[Arena.Burst] = burst.bursts.filter(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.WORKED)
		check(told.size() == 1 and roundi(told[0].radius) == BenchWork.Did.STIRRED and told[0].owner_id == m.player.get_instance_id(), "%s: the others are told of it" % who)
		_wait(main, s, Main.BLOW_WAIT_TICKS + 1)
		check_eq(main.hud._note_texts.has(note), turn == 2, "%s: stir %d: said only when the herb is there" % [who, turn + 1])
	check(m.stirred == 0 and panel.stirred == 0, "%s: and both count anew (%d, %d)" % [who, m.stirred, panel.stirred])
	main.net.role = NetSession.Role.OFFLINE
	main.get_parent().remove_child(main)
	main.free()
