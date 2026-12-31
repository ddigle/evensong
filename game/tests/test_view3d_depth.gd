extends "res://tests/base_test.gd"
## The camera of the map that is drawn (MapCam): as it was on every map there is, and what the 3D view, the mouse and a session's guests do on a map
## whose tiles are as deep as they are wide (1.0), looked at from the same angle and with a new map's camera (R112). The oak village is given those here.
## Headless draws nothing: how it looks is for a window.

const DEEP: float = 1.0
const LOWER: float = 1.2  # units
const FIRE_GAP: float = 0.2  # units, from a fire's foot to the nearest corner of its lamp or candle


func run() -> Array[String]:
	_check_as_it_was()
	_check_ground()
	_check_guests()
	Village.new_kind = Village.Kind.OAK
	await _check_game(deep())
	await _check_game(MapCam.LAND)
	Village.layout(Village.Kind.OAK).cam = MapCam.OLD
	Village.new_kind = Village.Kind.NONE
	Village.test_layout(null)
	MapCam.use(MapCam.OLD)
	return failures


## The old camera over ground as deep as it is wide.
static func deep() -> MapCam:
	var c: MapCam = MapCam.new(MapCam.OLD.tilt, MapCam.OLD.fov, DEEP, MapCam.OLD.rise)
	c.angle = MapCam.OLD.angle
	c.sine = MapCam.OLD.sine
	c.page = c.sine
	c.along = DEEP / tan(c.angle)
	return c


## Numbers, as they were when A was a constant.
func _check_as_it_was() -> void:
	check_eq(Ground3D.A, 0.62, "nothing drawn: the depth all maps had")
	for kind: int in [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR] as Array[int]:
		check_eq(Village.layout(kind).cam, MapCam.OLD, "village %d keeps it" % kind)
	var global: Dictionary = ProjectSettings.get_setting("shader_globals/ground_depth", {})
	check_eq(global.get("value", 0.0), 0.62, "the shaders begin with it")
	var sine: Dictionary = ProjectSettings.get_setting("shader_globals/look_sine", {})
	check(is_equal_approx(Village.real(sine.get("value", 0.0)), 0.62) and MapCam.OLD.sine == 0.62, "and with the camera's sine")
	check(MapCam.OLD.along == MapCam.OLD.rise and absf(MapCam.OLD.along - MapCam.OLD.depth / tan(MapCam.OLD.angle)) < 0.0001 and MapCam.OLD.model() == Vector3.ONE,
		"what stands covers as many px of the ground as it is drawn high")
	check(absf(sin(MapCam.OLD.angle) - MapCam.OLD.sine) < 0.0001 and absf(sin(deg_to_rad(MapCam.OLD.tilt)) - MapCam.OLD.sine) < 0.001, "which it is")
	var g: Ground3D = Ground3D.new()
	check_eq(g.at(Vector2(160.0, 62.0), 16.0), Vector3(10.0, 1.0, 6.25), "px -> 3D")
	check_eq(Ground3D.px_of(Vector3(10.0, 1.0, 6.25)), Vector2(160.0, 62.0), "3D -> px")
	check_eq(Ground3D.per_px(), 1.0, "a px keeps its size")
	var wall: AABB = Walls3D.alone(false).get_aabb()
	check(is_equal_approx(wall.end.z, 32.0 / 0.62 / 16.0), "a wall is 32 px deep (%s)" % wall)
	var flat: Flat3D = Flat3D.new()
	add_node(flat)
	check(not flat.fit(Vector2(480, 270)) and flat.fit(Vector2(800, 450)) and flat.size == Vector2i(1600, 1000), "the flat window (%s)" % flat.size)
	flat.follow(Vector2(1011.0, 803.0), Vector2(1011.0, 803.0))
	check(flat.corner == Vector2(211, 194) and flat.above_corner == flat.corner, "and where it lies (%s)" % flat.corner)


func _check_ground() -> void:
	MapCam.use(deep())
	var g: Ground3D = Ground3D.new()
	check_eq(g.at(Vector2(160.0, 64.0)) - g.at(Vector2(144.0, 48.0)), Vector3(1.0, 0.0, 1.0), "a tile is a unit each way")
	var corner: Vector2 = Vector2(320.0, 480.0)
	Solids3D.heights_into(g, corner, Village.Kind.OAK)
	var off: float = 0.0
	var by_ray: float = 0.0
	var high: float = 0.0
	var hidden: int = 0
	var points: int = 0
	var look: Vector3 = Vector3(0.1, -sin(deg_to_rad(MapCam.OLD.tilt)), -cos(deg_to_rad(MapCam.OLD.tilt))).normalized()
	for y: int in range(-160, int(g.size.y) + 160, 37):
		for x: int in range(-160, int(g.size.x) + 160, 41):
			var p: Vector2 = corner + Vector2(x, y)
			var w: Vector3 = g.at(p)
			points += 1
			high = maxf(high, absf(w.y))
			off = maxf(off, Ground3D.px_of(w).distance_to(p))
			var found: Vector2 = g.hit(w - look * 40.0, look)
			if found.distance_to(p) > 4.0 and found.y > p.y:  # a bank nearer the eye hides it
				hidden += 1
			else:
				by_ray = maxf(by_ray, found.distance_to(p))
	check(high > 0.1 and off < 0.01, "px -> 3D -> px (heights to %.2f, %.4f px off)" % [high, off])
	check(by_ray < 4.0 and hidden < points / 20, "and by a ray (%.2f px off, %d of %d behind a bank)" % [by_ray, hidden, points])
	var floor_box: AABB = g.floor_mesh(Rect2i(0, 0, 64, 64), 16, Rect2i()).get_aabb()
	check(floor_box.size.x == 4.0 and floor_box.size.z == 4.0, "the floor's squares are square (%s)" % floor_box)
	check(is_equal_approx(Walls3D.alone(false).get_aabb().end.z, 2.0), "a wall covers its two tiles")
	MapCam.use(MapCam.OLD)


## What a guest is sent reaches as far on the ground as his screen does.
func _check_guests() -> void:
	var e: NetProtocol.CreatureState = NetProtocol.CreatureState.new()
	var one: Array[NetProtocol.CreatureState] = [e]
	var area: Rect2 = Rect2(0.0, 0.0, 4000.0, 4000.0)
	var feet: Vector2 = Vector2(2000.0, 2000.0)
	for north: bool in [true, false]:
		var edge: float = -Config.NET_CREATURE_VIEW_PX.y - Config.NET_CREATURE_VIEW_NORTH_PX if north else Config.NET_CREATURE_VIEW_PX.y - Config.NET_CREATURE_VIEW_NORTH_PX
		var out: float = -1.0 if north else 1.0
		e.pos = feet + Vector2(0.0, edge)
		check_eq(SessionHost.in_view(one, feet, area).size(), 1, "the old box's edge")
		e.pos.y += out
		check_eq(SessionHost.in_view(one, feet, area).size(), 0, "and no farther")
		e.pos = feet + Vector2(0.0, edge * deep().told() - out)
		check_eq(SessionHost.in_view(one, feet, area, deep().told()).size(), 1, "a deeper map: as far on the screen")
		e.pos.y += out * 2.0
		check_eq(SessionHost.in_view(one, feet, area, deep().told()).size(), 0, "and no farther")


func _check_game(cam: MapCam) -> void:
	Village.layout(Village.Kind.OAK).cam = cam
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--look=old"]))  # through the village's own
	add_node(main)
	await await_frames(3)
	if not check(main.world.data != null and main.player != null, "the game started"):
		return
	var world: GameWorld = main.world
	main.camera.lead_on = false
	check(MapCam.of(world.data) == cam, "the world's camera is its village's")
	check_eq(Ground3D.A, 0.62, "not drawn yet")
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	if not check(View3D.live == view and MapCam.now == cam and Ground3D.A == DEEP, "drawn: the map's own depth"):
		return
	var floor_of: Array = View3D._floors[Config.MAP_SURFACE][0]
	check(floor_of.has(DEEP), "the kept floor is of this depth")
	var home: Vector2 = main.player.position
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var size: Vector2 = main.camera.get_viewport_rect().size
	for shown: Vector2 in [size, Vector2(640, 700), Vector2(1200, 500)] as Array[Vector2]:
		if cam.share == 0.0:
			main.camera.zoom = size / shown
		_stand(main, view, home)
		_check_picture(main, view, "a view of %s" % shown)
	main.camera.zoom = Vector2.ONE
	_stand(main, view, home)
	_check_mouse(main, view)
	_check_written(main, view)
	if cam.share > 0.0:
		_check_stands(main, view)
	_check_altar(main, view)
	# the camera stops where its picture ends, not where a flat one would
	_stand(main, view, Vector2(world.data.size.x * Config.TILE / 2.0, 20.0))
	if cam.share == 0.0:
		check_eq(main.camera.global_position.y, roundf(size.y / 2.0 / MapCam.OLD.sine), "at the map's north edge")
	else:
		_check_place(main, view, cam)
	_stand(main, view, home)
	main.process_mode = Node.PROCESS_MODE_INHERIT
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	check(View3D.live == view and view.cave != null and MapCam.now == MapCam.OLD, "an old world's dungeon keeps the old camera")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(View3D.live == view and view.cave == null and Ground3D.A == DEEP, "and the surface has its own again")
	main.get_parent().remove_child(main)
	check(MapCam.now == MapCam.OLD and Ground3D.A == 0.62, "the game closed: as before it")
	main.free()


## R112: where a new map's camera has the player: his feet at the height they are meant to be, a figure of 51 dots as high as it is meant to be, his
## head in the picture at the map's edges; and what the camera is said to see (MapCam.reach) is what it sees.
func _check_place(main: Main, view: View3D, cam: MapCam) -> void:
	var s: Vector2 = view.get_viewport().get_visible_rect().size
	var map: Rect2 = main.world.map_rect_px()
	for at: Vector2 in [map.get_center() + Vector2(0, map.size.y * 0.3), Vector2(map.get_center().x, 6.0), Vector2(map.get_center().x, map.end.y - 2.0)] as Array[Vector2]:
		_stand(main, view, at)
		var foot: Vector2 = view.cam.unproject_position(view.ground.at(at)) / s
		var head: Vector2 = view.cam.unproject_position(view.ground.at(at, MapCam.FIGURE_PX)) / s
		if at.y > map.size.y * 0.5 and at.y < map.size.y * 0.9:
			check_between(foot.y, cam.feet - 0.005, cam.feet + 0.005, "his feet")
			check_between(foot.y - head.y, cam.share * 0.95, cam.share * 1.05, "his height")
			var seen: Rect2 = cam.reach(main.camera.get_viewport_rect().size / main.camera.zoom, 0.0)
			var from: Vector3 = view.cam.project_ray_origin(Vector2.ZERO)
			var dir: Vector3 = view.cam.project_ray_normal(Vector2.ZERO)
			var corner: Vector2 = Ground3D.px_of(from + dir * ((from.y - view._high) / -dir.y)) - at
			check(corner.distance_to(seen.position) < 2.0, "the far corner is where it is said to be (%s, %s)" % [corner, seen.position])
		check(head.y > 0.05 and foot.y < 0.95, "%s: he is in the picture (%s to %s)" % [at, head, foot])


## The player at `at`, and the view as it is with him there for good.
func _stand(main: Main, view: View3D, at: Vector2) -> void:
	main.player.position = at
	main.player.sim_position = at
	main.player.tick_from = at
	main.camera.follow()
	view._off = Vector2.INF
	view._follow(1.0 / 60.0)


## All the ground the camera sees has its picture, and whoever stands there his card.
func _check_picture(main: Main, view: View3D, what: String) -> void:
	var middle: Vector2 = Cards3D.between(main.player) + view._off
	var s: Vector2 = view.get_viewport().get_visible_rect().size
	var ground: Rect2 = Rect2(view.flat.corner, Vector2(view.flat.size))
	var above: Rect2 = Rect2(view.flat.above_corner, Vector2(view.flat.size))
	for at: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE] as Array[Vector2]:
		var from: Vector3 = view.cam.project_ray_origin(s * at)
		var dir: Vector3 = view.cam.project_ray_normal(s * at)
		var px: Vector2 = Vector2.ZERO
		for low: float in [LOWER, 0.0] as Array[float]:  # seen from a bank too
			px = Ground3D.px_of(from + dir * ((from.y + low) / -dir.y))
			check(ground.has_point(px), "%s, corner %s: %s lies in the floor's picture %s" % [what, at, px, ground])
		check(view.cards.near.has_point(px - middle), "and there are cards there (%s in %s)" % [px - middle, view.cards.near])
		var up: Vector2 = view.cards.written(from + dir * ((from.y - view.cards.floor_at) / -dir.y))
		var names: Rect2 = above if view.cards.letter == 0.0 else Rect2(above.position, Vector2(view.flat.above.size) / view.cards.letter).grow(0.1)
		check(names.has_point(up), "and names (%s in %s)" % [up, names])
	# the field sparrows' edge of the picture: its four corners on the ground as this camera sees them, the far ones on ground that lies lower
	var px_shown: Vector2 = main.camera.get_viewport_rect().size / main.camera.zoom
	var wider: Vector2 = Vector2(px_shown.aspect() / s.aspect(), 1.0)  # the test's zoom alone changes the shape, not the window
	var seen: PackedVector2Array = []
	for at: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)] as Array[Vector2]:
		var from: Vector3 = view.cam.project_ray_origin(s * at)
		var dir: Vector3 = view.cam.project_ray_normal(s * at)
		seen.append(Ground3D.px_of(from + dir * ((from.y - view._high + (LOWER if at.y == 0.0 else 0.0)) / -dir.y)) - middle)
		seen[-1] *= wider
	var said: PackedVector2Array = MapCam.now.corners(px_shown)
	view.wild._looked = -Wild3D.LOOK
	view._follow(1.0 / 60.0)
	var grown: PackedVector2Array = Geometry2D.offset_polygon(seen, Wild3D.UNSEEN, Geometry2D.JOIN_MITER)[0]
	check(said.size() == 4 and grown.size() == 4 and view.wild.sight.size() == 4, "%s: four corners" % what)
	for i: int in 4:
		check(said[i].distance_to(seen[i]) < 2.0, "%s: corner %d of the ground it shows (%s, %s)" % [what, i, said[i], seen[i]])
		var gap: float = INF
		for c: Vector2 in view.wild.sight:
			gap = minf(gap, c.distance_to(grown[i] + middle))
		check(gap < 4.0, "%s: and the sparrows go by it (%.1f px off)" % [what, gap])
	check_eq(view._floor_mat.get_shader_parameter(&"flat_size"), ground.size, "the floor knows its picture's size")
	if view.cards.letter > 0.0:
		return  # _check_stands
	var sheet: AABB = view._over.transform * view._over.get_aabb()
	check(absf(sheet.position.z - view.cards.written_z(above.position.y)) < 0.01 and absf(sheet.end.z - view.cards.written_z(above.end.y)) < 0.01,
		"the upper picture lies where its px are looked for (%s)" % sheet)


func _check_mouse(main: Main, view: View3D) -> void:
	var s: Vector2 = view.get_viewport().get_visible_rect().size
	var world: GameWorld = main.world
	var worst: float = 0.0
	var seen: int = 0
	for y: int in range(-140, 90, 10):
		for x: int in range(-150, 151, 25):
			var p: Vector2 = main.player.position + Vector2(x, y)
			var at: Vector2 = view.cam.unproject_position(view.ground.at(p))
			if Rect2(Vector2.ZERO, s).has_point(at):
				seen += 1
				worst = maxf(worst, view.ground_under(at).distance_to(p))
	check(seen > 200 and worst < 1.5, "px -> the window -> the mouse's px, %d points (%.2f px off)" % [seen, worst])
	var spot: Vector2 = view.ground_under(Vector2(100, 80))
	view.cam.h_offset = 0.4
	view.cam.v_offset = -0.3
	check(view.ground_under(Vector2(100, 80)).distance_to(spot) < 0.6, "the shake does not move the aim")
	view.cam.h_offset = 0.0
	view.cam.v_offset = 0.0
	var c: Vector2i = Vector2i(main.player.position / Config.TILE) + Vector2i(6, 0)
	world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x] = Walls.KIND_STONE
	world.builds.update_cell(c)
	view.walls.follow()
	var foot: Rect2 = Walls3D.foot_of(world.data, c)
	var low: float = view.ground.height(foot.get_center())
	var off_wall: int = 0
	for y: int in range(int(foot.position.y) + 1, int(foot.end.y), 2):
		var stone: Vector3 = Vector3(foot.get_center().x * Ground3D.PX, low + Walls3D.HEIGHT * Ground3D.PX, y / Ground3D.A * Ground3D.PX)
		off_wall += 0 if Aim.feet_cell(view.ground_under(view.cam.unproject_position(stone))) == c else 1
	check_eq(off_wall, 0, "a wall's whole top picks its tile")
	var face: Vector3 = Vector3(foot.get_center().x * Ground3D.PX, low + 4.0 * Ground3D.PX, foot.end.y / Ground3D.A * Ground3D.PX)
	check_eq(Aim.feet_cell(view.ground_under(view.cam.unproject_position(face))), c + Vector2i.DOWN, "the foot of its face the tile below")


## The blade of a blow (SkillVfx.BLADES) goes round the striker's waist on a board that leans as it is asked to, whichever way he strikes; what is no blade,
## and all of it at 90 degrees, faces the camera round his feet.
func _check_blade(view: View3D, px: float) -> void:
	var cards: Cards3D = view.cards
	var at: Vector2 = view.main.player.position
	var burst: Node2D = Node2D.new()
	burst.position = at
	var as_now: Transform2D = cards.over(burst, 0.0, 90.0)
	check_eq(cards.over(burst, 0.0, 0.0), as_now, "no blade: as it was")
	burst.set_meta(CombatView.BLADE, true)
	check_eq(cards.over(burst, 0.0, 90.0), as_now, "upright: as it was")
	if cards.letter == 0.0:
		check_eq(cards.over(burst, 0.0, 0.0), as_now, "an old map's: as it was")
		burst.free()
		return
	var waist: Vector3 = view.ground.at(at, SkillVfx.WAIST_PX / MapCam.now.rise)
	for seen: float in [0.0, 40.0] as Array[float]:
		var lean: float = maxf(deg_to_rad(seen) - MapCam.now.angle, 0.0)
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1).normalized()] as Array[Vector2]:
			var end: Vector2 = way * 28.0
			var there: Vector3 = waist + Vector3(end.x, -end.y * sin(lean), end.y * cos(lean) / Ground3D.A) * Ground3D.PX
			var shown: Vector2 = view.cam.unproject_position(_paper(cards, cards.over(burst, 0.0, seen) * (at + end)))
			check(view.cam.unproject_position(there).distance_to(shown) < 1.5 * px, "a blade met at %d degrees ends where its board does, struck to %s (%.1f px off)"
				% [seen, way, view.cam.unproject_position(there).distance_to(shown) / px])
	burst.free()


## What is written over the picture stands over whom it is for, in its own shape; what a card has under its foot is as near as the ground there.
func _check_written(main: Main, view: View3D) -> void:
	var cards: Cards3D = view.cards
	var px: float = view.get_viewport().get_visible_rect().size.y / main.camera.get_viewport_rect().size.y * main.camera.zoom.y
	for away: Vector2 in [Vector2.ZERO, Vector2(150, 0), Vector2(-100, 0), Vector2(0, -140), Vector2(0, 90), Vector2(120, -110)] as Array[Vector2]:
		var feet: Vector2 = main.player.position + away
		var head: Vector2 = view.cam.unproject_position(view.ground.at(feet, 33.0 / MapCam.now.rise))
		var up: Vector2 = feet - Vector2(0, 33) - cards.up_of(feet, 33.0)
		var shown: Vector2 = view.cam.unproject_position(_paper(cards, up))
		check(head.distance_to(shown) < 1.5 * px, "a number stays over the head %s off (%.1f px away)" % [away, head.distance_to(shown) / px])
	var at: Vector2 = main.player.position
	var a: Vector2 = view.cam.unproject_position(_paper(cards, at + Vector2(10, 0))) - view.cam.unproject_position(_paper(cards, at - Vector2(10, 0)))
	var b: Vector2 = view.cam.unproject_position(_paper(cards, at + Vector2(0, 10))) - view.cam.unproject_position(_paper(cards, at - Vector2(0, 10)))
	check(absf(a.x / b.y - 1.0) < 0.05, "a letter is as high as it is drawn (%.3f)" % (a.x / b.y))
	_check_blade(view, px)
	var speaker: Node2D = Node2D.new()
	var bubble: SpeechBubble = SpeechBubble.new()
	bubble.position.y = -34.0
	speaker.add_child(bubble)
	view.world.entities.add_child(speaker)
	bubble.lines = SpeechBubble.lines_of("안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요.")
	var window: Rect2 = view.get_viewport().get_visible_rect()
	for part: Vector2 in [Vector2(0.97, 0.5), Vector2(0.95, 0.93), Vector2(0.05, 0.93), Vector2(0.03, 0.75), Vector2(0.5, 0.12), Vector2(0.97, 0.1)] as Array[Vector2]:
		speaker.position = view.ground_under(window.size * part)
		var said: Rect2i = SpeechBubble.box(SpeechBubble.size_of(bubble.lines), Vector2i.ZERO, bubble._screen())
		for corner: Vector2i in [said.position, said.end] as Array[Vector2i]:
			var on: Vector2 = _said(view, bubble.shown_at() + Vector2(corner))
			check(window.has_point(on), "a bubble of someone at %s of the window lies in it (%s of %s)" % [part, on, window.size])
			check(on.y >= main.hud.step_end() and on.y <= Hud.prompt_rect("", "", 1, Vector2i(window.size)).position.y, "%s: and clear of the HUD (%s)" % [part, on])
	# what is said to him by someone south of him stands beside him, by the window's own px
	var foot_at: Vector2 = view.cam.unproject_position(view.ground.at(cards.hero_at))
	var top_at: Vector2 = view.cam.unproject_position(view.ground.at(cards.hero_at, 32.0 / MapCam.now.rise))
	var him: Rect2 = Rect2(top_at, foot_at - top_at).grow_individual(9.0 * px, 0.0, 9.0 * px, 0.0)
	for off: Vector2 in [Vector2(0, 32), Vector2(6, 48), Vector2(-20, 56), Vector2(48, 0), Vector2(0, -32)] as Array[Vector2]:
		speaker.position = main.player.position + off
		bubble.say("안녕하세요.")  # short: this window is as high as it is wide
		bubble._process(0.0)
		var stood: Rect2i = bubble.place()
		var from: Vector2 = _said(view, bubble.shown_at() + Vector2(stood.position))
		var to: Vector2 = _said(view, bubble.shown_at() + Vector2(stood.end))
		check(not Rect2(from, to - from).intersects(him), "someone %s off leaves the player's figure clear (%s, %s)" % [off, Rect2(from, to - from), him])
		check(window.encloses(Rect2(from, to - from)), "%s off: and stays in the window" % off)
		check_eq(bubble._by != 0.0, off.y > 0.0, "%s off: aside only where it would hide him" % off)
	speaker.free()
	var foot: Vector3 = view.ground.at(main.player.position)
	var fwd: Vector3 = -view.cam.global_basis.z
	var under: Vector3 = foot + Vector3(0, -11.0 * Ground3D.PX / MapCam.now.rise, 0)
	var ground: Vector3 = foot + Vector3(0, 0, (foot.y - under.y) / tan(MapCam.now.angle))
	check((under - ground).cross(fwd).length() < 0.02 and absf((foot.y - under.y) / MapCam.now.sine - (under - ground).dot(fwd)) < 0.02,
		"the ground behind a card's px lies by the camera's angle, not by the map's depth (foot.gdshaderinc)")


## A model's own depth is the camera's on every map: at each tier the altar's fires burn on the lamps and candles of its model, each where it burns on a map
## of the usual depth, and the marks of a prayer lie there too.
func _check_altar(main: Main, view: View3D) -> void:
	var altar: Altar = main.world.altar
	var was: int = altar.tier
	var lamps: int = Config.PRAYER_LAMP_FLAMES.size()
	for tier: int in 3:
		altar.set_tier(tier)
		if not check(altar.seen != null and altar.fires.size() == lamps + (0 if tier == 0 else 4), "tier %d: the altar's model and its fires" % tier):
			continue
		var here_by: MapCam = MapCam.now
		MapCam.use(MapCam.OLD)
		var usual: PackedVector3Array = _fires_at(altar, view)
		MapCam.use(here_by)
		var here: PackedVector3Array = _fires_at(altar, view)
		var points: PackedVector3Array = view.solids.shown[altar.seen].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var moved: float = 0.0
		var worst: float = 0.0
		for i: int in here.size():
			moved = maxf(moved, here[i].distance_to(usual[i]))
			var gap: float = INF
			for p: Vector3 in points:
				gap = minf(gap, p.distance_to(here[i]))
			worst = maxf(worst, gap)
		check(moved < 0.001 and worst < FIRE_GAP, "tier %d: every fire burns on the model (%.2f units off it, %.2f from its place)" % [tier, worst, moved])
		var embers: PackedInt32Array = []
		embers.resize(lamps)
		embers.fill(Altar.Look.EMBER)
		altar.show_lamps(embers)
		view._mark_lamps()
		var off: float = 0.0
		for i: int in lamps:
			var way: Vector3 = view._marks[i].position - view.solids.shown[altar.seen].position - usual[i]
			off = maxf(off, Vector2(way.x, way.z).length())
		check(off < 0.001, "tier %d: an ember glows where its lamp's fire was (%.2f units off)" % [tier, off])
		altar.show_lamps(PackedInt32Array())
	altar.set_tier(was)
	view.solids.follow(0.0)
	view._mark_lamps()


## R112: a new map's names, speech, bars and numbers are as large at the top of the picture as at its foot, in whole drawn px, a texel for each; a name
## over a head and one under the feet keep to them; a splash is as large as the ground it covers.
func _check_stands(main: Main, view: View3D) -> void:
	var cards: Cards3D = view.cards
	var window: Vector2 = view.get_viewport().get_visible_rect().size
	var drawn: Vector2 = Vector2(view.flat.above.size)
	var k: float = cards.letter
	check(k >= 1.0 and k == roundf(k) and drawn == window, "%.2f drawn px a px, on a sheet of %s" % [k, drawn])
	for want: Array in [[1080.0, 5.0], [540.0, 2.0], [1920.0, 8.0], [960.0, 4.0], [1152.0, 5.0], [1440.0, 6.0], [200.0, 1.0]] as Array[Array]:
		var high: float = want[0]
		check_eq(MapCam.LAND.letter(high), want[1], "a picture %d px high" % high)
	var over: Transform3D = view._over.transform
	var half: Vector2 = (view._over.mesh as PlaneMesh).size / 2.0
	var on: Transform2D = view.flat.above.canvas_transform
	for at: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0.3, -0.4)] as Array[Vector2]:
		var place: Vector3 = over * Vector3(half.x * at.x, 0.0, half.y * at.y)
		check((view.cam.unproject_position(place) / window).distance_to((at + Vector2.ONE) / 2.0) < 0.002, "the sheet fills the window (%s)" % at)
		check((on * cards.written(place)).distance_to((at + Vector2.ONE) / 2.0 * drawn) < 0.6, "and its px are where they are looked for (%s)" % at)
	var had: CameraAttributes = view.cam.attributes
	var drawn_by: PackedStringArray = []
	for blur: CameraAttributes in [null, CameraAttributesPractical.new(), null] as Array[CameraAttributes]:  # a blurred picture goes by the depth: the letters have one then
		view.cam.attributes = blur
		view._follow(1.0 / 60.0)
		drawn_by.append((view._over.material_override as ShaderMaterial).shader.resource_path.get_file().get_basename() + ("+" if view._over_near.visible else ""))
	view.cam.attributes = had
	view._follow(1.0 / 60.0)
	check_eq(drawn_by, PackedStringArray(["over", "over_far+", "over"]), "what draws the sheet")
	check(view._over_near.mesh == view._over.mesh and view._over_near.global_transform == view._over.global_transform
		and view._over_near.material_override.render_priority > view._over_far.render_priority, "its two parts lie in one place, the near one drawn last")
	var folk: VillagerView = VillagerView.new(&"miller")
	folk.animate = false
	folk.visible = true
	view.world.entities.add_child(folk)
	var middle: Vector2 = Cards3D.between(main.player) + view._off
	for part: float in [0.2, 0.5, 0.63, 0.9] as Array[float]:
		folk.position = view.ground_under(window * Vector2(0.4, part)).round()
		for low: bool in [false, true] as Array[bool]:
			folk.show_name(true, folk.position + Vector2(0.0, -20.0) if low else Vector2.INF)
			check_eq(folk.named_low(), low, "the name under his feet")
			cards.follow(middle)
			var card: Cards3D.Card = cards._of[folk]
			if not check(card.loft.is_valid() and card.loft_at != Vector2.INF, "his name is written over the picture"):
				return
			var top: float = card.loft_at.y + folk.tag.position.y + HeadName.TOP_Y
			var name_at: Vector2 = (on * Vector2(card.loft_at.x, top if low else top + UiText.LINE)) / drawn * window
			var body: Vector2 = view.cam.unproject_position(view.ground.at(folk.position, 0.0 if low else MapCam.FIGURE_PX))
			var gap: float = (name_at.y - body.y) / window.y * 1080.0
			check(absf(name_at.x - body.x) / window.x < 0.002, "over the middle of him")
			var want: float = (float(VillagerView.UNDER_Y) if low else MapCam.FIGURE_PX + VillagerView.TOP_Y) * k / drawn.y * 1080.0
			check(absf(gap - want) < 1080.0 / drawn.y, "at %.2f of the window the name is %.1f px off his %s (%.1f)" % [part, gap, "feet" if low else "head", want])
		var a: Vector2 = view.cam.unproject_position(view.ground.at(folk.position + Vector2(20, 0))) - view.cam.unproject_position(view.ground.at(folk.position))
		check(absf(a.x / window.x * drawn.x - 20.0 * cards.as_there(folk.position) * k) < 0.5, "at %.2f a splash is as wide as its ground" % part)
	view.world.entities.remove_child(folk)
	folk.free()
	var root: Window = view.get_window()
	var was: Vector2i = root.size
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2880, 1920)] as Array[Vector2i]:
		for less: float in [1.0, 0.5, 0.45] as Array[float]:
			root.size = size
			root.scaling_3d_scale = less
			main.camera.follow()
			view._follow(1.0 / 60.0)
			check(view.flat.above.size == Vector2i((size * less).round()) and cards.letter == MapCam.LAND.letter(size.y * less), "%s x %.2f: a px of the sheet for each drawn one (%s)" % [size, less, view.flat.above.size])
	root.scaling_3d_scale = 1.0
	root.size = was
	main.camera.follow()
	view._follow(1.0 / 60.0)


## Where the altar's fires are drawn now, from its model's foot.
func _fires_at(altar: Altar, view: View3D) -> PackedVector3Array:
	view.solids.stage.revision += 1
	view.solids.follow(0.0)
	var out: PackedVector3Array = []
	for f: SolidStage.Seen in altar.fires:
		out.append(view.solids.shown[f].position - view.solids.shown[altar.seen].position)
	return out


## Where in the window `p` of what is said is seen (Cards3D.shown).
static func _said(view: View3D, p: Vector2) -> Vector2:
	return p * view.cards.said


## Px `p` of the upper picture, in 3D.
static func _paper(cards: Cards3D, p: Vector2) -> Vector3:
	return cards.lies(p)
