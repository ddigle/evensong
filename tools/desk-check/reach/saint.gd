extends SceneTree
## Many circles at once, outside a new dungeon: the saint's scatter in its old room while a bloated one swells and two firebombs wind up at the player.
## Does one see each, and where to stand? For list.txt (--boss2, --test-boss-attack=scatter). Pictures: OUT/saint_<half | late>.png.
const HIM: Vector2 = Vector2(0, -62)  # from the player
const AT: Dictionary[String, float] = {"half": 0.45, "late": 0.8}  # of every warning's time
const FOES: Dictionary[StringName, Array] = {&"firebomb": [Vector2(96, -30), Vector2(-100, 26)], &"bloated": [Vector2(44, 34)]}  # from the player

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	_main.first_dodge.knows = true
	var p: Player = _main.player
	p.local_input = false
	var f: BossFight = _main.boss_fight()
	var a: Arena = _main.arenas[_main.current_map]
	var at: Vector2 = f.room.floor_px().get_center() + Vector2(0, 24)
	var spots: Array[Vector2] = [at, at + HIM]
	for kind: StringName in FOES:
		for off: Vector2 in FOES[kind]:
			spots.append(at + off)
	print("SAINT stands %s" % [spots.map(func(c: Vector2) -> bool: return Arena.terrain_can_stand(_main.worlds[_main.current_map].data, c))])
	p.teleport(at)
	_main.camera.follow()
	await _hold(f, p, at, 200)
	for name: String in AT:
		a.heretics.clear()
		var all: Array[HereticSim] = []
		for kind: StringName in FOES:
			for off: Vector2 in FOES[kind]:
				all.append(a.spawn_heretic(at + off, kind))
		await _hold(f, p, at, 30)
		f.begin_attack(BossSim.Attack.SCATTER, p, [p])
		var ticks: int = roundi(BossSim.attack_int(BossSim.Attack.SCATTER, "telegraph") * AT[name])
		for i: int in ticks:
			for h: HereticSim in all:
				h.state = HereticSim.State.ATTACK
				h.state_ticks = roundi(h.telegraph() * AT[name])
				h.attack_at = p.sim_position + (Vector2(-26, 10) if h == all[0] else Vector2(8, 4))
			p.vitals.reset()
			await physics_frame
		for h: HereticSim in all:
			_main.combat_views[_main.current_map].heretics[h.id].modulate.a = 1.0
		await _shot(name)
		print("SAINT %s: %d of his, %d foes" % [name, f.circles.size(), all.size()])
	quit()


func _shot(name: String) -> void:
	_main.set_physics_process(false)
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/saint_%s.png" % [OS.get_environment("OUT"), name])
	_main.set_physics_process(true)


## The saint begins nothing by himself, and what lay there is gone.
func _hold(f: BossFight, p: Player, at: Vector2, ticks: int) -> void:
	for i: int in ticks:
		f.circles.clear()
		_main.arenas[_main.current_map].pools.clear()
		f.sim.state = BossSim.State.CHASE
		f.sim.recover = 60
		f.sim.pos = at + HIM
		p.vitals.reset()
		if p.sim_position.distance_to(at) > 1.0:
			p.teleport(at)
		await physics_frame
