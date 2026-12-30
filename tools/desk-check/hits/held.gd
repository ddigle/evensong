extends "film.gd"
## What a blow looks like that a shield takes all of (Feel.foe_held), beside one that breaks a priest's (his basic one: what the shield does not take gets
## through) and one on somebody who has none. How far off by film.gd's --far. For held.txt; --tag=<word> goes before the names.
## Pictures: OUT/<tag>_<class>_<held | broken | bare>_<e|s|n>_<ticks since it struck>.png

const WAYS: Dictionary[String, float] = {"e": 0.0, "s": 90.0, "n": 270.0}
const AGES: PackedInt32Array = [1, 4, 8]
## More than any blow: one that holds.
const THICK: int = 99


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
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			tag = arg.get_slice("=", 1) + "_"
	for way: String in WAYS:
		_way = Vector2.from_angle(deg_to_rad(WAYS[way]))
		for what: String in ["held", "broken", "bare"] if way == "e" else ["held", "broken"]:
			var shield: int = {"held": THICK, "broken": roundi(HereticSim.kind_num(HereticSim.PRIEST, "shield_hp"))}.get(what, 0)
			for age: int in AGES:
				await _held(p, spot, shield, age, "%s%s_%s_%s_%d" % [tag, p.class_id(), what, way, age])
	print("HELD done")
	quit()


## One blow on one that has a shield of `shield`; the picture `age` ticks after it landed.
func _held(p: Player, spot: Vector2, shield: int, age: int, name: String) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	for i: int in 50:
		a.heretics.clear()
		a.shots.clear()
		await physics_frame
	p.teleport(spot)
	var h: HereticSim = a.spawn_heretic(_place(spot, 0), HereticSim.KNIFE)
	a.casts.note(p.get_instance_id(), h)
	h.shield = shield
	h.shield_ticks = 600 if shield > 0 else 0
	p.test_aim = _way * _far
	for i: int in 30:
		_still([h] as Array[HereticSim], spot)
		await physics_frame
	var landed: int = -1
	Input.action_press(_blow)
	for t: int in WAIT:
		p.vitals.invuln_ticks = 2
		if landed < 0:
			_still([h] as Array[HereticSim], spot)
		await physics_frame
		if t == 3:
			Input.action_release(_blow)
		if landed < 0 and (h.shield < shield or h.hp < h.max_hp()):
			landed = t
		if landed >= 0 and t == landed + age:
			print("HELD %s: shield %d to %d, hp %d of %d, his pose holds %d" % [name, shield, h.shield, h.hp, h.max_hp(), p._hold])
			await _shot(name, h, p, landed, t)
			return
	print("HELD nothing was hit: %s" % name)
