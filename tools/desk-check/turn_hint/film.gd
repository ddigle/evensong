extends SceneTree
## Films how the hotbar is turned, beside it for a character made just now (docs/design/art.md): as he starts (the weapon and the torches), with more to pick, with a
## controller in hand, with the armour slot shown (a piece nearly broken), with the bag open, and once he has turned it.
## For list.txt:
##   script|film.gd|--map=new --seed=8 --class=paladin --time=day --weather=clear --test-no-spawns
## Pictures: OUT/start.png, two.png, pad.png, armour.png, bag.png, turned.png.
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
	var c: Vector2i = Vector2i(64, 50)
	print("EVENSONG_FILM stands %s" % Arena.terrain_can_stand(_main.world.data, Arena.spawn_feet(c)))
	_main.player.teleport(Arena.spawn_feet(c))
	await _wait(600)
	_main.hud.first_keys = null
	_main.hud.turn_hint = TurnHint.new()
	await _shot("start")
	var bag: Dictionary[StringName, int] = {&"log": 1, &"planks": 3, &"stone_a": 12, &"torch": 3}
	for id: StringName in bag:
		_main.player.inventory.add(id, bag[id])
	await _shot("two")
	Pad.on = true
	_main.hud.relabel()
	await _shot("pad")
	Pad.on = false
	_main.hud.relabel()
	var plate: ItemStack = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.COMMON)
	plate.durability = 1
	_main.player.inventory.armor = plate
	_main.player.inventory.changed.emit()
	await _shot("armour")
	_main.player.inventory.armor = null
	_main.hud.set_open(true)
	await _shot("bag")
	_main.hud.set_open(false)
	for i: int in TurnHint.TURNS:
		_main.select_hotbar(1)
	await _shot("turned")
	quit()


func _shot(name: String) -> void:
	await _wait(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
