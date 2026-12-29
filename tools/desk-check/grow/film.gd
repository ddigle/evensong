extends SceneTree
## Films a field that is sown, grows and ripens (Grows3D): the village's garden, the local player beside it. For list.txt:
##   script|film.gd|--map=new --seed=8 --time=9000 --test-no-spawns --test-no-creatures --weather=clear
## Pictures: OUT/grow_<day|dusk|night|dawn>_w<--weather>_<sown|grown|ripe>_<ticks since>.png, and beside it _x4.png: the garden alone, four times as large.
## Then every tile round him that takes a crop ripens in one tick: grow_..._all_<ticks since>.png, and OUT/grow_..._all.txt says how many there were, how
## long the edits took and the longest frames after them and before (ms).
## Without a window only the course is run: there is no View3D, so nothing of Grows3D runs or is measured (tests/test_view3d.gd _check_grows does).
const AGES: PackedInt32Array = [-1, 4, 10, 16, 24, 34, 46, 62]
const PLACE: Vector2i = Vector2i(480, 270)
const WIDE: Vector2i = Vector2i(14, 9)

var _veg: int = WorldData.Layer.VEGETATION


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	var d: WorldData = main.world.data
	main.player.local_input = false
	var plots: Array[Vector2i] = []
	for off: Vector2i in Village.layout(Village.kind_of(d)).soil:
		plots.append(off + Village.origin_for(d.size, Village.kind_of(d)))
	var low: Vector2i = plots[0]
	var high: Vector2i = plots[0]
	for c: Vector2i in plots:
		low = Vector2i(mini(low.x, c.x), mini(low.y, c.y))
		high = Vector2i(maxi(high.x, c.x), maxi(high.y, c.y))
		main.world.apply_edit(EditLog.WorldEdit.new(_veg, c, 0))
	main.player.teleport(Arena.spawn_feet(Vector2i((low.x + high.x) / 2, high.y + 1)))
	main.camera.follow()
	for i: int in 90:
		await physics_frame
	var name: String = "grow_%s_w%d" % [DayClock.PHASE_NAMES[main.day_clock.phase()], main.weather().kind()]
	var middle: Vector2 = Vector2(low + high + Vector2i.ONE) / 2.0 * Config.TILE
	for part: Array in [["sown", 0], ["grown", 2], ["ripe", Farming.RIPE_STAGE]] as Array[Array]:
		var stage: int = part[1]
		if stage > 0:
			_all(main, plots, stage - 1)
			for i: int in 70:
				await physics_frame
		await _film(main, "%s_%s" % [name, part[0]], plots, stage, blind, out, middle)
	# a field as wide as the window
	var here: Vector2i = Aim.feet_cell(main.player.sim_position)
	plots.clear()
	for y: int in range(-WIDE.y, WIDE.y + 1):
		for x: int in range(-WIDE.x, WIDE.x + 1):
			var c: Vector2i = here + Vector2i(x, y)
			if d.in_bounds(c) and not Movement.is_blocked(d, c):
				plots.append(c)
	_all(main, plots, Farming.RIPE_STAGE - 1)
	for i: int in 90:
		await physics_frame
	var before: float = await _longest(40)
	var from: int = Time.get_ticks_usec()
	_all(main, plots, Farming.RIPE_STAGE)
	var took: float = (Time.get_ticks_usec() - from) / 1000.0
	var line: String = "FILM %s_all plots=%d edits=%.1fms longest frame=%.1fms (before %.1fms)" % [name, plots.size(), took, await _longest(75), before]
	print(line)
	if not blind:
		var log_to: FileAccess = FileAccess.open("%s/%s_all.txt" % [out, name], FileAccess.WRITE)
		log_to.store_line(line)
		log_to.close()
		_all(main, plots, Farming.RIPE_STAGE - 1)
		for i: int in 60:
			await physics_frame
		await _film(main, name + "_all", plots, Farming.RIPE_STAGE, blind, out, middle)
	quit()


func _all(main: Main, plots: Array[Vector2i], stage: int) -> void:
	for c: Vector2i in plots:
		main.world.apply_edit(EditLog.WorldEdit.new(_veg, c, Farming.Field.new(Farming.KIND_HEALING, stage).value()))


## The longest of the next `n` frames (ms).
func _longest(n: int) -> float:
	var most: int = 0
	var last: int = Time.get_ticks_usec()
	for i: int in n:
		await process_frame
		most = maxi(most, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
	return most / 1000.0


func _film(main: Main, name: String, plots: Array[Vector2i], stage: int, blind: bool, out: String, middle: Vector2) -> void:
	var shots: Dictionary[String, Image] = {}
	var age: int = -1
	for at: int in AGES:
		while age < at:
			if age == -1:
				_all(main, plots, stage)
			await physics_frame
			age += 1
		if blind:
			continue
		await RenderingServer.frame_post_draw
		var one: String = "%s_%02d" % [name, at]
		shots[one] = root.get_texture().get_image()
		var view: View3D = View3D.live
		var on: Vector2 = view.cam.unproject_position(view.ground.at(middle))
		on *= Vector2(shots[one].get_size()) / root.get_visible_rect().size  # the camera speaks of the game's px, the picture has the window's
		var part: Rect2i = Rect2i(Vector2i(on) - PLACE / 2, PLACE).intersection(Rect2i(Vector2i.ZERO, shots[one].get_size()))
		if part.has_area() and not name.ends_with("_all"):
			var near: Image = shots[one].get_region(part)
			near.resize(part.size.x * 4, part.size.y * 4, Image.INTERPOLATE_NEAREST)
			shots[one + "_x4"] = near
	print("FILM %s of %d" % [name, plots.size()])
	for one: String in shots:
		shots[one].save_png("%s/%s.png" % [out, one])
