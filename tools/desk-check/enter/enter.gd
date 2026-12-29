extends SceneTree
## Going down into a dungeon in the running game: how long the frames of it take. For list.txt, one line only (the runner starts four at once):
##   script|enter.gd|--map=new --test-no-creatures
## Each dungeon three times: "first" (its picture is made too), "again" (nothing to count: Arena.step's two walks over the map are kept) and "mined"
## (a rock went meanwhile: both walks again, the picture as before), so mined over again is what the walks cost. A line ENTER each: the frame
## travel() is in, the FRAMES after it, and the longest of the SECONDS after them (the first spawn try is among those). All goes to OUT/enter.txt, a
## picture after each to OUT/enter_<dungeon>_<turn>.png.

const FRAMES: int = 6
const SECONDS: float = 7.0

var _main: Main
var _log: FileAccess


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	if not blind:
		_log = FileAccess.open(OS.get_environment("OUT") + "/enter.txt", FileAccess.WRITE)
	for i: int in 200:
		await process_frame
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
		for turn: String in ["first", "again", "mined"]:
			var a: Arena = _main.arenas[map]
			if turn == "mined":
				_mine(a)
			await _enter(map, turn, blind)
			_main.travel(Config.MAP_SURFACE)
			for i: int in 60:
				await process_frame
	quit()


func _enter(map: int, turn: String, blind: bool) -> void:
	var a: Arena = _main.arenas[map]
	var walks: int = a.grounds_walked
	var last: int = Time.get_ticks_usec()
	if not _main.travel(map):
		_say("ENTER %s %s: refused" % [Config.MAP_NAMES[map], turn])
		return
	var ms: PackedStringArray = []
	var most: float = 0.0
	var begun: int = last
	while Time.get_ticks_usec() - begun < SECONDS * 1000000.0:
		await process_frame
		var now: int = Time.get_ticks_usec()
		if ms.size() <= FRAMES:
			ms.append("%.1f" % ((now - last) / 1000.0))
		else:
			most = maxf(most, (now - last) / 1000.0)
		last = now
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
	_say("ENTER %s %s: %s ms, then at most %.1f ms; ground walked %d, came %d" % [Config.MAP_NAMES[map], turn, " ".join(ms), most, a.grounds_walked - walks, a.heretics.size()])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/enter_%s_%s.png" % [OS.get_environment("OUT"), Config.MAP_NAMES[map], turn])


## A rock by a spawn tile gone.
func _mine(a: Arena) -> void:
	for c: Vector2i in a.spawn_cells:
		if Walls.kind_at(a.data, c + Vector2i.DOWN) == Walls.KIND_ROCK:
			_main.worlds[a.map_id].apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c + Vector2i.DOWN, 0))
			return


func _say(line: String) -> void:
	print(line)
	if _log != null:
		_log.store_line(line)
		_log.flush()
