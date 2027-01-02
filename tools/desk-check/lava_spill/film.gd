extends SceneTree
## The third dungeon's lava as it runs over (LavaSpill): a small pool and a large one, each in the dark as it lies and then between four torches. He stands by the shore
## with a foe over from him, and goes a step out of it before it burns; the foe stays in it.
## Pictures: OUT/<small | large>_<dark | bright>_<rise | burn>_<ticks since>.png. Does the circle show against the glow of the lava, and where the ground burns against it?
## And <small | large>_<low | out>_<ticks since>.png: the burning ground struck low by a third dungeon's weapon, he in it, and then put out by ice dust. Does the ring say so?
const RISES: PackedInt32Array = [4, 15, 30, 45, 57]
const BURNS: PackedInt32Array = [3, 20, 90, 180, 290]
const PUTS_OUT: PackedInt32Array = [1, 5, 10, 15, 20, 30]
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _held: Arena = null


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	_main.travel(Config.MAP_DUNGEON3)
	await _wait(120)
	_held = _main.arena_here()
	_held.ambush = null
	var done: Dictionary[String, bool] = {}
	for p: Vector3 in _held.spill.pools.duplicate() as Array[Vector3]:
		var name: String = "small" if p.z < 32.0 else "large"
		var by: Vector2 = _shore(p, Vector2.LEFT, p.z + 9.0)
		var over: Vector2 = _shore(p, Vector2.RIGHT, p.z + 9.0)
		var off: Vector2 = _shore(p, Vector2.LEFT, LavaSpill.reach(p) + 8.0)
		if done.has(name) or not (by.is_finite() and over.is_finite() and off.is_finite()):
			continue
		done[name] = true
		await _pool(p, name + "_dark", by, over, off)
		for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)] as Array[Vector2]:
			var c: Vector2i = Aim.cell_of(Vector2(p.x, p.y) + way.normalized() * (LavaSpill.reach(p) + 6.0))
			if _main.current_world().data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE and Movement.can_stand(_held.data, Arena.spawn_feet(c)):
				_main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH))
		await _wait(60)
		await _pool(p, name + "_bright", by, over, off)
		await _put_out(p, name, by)
	print("FILM done ", ",".join(done.keys()))
	quit()


func _pool(p: Vector3, name: String, by: Vector2, over: Vector2, off: Vector2) -> void:
	var a: Arena = _held
	a.spill.pools = [p]
	a.spill.due = [1 << 40]
	a.spill.busy.clear()
	a.spill._saw[_main.player.get_instance_id()] = true
	a.spawning = true
	_main.player.teleport(by)
	var foe: HereticSim = a.spawn_heretic(over, HereticSim.HORNED)
	foe.stun_ticks = 2000
	foe.hp = 1000  # he would not outlast it
	await _wait(90)
	a.spill.due = [0]
	while a.pools.is_empty():
		await _wait(1)
	var age: int = 0
	for at: int in RISES:
		await _wait(at - age)
		age = at
		await _shot("%s_rise_%02d" % [name, at])
		if at == 30:
			_main.player.teleport(off)
	while a.fires.is_empty():
		await _wait(1)
	age = 0
	for at: int in BURNS:
		await _wait(at - age)
		age = at
		await _shot("%s_burn_%03d" % [name, at])
	print("FILM %s: reach %.0f, the foe lost %d, he has %d" % [name, LavaSpill.reach(p), 1000 - foe.hp, _main.player.vitals.hp])
	a.heretics.erase(foe)
	await _wait(60)


func _put_out(p: Vector3, name: String, by: Vector2) -> void:
	var a: Arena = _held
	a.spill.due = [0]
	a.spill.busy.clear()
	while a.fires.is_empty():
		await _wait(1)
	_main.player.vitals.hp = Config.PLAYER_HP_MAX
	_main.player.teleport(by)
	await _wait(20)
	for what: String in ["low", "out"] as Array[String]:
		if what == "low":
			a._quell(_main.player)
		else:
			a._put_out(func(_f: Arena.Fire) -> bool: return true, 0)
		var age: int = 0
		for at: int in PUTS_OUT:
			await _wait(at - age)
			age = at
			await _shot("%s_%s_%02d" % [name, what, at])
		print("FILM %s %s: %d fires, %d low" % [name, what, a.fires.size(), a.fires.filter(func(f: Arena.Fire) -> bool: return f.quelled).size()])
	await _wait(60)


## A place to stand on the `way` side of pool `p`, `far` px from its middle (INF: none).
func _shore(p: Vector3, way: Vector2, far: float) -> Vector2:
	for turn: float in [0.0, 0.3, -0.3, 0.6, -0.6] as Array[float]:
		var at: Vector2 = Vector2(p.x, p.y) + way.rotated(turn) * far
		if Movement.can_stand(_held.data, at) and Combat.ground_clear(_held.data, Vector2(p.x, p.y), at):
			return at
	return Vector2.INF


func _wait(ticks: int) -> void:
	for i: int in ticks:
		if _held != null:
			_held.spawn_timer = 0
		await physics_frame


func _shot(name: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
