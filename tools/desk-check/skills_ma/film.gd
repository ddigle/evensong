extends SceneTree
## All five skills of a class (keys 1, 2, both of key 3, R) in the usual look (the new maps, --look=ma, the figures of their own), in a wide room of the first
## dungeon, on four foes who stand round their place. A class a line in list.txt.
## Pictures: OUT/<class>_<skill>_<a side of the picture>.png, a sheet of CUTs, four in a row: as the hand comes down (6 ticks before, 2, 7 and 14 after), then the blow itself
## where that comes later (2, 8, 16 and 40 after the first; the last is what stays). Those that go one way are filmed up the picture too. What comes down far from him
## is cut out round the middle between him and its place.
## The lines "FILM <class>_<skill>": the ticks of the pictures, how many foes it struck, and what stood over the first one's head.
const ROOM: Vector2i = Vector2i(13, 13)
const CUT: Vector2i = Vector2i(760, 560)
const COLUMNS: int = 4
const KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_signature"]
const ROUND: Array[float] = [170.0, 260.0, 340.0, 80.0]  # where the four foes stand about a place, degrees of the picture
const SIDES: Dictionary[Vector2, String] = {Vector2.RIGHT: "right", Vector2.UP: "up", Vector2.DOWN: "down", Vector2.LEFT: "left"}
const NEAR_PX: float = 17.0  # and so far from its middle (px)
const ALONG: Array[Vector2] = [Vector2(24, -5), Vector2(48, 5), Vector2(74, -3), Vector2(100, 4)]  # along a way (px on, px aside)
const FAN: Array[Vector2] = [Vector2(72, 0), Vector2(70, -21), Vector2(70, 21), Vector2(104, 0)]  # nearer than 50 px all three arrows may take one
const BLADE: Array[Vector2] = [Vector2(18, -13), Vector2(21, 0), Vector2(18, 13), Vector2(-4, 18)]
var _main: Main
var _blind: bool = false
var _sheet: Image
var _taken: int = 0
var _mid: Vector2  # what lies in the middle of a cut (world px)
var _clock: Clock  # what the pictures' ticks are counted by: it stands still while one is taken, as the game does
var _white: PackedStringArray = []  # of each cut, the share of it (%) whose brightest colour is full: burnt out


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	var below: bool = CliOptions.current().start_map == Config.MAP_DUNGEON
	while below and _main.current_map != Config.MAP_DUNGEON:
		await process_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	if below:
		p.teleport(_room(_main.arena_here()))
	p.inventory.slots[p.inventory.selected] = ItemStack.new(StringName(Combat.class_weapon(p.class_id()) + "_t1"), 1, 0)
	p.inventory.slots[_bottle(p)] = ItemStack.new(&"potion_poison", 5, 0)
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	p.inventory.changed.emit()
	_clock = Clock.new()
	root.add_child(_clock)
	await _wait(150)
	await _all(p)
	print("FILM done, %d s of play" % (Engine.get_physics_frames() / Config.NET_TICK_RATE))
	quit()


func _all(p: Player) -> void:
	for slot: int in KEYS.size():
		for id: StringName in Skills.choices(p.class_id()) if slot == Skills.Slot.CHOICE else [Skills.slot_skill(p, slot)] as Array[StringName]:
			await _skill(p, slot, id, Vector2.RIGHT)
			if _goes(id):
				await _skill(p, slot, id, Vector2.UP)


## Whether it goes one way: a blade's arc, an arrow, a line of rocks.
static func _goes(id: StringName) -> bool:
	return Skills.num_f(id, "arc_deg") > 0.0 or Skills.num_f(id, "reach_px") > 0.0


## `tail`: what its name ends with.
func _skill(p: Player, slot: int, id: StringName, side: Vector2, tail: String = "") -> void:
	var a: Arena = _main.arena_here()
	var way: Vector2 = MapCam.now.on_map(side).normalized()
	var blade: bool = Skills.num_f(id, "arc_deg") > 0.0
	var line: bool = _goes(id) and not blade
	var far: float = 64.0 if Skills.at_point(id) and id != Skills.ROSE_WINDOW else 30.0 if id == Skills.ROSE_WINDOW or id == Skills.POTION_THROW else 0.0
	var to: Vector2 = p.sim_position + way * far
	a.heretics.clear()
	await _wait(2)
	if _goes(id):
		for off: Vector2 in BLADE if blade else FAN if id == Skills.FAN_SHOT else ALONG:
			a.spawn_heretic(to + way * off.x + way.orthogonal() * off.y, HereticSim.KNIFE)
	else:
		for deg: float in ROUND:
			a.spawn_heretic(to + MapCam.now.on_map(Vector2.from_angle(deg_to_rad(deg))).normalized() * NEAR_PX * (1.0 if far > 0.0 else 1.5), HereticSim.KNIFE)
	for h: HereticSim in a.heretics:
		h.hp = h.max_hp()
	p.skills.choice = id if slot == Skills.Slot.CHOICE else p.skills.choice
	p.skills.cooldowns.fill(0)
	var held: int = p.inventory.selected
	if id == Skills.POTION_THROW:
		p.inventory.select(_bottle(p))
	p.skills.resource = Skills.resource_cap(p.class_id())
	p.vitals.stamina = Config.STAMINA_MAX
	p.test_aim = to - p.sim_position if far > 0.0 else way * 60.0 + (Vector2.ZERO if ChoiceCasts.runs(id) else Combat.aim_origin(p.sim_position) - p.sim_position)
	var foes: Array[HereticSim] = a.heretics.duplicate()
	var hp: Array[int] = []
	var spots: Array[Vector2] = []
	for h: HereticSim in foes:
		hp.append(h.hp)
		spots.append(h.pos)
	for t: int in 30:
		_hold(foes, hp, spots)
		await _wait(1)
	if id == Skills.STAR_RAIN:
		for h: HereticSim in a.heretics:
			a.casts.note(p.get_instance_id(), h)
	var hand: int = Skills.impact_tick(id)
	var ages: PackedInt32Array = [hand - 6, hand + 2, hand + 7, hand + 14]
	var later: int = Skills.num_i(id, "delay_ticks")
	if later > 6:
		for t: int in [2, 8, 16, 40] as Array[int]:
			ages.append(hand + later - 1 + t)  # it comes down on the tick before
	elif Skills.num_i(id, "duration_ticks") > 0 or line:
		for t: int in [24, 40, 70, 110] as Array[int]:
			ages.append(hand + t)
	else:
		for t: int in [22, 34] as Array[int]:
			ages.append(hand + t)
	_sheet = Image.create_empty(CUT.x * COLUMNS, CUT.y * ceili(ages.size() / float(COLUMNS)), false, Image.FORMAT_RGB8)
	_taken = 0
	_white.clear()
	_mid = p.sim_position.lerp(to, 0.5)
	p.vitals.hp = 40
	Input.action_press(KEYS[slot])
	for t: int in 40:  # till the body has begun with it
		_hold(foes, hp, spots)
		await physics_frame
		if p.action_anim >= 0:
			break
	Input.action_release(KEYS[slot])
	var begun: bool = p.action_anim >= 0
	var from: int = _clock.ticks - p.action_tick
	var over: String = ""
	for age: int in ages:
		while _clock.ticks - from < age:
			_hold(foes, hp, spots)
			await physics_frame
		await _shot()
		if over.is_empty() and not foes.is_empty() and foes[0].hp < hp[0]:
			var v: Heretic = (_main.combat_views[_main.current_map] as CombatView).heretics.get(foes[0].id)
			over = "marks %s, stars %s, bar %s" % [v.marks.shown, v.stun_stars.visible, v.bar_y()] if v != null else "gone"
	var struck: int = 0
	for i: int in foes.size():
		struck += int(foes[i].hp < hp[i])
	var its: String = "%s_%s_%s%s" % [p.class_id(), id, SIDES[side], tail]
	print("FILM %s: %s, ticks %s, %d struck, %s, white %s" % [its, "begun" if begun else "NOT begun", ages, struck, over, " ".join(_white)])
	if not _blind:
		_sheet.save_png("%s/%s.png" % [OS.get_environment("OUT"), its])
	a.heretics.clear()
	for t: int in 400:
		if a.casts.list.is_empty() and a.zones.is_empty() and p.action_anim < 0:
			break
		await _wait(1)
	p.inventory.select(held)
	await _wait(30)


## The cell of the bar beside the weapon's, for what he throws.
static func _bottle(p: Player) -> int:
	return p.inventory.selected - 1 if p.inventory.selected > 0 else 1


## Till they are struck the foes stay on their spots with their arms raised.
static func _hold(foes: Array[HereticSim], hp: Array[int], spots: Array[Vector2]) -> void:
	for i: int in foes.size():
		if foes[i].alive() and foes[i].hp == hp[i]:
			foes[i].pos = spots[i]
			foes[i].state = HereticSim.State.ATTACK
			foes[i].state_ticks = 6


## The feet of the first tile with ROOM free tiles round it.
static func _room(a: Arena) -> Vector2:
	for c: Vector2i in a.spawn_cells:
		var free: bool = true
		for y: int in ROOM.y:
			for x: int in ROOM.x:
				free = free and Movement.can_stand(a.data, Arena.spawn_feet(c + Vector2i(x, y) - ROOM / 2))
		if free:
			return Arena.spawn_feet(c)
	print("FILM bad, no room")
	return Arena.spawn_feet(a.spawn_cells[0])


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot() -> void:
	paused = true
	for i: int in 2:
		await process_frame
	if _blind:
		paused = false
		return
	await RenderingServer.frame_post_draw
	var all: Image = root.get_texture().get_image()
	all.convert(Image.FORMAT_RGB8)
	var cam: Camera3D = View3D.live.cam
	var at: Vector2 = cam.unproject_position(View3D.live.ground.at(_mid)) * Vector2(all.get_size()) / cam.get_viewport().get_visible_rect().size
	var from: Vector2i = (Vector2i(at) - CUT / 2 - Vector2i(0, 80)).clamp(Vector2i.ZERO, all.get_size() - CUT)
	var cut: Image = all.get_region(Rect2i(from, CUT))
	_white.append("%d" % _burnt(cut))
	_sheet.blit_rect(cut, Rect2i(Vector2i.ZERO, CUT), Vector2i(_taken % COLUMNS * CUT.x, _taken / COLUMNS * CUT.y))
	_taken += 1
	paused = false


static func _burnt(cut: Image) -> int:
	var px: PackedByteArray = cut.get_data()
	var full: int = 0
	for i: int in range(0, px.size(), 12):  # every fourth
		full += int(maxi(maxi(px[i], px[i + 1]), px[i + 2]) >= 250)
	return roundi(100.0 * full / (px.size() / 12))


class Clock:
	extends Node
	var ticks: int = 0

	func _physics_process(_delta: float) -> void:
		ticks += 1
