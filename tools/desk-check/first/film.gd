extends SceneTree
## Films the first morning of a new world as a player finds it: the first screen as it comes up, a little later, and the windows of the first day: the bag,
## the workbench, the anvil, the relic bench and the merchant's shop with a little of everything in the bag. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin
## (without --map=new the village a world of the menu gets). Pictures: OUT/first_<map>_<seed>_<class>_<what>.png
## A FILM line: the tiles the player, the altar and the merchant stand on, and how many people live there.
const LATER: PackedInt32Array = [20, 240, 600]

var _out: String = ""
var _blind: bool = false
var _name: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or main.world == null or main.world.data == null or main.folk == null:
		await physics_frame
	var o: CliOptions = CliOptions.current()
	_name = "%s_%d_%s" % ["new" if OS.get_cmdline_user_args().has("--map=new") else "old", o.world_seed, main.player.class_id()]
	var age: int = 0
	for at: int in LATER:
		while age < at:
			await physics_frame
			age += 1
		await _shot("%03d" % at)
	var d: WorldData = main.world.data
	var shop: Vector2i = Merchant.tile_of(d)
	print("FILM %s at %s altar %s merchant %s folk %d" % [_name, main.player.sim_position / Config.TILE, d.altar_rect, shop, main.folk.views.size()])
	var bag: Inventory = main.player.inventory
	for it: Array in [[&"log", 12], [&"planks", 8], [&"stone_a", 9], [&"stone_c", 4], [&"stone_mould", 3], [&"ore_copper", 6], [&"ore_iron", 5], [&"ingot_copper", 2],
			[&"wild_healing", 4], [&"mushroom_a", 3], [&"hide_worn", 2], [&"money", 40], [&"torch", 3], [&"boss_relic", 1], [&"saint_relic", 1]] as Array[Array]:
		var id: StringName = it[0]
		var n: int = it[1]
		bag.add(id, n)
	main.toggle_tab()
	await _wait(12)
	await _shot("bag")
	main.hud.set_open(false)
	main.set_physics_process(false)  # no such station stands there: the window would be shut again
	for kind: StringName in [Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC] as Array[StringName]:
		var at: Crafting.StationAt = Crafting.StationAt.new()
		at.kind = kind
		at.rect = Rect2i(Vector2i((main.player.sim_position / float(Config.TILE)).floor()), Vector2i.ONE)
		main.open_crafting(at)
		await _wait(12)
		await _shot("%s" % kind)
		main.close_crafting()
		await _wait(4)
	main.set_physics_process(true)
	if shop != Walls.NO_CELL:
		main.player.teleport(Vector2(shop * Config.TILE) + Vector2(8.0, 26.0))
		await _wait(30)
		main.open_shop(shop)
		await _wait(12)
		await _shot("shop")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	print("FILM %s_%s" % [_name, what])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/first_%s_%s.png" % [_out, _name, what])
