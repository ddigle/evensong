extends SceneTree
## The rings of the players' skills on the ground: does each lie, and does it run out to where the skill reaches? Four knife heretics stand still just inside
## what the rules strike (north, east, south, west of the middle), and the ring is there at three ages. For list.txt.
## Pictures: OUT/rings_<tag>_<burst>_<age, ticks>.png, OUT/rings_<tag>_warn_<strike>.png the warnings beside them (--tag=<word>); words on stdout.
const RINGS: Dictionary[StringName, Array] = {&"slam": [Arena.BurstKind.SLAM, &"ground_slam", "radius_px"], &"rain": [Arena.BurstKind.RAIN, &"arrow_rain", "radius_px"],
	&"rocks": [Arena.BurstKind.ROCKS, &"rockfall", "radius_px"], &"holy": [Arena.BurstKind.HOLY, &"holy_burst", "radius_px"],
	&"taunt": [Arena.BurstKind.TAUNT, &"taunt", "radius_px"], &"taunt_wide": [Arena.BurstKind.TAUNT, &"taunt", "pull_radius_px"],
	&"oath": [Arena.BurstKind.OATH, &"guardian_oath", "radius_px"]}
const WARNS: Dictionary[StringName, Array] = {&"rain": [Arena.StrikeKind.ARROWS, &"arrow_rain"], &"rocks": [Arena.StrikeKind.ROCKS, &"rockfall"]}
const AGES: PackedInt32Array = [4, 10, 16]
const OFF: Vector2 = Vector2(0.0, -40.0)  ## of the middle from the player, for what does not go out from him
const HIS: Array[StringName] = [&"slam", &"taunt", &"taunt_wide", &"oath"]

var _main: Main
var _tag: String = "day"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.get_slice("=", 1)
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	_main.first_dodge.knows = true
	p.local_input = false
	_main.hud.visible = false
	var spot: Vector2 = _open(p)
	for i: int in 30 if blind else 240:
		p.teleport(spot)
		await physics_frame
	var a: Arena = _main.arenas[_main.current_map]
	for name: StringName in RINGS:
		var row: Array = RINGS[name]
		var kind: int = row[0]
		var id: StringName = row[1]
		var key: String = row[2]
		for age: int in AGES:
			var at: Vector2 = spot + (Vector2.ZERO if HIS.has(name) else OFF)
			var foes: Array[HereticSim] = _round(a, at, Skills.num_f(id, key))
			await _still(a, foes, p, 20)
			var b: Arena.Burst = a.add_burst(kind, at, Skills.num_f(id, key), p.get_instance_id() if name == &"oath" or HIS.has(name) and name != &"slam" else 0)
			await _still(a, foes, p, age)
			await _shot("rings_%s_%s_%d" % [_tag, name, age], b.age)
	for name: StringName in WARNS:
		var kind: int = WARNS[name][0]
		var id: StringName = WARNS[name][1]
		var foes: Array[HereticSim] = _round(a, spot + OFF, Skills.num_f(id, "radius_px"))
		var s: Arena.Strike = a.add_strike(kind, spot + OFF, Skills.num_f(id, "radius_px"), 40, 0, 0, 0)
		await _still(a, foes, p, 30)
		await _shot("rings_%s_warn_%s" % [_tag, name], s.age)
		await _still(a, foes, p, 60)
	print("RINGS done")
	quit()


## Four round `at`, a px inside what a skill of `radius` strikes.
func _round(a: Arena, at: Vector2, radius: float) -> Array[HereticSim]:
	a.heretics.clear()
	a.bursts.clear()
	var out: Array[HereticSim] = []
	for i: int in 4:
		out.append(a.spawn_heretic(at + Vector2.UP.rotated(i * PI / 2.0) * (radius - 1.0), HereticSim.KNIFE))
	return out


func _still(a: Arena, foes: Array[HereticSim], p: Player, ticks: int) -> void:
	var stand: PackedVector2Array = []
	for h: HereticSim in foes:
		stand.append(h.pos)
	for t: int in ticks:
		p.vitals.invuln_ticks = 2
		for i: int in foes.size():
			foes[i].pos = stand[i]
			foes[i].state = HereticSim.State.CHASE
			foes[i].cooldown = 30
		await physics_frame


func _shot(name: String, age: int) -> void:
	print("RINGS SHOT %s age=%d" % [name, age])
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	paused = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
	paused = false


## Open ground far from the altar, with room for the widest of them.
func _open(p: Player) -> Vector2:
	var data: WorldData = _main.current_world().data
	for y: int in range(20, data.size.y - 20, 2):
		for x: int in range(20, data.size.x - 20, 2):
			var c: Vector2 = Vector2(x, y) * Config.TILE + Vector2.ONE * Config.TILE / 2.0
			if c.distance_to(p.sim_position) > 400.0 and _clear(data, Vector2i(x, y)):
				return c
	return p.sim_position


func _clear(data: WorldData, at: Vector2i) -> bool:
	for y: int in range(-8, 9):
		for x: int in range(-8, 9):
			if Movement.is_blocked(data, at + Vector2i(x, y)):
				return false
	return true
