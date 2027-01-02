extends SceneTree
## Films the breath of the second dungeon's saint (Breath) round one who stands beside tainted floor: before it, the circles filling up (three pictures), the pools
## lying, their end; then he stands among them for the next one, and a hound's and a root's warnings run over the pools that lie; then the floor round him cleansed and the one after that. In the old dungeon and (--map=new) the wide one.
## Pictures: OUT/breath_<old | new>_<before | rise0..2 | lies | late | gone | under | hound | root | clean>.png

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
	_a.mixed_on = false  # the small circles, whatever day it is (the great one: tools/desk-check/breath_great)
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
	for kind: StringName in [HereticSim.HOUND, HereticSim.ROOT] as Array[StringName]:
		await _fight(main, kind)
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	for y: int in range(-NEAR, NEAR + 1):
		for x: int in range(-NEAR, NEAR + 1):
			if Purify.is_corrupted(d, feet + Vector2i(x, y)):
				main.current_world().apply_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, feet + Vector2i(x, y), 0))
	await _wait(Config.BREATH_RISE_TICKS + Config.BREATH_LIES_TICKS)
	await _breathe()
	await _shot(main, "clean", 45)
	quit()


## One of `kind` comes at him while the pools of a breath lie round him (Breath: none comes up in a fight, those that lie stay): in the middle of its warning.
func _fight(main: Main, kind: StringName) -> void:
	var p: Player = main.player
	if _a.pools.is_empty():
		await _breathe()
	await _wait(Config.BREATH_RISE_TICKS)
	var from: Vector2 = Vector2.INF
	for pool: Arena.Fire in _a.pools:  # behind a pool, so that what it sends crosses it
		var at: Vector2 = pool.pos + p.sim_position.direction_to(pool.pos) * 24.0
		if pool.pos.distance_to(p.sim_position) > pool.radius and Movement.can_stand(p.data, at) and Combat.ground_clear(p.data, p.sim_position, at) \
				and (from == Vector2.INF or at.distance_to(p.sim_position) < from.distance_to(p.sim_position)):
			from = at
	if from == Vector2.INF:
		print("FILM no place for a %s" % kind)
		return
	var h: HereticSim = _a.spawn_heretic(from, kind)
	for i: int in 240:
		p.vitals.hp = Config.PLAYER_HP_MAX
		await _wait(1)
		if h.state == HereticSim.State.ATTACK and h.state_ticks >= h.num_i("telegraph") * 2 / 3:
			break
	await _shot(main, str(kind), 0)
	_a.heretics.clear()
	_a.bolts.clear()
	_a.spits.clear()
	_a.pools.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX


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
	print("FILM %s: %d pools, %d of them coming up, enemies %s, he has %d HP" % [what, _a.pools.size(), _a.pools.filter(func(o: Arena.Fire) -> bool: return o.rising()).size(),
		_a.heretics.map(func(h: HereticSim) -> String: return "%s %s %d" % [h.kind, HereticSim.State.keys()[h.state], h.state_ticks]), main.player.vitals.hp])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/breath_%s_%s.png" % [_out, "new" if DungeonSet.of(main.player.data.size).wide else "old", what])
