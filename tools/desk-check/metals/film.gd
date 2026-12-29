extends SceneTree
## The open bag with the weapons of all three metals: bronze, iron, silver (assets/concept/05-ui/fable-icons/src/build.py). For list.txt:
##   script|film.gd|--class=paladin --test-no-spawns --test-no-creatures --weather=clear --time=day
## Pictures: OUT/metals_<hotbar | bag>.png.
const KINDS: Array[String] = ["sword", "pickaxe", "sickle", "bow", "holy_light"]


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main:
		await process_frame
	await _wait(200)
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		quit()
		return
	var inv: Inventory = (current_scene as Main).player.inventory
	for tier: String in ["", "_t1", "_t2"] as Array[String]:
		for kind: String in KINDS:
			inv.add(StringName(kind + tier), 1)
	await _wait(20)
	await _shot("hotbar")
	var key: InputEventAction = InputEventAction.new()
	key.action = &"toggle_inventory"
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(40)
	await _shot("bag")
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(named: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/metals_%s.png" % [OS.get_environment("OUT"), named])
