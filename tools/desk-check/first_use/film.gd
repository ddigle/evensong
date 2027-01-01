extends SceneTree
## Whether the game stops when something of a fight is done for the first time: a class, out on the grass at night, does each of ROUND once and then all of it again. No pictures.
## The lines "FIRST <class> <what> <ms> <ms> | <ms> <ms> | <n> <n> <n> <n> <n>": the longest frame within WINDOW ticks of it (how long it was worked on, without waiting for the
## screen), the first time and the second; how much of the longest the game's own code took; and how often the engine got something to draw with ready in those ticks the
## first time: for 2D, with a mesh, with a thing in the map, as it was drawn, finer ones for later. The first and the fourth stand the picture still, the others do not. Without
## a window there is only the code's. "FIRST <class> opened" is the same five from the start till the first is done, and how many shaders the disk had from before: it
## keeps them, so only the first run of a build shows all of what somebody new to the game sees (or one after user://shader_cache was put aside).
## (before.gd: without Ready3D.)
const WINDOW: int = 50
const GRASS: Vector2i = Vector2i(60, 74)  # seed 8
const READY: Array[RenderingServer.RenderingInfo] = [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]
const KEYS: Dictionary[String, StringName] = {"skill 1": &"skill_1", "skill 2": &"skill_2", "R": &"skill_signature"}
var _main: Main
var _worst: int = 0
var _worst_code: int = 0
var _clock: Clock
var _kept: int = 0
var _before: PackedInt64Array = []


class Clock:
	extends Node
	var began: int = 0
	func _init() -> void:
		process_priority = -1000
		process_physics_priority = -1000
	func _physics_process(_d: float) -> void:
		if began == 0:
			began = Time.get_ticks_usec()
	func _process(_d: float) -> void:
		if began == 0:
			began = Time.get_ticks_usec()


class Last:
	extends Node
	var then: Callable
	func _init() -> void:
		process_priority = 100000
	func _process(_d: float) -> void:
		then.call_deferred()


func _initialize() -> void:
	_kept = DirAccess.get_directories_at("user://shader_cache/SceneForwardClusteredShaderRD").size()
	_begin()
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _begin() -> void:
	pass


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_main.first_dodge.knows = true
	var p: Player = _main.player
	p.inventory.slots[p.inventory.selected] = ItemStack.new(StringName(Combat.class_weapon(p.class_id()) + "_t1"), 1, 0)
	p.inventory.add(&"potion_healing", 5)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	p.inventory.changed.emit()
	p.teleport(Arena.spawn_feet(GRASS))
	_clock = Clock.new()
	root.add_child(_clock)
	var last: Last = Last.new()
	last.then = _coded
	root.add_child(last)
	RenderingServer.frame_post_draw.connect(_ended)
	await _wait(300)
	print("FIRST %s opened %s, %d 3D shaders on the disk" % [p.class_id(), _told(PackedInt64Array([0, 0, 0, 0, 0])), _kept])
	var took: Dictionary[String, Array] = {}
	var made: Dictionary[String, String] = {}
	for round_: int in 2:
		for what: String in ["nothing", "foe comes", "swing hits", "swing kills", "skill 1", "skill 2", "R", "hurt", "dash", "drink", "bolt", "fire", "pool"] as Array[String]:
			var ms: Vector2 = await _do(what, p)
			if not took.has(what):
				took[what] = []
				made[what] = _told(_before)
			took[what].append(ms)
	for what: String in took:
		print("FIRST %s %s %.1f %.1f | %.1f %.1f | %s" % [p.class_id(), what.replace(" ", "_"), took[what][0].x, took[what][1].x, took[what][0].y, took[what][1].y, made[what]])
	print("FIRST done")
	quit()


static func _made() -> PackedInt64Array:
	var out: PackedInt64Array = []
	for what: RenderingServer.RenderingInfo in READY:
		out.append(RenderingServer.get_rendering_info(what))
	return out


static func _told(since: PackedInt64Array) -> String:
	var now: PackedInt64Array = _made()
	var out: PackedStringArray = []
	for i: int in now.size():
		out.append(str(now[i] - since[i]))
	return " ".join(out)


func _coded() -> void:
	if _clock.began > 0:
		_worst_code = maxi(_worst_code, Time.get_ticks_usec() - _clock.began)
		if DisplayServer.get_name() == "headless":
			_clock.began = 0


func _ended() -> void:
	if _clock.began > 0:
		_worst = maxi(_worst, Time.get_ticks_usec() - _clock.began)
	_clock.began = 0


func _do(what: String, p: Player) -> Vector2:
	var a: Arena = _main.arena_here()
	var way: Vector2 = MapCam.now.on_map(Vector2.RIGHT).normalized()
	a.heretics.clear()
	p.teleport(Arena.spawn_feet(GRASS))
	p.skills.cooldowns.fill(0)
	p.skills.resource = Skills.resource_cap(p.class_id())
	p.vitals.stamina = Config.STAMINA_MAX
	p.test_aim = way * 20.0 + Combat.aim_origin(p.sim_position) - p.sim_position
	await _wait(60)
	var foe: HereticSim = null
	if what not in ["nothing", "foe comes", "dash", "drink", "fire", "pool", "bolt"]:
		foe = a.spawn_heretic(p.sim_position + way * 18.0, HereticSim.KNIFE)
		foe.hp = 1 if what == "swing kills" else 9999
		foe.stun_ticks = 600
		await _wait(60)
	_worst = 0
	_worst_code = 0
	_before = _made()
	match what:
		"foe comes":
			a.spawn_heretic(p.sim_position + way * 60.0, HereticSim.KNIFE)
		"swing hits", "swing kills":
			await _press(&"use_item")
		"skill 1", "skill 2", "R":
			await _press(KEYS[what])
		"dash":
			await _press(&"dash")
		"drink":
			p.vitals.hp = 40
			await _press(&"drink_heal")
		"hurt":
			p.take_hit(8, false, false, Element.Hit.NONE, foe.pos)
		"bolt", "fire", "pool":
			_lands(what, a, p.sim_position, way)
	await _wait(WINDOW, what != "drink")
	return Vector2(_worst, _worst_code) / 1000.0


## What a foe sends, beside him: a bolt that flies past and stays in the ground, a firebomb's fire, a pool.
func _lands(what: String, a: Arena, at: Vector2, way: Vector2) -> void:
	match what:
		"bolt":
			var far: HereticSim = a.spawn_heretic(at + way * 90.0 + way.orthogonal() * 40.0, HereticSim.CROSSBOW)
			far.stun_ticks = 600
			a._shoot_bolt(far, -way)
		"fire":
			a._lay_fire(at + way * 50.0, 1, 40)
		"pool":
			a.add_pool(at + way * 50.0, 24.0, 40, 30, 1)


func _press(action: StringName) -> void:
	Input.action_press(action)
	await _wait(2)
	Input.action_release(action)


func _wait(n: int, whole: bool = true) -> void:
	for i: int in n:
		if whole and _main.player != null:
			_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
