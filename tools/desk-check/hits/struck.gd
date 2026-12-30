extends "film.gd"
## What a blow on the player looks like (Feel.player_hp): from which side it came, with nobody there to give it away; one from no side; one his oath took part of
## (the paladin's); one of two who stand on either side of him; and, to tell the oath's from it, a foe whose shield takes all of his. For struck.txt; --tag=<word>
## goes before the names.
## Pictures: OUT/<tag>_<bare|oath>_<w|e|n|s|none>_<ticks since>.png, <tag>_pair_<w|e|n|s: who struck>.png, <tag>_held.png

const WAYS: Dictionary[String, Vector2] = {"w": Vector2.LEFT, "e": Vector2.RIGHT, "n": Vector2.UP, "s": Vector2.DOWN, "none": Vector2.ZERO}
const AGES: PackedInt32Array = [1, 6]
const FAR_PX: float = 24.0
## A knife's.
const HURTS: int = 12
var _how: Element.Hit = Element.Hit.BLOW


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
		for age: int in AGES:
			await _struck(p, spot, way, age, false, false, "%sbare_%s_%d" % [tag, way, age])
	for way: String in ["w", "n", "none"]:
		await _struck(p, spot, way, AGES[0], true, false, "%soath_%s_%d" % [tag, way, AGES[0]])
	for way: String in ["w", "e", "n", "s"]:
		await _struck(p, spot, way, 3, false, true, "%spair_%s" % [tag, way])
	await _held(p, spot, tag + "held")
	print("STRUCK done")
	quit()


func _rest(p: Player, spot: Vector2) -> void:
	for i: int in 40:
		_main.arenas[_main.current_map].heretics.clear()
		p.vitals.reset()
		await physics_frame
	p.teleport(spot)


func _struck(p: Player, spot: Vector2, way: String, age: int, oath: bool, pair: bool, name: String) -> void:
	await _rest(p, spot)
	var a: Arena = _main.arenas[_main.current_map]
	var foes: Array[HereticSim] = []
	for side: float in ([1.0, -1.0] if pair else []) as Array[float]:
		foes.append(a.spawn_heretic(spot + WAYS[way] * FAR_PX * side, HereticSim.KNIFE))
	p.test_aim = Vector2(60, 0)
	for i: int in 24:
		for k: int in foes.size():
			foes[k].pos = spot + WAYS[way] * FAR_PX * (1.0 if k == 0 else -1.0)
			foes[k].state = HereticSim.State.CHASE
			foes[k].cooldown = 60
		await physics_frame
	p.skills.ward_pct = Skills.num_i(Skills.GUARDIAN_OATH, "ward_pct") if oath else 0
	p.skills.ward_ticks = 120 if oath else 0
	p.take_hit(HURTS, true, false, _how, spot + WAYS[way] * FAR_PX if way != "none" else Vector2.INF)
	for t: int in age:
		await physics_frame
	print("STRUCK SHOT %s hp=%d trauma=%.2f me=%s" % [name, p.vitals.hp, PlayerCamera.live().felt(), _at(p.sim_position)])
	await _picture(name)
	p.skills.ward_pct = 0
	p.skills.ward_ticks = 0


func _held(p: Player, spot: Vector2, name: String) -> void:
	await _rest(p, spot)
	var a: Arena = _main.arenas[_main.current_map]
	var h: HereticSim = a.spawn_heretic(spot + Vector2(FAR_PX, 0), HereticSim.KNIFE)
	h.shield = 99
	h.shield_ticks = 600
	for i: int in 24:
		h.pos = spot + Vector2(FAR_PX, 0)
		h.state = HereticSim.State.CHASE
		h.cooldown = 60
		await physics_frame
	a.striking_from = spot
	a.hit_heretic(h, 20, p.get_instance_id())
	a.striking_from = Vector2.INF
	await physics_frame
	print("STRUCK SHOT %s shield=%d hp=%d" % [name, h.shield, h.hp])
	await _picture(name)


func _picture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])
