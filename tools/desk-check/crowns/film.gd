extends SceneTree
## The crowns: in the field, at the village's north edge beside its own trees, by dusk and night, one felled, one burnt. In the old village's world: outside its gate, the same.
var _out: String = OS.get_environment("OUT")
var m: Main


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])


func _hour(phase: int, more: int) -> void:
	for t: int in range(0, DayClock.cycle(), 20):
		if DayClock.phase_at(t) == phase:
			m.day_clock.set_ticks(t + more)
			return


func _tree_near(c: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for y: int in range(c.y - 14, c.y + 15):
		for x: int in range(c.x - 14, c.x + 15):
			var at: Vector2i = Vector2i(x, y)
			if m.world.data.in_bounds(at) and m.world.data.get_value(WorldData.Layer.PLACEABLE, at) == WorldData.PLACEABLE_TREE and (best.x < 0 or Vector2(at - c).length() < Vector2(best - c).length()):
				best = at
	return best


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	m = current_scene as Main
	await _wait(200)
	m.hud.visible = false
	var river: bool = Village.kind_of(m.world.data) == Village.Kind.RIVER
	var village: Rect2i = Village.rect(m.world.data)
	print("FILM village ", village, " river ", river)
	var spots: Dictionary[String, Vector2i] = {}
	if river:
		spots = {"north": Vector2i(79, 22), "edge": Vector2i(65, 27), "in": Vector2i(65, 30)}
	else:
		spots = {"gate": Vector2i(village.get_center().x, village.end.y + 3), "south": Vector2i(village.get_center().x, village.end.y + 9), "west": Vector2i(village.position.x - 4, village.get_center().y), "square": village.get_center() + Vector2i(0, 5)}
	var away: Vector2i = _tree_near(Vector2i(village.end.x + 22, village.get_center().y))
	spots["field"] = away + Vector2i(3, 1)
	for p: String in ["day", "dusk", "night"]:
		if p == "dusk":
			_hour(DayClock.Phase.DUSK, 600)
		elif p == "night":
			_hour(DayClock.Phase.NIGHT, 900)
		for n: String in spots:
			m.player.teleport(Arena.spawn_feet(spots[n]))
			m.camera.follow()
			await _wait(90)
			await _shot("%s_%s" % [n, p])
	_hour(DayClock.Phase.DAY, 1200)
	m.player.teleport(Arena.spawn_feet(away + Vector2i(1, 1)))
	m.camera.follow()
	await _wait(120)
	await _shot("behind")
	m.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, away, WorldData.PLACEABLE_STUMP))
	for i: int in 10:
		await _wait(12)
		await _shot("fell_%d" % i)
	await _wait(60)
	var next: Vector2i = _tree_near(away)
	m.player.teleport(Arena.spawn_feet(next + Vector2i(2, 1)))
	m.camera.follow()
	await _wait(120)
	await _shot("fire_was")
	m.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, next, WorldData.PLACEABLE_BURNT))
	for i: int in 5:
		await _wait(14)
		await _shot("fire_%d" % i)
	quit()
