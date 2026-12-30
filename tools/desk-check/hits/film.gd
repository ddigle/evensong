extends SceneTree
## What one blow of the player's looks like at the moment it lands: a knife heretic stands before him, he strikes once, and the picture is taken two ticks before
## the foe loses HP, as it does, and two, four, six and ten ticks after (one struck down: till it lies). Each picture is of a blow of its own (taking one takes
## longer than a tick).
## --blow=basic|skill_1|skill_2|skill_3|skill_signature, --far=<px between them>, --foes=<how many, side by side>, --side=<degrees: 0 it stands east of him,
## 90 south>; the class by the game's flags, its choice skill by --choice=<id>. --only=kill|hit. To choose by eye: --slide=<px of a basic blow> (Fall), --bits=<n> (Debris3D).
## --cost: no pictures; a foe falls every third tick for some seconds, more than four players bring down, in turn without and with what flies off them
## (--cost=ground: a skill lands every sixth tick, with what it strikes out of the ground): the picture's time on the graphics card and the frame's, each the middle one and the 99th of a hundred.
## Pictures: OUT/<class>_<blow>_<hit|kill>_<ticks since it lost HP>.png; words on stdout: when it came, how the camera shook, where on the picture the foe is.

const AT: PackedInt32Array = [-2, 0, 2, 4, 6, 10]
const FALLS: PackedInt32Array = [-2, 0, 2, 4, 6, 8, 10, 16]
const WAIT: int = 260

var _main: Main
var _blow: StringName = &"use_item"
var _far: float = 90.0
var _foes: int = 1
var _way: Vector2 = Vector2.RIGHT
var _only: String = ""
var _cost: String = ""
var _choice: StringName = &""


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
			"--side":
				_way = Vector2.from_angle(deg_to_rad(value.to_float()))
			"--choice":
				_choice = StringName(value)
			"--cost":
				_cost = value
			"--only":
				_only = value
			"--slide":
				Fall.much = value.to_float() / 10.0  # what a basic blow does
			"--bits":
				Debris3D.shed_bits = value.to_int()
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
	if not _cost.is_empty():
		await _measure(p, spot)
	for kill: bool in ([] if not _cost.is_empty() else [false, true]) as Array[bool]:
		if _only == ("hit" if kill else "kill"):
			continue
		var lands: int = await _strike(p, spot, kill, -1, "")
		if lands < 0:
			print("HITS nothing was hit: %s" % _blow)
			break
		for off: int in FALLS if kill else AT:
			await _strike(p, spot, kill, lands + off, "%s_%s_%s_%+d" % [p.class_id(), _blow, "kill" if kill else "hit", off])
	print("HITS done")
	quit()


func _measure(p: Player, spot: Vector2) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	var most: int = Debris3D.shed_most
	var lands: int = Debris3D.lands_most
	var ground: bool = _cost == "ground"
	var view: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for turn: int in 6:
		Debris3D.shed_most = most if turn % 2 == 1 else 0
		Debris3D.lands_most = lands if turn % 2 == 1 else 0
		var card: Array[float] = []
		var frame: Array[float] = []
		var bodies: int = 0
		var flying: int = 0
		var was: int = Time.get_ticks_usec()
		var tick: int = Engine.get_physics_frames()
		var end: int = tick + 420
		while Engine.get_physics_frames() < end:
			if ground and Engine.get_physics_frames() - tick >= 6:
				tick = Engine.get_physics_frames()
				var kinds: Array = Debris3D.LANDS.keys()
				bodies += 1
				var kind: int = kinds[bodies % kinds.size()]
				a.add_burst(kind, spot + Vector2.from_angle(bodies * 2.4) * 50.0, 36.0)
			elif not ground and Engine.get_physics_frames() - tick >= 3:
				tick = Engine.get_physics_frames()
				var h: HereticSim = a.spawn_heretic(spot + Vector2.from_angle(bodies * 2.4) * (24.0 + 8.0 * (bodies % 5)), HereticSim.KNIFE)
				h.stun_ticks = 600
				bodies += 1
				if a.heretics.size() > 6:
					for o: HereticSim in a.heretics:
						if o.alive():
							a.hit_heretic(o, 999, p.get_instance_id())
							break
			p.vitals.invuln_ticks = 2
			await process_frame
			var now: int = Time.get_ticks_usec()
			if Engine.get_physics_frames() > end - 300:
				card.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
				frame.append((now - was) / 1000.0)
				flying = maxi(flying, View3D.live.debris.get_child_count() if View3D.live != null else 0)
			was = now
		card.sort()
		frame.sort()
		print("HITS COST flying=%s emitters=%d frames=%d card=%.3f/%.3f ms frame=%.2f/%.2f ms" % ["yes" if turn % 2 == 1 else "no", flying, card.size(), card[card.size() / 2],
			card[card.size() * 99 / 100], frame[frame.size() / 2], frame[frame.size() * 99 / 100]])
		a.heretics.clear()
		for i: int in 60:
			await physics_frame
	Debris3D.shed_most = most
	Debris3D.lands_most = lands


## One blow; the picture `name` at tick `at` from the press (-1: none). The tick at which the first foe lost HP, -1 never.
func _strike(p: Player, spot: Vector2, kill: bool, at: int, name: String) -> int:
	var a: Arena = _main.arenas[_main.current_map]
	for i: int in 70:
		a.heretics.clear()
		a.shots.clear()
		await physics_frame
	p.teleport(spot)
	p.skills.resource = 100
	if not _choice.is_empty():
		p.skills.choice = _choice
	for slot: int in 4:
		p.skills.start_cooldown(slot, 0)
	var foes: Array[HereticSim] = []
	for i: int in _foes:
		var h: HereticSim = a.spawn_heretic(_place(spot, i), HereticSim.KNIFE)
		h.hp = 1 if kill else h.max_hp()
		foes.append(h)
		a.casts.note(p.get_instance_id(), h)
	p.test_aim = _way * _far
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
				print("HITS %s %s %s lands %d ticks after the press, trauma %.2f" % [p.class_id(), _blow, "kill" if kill else "hit", t, PlayerCamera.live().felt()])
				return t
		if t == at:
			await _shot(name, foes[0], p, lost, t)
			return lost
	return lost


func _place(spot: Vector2, i: int) -> Vector2:
	return spot + _way * _far + _way.orthogonal() * 14.0 * (i - (_foes - 1) / 2.0)


## They stand where they are put and begin nothing, till they are struck.
func _still(foes: Array[HereticSim], spot: Vector2) -> void:
	for i: int in foes.size():
		foes[i].pos = _place(spot, i)
		foes[i].stun_ticks = 0
		foes[i].state = HereticSim.State.CHASE if foes[i].alive() else foes[i].state
		foes[i].cooldown = 30


func _shot(name: String, h: HereticSim, p: Player, lost: int, t: int) -> void:
	var view: CombatView = _main.combat_views.get(_main.current_map, null)
	var drawn: Heretic = view.heretics.get(h.id, null) if view != null else null
	print("HITS SHOT %s tick=%d lost_at=%d hp=%d trauma=%.2f shake=%s foe=%s me=%s slid=%s bursts=%d" % [name, t, lost, h.hp, PlayerCamera.live().felt(), PlayerCamera.shake_now(), _at(h.pos),
		_at(p.sim_position), drawn.position - h.pos.round() if drawn != null else Vector2.ZERO, View3D.live.debris.get_child_count() if View3D.live != null and View3D.live.debris != null else -1])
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
	var end: Vector2i = Vector2i((_way * _far / Config.TILE).round())
	for y: int in range(mini(end.y, 0) - 4, maxi(end.y, 0) + 5):
		for x: int in range(mini(end.x, 0) - 4, maxi(end.x, 0) + 5):
			if Movement.is_blocked(data, at + Vector2i(x, y)):
				return false
	return true
