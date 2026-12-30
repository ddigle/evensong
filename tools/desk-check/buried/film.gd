extends SceneTree
## Films the buried room (BuriedRoom) on a wide and on an old dungeon: the ore it lies behind, what the ore sense shows of it, the first blow, the moment it
## falls in (six pictures, some 0.1 s apart), and its floor from inside.
## Pictures: OUT/buried_<64 | 80>_<ore | sensed | first | falls0..5 | open | inside>.png

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run
var _wide: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or not main.is_node_ready():
		await physics_frame
	main.player.local_input = false
	main.put_test_room(CliOptions.parse(PackedStringArray(["--test-room=buried"])))
	var w: GameWorld = main.current_world()
	var d: WorldData = w.data
	_wide = d.size.x
	var site: Rect2i = BuriedRoom.site(d)
	var ore: Vector2i = QuietRooms.of(d.world_seed, d.size, d.map_id).buried_ore
	var feet: Vector2 = main.player.sim_position
	var aim: Vector2i = ore if WorldItems.in_reach(feet, ore) else ore + Vector2i(0, 1)
	if not BuriedRoom.sealed(d) or not WorldItems.in_reach(feet, aim):
		print("FILM no room to be opened from %s" % Aim.feet_cell(feet))
		quit(1)
		return
	await _shot("ore", 90, "room %s behind the ore at %s, from %s" % [site, ore, Aim.feet_cell(feet)])
	main.sense_ore()
	await _shot("sensed", 20, "%d things in the rock" % w.dust_view.buried.size())
	w.dust_view.sense([] as Array[Vector2i])
	w.apply_edits(Mining.strike(d, feet, "paladin", main.player.inventory, aim).edits)
	await _shot("first", 20, "the wall rings: %s" % main.hud._note_texts.has(NamesKo.WALL_RINGS))
	while not BuriedRoom.is_open(d):
		for i: int in 20:
			await physics_frame
		w.apply_edits(Mining.strike(d, feet, "paladin", main.player.inventory, aim).edits)
	for i: int in 6:
		await _shot("falls%d" % i, 1 if i == 0 else 6, "")
	await _shot("open", 120, "%d things lie in it" % d.drops.size())
	main.player.teleport(Arena.spawn_feet(site.position + Vector2i(2, 3)))
	await _shot("inside", 60, "%s" % [d.drops.values().map(func(x: WorldData.Drop) -> StringName: return x.item)])
	quit()


func _shot(what: String, ticks: int, words: String) -> void:
	for i: int in ticks:
		await physics_frame
	print("FILM %d %s: %s" % [_wide, what, words])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/buried_%d_%s.png" % [_out, _wide, what])
