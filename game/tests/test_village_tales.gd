extends "res://tests/base_test.gd"
## The farmer's tale (VillageTales): what the number of his favours brings, his new scarecrow with a seed by it each morning, and its end.

const KINDS: Array[int] = [Village.Kind.OAK, Village.Kind.NEAR, Village.Kind.RIVER]


func run() -> Array[String]:
	_check_numbers()
	for kind: int in KINDS:
		_check_mornings(kind)
	_check_end()
	_check_told()
	_check_words()
	_check_scene()
	for kind: int in [Village.Kind.OAK, Village.Kind.RIVER] as Array[int]:
		await _check_played(kind)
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
			check_eq(VillageTales.stands(p, &"farmer", false), n >= 7, "%d favours: in a session it goes by the number alone" % n)
			check_eq(VillageTales.chapter(p, &"farmer"), 0 if n < 3 or n >= 12 else (7 if stands else 3), "%d favours, today %s: what he has to tell" % [n, today])
		check_eq(VillageTales.gifts(&"farmer", n).size(), 2 if n == 12 else 0, "favour %d: gifts" % n)
	check(not VillageTales.stands(null, &"farmer") and VillageTales.chapter(null, &"farmer") == 0, "no progress: nothing")


## One seed by the scarecrow, on a tile that can be walked to, and never two.
func _check_mornings(kind: int) -> void:
	var name: String = Village.Kind.keys()[kind]
	var d: WorldData = _village(kind)
	var foot: Vector2 = VillageTales.scarecrow_foot(d)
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
	other.tales[&"smith"] = 11
	var iron: VillagerTalk.Request = VillagerTalk.request(&"smith", 5, 1, 0)
	bag.clear()
	bag.add(iron.item, iron.count)
	check(VillagerTalk.hand_over(&"smith", iron, bag, other).is_empty() and other.tale(&"smith") == 12, "one with no tale yet: as ever")


func _says(v: VillagerTalk.Visit, p: WorldProgress, n: int) -> Array[String]:
	var out: Array[String] = []
	for i: int in n:
		out.append(v.talk(&"farmer", p, Inventory.new(), DayClock.Phase.DAY).text)
	return out


## Each part is told once, after the day's request; anew once the game was loaded; never in a session.
func _check_told() -> void:
	var begins: String = NamesKo.villager_tale(&"farmer", 3)
	var gives: String = NamesKo.villager_tale(&"farmer", 7)
	var v: VillagerTalk.Visit = VillagerTalk.Visit.new(5)
	check(not _says(v, _with(2), 12).has(begins), "two favours: nothing of it")
	var p: WorldProgress = _with(3, true)
	check_eq(_says(v, p, 12).count(begins), 1, "three: he begins, once")
	check_eq(_says(v, p, 1).count(begins), 0, "and not again")
	check_eq(_says(VillagerTalk.Visit.new(5), p, 12).count(begins), 1, "after a load once more")
	check_eq(_says(VillagerTalk.Visit.new(5, false), p, 12).count(begins), 0, "not in a session")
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


func _check_words() -> void:
	for at: int in [3, 7, 12] as Array[int]:
		var lines: PackedStringArray = SpeechBubble.lines_of(NamesKo.villager_tale(&"farmer", at))
		check(lines.size() <= 4 and " ".join(lines) == NamesKo.villager_tale(&"farmer", at), "part %d fits four short lines: %d" % [at, lines.size()])
	check(SpeechBubble.lines_of(NamesKo.VILLAGER_BAG_FULL_GIFT).size() <= 4, "so does the full bag's")
	check(NamesKo.knows_refusal(VillagerTalk.WHY_FULL_GIFT), "and the refusal has words")
	check(NamesKo.tale_gift(VillageTales.gifts(&"farmer", 12)).contains("회복 약초 씨앗 3개"), "the note names the gift")


## Town3D knows the old scarecrow in its scene from the wheat round it, and leaves it out while the new one stands.
func _check_scene() -> void:
	check_eq(Village.layout(Village.Kind.RIVER).cam.depth, 1.0, "RIVER_AT is in tiles and in the scene's units alike")
	var t: Town3D = Town3D.new()
	var nodes: Array[Node3D] = [OmniLight3D.new(), MeshInstance3D.new(), MeshInstance3D.new(), MeshInstance3D.new()]
	for i: int in nodes.size():
		nodes[i].set_meta(&"of", "yard_wheat" if i < 3 else "yard_hay")
		nodes[i].position = Vector3(-25.5, 0.0, 9.0) if i == 1 else Vector3(VillageTales.RIVER_AT.x, 0.0, VillageTales.RIVER_AT.y)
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
	check(yard.scarecrow == null and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible), "%s: the old one stands that day" % name)
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.hud._note_texts.clear()
	main.step_day()
	look.call()
	var at: Vector2 = VillageTales.scarecrow_foot(d)
	check(yard.scarecrow != null and yard.scarecrow.position == at and olds.all(func(part: VillageView.Part) -> bool: return not part.node.visible), "%s: the new one in its place" % name)
	check_eq(_seeds(d), 1, "%s: and a seed" % name)
	check(Cards3D.bodies().has((yard.scarecrow.get_child(0) as Sprite2D).texture) and Solids3D.mesh(&"scarecrow", "props") != null, "%s: a solid stands for its picture" % name)
	var said: String = NamesKo.scarecrow_new(at - main.player.sim_position)
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	check(main.hud._note_texts.has(said), "%s: the morning tells of it: %s" % [name, said])
	main.hud._note_texts.clear()
	main.day_clock.set_ticks(DayClock.cycle() - 1)
	main.step_day()
	main._note_daylight(DayClock.Phase.DAWN, DayClock.Phase.DAY)
	look.call()
	check(_seeds(d) == 1 and not main.hud._note_texts.has(said) and yard.scarecrow != null, "%s: the next dawn no second seed, no second note" % name)
	d.drops.clear()
	p.tales.clear()
	look.call()
	check(yard.scarecrow == null and olds.all(func(part: VillageView.Part) -> bool: return part.node.visible), "%s: a world without the favours: the old one" % name)
	main.put_test_scarecrow()
	look.call()
	check(_seeds(d) == 1 and yard.scarecrow != null and Aim.feet_cell(main.player.sim_position).distance_to(VillageTales.spots(d)[0]) < 1.5, "%s: --test-scarecrow" % name)
	yard.scarecrow_held = true  # Town3D has an old one it does not know
	look.call()
	check(yard.scarecrow == null, "%s: never two" % name)
	main.queue_free()
	await await_frames(1)
	Village.new_kind = Village.Kind.NONE


func _seeds(d: WorldData) -> int:
	return d.drops.values().filter(func(e: WorldData.Drop) -> bool: return VillageTales.SEEDS.has(e.item)).size()
