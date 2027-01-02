extends "res://tests/base_test.gd"
## The villagers' tales (VillageTales): what the number of favours brings, the farmer's new scarecrow with a seed by it each morning, the smith's grindstone,
## and how each ends.

const NewWorldsTest := preload("res://tests/test_new_worlds.gd")
const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]

const GRIND_WORD: String = "숫돌은 물을 아끼지 말아야 합니다. 마른 돌은 날을 태웁니다."


func run() -> Array[String]:
	_check_numbers()
	_check_smith()
	for kind: int in KINDS:
		_check_mornings(kind)
	_check_end()
	_check_told()
	_check_words(&"farmer", "회복 약초 씨앗 3개")
	_check_words(&"smith", "등불 기둥 3개")
	_check_words(&"miller", "버섯 수프 3개")
	_check_words(&"innkeeper", "냄비 스튜 2개")
	_check_table_card()
	_check_scene()
	_check_hone()
	for kind: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		await _check_played(kind)
	for kind: int in KINDS:
		await _check_stone(kind)
		await _check_pinwheel(kind)
		await _check_table(kind)
	return failures


func _village(kind: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, kind)
	d.progress = WorldProgress.new()
	return d


## `n` favours, the last of them today if `today`.
func _with(n: int, today: bool = false) -> WorldProgress:
	var p: WorldProgress = WorldProgress.new()
	p.tales[&"farmer"] = n
	if today:
		p.served.append(&"farmer")
	return p


func _check_numbers() -> void:
	for n: int in range(0, 15):
		for today: bool in [false, true] as Array[bool]:
			var p: WorldProgress = _with(n, today)
			var stands: bool = n > 7 or n == 7 and not today
			check_eq(VillageTales.stands(p, &"farmer"), stands, "%d favours, today %s: the scarecrow" % [n, today])
			check_eq(VillageTales.chapter(p, &"farmer"), 0 if n < 3 or n >= 12 else (7 if stands else 3), "%d favours, today %s: what he has to tell" % [n, today])
		check_eq(VillageTales.gifts(&"farmer", n).size(), 2 if n == 12 else 0, "favour %d: gifts" % n)
	check(not VillageTales.stands(null, &"farmer") and VillageTales.chapter(null, &"farmer") == 0, "no progress: nothing")


## The smith's grindstone comes a favour later than the innkeeper's table (VillageTales.LATER): who served both each day sees each on a morning of its own. A
## world that was past the seventh as that began has it by the next one's dawn at the latest.
func _check_smith() -> void:
	var p: WorldProgress = WorldProgress.new()
	var came: Dictionary[StringName, int] = {}
	for day: int in range(2, 12):
		p.serve(&"innkeeper")
		p.serve(&"smith")
		check(not VillagerTalk.lines_for(&"smith", DayClock.Phase.DAY, p).has(GRIND_WORD) or VillageTales.stands(p, &"smith"), "day %d: he speaks of it only while it stands" % (day - 1))
		p.begin_day(day)
		for id: StringName in VillageTales.standing(p):
			if not came.has(id):
				came[id] = day
	check_eq(came, {&"innkeeper": 8, &"smith": 9} as Dictionary[StringName, int], "each on a morning of its own")
	check(VillagerTalk.lines_for(&"smith", DayClock.Phase.DAY, p).has(GRIND_WORD), "and he does speak of it")
	for n: int in range(7, 14):
		for today: bool in [false, true] as Array[bool]:
			p = WorldProgress.new()
			p.tales[&"smith"] = n - int(today)
			if today:
				p.serve(&"smith")
			check(VillageTales.stands(p, &"smith") == (n > 8 or n == 8 and not today), "%d favours, today %s: the grindstone" % [n, today])
			p.begin_day(2)
			if not VillageTales.stands(p, &"smith"):
				p.serve(&"smith")
				p.begin_day(3)
			check(VillageTales.stands(p, &"smith"), "%d favours in an older world, today %s: he has it" % [n, today])


## One seed by the scarecrow, on a tile that can be walked to, and never two.
func _check_mornings(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	var d: WorldData = _village(kind)
	var foot: Vector2 = VillageTales.foot(d, &"farmer")
	var spots: Array[Vector2i] = VillageTales.spots(d)
	if not check(foot.is_finite() and spots.size() == VillageTales.SPOTS, "%s: a place for it" % name):
		return
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	for c: Vector2i in spots:
		check(walk.has(c) and not VillageFavour._garden(d).has(c), "%s: %s can be walked to and is no plot" % [name, c])
	# where it is to be seen: before it, but in the river village on the path north of the wheat (south of it bushes and firs hide it)
	check_eq(spots[0] - Village.origin_of(d), Vector2i(3, 28) if kind == Village.Kind.RIVER else Vector2i(22, 26), "%s: the seed's tile" % name)
	check(not spots.has(Vector2i((foot / Config.TILE).floor())), "%s: never under it" % name)
	check(VillageTales.morning(d, 5).is_empty(), "%s: no favours, no seed" % name)
	d.progress = _with(7, true)
	check(VillageTales.morning(d, 5).is_empty(), "%s: not on the day itself" % name)
	d.progress = _with(7)
	var first: Array[EditLog.WorldEdit] = VillageTales.morning(d, 5)
	if not check(first.size() == 1 and first[0].drop.count == 1 and first[0].drop.cell() == spots[0], "%s: one, on the nearest" % name):
		return
	EditLog.apply_to_data(d, first[0])
	check(VillageTales.morning(d, 6).is_empty(), "%s: it lies there still: no other" % name)
	d.drops.clear()
	var second: Array[EditLog.WorldEdit] = VillageTales.morning(d, 6)
	check(second.size() == 1 and second[0].drop.item != first[0].drop.item, "%s: taken: the other kind the next morning" % name)
	for i: int in spots.size():
		d.set_value(WorldData.Layer.PLACEABLE, spots[i], WorldData.PLACEABLE_CHEST)
		var now: Array[EditLog.WorldEdit] = VillageTales.morning(d, 7)
		check(now.is_empty() if i == spots.size() - 1 else now.size() == 1 and now[0].drop.cell() == spots[i + 1], "%s: %d tiles built on" % [name, i + 1])
	var bare: WorldData = WorldData.new(Config.MAP_SIZE)
	bare.progress = _with(9)
	check(VillageTales.morning(bare, 5).is_empty() and VillageTales.spots(bare).is_empty(), "no village: none")


## The end: seeds with the silver, once; without room for them nothing changes hands and it can be done later.
func _check_end() -> void:
	var p: WorldProgress = _with(11)
	var r: VillagerTalk.Request = VillagerTalk.request(&"farmer", 5, 1, 0)
	var bag: Inventory = Inventory.new()
	bag.add(r.item, r.count)
	for i: int in bag.free_slots() - 1:
		bag.slots[bag.slots.find(null)] = ItemStack.new(&"sword", 1, 0)
	var before: int = bag.count_of(r.item)
	check_eq(VillagerTalk.hand_over(&"farmer", r, bag, p), VillagerTalk.WHY_FULL_GIFT, "room for the silver, none for both seeds: refused")
	check(bag.count_of(r.item) == before and bag.count_of(ItemDB.MONEY) == 0 and bag.count_of(&"seed_healing") == 0 and p.tale(&"farmer") == 11 and p.served.is_empty(),
		"and nothing has changed")
	bag.slots[bag.slots.size() - 2] = null
	check_eq(VillagerTalk.hand_over(&"farmer", r, bag, p), "", "with room: done")
	check(bag.count_of(&"seed_healing") == 3 and bag.count_of(&"seed_buff") == 3 and bag.count_of(ItemDB.MONEY) == r.reward and p.tale(&"farmer") == 12, "six seeds and the silver")
	p.served.clear()
	bag.slots[bag.slots.size() - 3] = null
	bag.add(r.item, r.count)
	check_eq(VillagerTalk.hand_over(&"farmer", r, bag, p), "", "the next favour")
	check_eq(bag.count_of(&"seed_healing"), 3, "the gift comes once")
	var other: WorldProgress = WorldProgress.new()
	other.tales[&"innkeeper"] = 11
	var wish: VillagerTalk.Request = VillagerTalk.request(&"innkeeper", 5, 1, 0)
	bag.clear()
	bag.add(wish.item, wish.count)
	check(VillagerTalk.hand_over(&"innkeeper", wish, bag, other).is_empty() and other.tale(&"innkeeper") == 12 and bag.count_of(Meal.STEW) == 2,
		"the innkeeper's end, for a world that waited for it too: two stews")
	other.tales[&"baker"] = 40
	check(VillageTales.most(&"baker") == 11 and other.serve(&"baker") and other.tale(&"baker") == 11, "one whose tale has no end yet waits before it, and comes back to it from past it")
	other.tales[&"miller"] = 11
	var iron: VillagerTalk.Request = VillagerTalk.request(&"miller", 5, 1, 0)
	bag.clear()
	bag.add(iron.item, iron.count)
	check(VillagerTalk.hand_over(&"miller", iron, bag, other).is_empty() and other.tale(&"miller") == 12 and bag.count_of(Meal.SOUP) == 3, "the miller's end: three soups")


func _says(v: VillagerTalk.Visit, p: WorldProgress, n: int) -> Array[String]:
	var out: Array[String] = []
	for i: int in n:
		out.append(v.talk(&"farmer", p, Inventory.new(), DayClock.Phase.DAY).text)
	return out


## Each part is told once, after the day's request; anew once the game was loaded; in a session too.
func _check_told() -> void:
	var begins: String = NamesKo.villager_tale(&"farmer", 3)
	var gives: String = NamesKo.villager_tale(&"farmer", 7)
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5)
	check(not _says(v, _with(2), 12).has(begins), "two favours: nothing of it")
	var p: WorldProgress = _with(3, true)
	check_eq(_says(v, p, 12).count(begins), 1, "three: he begins, once")
	check_eq(_says(v, p, 1).count(begins), 0, "and not again")
	check_eq(_says(VillagerTalk.Visit.new(5), p, 12).count(begins), 1, "after a load once more")
	check_eq(_says(VillagerTalk.Visit.new(5, false), p, 12).count(begins), 1, "in a session too")
	check(not _says(v, _with(7, true), 12).has(gives), "seven, today: it does not stand yet")
	check_eq(_says(v, _with(7), 12).count(gives), 1, "the next day he tells of it")
	var late: Array[String] = _says(VillagerTalk.Visit.new(5), _with(12), 30)
	check(not late.has(begins) and not late.has(gives) and not late.has(NamesKo.villager_tale(&"farmer", 12)), "all told: no part of it again")
	p = _with(11)
	var bag: Inventory = Inventory.new()
	var r: VillagerTalk.Request = v.open_request(&"farmer", p)
	v.talk(&"farmer", p, bag, DayClock.Phase.DAY)
	bag.add(r.item, r.count)
	var reply: VillagerTalk.Reply = v.talk(&"farmer", p, bag, DayClock.Phase.DAY)
	check(reply.ends and reply.gifts.size() == 2 and reply.text == NamesKo.villager_tale(&"farmer", 12), "the twelfth: its end in place of the thanks")


func _check_words(id: StringName, gift: String) -> void:
	for at: int in [3, 7, 12] if not gift.is_empty() else [3, 7]:
		var lines: PackedStringArray = SpeechBubble.lines_of(NamesKo.villager_tale(id, at))
		check(not lines.is_empty(), "%s: part %d is told" % [id, at])
		check(lines.size() <= 4 and " ".join(lines) == NamesKo.villager_tale(id, at), "%s: part %d fits four short lines: %d" % [id, at, lines.size()])
	check(SpeechBubble.lines_of(NamesKo.VILLAGER_BAG_FULL_GIFT).size() <= 4, "so does the full bag's")
	check(NamesKo.knows_refusal(VillagerTalk.WHY_FULL_GIFT), "and the refusal has words")
	check(VillageTales.gifts(id, 12).is_empty() == gift.is_empty() and (gift.is_empty() or NamesKo.paid(20, VillageTales.gifts(id, 12)).contains(gift)), "the note names the gift: %s" % gift)


## The day's turn at the grindstone: what it is good for, what it says no to without its turn being gone, and one a day.
func _check_hone() -> void:
	var p: WorldProgress = WorldProgress.new()
	var sword: ItemStack = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
	var full: int = sword.durability
	var no: Dictionary[String, ItemStack] = {VillageTales.WHY_HAND: null, VillageTales.WHY_PLAIN: ItemStack.new(&"sword", 1, 0), VillageTales.WHY_KEEN: ItemStack.new(&"sword_t1", 1, 0),
		VillageTales.WHY_BROKEN: ItemStack.new(&"sword_t1", 1, 0)}
	no[VillageTales.WHY_KEEN].tempered = Config.HAMMER_KEEPS
	no[VillageTales.WHY_BROKEN].durability = 0
	for why: String in no:
		check_eq(VillageTales.hone(p, no[why]), why, "refused: %s" % why)
	for id: StringName in [&"herb_healing", &"armor_t1", &"axe", &"hoe"] as Array[StringName]:
		var other: ItemStack = ItemStack.new(id, 1, 0)
		check(not VillageTales.hone(p, other).is_empty() and other.tempered == 0, "nor %s" % id)
	check_eq(p.marks, 0, "none of them took the day's turn")
	for id: StringName in ItemDB.ids():
		var it: ItemStack = ItemStack.new(id, 1, 0)
		check_eq(VillageTales.hone_refusal(p, it).is_empty(), it.def().kind == ItemDB.Kind.TOOL and it.max_durability() > 0, "%s: weapons and tools that wear, no other" % id)
		if VillageTales.hone_refusal(p, it).is_empty():  # what F does, how many uses with it, and in half the screen
			var says: String = NamesKo.honing(id)
			check(says.contains("%d번" % Config.HAMMER_KEEPS) and says.ends_with(NamesKo.item(id)) and not says.contains("{"), "its prompt: %s" % says)
			check(Hud.prompt_rect(GameSettings.action_label(&"interact"), says, Config.HOTBAR_SLOTS, Vector2i(480, 270)).size.x <= 240, "in half the screen: %s" % says)
	sword.tempered = 4
	check_eq(VillageTales.hone(p, sword), "", "a worn-in sword")
	check(sword.tempered == Config.HAMMER_KEEPS and sword.durability == full, "made up to ten, not added to; nothing mended")
	check_eq(VillageTales.hone(p, ItemStack.new(&"pickaxe_t1", 1, 0)), VillageTales.WHY_DONE, "once a day")
	for i: int in Config.HAMMER_KEEPS:
		Gear.use_wear(sword, 1)
	check(sword.tempered == 0 and sword.durability == full, "ten uses without wear")
	Gear.use_wear(sword, 1)
	check_eq(sword.durability, full - 1, "then it wears")
	p.mark(WorldProgress.MARK_LED)
	p.pass_time(DayClock.cycle() - 1, 0)
	check_eq(VillageTales.hone(p, sword), "", "a new dawn: again")
	for why: String in [VillageTales.WHY_DONE, VillageTales.WHY_HAND, VillageTales.WHY_PLAIN, VillageTales.WHY_BROKEN, VillageTales.WHY_KEEN] as Array[String]:
		check(NamesKo.knows_refusal(why), "it has words: %s" % why)


## Town3D knows the old scarecrow in its scene from the wheat round it, and leaves it out while the new one stands.
func _check_scene() -> void:
	check_eq(Village.layout(Village.Kind.RIVER).cam.depth, 1.0, "RIVER_AT is in tiles and in the scene's units alike")
	var t: Town3D = Town3D.new()
	var nodes: Array[Node3D] = [OmniLight3D.new(), MeshInstance3D.new(), MeshInstance3D.new(), MeshInstance3D.new()]
	for i: int in nodes.size():
		nodes[i].set_meta(&"of", "yard_wheat" if i < 3 else "yard_hay")
		nodes[i].position = Vector3(-25.5, 0.0, 9.0) if i == 1 else Vector3(VillageTales.RIVER_AT[&"farmer"].x, 0.0, VillageTales.RIVER_AT[&"farmer"].y)
	var pieces: Array[Town3D.Piece] = []
	for n: Node3D in nodes:
		pieces.append(t._piece(n))
	check(t.scarecrow == pieces[2], "the mesh in the wheat in its place, no light, no wheat beside it, nothing else there")
	t._tier = 0
	check(pieces.all(func(p: Town3D.Piece) -> bool: return t._due(p)), "it stands")
	t._scarecrow_gone = true
	check(pieces.all(func(p: Town3D.Piece) -> bool: return t._due(p) == (p != t.scarecrow)), "and goes alone")
	for n: Node3D in nodes:
		n.free()
	t.free()


## In the game: the seventh favour today, the dawn, the scarecrow in the old one's place, its seed and the note; then an ordinary dawn.
func _check_played(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	Village.new_kind = kind
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	var yard: VillageView = main.world.village
	var olds: Array[VillageView.Part] = yard._parts.filter(func(part: VillageView.Part) -> bool: return part.spec != null and part.spec.what == &"scare")
	check_eq(olds.size(), 0 if kind == Village.Kind.RIVER else 1, "%s: the old one among the pieces" % name)
	var look: Callable = func() -> void:
		main._feast_wait = 0
		main.step_folk()
	p.tales[&"farmer"] = 6
	p.serve(&"farmer")
	look.call()
	check(not yard.tale_things.has(&"farmer") and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible), "%s: the old one stands that day" % name)
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	main.step_day()
	look.call()
	var at: Vector2 = VillageTales.foot(d, &"farmer")
	check(yard.tale_things.has(&"farmer") and yard.tale_things[&"farmer"].position == at and olds.all(func(part: VillageView.Part) -> bool: return not part.node.visible), "%s: the new one in its place" % name)
	check_eq(_seeds(d), 1, "%s: and a seed" % name)
	check(Cards3D.bodies().has((yard.tale_things[&"farmer"].get_child(0) as Sprite2D).texture) and Solids3D.mesh(&"scarecrow", "props") != null, "%s: a solid stands for its picture" % name)
	var said: String = NamesKo.tale_new(&"farmer", at - main.player.sim_position)
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	check(_told(main).has(said), "%s: the morning tells of it: %s" % [name, said])
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.step_day()
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	look.call()
	check(_seeds(d) == 1 and not _told(main).has(said) and yard.tale_things.has(&"farmer"), "%s: the next dawn no second seed, no second note" % name)
	d.drops.clear()
	p.tales.clear()
	look.call()
	check(not yard.tale_things.has(&"farmer") and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible), "%s: a world without the favours: the old one" % name)
	main.put_test_tale(&"farmer")
	look.call()
	check(_seeds(d) == 1 and yard.tale_things.has(&"farmer") and Aim.feet_cell(main.player.sim_position).distance_to(VillageTales.spots(d)[0]) < 1.5, "%s: --test-scarecrow" % name)
	yard.tales_held = [&"farmer"]  # Town3D has an old one it does not know
	look.call()
	check(not yard.tale_things.has(&"farmer"), "%s: never two" % name)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## In the game: the smith's grindstone from the dawn after the seventh favour, in the old one's place where there was one, and F at it.
func _check_stone(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	Village.new_kind = kind
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	var yard: VillageView = main.world.village
	var me: Player = main.player
	var olds: Array[VillageView.Part] = yard._parts.filter(func(part: VillageView.Part) -> bool: return part.spec != null and part.spec.what == &"grind")
	check_eq(olds.size(), 0 if kind == Village.Kind.RIVER else 1, "%s: the old one among the pieces" % name)
	var look: Callable = func() -> void:
		main._feast_wait = 0
		main.step_folk()
	p.tales[&"smith"] = VillageTales.gives(&"smith")
	look.call()
	check(VillageTales.tiles(d, &"smith").is_empty() and yard.tale_tiles.is_empty(), "%s: no smithy, no grindstone" % name)
	p.altar_tier = 1
	main.raise_village(true)
	p.tales[&"smith"] = VillageTales.gives(&"smith") - 1
	p.serve(&"smith")
	look.call()
	check(not yard.tale_things.has(&"smith") and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible), "%s: the old one stands that day" % name)
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	main.step_day()
	look.call()
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	var at: Vector2 = VillageTales.foot(d, &"smith")
	check(yard.tale_things.has(&"smith") and yard.tale_things[&"smith"].position == at and olds.all(func(part: VillageView.Part) -> bool: return not part.node.visible), "%s: the new one in its place" % name)
	check(_told(main).has(NamesKo.tale_new(&"smith", at - me.sim_position)) and not yard.tale_things.has(&"farmer"), "%s: the morning tells of it, and of no other" % name)
	check(Cards3D.bodies().has((yard.tale_things[&"smith"].get_child(0) as Sprite2D).texture) and Solids3D.mesh(&"grindstone", "props") != null, "%s: a solid stands for its picture" % name)
	var tiles: Array[Vector2i] = []
	for c: Vector2i in yard.tale_tiles.keys():
		tiles.append(c - Village.origin_of(d))
	var want: Dictionary[int, Array] = {Village.Kind.OAK: [Vector2i(34, 32)], Village.Kind.NEAR: [Vector2i(35, 29), Vector2i(36, 29)], Village.Kind.RIVER: [Vector2i(53, 21)]}
	check(tiles == want[kind], "%s: its tiles: %s" % [name, tiles])
	check(VillageTales.tiles(d, &"smith").all(func(c: Vector2i) -> bool: return Movement.is_blocked(d, c) == (kind != Village.Kind.RIVER)), "%s: it shuts no tile that was open" % name)
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	check(yard.tale_tiles.keys().all(func(c: Vector2i) -> bool: return walk.has(c + Vector2i.DOWN)), "%s: one can stand before it" % name)
	main.put_test_tale(&"smith")
	look.call()
	var cell: Vector2i = Aim.target_cell(me.sim_position, me.aim_sector)
	check(yard.tale_tiles.keys().has(cell) and main._pressed(me, cell) == FKey.Does.GRINDSTONE, "%s: --test-grindstone: before it, F is its" % name)
	check_ne(FKey.press(me, cell), FKey.Does.GRINDSTONE, "%s: none shown: not its" % name)
	var inv: Inventory = me.inventory
	var here: ItemStack = inv.selected_stack()
	check_eq(main.prompt_for(me)[1], NamesKo.GRINDSTONE, "%s: with the first sword it only says what it is" % name)
	check(main.pick_up() and p.marks == 0, "%s: F with it is refused" % name)
	inv.slots[inv.selected] = ItemStack.new(&"sword_t1", 1, 0)
	check_eq(main.prompt_for(me)[1], NamesKo.honing(&"sword_t1"), "%s: with one that wears, what F does" % name)
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	check(main.pick_up() and inv.selected_stack().tempered == Config.HAMMER_KEEPS and p.marked(WorldProgress.MARK_HONED), "%s: F: honed" % name)
	check(main.hud._note_texts.has(NamesKo.hammered(&"sword_t1")), "%s: and a note says so" % name)
	inv.selected_stack().tempered = 0
	check(main.pick_up() and inv.selected_stack().tempered == 0 and main.prompt_for(me)[1] == NamesKo.GRINDSTONE, "%s: once a day" % name)
	# A session's guest: the host is asked, and nothing is said before the bag has it (SessionHost._hone: tests/test_net_day.gd).
	p.marks = 0
	main.net.role = NetSession.Role.CLIENT
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	check(main.pick_up() and main.pick_up() and main.net.local_ops.size() == 1 and main.net.local_ops[0].thing and main.net.local_ops[0].op == NetProtocol.Op.HAND,
		"%s: in a session the host is asked, once" % name)
	main._await_hone()
	check(inv.selected_stack().tempered == 0 and p.marks == 0 and main.hud._note_texts.is_empty(), "%s: nothing yet" % name)
	inv.selected_stack().tempered = Config.HAMMER_KEEPS
	main._await_hone()
	check(p.marked(WorldProgress.MARK_HONED) and main.hud._note_texts.count(NamesKo.hammered(&"sword_t1")) == 1, "%s: the bag has it: the note" % name)
	p.marks = 0  # one who left and came back: his copy does not know
	inv.selected_stack().tempered = 0
	main.pick_up()
	main._ticks_run += Main.BLOW_WAIT_TICKS
	main._await_hone()
	check_eq(main.hud.refused_now(), NamesKo.REFUSED_ANY, "%s: no answer: not now, and no guess why" % name)
	main.net.local_ops.clear()
	main.net.role = NetSession.Role.OFFLINE
	inv.slots[inv.selected] = here
	me.carrying_altar = true
	check_ne(main._pressed(me, cell), FKey.Does.GRINDSTONE, "%s: not with the altar in his arms" % name)
	me.carrying_altar = false
	var was: int = d.get_value(WorldData.Layer.PLACEABLE, cell)
	d.set_value(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_ALTAR)
	check_ne(main._pressed(me, cell), FKey.Does.GRINDSTONE, "%s: the altar on its tile: F is the altar's" % name)
	d.set_value(WorldData.Layer.PLACEABLE, cell, was)
	check_eq(main._pressed(me, cell), FKey.Does.GRINDSTONE, "%s: and its again" % name)
	p.tales.clear()
	look.call()
	check(yard.tale_tiles.keys().is_empty() and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible) and main._pressed(me, cell) != FKey.Does.GRINDSTONE,
		"%s: a world without the favours: the old one, and F is nothing's" % name)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## In the game: the miller's pinwheel from the dawn after the seventh favour, what F there tells, and his thanks, which tell of the morning after that then.
func _check_pinwheel(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	Village.new_kind = kind
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	var yard: VillageView = main.world.village
	var me: Player = main.player
	p.altar_tier = 2
	main.raise_village(true)
	main.put_test_tale(&"miller")
	main.step_folk()
	var its: Array[Vector2i] = VillageTales.tiles(d, &"miller")
	var l: Village.Layout = Village.layout_of(d)
	check_eq(yard.tale_tiles, {its[0]: &"miller"} as Dictionary[Vector2i, StringName] if its.size() == 1 else {} as Dictionary[Vector2i, StringName], "%s: its tile, and no other thing's" % name)
	if not check(its.size() == 1 and yard.tale_things.has(&"miller"), "%s: it stands" % name):
		return
	var v: Vector2i = its[0] - Village.origin_of(d)
	var want: Dictionary[int, Vector2i] = {Village.Kind.OAK: Vector2i(39, 9), Village.Kind.NEAR: Vector2i(15, 21), Village.Kind.RIVER: Vector2i(19, 14)}
	check_eq(v, want[kind], "%s: there" % name)
	check(not Movement.is_blocked(d, its[0]) and not l.ways.has(v) and not l.covered.has(v) and not l.plot_at.has(v) and not l.soil.has(v), "%s: open, in nobody's way, in sight" % name)
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	check(walk.has(its[0]), "%s: one can come to it" % name)
	check(Cards3D.bodies().has((yard.tale_things[&"miller"].get_child(0) as Sprite2D).texture) and Solids3D.mesh(&"pinwheel", "props") != null
		and Solids3D.mesh(&"pinwheel_sails", "props") != null, "%s: solids stand for it and its sails" % name)
	var cell: Vector2i = Aim.target_cell(me.sim_position, me.aim_sector)
	check(cell == its[0] and main.prompt_for(me)[1] == NamesKo.PINWHEEL, "%s: --test-pinwheel: before it, F is its" % name)
	var told: Dictionary[String, bool] = {}
	for day: int in range(1, 40):
		p.day = day
		main.hud._note_texts.clear()
		main.hud._kept_back.clear()
		main.hud._note_until.clear()
		check(main.pick_up() and main.pick_up() and main.hud._note_texts == PackedStringArray([NamesKo.PINWHEEL_SAYS[Weather.kind_of(d.world_seed, day + 1, 0)]]), "%s, day %d: tomorrow's, once however often he looks" % [name, day])
		told[main.hud._note_texts[0]] = true
	check_eq(told.size(), 4, "%s: each weather comes" % name)
	p.day = 5
	check_eq(VillageFavour.words(&"miller", d, null, 5, Vector2.ZERO, "paladin", 0), NamesKo.FAVOUR_WEATHER_AFTER[Weather.kind_of(d.world_seed, 7, 0)], "%s: his thanks tell of the day after" % name)
	p.serve(&"miller")
	p.tales[&"miller"] = VillageTales.GIVES
	check_eq(VillageFavour.words(&"miller", d, null, 5, Vector2.ZERO, "paladin", 0), NamesKo.FAVOUR_WEATHER[Weather.kind_of(d.world_seed, 6, 0)], "%s: on the seventh's own day, tomorrow's: it does not stand yet" % name)
	main._feast_wait = 0
	main.step_folk()
	check(yard.tale_tiles.is_empty() and not yard.tale_things.has(&"miller") and main._pressed(me, cell) != FKey.Does.PINWHEEL, "%s: nor is F its" % name)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


## The card of the innkeeper's table: a line for each who lives there, whatever they want.
func _check_table_card() -> void:
	var d: WorldData = _village(Village.Kind.OAK)
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5, true, d)
	var bag: Inventory = Inventory.new()
	var c: InfoCard.Content = InfoCard.of_table(v, d.progress, bag)
	check_eq(c.blocks.size(), 3, "before the first tier the farmer alone lives there: two rows and how")
	d.progress.served.append(&"farmer")
	check_eq(InfoCard.of_table(v, d.progress, bag).blocks.size(), 1, "and one with nobody waiting")
	d.progress.served.clear()
	# Two that want the same thing: what is in the bag is counted once.
	d.progress.altar_tier = 2
	d.progress.day_tier = 2
	NewWorldsTest.put(d, Village.raise_edits(d, 2))
	d.progress.served.append_array([&"innkeeper", &"smith"] as Array[StringName])
	var one: VillagerTalk.Request = null
	var other: VillagerTalk.Request = null
	for day: int in range(1, 200):
		d.progress.day = day
		one = v.open_request(&"farmer", d.progress)
		other = v.open_request(&"miller", d.progress)
		if one != null and other != null and one.item == other.item:
			break
	if check(one != null and other != null and one.item == other.item, "setup: a day the farmer and the miller want the same"):
		bag.add(one.item, one.count + 1)
		var said: Array[String] = []
		for row: Array in InfoCard.of_table(v, d.progress, bag).blocks:
			said.append(" ".join(row.map(func(seg: Array) -> String: return str(seg[0]))).strip_edges())
		check(said.has(NamesKo.wanted_of(one.item, one.count, one.count)) and said.has(NamesKo.wanted_of(other.item, 1, other.count)), "the second has what the first leaves: %s" % [said])
	for id: StringName in Config.VILLAGER_REQUESTS:
		for row: Array in Config.VILLAGER_REQUESTS[id]:
			var most: int = row[3]
			var each: int = row[4]
			var item: StringName = row[0]
			var wide: InfoCard.Content = InfoCard.Content.new(NamesKo.BOARD)
			wide.blocks.append([[NamesKo.villager(id), UiText.INK], [NamesKo.BOARD_PAYS.format({"money": most * each}), UiText.DIM]])
			wide.blocks.append([["", UiText.INK], [NamesKo.wanted_of(item, most, most), UiText.INK]])
			check(InfoCard.rows_of(wide).size() == 2, "%s, %s: two rows" % [id, item])


## The notes that stand and the words that wait to be said (Hud.note_while), as they are now.
static func _told(main: Main) -> Array:
	return Array(main.hud._note_texts) + main.hud._kept_back.map(main.hud._words_of).filter(func(t: String) -> bool: return not t.is_empty())


## In the game: the innkeeper's table from the dawn after the seventh favour, on tiles that were shut before, and F at it.
func _check_table(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	Village.new_kind = kind
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	main.set_physics_process(false)
	var d: WorldData = main.world.data
	var p: WorldProgress = main.world_progress()
	var yard: VillageView = main.world.village
	var me: Player = main.player
	var olds: Array[VillageView.Part] = yard._parts.filter(func(part: VillageView.Part) -> bool: return part.spec != null and part.spec.what == &"table")
	p.altar_tier = 0
	check(VillageTales.tiles(d, &"innkeeper").is_empty(), "%s: no inn, no table" % name)
	p.altar_tier = 2
	p.day_tier = 2
	main.raise_village(true)
	var shut: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE].duplicate()
	main.put_test_tale(&"innkeeper")
	main.day_clock.set_ticks(VillagerTalk.LATE_AT)  # all of them know by now what they want
	main.step_folk()
	check(d.layers[WorldData.Layer.PLACEABLE] == shut, "%s: no tile of the world changes for it" % name)
	var its: Array[Vector2i] = VillageTales.tiles(d, &"innkeeper")
	check(its.size() >= 2 and its.all(func(c: Vector2i) -> bool: return Movement.is_blocked(d, c) and yard.tale_tiles.get(c, &"") == &"innkeeper"), "%s: its tiles, all shut: %s" % [name, its])
	var new_one: bool = kind == Village.Kind.OAK
	check(yard.tale_things.has(&"innkeeper") == new_one and yard.tales_on.has(&"innkeeper"), "%s: a new table: %s" % [name, new_one])
	check(olds.size() == (0 if kind == Village.Kind.RIVER else 1) and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible != new_one), "%s: the old one stands or goes" % name)
	if new_one:
		check(Cards3D.bodies().has((yard.tale_things[&"innkeeper"].get_child(0) as Sprite2D).texture) and Solids3D.mesh(&"long_table", "props") != null, "%s: a solid stands for it" % name)
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0]))
	check(walk.has(Aim.feet_cell(me.sim_position)), "%s: one can come to it" % name)
	var cell: Vector2i = Aim.target_cell(me.sim_position, me.aim_sector)
	check(its.has(cell) and main.prompt_for(me)[1] == NamesKo.TABLE, "%s: --test-long-table: before it, F is its" % name)
	p.served.append(&"smith")
	me.inventory.clear()
	var wish: VillagerTalk.Request = main.visit.open_request(&"farmer", p)
	me.inventory.add(wish.item, wish.count)
	check(main.pick_up() and main.hud.board != null, "%s: F: the card" % name)
	var lines: Array[String] = []
	for row: Array in InfoCard.rows_of(main.hud.board):
		lines.append(" ".join(row.map(func(seg: Array) -> String: return str(seg[1]))))
	check_eq(lines.size(), 8, "%s: two rows for each who waits, one for who has it, and how: %s" % [name, lines])
	check(main.prompt_for(me)[1] == NamesKo.TABLE_SHUT, "%s: F shuts it now" % name)
	check(lines[1].contains("%d/%d" % [wish.count, wish.count]) and lines[0].contains(NamesKo.BOARD_PAYS.format({"money": wish.reward})) and lines[4].contains(NamesKo.BOARD_DONE), "%s: what is in the bag, what it pays, who has it" % name)
	check_eq(main.visit.errands(p).map(func(e: VillagerTalk.Errand) -> int: return e.who.size()).reduce(func(a: int, b: int) -> int: return a + b, 0), 3, "%s: the three are as good as told" % name)
	check(main.visit.brings(&"farmer", p, me.inventory), "%s: the farmer's can be handed over at once" % name)
	main.step_folk()
	check(main.hud.board != null and main.hud.card_now() == main.hud.board, "%s: it stays" % name)
	check(main.pick_up() and main.hud.board == null, "%s: F again: away" % name)
	main.hud.set_open(true)
	main.step_folk()
	check(main.hud.board == null, "%s: the bag open: away" % name)
	check(main.pick_up() and main.hud.board != null and not main.hud.open, "%s: and again, over the bag" % name)
	var by: Vector2 = me.sim_position
	me.teleport(by + Vector2(0, 6 * Config.TILE))
	main.step_folk()
	check(main.hud.board == null, "%s: gone from it: away" % name)
	p.tales.clear()
	main._feast_wait = 0
	main.step_folk()
	check(not yard.tale_tiles.values().has(&"innkeeper") and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible), "%s: a world without the favours: as it was" % name)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


func _seeds(d: WorldData) -> int:
	return d.drops.values().filter(func(e: WorldData.Drop) -> bool: return VillageTales.SEEDS.has(e.item)).size()
