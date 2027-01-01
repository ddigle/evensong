extends SceneTree
## Films the one more blow on a new piece of gear (items/hammer.gd, docs/design/gear.md "망치질"): the card before it, the metal at its brightest, struck in time,
## and left alone; then four struck in time one after another, whose sparks grow (Feel.HAMMER_PAIRS). For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=paladin --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/newhot_<before | bright | struck | left>.png, newhot_run<1..4>_<ticks since>.png
const SWORD: StringName = &"sword_t1"
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _row: int = -1


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(200)  # the picture comes up out of the dark at the start
	var inv: Inventory = _main.player.inventory
	inv.clear()
	inv.add(&"ingot_iron", 12)
	inv.add(&"planks", 9)
	var stands: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(1, -1)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, WorldData.PLACEABLE_ANVIL))
	_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
	_row = _main.hud.crafting.recipes.find(Crafting.recipe(SWORD))
	_main.hud.crafting.selected = _row
	await _wait(10)
	await _shot("before")
	_main.craft_row(_row)
	await _until(Config.HAMMER_FROM_TICKS + 4)
	await _shot("bright")
	await _cool()
	_main.craft_row(_row)
	await _until(Config.HAMMER_FROM_TICKS + 4)
	_main.craft_row(_row)
	await _wait(5)
	await _shot("struck")
	await _cool()
	_main.craft_row(_row)
	await _until(Config.HAMMER_TICKS)
	await _wait(3)
	await _shot("left")
	for run: int in 4:
		for age: int in [5, 11, 16]:
			await _cool()
			inv.clear()
			inv.add(&"ingot_iron", 12)
			inv.add(&"planks", 9)
			_main.hud.crafting.in_time = run
			_main.craft_row(_row)
			await _until(Config.HAMMER_FROM_TICKS + 4)
			_main.craft_row(_row)
			await _wait(age)
			await _shot("run%d_%d" % [run + 1, age])
	quit()


## Till the metal is `t` ticks old.
func _until(t: int) -> void:
	while _main.hud.crafting.hammer != null and _main.hud.crafting.hammer.ticks < t:
		await physics_frame


func _cool() -> void:
	while _main.hud.crafting.hammer != null:
		await physics_frame


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var h: Hammer = _main.hud.crafting.hammer
	var made: Array = _main.player.inventory.slots.filter(func(s: ItemStack) -> bool: return s != null and s.id == SWORD).map(func(s: ItemStack) -> int: return s.tempered)
	print("NEWHOT %s: row %d, metal %s, swords do not wear for %s, notes %s" % [what, _row, "cold" if h == null else "%d ticks, %s" % [h.ticks, Hammer.Blow.keys()[h.blow]],
		made, _main.hud._note_texts])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.path_join("newhot_%s.png" % what))
