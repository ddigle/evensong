extends SceneTree
## The magic circle, the relic bench and the chest standing in the open field of the look "ma", and the chest open with its window. For list.txt (day and night):
## OUT/<day | night>_stands.png, <day | night>_chest.png
const FIELD: Vector2i = Vector2i(60, 74)
## Round him in the turned picture: the circle at his left, the bench up, the chest at his right.
const STAND: Array = [[Vector2i(-5, 1), WorldData.PLACEABLE_CIRCLE], [Vector2i(-2, -4), WorldData.PLACEABLE_RELIC], [Vector2i(2, -1), WorldData.PLACEABLE_CHEST]]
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
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	p.teleport(Arena.spawn_feet(FIELD))
	var w: GameWorld = _main.current_world()
	var chest: Rect2i = Rect2i()
	for one: Array in STAND:
		var at: Vector2i = one[0]
		var kind: int = one[1]
		var on: Rect2i = Rect2i(FIELD + at, WorldItems.FOOTPRINT_OF[kind])
		w.data.put_placeable(on, kind)
		for x: int in on.size.x:
			for y: int in on.size.y:
				w.fixtures.update_cell(on.position + Vector2i(x, y))
				w.decor.update_cell(on.position + Vector2i(x, y))  # no tuft through it: as where the game puts it down (GameWorld.apply_edit)
		if kind == WorldData.PLACEABLE_CHEST:
			chest = on
	await _wait(240)  # the picture comes up out of the dark at the start
	await _shot("stands")
	var box: WorldData.Chest = w.data.chest_at(chest.position)
	for s: Array in [[&"ore_iron", 12], [&"planks", 20], [&"ingot_silver", 4], [&"sword_t1", 1], [&"potion_healing", 3]]:
		var id: StringName = s[0]
		var n: int = s[1]
		Storage.put_in(box.slots, ItemStack.new(id, n, 1 if id == &"potion_healing" else 0), n)
	_main.open_chest(chest)
	await _wait(20)
	await _shot("chest")
	print("EVENSONG_FILM done")
	quit()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	print("EVENSONG_FILM %s he stands %s, chests %d, window %s" % [what, Arena.terrain_can_stand(_main.world.data, _main.player.sim_position), _main.world.data.footprints(WorldData.PLACEABLE_CHEST).size(), _main.chest_open()])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, CliOptions.current().time_pin, what])
