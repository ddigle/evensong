extends SceneTree
## The start menu: its first screen, and what lies behind the others. For list.txt:
##   script|film.gd|--title --map=new
## Pictures: OUT/title_<river or night>_<0, 1>.png.


func _initialize() -> void:
	change_scene_to_file("res://scenes/title.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	if DisplayServer.get_name() == "headless" or out.is_empty():
		await _wait(30)
		quit()
		return
	await _wait(150)
	var back: TitleBack = root.find_children("TitleBack", "", true, false)[0]
	var name: String = back.picture.resource_path.get_file().get_basename()
	for n: int in 2:
		back.show_for(n == 0)
		await _wait(60)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/title_%s_%d.png" % [out, name, n])
	quit()


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
