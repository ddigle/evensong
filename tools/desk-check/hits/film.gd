extends SceneTree
## What one blow of the player's looks like at the moment it lands: a knife heretic stands before him, he strikes once, and the picture is taken two ticks before
## the foe loses HP, as it does, and two, four and six ticks after. Each picture is of a blow of its own (taking one takes longer than a tick).
## --blow=basic|skill_1|skill_2|skill_3|skill_signature, --far=<px between them>, --foes=<how many, side by side>; the class and its choice skill by the game's flags.
## Pictures: OUT/<class>_<blow>_<hit|kill>_<ticks since it lost HP>.png; words on stdout: when it came, how the camera shook, where on the picture the foe is.

const AT: PackedInt32Array = [-2, 0, 2, 4, 6]
const WAIT: int = 260

var _main: Main
var _blow: StringName = &"use_item"
var _far: float = 90.0
var _foes: int = 1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--blow":
				_blow = &"use_item" if value == "basic" else StringName(value)
			"--far":
				_far = value.to_float()
			"--foes":
				_foes = value.to_int()
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 40)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	SkillAim.on = false
	_main.first_dodge.knows = true
	var spot: Vector2 = _open(p)
	for i: int in 200:
		p.teleport(spot)
		await physics_frame
	for kill: bool in [false, true]:
		var lands: int = await _strike(p, spot, kill, -1, "")
		if lands < 0:
			print("HITS nothing was hit: %s" % _blow)
			break
		for off: int in AT:
			await _strike(p, spot, kill, lands + off, "%s_%s_%s_%+d" % [p.class_id(), _blow, "kill" if kill else "hit", off])
	print("HITS done")
	quit()


## One blow; the picture `name` at tick `at` from the press (-1: none). The tick at which the first foe lost HP, -1 never.
func _strike(p: Player, spot: Vector2, kill: bool, at: int, name: String) -> int:
	var a: Arena = _main.arenas[_main.current_map]
	for i: int in 70:
		a.heretics.clear()
		a.shots.clear()
		await physics_frame
	p.teleport(spot)
	p.skills.resource = 100
	for slot: int in 4:
		p.skills.start_cooldown(slot, 0)
	var foes: Array[HereticSim] = []
	for i: int in _foes:
		var h: HereticSim = a.spawn_heretic(spot + Vector2(_far, 14.0 * (i - (_foes - 1) / 2.0)), HereticSim.KNIFE)
		h.hp = 1 if kill else h.max_hp() * 4 / 5
		foes.append(h)
		a.casts.note(p.get_instance_id(), h)
	p.test_aim = Vector2(_far, 0)
	for i: int in 30:
		_still(foes, spot)
		await physics_frame
	var had: int = foes[0].hp
	var lost: int = -1
	Input.action_press(_blow)
	for t: int in WAIT:
		p.vitals.invuln_ticks = 2
		if lost < 0:
			_still(foes, spot)
		await physics_frame
		if t == 3:
			Input.action_release(_blow)
		if lost < 0 and foes[0].hp < had:
			lost = t
			if at < 0:
				print("HITS %s %s %s lands %d ticks after the press, trauma %.2f" % [p.class_id(), _blow, "kill" if kill else "hit", t, PlayerCamera.live().trauma])
				return t
		if t == at:
			await _shot(name, foes[0], p, lost, t)
			return lost
	return lost


## They stand where they are put and begin nothing, till they are struck.
func _still(foes: Array[HereticSim], spot: Vector2) -> void:
	for i: int in foes.size():
		foes[i].pos = spot + Vector2(_far, 14.0 * (i - (foes.size() - 1) / 2.0))
		foes[i].stun_ticks = 0
		foes[i].state = HereticSim.State.CHASE if foes[i].alive() else foes[i].state
		foes[i].cooldown = 30


func _shot(name: String, h: HereticSim, p: Player, lost: int, t: int) -> void:
	print("HITS SHOT %s tick=%d lost_at=%d hp=%d trauma=%.2f shake=%s foe=%s me=%s" % [name, t, lost, h.hp, PlayerCamera.live().trauma, PlayerCamera.shake_now(), _at(h.pos), _at(p.sim_position)])
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _at(p: Vector2) -> String:
	if View3D.live == null:
		return "%d,%d" % [p.x, p.y]
	var s: Vector2 = View3D.live.on_screen(p) * 4.0
	return "%d,%d" % [s.x, s.y]


## A place with nothing in the way from the player to the foe and round them, out of the altar's light.
func _open(p: Player) -> Vector2:
	var data: WorldData = _main.current_world().data
	for y: int in range(20, data.size.y - 20, 2):
		for x: int in range(20, data.size.x - 20, 2):
			var c: Vector2 = Vector2(x, y) * Config.TILE + Vector2.ONE * Config.TILE / 2.0
			if c.distance_to(p.sim_position) > 400.0 and _clear(data, Vector2i(x, y)):
				return c
	return p.sim_position


func _clear(data: WorldData, at: Vector2i) -> bool:
	for y: int in range(-4, 5):
		for x: int in range(-4, 11):
			if Movement.is_blocked(data, at + Vector2i(x, y)):
				return false
	return true
