extends SceneTree
## Films the merchant's window, the settings and a workbench's window, whose words were misread (docs/design/art.md): each with the keyboard, then with a
## controller in hand; the settings with a skill's aiming on too.
## For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --time=day --weather=clear --test-no-spawns
## Pictures: OUT/shop.png, settings.png, settings_aim.png, craft.png, craft_pinned.png, pinned.png (that window shut), and each with _pad;
## chest.png and chest_nothing.png: a chest's, with something for its key to put away and with nothing.
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	var bag: Dictionary[StringName, int] = {&"log": 6, &"stone_a": 12, &"ore_iron": 1, &"money": 14, &"wild_healing": 4, &"mushroom_a": 3}
	for id: StringName in bag:
		_main.player.inventory.add(id, bag[id])
	await _wait(600)
	var shop: Vector2i = Merchant.tile_of(_main.world.data)
	_main.player.teleport(Vector2(shop * Config.TILE) + Vector2(8.0, 26.0))
	await _wait(60)
	for pad: bool in [false, true]:
		Pad.on = pad
		var end: String = "_pad" if pad else ""
		_main.open_shop(shop)
		await _wait(12)
		await _shot("shop" + end)
		_main.close_shop()
		await _wait(6)
		_main.pause_menu.open()
		_main.pause_menu._open_settings()
		for i: int in 20:
			await process_frame
		await _shot("settings" + end)
		_main.pause_menu._settings._toggle_aim()
		for i: int in 4:
			await process_frame
		await _shot("settings_aim" + end)
		_main.pause_menu._settings._toggle_aim()
		_main.pause_menu._settings._close()
		_main.pause_menu.close()
		await _wait(6)
	var p: Player = _main.player
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.WORKBENCH
	at.rect = Rect2i(Vector2i((p.sim_position / float(Config.TILE)).floor()), Vector2i.ONE)
	_main.set_physics_process(false)  # no bench stands there: the game would close the window
	for pad: bool in [false, true]:
		Pad.on = pad
		var end: String = "_pad" if pad else ""
		_main.open_crafting(at)
		await _wait(12)
		await _shot("craft" + end)
		_main.hud._pin(_main.hud.crafting.selected_recipe())
		await _wait(6)
		await _shot("craft_pinned" + end)
		_main.hud.crafting.close()
		_main.hud.set_open(false)
		await _wait(6)
		await _shot("pinned" + end)
		_main.hud._pin(null)
		await _wait(6)
	Pad.on = false
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"log", 2, ItemDB.Grade.NONE)
	for goes: bool in [true, false]:  # told here: no chest stands there for the game to ask
		_main.hud.chest.stows = func() -> bool: return goes
		_main.hud.chest.open_for(chest, at.rect, _main.current_map, p.inventory)
		_main.hud.set_open(true)
		await _wait(12)
		await _shot("chest" if goes else "chest_nothing")
		_main.hud.chest.close()
		_main.hud.set_open(false)
		await _wait(6)
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
