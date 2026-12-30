extends SceneTree
## Somebody who comes into the leader's room while he sleeps (Config.BOSS wake_px): is he seen from the door, does he look as if he had not noticed, and is it
## seen that he wakes? From every door of the room one stands in it, goes on to WALKS tiles from him, then to where he wakes. For list.txt.
## Pictures: OUT/<door>_door.png, _<tiles>.png, _wakes_<ticks>.png; words: a FILM line for each, with whether he is up.

const WALKS: PackedFloat32Array = [5.0, 3.3]
const AFTER: PackedInt32Array = [2, 10, 24, 40]

var _out: String = ""
var _blind: bool = false
var _main: Main
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var f: BossFight = _main.boss_fight()
	var p: Player = _main.player
	f.wakes_within = Config.BOSS["wake_px"]  # --test-boss had made it the whole room
	for i: int in 200:
		await physics_frame
	for door: int in f.room.doors.size():
		f.reset("film")
		f.sim.state = BossSim.State.SLEEP
		f.sim.pos = f.sim.home
		var at: Vector2 = Arena.spawn_feet(f.room.doors[door])
		await _stand(p, at)
		await _shot("%d_door" % door, f, p)
		for tiles: float in WALKS:
			var to: Vector2 = f.sim.home + (at - f.sim.home).normalized() * tiles * Config.TILE
			if to.distance_to(f.sim.home) < at.distance_to(f.sim.home) and Movement.can_stand(p.data, to):
				await _stand(p, to)
				await _shot("%d_%.1f" % [door, tiles], f, p)
		p.teleport(f.sim.home + (at - f.sim.home).normalized() * (f.wakes_within - 2.0))
		while not f.sim.awake():
			await physics_frame
		for ticks: int in AFTER:
			while f.sim.fight_ticks < ticks:
				p.vitals.hp = Config.PLAYER_HP_MAX
				await physics_frame
			await _shot("%d_wakes_%02d" % [door, ticks], f, p)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done")
	quit()


func _stand(p: Player, at: Vector2) -> void:
	p.teleport(at)
	for i: int in 60:
		p.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(name: String, f: BossFight, p: Player) -> void:
	print("FILM %s up=%s far=%.1f" % [name, f.sim.awake(), p.sim_position.distance_to(f.sim.pos) / Config.TILE])
	if _blind:
		return
	paused = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
	paused = false
