extends SceneTree
## Where the turned look (--look=ma) could lose him in a wide dungeon: behind and beside the arch of the stairs (it opens about him), in the rooms' corners that
## are nearest to the camera (the rock past them is low), behind a pillar. Seeds 28 and 46 have a floor behind the arch. The build needs the dungeon's own
## pictures (art/deep). OUT/<seed>_<what>.png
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
	_main.camera.lead_on = false
	_main.player.local_input = false
	await _wait(120)
	_main.travel(Config.MAP_DUNGEON)
	await _wait(150)
	var v: View3D = View3D.live
	print("EVENSONG_FILM delve %s arch %s" % [v.delve != null, v.delve.behind_arch() if v.delve != null else "-"])
	var s: String = "s"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			s += arg.get_slice("=", 1)
	await _shot("%s_stairs" % s)
	if v.delve == null:
		quit()
		return
	var plan: DeepPlan = v.delve.plan
	if v.delve.behind_arch().has_area():
		for c: Vector2i in [Vector2i(-2, -3), Vector2i(-3, -2), Vector2i(0, -3), Vector2i(-2, -5)] as Array[Vector2i]:
			_lay(plan.stairs.position + c)
		var mid: Vector2i = plan.stairs.position + Vector2i(plan.stairs.size.x / 2, -4)
		for d: Vector2i in [Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-2, 0), Vector2i(0, 0), Vector2i(1, 1), Vector2i(-2, 1)] as Array[Vector2i]:
			await _at("%s_arch%d%d" % [s, d.x + 2, d.y], mid + d)
	if not plan.pillars.is_empty():
		await _at("%s_pillar" % s, plan.pillars[0] + Vector2i(-1, -1))
	for i: int in mini(plan.rooms.size(), 4):
		if i != plan.boss_room:
			await _at("%s_corner%d" % [s, i], plan.rooms[i].end - Vector2i(2, 2))
	var room: Rect2i = plan.rooms[plan.boss_room] if plan.boss_room >= 0 else plan.rooms[0]
	await _at("%s_se" % s, room.end - Vector2i(2, 2))
	await _at("%s_s" % s, Vector2i(room.get_center().x, room.end.y - 1))
	await _at("%s_e" % s, Vector2i(room.end.x - 1, room.get_center().y))
	await _at("%s_mid" % s, room.get_center() + Vector2i(1, 2))
	print("EVENSONG_FILM done")
	quit()


## A thing on the ground behind the arch: it has a window there too.
func _lay(c: Vector2i) -> void:
	var data: WorldData = _main.arena_here().data
	if not Arena.terrain_can_stand(data, Arena.spawn_feet(c)):
		return
	var d: WorldData.Drop = WorldData.Drop.new(data.new_drop_id(), &"log", 3, 0, c * Config.TILE + Vector2i.ONE * (Config.TILE / 2))
	_main.current_world().apply_edit(EditLog.WorldEdit.drop_put(d))
	print("EVENSONG_FILM laid at %s" % c)


func _at(what: String, c: Vector2i) -> void:
	for step: int in 5:
		var at: Vector2i = c - Vector2i(step % 2, step / 2)
		if Arena.terrain_can_stand(_main.arena_here().data, Arena.spawn_feet(at)):
			_main.player.teleport(Arena.spawn_feet(at))
			await _wait(45)
			await _shot(what)
			return
	print("EVENSONG_FILM cannot stand at %s %s" % [what, c])


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), what])


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
