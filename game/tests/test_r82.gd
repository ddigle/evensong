extends "res://tests/base_test.gd"
## R82 (사람이 정함 12-12): the decisions' rules that no other test file holds. A lone downed player's shorter wait, the lantern's flat
## cost, the start garden lit wherever the altar goes, the start stones outside the village's south gate, the HP a character file keeps,
## F on the loot under the feet. (F on a station: test_crafting; the self heal: test_skills; the prayer's early start: test_prayer_main;
## the take-back: test_building; the start torches: test_items, test_farming; the wire's HP: test_net.)


func run() -> Array[String]:
	_check_down_alone()
	_check_lantern_cost()
	_check_start_field()
	_check_gate_stones()
	_check_saved_hp()
	_check_feet_pickup()
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = add_node(Player.new()) as Player
	p.setup(d, class_id, at)
	return p


static func _open(size: Vector2i = Vector2i(40, 30)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	return d


func _check_down_alone() -> void:
	var d: WorldData = _open()
	var a: Player = _player(d, "paladin", Vector2(100, 100))
	var b: Player = _player(d, "archer", Vector2(140, 100))
	a.take_hit(Config.PLAYER_HP_MAX * 2)
	check_eq(a.vitals.life, Vitals.Life.DOWN, "setup: down")
	Vitals.hurry_alone([a, b] as Array[Player])
	check_eq(a.vitals.life_ticks, 0, "someone up on the map: the whole wait")
	b.take_hit(Config.PLAYER_HP_MAX * 2)
	Vitals.hurry_alone([a, b] as Array[Player])
	check_eq(a.vitals.life_ticks, Config.DOWN_TICKS - Config.DOWN_TICKS_ALONE, "nobody up: %d s left" % (Config.DOWN_TICKS_ALONE / 60))
	check_eq(b.vitals.life_ticks, Config.DOWN_TICKS - Config.DOWN_TICKS_ALONE, "for both of them")
	# a client's prediction takes it for the host's doing, and no other difference
	var mine: Vitals = b.vitals.copy()
	mine.life_ticks = 200
	check(Prediction.alone_event(mine, b.vitals), "shortened: the host's")
	mine.stamina -= 1
	check(not Prediction.alone_event(mine, b.vitals), "with anything else out of step it is not")
	mine.stamina += 1
	b.vitals.life_ticks = 201
	check(not Prediction.alone_event(mine, b.vitals), "nor is a wait out of step")
	a.vitals.life_ticks = Config.DOWN_TICKS - 5
	Vitals.hurry_alone([a] as Array[Player])
	check_eq(a.vitals.life_ticks, Config.DOWN_TICKS - 5, "never sets a wait back")


func _check_lantern_cost() -> void:
	var d: WorldData = _open()  # no altar: everything is outside the light
	var c: Vector2i = Vector2i(10, 10)
	check_eq(Building.cost_at(d, c, Building.STONE_WALL), Config.BUILD_COST_OUTSIDE_LIGHT, "a wall outside the light: the outside price")
	check_eq(Building.cost_at(d, c, Building.LANTERN), Config.BUILD_COST_IN_LIGHT, "a lantern outside the light: one")
	var inv: Inventory = Inventory.new()
	inv.add(Building.LANTERN, 1)
	var o: WorldItems.Outcome = Building.build(d, Vector2((c.x - 1) * 16 + 8, c.y * 16 + 14), inv, 0, c)
	check(o.ok() and inv.count_of(Building.LANTERN) == 0, "one lantern puts one down out there (%s)" % o.why)


func _check_start_field() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.FRONT)
	if not check(Village.present(d), "setup: a village world"):
		return
	var soil: Vector2i = Village.origin_of(d) + Village.layout(Village.Kind.FRONT).soil[0]
	check(Village.start_soil(d, soil) and not Village.start_soil(d, soil + Vector2i(0, -40)), "the garden's start soil, nothing else")
	check_eq(Farming.withers_at(d, soil), "", "with the altar home: it grows")
	d.altar_rect = Rect2i(4, 4, Config.ALTAR_FOOTPRINT.x, Config.ALTAR_FOOTPRINT.y)  # the altar far away
	check(not Farming.in_light(d, soil), "setup: the garden outside the light")
	check_eq(Farming.withers_at(d, soil), "", "R82 (p2-base-3): the start garden still grows outside the light")
	var grass: Vector2i = Village.origin_of(d) + Vector2i(-6, 4)
	check(not Village.start_soil(d, grass) and Farming.withers_at(d, grass) == Farming.WHY_DARK, "other ground there: dark as before")


func _check_gate_stones() -> void:
	var found: int = 0
	for s: int in [1, 2, 3, 7, 42]:
		var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, Village.Kind.FRONT)
		var gate: Vector2i = Village.south_gate(d)
		if not check(gate.x >= 0, "seed %d: the gate" % s):
			continue
		var n: int = 0
		for y: int in range(gate.y + 1, gate.y + Config.GATE_STONE_REACH_TILES + 1):
			for x: int in range(gate.x - Config.GATE_STONE_REACH_TILES, gate.x + Config.GATE_STONE_REACH_TILES + 1):
				var kind: StringName = WorldItems.gatherable_at(d, Vector2i(x, y))
				if Config.GATE_STONES.has(kind):
					n += 1
		check(n >= 2, "seed %d: %d start stones within %d tiles south of the gate" % [s, n, Config.GATE_STONE_REACH_TILES])
		found += n
	note("start stones over five seeds: %d" % found)
	var plain: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	check_eq(plain.content_hash().left(12), SurfaceGen.GOLDEN_HASH.left(12), "a world without the village is as before")


func _check_saved_hp() -> void:
	var c: CharacterSave.Sheet = CharacterSave.from_inventory("hurt", "miner", Inventory.new())
	c.hp = 42
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	check(back.ok() and back.character.hp == 42, "the file keeps the HP (%s)" % back.error)
	c.hp = Config.PLAYER_HP_MAX
	var full: PackedByteArray = CharacterSave.encode(c)
	check(not full.get_string_from_ascii().contains("\"hp\""), "full HP writes no key")
	check_eq(CharacterSave.read(full).character.hp, Config.PLAYER_HP_MAX, "and reads back full")
	var v: Vitals = Vitals.new()
	v.hp = 30
	check_eq(CharacterSave.hp_to_save(v), 30, "up: its HP")
	v.life = Vitals.Life.DOWN
	check_eq(CharacterSave.hp_to_save(v), Config.RESPAWN_HP, "down: what a respawn gives")


func _check_feet_pickup() -> void:
	var d: WorldData = _open()
	var p: Player = _player(d, "miner", Vector2(10 * 16 + 8, 10 * 16 + 14))
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	var aimed: Vector2i = feet + Vector2i(1, 0)
	check_eq(FKey.press(p, aimed), FKey.Does.NOTHING, "nothing anywhere: nothing")
	_drop(d, &"meat", 2, feet)
	check_eq(FKey.press(p, aimed), FKey.Does.PICK_UP, "the loot under the feet: F picks up")
	check_eq(FKey.take_cell(p, aimed), feet, "from the feet tile")
	var o: WorldItems.Outcome = WorldItems.pickup(d, p.sim_position, "miner", p.inventory, feet)
	check(o.ok() and o.item == &"meat" and o.count == 2, "taken (%s)" % o.why)
	_drop(d, &"log", 1, aimed)
	_drop(d, &"meat", 1, feet)
	check_eq(FKey.take_cell(p, aimed), aimed, "something on the aimed tile: that one first")
	# On the outermost column, looking off the map: as anywhere else.
	var side: Vector2i = Vector2i(0, 12)
	p.sim_position = Arena.spawn_feet(side)
	check_eq(FKey.press(p, side + Vector2i.LEFT), FKey.Does.OUTSIDE, "nothing there: past the edge")
	_drop(d, &"meat", 1, side)
	check(FKey.press(p, side + Vector2i.LEFT) == FKey.Does.PICK_UP and FKey.take_cell(p, side + Vector2i.LEFT) == side, "the loot under the feet at the map's edge")


static func _drop(d: WorldData, item: StringName, n: int, c: Vector2i) -> void:
	var dr: WorldData.Drop = WorldData.Drop.new(d.new_drop_id(), item, n, ItemDB.normalize_grade(item), c * Config.TILE + Vector2i(8, 8))
	d.drops[dr.id] = dr
