extends SceneTree
## Films the thief's trial (docs/design/combat.md "시프"; Thief): are two blades in the time of one blow seen as two, does the meter by the skills tell of
## the run, and is the moment it breaks seen? And his three skills: is he seen going past the foe and coming out behind it, are four blades seen as four? Two dashes
## in a row, and does the bar show that the next blade adds more?
## For list.txt:
##   script|film.gd|--test-thief --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/thief_<day|night>_<what>.png: start, blade<1|2>_<ticks since it landed>, run<points>, broke_<ticks>,
## slip_<ticks>, flurry_<ticks>, finisher_<ticks> (since the key was pressed), dash<1|2>_<ticks>, dash_next (over, the bar shows ahead), dash_cut, bag. The FILM lines: the run and the foe.

const AGES: PackedInt32Array = [2, 8, 14]
const BROKE: PackedInt32Array = [2, 10, 24, 40]
const SKILLS: Dictionary[StringName, Array] = {&"slip": [2, 6, 10, 14, 20], &"flurry": [8, 20, 32, 44], &"finisher": [8, 20, 32]}
const KEYS: Dictionary[StringName, StringName] = {&"slip": &"skill_1", &"flurry": &"skill_2", &"finisher": &"skill_signature"}
const ROOM: Rect2i = Rect2i(-2, -4, 8, 9)

var _main: Main
var _shots: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and DisplayServer.get_name() != "headless":
		await process_frame
	_main = current_scene
	for i: int in 200:
		await process_frame
	await _shot("day_start")
	var p: Player = _main.player
	p.teleport(_meadow(p.data))
	_main.camera.follow()
	for i: int in 60:
		await process_frame
	for name: String in ["day", "night"] as Array[String]:
		_main.day_clock.ticks = Config.DAY_TICKS + Config.NIGHT_TICKS / 2 if name == "night" else Config.DAY_TICKS / 2
		await _turn(name)
	_main.toggle_tab()
	for i: int in 30:
		await process_frame
	await _shot("night_bag")
	for path: String in _shots:
		_shots[path].save_png(path)
	quit()


func _turn(name: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.test_aim = Vector2(14.0, -8.0)
	var h: HereticSim = a.spawn_heretic(p.sim_position + Vector2(14, 0))
	h.hp = 100000
	var spot: Vector2 = h.pos
	for i: int in 60:
		_hold(h, spot)
		await process_frame
	Input.action_press(&"use_item")
	for blade: int in Config.THIEF_RUN_MOST / Config.THIEF_RUN_PER_BLADE:
		var had: int = h.hp
		for i: int in 240:
			_hold(h, spot)
			await physics_frame
			if h.hp < had:
				break
		var from: int = Engine.get_physics_frames()
		print("FILM thief %s blade=%d run=%d cut=%d pushed=%.0f reels=%s" % [name, blade + 1, p.skills.resource, had - h.hp, h.pos.x - spot.x, h.state == HereticSim.State.HURT])
		if blade < 2:
			for age: int in AGES:
				while Engine.get_physics_frames() < from + age:
					await process_frame
				await _shot("%s_blade%d_%02d" % [name, blade + 1, age])
		elif p.skills.resource % 50 == 0:
			await _shot("%s_run%d" % [name, p.skills.resource])
	Input.action_release(&"use_item")
	h.pos = spot
	p.take_hit(10, true, false, Element.Hit.BLOW)
	var hit: int = Engine.get_physics_frames()
	for age: int in BROKE:
		while Engine.get_physics_frames() < hit + age:
			_hold(h, spot)
			await process_frame
		await _shot("%s_broke_%02d" % [name, age])
	print("FILM thief %s broken: run=%d" % [name, p.skills.resource])
	var from: Vector2 = p.sim_position
	spot = from + Vector2(56, 0)
	for skill: StringName in SKILLS:
		await _skill(name, skill, h, spot)
	p.teleport(from)
	await _dashes(name, h, from + Vector2(14, 0))
	a.heretics.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX
	for i: int in 90:
		await physics_frame


## One skill on `h`, which stands on `spot`: the first from where he is, the others from behind it, where that one left him.
func _skill(name: String, skill: StringName, h: HereticSim, spot: Vector2) -> void:
	var p: Player = _main.player
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.skills.resource = 100
	for i: int in 60:
		_hold(h, spot)
		await process_frame
	p.test_aim = h.pos - p.sim_position - Vector2(0.0, 6.0)
	var had: int = h.hp
	var run: int = p.skills.resource
	Input.action_press(KEYS[skill])
	var from: int = Engine.get_physics_frames()
	for age: int in SKILLS[skill]:
		while Engine.get_physics_frames() < from + age:
			_hold(h, spot)
			await process_frame
		await _shot("%s_%s_%02d" % [name, skill, age])
	Input.action_release(KEYS[skill])
	for i: int in 30:
		_hold(h, spot)
		await process_frame
	print("FILM thief %s %s: cut=%d run=%d->%d at=%.0f of it, refused=%s" % [name, skill, had - h.hp, run, p.skills.resource, p.sim_position.x - spot.x, p.skills.refused_why])


## Out through `h` and back again, then one blade.
func _dashes(name: String, h: HereticSim, spot: Vector2) -> void:
	var p: Player = _main.player
	p.skills.resource = 40
	p.test_aim = Vector2(14.0, -8.0)
	for i: int in 90:
		_hold(h, spot)
		await process_frame
	var began: Array[int] = []
	for way: StringName in [&"move_right", &"move_left"] as Array[StringName]:
		Input.action_press(way)
		Input.action_press(&"dash")
		while not p.vitals.dashing():
			_hold(h, spot)
			await physics_frame
		began.append(Engine.get_physics_frames())
		await _shot("%s_dash%d_02" % [name, began.size()])
		while p.vitals.dashing():
			_hold(h, spot)
			await physics_frame
		Input.action_release(&"dash")
		Input.action_release(way)
	await _shot("%s_dash_next" % name)
	var run: int = p.skills.resource
	Input.action_press(&"use_item")
	while p.skills.resource == run and Engine.get_physics_frames() < began[-1] + 120:
		_hold(h, spot)
		await physics_frame
	Input.action_release(&"use_item")
	print("FILM thief %s dashes: %d ticks apart, stamina=%d, the next blade run=%d->%d" % [name, began[1] - began[0], p.vitals.stamina, run, p.skills.resource])
	await _shot("%s_dash_cut" % name)


func _shot(name: String) -> void:
	if View3D.live == null:
		return
	await RenderingServer.frame_post_draw
	_shots["%s/thief_%s.png" % [OS.get_environment("OUT"), name]] = root.get_texture().get_image()


## It stands on its spot and never strikes back; pushed, it is put back once it no longer reels.
static func _hold(h: HereticSim, spot: Vector2) -> void:
	if h.state != HereticSim.State.HURT:
		h.pos = spot
		h.state = HereticSim.State.IDLE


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
