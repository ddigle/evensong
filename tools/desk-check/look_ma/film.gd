extends SceneTree
## --look=ma, and the look as it is without it: the village's altar from both sides, a field, foes about him, and the dungeon: the stairs, open floor, a wall
## at his side, and behind a pillar. OUT/<ma|was>_<what>.png
var _main: Main
var _as: String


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
	_main.player.local_input = false
	_as = "ma" if "--look=ma" in OS.get_cmdline_user_args() else "was"
	await _wait(200)
	for c: Vector2i in [Vector2i(62, 51), Vector2i(60, 44), Vector2i(60, 74), Vector2i(70, 40)] as Array[Vector2i]:
		await _at("v%d_%d" % [c.x, c.y], c)
	var a: Arena = _main.arena_here()
	_main.player.teleport(Arena.spawn_feet(Vector2i(60, 74)))
	await _wait(20)
	for off: Vector2 in [Vector2(36, 0), Vector2(0, 34), Vector2(-30, -26)] as Array[Vector2]:
		a.spawn_heretic(_main.player.sim_position + off)
	await _wait(40)
	await _shot("foes")
	a.heretics.clear()
	_main.travel(Config.MAP_DUNGEON)
	await _wait(120)
	await _shot("d_stairs")
	await _at("d_open", Vector2i(53, 45))
	await _at("d_wall", Vector2i(48, 42))
	var stone: Vector2i = _alone(_main.arena_here().data)
	print("EVENSONG_FILM a pillar at %s" % stone)
	if stone.x >= 0:
		await _at("d_pillar", stone + (Vector2i(-1, -1) if _as == "ma" else Vector2i(0, -1)))
	print("EVENSONG_FILM done")
	quit()


## A blocked cell with open floor all round it; (-1, -1): none.
func _alone(data: WorldData) -> Vector2i:
	for y: int in range(2, data.size.y - 2):
		for x: int in range(2, data.size.x - 2):
			var blocked: int = 0
			for d: int in 9:
				blocked += int(Movement.is_blocked(data, Vector2i(x + d % 3 - 1, y + d / 3 - 1)))
			if blocked == 1 and Movement.is_blocked(data, Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## Stands him on cell `c` of the map he is on, if anybody can.
func _at(what: String, c: Vector2i) -> void:
	if not Arena.terrain_can_stand(_main.arena_here().data, Arena.spawn_feet(c)):
		print("EVENSONG_FILM cannot stand at %s" % c)
		return
	_main.player.teleport(Arena.spawn_feet(c))
	await _wait(50)
	await _shot(what)


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("OUT"), _as, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
