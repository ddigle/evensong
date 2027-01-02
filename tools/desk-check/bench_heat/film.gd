extends SceneTree
## Films the light at the anvil while a piece just mended is hot, and at the alchemy table while each of the three potions simmers (docs/design/gear.md "세계의
## 모루와 솥도", Glints3D.heat), by day and at night. Prints how bright the middle of the picture is beside what it was with nothing hot. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=<day | night> --class=herbalist --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/<anvil | heal | buff | poison>_<cold | ticks since it was made | struck_ticks since>.png.
const HEATS: PackedInt32Array = [15, 26, 34]
const AFTER: PackedInt32Array = [4, 14]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _kept: Dictionary[String, Image] = {}
var _cold: float = 0.0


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
			if (here.x < 0 or c.distance_squared_to(altar) < here.distance_squared_to(altar)) and _clear(data, Rect2i(c - Vector2i(3, 2), Vector2i(7, 4))):
				here = c
	if here.x < 0:
		print("FILM bench_heat: no clear ground")
		quit(1)
		return
	data.put_placeable(Rect2i(here + Vector2i(-2, -1), WorldItems.FOOTPRINT_OF[WorldData.PLACEABLE_ANVIL]), WorldData.PLACEABLE_ANVIL)
	data.put_placeable(Rect2i(here + Vector2i(1, -1), WorldItems.FOOTPRINT_OF[WorldData.PLACEABLE_ALCHEMY]), WorldData.PLACEABLE_ALCHEMY)
	_main.player.teleport(Arena.spawn_feet(here))
	_main.player.gear_on = true
	var inv: Inventory = _main.player.inventory
	inv.add(&"ingot_iron", 5)
	inv.add(&"ingot_copper", 5)
	inv.add(&"planks", 5)
	for herb: StringName in Crafting.HERB_OF.values():
		inv.add(herb, 2, ItemDB.Grade.COMMON)
	inv.add_stack(ItemStack.new(&"sickle_t1", 1, 0, 50))
	await _wait(90)
	await _one("anvil", Crafting.ANVIL, &"repair_sickle_t1")
	await _one("heal", Crafting.ALCHEMY, &"potion_healing_common")
	await _one("buff", Crafting.ALCHEMY, &"potion_buff_common")
	await _one("poison", Crafting.ALCHEMY, &"potion_poison_common")
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	quit()


func _one(name: String, kind: StringName, id: StringName) -> void:
	_main.open_crafting(Crafting.station_of_kind_near(_main.world.data, _main.player.sim_position, kind))
	await _wait(20)
	var panel: CraftingPanel = _main.hud.crafting
	panel.selected = maxi(panel.recipes.find(Crafting.recipe(id)), 0)
	await _shot(name, "cold")
	_main.craft_row(panel.selected)
	print("FILM bench_heat %s: %s" % [name, "hot" if panel.hammer != null else "NOT HOT"])
	var age: int = 0
	for at: int in HEATS:
		await _wait(at - age)
		age = at
		await _shot(name, "%02d" % at)
	_main.craft_row(panel.selected)
	age = 0
	for at: int in AFTER:
		await _wait(at - age)
		age = at
		await _shot(name, "struck_%02d" % at)
	_main.close_crafting()
	await _wait(60)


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


func _shot(name: String, what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	_kept["%s_%s" % [name, what]] = img
	var much: float = _middle(img)
	if what == "cold":
		_cold = much
	print("FILM bench_heat %s %s: %.2f of cold" % [name, what, much / maxf(_cold, 0.001)])


## How bright the ground round the station is: the middle of the picture, left of the window.
func _middle(img: Image) -> float:
	var s: Vector2 = Vector2(img.get_size())
	var part: Image = img.get_region(Rect2i(Vector2i(s * Vector2(0.36, 0.3)), Vector2i(s * Vector2(0.3, 0.35))))
	part.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return part.get_pixel(0, 0).get_luminance()
