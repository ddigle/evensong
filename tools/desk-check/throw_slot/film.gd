extends SceneTree
## The herbalist's skill row with the sickle, a healing potion and a poison in hand: does it say that 1 needs a potion?
## For list.txt. Pictures: OUT/throw_<sickle | healing | poison>.png.
const HELD: Dictionary[String, StringName] = {"sickle": &"sickle", "healing": &"potion_healing", "poison": &"potion_poison"}

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	var bag: Inventory = _main.player.inventory
	bag.add(&"potion_healing", 3)
	bag.add(&"potion_poison", 2)
	await _wait(500)  # the first words on screen are gone
	for what: String in HELD:
		for i: int in bag.hotbar_size:
			if bag.stack_at(i) != null and bag.stack_at(i).id == HELD[what]:
				bag.select(i)
		await _wait(20)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/throw_%s.png" % [OS.get_environment("OUT"), what])
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
