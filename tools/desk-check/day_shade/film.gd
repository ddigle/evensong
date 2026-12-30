extends SceneTree
## The shadow everybody throws in the sun: the player, another class, a foe, a hound, a deer and a hare side by side, standing still, from the front or
## (--shot-side) from the side; each place with the shadow of the flat card, as it was ("was"), and turned to the sun ("new").
## Pictures: OUT/<--shot-name>_<place>_<was | new>.png
const ROW: Array[StringName] = [&"cleric", &"knife", &"hound", &"deer", &"hare"]
const WAYS: PackedStringArray = ["was", "new"]
const ASIDE: Array[float] = [-30.0, 30.0, 62.0, -66.0, -98.0]
## Of the river village (seed 8): tiles one can stand on.
const SPOTS: Dictionary[String, Vector2i] = {"sun": Vector2i(62, 51), "lane": Vector2i(70, 55), "wood": Vector2i(60, 32), "field": Vector2i(60, 74), "edge": Vector2i(95, 34)}
var _out: String = OS.get_environment("OUT")
var _main: Main
var _name: String = "shade"
var _row: Array[Node2D] = []
var _dir: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	for i: int in 220:
		await physics_frame
	_main.hud.visible = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			_name = arg.get_slice("=", 1)
	var home: Vector2 = _main.player.position
	var arena: Arena = _main.arenas[_main.current_map]
	_row.append(_main.add_ally("cleric", false))
	var seen: Array[Node] = _main.current_world().entities.get_children()
	arena.spawn_heretic(home + Vector2(30, 40), &"knife")
	arena.spawn_heretic(home + Vector2(60, 40), &"hound")
	var herd: Creatures = arena.herd
	if herd != null:
		herd.spawn(&"deer", home + Vector2(-60, 40))
		herd.spawn(&"hare", home + Vector2(-90, 40))
	for i: int in 4:
		await physics_frame
	for n: Node in _main.current_world().entities.get_children():
		if not seen.has(n) and (n is Heretic or n is CreatureView):
			_row.append(n as Node2D)
	for n: Node2D in _row:
		n.modulate.a = 1.0  # it comes in out of the air
	var side: bool = "--shot-side" in OS.get_cmdline_user_args()
	if side:
		for h: HereticSim in arena.heretics:
			h.facing = RigData.Dir.EAST
			for n: Node2D in _row:
				if n is Heretic and (n as Heretic).sim_id == h.id:
					(n as Heretic).show_sim(h)
		for b: CreatureSim in herd.list:
			b.facing = RigData.Dir.EAST
			for n: Node2D in _row:
				if n is CreatureView and (n as CreatureView).sim_id == b.id:
					(n as CreatureView).show_sim(b)
	_dir = RigData.Dir.EAST if side else RigData.Dir.SOUTH
	var all: Array[Node2D] = [_main.player]
	all.append_array(_row)
	for n: Node2D in all:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	_main.player.smooth_draw = false
	View3D.held = true
	_main.set_physics_process(false)
	Engine.time_scale = 0.0
	if View3D.live.town != null:
		for spot: String in SPOTS:
			await _shoot(Arena.spawn_feet(SPOTS[spot]), spot)
	else:
		await _shoot(home + Vector2(0.0, 30.0), "home")
	print("SHADE done")
	quit()


func _shoot(at: Vector2, place: String) -> void:
	_put(_main.player, at)
	for k: int in _row.size():
		var feet: Vector2 = at + Vector2(ASIDE[k], 0.0)
		_row[k].visible = Arena.terrain_can_stand(_main.worlds[_main.current_map].data, feet)
		_put(_row[k], feet)
	if not Arena.terrain_can_stand(_main.worlds[_main.current_map].data, at):
		print("NO STANDING at ", place)
	_main.camera.position = at
	var cards: Cards3D = View3D.live.cards
	for way: String in WAYS:
		for i: int in 30:
			for c: Cards3D.Card in cards._alive:
				if c.mesh != null and c.walks != null:
					c.mesh.set_instance_shader_parameter(&"turns", c.turns if way == "new" else Vector2.ZERO)
			await process_frame
		await create_timer(0.4, true, false, true).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [_out, _name, place, way])


func _put(n: Node2D, feet: Vector2) -> void:
	if n is Player:
		(n as Player).sim_position = feet
		(n as Player).character.direction = _dir
	n.position = feet.round()
