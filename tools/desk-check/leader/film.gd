extends SceneTree
## The leader's three attacks (and with --boss2 the saint's) as somebody who meets him for the first time sees them: is it seen that something comes, where it is dangerous, and when it lands?
## One player with his first things stands where the blow would hit him, on each of the leader's four sides, and the picture is taken AT these ticks of the warning
## (it takes a person some 20 ticks to do what he sees, so of the swing's 36 the first two or three pictures are what he acts on), and once with the leader only standing there.
## The whole screen as it is, with what the HUD says. A line of list.txt per attack (--test-boss-attack); "swing": the player's own weapon is under way when it begins.
## Pictures: OUT/<attack>[swing]_<side>_<tick>.png, OUT/none<attack>_<side>.png; words: OUT/leader_<attack>.txt, where on them he, the player and the signs are:
## "axes" is where on the picture one goes who goes 40 px east and 40 px south of the player; "signs" what DeepWarn draws on the ground, shape and fill.

const AT: Dictionary[int, Array] = {BossSim.Attack.CLEAVE: [4, 11, 18, 26, 33], BossSim.Attack.VOLLEY: [4, 11, 21, 30, 39],
	BossSim.Attack.BURN: [4, 11, 30, 44, 57], BossSim.Attack.SCATTER: [4, 13, 27, 39, 51], BossSim.Attack.CROSS: [4, 12, 24, 35, 45],
	BossSim.Attack.SLAM: [4, 12, 24, 35, 45]}
const SIDES: Dictionary[String, Vector2] = {"south": Vector2(0, 1), "east": Vector2(1, 0), "north": Vector2(0, -1), "west": Vector2(-1, 0)}
## How far from him the player stands (px).
const FAR: Dictionary[int, float] = {BossSim.Attack.CLEAVE: 27.0, BossSim.Attack.VOLLEY: 64.0, BossSim.Attack.BURN: 52.0,
	BossSim.Attack.SCATTER: 60.0, BossSim.Attack.CROSS: 64.0, BossSim.Attack.SLAM: 32.0}

## Ticks from the player's click to the leader's beginning.
const SWUNG: int = 5

var _of: String = "leader"  # whose words
var _log: FileAccess
var _kept: Dictionary[String, Image] = {}
var _main: Main
var _blind: bool = DisplayServer.get_name() == "headless"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var f: BossFight = _main.boss_fight()
	var attack: int = f.test_attack
	var kind: String = String(BossSim.ATTACK_NAMES[attack])
	if not OS.get_environment("OUT").is_empty():
		_log = FileAccess.open("%s/%s_%s.txt" % [OS.get_environment("OUT"), _of, kind], FileAccess.WRITE)
	var p: Player = _main.player
	await _film(f, p, attack, kind)
	var names: Array = _kept.keys()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void:
		_kept[names[i]].save_png("%s/%s.png" % [OS.get_environment("OUT"), names[i]]), names.size()))
	print("LEADER done")
	quit()


func _film(f: BossFight, p: Player, attack: int, kind: String) -> void:
	_main.first_dodge.knows = true  # the signs by themselves, without the word over him (word.gd)
	for i: int in 200:
		_keep(f, p)
		await process_frame
	for side: String in SIDES:
		await _stand(f, p, SIDES[side] * FAR[attack], 40)
		await _shot("none%s_%s" % [kind, side], f, p)
	for swing: bool in [false, true] if attack == BossSim.Attack.CLEAVE else [false]:
		for side: String in SIDES:
			await _stand(f, p, SIDES[side] * FAR[attack], 90)
			if swing:
				p.test_aim = f.sim.pos - p.sim_position
				Input.action_press(&"use_item")
				for i: int in SWUNG:
					await physics_frame
				Input.action_release(&"use_item")
			f.begin_attack(attack, p, [p])
			for tick: int in AT[attack]:
				while _age(f) < tick:
					_whole(f, p)
					await physics_frame
				await _shot("%s%s_%s_%02d" % [kind, "swing" if swing else "", side, tick], f, p)


## How long the warning has been there, by the fight's own count (a picture holds the game up a tick).
static func _age(f: BossFight) -> int:
	return f.circles[0].age if not f.circles.is_empty() else f.sim.state_ticks


## Both where they are to be, till what was before is gone from the picture.
func _stand(f: BossFight, p: Player, off: Vector2, ticks: int) -> void:
	f.bolts.clear()
	f.circles.clear()
	f.beams.clear()
	f.sim.state = BossSim.State.CHASE
	for i: int in ticks:
		_keep(f, p)
		f.sim.pos = f.sim.home
		f.sim.facing = RigData.facing_toward(f.sim.pos, f.sim.pos + off)
		if p.sim_position.distance_to(f.sim.home + off) > 1.0:
			p.teleport(f.sim.home + off)
		await physics_frame


## He begins nothing by himself, and nobody falls.
func _keep(f: BossFight, p: Player) -> void:
	f.sim.recover = 60
	_whole(f, p)


func _whole(f: BossFight, p: Player) -> void:
	f.sim.hp = f.sim.hp_max
	p.vitals.invuln_ticks = 6
	p.vitals.hp = Config.PLAYER_HP_MAX


func _shot(name: String, f: BossFight, p: Player) -> void:
	paused = true
	var b: BossSim = f.sim
	var line: String = "SHOT %s me=%s boss=%s axes=%s/%s state=%d@%d" % [name, _at(p.sim_position), _at(b.pos), _at(p.sim_position + Vector2(40, 0)), _at(p.sim_position + Vector2(0, 40)),
		b.state, b.state_ticks]
	line += " world_me=%.1f,%.1f world_boss=%.1f,%.1f dir=%.3f,%.3f" % [p.sim_position.x, p.sim_position.y, b.pos.x, b.pos.y, b.attack_dir.x, b.attack_dir.y]
	for d: Vector2 in b.volley_dirs if b.state == BossSim.State.ATTACK and b.attack == BossSim.Attack.VOLLEY else ([] as Array[Vector2]):
		line += " way=%.3f,%.3f" % [d.x, d.y]
	for c: BossFight.Circle in f.circles:
		line += " circle=%.1f,%.1f,%.1f" % [c.pos.x, c.pos.y, c.radius]
	line += " map=%d deep=%s word=%s signs=" % [_main.current_map, DeepWarn.tells, p.head_name.text if p.head_name != null and p.head_name.visible else ""]
	for s: DeepSign in DeepWarn.signs(_main.arenas[_main.current_map]):
		line += "%s%s:%.2f," % ["!" if s.great else "", DeepSign.Shape.keys()[s.shape], s.fill]
	print(line)
	if _log != null:
		_log.store_line(line)
		_log.flush()
	if not _blind:
		await _take(name, p)
	paused = false


func _take(name: String, _p: Player) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_kept[name] = root.get_texture().get_image()


func _at(p: Vector2) -> String:
	if View3D.live == null:
		return "%d,%d" % [p.x, p.y]
	var s: Vector2 = View3D.live.on_screen(p) * 4.0
	return "%d,%d" % [s.x, s.y]
