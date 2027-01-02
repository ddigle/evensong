extends SceneTree
## Shots of the strip of stations over an open station's heading (docs/design/gear.md "곁의 제작대로", CraftingPanel.benches): two and five within reach, each of
## the five open, the mouse over one that is not, one with new rows, and a controller in hand. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/<alone | two | five_<station> | over | new | pad>.png.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var data: WorldData = _main.world.data
	var altar: Vector2i = Aim.feet_cell(_main.world.spawn_point(0))
	var here: Vector2i = Vector2i(-1, -1)
	for dy: int in range(-30, 31):
		for dx: int in range(-30, 31):
			var c: Vector2i = altar + Vector2i(dx, dy)
			if (here.x < 0 or c.distance_squared_to(altar) < here.distance_squared_to(altar)) and _clear(data, Rect2i(c - Vector2i(2, 2), Vector2i(6, 5))):
				here = c
	if here.x < 0:
		print("FILM next_bench: no clear ground")
		quit(1)
		return
	_main.player.teleport(Arena.spawn_feet(here))
	var inv: Inventory = _main.player.inventory
	var had: Dictionary[StringName, int] = {&"log": 20, &"planks": 20, &"stone": 20, &"ore_iron": 4, &"ingot_iron": 10, &"wild_healing": 5}
	for id: StringName in had:
		inv.add(id, had[id])
	inv.add_stack(ItemStack.new(&"sword_t1", 1, 0, 50))
	_put(WorldData.PLACEABLE_WORKBENCH, here + Vector2i(1, 0))
	await _wait(90)
	_open(Crafting.WORKBENCH)
	await _shot("alone")
	_main.close_crafting()
	_put(WorldData.PLACEABLE_ANVIL, here + Vector2i(-2, 0))
	await _wait(30)
	_open(Crafting.WORKBENCH)
	await _shot("two")
	_main.close_crafting()
	_put(WorldData.PLACEABLE_ALCHEMY, here + Vector2i(-2, -2))
	_put(WorldData.PLACEABLE_CIRCLE, here + Vector2i(1, -2))
	_put(WorldData.PLACEABLE_RELIC, here + Vector2i(1, 2))
	await _wait(30)
	_open(Crafting.WORKBENCH)
	var panel: CraftingPanel = _main.hud.crafting
	print("FILM next_bench: %d stations within reach" % panel.benches.size())
	for i: int in panel.benches.size():
		await _shot("five_%s" % panel.station.kind)
		_main.turn_bench(1)
	panel._over_bench = panel.benches.size() - 1
	panel.queue_redraw()
	await _shot("over")
	inv.add(&"ingot_silver", 3)
	await _wait(20)
	await _shot("new")
	Pad.on = true
	panel.queue_redraw()
	await _shot("pad")
	quit()


func _open(kind: StringName) -> void:
	_main.open_crafting(Crafting.station_of_kind_near(_main.world.data, _main.player.sim_position, kind))


## As an edit: put into the data alone it is there and not drawn.
func _put(value: int, c: Vector2i) -> void:
	var size: Vector2i = WorldItems.FOOTPRINT_OF[value]
	for y: int in size.y:
		for x: int in size.x:
			_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c + Vector2i(x, y), value))


func _clear(data: WorldData, rect: Rect2i) -> bool:
	for y: int in rect.size.y:
		for x: int in rect.size.x:
			var c: Vector2i = rect.position + Vector2i(x, y)
			if data.get_value(WorldData.Layer.PLACEABLE, c) != 0 or not Movement.can_stand(data, Arena.spawn_feet(c)):
				return false
	return true


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(name: String) -> void:
	await _wait(6)
	var panel: CraftingPanel = _main.hud.crafting
	print("FILM next_bench %s: %s, keys %s, panel %s, anvil's new rows %d" % [name, panel.station.kind, panel.bench_keys(), panel.panel_rect(), panel.fresh.count(Crafting.ANVIL)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
