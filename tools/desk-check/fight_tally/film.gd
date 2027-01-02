extends SceneTree
## Films what one who fell to the saint's beam after four of its slams is told: the down screen (the beam), then the five seconds to his waking (the slams, Player.worst).
## At the leader's: after four of his sweeps to the attack asked for (--test-boss-attack), a sweep or another. Can both be read, over each other and over the room?
## For list.txt. Pictures: OUT/<by what>_down.png, OUT/<by what>_dead_<seconds left>.png; words: a FILM line for each.

const BLOWS: int = 4

var _out: String = ""
var _blind: bool = false
var _main: Main
var _by: String = ""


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
	for i: int in 90:
		p.vitals.invuln_ticks = 6
		await physics_frame
	f.sim.adds_called = true
	var last: int = BossSim.Attack.CROSS if f.saint() else f.test_attack
	_by = BossSim.ATTACK_NAMES[last]
	for n: int in BLOWS:
		await _struck(f, p, BossSim.Attack.SLAM if f.saint() else BossSim.Attack.CLEAVE)
		for i: int in Player.FELLED_TICKS:  # long enough ago that the beam is what puts him down
			f.sim.recover = 200
			p.vitals.invuln_ticks = 6
			await physics_frame
		p.vitals.hp = Config.PLAYER_HP_MAX
	p.vitals.hp = 1
	await _struck(f, p, last)
	for i: int in 60:
		f.sim.recover = 200
		await physics_frame
	await _shot("down", p)
	p.vitals.life_ticks = Config.DOWN_TICKS - 2
	for left: int in [4, 2]:
		while p.vitals.life != Vitals.Life.DEAD or Hud.respawn_seconds(p.vitals) > left:
			await physics_frame
		await _shot("dead_%d" % left, p)
	print("FILM done")
	quit()


func _struck(f: BossFight, p: Player, attack: int) -> void:
	p.teleport(f.sim.pos + Vector2(-26, 4))
	p.vitals.invuln_ticks = 0
	f.sim.crosses = 0
	f.begin_attack(attack, p, [p] as Array[Player])
	var was: int = p.blows_taken
	while p.blows_taken == was:
		await physics_frame


func _shot(name: String, p: Player) -> void:
	print("FILM %s_%s felled=%s worst=%s/%d down='%s' dead=%s" % [_by, name, p.felled_by, p.worst, p.worst_blows, _main.hud.down_help(), _main.hud.dead_lines()])
	if _blind:
		return
	paused = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _by, name])
	paused = false
