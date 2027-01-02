extends SceneTree
## The third dungeon's lava as the ice dust leaves it, and ground that burns as it goes out. By a pool with room to stand west of it: OUT/<shot-name>_<k>_lava (as it
## was), _cold (three by three tiles frozen, he beside them), _on (he stands on them), _whole (all of the pool), _back (lava again), _fire, _out_<ticks since>.
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _name: String = "x"
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			_name = arg.get_slice("=", 1)
	for i: int in 120:
		await physics_frame
	_main.travel(Config.MAP_DUNGEON3)
	_main.hud.visible = false
	for i: int in 120:
		await physics_frame
	var w: GameWorld = _main.worlds[Config.MAP_DUNGEON3]
	var a: Arena = _main.arena_here()
	a.spawning = false
	var k: int = 0
	for p: Vector3 in DungeonGen.lava_pools(w.data):
		var c: Vector2i = Aim.cell_of(Vector2(p.x, p.y))
		while WorldData.is_lava(w.data.get_value(WorldData.Layer.PLACEABLE, c)):
			c.x -= 1
		if not Movement.can_stand(w.data, Arena.spawn_feet(c)) or k >= 3:
			continue
		await _pool(w, a, c, "%s_%d" % [_name, k])
		k += 1
	print("FILM pools=%d" % k)
	quit()


## `c`: the floor west of a pool.
func _pool(w: GameWorld, a: Arena, c: Vector2i, name: String) -> void:
	var inv: Inventory = Inventory.new()
	inv.add(Dust.ICE, 9)
	var dust: Dust = Dust.new(w.data)
	_main.player.teleport(Arena.spawn_feet(c))
	_main.camera.follow()
	await _shoot(name + "_lava", 60)
	var r: Dust.Result = dust.use(_main.player.sim_position, inv, 0, Dust.ICE, c + Vector2i.RIGHT)
	_apply(w, r.edits)
	await _shoot(name + "_cold", 40)
	_main.player.teleport(Arena.spawn_feet(c + Vector2i.RIGHT))
	await _shoot(name + "_on", 40)
	print("FILM %s at=%s tiles=%d stands=%s" % [name, c, r.cells.size(), Movement.can_stand(w.data, _main.player.sim_position)])
	_main.player.teleport(Arena.spawn_feet(c))
	var was: PackedByteArray = w.data.layers[WorldData.Layer.PLACEABLE].duplicate()
	for y: int in range(-4, 5):
		for x: int in range(0, 8):
			var at: Vector2i = c + Vector2i(x, y)
			if w.data.get_value(WorldData.Layer.PLACEABLE, at) == WorldData.PLACEABLE_LAVA:
				w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_LAVA_COLD))
	await _shoot(name + "_whole", 40)
	for i: int in was.size():
		var at: Vector2i = Vector2i(i % w.data.size.x, i / w.data.size.x)
		if WorldData.is_lava(w.data.get_value(WorldData.Layer.PLACEABLE, at)):
			w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_LAVA))
	await _shoot(name + "_back", 20)
	a._lay_fire(Arena.spawn_feet(c + Vector2i(-3, 0)), 0)
	await _shoot(name + "_fire", 30)
	a.douse_on(Dust.reach(c + Vector2i(-2, 0)))
	for t: int in [2, 6, 12] as Array[int]:
		await _shoot("%s_out_%02d" % [name, t], 2 if t == 2 else 4 if t == 6 else 6)


func _apply(w: GameWorld, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		w.apply_edit(e)


func _shoot(name: String, after: int) -> void:
	for i: int in after:
		await physics_frame
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
