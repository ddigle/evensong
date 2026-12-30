extends SceneTree
## Films what is made on its way from its row to its slot (ui/made_view.gd, docs/design/gear.md 발굴 "만드는 것이 보인다"), by its own clock: each picture is the same
## moment every time. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=9000 --class=herbalist --test-altar-tier=2 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/made_ingot_<1 | 2 | 3 | 4>.png (leaving, half way, about to land, landed), made_<sword | sword_lands | planks | wall | soup | potion | torch | fire | dust>.png
const SETS: Array[Array] = [
	# the picture, the station, the row, when (ms)
	["ingot_1", Crafting.ANVIL, &"ingot_iron", 70.0], ["ingot_2", Crafting.ANVIL, &"ingot_iron", 190.0],
	["ingot_3", Crafting.ANVIL, &"ingot_iron", 320.0], ["ingot_4", Crafting.ANVIL, &"ingot_iron", 440.0],
	["sword", Crafting.ANVIL, &"sword_t2", 150.0], ["sword_lands", Crafting.ANVIL, &"sword_t2", 520.0],
	["planks", Crafting.WORKBENCH, &"planks", 150.0], ["wall", Crafting.WORKBENCH, &"stone_wall", 150.0], ["soup", Crafting.WORKBENCH, &"mushroom_soup", 220.0],
	["potion", Crafting.ALCHEMY, &"potion_healing_common", 200.0], ["torch", Crafting.RELIC, &"torch", 200.0],
	["fire", Crafting.CIRCLE, &"bow_t2_fire", 200.0], ["dust", Crafting.CIRCLE, &"dust_ice", 200.0]]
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
	_main.hud.made.process_mode = Node.PROCESS_MODE_DISABLED  # by this script's clock alone
	await _wait(200)  # the picture comes up out of the dark at the start
	for one: Array in SETS:
		await _make(one)
	quit()


func _make(one: Array) -> void:
	var what: String = one[0]
	var inv: Inventory = _main.player.inventory
	inv.clear()
	for id: StringName in [&"ore_iron", &"ore_silver", &"ingot_silver", &"ingot_iron", &"ingot_copper", &"planks", &"log", &"stone_a", &"mushroom_a", &"meat",
			&"crystal_fire", &"crystal_ice"] as Array[StringName]:
		inv.add(id, 8)
	inv.add(&"wild_healing", 6, ItemDB.Grade.COMMON)
	inv.add(&"bow_t2", 1)
	var kind: StringName = one[1]
	var stands: Vector2i = Aim.feet_cell(_main.player.sim_position) + Vector2i(1, -1)
	var thing: int = Crafting.STATION_OF.find_key(kind)
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, stands, thing))
	_main.open_crafting(Crafting.station_near(_main.world.data, _main.player.sim_position))
	await _wait(3)
	var id: StringName = one[2]
	var row: int = _main.hud.crafting.recipes.find(Crafting.recipe(id))
	_main.hud.made.clear()  # the last one's
	_main.craft_row(row)
	for i: int in 60:
		if _main.hud.made.flights.is_empty():
			await process_frame
	var ms: float = one[3]
	_main.hud.made.step(ms)
	print("EVENSONG_FILM %s row=%d flights=%d specks=%d" % [what, row, _main.hud.made.flights.size(), _main.hud.made.specks.size()])
	await _shot(what)
	_main.close_crafting()
	await _wait(3)


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join("made_%s.png" % what))
	print("EVENSONG_FILM shot %s" % what)
