extends "film.gd"
## The blade's light of a blow, struck four ways and aslant at one who stands where it reaches: to lay the ways to lean it side by side (--test-arc,
## SkillVfx.ARC_SEEN). The blow by film.gd's --blow, --far and --foes; a basic one is his third, that borrows a skill's picture (ThirdHit). After those,
## a bloated one bursts beside him, unless --burst=no. For arcs.txt; --tag=<word> goes before the names.
## Pictures: OUT/<tag>_arc<degrees>_<class>_<blow>_<e|se|s|w|n>_<ticks since it struck>.png, OUT/<tag>_arc<degrees>_burst_<ticks>.png

const WAYS: Dictionary[String, float] = {"e": 0.0, "se": 45.0, "s": 90.0, "w": 180.0, "n": 270.0}
const AGES: PackedInt32Array = [1, 4, 7]  # the blade's frames, a third of the way into each
const BURST_AGES: PackedInt32Array = [4, 7, 10]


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
	var arc: String = "arc%d" % roundi(SkillVfx.arc_seen())
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			arc = arg.get_slice("=", 1) + "_" + arc
	var lands: int = -1  # after the press, whichever way
	for way: String in WAYS:
		_way = Vector2.from_angle(deg_to_rad(WAYS[way]))
		if lands < 0:
			lands = await _blow_of(p, spot, -1, "")
		if lands < 0:
			print("ARCS nothing was hit: %s %s" % [_blow, way])
			break
		for age: int in AGES:
			await _blow_of(p, spot, lands + age, "%s_%s_%s_%s_%d" % [arc, p.class_id(), _blow, way, age])
	if not OS.get_cmdline_user_args().has("--burst=no"):
		await _bursts(p, spot, arc)
	print("ARCS done")
	quit()


func _blow_of(p: Player, spot: Vector2, at: int, name: String) -> int:
	if _blow == &"use_item":
		for i: int in 2:  # the next is the third
			p.strokes.begins(Combat.class_weapon(p.class_id()), p.own_clock)
			p.strokes.lands(Combat.class_weapon(p.class_id()), p.own_clock)
	var lands: int = await _strike(p, spot, false, at, name)
	if at >= 0:
		var on: Array[Arena.Burst] = _main.arenas[_main.current_map].bursts
		print("ARCS %s: %s" % [name, on.map(func(b: Arena.Burst) -> String: return "%s age %d, %d wide, basic %s" % [SkillVfx.burst_sheet(b.kind, b.radius), b.age, roundi(b.arc_deg), b.blow])])
	return lands


## What a bloated one's burst reaches: four stand a px inside it.
func _bursts(p: Player, spot: Vector2, arc: String) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	var reach: float = HereticSim.kind_num(HereticSim.BLOATED, "burst_radius_px")
	var mid: Vector2 = spot + Vector2(0.0, -40.0)
	for age: int in BURST_AGES:
		a.heretics.clear()
		a.bursts.clear()
		var foes: Array[HereticSim] = []
		var stand: PackedVector2Array = []
		for i: int in 4:
			stand.append(mid + Vector2.UP.rotated(i * PI / 2.0) * (reach - 1.0))
			foes.append(a.spawn_heretic(stand[i], HereticSim.KNIFE))
		for t: int in 40 + age:
			if t == 40:
				a.add_burst(Arena.BurstKind.BODY_BURST, mid, reach)
			p.vitals.invuln_ticks = 2
			for i: int in 4:
				foes[i].pos = stand[i]
				foes[i].state = HereticSim.State.CHASE
				foes[i].cooldown = 30
			await physics_frame
		await _shot("%s_burst_%d" % [arc, age], foes[0], p, -1, age)
