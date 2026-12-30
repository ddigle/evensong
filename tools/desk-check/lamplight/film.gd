extends SceneTree
## A crystal beside a placed lamp gives it its colour (CrystalLight): four lanterns in a row, by the plain one, fire's, ice's and earth's, then four
## torches, then the lanterns again with the crystals picked up, and a foe's blow coming beside the red one; how long a frame takes with a field of
## plain lamps and with the same ones coloured. For list.txt:
##   script|film.gd|--map=new --seed=9 --time=night --test-no-spawns --test-no-creatures --weather=clear --class=cleric
##   script|film.gd|--map=new --class=cleric --test-no-spawns --test-no-creatures --start-map=dungeon
## Pictures: OUT/<map>_<lanterns | torches | picked | blow>.png; the LAMPLIGHT lines say what a frame takes.
const APARTS: Array[int] = [5, 3]  # tiles between the lamps: as there is room
const CRYSTALS: Array[StringName] = [&"", &"crystal_fire", &"crystal_ice", &"crystal_earth"]
const FIELD: Vector2i = Vector2i(6, 4)  # lamps, every third tile
var _main: Main
var _world: GameWorld
var _out: String = ""
var _apart: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	var blind: bool = DisplayServer.get_name() == "headless"
	if blind:
		_main.add_child(View3D.new(_main))
	while View3D.live == null:
		await process_frame
	await _wait(30 if blind else 260)
	_world = _main.current_world()
	_main.player.local_input = false
	_main.hud.visible = false
	var tag: String = "%s%d" % [Village.Kind.find_key(Village.new_kind), _main.current_map]
	var from: Vector2i = Vector2i(-1, -1)
	for a: int in APARTS:
		if from.x < 0:
			_apart = a
			from = _row()
	if from.x < 0:
		print("LAMPLIGHT no room for a row of lamps here")
		quit()
		return
	_main.player.teleport(Vector2(from * Config.TILE) + Vector2(1.5 * _apart * Config.TILE + 8.0, 3.4 * Config.TILE))
	_main.camera.follow()
	_lamps(from, WorldData.PLACEABLE_LANTERN)
	_crystals(from)
	await _take("%s_lanterns" % tag)
	_lamps(from, WorldData.PLACEABLE_TORCH)
	await _take("%s_torches" % tag)
	await _blow(from, tag)
	_lamps(from, WorldData.PLACEABLE_LANTERN)
	for id: int in _world.data.drop_ids():
		_world.apply_edit(EditLog.WorldEdit.drop_remove(id))
	await _take("%s_picked" % tag)
	_lamps(from, WorldData.PLACEABLE_NONE)
	await _field(from, tag)
	quit()


## The left end of a row of lamps with open ground about it, the nearest to the player.
func _row() -> Vector2i:
	var d: WorldData = _world.data
	var at: Vector2i = Vector2i(_main.player.sim_position / Config.TILE)
	for far: int in range(0, 60):
		for y: int in range(-far, far + 1):
			for x: int in range(-far, far + 1):
				var c: Vector2i = at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == far and _open(d, Rect2i(c - Vector2i(1, 2), Vector2i(3 * _apart + 3, 7))):
					return c
	return Vector2i(-1, -1)


func _open(d: WorldData, r: Rect2i) -> bool:
	if not Rect2i(Vector2i.ZERO, d.size).encloses(r):
		return false
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if Movement.is_blocked(d, Vector2i(x, y)) or d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) != WorldData.PLACEABLE_NONE:
				return false
	return true


func _lamps(from: Vector2i, what: int) -> void:
	for i: int in CRYSTALS.size():
		_world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, from + Vector2i(i * _apart, 0), what))


func _crystals(from: Vector2i) -> void:
	for i: int in CRYSTALS.size():
		if not CRYSTALS[i].is_empty():
			_drop(CRYSTALS[i], from + Vector2i(i * _apart + 1, 1))


func _drop(item: StringName, c: Vector2i) -> void:
	var at: Vector2i = c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
	_world.apply_edit(EditLog.WorldEdit.drop_put(WorldData.Drop.new(_world.data.new_drop_id(), item, 1, 0, at)))


func _take(name: String) -> void:
	await _wait(100)
	var said: PackedStringArray = []
	for c: Vector2i in _world.fixtures.light_nodes:
		if CrystalLight.is_lamp(_world.data, c):
			said.append(_world.fixtures.light_nodes[c].color.to_html(false))
	print("LAMPLIGHT %s: %s" % [name, " ".join(said)])
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])


## A bolt about to come past the red lamp: its way on the ground in the pink of what hurts.
func _blow(from: Vector2i, tag: String) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	var me: Vector2 = Vector2((from + Vector2i(_apart, 2)) * Config.TILE) + Vector2(4.0, 8.0)
	_main.player.teleport(me)
	var h: HereticSim = a.spawn_heretic(me + Vector2(84.0, -4.0), HereticSim.CROSSBOW)
	for i: int in 400:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
		if h.state == HereticSim.State.ATTACK and h.state_ticks > 14:
			break
	paused = true
	if not _out.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_blow.png" % [_out, tag])
	print("LAMPLIGHT a blow is coming: %s" % str(h.state == HereticSim.State.ATTACK))
	paused = false
	a.heretics.clear()


## A field of lanterns, plain and then every one with a crystal: what a frame takes.
func _field(from: Vector2i, tag: String) -> void:
	var at: Array[Vector2i] = []
	for y: int in FIELD.y:
		for x: int in FIELD.x:
			var c: Vector2i = from + Vector2i(x * 3 - 1, y * 2 - 2)
			if _open(_world.data, Rect2i(c, Vector2i(2, 1))):
				at.append(c)
	for c: Vector2i in at:
		_world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
	await _cost("%d lamps, plain" % at.size())
	for i: int in at.size():
		_drop(CRYSTALS[1 + i % 3], at[i] + Vector2i.RIGHT)
	await _cost("%d lamps, coloured" % at.size())
	await _take("%s_field" % tag)


func _cost(what: String) -> void:
	await _wait(60)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var gpu: float = 0.0
	for k: int in 120:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) / 120.0
	print("LAMPLIGHT %s: a frame's drawing %.2f ms" % [what, gpu])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
