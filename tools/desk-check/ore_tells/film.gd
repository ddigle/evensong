extends SceneTree
## Films what an ore tells before a bar of it was ever melted (Crafting.knows), and the row under the leader's line once the potions are in the bag. For list.txt:
##   script|film.gd|--class=paladin --map=new --look=ma --seed=9 --time=9000 --weather=clear --test-no-spawns --test-no-creatures
## Pictures: OUT/ore_iron.png (the first anvil, four iron ores: the sword is there), ore_copper.png (then the copper: armour and hat), ore_silver.png (ten silver
## ores), ore_coat.png (no window: three potions, no armour), ore_circle.png (the note of a first crystal), ore_way.png (the altar raised, silver enough, up here) and
## ore_down.png (the second dungeon: what its walls are good for)
const WAIT: int = 200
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
	_main.hud.set_process_input(false)  # the desktop's own mouse is not his
	_main.hud.crafting.set_process_input(false)
	_main.player.local_input = false
	await _wait(WAIT)  # the picture comes up out of the dark at the start
	var inv: Inventory = _main.player.inventory
	inv.clear()
	inv.seen.clear()
	_main._next_met.assign([Crafting.WORKBENCH, Crafting.ANVIL])
	_main.fresh_rows.meet(Crafting.ANVIL)
	var stands: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(1, -1)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, WorldData.PLACEABLE_ANVIL))
	_main.world.decor.update_cell(stands)
	inv.add(&"planks", 4)
	inv.add(&"stone_a", 6)
	await _wait(3)
	for what: Array in [["iron", &"ore_iron", 4], ["copper", &"ore_copper", 2], ["silver", &"ore_silver", 10]]:
		var id: StringName = what[1]
		var n: int = what[2]
		inv.add(id, n)
		await _wait(3)
		_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
		_main.hud.hover_point = Hud.NOWHERE
		await _wait(3)
		await _shot(str(what[0]))
		_main.close_crafting()
		await _wait(3)
	inv.clear()
	inv.add(&"sword_t1", 1)
	inv.add(&"ore_iron", 1)
	inv.add(&"potion_healing", Main.LEADER_POTIONS)
	await _wait(60)  # past Main.ERRAND_LOOK_TICKS
	await _shot("coat")
	inv.add(&"crystal_fire", 1)
	await _wait(20)
	await _shot("circle")
	_main.world_progress().altar_tier = 1
	inv.add(&"ore_silver", 4)
	await _wait(60)
	await _shot("way")
	inv.remove(inv.slots.find_custom(func(s: ItemStack) -> bool: return s != null and s.id == &"ore_silver"), 3)
	_main.travel(Config.MAP_DUNGEON2)
	await _wait(WAIT)
	await _shot("down")
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	print("EVENSONG_FILM %s rows=%s line=%s | %s" % [what, _main.hud.crafting.recipes.map(func(r: Crafting.Recipe) -> String: return NamesKo.recipe_label(r)) if _main.crafting_open() else [],
		" ".join(_main.hud.next_step), _main.hud.next_hint], _main.hud.note_rows()[0] if not _main.hud.note_rows().is_empty() else "")
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("ore_%s.png" % what))
	print("EVENSONG_FILM shot %s" % what)
