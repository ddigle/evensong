extends SceneTree
## What shines in its own colour (solid.gdshader): a plain lantern on the grass, the village's windows, its altar, a small shrine, the
## dungeon's. For list.txt. Pictures: OUT/<map>_<what>.png.
var _main: Main
var _world: GameWorld
var _tag: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	if DisplayServer.get_name() == "headless":
		_main.add_child(View3D.new(_main))
	while View3D.live == null:
		await process_frame
	await _wait(260)
	_world = _main.current_world()
	_main.player.local_input = false
	_main.hud.visible = false
	var d: WorldData = _world.data
	_tag = "%s%d" % [Village.Kind.find_key(Village.kind_of(d)), _main.current_map]
	var here: Vector2i = Vector2i(_main.player.sim_position / Config.TILE)
	for x: int in [-4, 3] as Array[int]:
		_world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, here + Vector2i(x, 0), WorldData.PLACEABLE_LANTERN))
	await _take("lantern", here)
	if Village.present(d):
		var places: Dictionary[String, Vector2i] = Village.layout_of(d).places
		for what: String in ["inn", "chapel", "smithy"] as Array[String]:
			if places.has(what):
				await _take(what, Village.origin_of(d) + places[what])
	for what: int in [WorldData.PLACEABLE_ASH_SHRINE, WorldData.PLACEABLE_SHRINE] as Array[int]:
		var at: int = d.layers[WorldData.Layer.PLACEABLE].find(what)
		if at >= 0:
			await _take("thing%d" % what, Vector2i(at % d.size.x, at / d.size.x) + Vector2i(0, 3))
	quit()


func _take(name: String, at: Vector2i) -> void:
	_main.player.teleport(Arena.spawn_feet(at))
	_main.camera.follow()
	await _wait(100)
	print("PANES %s_%s at %s" % [_tag, name, at])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _tag, name])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
