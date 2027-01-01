extends "res://tests/base_test.gd"
## View only: what is about to be built or put down, through a camera of whole dots (Ghost3D): clear instead of full of holes, all that lies flat of it laid by the
## 3D view, one outline round all the tiles it takes (AimMark3D). Through every other camera as before.

const AT: Vector2i = Vector2i(12, 9)


func run() -> Array[String]:
	for look: MapCam in [MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		_check_ghost(look.dotted)
	MapCam.use(MapCam.MA)
	_check_outline()
	_check_marks()
	MapCam.use(MapCam.OLD)
	return failures


func _check_ghost(dotted: bool) -> void:
	var build: BuildGhost = add_node(BuildGhost.new()) as BuildGhost
	var altar: AltarGhost = add_node(AltarGhost.new()) as AltarGhost
	var g: Ghost3D = add_node(Ghost3D.new()) as Ghost3D
	g.setup(Ground3D.new(), build, altar)
	g.data = WorldData.new(Vector2i(30, 30))
	g.follow(0)
	check(not g.place().has_area() and g.told().is_empty() and not g.shown.visible, "nothing in hand: nothing is shown")
	check(build.stands and build.lies == dotted and altar.outlined == dotted, "whole dots: the flat ghost draws nothing but the altar's light")
	for piece: StringName in [Building.STONE_WALL, Building.DOOR, Building.LANTERN] as Array[StringName]:
		for may: bool in [true, false] as Array[bool]:
			build.show_at(piece, AT, may)
			g.follow(0)
			check(g.shown.visible and g.may() == may, "%s stands there" % piece)
			check_eq(g.place(), Rect2i(AT, Vector2i(1, 1 if piece == Building.LANTERN else 2)), "the tiles %s takes" % piece)
			check(g.laid.all(func(m: MeshInstance3D) -> bool: return not m.visible), "nothing of it lies flat")
			var first: ShaderMaterial = g.shown.material_override
			var seen: ShaderMaterial = first.next_pass if dotted else first
			check((first.next_pass != null) == dotted, "whole dots: how near it is, then itself")
			var red: float = seen.get_shader_parameter(&"refused")
			check_eq(red, 0.0 if may else 1.0, "red where it may not stand")
			check_eq(g.told().size(), 1 if dotted else 0, "it gives way to warnings")
			var mids: Array[Vector2] = []
			for i: int in g.place().size.y if dotted else 0:
				mids.append((Vector2(AT + Vector2i(0, i)) + Vector2.ONE / 2.0) * Config.TILE)
			check_eq(g.under().values(), mids, "the grass lies down on its tiles")
			if dotted:
				check(AimMark3D.TURN < first.render_priority and first.render_priority < seen.render_priority and seen.render_priority < 26, "after the outline, before the names over all")
	build.show_at(Building.STONE_FLOOR, AT, true)
	g.follow(0)
	check(not g.shown.visible and g.place() == Rect2i(AT, Vector2i.ONE), "a floor piece does not stand")
	var one: Array[Vector2i] = [AT]
	var none: Array[Vector2i] = []
	_check_laid(g, one if dotted else none, "a floor piece")
	check_eq(g.told().size(), 1 if dotted else 0, "a floor piece gives way to warnings")
	for m: MeshInstance3D in g.laid:
		var flat_look: ShaderMaterial = m.material_override
		check(flat_look.shader.code.contains("warned(map)") and flat_look.render_priority < 1 and m.sorting_offset < -100.0,
			"it lies under all the fight's signs, the pools and the fires, and lets the flat ones through")
	var bad: Array[Vector2i] = [AT, AT + Vector2i(1, 0)]
	var bench: Rect2i = Rect2i(AT, WorldItems.footprint_of(WorldData.PLACEABLE_WORKBENCH))
	build.show_station(WorldData.PLACEABLE_WORKBENCH, bench, false, bad)
	g.follow(0)
	check(g.shown.visible and g.place() == bench and not g.may(), "a bench on its tiles")
	_check_laid(g, bad if dotted else none, "what is in its way")
	check_eq(g.told().size(), 2 if dotted else 0, "and the red of it")
	if dotted:
		var seen: ShaderMaterial = g.shown.material_override.next_pass
		check(seen.shader.code.contains("warned("), "what stands lets warnings through")
		var there: Array[float] = []
		for threat: bool in [false, true] as Array[bool]:
			g.deep = true
			g.threat = threat
			g.follow(0)
			there.append(seen.get_shader_parameter(&"there"))
		check(there[1] < 0.5 and there[1] < there[0], "a dungeon's are drawn before it: it all but goes while there is one (%s)" % [there])
		g.deep = false
		g.threat = false
	build.show_station(WorldData.PLACEABLE_WORKBENCH, bench, true, [] as Array[Vector2i])
	g.follow(0)
	_check_laid(g, [] as Array[Vector2i], "nothing in its way")
	build.hide_ghost()
	g.follow(0)
	check(not g.place().has_area() and not g.shown.visible and g.under().is_empty(), "put away")
	altar.show_at(Rect2i(AT, Vector2i(3, 2)), true)
	check(g.place() == altar.rect and g.may() and not g.home().has_area(), "the altar in his arms")
	altar.home = Rect2i(AT + Vector2i(1, 0), Vector2i(3, 2))
	check_eq(g.home(), altar.home, "and where it stood")
	altar.home = altar.rect
	check(not g.home().has_area(), "which is no other place once he is back")
	g.leave()
	check(not build.stands and not build.lies and not altar.outlined, "the flat game has them again")


func _check_laid(g: Ghost3D, at: Array[Vector2i], what: String) -> void:
	var on: Array[Vector2i] = []
	for m: MeshInstance3D in g.laid:
		if m.visible:
			on.append(Vector2i((Vector2(m.position.x, m.position.z * Ground3D.A) / Ground3D.PX / Config.TILE).floor()))
	check_eq(on, at, "%s: the tiles that are laid" % what)


func _check_outline() -> void:
	var level: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
	for size: Vector2i in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 4)] as Array[Vector2i]:
		var to: PackedVector2Array = AimMark3D.corners(level, size)
		for i: int in 4:
			var side_: Vector2 = (to[(i + 1) % 4] - to[i]).abs()
			check_eq(side_.x, side_.y * 2.0, "%s: side %d goes two dots a step all along" % [size, i])
		check((to[0] + to[2]).length() < 1.5 and (to[1] + to[3]).length() < 1.5, "%s: round its middle (%s)" % [size, to])
		for i: int in 4:
			var half: Vector2 = Vector2(AimMark3D.SQUARE[i] - Vector2.ONE / 2.0) * Vector2(size) * Config.TILE
			var true_: Vector2 = MapCam.now.in_picture(half) * MapCam.DOTS_PX * Vector2(1.0, MapCam.now.sine)
			check(to[i].distance_to(true_) < 2.5, "%s: corner %d is where the ground has it (%s, %s)" % [size, i, to[i], true_])
		var pic: Image = AimMark3D.tile_picture(to, 0, true)
		var thin: Image = AimMark3D.tile_picture(to)
		var mid: Vector2i = pic.get_size() / 2
		var side: Vector2i = mid + Vector2i(((to[0] + to[1]) / 2.0).round())
		var bright: bool = false
		for y: int in range(-1, 2):
			bright = bright or pic.get_pixelv(side + Vector2i(0, y)) == AimMark3D.ON_BRIGHT
			check(thin.get_pixelv(side + Vector2i(0, y)) != AimMark3D.ON_BRIGHT, "a tile pointed at is bright at its corners alone")
		check(bright, "%s: the outline of what goes there is bright all along" % size)
		check(pic.get_pixelv(mid) == Color(0, 0, 0, 0), "and empty within")


## What he points at and what would be put down for it are not always one place.
func _check_marks() -> void:
	var d: WorldData = WorldData.new(Vector2i(30, 30))
	var p: Player = Player.new()
	add_node(p)
	p.setup(d, "miner", Vector2(AT * Config.TILE) + Vector2(8.0, 30.0))
	p.inventory = Inventory.new()
	p.inventory.add(&"torch", 1)
	var target: TargetMarker = add_node(TargetMarker.new()) as TargetMarker
	target.position = Vector2(AT * Config.TILE)
	target.visible = true
	var flat: Flat3D = Flat3D.new()
	var mark: AimMark3D = add_node(AimMark3D.new()) as AimMark3D
	mark.setup(Ground3D.new())
	var place: Rect2i = Rect2i(AT + Vector2i(2, 1), Vector2i(3, 1))
	var home: Rect2i = Rect2i(AT + Vector2i(4, 4), Vector2i(3, 2))
	var top: Vector3 = Vector3(3.0, 1.0, 4.0)
	mark.follow(p, p.sim_position, target, Vector3.INF, null, false, 0.0, flat)
	check(mark.tile.visible and not mark.also.visible and _on(mark.tile) == Rect2(target.position, Vector2.ONE * 16.0).get_center(), "nothing to put down: the tile he points at")
	for may: bool in [true, false] as Array[bool]:
		mark.follow(p, p.sim_position, target, Vector3.INF, null, false, 0.0, flat, place, may)
		check(mark.tile.visible and not mark.also.visible and _on(mark.tile) == Rect2(place.position * 16, place.size * 16).get_center(), "else what it takes, all round (%s)" % _on(mark.tile))
		check(mark.tile.transform == mark.tile_behind.transform, "and the same through what stands before it")
		var tone: Color = (mark.tile.material_override as ShaderMaterial).get_shader_parameter(&"bright")
		check_eq(tone, TargetMarker.color_of(TargetMarker.Look.AIM if may else TargetMarker.Look.REFUSED), "red where it may not go")
	target.visible = false
	mark.follow(p, p.sim_position, target, Vector3.INF, null, false, 0.0, flat, place, true)
	check(mark.tile.visible, "the mouse rests: it stays as what stands there does")
	mark.follow(p, p.sim_position, target, Vector3.INF, null, false, 0.0, flat, place, true, home)
	check(mark.also.visible and _on(mark.also) == Rect2(home.position * 16, home.size * 16).get_center(), "the altar's home beside it")
	target.visible = true
	mark.follow(p, p.sim_position, target, top, null, false, 0.0, flat, place, true)
	check(mark.also.visible and mark.also.position == top, "a wall he points at: its top, a right click takes it down")
	mark.follow(p, p.sim_position, target, Vector3.INF, null, false, 0.0, flat)
	check(not mark.also.visible, "no more of it with nothing to put down")
	flat.free()


func _on(m: MeshInstance3D) -> Vector2:
	return (Vector2(m.position.x, m.position.z * Ground3D.A) / Ground3D.PX).round()
