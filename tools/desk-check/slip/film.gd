extends SceneTree
## Films a dash through a knife's blow (docs/design/combat.md "아슬아슬하게 비키기"): do the spark and the word say what happened? For list.txt:
##   script|film.gd|--class=paladin --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/slip_<class>_<day|night>_<ticks since the blow>.png. The FILM line: what it gave back, and how long the foe reels.

const AGES: PackedInt32Array = [2, 6, 12, 20, 32]
## Ticks before the blow lands that the dash begins.
const BEFORE: int = 3
const ROOM: Rect2i = Rect2i(-4, -4, 12, 9)

var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	_main = current_scene
	for i: int in 200:
		await process_frame
	var p: Player = _main.player
	p.teleport(_meadow(p.data))
	_main.camera.follow()
	for i: int in 60:
		await process_frame
	for name: String in ["day", "night"] as Array[String]:
		_main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2 if name == "night" else Config.DAY_TICKS / 2
		await _turn(name)
	quit()


func _turn(name: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(-14, 0))
	h.hp = 400
	while h.state != HereticSim.State.ATTACK or h.state_ticks < Config.HERETIC_TELEGRAPH_TICKS - BEFORE:
		await physics_frame
	var had: int = p.vitals.stamina
	var missed: int = a.stat("near_misses")
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	var waited: int = 0
	while a.stat("near_misses") == missed and waited < 60:
		await physics_frame
		waited += 1
	var from: int = Engine.get_physics_frames()
	Input.action_release(&"dash")
	Input.action_release(&"move_right")
	print("FILM slip %s %s near_misses=%d hp=%d stamina=%d->%d stun=%d" % [p.class_id(), name, a.stat("near_misses") - missed, p.vitals.hp, had,
		p.vitals.stamina, h.stun_ticks])
	var shots: Dictionary[String, Image] = {}
	for age: int in AGES:
		while Engine.get_physics_frames() < from + age:
			await process_frame
		if View3D.live != null:
			await RenderingServer.frame_post_draw
			shots["%s/slip_%s_%s_%02d.png" % [OS.get_environment("OUT"), p.class_id(), name, age]] = root.get_texture().get_image()
	for path: String in shots:
		shots[path].save_png(path)
	a.heretics.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX
	for i: int in 240:
		await physics_frame


static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				var c: Vector2i = mid + Vector2i(x, y)
				if _open(d, Rect2i(c + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(c)
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true
