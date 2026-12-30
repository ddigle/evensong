extends SceneTree
## A foe right before the player has his bar under his feet, and his damage number starts under that and sinks. For list.txt.
## The same where his bar is over his head, but his number would go up over the player's face.
## warned: such a blow on the floor's warnings (a flask's circle round the player, a flagellant's run through it), without numbers too. mix_<0 to 3>: a pack
## round the player, every one of them struck at once for another amount, so numbers go up and down in one picture; which number is whose is in the words.
## --shot-name=<new | old | cave>_<warned | mix>: one line is closed after 90 s.
## Pictures: OUT/<new | old | cave>_<scene>_<none | was | now>_<ms after the blow>.png; "was": each number over his head, as before.

const CELL: Vector2i = Vector2i(60, 74)
const MIXES: Array[Array] = [
	[[&"knife", 0, 20, 21], [&"knife", 34, 4, 14], [&"flagellant", -34, 10, 30], [&"knife", 4, -26, 9]],
	[[&"knife", -8, 18, 14], [&"flagellant", 10, 30, 21], [&"knife", 42, -8, 9], [&"knife", -40, -4, 30]],
	[[&"hound", 0, 16, 9], [&"knife", 26, 20, 30], [&"knife", -28, 18, 21], [&"knife", -6, -30, 14], [&"flagellant", 46, -14, 17]],
	[[&"knife", -4, 22, 21], [&"knife", 5, 9, 14], [&"flagellant", 38, 6, 30], [&"knife", -38, -6, 9]]]
const LEFT: Array[float] = [0.55, 0.8, 0.35, 0.7, 0.9]
const AGES: PackedInt32Array = [130, 420]

var _main: Main
var _name: String = "it"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			_name = arg.get_slice("=", 1)
	var mixed: bool = _name.ends_with("mix")
	_name = _name.get_slice("_", 0)
	var p: Player = _main.player
	Main.ready_kit(p)
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	p.local_input = false
	await _wait(150)
	var data: WorldData = _main.worlds[_main.current_map].data
	if _name != "cave":    # an old map's start is in the altar's light, where the foes burn
		p.teleport(Arena.spawn_feet(CELL) if _name == "new" else p.position + Vector2(-130.0, 260.0))
	print("NUMBERS on ground one walks: %s" % Arena.terrain_can_stand(data, p.sim_position))
	_main.camera.follow()
	await _wait(40)
	if not mixed:
		await _scene("warned", [[&"knife", 0, 20, 21], [&"firebomb", 74, -30, 0], [&"flagellant", -58, 26, 0]], ["none", "was", "now"])
	for i: int in MIXES.size() if mixed else 0:
		await _scene("mix_%d" % i, MIXES[i], ["was", "now"])
	quit()


func _scene(what: String, pack: Array, ways: Array) -> void:
	var a: Arena = _main.arenas[_main.current_map]
	var at: Vector2 = _main.player.sim_position
	a.heretics.clear()
	a.bombs.clear()
	var foes: Array[HereticSim] = []
	var where: Array[Vector2] = []
	for i: int in pack.size():
		var row: Array = pack[i]
		var off: Vector2 = Vector2(float(str(row[1])), float(str(row[2])))
		var h: HereticSim = a.spawn_heretic(at + off, StringName(str(row[0])))
		h.hp = maxi(int(h.max_hp() * LEFT[i]), 1)
		foes.append(h)
		where.append(at + off)
	for t: int in 40:
		for i: int in foes.size():
			var h: HereticSim = foes[i]
			h.pos = where[i]
			h.facing = RigData.Dir.NORTH if where[i].y > at.y else RigData.Dir.SOUTH
			h.state = HereticSim.State.CHASE
			h.cooldown = 600
			if what == "warned" and i > 0:
				h.state = HereticSim.State.ATTACK
				h.attack_at = at + Vector2(0, 14)
				h.attack_dir = (at + Vector2(0, 14) - where[i]).normalized()
				h.state_ticks = int(h.telegraph() * 0.6)
		if what == "warned" and t == 34:
			a._throw_bomb(foes[1], at + Vector2(0, 14))
		_main.player.vitals.reset()
		await physics_frame
	_main.set_physics_process(false)
	_main.player.set_physics_process(false)
	var nodes: Array[Heretic] = []
	for h: HereticSim in foes:
		var node: Heretic = _main.combat_views[_main.current_map].heretics[h.id]
		node.modulate.a = 1.0
		nodes.append(node)
	for i: int in 3:
		await process_frame
	for way: String in ways:
		for i: int in foes.size():
			var row: Array = pack[i]
			var amount: int = int(str(row[3]))
			var under: float = nodes[i].bar_under
			if way == "was":
				nodes[i].bar_under = 0.0
			if way != "none" and amount > 0:
				Feel._live._frame = -1    # as on a new frame (a few effects a frame)
				Feel.foe_hit(nodes[i], foes[i].pos, amount, false, false, Feel.BODY_UP, nodes[i]._number_up())
				print("NUMBERS %s %s %s: %d at %s up=%d" % [_name, what, way, amount, foes[i].pos - at, nodes[i]._number_up()])
			nodes[i].bar_under = under
		var from: int = Time.get_ticks_msec()
		for age: int in AGES:
			while Time.get_ticks_msec() < from + age:
				await process_frame
			await RenderingServer.frame_post_draw
			var seen: Image = root.get_texture().get_image()
			var took: int = Time.get_ticks_msec()
			seen.save_png("%s/%s_%s_%s_%d.png" % [OS.get_environment("OUT"), _name, what, way, age])
			from += Time.get_ticks_msec() - took
			for c: Node in Feel._live.get_children():
				if c is Feel.Number:
					(c as Feel.Number)._born += Time.get_ticks_msec() - took
					(c as Feel.Number)._last += Time.get_ticks_msec() - took
		await create_timer(1.0).timeout
	_main.set_physics_process(true)
	_main.player.set_physics_process(true)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
