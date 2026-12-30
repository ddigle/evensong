extends SceneTree
## Films the breath of the second dungeon's saint (Breath) round one who stands beside tainted floor: before it, the circles filling up (three pictures), the pools
## lying, their end; then he stands among them for the next one; then the floor round him cleansed and the one after that. In the old dungeon and (--map=new) the wide one.
## Pictures: OUT/breath_<old | new>_<before | rise0..2 | lies | late | gone | under | clean>.png

const NEAR: int = 4  # tiles round him cleansed at the end

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _a: Arena


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or not main.is_node_ready():
		await physics_frame
	var p: Player = main.player
	p.local_input = false
	main.travel(Config.MAP_DUNGEON2)
	main.ensure_combat(Config.MAP_DUNGEON2)
	_a = main.arenas[Config.MAP_DUNGEON2]
	_a.ambush = null
	_a.breath.wait = 100000
	_a.spawning = true  # it breathes only where things come by themselves; _wait keeps the others away
	var ps: Array[Player] = [p]
	var most: int = 0
	var best: Vector2 = p.sim_position
	var d: WorldData = p.data
	for y: int in d.size.y:
		for x: int in d.size.x:
			var at: Vector2 = Breath.middle(Vector2i(x, y))
			if not Movement.can_stand(d, at) or Purify.is_corrupted(d, Vector2i(x, y)):
				continue
			p.teleport(at)
			var n: int = _a.breath.places(_a, ps).size()
			if n > most:
				most = n
				best = at
	p.teleport(best)
	await _shot(main, "before", 90)
	await _breathe()
	for i: int in 3:
		await _shot(main, "rise%d" % i, 12 if i == 0 else 20)
	await _shot(main, "lies", 40)
	await _shot(main, "late", Config.BREATH_LIES_TICKS - 60)
	await _shot(main, "gone", 60)
	var spot: Vector2 = _a.breath.places(_a, ps)[0]
	p.teleport(spot)
	await _breathe()
	await _shot(main, "under", 45)
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	for y: int in range(-NEAR, NEAR + 1):
		for x: int in range(-NEAR, NEAR + 1):
			if Purify.is_corrupted(d, feet + Vector2i(x, y)):
				main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, feet + Vector2i(x, y), 0))
	await _wait(Config.BREATH_RISE_TICKS + Config.BREATH_LIES_TICKS)
	await _breathe()
	await _shot(main, "clean", 45)
	quit()


## Until the next breath, called now (at most a second: with no tainted floor left in view there is none).
func _breathe() -> void:
	var was: int = _a.breath.drawn
	_a.breath.wait = 1
	for i: int in 2 * Breath.LOOK_TICKS:
		if _a.breath.drawn > was:
			break
		await _wait(1)
	_a.breath.wait = 100000


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_a.spawn_timer = 0
		await physics_frame


func _shot(main: Main, what: String, ticks: int) -> void:
	await _wait(ticks)
	print("FILM %s: %d pools, %d of them coming up, %d enemies, he has %d HP" % [what, _a.pools.size(), _a.pools.filter(func(o: Arena.Fire) -> bool: return o.rising()).size(),
		_a.heretics.size(), main.player.vitals.hp])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/breath_%s_%s.png" % [_out, "new" if DungeonSet.of(main.player.data.size).wide else "old", what])
