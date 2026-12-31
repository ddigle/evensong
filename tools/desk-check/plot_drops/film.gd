extends SceneTree
## Films what lies on a plot as the houses rise (Village.raise_edits): silver and a crystal on the smithy's ground, a death bag on the inn's; then the
## smithy standing with the things beside it, and the note that names the bag. For list.txt:
##   script|film.gd|--map=new --seed=3 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
##   script|film.gd|--village=oak --seed=3 --time=9000 --test-no-spawns --test-no-creatures --weather=clear --tag=oak
##   script|film.gd|--village=near --seed=3 --time=9000 --test-no-spawns --test-no-creatures --weather=clear --tag=near
## Pictures: OUT/plot<tag>_<before | after | note>.png; what stands and where the things lie on stdout.

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _tag: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = "_" + a.trim_prefix("--tag=")
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	var d: WorldData = _main.world.data
	var smithy: Vector2i = _low(d, &"smithy")
	var inn: Vector2i = _low(d, &"inn")
	var things: Array[StringName] = [&"money", &"crystal_earth", &"log"]
	for i: int in things.size():
		_main.world.apply_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(d.new_drop_id(), things[i], 3, 0, (smithy + Vector2i(i - 1, 0)) * Config.TILE + Vector2i(8, 8))))
	_main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, inn, WorldData.PLACEABLE_BAG))
	await _go_to(Morning.middle_px(smithy + Vector2i(0, 4)), 120)
	await _shot("before")
	_main.world_progress().altar_tier = 1
	_main.world.altar_tier_changed()
	_main.raise_village()
	await _wait(150)
	await _shot("after")
	await _go_to(Morning.middle_px(inn + Vector2i(0, 4)), Village.RAISE_RETRY_TICKS * (Village.WAIT_NOTE_TRIES + 1))
	await _shot("note")
	quit()


## The middle of the lowest row of plot `id` with three cells side by side: the house's own, not a post of its yard.
func _low(d: WorldData, id: StringName) -> Vector2i:
	var cells: Array[Vector2i] = Village.layout_of(d).plot(id).cells
	var row: Array[Vector2i] = []
	for c: Vector2i in cells:
		if not cells.has(c + Vector2i.LEFT) or not cells.has(c + Vector2i.RIGHT):
			continue
		if row.is_empty() or c.y > row[0].y:
			row = [c]
		elif c.y == row[0].y:
			row.append(c)
	row.sort()
	return Village.origin_of(d) + row[row.size() / 2]


func _go_to(feet: Vector2, ticks: int) -> void:
	_main.player.teleport(feet)
	_main.camera.follow()
	await _wait(ticks)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String) -> void:
	var d: WorldData = _main.world.data
	var lie: PackedStringArray = []
	for id: int in d.drop_ids():
		lie.append("%s %s" % [d.drops[id].item, d.drops[id].cell()])
	print("FILM plot%s %s: smithy %s, inn %s, %s, %s" % [_tag, what, Village.raised(d, &"smithy"), Village.raised(d, &"inn"), lie, _main.hud._note_texts])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/plot%s_%s.png" % [_out, _tag, what])
