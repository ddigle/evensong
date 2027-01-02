extends SceneTree
## The last second of the blessing and of the healing mist on the open grass south of the river village: before it, half gone, its last ticks (OurRings3D.GOES).
## OUT/<day | night>_<blessing | mist>_<ticks left>.png
const GRASS: Vector2i = Vector2i(60, 74)  # seed 8
const LEFT: PackedInt32Array = [75, 30, 4]
const ZONES: Dictionary[StringName, StringName] = {&"blessing": Skills.BLESSING, &"mist": Skills.HEALING_MIST}
var _main: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or _main.folk == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	await _wait(200)
	_main.hud.canvas.visible = false
	p.local_input = false
	p.teleport(Arena.spawn_feet(GRASS))
	_main.camera.follow()
	await _wait(60)
	var a: Arena = _main.arena_here()
	for what: StringName in ZONES:
		var id: StringName = ZONES[what]
		var long: int = Skills.num_i(id, "duration_ticks")
		var z: Arena.Zone = a.add_zone(Arena.ZoneKind.BLESSING if what == &"blessing" else Arena.ZoneKind.MIST, p.sim_position, Skills.num_f(id, "radius_px"), long,
			Skills.num_i(id, "interval_ticks"), Skills.num_i(id, "heal_hp"), p.get_instance_id())
		for left: int in LEFT:
			while not z.done and z.duration - z.age > left:
				await physics_frame
			await RenderingServer.frame_post_draw
			print("EVENSONG_FILM %s left=%d" % [what, z.duration - z.age])
			root.get_texture().get_image().get_region(Rect2i(480, 220, 960, 640)).save_png("%s/%s_%s_%02d.png" % [OS.get_environment("OUT"), CliOptions.current().time_pin,
				what, left])
		await _wait(30)
	print("EVENSONG_FILM done")
	quit()


func _wait(n: int) -> void:
	for i: int in n:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame
