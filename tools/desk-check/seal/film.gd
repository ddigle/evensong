extends SceneTree
## Films a paladin's purification beside a small shrine (Purify.channel_reach): the shrine standing (no ring before F), broken (the ring he would cleanse, F's
## words), half way through, and the ground as it goes clean (four pictures, 0.2 s apart).
## Pictures: OUT/seal_<stands | broken | half | done0..3 | after>.png

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or OS.get_environment("OUT").is_empty()  # then only the course is run


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or View3D.live == null and not _blind:
		await process_frame
	var main: Main = current_scene
	while main.player == null or not main.is_node_ready():
		await physics_frame
	var p: Player = main.player
	p.local_input = false
	var d: WorldData = main.world.data
	var at: Vector2i = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)[0].position
	var feet: Vector2i = _place(d, p, at)
	p.teleport(Arena.spawn_feet(feet))
	await _shot(main, "stands", 90)
	var falls: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	main.world.apply_edit(falls)
	main._log_edit(falls)
	await _shot(main, "broken", 60)
	p.local_input = true  # nobody at the keys: he stands
	p.request_channel()
	await _shot(main, "half", Config.PURIFY_CHANNEL_TICKS / 2)
	if p.channel_tick == 0:
		print("FILM no channel: %s" % p.channel_wait(Vector2i.ZERO))
		quit(1)
		return
	while p.channel_tick > 0:
		await physics_frame
	for i: int in 4:
		await _shot(main, "done%d" % i, 1 if i == 0 else 12)
	await _shot(main, "after", 120)
	quit()


## The tile near the shrine at `at` where F purifies the most.
func _place(d: WorldData, p: Player, at: Vector2i) -> Vector2i:
	var best: Vector2i = at + Vector2i(0, 1)
	var most: int = -1
	for y: int in range(-3, 4):
		for x: int in range(-3, 4):
			var c: Vector2i = at + Vector2i(x, y)
			var n: int = Purify.corrupted_in(d, Purify.channel_area(c, Config.PURIFY_SEAL_RADIUS_TILES)).size()
			if n > most and Movement.can_stand(d, Arena.spawn_feet(c)) and Purify.channel_refusal(d, p.class_id(), Arena.spawn_feet(c)).is_empty() \
					and WorldItems.gatherable_at(d, c + Vector2i(0, 1)).is_empty():
				most = n
				best = c
	return best


func _shot(main: Main, what: String, ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
	var rings: Array[PurifyView.Channel] = main.world.purify_view.channels
	print("FILM %s: F %s, ring %s, %d tiles corrupted" % [what, main.prompt_for(main.player), rings[0].reach if not rings.is_empty() else "none",
		Purify.corrupted_count(main.world.data)])
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/seal_%s.png" % [_out, what])
