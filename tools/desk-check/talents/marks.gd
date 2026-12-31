extends SceneTree
## The root's talent HIDDEN (Talents.marks): an elite root behind the rock near him, without the hat and with it. For list.txt.
## Pictures: OUT/marks_<bare | hat>.png; and it prints where the two stand.
const FROM: int = 4
const TO: int = 11


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	var out: String = OS.get_environment("OUT")
	var blind: bool = DisplayServer.get_name() == "headless" or out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not blind:
		await process_frame
	var main: Main = current_scene
	for i: int in 30 if blind else 260:
		await physics_frame
	var p: Player = main.player
	var a: Arena = main.arenas[main.current_map]
	var spot: Vector2i = _behind(main.current_world().data, Aim.feet_cell(p.sim_position))
	var h: HereticSim = a.spawn_heretic(Vector2(spot * Config.TILE) + Vector2(8, 8), HereticSim.ROOT, true)
	for what: String in ["bare", "hat"] as Array[String]:
		if what == "hat":
			var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0)
			hat.rune = Talents.HIDDEN
			p.inventory.wear(hat)
		for i: int in 30:
			p.vitals.invuln_ticks = 2
			await physics_frame
		print("MARKS %s: he on %s, the elite on %s, shown %s" % [what, Aim.feet_cell(p.sim_position), Aim.feet_cell(h.pos), main.current_world().dust_view.marked])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/marks_%s.png" % [out, what])
	quit()


## A tile of floor that rock stands between, near `at` and on the picture.
static func _behind(d: WorldData, at: Vector2i) -> Vector2i:
	for far: int in range(FROM, TO + 1):
		for y: int in range(-far, far + 1):
			for x: int in range(-far, far + 1):
				var c: Vector2i = at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == far and absi(y) <= FROM + 1 and d.in_bounds(c) and Movement.can_stand(d, Vector2(c * Config.TILE) + Vector2(8, 8)) \
						and not Combat.line_clear(d, Vector2(at * Config.TILE) + Vector2(8, 8), Vector2(c * Config.TILE) + Vector2(8, 8)):
					return c
	print("MARKS no rock between anything near %s" % at)
	return at + Vector2i(FROM, 0)
