extends SceneTree
## The pilgrim's pack by a wall of the second dungeon, a dead one's sack on the next tile but one. OUT/load_<look>_<lamp | dark>.png
const TILE: Vector2i = Vector2i(0, 1)
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	await _wait(60)
	_main.travel(Config.MAP_DUNGEON2)
	await _wait(150)
	var by: Vector2i = _by_a_wall(p.data, Vector2i(p.sim_position) / Config.TILE)
	print("EVENSONG_FILM stands: %s on %s" % [Arena.terrain_can_stand(p.data, Arena.spawn_feet(by + TILE)), by])
	var w: GameWorld = _main.worlds[Config.MAP_DUNGEON2]
	w.fixtures._add_load(by)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, by + Vector2i(2, 0), WorldData.PLACEABLE_BAG))
	p.teleport(Arena.spawn_feet(by + Vector2i(1, 2)))
	await _wait(120)
	await _shot("dark")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, by + Vector2i(-2, 1), WorldData.PLACEABLE_TORCH))
	await _wait(90)
	await _shot("lamp")
	print("EVENSONG_FILM done")
	quit()


## The nearest tile to `from` with a wall over it and room before it and beside it.
func _by_a_wall(d: WorldData, from: Vector2i) -> Vector2i:
	var best: Vector2i = from
	var far: int = 1 << 30
	for y: int in range(2, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			var c: Vector2i = Vector2i(x, y)
			var off: int = (c - from).length_squared()
			if off >= far or off < 36 or Arena.terrain_can_stand(d, Arena.spawn_feet(c - TILE)):
				continue
			var room: bool = true
			for j: int in 4:
				for i: int in range(-3, 4):
					room = room and Arena.terrain_can_stand(d, Arena.spawn_feet(c + Vector2i(i, j)))
			if room:
				best = c
				far = off
	return best


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/load_%s_%s.png" % [OS.get_environment("OUT"), "ma" if MapCam.now == MapCam.MA else "was", what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
