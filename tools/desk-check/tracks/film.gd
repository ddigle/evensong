extends SceneTree
## Films a rare creature's tracks (TracksView) as the player comes on them in the morning. For list.txt:
##   script|film.gd|--map=new --seed=8 --class=archer --test-tracks=silver_stag
## (without --map=new a world of the menu's). Pictures: OUT/tracks_<map>_<kind>.png


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or main.world == null or main.world.data == null:
		await physics_frame
	var map: String = "new" if OS.get_cmdline_user_args().has("--map=new") else "old"
	var kind: StringName = CliOptions.current().test_tracks_of
	for i: int in 90:
		await physics_frame
	print("FILM %s %s: %d prints of %s" % [map, kind, main.world.tracks.prints.size() if main.world.tracks != null else 0, main.world.tracks.kind if main.world.tracks != null else &"none"])
	if not blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/tracks_%s_%s.png" % [out, map, kind])
	quit()
