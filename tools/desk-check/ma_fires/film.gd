extends SceneTree
## What burns on the solids of the look "ma" and what floats there: fireflies, dust off the ground, ash. OUT/<day | night>_<field | dust | fires>_<n>.png
const FIELD: Vector2i = Vector2i(60, 74)

var _main: Main = null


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
	p.teleport(Arena.spawn_feet(FIELD))
	print("EVENSONG_FILM field stands %s" % Arena.terrain_can_stand(_main.world.data, Arena.spawn_feet(FIELD)))
	await _wait(240)
	for i: int in 4:
		await _shot("field_%d" % i)
		await _wait(16)
	var view: View3D = View3D.live
	view.debris.burst(p.position + Vector2(26.0, -10.0), 0, Color.WHITE, true)
	view.debris.ash(p.position + Vector2(-20.0, 16.0))
	for i: int in 6:
		await _shot("dust_%d" % i)
		await _wait(6)
	var data: WorldData = _main.world.data
	var w: GameWorld = _main.current_world()
	for one: Array in [[Rect2i(FIELD + Vector2i(-5, -3), Config.SHRINE_FOOTPRINT), WorldData.PLACEABLE_SHRINE], [Rect2i(FIELD + Vector2i(1, -5), Config.RELIC_BENCH_FOOTPRINT), WorldData.PLACEABLE_RELIC],
			[Rect2i(FIELD + Vector2i(-1, -3), Vector2i.ONE), WorldData.PLACEABLE_TORCH]]:
		var on: Rect2i = one[0]
		var kind: int = one[1]
		data.put_placeable(on, kind)
		for x: int in on.size.x:
			for y: int in on.size.y:
				w.fixtures.update_cell(on.position + Vector2i(x, y))
	var pot: EveningPot = EveningPot.new()
	pot.show(true, w.entities, data)
	if pot.view != null:
		pot.view.position = Arena.spawn_feet(FIELD + Vector2i(2, 1))
	await _wait(40)
	for i: int in 3:
		await _shot("fires_%d" % i)
		await _wait(9)
	print("EVENSONG_FILM done")
	quit()


func _shot(called: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), CliOptions.current().time_pin, called])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
