extends "res://tests/base_test.gd"
## Ground3D.A, the depth of the map that is drawn (Village.Layout.depth): as it was on every map there is, and what the 3D view, the mouse and a
## session's guests do on a map whose tiles are as deep as they are wide (1.0). The oak village is given it here.
## Headless draws nothing: how it looks is for a window.

const DEEP: float = 1.0
const LOWER: float = 1.2  # units
const FIRE_GAP: float = 0.2  # units, from a fire's foot to the nearest corner of its lamp or candle


func run() -> Array[String]:
	_check_as_it_was()
	_check_ground()
	_check_guests()
	Village.new_kind = Village.Kind.OAK
	await _check_game()
	Village.new_kind = Village.Kind.NONE
	Village.test_layout(null)
	Ground3D.A = Ground3D.LOOK
	return failures


## Numbers, as they were when A was a constant.
func _check_as_it_was() -> void:
	check_eq(Ground3D.A, 0.62, "nothing drawn: the depth all maps had")
	for kind: int in [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR] as Array[int]:
		check_eq(Village.layout(kind).depth, 0.62, "village %d keeps it" % kind)
	var global: Dictionary = ProjectSettings.get_setting("shader_globals/ground_depth", {})
	check_eq(global.get("value", 0.0), 0.62, "the shaders begin with it")
	check(absf(sin(Cards3D.PITCH) - Ground3D.LOOK) < 0.0001 and absf(sin(deg_to_rad(View3D.PITCH_DEG)) - Ground3D.LOOK) < 0.001, "LOOK is the camera's sine")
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
	Ground3D.A = DEEP
	var g: Ground3D = Ground3D.new()
	check_eq(g.at(Vector2(160.0, 64.0)) - g.at(Vector2(144.0, 48.0)), Vector3(1.0, 0.0, 1.0), "a tile is a unit each way")
	var corner: Vector2 = Vector2(320.0, 480.0)
	Solids3D.heights_into(g, corner, Village.Kind.OAK)
	var off: float = 0.0
	var by_ray: float = 0.0
	var high: float = 0.0
	var hidden: int = 0
	var points: int = 0
	var look: Vector3 = Vector3(0.1, -sin(deg_to_rad(View3D.PITCH_DEG)), -cos(deg_to_rad(View3D.PITCH_DEG))).normalized()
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
	Ground3D.A = Ground3D.LOOK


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
		e.pos = feet + Vector2(0.0, edge / Ground3D.LOOK - out)
		check_eq(SessionHost.in_view(one, feet, area, DEEP).size(), 1, "a deeper map: as far on the screen")
		e.pos.y += out * 2.0
		check_eq(SessionHost.in_view(one, feet, area, DEEP).size(), 0, "and no farther")


func _check_game() -> void:
	Village.layout(Village.Kind.OAK).depth = DEEP
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	if not check(main.world.data != null and main.player != null, "the game started"):
		return
	var world: GameWorld = main.world
	main.camera.lead_on = false
	check_eq(Village.depth_of(world.data), DEEP, "the world's depth is its village's")
	check_eq(Ground3D.A, Ground3D.LOOK, "not drawn yet")
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(3)
	if not check(View3D.live == view and Ground3D.A == DEEP, "drawn: the map's own depth"):
		return
	check(View3D._floor_key.has(DEEP), "the kept floor is of this depth")
	var home: Vector2 = main.player.position
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var size: Vector2 = main.camera.get_viewport_rect().size
	for shown: Vector2 in [size, Vector2(640, 700), Vector2(1200, 500)] as Array[Vector2]:
		main.camera.zoom = size / shown
		_stand(main, view, home)
		_check_picture(main, view, "a view of %s" % shown)
	main.camera.zoom = Vector2.ONE
	_stand(main, view, home)
	_check_mouse(main, view)
	_check_written(main, view)
	_check_altar(main, view)
	# the camera stops where its picture ends, not where a flat one would
	_stand(main, view, Vector2(world.data.size.x * Config.TILE / 2.0, 20.0))
	check_eq(main.camera.global_position.y, roundf(size.y / 2.0 / Ground3D.LOOK), "at the map's north edge")
	_stand(main, view, home)
	main.process_mode = Node.PROCESS_MODE_INHERIT
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	check(View3D.live == view and view.cave != null and Ground3D.A == Ground3D.LOOK, "a dungeon keeps the camera's: its rock is drawn along the look")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(View3D.live == view and view.cave == null and Ground3D.A == DEEP, "and the surface has its own again")
	main.get_parent().remove_child(main)
	check_eq(Ground3D.A, Ground3D.LOOK, "the game closed: as before it")
	main.free()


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
		check(above.has_point(up), "and names (%s in %s)" % [up, above])
	check_eq(view._floor_mat.get_shader_parameter(&"flat_size"), ground.size, "the floor knows its picture's size")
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


## What is written over the picture stands over whom it is for, in its own shape; what a card has under its foot is as near as the ground there.
func _check_written(main: Main, view: View3D) -> void:
	var cards: Cards3D = view.cards
	var px: float = view.get_viewport().get_visible_rect().size.y / main.camera.get_viewport_rect().size.y * main.camera.zoom.y
	for away: Vector2 in [Vector2.ZERO, Vector2(150, 0), Vector2(-100, 0), Vector2(0, -140), Vector2(0, 90), Vector2(120, -110)] as Array[Vector2]:
		var feet: Vector2 = main.player.position + away
		var head: Vector2 = view.cam.unproject_position(view.ground.at(feet, 33.0 / cos(Cards3D.PITCH)))
		var up: Vector2 = feet - Vector2(0, 33) - cards.up_of(feet, 33.0)
		var shown: Vector2 = view.cam.unproject_position(_paper(cards, up))
		check(head.distance_to(shown) < 1.5 * px, "a number stays over the head %s off (%.1f px away)" % [away, head.distance_to(shown) / px])
	var at: Vector2 = main.player.position
	var a: Vector2 = view.cam.unproject_position(_paper(cards, at + Vector2(10, 0))) - view.cam.unproject_position(_paper(cards, at - Vector2(10, 0)))
	var b: Vector2 = view.cam.unproject_position(_paper(cards, at + Vector2(0, 10))) - view.cam.unproject_position(_paper(cards, at - Vector2(0, 10)))
	check(absf(a.x / b.y - 1.0) < 0.05, "a letter is as high as it is drawn (%.3f)" % (a.x / b.y))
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
			var on: Vector2 = view.cam.unproject_position(_paper(cards, bubble.shown_at() + Vector2(corner)))
			check(window.has_point(on), "a bubble of someone at %s of the window lies in it (%s of %s)" % [part, on, window.size])
	speaker.free()
	var foot: Vector3 = view.ground.at(main.player.position)
	var fwd: Vector3 = -view.cam.global_basis.z
	var under: Vector3 = foot + Vector3(0, -11.0 * Ground3D.PX / cos(Cards3D.PITCH), 0)
	var ground: Vector3 = foot + Vector3(0, 0, 11.0 * Ground3D.PX / Ground3D.LOOK)
	check((under - ground).cross(fwd).length() < 0.02 and absf((foot.y - under.y) / Ground3D.LOOK - (under - ground).dot(fwd)) < 0.02,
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
		Ground3D.A = Ground3D.LOOK
		var usual: PackedVector3Array = _fires_at(altar, view)
		Ground3D.A = DEEP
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


## Where the altar's fires are drawn now, from its model's foot.
func _fires_at(altar: Altar, view: View3D) -> PackedVector3Array:
	view.solids.stage.revision += 1
	view.solids.follow(0.0)
	var out: PackedVector3Array = []
	for f: SolidStage.Seen in altar.fires:
		out.append(view.solids.shown[f].position - view.solids.shown[altar.seen].position)
	return out


## Px `p` of the upper picture, in 3D.
static func _paper(cards: Cards3D, p: Vector2) -> Vector3:
	return Vector3(p.x * Ground3D.PX, cards.floor_at, cards.written_z(p.y))
