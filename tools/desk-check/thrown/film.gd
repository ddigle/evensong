extends SceneTree
## --look=ma: what a tall figure throws leaves the hand he throws with (CombatView.thrown_aside), eight ways: the herbalist a potion, another a torch.
## For list.txt. Pictures: OUT/<class>_<way>_<0 | 2 | 6>.png, so many ticks after it left the hand: at 0 it is at his hand, at 6 on its way.
## The lines "FILM ..." say how far it is drawn off the rules' line (px in the picture; "bad" where a tall figure's is not off it as it leaves).
const NAMES: PackedStringArray = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]  # in the picture
const TALL: String = "res://tests/test_tall.gd"  # an exported game has no tests
const AGES: Array[int] = [0, 2, 6]
var _main: Main
var _at: Vector2
var _blind: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_blind = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if View3D.live == null:
		_main.add_child(View3D.new(_main))
	while View3D.live == null or _main.folk == null:
		await process_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	if TallSheet.of(p.class_id()) == null and ResourceLoader.exists(TALL):
		var plain: TallSheet = (load(TALL) as GDScript).call("whole")
		TallSheet._known[p.class_id()] = plain
		print("FILM no figure of its own: a plain one")
	_at = Arena.spawn_feet(Vector2i(60, 78))
	p.teleport(_at)
	var potion: bool = p.class_id() == "herbalist"
	p.inventory.slots[0] = ItemStack.new(&"potion_poison" if potion else TorchThrow.TORCH, 30, ItemDB.Grade.COMMON if potion else ItemDB.Grade.NONE)
	p.inventory.select(0)
	await _wait(240)
	print("FILM %s tall %s" % [p.class_id(), p.character.tall != null])
	for way: int in 8:
		await _throw(way, potion)
	print("FILM done")
	quit()


func _throw(way: int, potion: bool) -> void:
	var p: Player = _main.player
	p.teleport(_at)
	var to: Vector2 = p.sim_position + MapCam.now.on_map(Vector2.from_angle(way * PI / 4.0)) * 80.0
	for t: int in 30:
		p.tick_controls(Vector2i.ZERO, to, true, false, false, 1.0 / 60.0)
		await physics_frame
	p.throws_far = not potion  # Shift is down (TorchThrow.wanted)
	p.tick_controls(Vector2i.ZERO, to, true, not potion, false, 1.0 / 60.0, false, false, false, Skills.Slot.IDENTITY if potion else -1)
	await physics_frame
	p.throws_far = false
	var age: int = -1
	for t: int in 90:
		p.tick_controls(Vector2i.ZERO, to, true, false, false, 1.0 / 60.0)
		await physics_frame
		var it: Sprite2D = _flying(potion)
		if it == null:
			if age >= 0:
				break
			continue
		age += 1
		if age in AGES:
			var off: Vector2 = _off(it, potion)
			var bad: bool = age == 0 and p.character.tall != null and off.length() < 3.0
			print("FILM %s: %d ticks on, %s off its line%s" % [NAMES[way], age, off, " bad" if bad else ""])
			await _shot("%s_%d" % [NAMES[way], age])
	if age < 0:
		print("FILM %s: bad, nothing was thrown" % NAMES[way])
	await _wait(20)


func _flying(potion: bool) -> Sprite2D:
	if potion:
		for n: Node2D in _main.combat_views[_main.current_map].flasks.values():
			return n.get_node(^"Sprite")
		return null
	return _main.torch_out.node.get_node(^"Sprite") as Sprite2D if _main.torch_out != null else null


func _off(it: Sprite2D, potion: bool) -> Vector2:
	if potion:
		for f: Arena.Flask in _main.arena_here().flasks:
			return it.position - Vector2(CombatView.flask_offset(f.progress()))
		return Vector2.ZERO
	var t: float = _main.torch_out.progress()
	return it.position + Vector2(0.0, roundf(lerpf(Config.SHOT_DRAW_LIFT_PX, it.texture.get_height() / 2.0, t) + Config.THROW_ARC_PX * sin(t * PI)))


func _shot(what: String) -> void:
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
