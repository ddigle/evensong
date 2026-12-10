extends SceneTree
## Dungeon 1 (seed 1) in the new set on the real GameWorld, with things a fresh dungeon does not have: a lantern put down between a copper and
## an iron vein, cracked and mined walls, the broken shrine. A picture check only: nothing in the game loads it. Needs a window; the command is
## in ../prompts.md. --out=<folder>, --old for the old set.

var out_dir: String = ""
var w: GameWorld
var cam: Camera2D = Camera2D.new()


func _initialize() -> void:
	ArtStyle.fable = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--old":
			ArtStyle.fable = false
	_run.call_deferred()


func _shot(name: String, at: Vector2i) -> void:
	cam.position = Vector2(at * Config.TILE)
	cam.reset_smoothing()
	for i: int in 4:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name))
	print("SHOT ", name)


func _put(layer: int, c: Vector2i, value: int) -> void:
	w.apply_edit(EditLog.WorldEdit.new(layer, c, value))


func _run() -> void:
	DisplayServer.window_set_size(Config.VIEW_SIZE)
	root.content_scale_size = Config.VIEW_SIZE
	await process_frame
	w = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	w.map_id = Config.MAP_DUNGEON
	root.add_child(w)
	await process_frame
	w.generate(1)
	w.add_child(cam)
	cam.make_current()
	w.lighting.set_evening(true)
	_put(WorldData.Layer.PLACEABLE, Vector2i(38, 39), WorldData.PLACEABLE_TORCH)
	await _shot("ore_lantern.png", Vector2i(38, 38))
	# Cracks: the room's north wall, three stages from the left; its south wall; then a hole dug through the rock.
	for i: int in 3:
		for c: Vector2i in [Vector2i(34 + i, 32), Vector2i(37 + i, 41)]:
			_put(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, maxi(1, Walls.max_hits(w.data, c) * (i + 1) / 3 - (1 if i == 2 else 0))))
	for c: Vector2i in [Vector2i(33, 38), Vector2i(32, 38), Vector2i(31, 38), Vector2i(31, 39), Vector2i(31, 40), Vector2i(32, 40), Vector2i(30, 37), Vector2i(30, 38)]:
		_put(WorldData.Layer.WALL, c, 0)
	_put(WorldData.Layer.PLACEABLE, Vector2i(35, 38), WorldData.PLACEABLE_TORCH)
	await _shot("cracks_mined.png", Vector2i(35, 38))
	print("verify ", w.cave.verify(), " ", w.fixtures.verify())
	var rect: Rect2i = DungeonGen.shrine_rect(w.data)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			_put(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_SHRINE_BROKEN)
	_put(WorldData.Layer.PLACEABLE, rect.position + Vector2i(0, 3), WorldData.PLACEABLE_TORCH)
	await _shot("shrine_broken.png", rect.get_center())
	w.lighting.set_evening(false)
	await _shot("cracks_mined_lit.png", Vector2i(35, 38))
	quit()
