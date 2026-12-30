extends SceneTree
## The shadow a figure's card throws: on itself (it lay there as a net of dots) and on the ground from its feet. Three players side by side in the same standing
## moment, before (card.gdshader's BEHIND at 0, the day's light lifted 1.5 times) and after. In a dungeon a torch is put down between them.
## Pictures: OUT/<list line's --shot-name>_<place>_<before | after>.png
const FOLK: PackedStringArray = ["cleric", "herbalist"]
const ASIDE: Array[float] = [0.0, -28.0, 28.0]
const SPOTS: Dictionary[String, Vector2i] = {"sun": Vector2i(62, 51), "shade_edge": Vector2i(95, 34), "wood": Vector2i(60, 32)}  # of the river village
const WAS_LIFT: float = 1.5
const NOW: String = "const float BEHIND = 0.1;"
var _out: String = OS.get_environment("OUT")
var _main: Main
var _all: Array[Player] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _wait(n: int) -> void:
	for i: int in n:
		await process_frame


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	for i: int in 220:
		await physics_frame
	_main.hud.visible = false
	_all.append(_main.player)
	for c: String in FOLK:
		_all.append(_main.add_ally(c, false))
	var name: String = "shade"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-name="):
			name = arg.get_slice("=", 1)
	var home: Vector2 = _main.player.position
	if _main.current_map != Config.MAP_SURFACE:
		var torch: Vector2i = Vector2i((home / Config.TILE).floor()) + Vector2i(1, 2)
		_main.worlds[_main.current_map].apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, torch, WorldData.PLACEABLE_TORCH))
	await _wait(60)
	for p: Player in _all:
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.smooth_draw = false
	View3D.held = true
	_main.set_physics_process(false)
	Engine.time_scale = 0.0
	if View3D.live.town != null:
		for spot: String in SPOTS:
			await _shoot(Arena.spawn_feet(SPOTS[spot]), "%s_%s" % [name, spot])
	else:
		await _shoot(home + Vector2(0.0, 26.0), name + "_behind_it")
		await _shoot(home + Vector2(0.0, 38.0), name + "_beside_it")
		await _shoot(home + Vector2(0.0, 56.0), name + "_before_it")
	print("SHADE done")
	quit()


func _shoot(at: Vector2, name: String) -> void:
	var view: View3D = View3D.live
	for k: int in _all.size():
		var feet: Vector2 = at + Vector2(ASIDE[k], 0.0)
		_all[k].visible = Arena.terrain_can_stand(_main.worlds[_main.current_map].data, feet)
		_all[k].sim_position = feet
		_all[k].position = feet.round()
		_all[k].character.direction = RigData.Dir.SOUTH
	_main.camera.position = _main.player.position
	var shaders: Array[Shader] = [View3D.shader("res://view3d/card.gdshader")]
	if Cards3D._marks != null:
		shaders.append(Cards3D._marks)
	var codes: PackedStringArray = []
	for s: Shader in shaders:
		codes.append(s.code)
		if not s.code.contains(NOW):
			push_error("card.gdshader has no \"%s\": the two pictures will be the same" % NOW)
	var lift: float = view.lift
	for after: bool in [false, true]:
		for i: int in shaders.size():
			shaders[i].code = codes[i] if after else codes[i].replace(NOW, "const float BEHIND = 0.0;")
		view.lift = lift if after or lift == 1.0 else WAS_LIFT
		await _wait(30)
		await create_timer(0.5, true, false, true).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, name, "after" if after else "before"])
