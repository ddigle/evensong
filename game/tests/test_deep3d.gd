extends "res://tests/base_test.gd"
## A wide dungeon's picture (Deep3D, R112): only there, only with its art; that what is built after digging is what would have been built had it been dug from
## the start; that every lamp, stair and pillar of any map has its place; the ground under the mouse; and that it goes on while the world changes. Headless draws
## nothing: how it looks is for a window.

const SEEDS: Array[int] = [1, 2, 8, 11]
const MAPS: Array[int] = [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]


func run() -> Array[String]:
	_check_only_here()
	_check_card_light()
	_check_own_edge()
	_check_sheet()
	for number: int in BuriedRoom.RELICS.values():
		check(DeepFloor.RELICS.has(number), "picture %d of the buried room is something here" % number)
	_check_last_dug()
	_check_before()
	_check_heaps()
	_check_by_fire()
	_check_faces()
	for map: int in MAPS:
		_check_climbs(map, false)
		_check_climbs(map, true)
	if not DeepLook.is_there():
		check(true, "no art here: nothing else of it is asked")
		return failures
	_check_files()
	_check_thin()
	for map: int in MAPS:
		for s: int in SEEDS:
			_check_map(map, s)
		_check_dug(map)
		_check_crests(map)
		_check_teeth(map)
		_check_no_slits(map)
		_check_guest(map)
	if DeepLook.has_third():  # its walls are none of the mason's: test_deep_third.gd
		for s: int in SEEDS:
			_check_map(Config.MAP_DUNGEON3, s)
		_check_dug(Config.MAP_DUNGEON3)
	var asked: bool = MapCam.asked
	MapCam.asked = true  # and looked at over its corner, where a tile's height goes by more of them round it
	check(DeepPlan.new(_dungeon(MAPS[1], 3), null, DeepPlan.Buried.new()).turned, "the ground is turned")
	_check_dug(MAPS[1])
	MapCam.asked = asked
	for s: int in SEEDS:
		_check_spots(s)
	for map: int in MAPS:
		await _check_shown(map)
	_check_buried()
	await _check_ahead()
	return failures


static func _dungeon(map: int, s: int) -> WorldData:
	var size: Vector2i = DungeonSet.WIDE.sizes[map]
	return DungeonGen.build(s, size, map)[0]


static func _lair(map: int, s: int) -> BossRoom.Layout:
	var size: Vector2i = DungeonSet.WIDE.sizes[map]
	if map == Config.MAP_DUNGEON3:
		return null  # it has none yet
	return BossRoom.for_saint(s, size) if map == Config.MAP_DUNGEON2 else BossRoom.for_seed(s, size)


static func _work(map: int, s: int, d: WorldData) -> DeepWork:
	return Deep3D.made(d, _lair(map, s), DeepPlan.Buried.of(d), Deep3D.relief_of(d), DeepWork.THREADS, true)


func _check_only_here() -> void:
	var there: int = DeepLook._there
	for map: int in MAPS:
		var small: Vector2i = DungeonSet.OLD.sizes[map]
		var old: WorldData = DungeonGen.build(1, small, map)[0]
		check(not Deep3D.is_drawn(old), "map %d: an old dungeon has its old picture" % map)
		DeepLook._there = 1
		check(Deep3D.is_drawn(_dungeon(map, 1)), "map %d: a wide one has this" % map)
		DeepLook._there = 0
		check(not Deep3D.is_drawn(_dungeon(map, 1)), "map %d: without the art the old one" % map)
		DeepLook._there = there
	check(not Deep3D.is_drawn(WorldData.new(Vector2i(80, 60))), "the surface has not")


## The sheet that brings pools and fires over the floor lies on all of it, and wherever the player stands it is drawn as much nearer as it is asked to be
## (Deep3D.NEARER), all over the picture: where it is not, the floor hides what lies on it. By laid.gdshader's reckoning, for headless draws nothing.
func _check_sheet() -> void:
	var cam: MapCam = MapCam.CAVE
	var view: Vector2 = cam.view_of(Vector2(1920, 1080))
	var lens: Projection = Projection.create_perspective(cam.fov, view.x / view.y, 4.0, 160.0)  # View3D's
	for map: int in MAPS:
		var size: Vector2i = DungeonSet.WIDE.sizes[map]
		var at: PackedVector3Array = Deep3D.sheet_over(size).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var covered: float = 0.0
		for i: int in range(0, at.size(), 3):
			covered -= (at[i + 1] - at[i]).cross(at[i + 2] - at[i]).y / 2.0  # clockwise from above: the other way round it would not be drawn
		check(is_equal_approx(covered, size.x * size.y), "%s: the sheet lies on all of the floor (%.1f)" % [size, covered])
		var least: float = INF
		var most: float = -INF
		for z: int in range(3, size.y, 7):
			for x: int in [size.x / 4, size.x / 2, size.x * 3 / 4] as Array[int]:
				var foot: Vector3 = Vector3(x + 0.5, 0.0, z + 0.5)
				var eye: Transform3D = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(cam.tilt)), foot + cam.lift(view.y) + cam.back() * cam.away(view.y)).affine_inverse()
				var seen: Rect2 = cam.reach(view, 0.0)
				for i: int in 24:
					var spot: Vector2 = Vector2(foot.x, foot.z) + (seen.position + seen.size * Vector2(0.3 + i % 3 * 0.2, (i / 3 + 0.5) / 8.0)) * Ground3D.PX
					var pull: float = _pull(at, spot, eye, lens)
					if not is_nan(pull):
						least = minf(least, pull)
						most = maxf(most, pull)
		check(least > Deep3D.NEARER * 0.9 and most < Deep3D.NEARER * 1.2, "%s: and is drawn over it everywhere (%.2f to %.2f nearer)" % [size, least, most])


## How much nearer to the camera than it is the sheet of the triangles `at` is drawn at `spot` (NAN: it has nothing there).
static func _pull(at: PackedVector3Array, spot: Vector2, eye: Transform3D, lens: Projection) -> float:
	for i: int in range(0, at.size(), 3):
		var a: Vector2 = Vector2(at[i].x, at[i].z)
		var b: Vector2 = Vector2(at[i + 1].x, at[i + 1].z)
		var c: Vector2 = Vector2(at[i + 2].x, at[i + 2].z)
		if not Geometry2D.point_is_inside_triangle(spot, a, b, c):
			continue
		var share: Vector3 = Vector3((b - spot).cross(c - spot), (c - spot).cross(a - spot), (a - spot).cross(b - spot)) / (b - a).cross(c - a)
		var depth: Vector2 = Vector2.ZERO  # z and w, as they come out between the corners
		var deep: float = 0.0
		for k: int in 3:
			var v: Vector3 = eye * at[i + k]
			var q: Vector4 = lens * Vector4(v.x, v.y, v.z + Deep3D.NEARER, 1.0)
			var w: float = -v.z
			depth += Vector2(q.z / q.w * w, w) * share[k]
			deep += w * share[k]
		return deep - lens.w.z / (depth.x / depth.y + lens.z.z)
	return NAN


## The hole about somebody behind a thing (things.gdshader) is cut in what hides him, and not in a torch's post.
func _check_thin() -> void:
	DeepPieces.load_all()
	for key: StringName in [&"torch0", &"torch1", &"brazier", &"pots1"] as Array[StringName]:
		var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
		lot.put(key, Vector3.ZERO)
		var whole: int = 0
		for u: Vector2 in lot.things.uv2:
			whole += int(u.x > DeepLot.WHOLE.x / 2.0)
		check_eq(whole, lot.things.uv2.size() if key in DeepLot.THIN else 0, "%s stays whole: %s" % [key, key in DeepLot.THIN])


## What holds a fire is lit by it, most where the fire sits; nothing else is, and the shader's other marks are not touched.
func _check_by_fire() -> void:
	var kept: Dictionary = DeepPieces._all.duplicate()
	var heights: Array[float] = [1.4, 1.1, 0.6, 0.0]
	for key: StringName in [&"brazier", &"torch0", &"torch1", &"pots1", &"niche0"] as Array[StringName]:
		for burns: bool in [true, false] as Array[bool]:
			var piece: DeepPieces.Piece = DeepPieces.Piece.new()
			for y: float in heights:
				piece.at.append(Vector3(0.1, y, 0.2))
				piece.normal.append(Vector3.UP)
				piece.uv.append(Vector2.ZERO)
				piece.uv2.append(Vector2(0.01, 0.4))
				piece.tint.append(Color.WHITE)
			if burns:
				var fire: DeepPieces.Fire = DeepPieces.Fire.new()
				fire.at = Vector3(0.0, 1.16, 0.3)
				piece.fires.append(fire)
			DeepPieces._all[StringName("things/" + key)] = piece
			var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
			lot.things.uv2.append(Vector2(0.5, 0.5))  # of what was laid before it
			lot.put(key, Vector3(3.0, 0.5, 4.0), true)
			var lit: Array[float] = []
			for u: Vector2 in lot.things.uv2.slice(1):
				lit.append(u.y)
			var of_fire: bool = burns and key not in [&"pots1", &"niche0"]
			check_eq(lot.things.uv2[0], Vector2(0.5, 0.5), "%s: what was there before stays as it was" % key)
			if not of_fire:
				check(lit.all(func(v: float) -> bool: return is_equal_approx(v, 0.4)), "%s, a fire %s: as its picture has it (%s)" % [key, burns, lit])
				continue
			check(lit[0] >= lit[1] and lit[1] > lit[2] and lit[2] > lit[3] and lit[3] >= 2.0 and lit[0] < 4.0 and lit[1] > 2.7, "%s: the nearer the fire the more of its light, and within the shader's marks (%s)" % [key, lit])
	DeepPieces._all.assign(kept)
	check((load("res://view3d/deep/things.gdshader") as Shader).code.contains("HOT * pow(max(UV2.y - 2.0, 0.0), 2.0) * blink * step(1.5, look_dots)"), "its own fire's light is for whole dots alone")


## With the ground turned what is round stands across the picture, seen where it stood and no farther back than that, its fire before it, mirrored too; the rest stands
## along the map's row.
func _check_faces() -> void:
	var kept: Dictionary = DeepPieces._all.duplicate()
	for key: StringName in [&"brazier", &"torch1", &"pots1", &"chain0"] as Array[StringName]:
		var piece: DeepPieces.Piece = DeepPieces.Piece.new()
		_card(piece, Rect2(-0.3, 0.0, 0.6, 1.4), 0.27)
		_burn(piece, Vector3(0.1, 1.16, 0.29))
		var shade: DeepPieces.Shade = DeepPieces.Shade.new()
		shade.at = Vector3(0.0, 0.0, 0.27)
		piece.shades.append(shade)
		DeepPieces._all[StringName("things/" + key)] = piece
		for mirrored: bool in [false, true] as Array[bool]:
			for turned: bool in [false, true] as Array[bool]:
				var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
				lot.turned = turned
				lot.put(key, Vector3(5.0, 0.25, 7.0), mirrored)
				var what: String = "%s, mirrored %s, turned %s" % [key, mirrored, turned]
				_check_faced(lot, 0, Vector3(5.0, 0.95, 7.27), 0.3, float(turned and key != &"chain0"), mirrored, what)
				_check_before_it(lot, 0, Vector3(5.0, 1.41, 7.27), 0.1, 0.3, turned and key != &"chain0", mirrored, what)
				check(lot.shades[0].at.is_equal_approx(Vector3(5.0, 0.25, 7.27)), "%s: its shade lies on the floor (%s)" % [what, lot.shades[0].at])
	# the shrine: the cloth down its front, a block of it, the idol, a skull, candles that stand before that and as wide again to the left, two more, a bowl
	var shrine: DeepPieces.Piece = DeepPieces.Piece.new()
	_card(shrine, Rect2(-0.3, 0.2, 0.6, 0.7), 0.33)
	_card(shrine, Rect2(-1.0, 0.0, 2.0, 0.2), 0.60)
	shrine.tint[6].a = 1.0
	_card(shrine, Rect2(-0.7, 0.9, 1.4, 2.0), 0.06)
	_card(shrine, Rect2(-0.8, 0.9, 0.6, 0.5), 0.14)
	_card(shrine, Rect2(-1.0, 0.9, 0.6, 0.5), 0.10)
	_card(shrine, Rect2(0.3, 0.9, 0.4, 0.5), 0.12)
	_card(shrine, Rect2(0.4, 0.9, 0.6, 0.5), 0.12)
	_card(shrine, Rect2(0.9, 1.0, 0.5, 0.5), 0.51)
	_burn(shrine, Vector3(-0.6, 1.2, 0.12))
	_burn(shrine, Vector3(1.15, 1.3, 0.53))
	DeepPieces._all[&"things/shrine"] = shrine
	for turned: bool in [false, true] as Array[bool]:
		var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
		lot.turned = turned
		lot.put(&"shrine", Vector3.ZERO)
		var what: String = "the shrine, turned %s: " % turned
		var all: float = float(turned)
		_check_faced(lot, 0, Vector3(0.0, 0.55, 0.33), 0.3, 0.0, false, what + "its cloth")
		_check_faced(lot, 6, Vector3(0.0, 0.1, 0.60), 1.0, 0.0, false, what + "its block")
		_check_faced(lot, 12, Vector3(0.0, 1.9, 0.06), 0.7, all * 0.5, false, what + "its idol")
		_check_faced(lot, 18, Vector3(-0.5, 1.15, 0.14), 0.3, all, false, what + "its skull", all * 0.3)
		_check_faced(lot, 24, Vector3(-0.7, 1.15, 0.10), 0.3, all, false, what + "its candles", all * 0.3)
		_check_faced(lot, 42, Vector3(1.15, 1.25, 0.51 - all * 0.21), 0.25, all, false, what + "its bowl, on the middle of its post", all * 0.3)
		_check_before_it(lot, 0, Vector3(-0.7, 1.2, 0.10), 0.1, 0.3, turned, false, what + "its candles", all * 0.3)
		_check_before_it(lot, 1, Vector3(1.15, 1.3, 0.51 - all * 0.21), 0.0, 0.25, turned, false, what + "its bowl", all * 0.3)
	# broken: a heap of skulls, the idol that fell
	var broken: DeepPieces.Piece = DeepPieces.Piece.new()
	_card(broken, Rect2(-1.3, 0.0, 1.0, 0.8), 1.16)
	_card(broken, Rect2(-0.6, 0.0, 1.6, 1.6), 0.52)
	for i: int in range(6, 12):
		broken.normal[i] = Vector3(0.974, -0.226, 0.0).normalized()
	DeepPieces._all[&"things/shrine_broken"] = broken
	var ruin: DeepLot = DeepLot.new(Vector2i.ZERO)
	ruin.turned = true
	ruin.put(&"shrine_broken", Vector3.ZERO)
	_check_faced(ruin, 0, Vector3(-0.8, 0.4, 1.16), 0.5, 1.0, false, "the broken shrine's heap")
	check(ruin.things.at.slice(6) == broken.at.slice(6) and ruin.things.normal.slice(6) == broken.normal.slice(6), "the idol that fell lies as it fell (%s)" % [ruin.things.at.slice(6)])
	_check_body()
	DeepPieces._all.assign(kept)
	var flame: String = (load("res://view3d/deep/flame.gdshader") as Shader).code
	check(flame.contains("max(-at.x * look_turn.y, 0.0) * 1.7 / 32.0"), "its right side, which goes back, is drawn nearer")
	check((load("res://view3d/deep/things.gdshader") as Shader).code.contains("before * sign(before.x + before.z) * n.z"), "a carving's front is the side toward the camera")
	check(flame.contains("vec3(at.x * look_turn.x, at.y, at.x * look_turn.y) / 32.0"), "a flame stands across the picture too")
	check(flame.contains("look_dots > 1.5 ? 0.35 + 0.75 * y : 0.5 + 1.1 * y") and flame.contains("float foot = look_dots > 1.5 ?"), "a flame is as it was in the older look")
	var p: DeepPlan = DeepPlan.new(_dungeon(MAPS[0], 3), null, DeepPlan.Buried.new())
	for turned: bool in [false, true] as Array[bool]:
		p.turned = turned
		var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
		DeepThings.new(p, lot)
		check_eq(lot.turned, turned, "a square of the map knows how it is looked at")


## What Cards3D stands there of a shrine is turned as the lot is that has its fires.
func _check_body() -> void:
	for turned: bool in [false, true] as Array[bool]:
		var deep: Deep3D = Deep3D.new()
		deep.plan = DeepPlan.new(_dungeon(MAPS[0], 3), null, DeepPlan.Buried.new())
		deep.plan.turned = turned
		deep._mats[&"things"] = null
		var its: PackedVector3Array = deep.body(&"shrine").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
		lot.turned = turned
		lot.put(&"shrine", Vector3.ZERO)
		check(its == lot.things.at, "the shrine's body, turned %s" % turned)
		deep.free()


const TOWARD: Vector3 = Vector3(0.61237, 0.5, 0.61237)  ## the camera, which looks down by 30 degrees from the south-east


func _card(piece: DeepPieces.Piece, r: Rect2, z: float) -> void:
	for c: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)] as Array[Vector2]:
		piece.at.append(Vector3(r.position.x + c.x * r.size.x, r.position.y + c.y * r.size.y, z))
		piece.normal.append(Vector3.RIGHT)
		piece.uv.append(Vector2.ZERO)
		piece.uv2.append(Vector2.ZERO)
		piece.tint.append(Color(0.5, 0.5, 0.5, 0.0))


func _burn(piece: DeepPieces.Piece, at: Vector3) -> void:
	var fire: DeepPieces.Fire = DeepPieces.Fire.new()
	fire.at = at
	piece.fires.append(fire)


## The picture whose corners begin at `from`: `half` wide to each side of `middle`, across the picture or along the row, and as seen from the camera there.
func _check_faced(lot: DeepLot, from: int, middle: Vector3, half: float, faces: float, mirrored: bool, what: String, nearer: float = 0.0) -> void:
	var along: Vector3 = Vector3(cos(faces * PI / 4.0), 0.0, -sin(faces * PI / 4.0)) * (-1.0 if mirrored else 1.0)
	check(lot.things.normal[from].is_equal_approx(along), "%s: its carving goes with it (%s)" % [what, lot.things.normal[from]])
	for i: int in range(from, from + 6):
		var p: Vector3 = lot.things.at[i]
		var right: float = half if [1, 2, 4].has(i - from) else -half
		var flat: Vector3 = Vector3(middle.x, p.y, middle.z) + along * right
		var off: float = (p.x - flat.x) / TOWARD.x
		flat.y = p.y - off * TOWARD.y
		check(p.distance_to(flat + TOWARD * off) < 0.001 and off > nearer - 0.001 and off < nearer + half * 1.2 and p.z > middle.z + nearer * TOWARD.z - 0.001, "%s: corner %d is seen where it is to be, nearer by %.3f (%s)" % [what, i, off, p])
	var high: float = (lot.things.at[from + 1] - lot.things.at[from + 2]).y
	check(is_equal_approx((lot.things.at[from + 1] - lot.things.at[from + 2]).length(), high), "%s: it stands upright" % what)


## Fire `n` of it, `right` of the middle of a picture `half` wide to each side, is 0.02 before that, and as much nearer as the picture is there.
func _check_before_it(lot: DeepLot, n: int, middle: Vector3, right: float, half: float, faces: bool, mirrored: bool, what: String, more: float = 0.0) -> void:
	var way: float = -right if mirrored else right
	var at: Vector3 = middle + (Vector3(1, 0, -1).normalized() * way + Vector3(1, 0, 1).normalized() * 0.02 if faces else Vector3(way, 0.0, 0.02))
	var nearer: float = more + ((half + way) / 2.0 * 1.1547 if faces else 0.0)
	check(lot.fires[n].at.distance_to(at + TOWARD * nearer) < 0.001, "%s: its fire is before it (%s, not %s)" % [what, lot.fires[n].at, at + TOWARD * nearer])


func _check_files() -> void:
	var looks: Array[DeepLook.Which] = [DeepLook.Which.FIRST, DeepLook.Which.SECOND]
	if DeepLook.has_third():
		looks.append(DeepLook.Which.THIRD)
	for which: DeepLook.Which in looks:
		for f: String in DeepLook.new(which).paths():
			check(ResourceLoader.exists(f), "%s is there" % f)
	for sort: StringName in DeepCut.FIRST:
		var r: Rect2 = DeepCut.picture(sort, DeepCut.MANY[sort].x - 1)
		check(r.has_area() and Rect2(Vector2.ZERO, DeepCut.SIZE).encloses(r), "the last picture of %s lies in the atlas (%s)" % [sort, r])
	for which: DeepLook.Which in looks:
		var look: DeepLook = DeepLook.new(which)
		check(look.own("stones").get_size() == DeepCut.SIZE, "the stones' atlas is as large as the walls' cutter thinks")


## Any map of the generator: a lamp for each torch and on no floor, the stairs, the pillars, and nobody's floor under rock.
func _check_map(map: int, s: int) -> void:
	var what: String = "map %d seed %d" % [map, s]
	var d: WorldData = _dungeon(map, s)
	var w: DeepWork = _work(map, s, d)
	var p: DeepPlan = w.plan
	var torches: int = 0
	var wrong: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			torches += int(d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_WALL_TORCH)
			wrong += int(p.rock(x, y) != Walls.is_wall(d, c)) + int((p.kind(x, y) == DeepPlan.Kind.FOOT) != Walls.is_face(d, c))
	check_eq(wrong, 0, "%s: rock is rock and a strip under a face is one" % what)
	check_eq(p.lamps.size(), torches, "%s: a lamp for every torch" % what)
	var lit: int = 0
	for l: DeepLot in w.lots.values():
		lit += l.lamps.size()
	check(lit >= torches, "%s: they burn (%d of %d)" % [what, lit, torches])
	var edge: int = 0
	var other: int = 0
	for l: DeepLot in w.lots.values():  # the upper edge of a broken face is told to the shader, of nothing else
		for i: int in l.cut.solid.uv2.size():
			if l.cut.solid.uv2[i].y > 0.0:
				edge += int(l.cut.solid.uv2[i].y == 1.0)
				other += int(l.cut.solid.uv[i].y * DeepCut.SIZE.y < DeepCut.RAW_ROW - 0.5 or l.cut.solid.uv[i].y * DeepCut.SIZE.y > 962.5)
	check(edge > 0 and other == 0, "%s: broken faces have an upper edge (%d corners, %d of other stones)" % [what, edge, other])
	check(p.stairs.has_area(), "%s: the way out" % what)
	check(p.pillars.is_empty() == (d.map_id == Config.MAP_DUNGEON3) and p.pillars.all(func(c: Vector2i) -> bool: return not p.rock(c.x, c.y)), "%s: the pillars stand on floor" % what)


static func _sum(w: DeepWork) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for k: Vector2i in w.lots:
		var l: DeepLot = w.lots[k]
		var parts: Array = [l.lamps.size()]
		for b: DeepBag in [l.cut.solid, l.cut.cards, l.cut.dim, l.sheet, l.floor_bag, l.things] as Array[DeepBag]:
			parts.append_array([b.at, b.normal, b.uv, b.tint, b.index])
		out[k] = hash(parts)
	return out


## What lies on the floors of the second one's rooms: nothing where the saint is, no heap where people go.
func _check_spots(s: int) -> void:
	var w: DeepWork = _work(Config.MAP_DUNGEON2, s, _dungeon(Config.MAP_DUNGEON2, s))
	var p: DeepPlan = w.plan
	check(p.boss_room >= 0, "seed %d: the saint has a room" % s)
	var worn: int = 0
	for t: DeepSpots.Spot in p.spots.all:
		var c: Vector2i = Vector2i(t.at.floor())
		worn += int(t.what == DeepSpots.What.WORN)
		check(not p.rooms[p.boss_room].has_point(c), "seed %d: %s not in the saint's room" % [s, c])
	check(not p.spots.by_tile.is_empty() and worn > 0, "seed %d: there is something to see (%d, %d worn)" % [s, p.spots.by_tile.size(), worn])
	for c: Vector2i in p.spots.by_tile:
		check(p.made_open(c.x, c.y) and not p.held(c.x, c.y) and w.ways.way[(c.y * DeepWays.PER + 2) * p.size.x * DeepWays.PER + c.x * DeepWays.PER + 2] < DeepSpots.WAY,
			"seed %d: %s on free floor, in nobody's way" % [s, c])


## Rock taken away here and there, a torch and a wall put down, land gone bad: in steps, and all at once in a new picture.
func _check_dug(map: int) -> void:
	var d: WorldData = _dungeon(map, 3)
	var w: DeepWork = _work(map, 3, d)
	w.plan.changed()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for blow: int in 14:
		var at: Vector2i = Vector2i(rng.randi_range(4, d.size.x - 5), rng.randi_range(4, d.size.y - 5))
		for i: int in 5:
			var c: Vector2i = at + Vector2i(i, blow % 3)
			if Walls.is_wall(d, c) and Walls.kind_at(d, c) != Walls.KIND_BEDROCK:
				d.set_value(WorldData.Layer.WALL, c, 0)
				d.set_value(WorldData.Layer.ORE, c, 0)
			elif blow % 4 == 0 and not Walls.is_face(d, c):
				d.set_value(WorldData.Layer.CORRUPTION, c, 1)
		var cells: Array[Vector2i] = w.plan.changed()
		w.begin(cells)
		var waited: int = 0
		while w.step != DeepWork.Step.IDLE and waited < 5000:
			w.follow()
			OS.delay_msec(1)
			waited += 1
		check(waited < 5000, "map %d, blow %d: built" % [map, blow])
	var again: DeepWork = _work(map, 3, d)
	# What the dungeon was made as is remembered (DeepPlan): a new picture asks the generator for it, as a loaded game does.
	var had: Dictionary[Vector2i, int] = _sum(w)
	var want: Dictionary[Vector2i, int] = _sum(again)
	var other: Array[Vector2i] = want.keys().filter(func(k: Vector2i) -> bool: return want[k] != had.get(k, 0))
	check(other.is_empty(), "map %d: dug piece by piece is dug at once (%d of %d squares differ: %s)" % [map, other.size(), want.size(), other.slice(0, 5)])
	check(w.ask.get_data() == again.ask.get_data() and w.more.get_data() == again.more.get_data(), "map %d: its floor too" % map)
	check(w.land.picture.get_data() == again.land.picture.get_data(), "map %d: and the light over the rock" % map)


## Ore in rock with a floor to its north alone is still to be seen: on the edge the eye finds, never under the rock before it.
func _check_crests(map: int) -> void:
	var d: WorldData = _dungeon(map, SEEDS[0])
	var w: DeepWork = _work(map, SEEDS[0], d)
	var veins: DeepVeins = DeepVeins.new(DeepCut.new(w.plan, w.shape))
	var n: int = 0
	var hidden: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			if w.plan.ore(x, y) == 0 or not DeepVeins.on_crest(w.plan, x, y):
				continue
			n += 1
			for i: int in range(1, DeepVeins.CREST_LUMPS + 1):
				var at: Vector3 = veins._crest(x, y, i)
				var seen: float = at.y - at.z * DeepLand.SLOPE
				for v: int in DeepVeins.CREST_BEFORE + 1:
					if not w.plan.rock(x, y + v):
						break
					var top: Vector3 = w.shape.top(w.shape.tops(x, y + v), x, y + v, i, DeepShape.NET)
					hidden += int(top.z > at.z and top.y - top.z * DeepLand.SLOPE > seen + DeepVeins.CREST_NEAR + 0.01)
	check(n > 0, "map %d: there is ore on a crest" % map)
	check_eq(hidden, 0, "map %d: ore on a crest behind higher rock" % map)


## Hewn stones reach over the broken rock that stands beside them, no two courses alike and never over nothing; the rest of the wall is as it is without that.
func _check_teeth(map: int) -> void:
	var d: WorldData = _dungeon(map, SEEDS[0])
	var w: DeepWork = _work(map, SEEDS[0], d)
	var plan: DeepPlan = w.plan
	var toothed: int = 0
	var far: int = 0
	var over_nothing: int = 0
	var straight: int = 0
	var above: int = 0
	var too_high: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST] as Array[DeepCut.Facing]:
				var cut: DeepCut = DeepCut.new(plan, w.shape)
				if not cut.hewn(x, y, side):
					continue
				var mason: DeepMason = DeepMason.new(cut)
				var s0: int = x if DeepCut.across(side) else y
				var way: Vector2i = DeepCut.along(side)
				mason.wall(x, y, side, DeepCut.plane_of(x, y, side), s0, 0.0)
				for back: int in [1, 2] as Array[int]:  # a stone is laid with the tile it begins in
					var b: Vector2i = Vector2i(x, y) - way * back
					if not cut.hewn(b.x, b.y, side):
						break
					mason.wall(b.x, b.y, side, DeepCut.plane_of(b.x, b.y, side), s0 - back, 0.0)
				var own: Vector2 = cut.edge(x, y, side)
				for e: int in [-1, 1] as Array[int]:
					var c: Vector2i = Vector2i(x, y) + way * e
					var broken: bool = mason._broken(s0 + e, DeepMason.ROW * DeepMason.DOT)
					if cut.hewn(c.x, c.y, side):
						continue
					var ends: Dictionary[int, bool] = {}
					var rock: Vector2 = cut.edge(c.x, c.y, side)
					for p: Vector3 in cut.solid.at:
						var out: float = ((p.x if DeepCut.across(side) else p.z) - s0 - (1.0 if e > 0 else 0.0)) * e
						if out > 0.001:
							ends[roundi(out / DeepMason.DOT)] = true
							above += int(p.y > minf(rock.x, rock.y) + 0.02)
					if broken:
						too_high += int(mason._broken(s0 + e, minf(rock.x, rock.y) + 0.1))  # no wall of these maps stands higher than the ore in it: one that is dug may
						toothed += int(ends.size() > 1)
						straight += int(minf(minf(rock.x, rock.y), minf(own.x, own.y)) > 2.0 and ends.keys().all(func(dots: int) -> bool: return dots <= DeepMason.TEETH[0].y))
					else:
						over_nothing += int(not ends.is_empty() and not plan.rock(c.x, c.y))
					for dots: int in ends:
						far += int(dots > DeepMason.TEETH[1].y)
	check(toothed > 4, "map %d: stones of more than one length reach over the broken rock beside them (%d walls)" % [map, toothed])
	check_eq(over_nothing, 0, "map %d: no stone hangs where no rock is" % map)
	check_eq(far, 0, "map %d: none reaches into the ore" % map)
	check_eq([straight, above, too_high], [0, 0, 0], "map %d: walls beside high broken rock whose stones all end short, stones over the top of it, and rock that would hold them" % map)


## A hewn wall whose height changes is stone all over, right up to its coping, and none is past it. Where one climbs away from who looks there was a black hole
## between its last whole row and the slope, and in the second dungeon one a stone wide where a wall goes up by a course. Asked of a point every other dot of a
## face, of the stones that stand before the rock itself (DeepMason._behind). None is turned away, and of those of an east wall, all in one plane, no two lie on
## each other. `dug`: with holes two tiles behind the east walls, each a dip a tile long in them.
func _check_climbs(map: int, dug: bool) -> void:
	var d: WorldData = _dungeon(map, SEEDS[2])
	var where: String = "map %d%s" % [map, ", dug" if dug else ""]
	var plan: DeepPlan = DeepPlan.new(d, null, DeepPlan.Buried.new())
	plan.turned = true
	var shape: DeepShape = DeepShape.new(plan, Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
	shape.lay(Rect2i(Vector2i.ZERO, plan.size), false)
	if dug:
		var high: DeepCut = DeepCut.new(plan, shape)
		var holes: Array[Vector2i] = []
		for y: int in range(4, plan.size.y - 4, 5):
			for x: int in range(4, plan.size.x - 1):
				if plan.rock(x - 2, y) and range(-2, 3).all(func(k: int) -> bool:
						return high.hewn(x, y + k, DeepCut.Facing.EAST) and minf(high.edge(x, y + k, DeepCut.Facing.EAST).x, high.edge(x, y + k, DeepCut.Facing.EAST).y) > 2.0):
					holes.append(Vector2i(x - 2, y))
		for c: Vector2i in holes:
			d.set_value(WorldData.Layer.WALL, c, 0)
			d.set_value(WorldData.Layer.ORE, c, 0)
		check(holes.size() > 3, "%s: %d holes" % [where, holes.size()])
		plan = DeepPlan.new(d, null, DeepPlan.Buried.new())
		plan.turned = true
		shape = DeepShape.new(plan, Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
		shape.lay(Rect2i(Vector2i.ZERO, plan.size), false)
	var climbs: int = 0
	var bare: Dictionary[Vector3i, int] = {}
	var past: Dictionary[Vector3i, int] = {}
	var away: int = 0
	var aslant: int = 0
	var twice: Dictionary[Vector3i, int] = {}
	var faces_: int = 0
	for y: int in plan.size.y:
		for x: int in plan.size.x:
			for side: DeepCut.Facing in [DeepCut.Facing.EAST, DeepCut.Facing.SOUTH] as Array[DeepCut.Facing]:
				var cut: DeepCut = DeepCut.new(plan, shape)
				if not cut.hewn(x, y, side) or plan.by_the_arch(x, y) or cut.over_stairs(x, y):
					continue
				var l: Vector2 = cut.edge(x, y, side)
				var way: Vector2i = DeepCut.along(side)
				var level: bool = true
				for by: int in [-1, 0, 1] as Array[int]:
					var c: Vector2i = Vector2i(x, y) + way * by
					level = level and (not cut.hewn(c.x, c.y, side) or cut.edge(c.x, c.y, side).is_equal_approx(Vector2.ONE * l.x))
				if level:
					continue  # as high as those beside it
				faces_ += 1
				climbs += int(absf(l.x - l.y) > 0.1)
				var steps: bool = side == DeepCut.Facing.EAST and absf(l.x - l.y) > DeepMason.SLOPES
				var mason: DeepMason = DeepMason.new(cut)
				var s0: int = x if DeepCut.across(side) else y
				for by: int in range(-4, 2):  # a stone is laid with the tile it begins in, and some are three tiles long
					var c: Vector2i = Vector2i(x, y) + way * by
					if cut.hewn(c.x, c.y, side):
						mason.wall(c.x, c.y, side, DeepCut.plane_of(x, y, side), s0 + by, 0.0)
				var before: float = DeepCut.plane_of(x, y, side) + DeepMason.DOT * 0.5
				var faces: Array[PackedVector2Array] = []
				for q: int in range(0, cut.solid.at.size(), 4):
					var face: PackedVector2Array = []
					for k: int in 4:
						var p: Vector3 = cut.solid.at[q + k]
						if (p.z if DeepCut.across(side) else p.x) < before:
							break
						face.append(Vector2((p.x if DeepCut.across(side) else p.z) - s0, p.y))
					if face.size() == 4 and absf(face[0].x - face[2].x) > 0.001:
						faces.append(face)
				for t: int in range(0, cut.solid.index.size(), 3):
					var p: Vector3 = cut.solid.at[cut.solid.index[t]]
					var turn: Vector3 = (cut.solid.at[cut.solid.index[t + 1]] - p).cross(cut.solid.at[cut.solid.index[t + 2]] - p)
					away += int(cut.solid.normal[cut.solid.index[t]].dot(DeepCut.OUT[side]) > 0.9 and turn.dot(DeepCut.OUT[side]) > 0.0)
				if side == DeepCut.Facing.EAST:
					for q: int in range(0, cut.solid.at.size(), 4):
						if range(4).all(func(k: int) -> bool: return cut.solid.normal[q + k].y > 0.9) and absf(cut.solid.at[q].y - cut.solid.at[q + 2].y) > 0.001:
							aslant += 1
					var flush: Array[PackedVector2Array] = []
					for q: int in range(0, cut.solid.at.size(), 4):
						if range(4).all(func(k: int) -> bool: return absf(cut.solid.at[q + k].x - DeepCut.plane_of(x, y, side) - DeepMason.DOT) < 0.0001):
							flush.append(PackedVector2Array(range(4).map(func(k: int) -> Vector2: return Vector2(cut.solid.at[q + k].z, cut.solid.at[q + k].y) / DeepMason.DOT)))
					for i: int in flush.size():
						for j: int in i:
							for both: PackedVector2Array in Geometry2D.intersect_polygons(flush[i], flush[j]):
								if _area(both) > 1.0:
									twice[Vector3i(x, y, side)] = twice.get(Vector3i(x, y, side), 0) + 1
				for i: int in range(1, 32, 2):
					var along: float = (i + 0.37) * DeepMason.DOT
					var top: float = lerpf(l.x, l.y, along)
					var highest: float = top + 6.0 * DeepMason.DOT
					if steps:  # an east wall that climbs is as high as its one end up to where it is broken, and from there as its other
						var least: float = DeepMason.LAST * DeepMason.DOT
						var ends: Vector2 = Vector2(maxf(l.x, least), maxf(l.y, least))
						top = ends.x if i < DeepMason.BREAKS.x else ends.y if i > DeepMason.BREAKS.y else minf(ends.x, ends.y)
						highest = (maxf(ends.x, ends.y) if i >= DeepMason.BREAKS.x and i <= DeepMason.BREAKS.y else top) + 3.0 * DeepMason.DOT
						if not _covered(faces, Vector2(along, top + 0.3 * DeepMason.DOT)):  # its coping
							bare[Vector3i(x, y, side)] = bare.get(Vector3i(x, y, side), 0) + 1
					for j: int in range(1, int(top / DeepMason.DOT), 2):
						if not _covered(faces, Vector2(along, (j + 0.41) * DeepMason.DOT)):
							bare[Vector3i(x, y, side)] = bare.get(Vector3i(x, y, side), 0) + 1
					if side == DeepCut.Facing.EAST and _covered(faces, Vector2(along, highest)):
						past[Vector3i(x, y, side)] = past.get(Vector3i(x, y, side), 0) + 1
	check(climbs > 8 and faces_ > climbs + 8, "%s: there are walls that climb (%d of %d)" % [where, climbs, faces_])
	check(bare.is_empty(), "%s: walls with places that have no stone, and how many: %s" % [where, bare])
	check(past.is_empty(), "%s: east walls with stones past their coping: %s" % [where, past])
	check(twice.is_empty(), "%s: east walls with a stone on a stone: %s" % [where, twice])
	check_eq(away, 0, "%s: faces of stones that are turned away" % where)
	check_eq(aslant, 0, "%s: stones of an east wall whose top is a slope, a way up" % where)


static func _area(of: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in of.size():
		sum += of[i].cross(of[(i + 1) % of.size()])
	return absf(sum) / 2.0


static func _covered(faces: Array[PackedVector2Array], p: Vector2) -> bool:
	for face: PackedVector2Array in faces:
		if Geometry2D.point_is_inside_triangle(p, face[0], face[1], face[2]) or Geometry2D.point_is_inside_triangle(p, face[0], face[2], face[3]):
			return true
	return false


## Two strips of a broken face share the column between them: what the one's ends at, the other's begins with, point for point. Else the void shows through.
func _check_no_slits(map: int) -> void:
	var d: WorldData = _dungeon(map, SEEDS[0])
	var w: DeepWork = _work(map, SEEDS[0], d)
	var begins: Dictionary[Vector3i, Dictionary] = {}
	var ends: Dictionary[Vector3i, Dictionary] = {}
	for y: int in d.size.y:
		for x: int in d.size.x:
			for side: DeepCut.Facing in [DeepCut.Facing.SOUTH, DeepCut.Facing.EAST] as Array[DeepCut.Facing]:
				var cut: DeepCut = DeepCut.new(w.plan, w.shape)
				var u: Vector2i = Vector2i(x, y) + DeepShape.STEPS[side]
				if not w.plan.rock(x, y) or w.plan.rock(u.x, u.y) or cut.hewn(x, y, side):
					continue
				var s0: int = x if DeepCut.across(side) else y
				var plane: float = DeepCut.plane_of(x, y, side)
				DeepWalls.new(cut)._broken(x, y, side, w.shape.tops(x, y), plane, s0, false)
				var at: PackedVector3Array = cut.solid.at
				for q: int in range(0, at.size(), 4):
					var middle: Vector3 = (at[q] + at[q + 1] + at[q + 2] + at[q + 3]) / 4.0
					var k: int = floori((middle.x if DeepCut.across(side) else middle.z) * 4.0)
					_note_edge(begins, Vector3i(side, roundi(plane), k), at[q], at[q + 3])
					_note_edge(ends, Vector3i(side, roundi(plane), k + 1), at[q + 1], at[q + 2])
	var shared: int = 0
	var slits: int = 0
	for c: Vector3i in begins:
		if ends.has(c):
			shared += 1
			slits += int(begins[c] != ends[c])
	check(shared > 20, "map %d: broken faces were looked at (%d columns)" % [map, shared])
	check_eq(slits, 0, "map %d: columns that the strips beside them break at other points" % map)


func _note_edge(all: Dictionary[Vector3i, Dictionary], c: Vector3i, low: Vector3, high: Vector3) -> void:
	if low.is_equal_approx(high):
		return
	if not all.has(c):
		all[c] = {}
	all[c][[low.snappedf(0.001), high.snappedf(0.001)]] = true


## In a function of its own: the engine keeps what an expression passed through until the function it is in ends.
static func _plan_of(w: DeepWork) -> WeakRef:
	return weakref(w.plan)


## A session's guest knows the boss's room from the snapshot (BossFight.Site): its picture is the host's.
func _check_guest(map: int) -> void:
	var s: int = SEEDS[1]
	var d: WorldData = _dungeon(map, s)
	var mine: BossRoom.Layout = _lair(map, s)
	var site: BossFight.Site = BossFight.Site.new()
	site.room = mine.room
	site.home = mine.home_tile
	site.pillars = mine.pillars.duplicate()
	d.boss_site = site
	var theirs: DeepWork = Deep3D.made(d, Deep3D.lair_of(d), DeepPlan.Buried.of(d), Deep3D.relief_of(d), DeepWork.THREADS, true)
	check(theirs.plan.boss_room >= 0, "map %d: a guest knows the boss's room" % map)
	check_eq(_sum(theirs), _sum(_work(map, s, d)), "map %d: a guest's picture is the host's" % map)
	var held: WeakRef = _plan_of(theirs)
	theirs = null
	check(held.get_ref() == null, "map %d: a picture nobody looks at goes" % map)


func _check_shown(map: int) -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--look=old"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(2)
	check(view.delve == null, "none on the surface")
	main.travel(map)
	await await_frames(4)
	var delve: Deep3D = view.delve
	if delve == null:
		fail("map %d: it is not drawn" % map)
		return
	check(DeepWarn.tells and view.relics == null and view.drips == null and view.cave == delve, "map %d: its own warnings, no old relics" % map)
	var here: Vector2 = main.player.position
	var under: Vector2 = view.ground_under(view.on_screen(here))
	check(under.distance_to(here) < 2.0 * Config.TILE, "map %d: the mouse finds the ground (%s, not %s)" % [map, under, here])
	_check_over(main, view)
	await _check_calm(main, view, map)
	_check_hit(delve)
	_check_whole(view, map)
	_check_stars(main, view, delve)
	await _check_edit(main, delve)
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(BossFightView.moved(Vector2(0, 500), 14.0) == Vector2.ZERO, "map %d: and nothing is moved up there" % map)
	check(view.delve == null and DeepWarn.tells == (view.warn != null), "map %d: up again, gone with its warnings" % map)
	# down again: the same picture, with what somebody dug there meanwhile
	var at: Vector2i = _a_wall(delve.plan)
	main.worlds[map].apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at, 0))
	main.travel(map)
	await await_frames(3)
	check(view.delve == delve and DeepWarn.tells, "map %d: kept for the next time" % map)
	check(delve.plan.dug(at.x, at.y) and delve.at_rest(), "map %d: with the new hole" % map)
	var fresh: DeepWork = Deep3D.made(delve.data, Deep3D.lair_of(delve.data), DeepPlan.Buried.of(delve.data), Deep3D.relief_of(delve.data), DeepWork.THREADS, true)
	check(_sum(fresh) == _sum(delve.work), "map %d: as if built anew" % map)
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	main.queue_free()
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE


## The shadows of the light he carries have a soft edge where the picture is of whole dots, and the engine's elsewhere.
func _check_own_edge() -> void:
	var was: MapCam = MapCam.now
	for cam: MapCam in [MapCam.MA, MapCam.LAND, MapCam.OLD] as Array[MapCam]:
		MapCam.use(cam)
		var l: DeepLamps = DeepLamps.new(false)
		var plain: OmniLight3D = OmniLight3D.new()
		check_eq(l.own.shadow_blur > plain.shadow_blur * 4.0 and l.own.shadow_opacity < 0.95, cam.dotted, "dotted %s: a soft edge" % cam.dotted)
		check(cam.dotted or l.own.shadow_blur == plain.shadow_blur and l.own.shadow_opacity == plain.shadow_opacity, "dotted %s: as the engine has it" % cam.dotted)
		check(l.own.shadow_opacity > 0.7, "and still a shadow")
		plain.free()
		l.free()
	MapCam.use(was)


## What the lamps give on a card: his own light, the dungeon's lamps and a torch put down are lamps, a boss's fire and a heretic's are not.
func _check_card_light() -> void:
	var l: DeepLamps = DeepLamps.new(false)
	add_node(l)
	var chest: Vector3 = Vector3(0.0, View3D.CHEST, 0.0)
	var paint: ShaderMaterial = ShaderMaterial.new()
	l.follow(Vector3.ZERO, Vector3.ZERO, paint, false)
	var alone: Vector2 = l.on_card(chest)
	check(alone == Vector2.ZERO and View3D.falls(l.own, l.own.position, chest) > 0.5, "in the dark his own light alone (%s)" % alone)
	check(l.own.light_cull_mask & View3D.CARRIER == 0 and l.own.shadow_caster_mask == 0xFFFFFFFF & ~View3D.CARRIER, "it is not on him and throws all shadows but his (%x)" % l.own.shadow_caster_mask)
	var flat: PointLight2D = PointLight2D.new()
	flat.texture = PlaceholderTexture2D.new()
	(flat.texture as PlaceholderTexture2D).size = Vector2.ONE * Config.WALL_TORCH_LIGHT_RADIUS_PX * 2.0
	flat.energy = Config.WALL_TORCH_LIGHT_ENERGY
	for deed: bool in [false, true]:
		l.begin()
		l.also(flat, Vector3(1.0, 1.2, 0.5), deed)
		l.done(DeepLamps.OUT_SEC)
		l.follow(Vector3.ZERO, Vector3.ZERO, paint, false)
		var lit: Vector2 = l.on_card(chest)
		check(l.shining == 1 and (lit.y > 0.2 if deed else lit.y == 0.0 and lit.x > 0.2), "beside a fire, a deed: %s (%s)" % [deed, lit])
	l.begin()
	l.of_boss(flat, Vector3(1.0, 0.0, 0.5))
	l.done(DeepLamps.OUT_SEC)
	l.follow(Vector3.ZERO, Vector3.ZERO, paint, false)
	check(l.on_card(chest).y > 0.2, "beside a boss (%s)" % l.on_card(chest))
	var awake: Vector2 = Vector2(l.others[0].force, l.others[0].reach)
	l.begin()
	l.of_boss(flat, Vector3(1.0, 0.0, 0.5), 0.3)
	l.done(0.0)
	check(Vector2(l.others[0].force, l.others[0].reach).is_equal_approx(awake * Vector2(0.3, 1.0)), "asleep it burns lower at once, and reaches as far (%s)" % awake)
	flat.free()
	l.queue_free()


## Every player shows DEEP_LEAST to DEEP_MOST of light and all of a deed; the lamps stay as they are. What he carries himself is no lamp: with eight friends the
## walls' own still burn.
func _check_calm(main: Main, view: View3D, map: int) -> void:
	var card: Cards3D.Card = view.cards._of[main.player]
	var lamps: DeepLamps = view.delve.lamps
	var friend: Player = main.add_ally("miner", false)
	await await_frames(3)
	check(friend.body_light.enabled and view.cards.lights().has(friend.body_light) and not [main.player, friend].any(func(p: Player) -> bool: return lamps._burns.has(p.body_light.get_instance_id())),
		"map %d: nobody's own light takes a lamp's place" % map)
	for lit: bool in [true, false] as Array[bool]:
		friend.torch_glow = float(lit)
		friend._light_body()
		view.delve.burn(view.world.lighting.torches, view.cards, view.ground, DeepLamps.OUT_SEC)
		check_eq([lamps._burns.has(friend.body_light.get_instance_id()), lamps._burns.has(main.player.body_light.get_instance_id())], [lit, false],
			"map %d: but a torch in a friend's hand is a lamp (%s)" % [map, lit])
	check(is_equal_approx(lamps.own.omni_range, DeepLamps.OWN_REACH), "map %d: it reaches as far as it should (%.2f)" % [map, lamps.own.omni_range])
	check(card.mesh.layers == View3D.CARRIER and view.cards._of[friend].mesh.layers == 1, "map %d: his own light passes him by, not the friend" % map)
	for c: Cards3D.Card in [card, view.cards._of[friend]] as Array[Cards3D.Card]:
		view._calm_folk()
		var some: Vector2 = view.light_on(c.at, [], {}, INF, true, c == card)
		var body: Vector3 = c.mesh.get_instance_shader_parameter(&"body")
		check(body.is_equal_approx(View3D.bears((some.x + some.y) * view.lift)) and (body.x > 0.0) == (some.x < View3D.DEEP_LEAST), "map %d: in the dark he shows himself (%s, %s)" % [map, some, body])
	_check_own(main, view, map)
	var by_him: DeepLamps.Lamp = DeepLamps.Lamp.new(view.ground.at(card.at) + Vector3(0.0, 1.0, 1.0), Color.WHITE, 6.0, 9.0)
	lamps.lamps.append(by_him)
	lamps.follow(view.ground.at(card.at), view.ground.at(card.at), ShaderMaterial.new(), false)
	view._calm_folk()
	var has: Vector2 = view.light_on(card.at, [], {}, INF, true, true)
	var calm: float = card.mesh.get_instance_shader_parameter(&"calm")
	check(has.x > View3D.DEEP_MOST and is_equal_approx(calm * has.x, View3D.DEEP_MOST), "map %d: he takes %.2f of %.2f" % [map, calm * has.x, has.x])
	var left: Vector3 = card.mesh.get_instance_shader_parameter(&"body")
	check(left == Vector3.ZERO, "map %d: and needs none of his own there" % map)
	var flash: OmniLight3D = OmniLight3D.new()
	flash.omni_range = 6.0
	flash.light_energy = 5.0
	flash.add_to_group(View3D.DEEDS)
	view.add_child(flash)
	flash.position = view.ground.at(card.at) + Vector3(0.0, 1.5, 1.0)
	view._calm_folk()
	var both: Vector2 = view.light_on(card.at, view.get_tree().get_nodes_in_group(View3D.DEEDS), {}, INF, true, true)
	calm = card.mesh.get_instance_shader_parameter(&"calm")
	check(both.y > 1.0 and is_equal_approx(calm * (both.x + both.y), View3D.DEEP_MOST + both.y), "map %d: and all of a flash (%s)" % [map, both])
	flash.free()
	lamps.lamps.erase(by_him)


## What he carries: a fire armour's is wider, the dead have none, and rock keeps it off a friend.
func _check_own(main: Main, view: View3D, map: int) -> void:
	var me: Player = main.player
	var lamps: DeepLamps = view.delve.lamps
	var feet: Vector3 = view.ground.at(me.position)
	var burn: Callable = func() -> void:
		view.delve.burn(view.world.lighting.torches, view.cards, view.ground, DeepLamps.OUT_SEC)
		lamps.follow(feet, feet, ShaderMaterial.new(), false)
	TorchLight.set_body_light(me.body_light, true)
	burn.call()
	check(lamps.own.omni_range > DeepLamps.OWN_REACH * 1.5, "map %d: a fire armour's reaches farther (%.1f)" % [map, lamps.own.omni_range])
	var fire: float = lamps.own.omni_range
	TorchLight.set_body_light(me.body_light, false, 1.0)
	burn.call()
	var held: float = lamps.own.omni_range
	check(held > DeepLamps.OWN_REACH * 1.3 and is_equal_approx(held, fire), "map %d: a torch's in his hand as far (%.1f, %.1f); weaker than one on the ground: test_torch_held" % [map, held, fire])
	TorchLight.set_body_light(me.body_light, false, 0.5)
	burn.call()
	check(lamps.own.omni_range > DeepLamps.OWN_REACH * 1.1 and lamps.own.omni_range < held * 0.9, "map %d: half up, half the way (%.1f)" % [map, lamps.own.omni_range])
	TorchLight.set_body_light(me.body_light, false)
	me.body_light.enabled = false
	burn.call()
	check(not lamps.own.visible, "map %d: the dead have none" % map)
	me.body_light.enabled = true
	burn.call()
	check(lamps.own.visible and lamps.own.shadow_enabled and is_equal_approx(lamps.own.omni_range, DeepLamps.OWN_REACH), "map %d: who is up again has it again" % map)
	var hidden: int = 0
	for i: int in 60 * 60:
		var from: Vector2 = me.position + Vector2(i % 60 - 30, i / 60 - 30) * Config.TILE
		if hidden > 4:
			break
		if not Movement.can_stand(view.world.data, from):
			continue
		lamps.follow(view.ground.at(from), view.ground.at(from), ShaderMaterial.new(), false)
		for off: Vector2 in [Vector2(3, 0), Vector2(0, 3), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2)] as Array[Vector2]:
			var at: Vector2 = from + off * Config.TILE
			if not Movement.can_stand(view.world.data, at):
				continue
			var chest: Vector3 = view.ground.at(at) + Vector3(0.0, View3D.CHEST, 0.0)
			var sees: Array = View3D.SHADE_AT.map(func(o: float) -> bool: return view.cave.clear(chest + Vector3(o * Ground3D.PX, 0.0, 0.0), lamps.own.position))
			var gets: float = view.light_on(at, []).x - view.light_on(at, [], {}, INF, true, true).x
			var whole: float = View3D.falls(lamps.own, lamps.own.position, chest)
			if whole < 0.02:
				continue
			if not sees.has(true):
				hidden += 1
				check(is_zero_approx(gets), "map %d: rock keeps it off a friend (%.2f of %.2f)" % [map, gets, whole])
			elif not sees.has(false) and i % 50 == 0:
				check(is_equal_approx(gets, whole), "map %d: a friend before him gets it (%.2f of %.2f)" % [map, gets, whole])
	check(hidden > 0, "map %d: and somewhere there is rock between" % map)
	lamps.follow(feet, feet, ShaderMaterial.new(), false)


## A pillar has no hole where the picture is of whole dots: who is behind it shows through (Cards3D._by_pillar). What else breaks has one.
func _check_whole(view: View3D, map: int) -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for at: Vector2i in view.delve.plan.pillars:
		view.cards.follow((Vector2(at) + Vector2(0.5, 0.5)) * Config.TILE)
		for c: Cards3D.Card in view.cards._alive:
			if c.body != null and Cards3D.bodies().has(c.tex) and str(Cards3D.bodies()[c.tex][0]).begins_with("pillar"):
				seen[Vector2i((c.node.position / Config.TILE).floor())] = c.opens == 0.0 and c.body.get_instance_shader_parameter(&"veils") == 0.0
	check_eq(seen.size(), view.delve.plan.pillars.size(), "map %d: every pillar was looked at (%s, %s)" % [map, seen, view.delve.plan.pillars])
	check(not seen.values().has(false), "map %d: none has a hole" % map)
	var broken: Array[Texture2D] = []
	for tex: Texture2D in Cards3D.bodies():
		if str(Cards3D.bodies()[tex][0]) == "shrine_broken":
			broken.append(tex)
	var low: int = 0
	for c: Cards3D.Card in view.cards._alive:
		if low == 0 and not broken.is_empty() and c.body != null and seen.has(Vector2i((c.node.position / Config.TILE).floor())):
			var was: Texture2D = c.of.texture
			c.of.texture = broken[0]
			view.cards._show_body(c)
			low += 1
			check_eq(c.body.get_instance_shader_parameter(&"veils"), 1.0, "what is left of a shrine has a hole, low as it is")
			c.of.texture = was
			view.cards._show_body(c)
			check_eq(c.body.get_instance_shader_parameter(&"veils"), 0.0, "setup: a pillar again")
	check_eq(low, 1, "setup: one was tried")
	var code: String = FileAccess.get_file_as_string("res://view3d/deep/things.gdshader")
	check_has(code, "instance uniform float veils = 1.0;", "what is given none has its hole")
	check_has(code, "(whole < 0.5 && veils > 0.5 || look_dots < 1.5)", "and in any other picture a pillar has it too")


## What a fight draws over the figures lies before its place on the ground, near him and far: a bolt is where it hurts.
func _check_over(main: Main, view: View3D) -> void:
	var cards: Cards3D = view.cards
	var px: float = view.get_viewport().get_visible_rect().size.y / main.camera.get_viewport_rect().size.y * main.camera.zoom.y
	for away: Vector2 in [Vector2.ZERO, Vector2(0, -90), Vector2(30, 60), Vector2(-90, -40)] as Array[Vector2]:
		var at: Vector2 = main.player.position + away
		var drawn: Vector2 = at - Vector2(0.0, Config.SHOT_DRAW_LIFT_PX) + BossFightView.moved(at, Config.SHOT_DRAW_LIFT_PX)
		var shown: Vector2 = view.cam.unproject_position(cards.lies(drawn))
		var there: Vector2 = view.cam.unproject_position(view.ground.at(at, Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise))
		check(shown.distance_to(there) < 1.5 * px, "a bolt %s off is drawn where it is (%.1f px away)" % [away, shown.distance_to(there) / px])


## What lies in the buried room (BuriedRoom) shows once the last of its rock is gone, whichever that is, and is laid out then; not what is built over. In
## the room of seed 2, which two squares share (DeepLot), one dug tile by tile is one dug at once.
func _check_buried() -> void:
	var d: WorldData = _dungeon(Config.MAP_DUNGEON, 2)
	var work: DeepWork = _work(Config.MAP_DUNGEON, 2, d)
	var at: Rect2i = BuriedRoom.site(d)
	if not check(DeepLot.of(at.position) != DeepLot.of(at.end - Vector2i.ONE), "setup: a room in two squares"):
		return
	check_eq(_lying(work), {}, "nothing in the rock")
	var last: Vector2i = at.end - Vector2i(1, 2)
	for c: Vector2i in BuriedRoom.cells(at):
		if c != last:
			d.set_value(WorldData.Layer.WALL, c, 0)
	_dig(work)
	check_eq(_lying(work), {}, "nothing while some of it stands")
	d.set_value(WorldData.Layer.WALL, last, 0)
	_dig(work)
	var relics: Dictionary[Vector2i, int] = BuriedRoom.relics(d)
	check_eq(_lying(work), relics, "all of it once it is open")
	var again: DeepWork = _work(Config.MAP_DUNGEON, 2, d)
	check_eq(_sum(work), _sum(again), "it is laid out as in a new picture")
	var empty: DeepWork = Deep3D.made(d, _lair(Config.MAP_DUNGEON, 2), DeepPlan.Buried.new(), Deep3D.relief_of(d), DeepWork.THREADS, true)
	check(_points(again, 0) > _points(empty, 0) and _points(again, 1) > _points(empty, 1), "on the floor, and the jar stands")
	var pot: Vector2i = relics.find_key(DeepFloor.POT)
	d.set_value(WorldData.Layer.WALL, pot - Vector2i(0, 2), 0)
	_dig(work)
	check(_lying(work) == relics and _points(work, 1) == _points(again, 1), "and with no wall behind it")
	for layer: int in [WorldData.Layer.FLOOR_PIECE, WorldData.Layer.PLACEABLE] as Array[int]:
		d.set_value(layer, pot, 1)
		_dig(work)
		check(not _lying(work).has(pot) and _points(work, 1) < _points(again, 1), "nothing under what is built (layer %d)" % layer)
		d.set_value(layer, pot, 0)
		_dig(work)
		check(_lying(work).has(pot) and _points(work, 1) == _points(again, 1), "and there again without it")


## Whichever of its rock goes last, all that lies there shows: by the plan alone, which needs no art.
func _check_last_dug() -> void:
	for s: int in [1, 2] as Array[int]:
		var made: WorldData = _dungeon(Config.MAP_DUNGEON, s)
		var at: Rect2i = BuriedRoom.site(made)
		if not check(at.has_area(), "setup: seed %d has the room" % s):
			continue
		var relics: Dictionary[Vector2i, int] = BuriedRoom.relics(made)
		for last: Vector2i in BuriedRoom.cells(at):
			var d: WorldData = _dungeon(Config.MAP_DUNGEON, s)
			var plan: DeepPlan = DeepPlan.new(d, null, DeepPlan.Buried.of(d))
			for go: bool in [false, true] as Array[bool]:
				for c: Vector2i in BuriedRoom.cells(at):
					if (c == last) == go:
						d.set_value(WorldData.Layer.WALL, c, 0)
				for c: Vector2i in plan.changed():
					plan.take(c)
				plan.opened()
			check(relics.keys().all(func(c: Vector2i) -> bool: return plan.lies(c.x, c.y) == relics[c]), "seed %d: all of it with %s dug last" % [s, last])


## The rock that rises before a room, as one looks, is seen as rock (rock.gdshader, BEFORE), and not what lies behind one: by its own numbers, over the map of the land.
func _check_before() -> void:
	var code: String = FileAccess.get_file_as_string("res://view3d/deep/rock.gdshader")
	check_has(code, "if (over && look_dots > 1.5) {", "on its tops alone, where the picture is of whole dots")
	var steps: int = code.get_slice("const int BEFORE = ", 1).get_slice(";", 0).to_int()
	var away: float = code.get_slice("const float AWAY = ", 1).get_slice(";", 0).to_float()
	check(steps > 0 and steps < 20 and away > 0.0, "setup: %d steps of %.1f tiles" % [steps, away])
	var back: Vector2 = Vector2(0, -1).rotated(-PI / 4.0)  # up the picture, over the map
	MapCam.use(MapCam.MA)
	check(MapCam.now.on_map(Vector2(0, -1)).is_equal_approx(back) and Vector2(-sin(MapCam.now.yaw), -cos(MapCam.now.yaw)).is_equal_approx(back), "setup: that is the way one looks")
	MapCam.use(MapCam.OLD)
	check_has(code, "behind = vec2(look_turn.y, -look_turn.x) / frame.zw;", "and the way it is asked for")
	check_has(code, "front = max(front, (1.0 - smoothstep(0.0, 0.07 + 0.05 * float(i), texture(land, here + behind * (float(i) * AWAY + grain * 0.5)).a)) * min(1.0, float(BEFORE + 1 - i) / 3.0));", "as it is reckoned below")
	check_has(code, "lit = front * max(mix(FRONT.x, FRONT.y, smoothstep(3.0, 6.0, back)), FRONT.z * crest);", "so much of it is seen")
	check_has(code, "\n\tEMISSION += c.rgb * k * lit * hole_cut(by, c.rgb, at);", "in the stone's own colours, and not where a hole is cut")
	var most: PackedStringArray = code.get_slice("const vec3 FRONT = vec3(", 1).get_slice(")", 0).split(", ")
	check(most.size() == 3 and most[0].to_float() > 0.3 and most[2].to_float() > most[0].to_float() and most[1].to_float() > 0.2, "lighter than what six judges took for a pit, and the crest the lightest (%s)" % [most])
	for map: int in MAPS:
		var plan: DeepPlan = DeepPlan.new(_dungeon(map, 3), null, DeepPlan.Buried.new())
		var land: DeepLand = DeepLand.new(plan)
		land.measure()
		land.paint([])
		var n: Dictionary[bool, int] = {true: 0, false: 0}
		var wrong: Dictionary[bool, int] = {true: 0, false: 0}
		for y: int in plan.size.y:
			for x: int in plan.size.x:
				if not plan.rock(x, y):
					continue
				var shown: float = 0.0
				for i: int in range(1, steps + 1):
					shown = maxf(shown, (1.0 - smoothstep(0.0, 0.07 + 0.05 * i, _in_rock(land, Vector2(x + 0.5, y + 0.5) + back * i * away))) * minf(1.0, (steps + 1 - i) / 3.0))
				var near: bool = false
				var none: bool = true
				for k: int in range(1, 11):
					near = near or k <= 4 and not plan.rock(x - k, y - k)
					for off: int in 25:  # two tiles about the way there: the light's soft side
						none = none and plan.rock(x - k + off % 5 - 2, y - k + off / 5 - 2)
				if near or none:
					n[near] += 1
					wrong[near] += int(shown < 0.5 if near else shown > 0.01)
		check(n[true] > 200 and n[false] > 200, "map %d: rock before a room and rock that is before none (%s)" % [map, n])
		check_eq(wrong, {true: 0, false: 0} as Dictionary[bool, int], "map %d: the one that stays in the dark, and the other that does not" % map)


## Ore in rock that shows who looks none of its faces lies in a heap on the edge one sees, with the ground turned: where the floor is to its north, and where it is to its west.
func _check_heaps() -> void:
	var eye: Vector3 = MapCam.MA.back()
	for map: int in [MAPS[0], MAPS[1], Config.MAP_DUNGEON3] as Array[int]:
		var data: WorldData = _dungeon(map, 8)
		var plan: DeepPlan = DeepPlan.new(data, null, DeepPlan.Buried.new())
		if plan.third:
			continue    # among its columns they lie otherwise: test_deep_third.gd
		plan.turned = true
		var lumpy: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
		for v: int in 256:
			for u: int in 256:
				lumpy.set_pixel(u, v, Color(DeepPlan.hash01(u / 9, v / 9), 0.0, 0.0))
		var shape: DeepShape = DeepShape.new(plan, lumpy)
		shape.measure()
		var all: Rect2i = Rect2i(Vector2i.ZERO, plan.size)
		shape.swell(all)
		shape.lay(all)
		var heaps: Vector2i = Vector2i.ZERO    # with the floor to the north of them, to the west
		var few: int = 0
		var askew: int = 0
		var off: int = 0
		var hidden: int = 0
		var elsewhere: int = 0
		for y: int in plan.size.y:
			for x: int in plan.size.x:
				if plan.ore(x, y) == 0:
					continue
				var cut: DeepCut = DeepCut.new(plan, shape)
				var back: bool = plan.rock(x + 1, y) and plan.rock(x, y + 1) and not (plan.rock(x - 1, y) and plan.rock(x, y - 1))
				if back:
					DeepWalls.new(cut).tile(x, y)    # all there is of it
				else:
					DeepVeins.new(cut).on_top(x, y, shape.tops(x, y))
				var lumps: Array[PackedVector3Array] = []
				for i: int in range(0, cut.cards.at.size(), 4):
					var q: PackedVector3Array = cut.cards.at.slice(i, i + 4)
					var row: float = cut.cards.uv[i + 2].y * DeepCut.SIZE.y
					if q[2].y - q[1].y > 0.1 and row > DeepCut.LUMPS[0].position.y - 1.0 and row < DeepCut.LUMPS[0].end.y + 1.0:
						lumps.append(q)
				if not back:
					elsewhere += int(lumps.size() > (3 if plan.rock(x, y + 1) and not plan.rock(x, y - 1) else 2))
					continue
				heaps += Vector2i(0, 1) if plan.rock(x, y - 1) else Vector2i(1, 0)
				few += int(lumps.size() < 3)
				var seen: int = 0
				for q: PackedVector3Array in lumps:
					var foot: Vector3 = (q[0] + q[1]) / 2.0
					var top: Vector3 = (q[2] + q[3]) / 2.0
					var at: Vector2 = Vector2(foot.x - x, foot.z - y)
					askew += int(absf((q[1] - q[0]).dot(eye)) > 0.001)
					off += int(minf(at.x, at.y) < 0.0 or maxf(at.x, at.y) > 1.0 or (at.x if plan.rock(x, y - 1) else at.y) > 0.6 or absf(_top_under(cut.solid, foot) - foot.y) > 0.14)    # a square of the net is laid as two triangles
					var clear: bool = true
					for i: int in range(1, 30):
						var on: Vector3 = top + eye * i * 0.15
						clear = clear and plan.high_at(Vector2(on.x, on.z)) < on.y
					seen += int(clear)
				hidden += int(seen < 2)
		check(heaps.x > 0 and heaps.y > 0, "map %d: ore that turns its back, to the north and to the west (%s)" % [map, heaps])
		check_eq([few, askew, off, hidden] as Array[int], [0, 0, 0, 0] as Array[int], "map %d: heaps of fewer than three, lumps that do not face who looks, that lie off the rock or its edge, heaps behind rock" % map)
		check_eq(elsewhere, 0, "map %d: and nowhere else" % map)


## How high the highest stone of `of` is over or under `at`, a little way about (its net is moved along the ground too); far down where there is none.
static func _top_under(of: DeepBag, at: Vector3) -> float:
	var best: float = -100.0
	for i: int in range(0, of.index.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 9.0, at.z), Vector3.DOWN, of.at[of.index[i]], of.at[of.index[i + 1]], of.at[of.index[i + 2]])
		if typeof(hit) == TYPE_VECTOR3:
			var p: Vector3 = hit
			best = maxf(best, p.y)
	return best


## How deep in the rock the land's picture has a place of the map (0: a floor .. 1), as the shader reads it.
static func _in_rock(land: DeepLand, at: Vector2) -> float:
	var q: Vector2 = at + Vector2.ONE * (DeepLand.PAST - 0.5)
	var c: Vector2i = Vector2i(q.floor())
	var f: Vector2 = q - q.floor()
	var a: PackedFloat32Array = []
	for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]:
		a.append(land.picture.get_pixelv((c + o).clamp(Vector2i.ZERO, land.size - Vector2i.ONE)).a)
	return lerpf(lerpf(a[0], a[1], f.x), lerpf(a[2], a[3], f.x), f.y)


static func _dig(w: DeepWork) -> void:
	w.begin(w.plan.changed())
	w.finish()


## What lies in the buried room, by tile.
static func _lying(w: DeepWork) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for c: Vector2i in BuriedRoom.cells(w.plan.buried.at):
		if w.plan.lies(c.x, c.y) >= 0:
			out[c] = w.plan.lies(c.x, c.y)
	return out


## Of all squares: 0 what lies on the floor, 1 what stands.
static func _points(w: DeepWork, what: int) -> int:
	var n: int = 0
	for l: DeepLot in w.lots.values():
		n += l.floor_bag.at.size() if what == 0 else l.things.at.size()
	return n


## Who comes near a way down finds the dungeon built, with what was dug there since it began; who hurries down waits only for the rest of it.
func _check_ahead() -> void:
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--look=old"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(2)
	var on: WorldData = main.world.data
	var way: Vector2 = Vector2(SurfaceGen.entrance_rect(on).position) * Config.TILE
	check(DeepAhead.due(on, main.worlds, way) == main.worlds[Config.MAP_DUNGEON].data, "near the way down it is due")
	check(DeepAhead.due(on, main.worlds, way + Vector2(DeepAhead.NEAR_TILES + 3.0, 0.0) * Config.TILE) == null, "far from it nothing is")
	check(on.entrance2_open() or DeepAhead.due(on, main.worlds, Vector2(SurfaceGen.entrance2_rect(on).position) * Config.TILE) == null, "nor at a sealed one")
	main.player.teleport(way + Vector2(0.0, 3.0 * Config.TILE))
	for i: int in View3D.AHEAD_FRAMES + 2:
		await await_frames(1)
	check(view._ahead != null, "he comes near: begun")
	var under: GameWorld = main.worlds[Config.MAP_DUNGEON]
	var at: Vector2i = Walls.NO_CELL
	for x: int in range(10, under.data.size.x - 10):
		if at == Walls.NO_CELL and Walls.is_wall(under.data, Vector2i(x, 20)) and not Walls.is_face(under.data, Vector2i(x, 21)):
			at = Vector2i(x, 20)
	under.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at, 0))  # dug while it is built
	for i: int in 2000:
		if view._ahead == null:
			break
		await await_frames(1)
	var made: Deep3D = view._delve_kept
	check(made != null and made.at_rest(), "and whole while he is still up there")
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	check(view.delve == made and view._delve_kept == null, "that one is shown")
	var fresh: DeepWork = Deep3D.made(under.data, Deep3D.lair_of(under.data), DeepPlan.Buried.of(under.data), Deep3D.relief_of(under.data), DeepWork.THREADS, true)
	check(made.plan.dug(at.x, at.y) and _sum(fresh) == _sum(made.work), "as if built anew, with the hole")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	view._delve_kept.free()
	view._delve_kept = null
	# A session's guest has not got it yet: from the seed, and what the host's has by then is built as he comes.
	var not_yet: GameWorld = GameWorld.new()
	var due: WorldData = DeepAhead.due(on, {Config.MAP_DUNGEON: not_yet} as Dictionary[int, GameWorld], way, true)
	check(DeepAhead.due(on, {Config.MAP_DUNGEON: not_yet} as Dictionary[int, GameWorld], way) == null, "alone, after his host has gone, nobody gets it")
	not_yet.free()
	check(due != null and due != under.data and due.world_seed == on.world_seed and due.size == under.data.size and Walls.is_wall(due, at), "a guest's: as it was made")
	view._ahead = DeepAhead.new(due)
	for i: int in 2000:
		if view._ahead == null:
			break
		await await_frames(1)
	made = view._delve_kept
	check(made != null and not made.plan.dug(at.x, at.y) and made.plan.boss_room >= 0, "whole before he goes, its boss's room too")
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	check(view.delve == made and made.plan.dug(at.x, at.y) and _sum(made.work) == _sum(fresh), "and then the host's, with the hole")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	var holes: int = 0
	for i: int in under.data.size.x * under.data.size.y:  # and after much has been dug: a new one, which is there sooner than all of that in this one
		var c: Vector2i = Vector2i(i % under.data.size.x, i / under.data.size.x)
		if holes <= Deep3D.MANY_DUG and c.x > 4 and c.y > 4 and Walls.is_wall(under.data, c):
			under.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0))
			holes += 1
	var old: int = made.get_instance_id()
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	fresh = Deep3D.made(under.data, Deep3D.lair_of(under.data), DeepPlan.Buried.of(under.data), Deep3D.relief_of(under.data), DeepWork.THREADS, true)
	check(view.delve != null and view.delve.get_instance_id() != old and _sum(view.delve.work) == _sum(fresh), "much dug: built anew, with all of it")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	view._delve_kept.free()
	view._delve_kept = null
	view._ahead = DeepAhead.new(under.data)
	await await_frames(1)
	main.travel(Config.MAP_DUNGEON)
	await await_frames(3)
	check(view._ahead == null and view.delve != null and view.delve.at_rest() and _sum(view.delve.work) == _sum(fresh), "in a hurry: whole all the same")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	view._delve_kept.free()
	view._delve_kept = null
	view._ahead = DeepAhead.new(under.data)  # and he leaves the game meanwhile
	main.queue_free()
	await await_frames(2)
	Village.new_kind = Village.Kind.NONE


## What the earth dust shows: a star for each ore, none for what is mined meanwhile, and none when the time is up. (Where they stand: tools/desk-check/sense;
## without a window a MultiMesh does not say.)
func _check_stars(main: Main, view: View3D, delve: Deep3D) -> void:
	var w: GameWorld = main.current_world()
	var ores: Array[Vector2i] = []
	for i: int in w.data.layers[WorldData.Layer.ORE].size():
		var c: Vector2i = Vector2i(i % w.data.size.x, i / w.data.size.x)
		if ores.size() < 3 and Walls.is_wall(w.data, c) and Walls.ore_at(w.data, c) != Walls.ORE_NONE:
			ores.append(c)
	if not check_eq(ores.size(), 3, "setup: three ores"):
		return
	view._shine(Vector3.ZERO, 0.0)
	check(not delve.stars.visible, "no star before anything is sensed")
	var none: Vector2i = Vector2i(main.player.sim_position / Config.TILE)
	w.dust_view.sense([ores[0], none, ores[1], ores[2]] as Array[Vector2i])
	view._shine(Vector3.ZERO, 0.0)
	check(delve.stars.visible and delve.stars.cells.keys() == ores and delve.stars.multimesh.visible_instance_count == 3, "a star for each ore, none where there is none")
	var had: int = w.data.get_value(WorldData.Layer.ORE, ores[1])
	w.data.set_value(WorldData.Layer.ORE, ores[1], 0)
	view._shine(Vector3.ZERO, 0.0)
	check(delve.stars.cells.keys() == [ores[0], ores[2]] and delve.stars.multimesh.visible_instance_count == 2, "one mined meanwhile goes out")
	w.data.set_value(WorldData.Layer.ORE, ores[1], had)
	w.dust_view.sense([] as Array[Vector2i], {ores[0]: &"ore_iron", ores[1]: &"crystal_ice", none: &"crystal_fire"} as Dictionary[Vector2i, StringName])
	view._shine(Vector3.ZERO, 0.0)
	check_eq(delve.stars.cells, {ores[0]: DustView.ORE_COLORS[Walls.ORE_IRON], ores[1]: Star3D.HUES[&"crystal_ice"]}, "what lies buried, in the crystal's hue; not in the open")
	w.dust_view.sense_left = 0
	view._shine(Vector3.ZERO, 0.0)
	check(not delve.stars.visible, "the time is up")
	w.dust_view.sense([] as Array[Vector2i])


## From the camera's side: a floor is found on the floor, a face on the strip under it, a rock's top on the rock.
func _check_hit(delve: Deep3D) -> void:
	var p: DeepPlan = delve.plan
	var dir: Vector3 = Vector3(0, -sin(deg_to_rad(MapCam.CAVE.tilt)), -cos(deg_to_rad(MapCam.CAVE.tilt)))
	var wrong: Array[Vector2i] = []
	var asked: int = 0
	for y: int in range(4, p.size.y - 9):
		for x: int in range(2, p.size.x - 2, 3):
			var c: Vector2i = Vector2i(x, y)
			var mark: Vector3 = Vector3(x + 0.5, 0.0, y + 0.5)
			if p.kind(x, y) == DeepPlan.Kind.FOOT:
				mark = Vector3(x + 0.5, 0.5, y)
			elif p.rock(x, y):
				mark.y = delve.high_at(Vector2(x + 0.5, y + 0.5))
			var free: bool = true  # nothing higher stands before it
			for i: int in range(1, 8):
				free = free and not p.rock(x, y + i)
			var high: Vector2 = p.high(x, y)
			if not free or p.rock(x, y) and (p.kind(x, y + 1) != DeepPlan.Kind.FOOT or high.y > high.x):  # that one's middle is behind its own edge
				continue
			asked += 1
			if Vector2i((delve.hit(mark - dir * 20.0, dir) / Config.TILE).floor()) != c:
				wrong.append(c)
	check(asked > 100 and wrong.is_empty(), "what is pointed at is met (%d of %d not: %s)" % [wrong.size(), asked, wrong.slice(0, 5)])


## Somebody digs into the rock beside him and puts a torch there: the picture follows.
func _check_edit(main: Main, delve: Deep3D) -> void:
	var world: GameWorld = main.current_world()
	var p: DeepPlan = delve.plan
	var at: Vector2i = _a_wall(p)
	var lots: int = delve.lamps.lamps.size()
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, at, 0))
	await _settle(delve)
	check(not p.rock(at.x, at.y) and p.dug(at.x, at.y), "dug: the plan knows")
	check(not delve.solid((Vector2(at) + Vector2(0.5, 0.5)) * Config.TILE), "and it is open")
	check(delve.lamps.lamps.size() == lots, "no lamp went with it")


## The last rock over a strip where nothing hangs or stands.
static func _a_wall(p: DeepPlan) -> Vector2i:
	var at: Vector2i = Walls.NO_CELL
	for y: int in range(5, p.size.y - 5):
		for x: int in range(5, p.size.x - 5):
			if p.kind(x, y) == DeepPlan.Kind.ROCK and p.kind(x, y + 1) == DeepPlan.Kind.FOOT and not p.held(x, y) and not p.lamp_over(x, y):
				at = Vector2i(x, y)
	return at


func _settle(delve: Deep3D) -> void:
	for i: int in 400:
		await await_frames(1)
		if i > 2 and delve.work.step == DeepWork.Step.IDLE:
			return
	fail("the picture is never done")
