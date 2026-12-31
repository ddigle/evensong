extends SceneTree
## What a player does in the turned look (--look=ma), frame by frame: a blow or a cast four ways, the shot as it leaves, a dash, a blow taken in the middle of a
## cast, and the drink. A class with a figure of its own (actors/tall/) shows its own movements, whatever of them its sheet has.
## OUT/<class>_<what>_<way>_<tick>.png
const WAYS: Array[Vector2] = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, 0)]
const NAMES: PackedStringArray = ["e", "s", "w", "se"]  # in the picture
var _main: Main
var _at: Vector2


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null:
		await physics_frame
	_main.first_dodge.knows = true
	_main.camera.lead_on = false
	var p: Player = _main.player
	p.local_input = false
	_at = Arena.spawn_feet(Vector2i(60, 74))
	print("EVENSONG_FILM %s stands %s, tall %s" % [p.class_id(), Arena.terrain_can_stand(p.data, _at), p.character.tall != null])
	p.teleport(_at)
	await _wait(300)
	for i: int in WAYS.size():
		await _acts("use", i, [6, 12, 15, 18, 21, 24, 30, 40], true)
	await _acts("dash", 0, [1, 3, 5, 7, 9, 11], false)
	_step(0, true)
	for t: int in 8:
		await physics_frame
		_step(0, false)
	p.take_hit(1)
	for t: int in 18:
		await physics_frame
		_step(0, false)
		if t in [1, 6, 12]:
			await _shot("struck_e_%02d" % t)
	print("EVENSONG_FILM done")
	quit()


func _acts(what: String, way: int, ticks: Array[int], uses: bool) -> void:
	_main.player.teleport(_at)
	_step(way, false)
	await _wait(60)
	_step(way, uses, not uses)
	for t: int in range(1, ticks[-1] + 1):
		await physics_frame
		_step(way, false)
		if t in ticks:
			await _shot("%s_%s_%02d" % [what, NAMES[way], t])
	await _wait(40)


func _step(way: int, uses: bool, dashes: bool = false) -> void:
	var p: Player = _main.player
	p.tick_controls(Vector2i(WAYS[way]) if dashes else Vector2i.ZERO, p.sim_position + WAYS[way].normalized() * 60.0, true, uses, false, 1.0 / 60.0, dashes)


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _main.player.class_id(), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
