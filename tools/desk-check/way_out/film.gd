extends SceneTree
## Films Space alone, no direction held, by one who strikes at the saint under its slam or on its beam (WayOut): out of it, or to the middle of it as he looked? For list.txt.
## Pictures: OUT/<attack>_<ticks since Space>.png; words: a FILM line for each, with how far he is from it.

const PRESSED_AT: int = 20
const AT: PackedInt32Array = [-1, 4, 9, 30]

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
	_main.first_dodge.knows = true
	var f: BossFight = _main.boss_fight()
	var p: Player = _main.player
	var attack: int = f.test_attack
	p.local_input = false
	for i: int in 120:
		f.sim.recover = 200
		p.vitals.invuln_ticks = 6
		await physics_frame
	f.sim.adds_called = true
	f.sim.crosses = 0
	p.teleport(f.sim.pos + Vector2(-26, 0))
	p.vitals.invuln_ticks = 0
	await physics_frame
	f.begin_attack(attack, p, [p] as Array[Player])
	var began: int = f.sim.fight_ticks
	var left: PackedInt32Array = AT.duplicate()
	while not left.is_empty():
		var now: int = f.sim.fight_ticks - began
		p.tick_controls(Vector2i.ZERO, f.sim.pos, true, now == PRESSED_AT - 6, false, 1.0 / 60.0, now == PRESSED_AT)
		await physics_frame
		if now - PRESSED_AT >= left[0]:
			await _shot("%s_%02d" % [BossSim.ATTACK_NAMES[attack], left[0]], f, p)
			left.remove_at(0)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done hp=%d" % p.vitals.hp)
	quit()


func _shot(name: String, f: BossFight, p: Player) -> void:
	print("FILM %s off=%s hp=%d dashing=%s drawn=%s word=%s" % [name, (p.sim_position - f.sim.pos).round(), p.vitals.hp, p.vitals.dashing(), Aim.SECTOR_OFFSETS[p.shown.sector], p.head_name.text if _main.first_slam.shown and p.head_name != null else "-"])
	if _blind:
		return
	paused = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
	paused = false
