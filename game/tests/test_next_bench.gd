extends "res://tests/base_test.gd"
## docs/design/gear.md "곁의 제작대로": from one station's window to another's within reach (Crafting.stations_near, Main.turn_bench, CraftingPanel.benches).

const PM := preload("res://tests/test_prayer_main.gd")
const VIEW: Vector2i = Vector2i(480, 270)


func run() -> Array[String]:
	await _check_main()
	_check_room()
	return failures


## Puts a station down with its top left tile at `c`.
static func put(data: WorldData, kind: StringName, c: Vector2i) -> Crafting.StationAt:
	var value: int = Crafting.STATION_OF.find_key(kind)
	var size: Vector2i = WorldItems.FOOTPRINT_OF[value]
	for y: int in size.y:
		for x: int in size.x:
			for layer: int in [WorldData.Layer.WALL, WorldData.Layer.VEGETATION, WorldData.Layer.FLOOR_PIECE]:
				data.set_value(layer, c + Vector2i(x, y), 0)
			data.set_value(WorldData.Layer.PLACEABLE, c + Vector2i(x, y), value)
	return Crafting.station_aimed(data, Arena.spawn_feet(c + Vector2i(0, 1)), c)


static func press(action: StringName, echo: bool = false) -> InputEvent:
	var e: InputEventKey = (InputMap.action_get_events(action)[0] as InputEventKey).duplicate() as InputEventKey
	e.pressed = true
	e.echo = echo
	return e


static func kinds(of: Array[Crafting.StationAt]) -> Array[StringName]:
	var out: Array[StringName] = []
	for at: Crafting.StationAt in of:
		out.append(at.kind)
	return out


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--no-village"]))
	add_node(main)
	await await_frames(2)
	main.set_physics_process(false)
	var here: Vector2i = main.world.data.altar_rect.position + Vector2i(1, 6)
	var p: Player = PM.place(main, "paladin", here)
	p.gear_on = true
	main.arenas[Config.MAP_SURFACE].spawning = false
	var data: WorldData = main.world.data
	var feet: Vector2 = p.sim_position
	here = Aim.feet_cell(feet)
	var panel: CraftingPanel = main.hud.crafting
	var inv: Inventory = p.inventory
	inv.clear()
	inv.add(&"log", 20)
	inv.add(&"ingot_iron", 10)
	inv.add(&"wild_healing", 5)
	inv.add_stack(ItemStack.new(&"sword_t1", 1, 0, 50))
	# One alone: the window is as it was.
	var bench: Crafting.StationAt = put(data, Crafting.WORKBENCH, here + Vector2i(1, 0))
	main.open_crafting(bench)
	check(panel.benches.size() == 1 and panel.over_h() == 0 and panel.header_icon_at() == panel.panel_rect().position + Vector2i(4, 4), "alone: nothing over the heading")
	main._crafting_input(press(&"move_right"))
	check(panel.station == bench and panel.bench_at(Vector2(panel.header_icon_at()) + Vector2(4, 4)) < 0, "and the key does nothing")
	main.close_crafting()
	# Three within reach, a second anvil nearer than the aimed one, one of another kind too far.
	var anvil: Crafting.StationAt = put(data, Crafting.ANVIL, here + Vector2i(1, 2))
	var near: Crafting.StationAt = put(data, Crafting.ANVIL, here + Vector2i(-2, 0))
	put(data, Crafting.ALCHEMY, here + Vector2i(-2, -2))
	put(data, Crafting.RELIC, here + Vector2i(-2, Config.STATION_REACH_TILES + 1))
	var round_him: Array[StringName] = [Crafting.WORKBENCH, Crafting.ANVIL, Crafting.ALCHEMY]
	check_eq(kinds(Crafting.stations_near(data, feet, bench)), round_him, "one of each kind within reach, in their order")
	check(Crafting.stations_near(data, feet, bench)[1].rect == near.rect and Crafting.stations_near(data, feet, anvil)[1].rect == anvil.rect, "the nearest of a kind, but the open one itself")
	check(Crafting.stations_near(data, feet, Crafting.hand_station(main.current_map)).is_empty(), "the hand's window is no station's")
	for kind: StringName in Crafting.STATION_OF.values():
		check(Crafting.STATION_ORDER.has(kind), "%s has its place in the order" % kind)
	main.open_crafting(bench)
	check(p.ui_locked and panel.over_h() > 0, "setup: the workbench's window with the two beside it")
	var turns: Array[StringName] = []
	for i: int in 3:
		main._crafting_input(press(&"move_right"))
		turns.append(panel.station.kind)
		check(main.crafting_open() and main.hud.open and p.ui_locked and not panel.recipes.is_empty()
			and panel.recipes.all(func(r: Crafting.Recipe) -> bool: return r.station == panel.station.kind), "turn %d: a window of its own rows, he stands" % i)
	check_eq(turns, [Crafting.ANVIL, Crafting.ALCHEMY, Crafting.WORKBENCH] as Array[StringName], "on to the next, and round")
	main._crafting_input(press(&"move_right", true))
	check_eq(panel.station.kind, Crafting.WORKBENCH, "a key held does not run through them")
	main._crafting_input(press(&"move_left"))
	check_eq(panel.station.kind, Crafting.ALCHEMY, "and back the other way")
	# What is made there is that station's, and what the first was in the middle of is over.
	main._crafting_input(press(&"move_left"))
	var row: int = panel.recipes.find(Crafting.recipe(&"repair_sword_t1"))
	main.craft_row(row)
	check(panel.hammer != null, "setup: the metal is hot")
	main._crafting_input(press(&"move_left"))
	check(panel.hammer == null and panel.station.kind == Crafting.WORKBENCH, "left while it was hot: no more of it")
	var planks: int = inv.count_of(&"planks")
	main.craft_row(panel.recipes.find(Crafting.recipe(&"planks")))
	check(inv.count_of(&"planks") > planks, "the workbench makes planks")
	# The mouse, and a controller's button.
	var asked: Array[StringName] = []
	panel.bench_requested.connect(func(at: Crafting.StationAt) -> void: asked.append(at.kind))
	for i: int in panel.benches.size():
		check_eq(panel.bench_at(Vector2(panel.bench_rect(i).get_center())), i, "a click on picture %d is its own" % i)
		check(panel.row_at(Vector2(panel.bench_rect(i).get_center())) < 0, "and no row's")
	panel.bench_requested.emit(panel.benches[2])
	check(asked == ([Crafting.ALCHEMY] as Array[StringName]) and panel.station.kind == Crafting.ALCHEMY, "clicked: that one's window")
	Pad.on = true
	var pad: Pad = Pad.new(main)
	pad._window_button(Pad.MARK)
	pad.free()
	check_eq(panel.station.kind, Crafting.WORKBENCH, "the controller's button goes on to the next")
	check_eq(panel.bench_keys(), PackedStringArray(["", Pad.label(Pad.MARK)]), "and is named behind them")
	Pad.on = false
	# He was pushed away from the others: the key does not open what the host would refuse.
	p.teleport(feet + Vector2(4 * Config.TILE, 0))
	main._crafting_input(press(&"move_right"))
	check_eq(panel.station.kind, Crafting.WORKBENCH, "out of reach: it stays")
	main.close_crafting()


## However many there are, the strip is in the panel, the keys' words with it, and the window ends over the skill row with all its rows and says how many are
## past its end.
func _check_room() -> void:
	var c: CraftingPanel = CraftingPanel.new()
	add_node(c)
	c.inventory = Inventory.new()
	var least: int = 1000
	var ends: Dictionary[int, int] = {}
	for kind: StringName in Crafting.STATION_ORDER:
		for n: int in range(2, Crafting.STATION_ORDER.size() + 1):
			c.station = Crafting.StationAt.new()
			c.station.kind = kind
			c.benches.clear()
			for i: int in n:
				var at: Crafting.StationAt = Crafting.StationAt.new()
				at.kind = Crafting.STATION_ORDER[i]
				c.benches.append(at)
			for pad: bool in [false, true]:
				Pad.on = pad
				var panel: Rect2i = c.panel_rect()
				var from: int = c.bench_rect(0).position.x - (CraftingPanel.BENCH_KEY_GAP + UiText.width(c.bench_keys()[0]) if not pad else 0)
				least = mini(least, from - panel.position.x - CraftingPanel.PAD)
				check(not c.bench_keys()[1].is_empty() and from > panel.position.x + CraftingPanel.PAD, "%s with %d, pad %s: the strip begins at %d, the panel at %d" % [kind, n, pad, from, panel.position.x])
				var place: int = n * 2 + int(pad)
				var stood: int = ends.get_or_add(place, c.bench_rect(0).position.x)
				check_eq(c.bench_rect(0).position.x, stood, "%s: the pictures stand where they stood in the other windows" % kind)
				check(panel.encloses(c.bench_rect(0)) and c.bench_rect(n - 1).end.y < c.header_icon_at().y, "over the heading")
				for w: String in ["pin", "unpin"]:
					check(c.head_room(CraftingPanel._pin_word(w)) >= CraftingPanel.HEAD_GAP, "%s: the heading has room for its words as before" % kind)
			Pad.on = false
	note("the strip of stations begins %d px from the panel's edge at the least" % least)
	var rows: int = Crafting.recipes_for(Crafting.ANVIL).size()
	for wide: int in [140, 187]:
		var bare: Rect2i = CraftingPanel.panel_rect_for(VIEW, rows, 3, wide)
		var under: Rect2i = CraftingPanel.panel_rect_for(VIEW, rows, 3, wide, CraftingPanel.BENCHES_H)
		note("%d px wide: %d rows, %d with the stations over them" % [wide, CraftingPanel.rows_fit(VIEW, rows, wide), CraftingPanel.rows_fit(VIEW, rows, wide, CraftingPanel.BENCHES_H)])
		check(under.end.y <= Hud.skill_bar_rect(Config.HOTBAR_SLOTS, VIEW).position.y and under.end.y <= maxi(bare.end.y, 206), "%d wide: it ends where it may (%s, %s)" % [wide, under, bare])
	c.free()
