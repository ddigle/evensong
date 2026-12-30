extends "film.gd"
## How long the pose of a blow that bit is held (Player.hold_pose): the same blow with other lengths of it, to choose by eye. --holds=<ticks,ticks,..>
## (0: as if it had struck nobody); the blow by film.gd's --blow and --far. For pose.txt; --tag=<word> goes before the names.
## Pictures: OUT/<tag>_<class>_<blow>_hold<ticks>_<e|s>_<ticks since it struck>.png. The frame that strikes is gone 6 ticks after without a hold.

const WAYS: Dictionary[String, float] = {"e": 0.0, "s": 90.0}
const AGES: PackedInt32Array = [4, 8, 11, 15]


func _go() -> void:
	var blind: bool = DisplayServer.get_name() == "headless"
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	SkillAim.on = false
	_main.first_dodge.knows = true
	_main.hud.visible = false
	var spot: Vector2 = _open(p)
	for i: int in 30 if blind else 200:
		p.teleport(spot)
		await physics_frame
	var tag: String = ""
	var holds: PackedStringArray = ["0", str(Config.HITSTOP_TICKS), "8"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.get_slice("=", 1) + "_"
		elif arg.begins_with("--holds="):
			holds = arg.get_slice("=", 1).split(",")
	for way: String in WAYS:
		_way = Vector2.from_angle(deg_to_rad(WAYS[way]))
		for hold: String in holds:
			for age: int in AGES:
				await _posed(p, spot, hold.to_int(), age, "%s%s_%s_hold%s_%s_%d" % [tag, p.class_id(), _blow, hold, way, age])
	print("POSE done")
	quit()


## One blow, whose pose is held for `hold` ticks whatever it weighs; the picture `age` ticks after it landed.
func _posed(p: Player, spot: Vector2, hold: int, age: int, name: String) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	for i: int in 50:
		a.heretics.clear()
		await physics_frame
	p.teleport(spot)
	p.skills.resource = 100
	for slot: int in 4:
		p.skills.start_cooldown(slot, 0)
	var h: HereticSim = a.spawn_heretic(_place(spot, 0), HereticSim.KNIFE)
	h.hp = h.max_hp()
	p.test_aim = _way * _far
	for i: int in 30:
		_still([h] as Array[HereticSim], spot)
		await physics_frame
	var had: int = h.hp
	var landed: int = -1
	var frames: PackedInt32Array = []
	Input.action_press(_blow)
	for t: int in WAIT:
		p.vitals.invuln_ticks = 2
		if landed < 0:
			_still([h] as Array[HereticSim], spot)
		await physics_frame
		if t == 3:
			Input.action_release(_blow)
		if landed < 0 and h.hp < had:
			landed = t
			p._hold = hold
		if landed >= 0:
			frames.append(p.character.frame)
		if landed >= 0 and t == landed + age:
			print("POSE %s: frames since %s" % [name, frames])
			await _shot(name, h, p, landed, t)
			return
	print("POSE nothing was hit: %s" % name)
