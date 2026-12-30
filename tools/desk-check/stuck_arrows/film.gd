extends SceneTree
## The arrows that stay where they stopped (Stuck3D). For list.txt; OUT/stuck_<map>_<what>.png:
##   ground: three in the ground round the player, for the question "what could you do with these arrows?" (nobody is to say: pick them up)
##   wall: one shot each of eight ways, till each stands      beside: one of his and one of a foe's in the air, one of each in the ground under them
##   fight_4, fight_8: the last of ten seconds in which he shot every 40 ticks and a crossbow now and then, each staying 4 or 8 seconds in a wall, half that in the ground
##   tree: in a trunk (on the land)      sign_<attack>_<tick>: under what a boss warns of (with --test-boss)
## Words, OUT/stuck_<map>.txt: what stands there, and the draw calls with none and with all 24.
const EVERY: int = 40
const TICKS: int = 600
const SIGNS: PackedInt32Array = [16, 30, 44]

var _main: Main
var _blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
var _tag: String = ""
var _log: FileAccess


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	while _main.current_world() == null or _main.current_world().data == null:
		await physics_frame
	if _blind and View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or View3D.live.stuck == null:
		await process_frame
	_main.player.local_input = false
	_tag = "%s%d" % ["new" if MapCam.now.share > 0.0 else "old", _main.current_map]
	var f: BossFight = _main.boss_fight() if CliOptions.current().test_boss or CliOptions.current().boss2 else null
	if f != null:
		_tag += "b"
	if not _blind:
		_log = FileAccess.open("%s/stuck_%s.txt" % [OS.get_environment("OUT"), _tag], FileAccess.WRITE)
	await _course(f)
	quit()


func _course(f: BossFight) -> void:
	if f != null:
		await _boss(f)
	elif _main.current_map == Config.MAP_SURFACE:
		await _wait(500)
		await _tree()
	else:
		_main.player.teleport(_open(_main.current_world().data, _main.player.sim_position))
		await _wait(500)  # the first words on screen are gone
		await _ground()
		await _wall()
		await _fights()
		await _cost()


func _stuck() -> Stuck3D:
	return View3D.live.stuck


func _ground() -> void:
	var at: Vector2 = Combat.body_point(_main.player.sim_position)
	for way: Vector2 in [Vector2(1.0, -0.35), Vector2(-1.0, 0.1), Vector2(0.5, 1.0)] as Array[Vector2]:
		_stuck().ended(at + way.normalized() * 48.0, way.normalized(), "spent", false)
	await _wait(40)
	await _shot("ground")
	_stuck().arrows.clear()
	for foes: bool in [false, true]:
		var from: Vector2 = at + Vector2(-40.0, 14.0 if foes else -22.0)
		_stuck().ended(from, Vector2.RIGHT, "spent", foes)
		_fly(from + Vector2(0.0, -4.0), Vector2.RIGHT, foes, 0.0)
	await _wait(20)
	await _shot("beside")
	_clear()


func _wall() -> void:
	for i: int in 8:
		_fly(Combat.body_point(_main.player.sim_position), Vector2.from_angle(TAU * i / 8.0), false, 300.0, 400)
	await _wait(80)
	await _shot("wall")
	_clear()


func _fights() -> void:
	var was: float = Stuck3D.stays
	for stays: float in [4.0, 8.0]:
		Stuck3D.stays = stays
		for age: int in TICKS:
			await physics_frame
			var at: Vector2 = Combat.body_point(_main.player.sim_position)
			if age % EVERY == 0:
				var way: Vector2 = Vector2.from_angle(TAU * fmod(age / EVERY * 0.31, 1.0))
				_main.arena_here().player_attack(_main.player, &"bow", Combat.aim_code(way))
			if age % (EVERY * 3) == EVERY:
				var side: Vector2 = Vector2.from_angle(TAU * fmod(age / EVERY * 0.17, 1.0))
				_fly(at - side * 70.0 + side.orthogonal() * 18.0, side, true, 170.0)
		await _shot("fight_%d" % roundi(stays))
		_clear()
		await _wait(5)
	Stuck3D.stays = was


func _tree() -> void:
	var d: WorldData = _main.current_world().data
	var from: Vector2 = _main.player.sim_position
	var best: Vector2 = Vector2.INF
	for y: int in range(1, d.size.y - 1):
		for x: int in range(6, d.size.x - 1):
			var at: Vector2 = Vector2(x + 0.5 - 4.0, y + 0.8) * Config.TILE
			if d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_TREE and Movement.can_stand(d, at) \
					and Combat.line_clear(d, at, Vector2((x - 0.3) * Config.TILE, at.y)) and at.distance_to(from) < best.distance_to(from):
				best = at
	if best == Vector2.INF:
		_say("no tree")
		return
	_main.player.teleport(best)
	await _wait(60)
	for off: float in [-7.0, 1.0]:
		_fly(best + Vector2(0.0, off), Vector2.RIGHT, false, 200.0)
	await _wait(60)
	await _shot("tree")


func _boss(f: BossFight) -> void:
	_main.player.vitals.invuln_ticks = 100000
	var middle: Vector2 = f.room.home_tile * float(Config.TILE)
	_main.player.teleport(middle + Vector2(-20.0, 44.0))
	await _wait(200)
	for i: int in Stuck3D.MOST:
		var at: Vector2 = middle + Vector2(i % 6 - 2.5, i / 6 - 1.5) * Vector2(26.0, 30.0)
		_stuck().ended(at, Vector2.from_angle(TAU * i / 24.0), "spent", i % 3 == 0)
	f.sim.pos = f.sim.home
	f.sim.crosses = 1
	f.circles.clear()
	f.begin_attack(f.test_attack, _main.player, _main.players_on(_main.current_map))
	for age: int in SIGNS[-1] + 1:
		if SIGNS.has(age):
			await _shot("sign_%s_%d" % [BossSim.ATTACK_NAMES[f.test_attack], age])
			_say("the warnings are %s" % ("DeepWarn's, %d" % View3D.live.delve.warn.multimesh.visible_instance_count if DeepWarn.tells else "the flat game's"))
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _cost() -> void:
	var at: Vector2 = Combat.body_point(_main.player.sim_position)
	for n: int in [0, Stuck3D.MOST, 0, Stuck3D.MOST]:
		_clear()
		for i: int in n:
			_stuck().ended(at + Vector2(i % 6 - 2.5, i / 6 - 1.5) * Vector2(18.0, 24.0), Vector2.from_angle(TAU * i / 24.0), "spent", i % 2 == 0)
		await _wait(20)
		_say("cost: %d there, %d draw calls" % [_stuck().arrows.size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	_clear()


## What flies from `from`: an arrow of his, or a crossbow's.
func _fly(from: Vector2, way: Vector2, foes: bool, speed: float, left: int = 60) -> void:
	var a: Arena = _main.arena_here()
	if foes:
		var b: BossFight.Bolt = BossFight.Bolt.new()
		b.id = a.next_id
		b.origin = from
		b.pos = from
		b.dir = way
		b.speed = speed
		b.left = left
		b.born = a.now
		a.bolts.append(b)
	else:
		var s: Arena.Shot = Arena.Shot.new()
		s.id = a.next_id
		s.kind = Combat.Kind.ARROW
		s.origin = from
		s.pos = from
		s.dir = way
		s.speed = speed
		s.left = left
		s.born = a.now
		a.shots.append(s)
	a.next_id += 1


func _clear() -> void:
	var a: Arena = _main.arena_here()
	a.shots.clear()
	a.bolts.clear()
	_stuck().arrows.clear()


## The nearest place to `from` with nothing in the way for four tiles round.
func _open(data: WorldData, from: Vector2) -> Vector2:
	var best: Vector2 = from
	var near: float = INF
	for y: int in data.size.y:
		for x: int in data.size.x:
			var at: Vector2 = Vector2(x + 0.5, y + 1) * Config.TILE
			if at.distance_to(from) >= near or not Movement.can_stand(data, at):
				continue
			var free: bool = true
			for i: int in 8:
				var end: Vector2 = at + Vector2.from_angle(TAU * i / 8.0) * 72.0
				free = free and Movement.can_stand(data, end) and Combat.line_clear(data, Combat.body_point(at), Combat.body_point(end))
			if free:
				best = at
				near = at.distance_to(from)
	return best


func _shot(what: String) -> void:
	var said: PackedStringArray = []
	for s: Stuck3D.Arrow in _stuck().arrows:
		said.append("%s%s%s" % ["foe's " if s.foes else "", "ground " if s.cell == Stuck3D.NONE else "wall ", (s.at - _main.player.sim_position).round()])
	_say("%s: %d there, %d fly: %s" % [what, said.size(), _main.arena_here().shots.size() + _main.arena_here().bolts.size(), "; ".join(said)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/stuck_%s_%s.png" % [OS.get_environment("OUT"), _tag, what])


func _say(words: String) -> void:
	print("STUCK %s %s" % [_tag, words])
	if _log != null:
		_log.store_line(words)
		_log.flush()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
