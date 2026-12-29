extends SceneTree
## Frame times in the open tomb's room (docs/design/foes.md, 발굴 5) with nobody, one pack for one, one for four (20 hounds) and the most there can be (30), every one of them awake
## and biting. For list.txt, which is to run by itself:
##   script|many.gd|--class=paladin --test-room=tomb --test-ally=archer,cleric,miner --test-no-creatures --weather=clear --test-no-spawns
## Words, OUT's many.gd.txt: "MANY <hounds> hounds: <median> ms, 99% <ms>, worst <ms> over 600 frames"; pictures OUT/many_<hounds>.png.

const FRAMES: int = 600

var _main: Main
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless"
var _usec: PackedInt64Array = []
var _on: bool = false
var _was: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _process(_delta: float) -> bool:
	var now: int = Time.get_ticks_usec()
	if _on:
		_usec.append(now - _was)
	_was = now
	return false


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	while _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	if a.tomb == null:
		print("MANY: this world's second dungeon has no tomb")
		quit()
		return
	for n: int in [0, 5, 20, 30]:
		_hounds(a, n)
		await _wait(a, 300)
		_usec.clear()
		_on = true
		while _usec.size() < FRAMES:
			_whole(a)
			await process_frame
		_on = false
		_usec.sort()
		print("MANY %d hounds: %.2f ms, 99%% %.2f ms, worst %.2f ms over %d frames" % [a.alive_heretics(), _usec[FRAMES / 2] / 1000.0, _usec[FRAMES * 99 / 100] / 1000.0,
			_usec[FRAMES - 1] / 1000.0, FRAMES])
		if not _blind and not _out.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/many_%d.png" % [_out, n])
	quit()


## `n` hounds up in the room, as Tomb brings them.
func _hounds(a: Arena, n: int) -> void:
	a.heretics.clear()
	var here: Array[Player] = _main.players_on(Config.MAP_DUNGEON2)
	while a.heretics.size() < n:
		var at: Array[Vector2] = a.tomb._places(a, here, mini(n - a.heretics.size(), 2), false)
		if at.is_empty():
			break
		for feet: Vector2 in at:
			a.tomb._came(a, a.spawn_heretic(feet, HereticSim.HOUND), here)


func _whole(_a: Arena) -> void:
	for p: Player in _main.players_on(Config.MAP_DUNGEON2):
		p.vitals.hp = Config.PLAYER_HP_MAX


func _wait(a: Arena, ticks: int) -> void:
	for i: int in ticks:
		_whole(a)
		await physics_frame
