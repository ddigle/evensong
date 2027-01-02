extends SceneTree
## Films a controller's hand whose thumb leaves the right stick to press a skill while he walks another way (docs/design/combat.md "엄지를 떼고 누르는 스킬").
## For list.txt, twice: --class=cleric (Y, the burst, somebody 90 px off) and --class=archer (RB, the rain of arrows, 155 px off: a whole tilt).
## Pictures, OUT/<class>_<moment>.png: aimed (one gold tip, that way), let_go (the same ring, its tip hollow, where he aimed; he walks another way), lands (the skill on
## the one he aimed at), gone (half a second after he let go again: no ring). Without a window only the course is run, and its words say what was hit.
const ROOM: Rect2i = Rect2i(-14, -12, 28, 24)
var _out: String = ""
var _blind: bool = false
var _main: Main
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	await _wait(120)
	var p: Player = _main.player
	p.teleport(_meadow(p.data))
	for i: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and Gear.base(s.id) == Combat.class_weapon(p.class_id()):
			p.inventory.select(i)
	p.skills.resource = 100
	await _wait(60)
	var rains: bool = p.class_id() == "archer"
	var slot: int = Skills.Slot.SIGNATURE if rains else Skills.Slot.WEAPON
	var far: float = 155.0 if rains else 90.0
	# He walks to the left of the picture; the foe stands up and to its right.
	var way: Vector2 = MapCam.now.on_map(Ground3D.over_ground(Vector2(0.5, -0.8).normalized())).normalized()
	var walk: int = 34
	var ahead: Vector2 = Vector2(MapCam.now.key(Vector2i.LEFT)).normalized() * 1.2 * walk
	var foe: HereticSim = _main.arena_here().spawn_heretic(p.sim_position + ahead + way * far, HereticSim.KNIFE)
	foe.stun_ticks = 100000
	foe.hp = 1000
	_stick(JOY_AXIS_LEFT_X, Vector2.LEFT)
	for i: int in walk - 8:
		_aim(p, foe, slot)
		await physics_frame
	await _shot("aimed", p, foe)
	for lean: float in [0.6, 0.3, 0.0] as Array[float]:
		_stick(JOY_AXIS_RIGHT_X, Vector2(_axes[JOY_AXIS_RIGHT_X], _axes[JOY_AXIS_RIGHT_Y]).normalized() * lean)
		await physics_frame
	await _wait(4)
	await _shot("let_go", p, foe)
	var b: int = JOY_BUTTON_RIGHT_SHOULDER if rains else JOY_BUTTON_Y
	_button(b, true)
	await _wait(3)
	_button(b, false)
	_stick(JOY_AXIS_LEFT_X, Vector2.ZERO)
	for i: int in 120:
		if foe.hp == 1000:
			await physics_frame
	await _wait(3)
	await _shot("lands", p, foe)
	while p.action_anim >= 0:
		await physics_frame
	await _wait(60)
	for i: int in 12:
		_aim(p, foe, slot)
		await physics_frame
	_stick(JOY_AXIS_RIGHT_X, Vector2.ZERO)
	_stick(JOY_AXIS_LEFT_X, Vector2.LEFT)
	await _wait(Pad.KEPT_TICKS + 4)
	await _shot("gone", p, foe)
	_stick(JOY_AXIS_LEFT_X, Vector2.ZERO)
	for what: String in _kept:
		_kept[what].save_png("%s/%s_%s.png" % [_out, p.class_id(), what])
	quit()


## The right stick toward `foe`, as far as it takes for that skill.
func _aim(p: Player, foe: HereticSim, slot: int) -> void:
	var to: Vector2 = foe.pos - p.sim_position
	var tilt: float = clampf((to.length() - Pad.AIM_ARMED_PX) / (Pad.far(Skills.slot_skill(p, slot)) - Pad.AIM_ARMED_PX), 0.0, 1.0)
	_stick(JOY_AXIS_RIGHT_X, Ground3D.on_screen(MapCam.now.in_picture(to)).normalized() * lerpf(Pad.STICK_DEAD + 0.001, 1.0, tilt))


var _axes: Dictionary[int, float] = {}


func _stick(x: int, v: Vector2) -> void:
	for i: int in 2:
		_axes[x + i] = v[i]
		var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
		e.axis = (x + i) as JoyAxis
		e.axis_value = v[i]
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func _button(b: int, down: bool) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _shot(what: String, p: Player, foe: HereticSim) -> void:
	print("FILM %s %s: %.0f px from him, hit for %d, kept %s, tip %s" % [p.class_id(), what, foe.pos.distance_to(p.sim_position), 1000 - foe.hp,
		Pad.kept_way().snappedf(0.01), Combat.aim_vector(p.aims()).snappedf(0.01)])
	if not _blind:
		await RenderingServer.frame_post_draw
		var mark: AimMark3D = View3D.live.aim_mark
		if mark != null:
			print("FILM   the ring: %s, whole tip %d, hollow tip %d" % [mark.ring.visible, mark.way, mark.kept])
		_kept[what] = root.get_texture().get_image()


## Open ground out of the light (blows/film.gd).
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
