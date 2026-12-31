extends SceneTree
## The turned look (--look=ma) with what still is drawn in the flat game's px: foes, animals, the skills' strips, on the open ground south of the river village, each with its steps
## cut into the picture's dots (finer.gdshaderinc). OUT/<day | night>_<what>.png
const FIELD: Vector2i = Vector2i(60, 74)
const SIDES: Array[Vector2] = [Vector2.RIGHT, Vector2(0.7, 0.7), Vector2.LEFT, Vector2(-0.7, -0.7)]
var _main: Main
var _look: String


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	_look = CliOptions.current().time_pin
	var right: Vector2 = MapCam.now.on_map(Vector2.RIGHT)
	var down: Vector2 = MapCam.now.on_map(Vector2.DOWN)
	var at: Vector2 = Arena.spawn_feet(FIELD)
	print("EVENSONG_FILM %s stands %s" % [_look, Arena.terrain_can_stand(p.data, at)])
	p.teleport(at)
	await _wait(260)
	p.local_input = false
	p.tick_controls(Vector2i.ZERO, at + down * 60.0, true, false, false, 1.0 / 60.0, false)
	var a: Arena = _main.arena_here()
	for kind: StringName in HereticSim.KINDS:
		a.heretics.clear()
		await _wait(3)
		for side: Vector2 in SIDES:
			a.spawn_heretic(at + MapCam.now.on_map(side) * 72.0, kind)
		for t: int in 100:
			await _wait(1)
			if t == 70 or t == 99:
				await _shot("foe_%s_%d" % [kind, t])
	a.heretics.clear()
	for kind: StringName in Config.CREATURES:
		a.herd.list.clear()
		await _wait(3)
		for side: Vector2 in SIDES:
			a.herd.spawn(kind, at + MapCam.now.on_map(side) * 34.0)
		for t: int in 4:  # they run from him
			await _wait(4)
			await _shot("beast_%s_%d" % [kind, t])
	a.herd.list.clear()
	await _wait(3)
	var id: int = 90000
	# the skills' strips: each at the same six ages of it, round him or before him
	for kind: int in [Arena.BurstKind.SLAM, Arena.BurstKind.HOLY, Arena.BurstKind.CRUSH, Arena.BurstKind.HEAVY, Arena.BurstKind.SWEEP, Arena.BurstKind.ROCKS, Arena.BurstKind.HEAL] as Array[int]:
		var b: Arena.Burst = Arena.Burst.new()
		id += 1
		b.id = id
		b.kind = kind
		var strip: StringName = SkillVfx.BURSTS[kind][0]
		b.radius = SkillVfx.drawn_radius(strip)
		b.aim = Combat.aim_code(right + down)
		b.pos = at if kind != Arena.BurstKind.HOLY and kind != Arena.BurstKind.ROCKS else at + right * 40.0
		b.owner_id = p.get_instance_id()
		a.bursts.append(b)
		for t: int in Config.SKILL_BURST_TICKS:
			await physics_frame
			if t % 4 == 1:
				await _shot("s%d_%02d" % [kind, t])
		await _wait(20)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(480, 220, 960, 640)).save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _look, what])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
