extends SceneTree
## The sparrows in a tree (TreeBirds, Wild3D): they sit in one of the day's trees, a real blow of his axe sends them off, they fly over, are down by what they lead to
## (as he comes after them), and scatter as he is there. OUT/<nr>_<what>.png.
var _main: Main
var _nr: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	while _main.world == null or _main.world.data == null or View3D.live == null or View3D.live.wild == null:
		await physics_frame
	var p: Player = _main.player
	var d: WorldData = _main.world.data
	var there: Dictionary[Vector2i, Vector2i] = TreeBirds.there(d, d.progress.day)
	var trees: Array[Vector2i] = there.keys()
	trees = trees.filter(func(c: Vector2i) -> bool: return Arena.terrain_can_stand(d, Arena.spawn_feet(c + Vector2i.DOWN)))
	trees.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (there[a] - a).length_squared() < (there[b] - b).length_squared())
	print("EVENSONG_FILM trees %s" % [there])
	var tree: Vector2i = trees[0]
	p.inventory.add(Forest.AXE, 1)
	p.teleport(Arena.spawn_feet(tree + Vector2i(1, 4)))
	await _wait(500)  # the word of the morning goes
	await _shot("sit")
	p.teleport(Arena.spawn_feet(tree + Vector2i.DOWN))
	for i: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and s.id == Forest.AXE:
			p.inventory.select(i)
	p.test_aim = Vector2(0.0, -16.0)
	await _wait(60)
	await _shot("beside")
	Input.action_press(&"use_item")
	await _wait(4)
	Input.action_release(&"use_item")
	var n: int = 0
	while View3D.live.wild._trees.get(tree + Wild3D.TREE_KEY, TreeBirds.NOWHERE) == TreeBirds.NOWHERE and n < 120:
		n += 1
		await physics_frame
	print("EVENSONG_FILM off after %d ticks to %s" % [n, there[tree]])
	for i: int in 7:
		await _shot("off", 6 if i < 4 else 24)
	var by: Vector2 = Arena.spawn_feet(there[tree])
	p.teleport(Arena.spawn_feet(there[tree] + (Vector2i(5, 2) if tree.x < there[tree].x else Vector2i(-5, 2))))
	await _wait(150)
	await _shot("there")
	for i: int in 4:
		p.teleport(p.sim_position.move_toward(by, 14.0))
		await _shot("scatter", 7)
	print("EVENSONG_FILM done")
	quit()


func _shot(what: String, ticks: int = 8) -> void:
	await _wait(ticks)
	await RenderingServer.frame_post_draw
	_nr += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [OS.get_environment("OUT"), _nr, what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
