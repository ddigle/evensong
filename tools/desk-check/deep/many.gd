extends SceneTree
## Frame times in the second dungeon's ambush room (Ambush) with nobody, with one player's wave (12) and with five players' (24, the most there can be), all of them awake and striking; and the worst frame while they come up. It runs by itself (times.txt):
##   script|many.gd|--class=paladin --map=new --test-room=ambush2 --test-ally=archer,cleric,miner,herbalist --test-no-creatures --test-no-spawns
## Words, OUT's many.gd.txt: "MANY <how many>: <median> ms, 99% <ms>, worst <ms> over 600 frames; as they came worst <ms>". One picture of the most: OUT/many.png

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
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	while _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	var a: Arena = _main.arenas[Config.MAP_DUNGEON2]
	var middle: Vector2i = a.ambush.places[0].floor.get_center()
	a.roamers = null
	a.spawning = true  # an ambush comes only where things come by themselves; _whole keeps those away
	for pct: int in [0, 100, 200]:
		a.heretics.clear()
		a.ambush.emptied()
		for place: Ambush.Place in a.ambush.places:
			place.rest = 999999
		if pct > 0:
			a.ambush.waiting = Ambush.wave(a.map_id, pct)
			a.ambush.middle = middle
			a.ambush.after = _main.player.get_instance_id()
			a.ambush.next_in = 1
		_usec.clear()
		_on = true
		await _wait(a, 600)
		_on = false
		_usec.sort()
		var coming: float = _usec[-1] / 1000.0
		_usec.clear()
		_on = true
		while _usec.size() < FRAMES:
			_whole(a)
			await process_frame
		_on = false
		_usec.sort()
		print("MANY %d: %.2f ms, 99%% %.2f ms, worst %.2f ms over %d frames; as they came worst %.2f ms" % [a.alive_heretics(), _usec[FRAMES / 2] / 1000.0,
			_usec[FRAMES * 99 / 100] / 1000.0, _usec[FRAMES - 1] / 1000.0, FRAMES, coming])
	if not _blind and not _out.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/many.png" % _out)
	quit()


## Nobody falls: the players' HP and the foes', the bloated one's too (it burst, and stands there again).
func _whole(a: Arena) -> void:
	a.spawn_timer = 0
	for p: Player in _main.players_on(Config.MAP_DUNGEON2):
		p.vitals.hp = Config.PLAYER_HP_MAX
	for h: HereticSim in a.heretics:
		if h.alive():
			h.hp = h.max_hp()


func _wait(a: Arena, ticks: int) -> void:
	for i: int in ticks:
		_whole(a)
		await physics_frame
