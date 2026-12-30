extends SceneTree
## Films a boss striking at one of four while a circle comes up under another (Config.BOSS_ASIDE): is it seen whose blow is whose, and that the second comes later?
## Four stand still round the boss in its second half; it strikes at the local player three times, so the circle goes round the other three. For list.txt.
## Pictures: OUT/<attack>_<whose turn>_<ticks since the blow began>.png; words: a FILM line for each, with what is on the ground.

## Where they stand round it (px), the local player first; the bow and the light farther out.
const STANDS: Dictionary[String, Vector2] = {"paladin": Vector2(-6, 22), "archer": Vector2(-74, 34), "cleric": Vector2(58, 48), "miner": Vector2(28, -6)}
const AT: PackedInt32Array = [22, 34, 46, 58, 70]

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
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.first_dodge.knows = true
	var f: BossFight = _main.boss_fight()
	var attack: int = f.test_attack
	var all: Array[Player] = _main.players_on(_main.current_map)
	for i: int in 200:
		_keep(f, all)
		await physics_frame
	f.sim.phase = 2
	f.sim.adds_called = true
	for turn: int in all.size() - 1:
		f.circles.clear()
		for i: int in 50:
			_keep(f, all)
			await physics_frame
		f.begin_attack(attack, _main.player, all)
		var began: int = f.sim.fight_ticks
		for tick: int in AT:
			while f.sim.fight_ticks - began < tick:
				_keep(f, all)
				await physics_frame
			await _shot("%s_%d_%02d" % [BossSim.ATTACK_NAMES[attack], turn, tick], f, all)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM done, asides %d" % f.stat("asides"))
	quit()


## Everybody where he stands and whole; it begins nothing by itself.
func _keep(f: BossFight, all: Array[Player]) -> void:
	f.sim.recover = 200
	f.sim.hp = f.sim.hp_max / 2 - 1
	f.sim.pos = f.sim.home
	for p: Player in all:
		p.vitals.hp = Config.PLAYER_HP_MAX
		p.vitals.invuln_ticks = 6
		if p.sim_position.distance_to(f.sim.home + STANDS[p.class_id()]) > 1.0:
			p.teleport(f.sim.home + STANDS[p.class_id()])


func _shot(name: String, f: BossFight, all: Array[Player]) -> void:
	var line: String = "FILM %s state=%d@%d circles=" % [name, f.sim.state, f.sim.state_ticks]
	for c: BossFight.Circle in f.circles:
		var whose: String = "nobody"
		for p: Player in all:
			if p.sim_position.distance_to(c.pos) < 2.0:
				whose = p.class_id()
		line += "%s:%d/%d%s " % [whose, c.age, c.telegraph, " out" if c.erupted else ""]
	print(line)
	if _blind:
		return
	paused = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()
	paused = false
