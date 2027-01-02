extends SceneTree
## Shots of what is made first at the station beside the one in use (docs/design/gear.md "곁의 것도 먼저", Crafting.Beside): at the anvil with bars and logs and no
## plank, without a workbench beside it and with one; the row just pressed; the relic bench of three raw materials; what the next step's line says of it with the bars there and logs alone; and the relic bench's torch. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/<alone | beside | pressed_<ticks> | made | three | line | torch>.png.
const PRESSED: PackedInt32Array = [2, 10, 22, 34]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _kept: Dictionary[String, Image] = {}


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
		print("FILM next_to: no clear ground")
		quit(1)
		return
	_main.player.teleport(Arena.spawn_feet(here))
	var inv: Inventory = _main.player.inventory
	for id: StringName in [&"planks", &"ingot_copper", &"ingot_silver"] as Array[StringName]:
		inv.note_seen(id)
	inv.add(&"ingot_iron", 4)
	inv.add(&"log", 6)
	_put(WorldData.PLACEABLE_ANVIL, here + Vector2i(-2, 0))
	await _wait(90)
	await _look(Crafting.ANVIL, &"sword_t1", "alone")
	_main.close_crafting()
	_put(WorldData.PLACEABLE_WORKBENCH, here + Vector2i(1, 0))
	await _wait(30)
	await _look(Crafting.ANVIL, &"sword_t1", "beside")
	_main.craft_row(_main.hud.crafting.selected)
	var age: int = 0
	for at: int in PRESSED:
		await _wait(at - age)
		age = at
		await _shot("pressed_%02d" % at)
	await _wait(60)
	await _shot("made")
	print("FILM next_to made: %s" % inv.describe())
	_main.close_crafting()
	inv.add(&"ore_iron", 3)
	inv.add(&"ore_copper", 5)
	_take_out([&"ingot_iron", &"planks"])
	await _look(Crafting.ANVIL, &"relic_bench", "three")
	_main.close_crafting()
	inv.add(&"ingot_copper", 2)
	inv.add(&"ingot_iron", 1)
	inv.add(Config.BOSS_RELIC, 1)
	await _wait(2 * Main.STATIONS_LOOK_TICKS + 30)
	print("FILM next_to line: %s" % [_main.hud.next_step])
	await _shot("line")
	_take_out([&"ingot_iron", &"ingot_copper"])
	_put(WorldData.PLACEABLE_RELIC, here + Vector2i(1, 2))
	await _wait(30)
	await _look(Crafting.RELIC, &"torch", "torch")
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	quit()


func _look(kind: StringName, id: StringName, name: String) -> void:
	_main.open_crafting(Crafting.station_of_kind_near(_main.world.data, _main.player.sim_position, kind))
	await _wait(20)
	var panel: CraftingPanel = _main.hud.crafting
	var r: Crafting.Recipe = Crafting.recipe(id)
	var i: int = panel.recipes.find(r)
	panel.selected = maxi(i, 0)
	panel.queue_redraw()
	var inv: Inventory = _main.player.inventory
	print("FILM next_to %s: %s at row %d, '%s', made first %s" % [name, id, i, Crafting.refusal(r, _main.player.class_id(), inv, _main.world_progress(), panel.surface, panel.chests),
		Crafting.steps(r, _main.player.class_id(), inv, _main.world_progress(), panel.surface, panel.chests).map(func(by: Crafting.Recipe) -> String: return by.id)])
	await _wait(4)
	await _shot(name)


func _take_out(ids: Array[StringName]) -> void:
	var inv: Inventory = _main.player.inventory
	for s: int in inv.size():
		if inv.slots[s] != null and ids.has(inv.slots[s].id):
			inv.slots[s] = null
	inv.changed.emit()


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
	if _blind:
		return
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
