extends SceneTree
## Films what a class's full page gives (Collection.boon): the note that says so, its line in the panel, and the thing itself. For list.txt:
##   script|film.gd|--map=new --seed=8 --test-no-spawns --test-no-creatures --weather=clear --class=miner
## Pictures: OUT/<class>_lit.png, _panel.png and _0.png on; the FILM lines say what came of it.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _main: Main
var _who: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while not _main.is_node_ready():
		await physics_frame
	var p: Player = _main.player
	p.local_input = false
	_who = p.class_id()
	if _who == "miner":
		_main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=buried"])))
	await _shot("before", 90, "")
	_main.world_collection().put_test_page(_who, 4)
	_main.note_collection()
	for i: int in 300:
		await physics_frame
	_main.world_collection().put_test_page(_who)
	_main.note_collection()
	await _shot("lit", 30, NamesKo.benefit_lit(StringName(_who)))
	_main.toggle_collection()
	await _shot("panel", 20, NamesKo.benefit(StringName(_who)))
	_main.toggle_collection()
	match _who:
		"miner":
			await _slam(p)
		"herbalist":
			await _field(p)
		"cleric":
			await _heal(p)
		"paladin":
			p.channel_cell = Aim.feet_cell(p.sim_position)
			p.channel_tick = 60
			p.take_hit(10)
			await _shot("0", 6, "struck, %d hp left, the channel at %d" % [p.vitals.hp, p.channel_tick])
	quit()


func _slam(p: Player) -> void:
	var d: WorldData = p.data
	for k: int in 6:
		if BuriedRoom.is_open(d):
			break
		_main.skill_impact(p, Skills.GROUND_SLAM)
		await _shot("%d" % k, 5, "%d rocks left, rings: %s" % [Walls.wall_cells(d).size(), _main.hud.noting(NamesKo.WALL_RINGS)])
		for i: int in 40:
			await physics_frame
	await _shot("open", 90, "open: %s, %d things" % [BuriedRoom.is_open(d), d.drops.size()])


func _field(p: Player) -> void:
	var c: Vector2i = Aim.feet_cell(p.sim_position) + Vector2i(0, 3)
	p.teleport(Arena.spawn_feet(c + Vector2i.DOWN))
	p.facing = RigData.Dir.NORTH
	for x: int in range(-2, 3):
		_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c + Vector2i(x, 0), Terrain.SOIL))
	await _shot("0", 30, "dry")
	_main.farm_impact(p, Farming.WATERING_CAN, c)
	await _shot("1", 10, "three wet")
	for x: int in range(-2, 3):
		_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c + Vector2i(x, 0), Farming.Field.new(1, Farming.RIPE_STAGE).value()))
	await _shot("2", 10, "five ripe")
	_main.farm_impact(p, Farming.SICKLE, c)
	await _shot("3", 10, "three reaped, two left")


func _heal(p: Player) -> void:
	var a: Arena = _main.arena_here()
	p.vitals.hp = 40
	for at: Vector2 in [p.sim_position, p.sim_position + Vector2(70, 0)] as Array[Vector2]:
		var pool: Arena.Fire = Arena.Fire.new()
		pool.pos = at
		pool.radius = 14.0
		pool.ticks = 6000
		pool.interval = 60
		a.pools.append(pool)
	await _shot("0", 6, "%d pools, %d hp" % [a.pools.size(), p.vitals.hp])
	p.action_skill_target = p.get_instance_id()
	_main.skill_impact(p, Skills.HEAL)
	await _shot("1", 6, "%d pools, %d hp" % [a.pools.size(), p.vitals.hp])


func _shot(what: String, ticks: int, words: String) -> void:
	for i: int in ticks:
		await physics_frame
	print("FILM %s %s: %s" % [_who, what, words])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _who, what])
