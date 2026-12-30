extends "res://tests/base_test.gd"
## The buried room (docs/design/foes.md, 발굴 6): on every seed one closed place in the rock people can dig their way to, opened whole by the strike that
## breaks into it (any class, the miner's 3x3, a full bag and ground), by none where its rock is gone or built over; what the ore sense and the first
## blow near it tell; its floor; and the same ground at a host's guest.

const NetMapsTest := preload("res://tests/test_net_maps.gd")
const MiningTest := preload("res://tests/test_mining.gd")
const SEEDS: int = 60


func run() -> Array[String]:
	Mining.crystals_on = false
	_check_places()
	_check_opens()
	_check_not()
	_check_full()
	_check_sensed()
	_check_floor()
	await _check_rings()
	await _check_session()
	await _check_main()
	Mining.crystals_on = true
	return failures


static func _dungeon(s: int, by: DungeonSet = DungeonSet.OLD) -> WorldData:
	return DungeonGen.build(s, by.sizes[Config.MAP_DUNGEON], Config.MAP_DUNGEON)[0]


## The tiles walked to from the arrival now.
static func _walked(d: WorldData) -> Dictionary[Vector2i, int]:
	return Arena.arrival_distances(d)


func _check_places() -> void:
	var seen: Dictionary[DungeonSet, int] = {}
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		for s: int in range(1, SEEDS + 1):
			var name_of: String = "seed %d, %s" % [s, by.sizes[Config.MAP_DUNGEON]]
			var d: WorldData = _dungeon(s, by)
			var at: Rect2i = BuriedRoom.site(d)
			if not check(at.size == BuriedRoom.SIZE and BuriedRoom.sealed(d) and not BuriedRoom.is_open(d), "%s: a closed room" % name_of):
				continue
			for c: Vector2i in BuriedRoom.cells(at.grow(1)):
				check(Walls.kind_at(d, c) == Walls.KIND_ROCK and (not at.has_point(c) or Walls.ore_at(d, c) == Walls.ORE_NONE), "%s: plain rock at %s" % [name_of, c])
			var ore: Vector2i = QuietRooms.of(s, d.size, Config.MAP_DUNGEON).buried_ore
			check(Walls.ore_at(d, ore) != Walls.ORE_NONE and not at.has_point(ore) and BuriedRoom.touches(at, ore), "%s: ore in the rock round it" % name_of)
			check(not BossRoom.for_seed(s, d.size).room.grow(QuietRooms.BURIED_NEAR).intersects(at), "%s: clear of the leader's room" % name_of)
			var steps: Dictionary[Vector2i, int] = _walked(d)
			var near: Array = BuriedRoom.cells(at.grow(QuietRooms.BURIED_NEAR)).filter(func(c: Vector2i) -> bool: return steps.has(c))
			check(not near.is_empty() and near.all(func(c: Vector2i) -> bool: return steps[c] >= by.spawn_from), "%s: near the way, and not near the arrival" % name_of)
			seen[by] = seen.get(by, 0) + int(DungeonGen.STEPS.any(func(way: Vector2i) -> bool: return not Walls.is_wall(d, ore + way)))
		check(seen[by] >= SEEDS * 9 / 10, "%s: the ore is in sight on nearly every seed (%d of %d)" % [by.sizes[Config.MAP_DUNGEON], seen[by], SEEDS])
	var second: WorldData = DungeonGen.build(1, Config.DUNGEON2_SIZE, Config.MAP_DUNGEON2)[0]
	check(not BuriedRoom.site(second).has_area(), "none in the second dungeon")
	check(not BuriedRoom.site(WorldData.new(Config.DUNGEON_SIZE)).has_area(), "nor on the surface")
	check(not BuriedRoom.sealed(MiningTest._cave(Config.DUNGEON_SIZE, [])), "nor in rock that is not this seed's")


## What is aimed at for the ore from there: it, or its face.
static func _aim(d: WorldData) -> Vector2i:
	var ore: Vector2i = QuietRooms.of(d.world_seed, d.size, d.map_id).buried_ore
	return ore if WorldItems.in_reach(BuriedRoom.stand_for_test(d), ore) else ore + Vector2i(0, 1)


## `class_id` digs at the ore from where it is in sight until the room is open; the strikes it took (0: it never opened). `d` takes the edits.
func _dig(d: WorldData, class_id: String, inv: Inventory, last: Array[Mining.Result]) -> int:
	var feet: Vector2 = BuriedRoom.stand_for_test(d)
	for n: int in range(1, 20):
		var r: Mining.Result = Mining.strike(d, feet, class_id, inv, _aim(d))
		MiningTest._apply(d, r)
		last.assign([r])
		if BuriedRoom.is_open(d):
			return n
	return 0


func _check_opens() -> void:
	var straight: int = 0
	for by: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		for s: int in range(1, 13):
			for class_id: String in ["miner", "paladin"] as Array[String]:
				var d: WorldData = _dungeon(s, by)
				var at: Rect2i = BuriedRoom.site(d)
				var ore: Vector2i = QuietRooms.of(s, d.size, Config.MAP_DUNGEON).buried_ore
				if class_id != "miner" and Walls.ore_at(d, ore) != Walls.ORE_COPPER or not Aim.feet_cell(BuriedRoom.stand_for_test(d)).distance_to(ore) < 3.0:
					continue
				var name_of: String = "seed %d, %s, %s" % [s, d.size, class_id]
				var inv: Inventory = Inventory.new()
				var last: Array[Mining.Result] = []
				var hits: int = Config.WALL_HITS_COPPER if Walls.ore_at(d, ore) == Walls.ORE_COPPER else Config.WALL_HITS_IRON
				var before: int = Walls.wall_cells(d).size()
				var ore_over: bool = BuriedRoom.in_side(at, ore) and Walls.ore_at(d, ore - Vector2i(0, 1)) != Walls.ORE_NONE  # that is dug first
				var over: int = int(BuriedRoom.in_side(at, ore) and not ore_over)
				straight += int(not ore_over)
				var strikes: int = _dig(d, class_id, inv, last)
				if class_id == "paladin":
					check_eq(strikes, hits, "%s: opened by the blow that breaks the ore" % name_of)
					check_eq(inv.count_of(&"ore_copper"), 1, "%s: which gives its ore" % name_of)
					check(inv.count_of(Config.MINED_ROCK_ITEM) == 0 and last[0].broken.size() == 1, "%s: and no stone for the rock that fell in: not dug by him" % name_of)
					check_eq(Walls.wall_cells(d).size(), before - 1 - over - BuriedRoom.cells(at).size(), "%s: nothing else is gone" % name_of)
				elif not check(strikes > 0, "%s: opened" % name_of):
					continue
				while Walls.is_wall(d, ore):  # the miner's blow broke softer rock beside it first
					MiningTest._apply(d, Mining.strike(d, BuriedRoom.stand_for_test(d), class_id, inv, _aim(d)))
				var steps: Dictionary[Vector2i, int] = _walked(d)
				for y: int in range(at.position.y + 1, at.end.y):
					for x: int in range(at.position.x, at.end.x):
						check(steps.has(Vector2i(x, y)) or ore_over, "%s: walked into at %d,%d" % [name_of, x, y])
				var items: Array[StringName] = []
				for id: int in d.drops:
					var lies: WorldData.Drop = d.drops[id]
					items.append(lies.item)
					check(at.has_point(lies.cell()) and Movement.can_stand(d, Arena.spawn_feet(lies.cell())) and not BuriedRoom.relics(d).has(lies.cell()),
						"%s: %s on free floor" % [name_of, lies.item])
				items.sort()
				check(items.size() == 4 and items.count(&"ore_iron") == 2 and items.has(&"pickaxe") and Element.CRYSTALS.any(func(c: StringName) -> bool: return items.has(c)),
					"%s: a crystal, two iron ores and his pickaxe (%s)" % [name_of, items])
				check(BuriedRoom.sensed(d, BuriedRoom.stand_for_test(d)).is_empty(), "%s: open, the ore sense shows nothing of it" % name_of)
	check(straight >= 30, "in most one walks at once (%d)" % straight)


func _check_not() -> void:
	var s: int = _seed_in_sight()
	var d: WorldData = _dungeon(s)
	var at: Rect2i = BuriedRoom.site(d)
	var ore: Vector2i = QuietRooms.of(s, d.size, Config.MAP_DUNGEON).buried_ore
	var other: Vector2i = Vector2i(at.position.x + 1, at.position.y - 1) if ore.y != at.position.y - 1 else Vector2i(at.position.x + 1, at.end.y)
	var last: Array[Mining.Result] = []
	for what: Array in [["dug away", 0], ["built over", Walls.pack(Walls.KIND_STONE, 0)]] as Array[Array]:
		var value: int = what[1]
		var m: WorldData = _dungeon(s)
		m.set_value(WorldData.Layer.WALL, other, value)
		check(not BuriedRoom.sealed(m) and _dig(m, "paladin", Inventory.new(), last) == 0 and m.drops.is_empty(), "rock of it %s before: no room" % what[0])
		for c: Vector2i in BuriedRoom.cells(at):
			m.set_value(WorldData.Layer.WALL, c, 0)
		check(BuriedRoom.is_open(m) and m.drops.is_empty(), "dug out by hand all the same: its floor, with nothing lying there")
	var chipped: WorldData = _dungeon(s)
	for c: Vector2i in BuriedRoom.cells(at.grow(1)):
		chipped.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 1))
	check(BuriedRoom.sealed(chipped) and _dig(chipped, "paladin", Inventory.new(), last) > 0, "chipped all round: still there")
	var corner: WorldData = _dungeon(s)
	for c: Vector2i in [at.position - Vector2i.ONE, at.end, Vector2i(at.position.x - 1, at.end.y), Vector2i(at.end.x, at.position.y - 1)] as Array[Vector2i]:
		check(not BuriedRoom.touches(at, c), "%s is a corner" % c)
		corner.set_value(WorldData.Layer.WALL, c, 0)
	check(BuriedRoom.sealed(corner) and not BuriedRoom.is_open(corner) and _dig(corner, "paladin", Inventory.new(), last) > 0, "its corners gone: still there")
	for n: int in 8:
		MiningTest._apply(corner, Mining.strike(corner, BuriedRoom.stand_for_test(corner), "miner", Inventory.new(), _aim(corner)))
	check_eq(corner.drops.size(), 4, "open, it does not fall in again")


## A seed whose ore is copper in sight.
func _seed_in_sight() -> int:
	for s: int in range(1, 100):
		var d: WorldData = _dungeon(s)
		var ore: Vector2i = QuietRooms.of(s, d.size, Config.MAP_DUNGEON).buried_ore
		if Walls.ore_at(d, ore) == Walls.ORE_COPPER and Aim.feet_cell(BuriedRoom.stand_for_test(d)).distance_to(ore) < 3.0:
			return s
	check(false, "a seed with its copper in sight")
	return 1


func _check_full() -> void:
	for room: int in [0, 1, 4]:
		var d: WorldData = _dungeon(_seed_in_sight())
		while d.drops.size() < Config.MAX_DROPS - room:
			EditLog.apply_to_data(d, EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), &"stone_a", 1, 0, Vector2i(8, 8))))
		var last: Array[Mining.Result] = []
		check(_dig(d, "paladin", Inventory.new(), last) > 0, "the ground nearly full: it opens")
		check_eq(d.drops.size(), Config.MAX_DROPS, "room for %d more: no more than may lie" % room)
		check_eq(last[0].lost, 4 - room, "room for %d: the rest is lost" % room)
		if room == 1:
			var newest: WorldData.Drop = d.drops[d.drops.keys().max()]
			check(Element.CRYSTALS.has(newest.item), "one: the crystal")


func _check_sensed() -> void:
	var d: WorldData = _dungeon(_seed_in_sight())
	var feet: Vector2 = BuriedRoom.stand_for_test(d)
	var shows: Dictionary[Vector2i, StringName] = BuriedRoom.sensed(d, feet)
	check(shows.size() == 3 and shows.values().count(&"ore_iron") == 2 and not shows.values().has(&"pickaxe"), "the earth dust shows three things in the rock (%s)" % shows)
	for c: Vector2i in shows:
		check(Walls.ore_at(d, c) == Walls.ORE_NONE and not Dust.ores_near(d, feet).has(c), "none of them counted as a vein")
	check(BuriedRoom.sensed(d, DungeonGen.arrival_point(d)).is_empty(), "too far off: none")
	var elements: Dictionary[StringName, bool] = {}
	for s: int in range(1, 30):
		for item: StringName in BuriedRoom.lies(_dungeon(s)).values():
			if Element.CRYSTALS.has(item):
				elements[item] = true
	check_eq(elements.size(), Element.CRYSTALS.size(), "every element by the seed")


## The floor's pictures: nothing of it before, the miner's things once it is open, and nothing else there.
func _check_floor() -> void:
	var d: WorldData = _dungeon(_seed_in_sight())
	var at: Rect2i = BuriedRoom.site(d)
	var view: DecorView = DecorView.new()
	add_node(view)
	view.setup(d)
	check(not BuriedRoom.cells(at).any(func(c: Vector2i) -> bool: return view.sprites.has(c)), "closed: no picture in the rock")
	var r: Mining.Result = null
	var aim: Vector2i = _aim(d)
	for i: int in Config.WALL_HITS_COPPER:
		r = Mining.strike(d, BuriedRoom.stand_for_test(d), "paladin", Inventory.new(), aim)
		for e: EditLog.WorldEdit in r.edits:
			EditLog.apply_to_data(d, e)
			if e.kind == EditLog.Kind.CELL and e.layer == WorldData.Layer.WALL:
				view.update_cell(e.cell)
	var relics: Dictionary[Vector2i, int] = BuriedRoom.relics(d)
	for v: DecorView in [view, DecorView.new()] as Array[DecorView]:
		if v != view:
			add_node(v)
			v.setup(d)  # as who comes later sees it
		for c: Vector2i in BuriedRoom.cells(at):
			check_eq(v.sprites.has(c), relics.has(c), "open, tile %s of %s" % [c, at])
			if relics.has(c) and v.sprites.has(c):
				check_eq(v.sprites[c].texture, DecorView.cave_textures()[relics[c]], "its picture")
	check(not BuriedRoom.touches(at, at.position - Vector2i.ONE) and relics.size() == BuriedRoom.RELICS.size(), "all of them")
	for c: Vector2i in BuriedRoom.lies(d):
		check(c.y < at.end.y - 1 and not relics.has(c), "what is to be taken lies at %s in %s: not in the row the rock before it hides, nor on a picture" % [c, at])


func _check_rings() -> void:
	var w: GameWorld = _shown(_dungeon(_seed_in_sight()))
	await await_frames(1)
	var rung: Array[Vector2] = []
	w.wall_rang.connect(func(at: Vector2) -> void: rung.append(at))
	var at: Rect2i = BuriedRoom.site(w.data)
	var rock: Array[Vector2i] = QuietRooms.of(w.data.world_seed, w.data.size, w.data.map_id).buried_near
	check(rock.all(func(c: Vector2i) -> bool: return Walls.kind_at(w.data, c) == Walls.KIND_ROCK), "the rock near it as generated")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(3, 3), Walls.pack(Walls.KIND_ROCK, 1)))
	check_eq(rung.size(), 0, "a blow far off: nothing")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, rock[0], Walls.pack(Walls.KIND_ROCK, 1)))
	check_eq(rung.size(), 1, "the first near it: it rings")
	check(rung.size() == 1 and Rect2(at.position * Config.TILE, at.size * Config.TILE).has_point(rung[0]), "from where it is")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, rock[0], Walls.pack(Walls.KIND_ROCK, 2)))
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, rock[1], Walls.pack(Walls.KIND_ROCK, 1)))
	check_eq(rung.size(), 1, "once")
	var again: GameWorld = _shown(w.data)
	await await_frames(1)
	again.wall_rang.connect(func(from: Vector2) -> void: rung.append(from))
	again.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, rock[2], 0))
	check_eq(rung.size(), 1, "and not in the same world opened another day")


func _shown(d: WorldData) -> GameWorld:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	w.map_id = d.map_id
	add_node(w)
	w.load_data(d)
	return w


## A guest digs at a host's: what the host sends makes the guest's ground the host's, the things on it too.
func _check_session() -> void:
	var rigs: NetMapsTest = NetMapsTest.new()
	rigs.tree = tree
	rigs._owned_nodes = _owned_nodes  # freed with this file's
	var r: NetMapsTest.HostRig = rigs._host_rig()
	await await_frames(1)
	var d: WorldData = r.dungeon.data
	if not check(BuriedRoom.sealed(d), "setup: the host's dungeon has it"):
		return
	var theirs: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	var ore: Vector2i = _aim(d)
	var m: NetMember = rigs._member(r, 100, "miner", Config.MAP_DUNGEON, Aim.feet_cell(BuriedRoom.stand_for_test(d)))
	m.player.inventory.add(&"pickaxe", 1)
	var slot: int = 0
	while m.player.inventory.stack_at(slot) == null or m.player.inventory.stack_at(slot).id != &"pickaxe":
		slot += 1
	r.s.take_for(100)
	for swing: int in 12:
		if BuriedRoom.is_open(d):
			break
		r.host.run_frame(m, NetMapsTest._op(NetProtocol.Op.USE, Config.MAP_DUNGEON, ore, slot))
		for i: int in PlayerSim.action_ticks(RigData.Anim.PICKAXE):
			r.host.run_frame(m, NetProtocol.InputFrame.new(0, Vector2i.ZERO))
	check(BuriedRoom.is_open(d) and d.drops.size() >= 4, "a guest opens it on the host")
	var sent: int = 0
	for message: Array in r.s.take_for(100):
		if message[1] == "edit":
			var payload: PackedByteArray = message[2]
			var got: Array = EditLog.decode_one(payload)
			var e: EditLog.WorldEdit = got[1]
			sent += int(EditLog.apply_to_data(theirs, e))
	check(sent >= BuriedRoom.cells(BuriedRoom.site(d)).size() and theirs.layers == d.layers and theirs.drops_bytes() == d.drops_bytes(), "and has the same ground by its %d edits" % sent)
	var late: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(d))
	check(BuriedRoom.is_open(late) and BuriedRoom.relics(late) == BuriedRoom.relics(d), "who comes later finds it open, with the same in it")


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	main.player.local_input = false
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=buried"])))
	var w: GameWorld = main.current_world()
	var ore: Vector2i = QuietRooms.of(w.data.world_seed, w.data.size, w.data.map_id).buried_ore
	var aim: Vector2i = _aim(w.data)
	if not check(w.data.map_id == Config.MAP_DUNGEON and WorldItems.in_reach(main.player.sim_position, aim), "--test-room=buried: before the ore"):
		return
	main.sense_ore()
	check(w.dust_view.buried.size() == 3 and w.dust_view.sensed.has(ore), "the ore sense shows the vein and what lies behind it")
	check_eq(main.hud._note_texts.count(NamesKo.WALL_RINGS), 0, "nothing said yet")
	w.apply_edits(Mining.strike(w.data, main.player.sim_position, "paladin", main.player.inventory, aim).edits)
	check_eq(main.hud._note_texts.count(NamesKo.WALL_RINGS), 1, "the first blow: the wall rings")
	for i: int in Config.WALL_HITS_IRON:
		w.apply_edits(Mining.strike(w.data, main.player.sim_position, "miner", main.player.inventory, aim).edits)
	check(BuriedRoom.is_open(w.data) and main.hud._note_texts.count(NamesKo.WALL_RINGS) == 1, "it opens, and nothing more is said")
	main.hud._note_texts.clear()
	w.generate(w.data.world_seed)
	main.travel(Config.MAP_SURFACE)
	w.apply_edits(Mining.strike(w.data, BuriedRoom.stand_for_test(w.data), "paladin", main.player.inventory, aim).edits)
	check(not main.hud._note_texts.has(NamesKo.WALL_RINGS), "somebody else's first blow, he being on the surface: he hears nothing")
