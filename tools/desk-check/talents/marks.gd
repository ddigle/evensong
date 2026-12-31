extends SceneTree
## The root's talent HIDDEN (Talents.marks, ShotMarks): without the hat and with it, elites on two sides out of the picture, and a root under the ground in it. For
## list.txt. Pictures: OUT/marks_<bare | hat>.png; and it prints where they are.
const NEAR: int = 4
## So far off, out of the picture and still told of (tiles).
const FAR: Vector2i = Vector2i(17, 22)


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
	var d: WorldData = main.current_world().data
	var me: Vector2i = Aim.feet_cell(p.sim_position)
	var them: Array[HereticSim] = []
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN] as Array[Vector2i]:
		var at: Vector2i = _floor(d, me, FAR.x, FAR.y, side)
		if at != Vector2i.MAX:
			them.append(a.spawn_heretic(Vector2(at * Config.TILE) + Vector2(8, 8), [HereticSim.HOUND, HereticSim.BLOATED, HereticSim.ROOT][them.size()], true))
	var under: Vector2i = _floor(d, me, NEAR, NEAR + 3, Vector2i.RIGHT)
	var low: HereticSim = a.spawn_heretic(Vector2((under if under != Vector2i.MAX else me + Vector2i.DOWN * 2) * Config.TILE) + Vector2(8, 8), HereticSim.ROOT, true)
	low.trick = true
	var spots: PackedVector2Array = []
	for h: HereticSim in them + ([low] as Array[HereticSim]):
		spots.append(h.pos)
	for what: String in ["bare", "hat"] as Array[String]:
		var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0)
		hat.rune = Talents.HIDDEN if what == "hat" else Talents.NONE
		p.inventory.wear(hat)
		for i: int in 40:
			p.vitals.invuln_ticks = 2
			for n: int in them.size():
				them[n].pos = spots[n]
			low.sink_in = 100
			await physics_frame
		print("MARKS %s: he on %s, elites on %s, the root on %s; told of %d, stars on the floor %s" % [what, me, them.map(func(h: HereticSim) -> Vector2i: return Aim.feet_cell(h.pos)),
			Aim.feet_cell(low.pos), main.hud.shot_marks.elites.size(), main.current_world().dust_view.marked])
		if not blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/marks_%s.png" % [out, what])
	quit()


## A tile of floor `from` to `to` tiles off `me`, on side `side` of him (Vector2i.MAX: none).
static func _floor(d: WorldData, me: Vector2i, from: int, to: int, side: Vector2i) -> Vector2i:
	for far: int in range(from, to + 1):
		for aside: int in range(far + 1):
			for s: int in [1, -1] as Array[int]:
				var c: Vector2i = me + side * far + Vector2i(side.y, side.x) * aside * s
				if d.in_bounds(c) and Vector2(c - me).length() <= to and Movement.can_stand(d, Vector2(c * Config.TILE) + Vector2(8, 8)):
					return c
	return Vector2i.MAX
