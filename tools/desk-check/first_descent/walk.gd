extends SceneTree
## How long the picture stands still as somebody goes down into a wide dungeon and comes up again: on foot, as it is played (View3D has the dungeon
## built while he walks up to the way down, DeepAhead), and at once from where he stands (jump.gd: it is not built). For list.txt, one line alone each:
##   script|walk.gd|--map=new --look=ma --no-save
##   script|walk_two.gd|--map=new --look=ma --no-save
##   script|jump.gd|--map=new --look=ma --no-save
## Printed: DESCENT lines. The walk: how long until the dungeon is built, the longest frame before, during and after that. Then for down, up and
## down again: travel() itself, the rest of its frame and the frames after it (ms), and where it goes (Opening: ms since the last, ms in all, what).
## First of all how many 3D shaders the disk had before the game read any, and with each way how many pipelines were made in it: on 2027-01-01 some runs took a
## second over each way and others, of the same code, a tenth of one; why is not known.

const SETTLE: float = 6.0
const STAY: float = 3.0

var which: String = "walk"
var to: int = Config.MAP_DUNGEON
var on_foot: bool = true

var _main: Main
var _kept: int = 0


func _initialize() -> void:
	_kept = DirAccess.get_directories_at("user://shader_cache/SceneForwardClusteredShaderRD").size()
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or not blind and (View3D.live == null or View3D.live._curtain.visible):
		await process_frame
	_main = current_scene
	if to == Config.MAP_DUNGEON2:
		_main.world_progress().altar_tier = Config.ENTRANCE2_TIER
		_main.world.altar_tier_changed()
	_say("%d 3D shaders on the disk before, %d pipelines made by now" % [_kept, _made()])
	await _longest(SETTLE)
	_say("standing: the longest frame of %.0f s %.1f ms" % [STAY, await _longest(STAY)])
	if on_foot:
		await _walk()
	for turn: String in ["down", "up", "down again"]:
		await _pass(turn, Config.MAP_SURFACE if turn == "up" else to)
	quit()


## Straight to the way down, as fast as one walks.
func _walk() -> void:
	var d: WorldData = _main.world.data
	var way: Rect2i = SurfaceGen.entrance2_rect(d) if to == Config.MAP_DUNGEON2 else SurfaceGen.entrance_rect(d)
	var end: Vector2 = DungeonGen.arrival_below(way)
	var at: Vector2 = _main.player.sim_position
	var began: int = Time.get_ticks_msec()
	var last: int = Time.get_ticks_usec()
	var begun: int = -1
	var built: int = -1
	var worst: Array[float] = [0.0, 0.0, 0.0]  # before it is begun, while it is built, after
	var frames: Array[float] = [0.0, 0.0, 0.0]
	while at != end or built < 0 and View3D.live != null and Time.get_ticks_msec() - began < 20000:
		await process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		last = now
		at = at.move_toward(end, Config.WALK_SPEED * ms / 1000.0)
		_main.player.teleport(at)
		var part: int = 2 if built >= 0 else 1 if begun >= 0 else 0
		worst[part] = maxf(worst[part], ms)
		frames[part] += 1.0
		if View3D.live == null:
			continue
		if begun < 0 and View3D.live._ahead != null:
			begun = Time.get_ticks_msec() - began
		if built < 0 and View3D.live._delve_kept != null:
			built = Time.get_ticks_msec() - began
	_say("walked %d ms: the dungeon was begun after %d ms and there after %d ms (-1: not)" % [Time.get_ticks_msec() - began, begun, built])
	_say("the longest frame before that %.1f ms, meanwhile %.1f ms, after %.1f ms (%d, %d, %d frames)" % [worst[0], worst[1], worst[2], frames[0], frames[1], frames[2]])


func _pass(turn: String, map: int) -> void:
	Opening.begin()
	var made: int = _made()
	var last: int = Time.get_ticks_usec()
	var went: bool = _main.travel(map)
	Opening.at("travel()")
	var ms: PackedStringArray = []
	for i: int in 8:
		ms.append("%.0f" % ((Time.get_ticks_usec() - last) / 1000.0))
		last = Time.get_ticks_usec()
		await process_frame
		if i == 0:
			Opening.at("the rest of the frame")
		elif i == 1:
			Opening.at("the frame after")
	_say("%s: went %s; travel(), the rest of its frame, the frames after: %s ms; %d pipelines made" % [turn, went, " ".join(ms), _made() - made])
	for line: String in Opening.told():
		_say("%s: %s" % [turn, line])
	_say("%s: then the longest frame of %.0f s %.1f ms" % [turn, STAY, await _longest(STAY)])


## How many 3D pipelines were made since the start.
func _made() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) \
		+ RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)


func _say(line: String) -> void:
	print("DESCENT %s %s" % [which, line])


## Waits `sec` and says how long the longest frame was (ms).
func _longest(sec: float) -> float:
	var till: int = Time.get_ticks_msec() + roundi(sec * 1000.0)
	var worst: float = 0.0
	while Time.get_ticks_msec() < till:
		var t: int = Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
	return worst
