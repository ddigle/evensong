extends SceneTree
## The collection with the choice of key 3's skill under it, and the pointer on each of its benefits' lines in turn, then on a skill's row.
## OUT/<what>.png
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
	_main.player.local_input = false
	await _wait(400)
	_main.toggle_collection()
	await _wait(10)
	await _shot("open")
	var view: Vector2i = _main.hud.view_size()
	for j: int in CollectionPanel.BENEFIT_LINES:
		_main.hud.collection.point_at(Rect2(CollectionPanel.benefit_rect(j, view)).get_center())
		await _wait(6)
		print("EVENSONG_FILM line %d %s" % [j, _main.hud.card_now().title])
		await _shot("line%d" % j)
	_main.hud.collection.point_at(Vector2.ZERO)
	_main.hud.choice.hovered = _main.hud.choice.ids[1]
	await _wait(6)
	print("EVENSONG_FILM skill %s" % _main.hud.card_now().title)
	await _shot("skill")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), name])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
