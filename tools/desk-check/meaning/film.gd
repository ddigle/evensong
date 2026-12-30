extends SceneTree
## What each skill does with nobody near, for people who are asked whether it strikes or heals: no word and no box of the HUD in the picture. The choice
## skills in the looks of CastFx.Look (--looks=0,2), then the class's 1, 2 and R in the last of them (the blessing and the mist in each).
## Pictures: OUT/<skill>_<look>_<n>_<ticks after it began>.png. Prints a line a skill: whether it went.

const KEYS: Dictionary[int, StringName] = {Skills.Slot.IDENTITY: &"skill_1", Skills.Slot.WEAPON: &"skill_2", Skills.Slot.SIGNATURE: &"skill_signature"}
const AFTER: PackedInt32Array = [4, 14, 40, 100]  ## of 1, 2 and R, after the first thing of it is there
const ROOM: Rect2i = Rect2i(-3, -5, 14, 10)

var _out: String = ""
var _blind: bool = false
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.visible = false
	var p: Player = _main.player
	p.teleport(_meadow(p.data))
	_main.camera.follow()
	await _wait(30 if _blind else 240)
	var looks: PackedStringArray = ["2"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--looks="):
			looks = arg.get_slice("=", 1).split(",")
	for id: StringName in Skills.choices(p.class_id()):
		for at: String in looks:
			CliOptions.current().test_cast_look = at.to_int()
			await _cast(id, at)
	for slot: int in KEYS:
		for at: String in looks:
			var id: StringName = Skills.kit_skill(p.class_id(), slot) if p.class_id() != "herbalist" or slot != Skills.Slot.IDENTITY else &""  # no picture of a flask she throws
			if not id.is_empty() and (at == looks[-1] or id == Skills.BLESSING or id == Skills.HEALING_MIST):
				CliOptions.current().test_cast_look = at.to_int()
				await _press(id, KEYS[slot], at)
	print("MEANING done")
	quit()


func _cast(id: StringName, at: String) -> void:
	var p: Player = _main.player
	var a: Arena = _arena()
	p.skills.choice = id
	p.skills.start_cooldown(Skills.Slot.CHOICE, 0)
	p.test_aim = Vector2(96 if Skills.num_f(id, "reach_px") > 0.0 else 72 if Skills.at_point(id) else 40, 0)
	if id == Skills.STAR_RAIN:
		for off: Vector2 in [Vector2(40, -16), Vector2(64, 14), Vector2(92, -8)] as Array[Vector2]:
			a.casts.note(p.get_instance_id(), a.spawn_heretic(p.sim_position + off, HereticSim.KNIFE))
	await _key(&"skill_3")
	for i: int in 70:
		if not a.casts.list.is_empty():
			break
		await _wait(1)
	print("MEANING %s look=%s went=%s" % [id, at, not a.casts.list.is_empty()])
	if a.casts.list.is_empty():
		return
	var c: ChoiceCasts.Cast = a.casts.list[0]
	var first: int = c.lands_at(0)
	var ages: Array[int] = [first / 2, first - 4, first + 5, c.lands_at(c.spots.size() - 1) + 30]
	if first >= 60:
		ages.push_front(10)
	var n: int = 0
	for age: int in ages:
		if age < 1:
			continue
		while c.age < age and a.casts.list.has(c):
			await _wait(1)
		n += 1
		await _shot("%s_%s_%d_%03d" % [id, at, n, c.age])
	while not a.casts.list.is_empty():
		await _wait(1)
	a.heretics.clear()
	await _wait(60)


func _press(id: StringName, key: StringName, at: String) -> void:
	var p: Player = _main.player
	var a: Arena = _arena()
	for slot: int in KEYS:
		p.skills.start_cooldown(slot, 0)
	p.skills.resource = 100
	p.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 20)
	p.vitals.hp = 40 if id == Skills.HEAL else Config.PLAYER_HP_MAX
	p.test_aim = Vector2.ZERO if id == Skills.HEAL else Vector2(60, 0)
	a.bursts.clear()
	await _key(key)
	var went: bool = false
	for i: int in 70:
		went = not (a.bursts.is_empty() and a.strikes.is_empty() and a.zones.is_empty() and a.shots.is_empty())
		if went:
			break
		await _wait(1)
	print("MEANING %s look=%s went=%s said=%s" % [id, at, went, _main.hud._skill_text])
	var t: int = 0
	for i: int in AFTER.size():
		await _wait(AFTER[i] - t)
		t = AFTER[i]
		await _shot("%s_%s_%d_%03d" % [id, at, i + 1, t])
	while not a.zones.is_empty():
		a.zones.clear()
	p.vitals.hp = Config.PLAYER_HP_MAX  # now, or the next skill's picture has the motes of it
	await _wait(120)


func _key(what: StringName) -> void:
	await _wait(20)
	Input.action_press(what)
	await _wait(2)
	Input.action_release(what)


func _arena() -> Arena:
	return _main.arenas[_main.current_map]


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, what])


func _wait(n: int) -> void:
	for i: int in n:
		for h: HereticSim in _arena().heretics:  # the archer's marks stand still
			h.state = HereticSim.State.ATTACK
			h.state_ticks = 6
		await physics_frame


static func _meadow(d: WorldData) -> Vector2:
	var mid: Vector2i = Vector2i((d.altar_center_px() / Config.TILE).floor())
	for ring: int in range(18, 48):
		for x: int in range(-ring, ring + 1):
			for y: int in [-ring, ring] as Array[int]:
				if _open(d, Rect2i(mid + Vector2i(x, y) + ROOM.position, ROOM.size)):
					return Arena.spawn_feet(mid + Vector2i(x, y))
	return Arena.spawn_feet(mid)


static func _open(d: WorldData, r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if not d.in_bounds(Vector2i(x, y)) or not Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))):
				return false
	return true
