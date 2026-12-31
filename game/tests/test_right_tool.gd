extends "res://tests/base_test.gd"
## X with the weapon in hand takes the tool that is for what he aims at (items/right_tool.gd, R124), and says which one he lacks.

const C := preload("res://tests/test_combat.gd")
const OPEN: Vector2i = Vector2i(40, 20)
const HERE: Vector2i = Vector2i(10, 10)
const EAST: Vector2i = HERE + Vector2i.RIGHT


func run() -> Array[String]:
	_check_wanted()
	_check_slot()
	_check_words()
	await _check_game()
	return failures


static func _feet(c: Vector2i) -> Vector2:
	return Vector2(c.x * Config.TILE + 8, c.y * Config.TILE + 14)


## What lies on `c` by the name of its row.
static func _lay(d: WorldData, c: Vector2i, what: String) -> void:
	for layer: WorldData.Layer in [WorldData.Layer.PLACEABLE, WorldData.Layer.WALL, WorldData.Layer.ORE, WorldData.Layer.VEGETATION] as Array[WorldData.Layer]:
		d.set_value(layer, c, 0)
	match what:
		"tree":
			d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TREE)
		"house":
			d.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_VILLAGE)
		"rock", "iron":
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 0))
			d.set_value(WorldData.Layer.ORE, c, Walls.ORE_IRON if what == "iron" else Walls.ORE_NONE)
		"bedrock":
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_BEDROCK, 0))
		"ripe", "young", "withered":
			d.set_value(WorldData.Layer.VEGETATION, c,
				Farming.Field.new(Farming.KIND_HEALING, 1 if what == "young" else 4, false, false, what == "withered").value())


func _check_wanted() -> void:
	var d: WorldData = C.open_world(OPEN)
	for row: Array in [["tree", &"axe"], ["rock", &"pickaxe"], ["ripe", &"sickle"], ["nothing", &""], ["house", &""], ["bedrock", &""], ["young", &""], ["withered", &""]]:
		var what: String = row[0]
		_lay(d, EAST, what)
		for class_id: String in ["paladin", "miner"] as Array[String]:
			check_eq(RightTool.wanted(d, _feet(HERE), class_id, EAST), row[1], "%s, a %s" % [what, class_id])
		_lay(d, HERE + Vector2i(3, 0), what)
		check_eq(RightTool.wanted(d, _feet(HERE), "miner", HERE + Vector2i(3, 0)), &"", "%s out of reach" % what)
	_lay(d, EAST, "iron")
	check_eq([RightTool.wanted(d, _feet(HERE), "paladin", EAST), RightTool.wanted(d, _feet(HERE), "miner", EAST)], [&"", &"pickaxe"], "iron is for the miner")
	check_eq(RightTool.wanted(d, _feet(HERE), "miner", Vector2i(-1, 3)), &"", "off the map")


func _check_slot() -> void:
	var inv: Inventory = Inventory.new()
	check_eq([RightTool.slot_of(inv, &"pickaxe"), RightTool.lack(inv, &"pickaxe")], [-1, RightTool.Lack.NONE], "none")
	inv.slots[inv.hotbar_size + 2] = ItemStack.new(&"pickaxe_t1", 1, 0)
	check_eq([RightTool.slot_of(inv, &"pickaxe"), RightTool.lack(inv, &"pickaxe")], [-1, RightTool.Lack.BAG], "in the bag: X takes none from there")
	inv.slots[1] = ItemStack.new(&"pickaxe", 1, 0)
	inv.slots[3] = ItemStack.new(&"pickaxe_t2", 1, 0)
	inv.slots[5] = ItemStack.new(&"pickaxe_t2_fire", 1, 0)
	check_eq(RightTool.slot_of(inv, &"pickaxe"), 3, "the best, the first of equals")
	inv.slots[3].durability = 0
	check_eq(RightTool.slot_of(inv, &"pickaxe"), 5, "a broken one is passed over")
	inv.slots[5].durability = 0
	check_eq(RightTool.slot_of(inv, &"pickaxe"), 1, "to a plain one")
	inv.slots[1] = null
	inv.slots[inv.hotbar_size + 2] = null
	check_eq([RightTool.slot_of(inv, &"pickaxe"), RightTool.lack(inv, &"pickaxe")], [-1, RightTool.Lack.BROKEN], "broken ones only")
	check_eq(RightTool.slot_of(inv, &"axe"), -1, "a pickaxe is no axe")


## Every line there is, no wider than a short note's room and with the right particle.
func _check_words() -> void:
	for tool: StringName in [Forest.AXE, Mining.PICKAXE, Farming.SICKLE] as Array[StringName]:
		for lack: RightTool.Lack in [RightTool.Lack.NONE, RightTool.Lack.BAG, RightTool.Lack.BROKEN] as Array[RightTool.Lack]:
			var line: String = NamesKo.no_tool(tool, lack)
			check(line.begins_with(NamesKo.josa(NamesKo.item(tool), "이 ", "가 ")) and UiText.width(line) <= 284, "'%s' (%d px)" % [line, UiText.width(line)])
	for line: String in [NamesKo.with_swap(NamesKo.F_CROP), NamesKo.with_swap(NamesKo.refusal(Mining.WHY_PICK))] as Array[String]:
		check(line.contains("X: ") and UiText.width(line) <= 284, "'%s' (%d px)" % [line, UiText.width(line)])


static func _key(code: Key) -> void:
	for down: bool in [true, false] as Array[bool]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)


## The real key in the game: from the weapon to the tool and back, what it was without anything aimed at, and the line when there is none.
func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(3)
	var p: Player = main.player
	var d: WorldData = main.current_world().data
	var inv: Inventory = p.inventory
	var weapon: int = Main.weapon_slot(inv, p.class_id())
	p.controls = false  # the aim is the test's
	var at: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i.RIGHT
	p.aim_cell = at
	inv.slots[6] = ItemStack.new(&"hoe", 1, 0)
	inv.slots[7] = ItemStack.new(&"axe", 1, 0)
	inv.slots[5] = ItemStack.new(&"sickle_t1", 1, 0)
	inv.select(6)
	main._select_slot(weapon)
	for row: Array in [["tree", 7], ["ripe", 5], ["nothing", 5]]:
		var what: String = row[0]
		_lay(d, at, what)
		check_eq(inv.selected, weapon, "%s: setup: the weapon" % what)
		_key(KEY_X)
		await await_frames(1)
		check_eq(inv.selected, row[1], "%s: X takes what it is for, else the last tool held" % what)
		_key(KEY_X)
		await await_frames(1)
	check_eq(inv.selected, weapon, "and X goes back to the weapon")
	# another tool in his hand: X is the weapon's as ever
	_lay(d, at, "tree")
	inv.select(6)
	_key(KEY_X)
	await await_frames(1)
	check_eq(inv.selected, weapon, "the hoe before a tree: the weapon first")
	# none to take: he keeps the weapon, and the line says what is missing
	for how: Array in [[null, RightTool.Lack.NONE], [ItemStack.new(&"sickle_t1", 1, 0), RightTool.Lack.BROKEN]]:
		_lay(d, at, "ripe")
		inv.slots[5] = how[0]
		if inv.slots[5] != null:
			inv.slots[5].durability = 0
		var lack: RightTool.Lack = how[1]
		main.hud._refused_until = 0
		_key(KEY_X)
		await await_frames(1)
		check_eq([inv.selected, main.hud.refused_now()], [weapon, NamesKo.no_tool(Farming.SICKLE, lack)], "no sickle: said")
	# F on the crop names the key when X would take the sickle
	inv.slots[5].durability = 1
	check(main._x_takes(Farming.SICKLE) and not main._x_takes(Mining.PICKAXE), "X would take the sickle, no pickaxe is there")
	# the weapon that is the tool itself: nothing better to take, the last tool as ever
	inv.slots[weapon] = ItemStack.new(&"sickle", 1, 0)
	inv.slots[5] = null
	inv.select(6)
	main._select_slot(weapon)
	var own: int = Main.weapon_slot(inv, p.class_id())
	check_eq(own, weapon, "setup: a sickle is his only weapon")
	_key(KEY_X)
	await await_frames(1)
	check_eq(inv.selected, 6, "a sickle in hand before a ripe crop: X as ever")
	_lay(d, at, "nothing")
	main.get_parent().remove_child(main)
	main.free()
