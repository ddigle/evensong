extends "res://tests/base_test.gd"
## X with the weapon in hand takes the tool that is for what he aims at (items/right_tool.gd, R124), and says which one he lacks.

const C := preload("res://tests/test_combat.gd")
const OPEN: Vector2i = Vector2i(40, 20)
const HERE: Vector2i = Vector2i(10, 10)
const EAST: Vector2i = HERE + Vector2i.RIGHT


func run() -> Array[String]:
	_check_wanted()
	_check_buried()
	_check_slot()
	_check_words()
	_check_held()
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
		"rock", "iron", "copper", "silver", "cracked":
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, int(what == "cracked")))
			var ore: int = {"iron": Walls.ORE_IRON, "copper": Walls.ORE_COPPER, "silver": Walls.ORE_SILVER}.get(what, Walls.ORE_NONE)
			d.set_value(WorldData.Layer.ORE, c, ore)
		"built":
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_STONE, 0))
		"bedrock":
			d.set_value(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_BEDROCK, 0))
		"ripe", "young", "withered":
			d.set_value(WorldData.Layer.VEGETATION, c,
				Farming.Field.new(Farming.KIND_HEALING, 1 if what == "young" else 4, false, false, what == "withered").value())


func _check_wanted() -> void:
	var d: WorldData = C.open_world(OPEN)
	for row: Array in [["tree", &"axe"], ["copper", &"pickaxe"], ["silver", &"pickaxe"], ["cracked", &"pickaxe"], ["ripe", &"sickle"], ["rock", &""], ["nothing", &""], ["built", &""], ["house", &""], ["bedrock", &""], ["young", &""], ["withered", &""]]:
		var what: String = row[0]
		_lay(d, EAST, what)
		for class_id: String in ["paladin", "miner"] as Array[String]:
			check_eq(RightTool.wanted(d, _feet(HERE), class_id, EAST), row[1], "%s, a %s" % [what, class_id])
		_lay(d, HERE + Vector2i(3, 0), what)
		check_eq(RightTool.wanted(d, _feet(HERE), "miner", HERE + Vector2i(3, 0)), &"", "%s out of reach" % what)
	_lay(d, EAST, "iron")
	check_eq([RightTool.wanted(d, _feet(HERE), "paladin", EAST), RightTool.wanted(d, _feet(HERE), "miner", EAST)], [&"", &"pickaxe"], "iron is for the miner")
	check_eq(RightTool.wanted(d, _feet(HERE), "miner", Vector2i(-1, 3)), &"", "off the map")
	# an ore nobody sees tells nothing: rock on its four sides, met aslant; one side open and it is plain to see
	var corner: Vector2i = HERE + Vector2i(1, 1)
	for c: Vector2i in [corner + Vector2i.UP, corner + Vector2i.DOWN, corner + Vector2i.LEFT, corner + Vector2i.RIGHT] as Array[Vector2i]:
		_lay(d, c, "rock")
	for what: String in ["silver", "copper", "cracked"] as Array[String]:
		_lay(d, corner, what)
		check_eq(RightTool.wanted(d, _feet(HERE), "miner", corner), &"", "%s with rock on every side: X tells no secret" % what)
	for c: Vector2i in [corner + Vector2i.UP, corner + Vector2i.DOWN, corner + Vector2i.LEFT, corner + Vector2i.RIGHT] as Array[Vector2i]:
		_lay(d, c, "nothing")
		check_eq(RightTool.wanted(d, _feet(HERE), "miner", corner), &"pickaxe", "one side open (%s): it is seen" % (c - corner))
		_lay(d, c, "rock")


## The room buried in the rock (BuriedRoom): nothing of the wall over it asks for a pickaxe but the ore everybody sees, or X would point to it.
func _check_buried() -> void:
	var d: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	var asked: int = 0
	var plain: int = 0
	for c: Vector2i in Walls.wall_cells(d):
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
			var from: Vector2i = c + way
			if Movement.can_stand(d, _feet(from)):
				var tool: StringName = RightTool.wanted(d, _feet(from), "miner", c)
				asked += int(not tool.is_empty())
				plain += int(tool.is_empty())
				if (tool == &"pickaxe") != (Walls.ore_at(d, c) != Walls.ORE_NONE):
					check(false, "rock %s from %s: '%s'" % [c, from, tool])
	check(asked > 0 and plain > asked * 5, "a new dungeon: only its ores ask (%d, not %d)" % [asked, plain])
	var room: Rect2i = BuriedRoom.site(d)
	check(room.has_area() and not BuriedRoom.is_open(d), "setup: this dungeon has a buried room, shut")
	for c: Vector2i in BuriedRoom.cells(room.grow(1)):
		for at: Vector2i in [c + Vector2i.LEFT, c + Vector2i.RIGHT, c + Vector2i.UP, c + Vector2i.DOWN, c + Vector2i(1, 1), c + Vector2i(-1, -1)] as Array[Vector2i]:
			if Walls.ore_at(d, c) == Walls.ORE_NONE:
				check_eq(RightTool.wanted(d, _feet(at), "miner", c), &"", "the buried room's rock %s from %s" % [c, at])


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
	var free: Array[int] = []
	for i: int in inv.hotbar_size:
		if i != weapon:
			free.append(i)
	var hoe: int = free[0]
	var axe: int = free[1]
	var sickle: int = free[2]
	inv.slots[hoe] = ItemStack.new(&"hoe", 1, 0)
	inv.slots[axe] = ItemStack.new(&"axe", 1, 0)
	inv.slots[sickle] = ItemStack.new(&"sickle_t1", 1, 0)
	inv.select(hoe)
	main._select_slot(weapon)
	for row: Array in [["tree", axe], ["ripe", sickle], ["nothing", sickle], ["rock", sickle]]:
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
	inv.select(hoe)
	_key(KEY_X)
	await await_frames(1)
	check_eq(inv.selected, weapon, "the hoe before a tree: the weapon first")
	# no axe, the torch held last: beside a tree X is the torch's as ever, nothing said; an axe in the bag or broken changes nothing
	var bag: int = inv.hotbar_size
	for how: String in ["none", "in the bag", "broken"] as Array[String]:
		inv.slots[hoe] = ItemStack.new(&"torch", 5, 0)
		inv.slots[axe] = ItemStack.new(&"pickaxe_t1", 1, 0) if how == "broken" else null
		inv.slots[bag] = ItemStack.new(&"axe", 1, 0) if how == "in the bag" else null
		if how == "broken":
			inv.slots[axe].durability = 0
		_lay(d, at, "copper" if how == "broken" else "tree")
		inv.select(hoe)
		main._select_slot(weapon)
		main.hud._refused_until = 0
		_key(KEY_X)
		await await_frames(1)
		check_eq([inv.selected, main.hud.refused_now()], [hoe, ""], "%s: X takes the torch held last" % how)
	inv.slots[hoe] = ItemStack.new(&"hoe", 1, 0)
	inv.slots[axe] = null
	inv.slots[bag] = null
	inv.select(sickle)
	main._select_slot(weapon)
	# X would do nothing, or take the broken one of that very kind held last: he keeps the weapon, and the line says what is missing
	for how: Array in [[null, RightTool.Lack.NONE], [ItemStack.new(&"sickle_t1", 1, 0), RightTool.Lack.BROKEN]]:
		_lay(d, at, "ripe")
		inv.slots[sickle] = how[0]
		if inv.slots[sickle] != null:
			inv.slots[sickle].durability = 0
		var lack: RightTool.Lack = how[1]
		main.hud._refused_until = 0
		_key(KEY_X)
		await await_frames(1)
		check_eq([inv.selected, main.hud.refused_now()], [weapon, NamesKo.no_tool(Farming.SICKLE, lack)], "no sickle: said")
	# F on the crop names the key when X would take the sickle
	inv.slots[sickle].durability = 1
	check(main._x_takes(Farming.SICKLE) and not main._x_takes(Mining.PICKAXE), "X would take the sickle, no pickaxe is there")
	# a blow on an ore names the key when it would help, and not when the axe struck it
	inv.slots[axe] = ItemStack.new(&"pickaxe_t1", 1, 0)
	_lay(d, at, "copper")
	for by: StringName in [inv.selected_stack().id, &"axe"] as Array[StringName]:
		main._ore_quiet_until = 0
		main.hud._refused_until = 0
		main._say_ore(by, at)
		var line: String = NamesKo.refusal(Mining.WHY_PICK)
		check_eq(main.hud.refused_now(), line if by == &"axe" else NamesKo.with_swap(line), "%s on copper" % by)
	inv.slots[axe] = null
	_lay(d, at, "ripe")
	# the weapon that is the tool itself: nothing better to take, the last tool as ever
	inv.slots[weapon] = ItemStack.new(&"sickle", 1, 0)
	inv.slots[sickle] = null
	inv.select(hoe)
	main._select_slot(weapon)
	var own: int = Main.weapon_slot(inv, p.class_id())
	check_eq(own, weapon, "setup: a sickle is his only weapon")
	_key(KEY_X)
	await await_frames(1)
	check_eq(inv.selected, hoe, "a sickle in hand before a ripe crop: X as ever")
	_lay(d, at, "nothing")
	main.get_parent().remove_child(main)
	main.free()


# --- the tool held down while he walks (RightTool.idle) ----------------------------------------------------------------

const TICK: float = 1.0 / Config.NET_TICK_RATE
var _swings: int = 0
var _idle: int = 0  # of those, with nothing there for it


## Lit grass, a player with `item` on HERE, and what his swings do done to the ground as the game does it.
func _worker(item: StringName) -> Player:
	var d: WorldData = WorldData.new(OPEN)
	d.map_id = Config.MAP_SURFACE
	for y: int in OPEN.y:
		for x: int in OPEN.x:
			d.set_terrain(Vector2i(x, y), Terrain.GRASS)
	d.altar_rect = Rect2i(HERE + Vector2i(3, -4), Vector2i(2, 2))
	var farm: Farm = Farm.new(d)
	var woods: Forest = Forest.new(d)
	var p: Player = Player.new()
	p.local_input = false
	p.setup(d, "paladin", _feet(HERE))
	p.inventory.slots[0] = ItemStack.new(item, 1, 0)
	p.inventory.selected = 0
	_swings = 0
	_idle = 0
	p.action_started.connect(func(_i: StringName, _a: int, c: Vector2i) -> void:
		_swings += 1
		_idle += int(RightTool.idle(d, p.sim_position, p.inventory.slots[0], c)))
	p.action_impact.connect(func(_i: StringName, _a: int, c: Vector2i) -> void:
		var edits: Array[EditLog.WorldEdit] = woods.chop(p.sim_position, p.inventory, item, c).edits if item == &"axe" \
			else farm.till(p.sim_position, c).edits if item == &"hoe" else farm.water(p.sim_position, c).edits
		for e: EditLog.WorldEdit in edits:
			EditLog.apply_to_data(d, e))
	add_node(p)
	return p


## `n` ticks with the button held, pressed on the first and then each `every` ticks (0: never again), the walk keys at `dir`, the mouse `to` from his feet.
func _work(p: Player, n: int, dir: Vector2i, to: Vector2, every: int = 0) -> void:
	for t: int in n:
		p.begin_tick()
		p.tick_controls(dir, p.sim_position + to, true, t == 0 or every > 0 and t % every == 0, every == 0, TICK)


func _check_held() -> void:
	var ahead: Vector2 = Vector2(20, 0)
	for item: StringName in [&"hoe", &"watering_can", &"axe"] as Array[StringName]:
		for every: int in [0, 10] as Array[int]:
			var said: String = "%s %s" % [item, "held" if every == 0 else "clicked and clicked"]
			var p: Player = _worker(item)
			var row: Array[Vector2i] = [HERE + Vector2i(3, 0), HERE + Vector2i(4, 0), HERE + Vector2i(5, 0), HERE + Vector2i(6, 0)]
			if item == &"axe":
				row = [HERE + Vector2i(5, 0)]
				_lay(p.data, row[0], "tree")
			elif item == &"watering_can":
				for c: Vector2i in row:
					p.data.set_terrain(c, Terrain.SOIL)
			_work(p, 420, Vector2i.RIGHT, ahead, every)
			var left: Array = row.filter(func(c: Vector2i) -> bool: return Forest.is_tree(p.data, c) if item == &"axe" else Farming.till_refusal(p.data, _feet(c + Vector2i.LEFT), c).is_empty() \
				if item == &"hoe" else Farming.field_at(p.data, c) == null or not Farming.field_at(p.data, c).wet)
			check(left.is_empty(), "%s as he walks: all of it is done (left %s)" % [said, left])
			check(_idle <= 1, "%s: nothing but the press itself is in vain (%d of %d)" % [said, _idle, _swings])
			_done_with(p)
	# open grass has something for the hoe on each tile: each once, and he gets on
	var q: Player = _worker(&"hoe")
	_work(q, 200, Vector2i.RIGHT, ahead)
	check(q.sim_position.x > _feet(HERE).x + 3 * Config.TILE and _swings >= 4 and _idle == 0, "a hoe held on open grass: a furrow as he walks (%d swings, %d in vain, %.0f px)" % [_swings, _idle, q.sim_position.x - _feet(HERE).x])
	_done_with(q)
	# to the right in the turned picture is across the map's tiles: he gets on there as well
	q = _worker(&"hoe")
	_work(q, 260, Vector2i(1, -1), Vector2(20, -20))
	check(q.sim_position.x > _feet(HERE).x + 2 * Config.TILE and _swings >= 5 and _idle == 0, "across the tiles: a furrow two wide, and on (%d swings, %d in vain)" % [_swings, _idle])
	_done_with(q)
	# who stands still, and who clicks once, has what he had
	for item: StringName in [&"hoe", &"watering_can", &"axe"] as Array[StringName]:
		var long: int = Player.action_ticks(ItemDB.get_def(item).action)
		var p: Player = _worker(item)
		p.data.set_terrain(EAST, Terrain.SOIL if item == &"hoe" else Terrain.GRASS)
		_work(p, 3 * long, Vector2i.ZERO, ahead)
		check_eq(_swings, 3, "%s held, he stands: swing upon swing, whatever is there" % item)
		_work(p, 60, Vector2i.RIGHT, ahead, 30)
		check(_swings > 3, "%s, a click by itself: a swing at once" % item)
		_done_with(p)


func _done_with(p: Player) -> void:
	p.get_parent().remove_child(p)
	p.free()
