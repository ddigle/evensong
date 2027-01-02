extends "res://tests/base_test.gd"
## R96, R98, R99, R100: the 3D view (view3d/). It only looks: where a point lies in 3D and back, every solid has its mesh, a built wall stands over
## the tiles it blocks, the mouse finds the ground under it, a dungeon's rock stands where it blocks and goes when it is
## mined, what is placed, found or lies in the first dungeon is a solid that follows its state, and a map it leaves is whole again.
## Headless draws nothing: how it looks is for a window.


func run() -> Array[String]:
	_check_ground()
	_check_meshes()
	_check_places()
	_check_spared()
	Village.new_kind = Village.Kind.OAK  # the runner makes plain worlds
	_check_title()
	await _check_game()
	Village.new_kind = Village.Kind.NONE
	return failures


func _check_ground() -> void:
	var g: Ground3D = Ground3D.new()
	check_eq(g.hit(Vector3(1, 10, 10), Vector3(0, 1, 0)), Vector2.INF, "a look at the sky meets no ground")
	var corner: Vector2 = Vector2(320.0, 480.0)
	Solids3D.heights_into(g, corner, Village.Kind.OAK)
	var far: float = 0.0
	var high: float = 0.0
	for y: int in range(-160, int(g.size.y) + 160, 37):
		for x: int in range(-160, int(g.size.x) + 160, 41):
			var p: Vector2 = corner + Vector2(x, y)
			var w: Vector3 = g.at(p)
			high = maxf(high, absf(w.y))
			far = maxf(far, Ground3D.px_of(w).distance_to(p))
			var dir: Vector3 = Vector3(0.1, -sin(deg_to_rad(MapCam.OLD.tilt)), -cos(deg_to_rad(MapCam.OLD.tilt))).normalized()
			var found: Vector2 = g.hit(w - dir * 40.0, dir)
			# a bank nearer the eye may hide the point: then what is found lies in front of it (its steps may miss a rim by some px)
			if found == Vector2.INF or (found.distance_to(p) > 4.0 and found.y < p.y):
				far = INF
	check(high > 0.1 and far < 0.01, "px -> 3D -> px, and by a ray (heights to %.2f, %.4f px off)" % [high, far])
	check_eq(g.height(corner - Vector2(Ground3D.FADE_PX + 1.0, 0.0)), 0.0, "past the village's edge it is flat")


## Every instance uniform of a shader, its includes' too, has a place (instance_index) of its own, and what one mesh is drawn with (a card and
## its half-clear px, a heretic where he is hidden) agrees on them. Two on one place is no error to Godot: the later one just never arrives.
func _check_places() -> void:
	var shaders: Array[PackedStringArray] = [PackedStringArray(["res://view3d/card.gdshader", "res://view3d/card_soft.gdshader", "res://view3d/card_behind.gdshader"])]
	for dir: String in ["res://view3d", "res://view3d/town", "res://view3d/deep", "res://view3d/casts"]:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gdshader"):
				shaders.append(PackedStringArray([dir.path_join(f)]))
	var most: int = 0
	for together: PackedStringArray in shaders:
		var of: Dictionary[int, String] = {}
		var clash: PackedStringArray = []
		for path: String in together:
			_places(path, of, clash, {})
		most = maxi(most, of.size())
		check(clash.is_empty(), "%s: two instance uniforms on one place: %s" % [" + ".join(together), ", ".join(clash)])
	check(shaders.size() > 50 and most >= 6, "the shaders were read (%d, at most %d places)" % [shaders.size(), most])


func _places(path: String, of: Dictionary[int, String], clash: PackedStringArray, seen: Dictionary[String, bool]) -> void:
	if seen.has(path):
		return
	seen[path] = true
	var text: String = FileAccess.get_file_as_string(path)
	check(text != "", "%s can be read" % path)
	for m: RegExMatch in RegEx.create_from_string("(?m)^\\s*#include\\s+\"([^\"]+)\"").search_all(text):
		var to: String = m.get_string(1)
		_places(to if to.begins_with("res://") else path.get_base_dir().path_join(to), of, clash, seen)
	for m: RegExMatch in RegEx.create_from_string("(?m)^\\s*instance uniform \\w+ (\\w+)[^;/]*instance_index\\((\\d+)\\)").search_all(text):
		var at: int = m.get_string(2).to_int()
		if of.get_or_add(at, m.get_string(1)) != m.get_string(1):
			clash.append("%s and %s on %d" % [of[at], m.get_string(1), at])


## In the shade by day whoever stands on feet keeps a part of the sun, less and less from the dusk on, and none of the moon.
func _check_spared() -> void:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.MA
	check(View3D.SPARED > 0.0 and View3D.SPARED < 1.0, "he keeps a part of it")
	check_eq(View3D.spared_at(0.0, false), View3D.SPARED, "all day long")
	check_eq(View3D.spared_at(0.5, false), View3D.SPARED, "until the dusk")
	check_between(View3D.spared_at(0.75, false), 0.01, View3D.SPARED - 0.01, "less as it gets dark")
	check_eq(View3D.spared_at(1.0, false), 0.0, "and at night he is as dark as what is round him")
	check_eq(View3D.spared_at(0.0, true), 0.0, "below there is no sun to keep")
	MapCam.now = MapCam.OLD
	check_eq(View3D.spared_at(0.0, false), 0.0, "and the old look is the engine's own light")
	MapCam.now = was
	var plain: Dictionary = ProjectSettings.get_setting("shader_globals/folk_spared")
	check_eq(plain.get("value"), 0.0, "where nobody says so it is the engine's own light")


## A player takes no more lamplight than so much, but all of a flash; with 0, and where there is less, all there is. So does a friend; no foe.
func _check_calm(main: Main, view: View3D) -> void:
	var options: CliOptions = CliOptions.current()
	var was: float = options.test_hero_light
	var card: Cards3D.Card = view.cards._of[main.player]
	var before: Vector2 = view.light_on(card.at)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = 4.0
	lamp.light_energy = 4.0
	lamp.position = view.ground.at(card.at) + Vector3(0.0, 1.0, 0.6)
	view._lamps[-1] = lamp  # only within this function: _light() would put it out
	var bright: Vector2 = view.light_on(card.at)
	check(bright.x > before.x + 2.0 and bright.y == before.y, "setup: a lamp before him (%s, %s without)" % [bright, before])
	card.mesh.set_instance_shader_parameter(&"calm", 1.0)
	options.test_hero_light = 0.0
	view._calm_folk()
	check(_calm_of(card) == 1.0, "0: he takes all of it")
	options.test_hero_light = -1.0
	var friend: Player = Player.new()
	friend.process_mode = Node.PROCESS_MODE_DISABLED
	view.world.entities.add_child(friend)
	friend.setup(view.world.data, "miner", main.player.position)
	view.cards._dress(friend)
	view.cards._of[friend].at = card.at  # as View3D._follow has it
	view._calm_folk()
	check(absf(_calm_of(card) * (bright.x + bright.y) - View3D.HERO_MOST - bright.y) < 0.02 and lamp.light_energy == 4.0,
		"he takes HERO_MOST (%.2f of %s), the lamp stays" % [_calm_of(card), bright])
	check(_calm_of(view.cards._of[friend]) < 0.9, "and so does a friend (%.2f)" % _calm_of(view.cards._of[friend]))
	view.lift = 1.5
	view._calm_folk()
	check(absf(_calm_of(card) * view.lift * bright.x - View3D.HERO_MOST) < 0.02 + bright.y, "no more of it where the light is lifted (%.2f)" % _calm_of(card))
	_check_lift(view, "in another village")
	friend.free()
	view._deeds[-1] = true
	var deed: Vector2 = view.light_on(card.at)
	check(is_equal_approx(deed.x, before.x) and deed.y > before.y + 2.0, "a boss's fire is no lamp (%s)" % deed)
	view._deeds.erase(-1)
	var flash: OmniLight3D = view.casts.lamp(lamp.position, Color.WHITE, 3.0, 4.0)
	flash.visible = true  # the cheap picture has none
	check(view.light_on(card.at).y > before.y + 1.0, "nor is a skill's flash (%s)" % view.light_on(card.at))
	flash.free()
	_check_share(view.casts)
	_check_held(view.casts)
	check(is_equal_approx(View3D.calm(3.0, 0.0, 1.5), 0.5) and is_equal_approx(View3D.calm(3.0, 5.0, 1.5) * 8.0, 6.5) and View3D.calm(1.4, 9.0, 1.5) == 1.0,
		"of the lamps the bound, of the flash all")
	view._lamps.erase(-1)
	lamp.free()
	options.test_hero_light = was
	var arc: CliOptions = CliOptions.parse(PackedStringArray(["--test-arc=40"]))
	check(arc.errors.is_empty() and arc.test_arc == 40.0 and not CliOptions.parse(PackedStringArray(["--test-arc=91"])).errors.is_empty(), "--test-arc")
	var signs: CliOptions = CliOptions.parse(PackedStringArray(["--test-cast-look=1"]))
	check(signs.errors.is_empty() and signs.test_cast_look == 1 and not CliOptions.parse(PackedStringArray(["--test-cast-look=3"])).errors.is_empty(), "--test-cast-look")
	var asked: CliOptions = CliOptions.parse(PackedStringArray(["--test-hero-light=3.1"]))
	check(asked.errors.is_empty() and asked.test_hero_light == 3.1 and not CliOptions.parse(PackedStringArray(["--test-hero-light=x"])).errors.is_empty(), "--test-hero-light")


## The skills' lights that hang in one place are together as bright as the brightest of them; one alone, or across the room, is as it was made.
func _check_share(casts: Casts3D) -> void:
	var were: int = casts._glows.size()
	var glows: Array[CastFx.Glow] = []
	for at: Vector3 in [Vector3(500.0, 0.0, 0.0), Vector3(500.5, 0.0, 0.0), Vector3(540.0, 0.0, 0.0)] as Array[Vector3]:
		glows.append(casts.lamp(at, Color.WHITE, 3.0, 6.0))
	glows[1].bright = 9.0
	casts.share_light()
	var both: float = glows[0].light_energy + glows[1].light_energy
	check(is_equal_approx(both, 9.0) and is_equal_approx(glows[1].light_energy, 3.0 * glows[0].light_energy), "two in one place are one (%.2f)" % both)
	check(glows[2].light_energy == 3.0, "one across the room is itself")
	glows[1].bright = 0.0
	casts.share_light()
	check(glows[0].light_energy == 3.0, "and the other has its own again when it goes out")
	for g: CastFx.Glow in glows:
		g.free()
	check(casts._glows.size() == were, "none is kept")
	var tree: MeshInstance3D = casts._tree(Vector3.ZERO)
	check_eq(tree.get_instance_shader_parameter(&"tree_tall"), -1.0, "the tree of a skill has bark too")
	tree.free()


## One player's skills shine as they were made, however many go on; three players' in one place are held down, and across the room they are not. Every sheet of
## light knows of it, and once all is over so do the warnings.
func _check_held(casts: Casts3D) -> void:
	var by: Callable = func(owners: PackedInt32Array, apart: float) -> Array[float]:
		var list: Array[ChoiceCasts.Cast] = []
		for i: int in owners.size():
			var c: ChoiceCasts.Cast = ChoiceCasts.Cast.new()
			c.owner_id = owners[i]
			c.from = Vector2(apart * i, 0.0)
			list.append(c)
		casts.crowded(list, [CastFx.BEAM, CastFx.MARK, Casts3D.DOME, Casts3D.ROSE_FLOOR, CastFx.SOLID], CastFx.CROWD_SEC)
		return [casts.crowd, casts.lit]
	check_eq(by.call([7, 7, 7], 10.0), [0.0, 1.0] as Array[float], "one player's three")
	check_eq(by.call([7, 8], 10.0), [0.5, 1.0] as Array[float], "two players'")
	check_eq(by.call([7, 8, 9, 10, 11], 10.0), [1.0, 1.0] as Array[float], "five players'")
	for path: String in [CastFx.BEAM, CastFx.MARK, Casts3D.DOME, Casts3D.ROSE_FLOOR]:
		var code: String = casts.shader(path).shader.code
		check_eq(casts.shader(path).get_shader_parameter(&"crowd"), 1.0, path)
		check(code.contains("ALBEDO = held(") and code.contains("ALPHA = gives_way(ALBEDO)"), path)
	check(is_equal_approx(CastFx._bit_mat(false).albedo_color.r, CastFx.CROWD_BITS), "the specks too")
	check_eq(casts.shader(CastFx.SOLID).get_shader_parameter(&"crowd"), 1.0, "what is solid")
	check(casts.shader(CastFx.SOLID).shader.code.contains("window_at(w, CAMERA_POSITION_WORLD, hero)"), "and whoever stands behind it is seen, as behind a house")
	check(casts.shader(CastFx.BEAM).shader.code.contains("before_him * window_at("), "and through a sheet of light")
	var glow: CastFx.Glow = casts.lamp(Vector3(500.0, 0.0, 0.0), Color.WHITE, 3.0, 6.0)
	casts.share_light()
	check(is_equal_approx(glow.light_energy, 3.0 * CastFx.CROWD_LAMPS), "and the lamps (%.2f)" % glow.light_energy)
	glow.free()
	check_eq(by.call([7, 8, 9], CastFx.CROWD_PX + 1.0), [0.0, 1.0] as Array[float], "each somewhere else")
	check_eq(by.call([], 0.0), [0.0, 0.0] as Array[float], "nobody's")
	check(CastFx._bit_mat(false).albedo_color == Color.WHITE, "and all as it was")


## Only a lamp that throws shadows is behind something, and only behind the rock; what comes of a step out of its shadow takes a moment.
func _check_shade(main: Main, view: View3D, map: int) -> void:
	var d: WorldData = view.world.data
	var card: Cards3D.Card = view.cards._of[main.player]
	var up: Vector3 = Vector3(0.0, View3D.CHEST, 0.0)
	for id: int in view._lamps:
		var n: Node = instance_from_id(id) as Node
		if n == null:  # freed: it dies down
			continue
		var from: Node = n.get_parent()
		check(view._deeds.has(id) == (view.cards.lights().has(n) and not from is Player and not from.has_meta(&"shrine_rect")),
			"dungeon %d: a lamp or a deed: %s" % [map, from.name])
	var shrines: Array[Node] = view.world.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_meta(&"shrine_rect") and n.has_node(^"FireLight"))
	if check(shrines.size() == (1 if map == Config.MAP_DUNGEON else 0), "setup: the first dungeon's shrine (%d)" % shrines.size()) and not shrines.is_empty():
		var shrine: Node2D = shrines[0]
		var light: Node2D = shrine.get_node(^"FireLight")
		var off: Vector2 = light.global_position - shrine.global_position
		var fire: Vector3 = view.ground.at(shrine.position, maxf(-off.y, View3D.LAMP_UP_PX) / MapCam.now.rise) + Vector3(off.x * Ground3D.PX, 0.0, 0.5)  # as _light has it
		var base: Vector2 = Ground3D.px_of(fire)
		var stood: int = 0
		var hid: PackedVector2Array = []
		for y: int in range(-10, 11):
			for x: int in range(-10, 11):
				var p: Vector2 = base + Vector2(x, y) * 4.0
				if Movement.can_stand(d, p) and not Combat.line_clear(d, p, base, Rect2i(Aim.cell_of(base), Vector2i.ONE)):
					stood += 1
					if not view.cave.clear(view.ground.at(p) + up, fire):
						hid.append(p)
		check(stood > 10 and hid.is_empty(), "its stand hides its fire from nobody round it (%d places, hidden: %s)" % [stood, hid.slice(0, 4)])
	# a lamp low behind rock
	var at: Vector2 = Vector2.INF
	for y: int in range(4, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			var c: Vector2i = Vector2i(x, y)
			if at == Vector2.INF and not Movement.is_blocked(d, c) and Movement.can_stand(d, Arena.spawn_feet(c)) and range(1, 4).all(func(i: int) -> bool: return Walls.is_natural(d, c + Vector2i(i, 0)) \
				and Walls.is_natural(d, c + Vector2i(i, -1)) and Walls.is_natural(d, c + Vector2i(i, 1))):
				at = Arena.spawn_feet(c)
	if not check(at != Vector2.INF, "setup: a place with rock to its east"):
		return
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.light_energy = 6.0
	lamp.position = view.ground.at(at + Vector2(44, 0)) + up
	var bare: float = view.light_on(at).x
	view._lamps[-1] = lamp
	check(view.light_on(at).x > bare + 0.2, "a lamp with no shadow shines through the rock, as the picture has it")
	lamp.shadow_enabled = true
	check(is_equal_approx(view.light_on(at).x, bare), "one with a shadow does not (%.2f, %.2f)" % [view.light_on(at).x, bare])
	lamp.position.y = Cave3D.up * Ground3D.PX + 4.0
	check(view.light_on(at).x > bare, "but over it")
	lamp.position.y = view.ground.at(at).y + View3D.CHEST
	var was: Vector2 = card.at
	card.at = at
	view._calm_folk()
	lamp.position = view.ground.at(at) + up + Vector3(0.0, 0.0, 1.5)
	if view.cave.clear(view.ground.at(at) + up, lamp.position):
		view._calm_folk(View3D.SHADE_SEC / 5.0)
		var some: float = card.shares[-1].x
		view._calm_folk()
		check(some < 0.21 and card.shares[-1].x == 1.0, "out of the shadow it comes over him by and by (%.2f)" % some)
		var whole: float = view.light_on(at).x
		for frames: int in [1, 4, 9]:  # of a sixtieth: 0.15 s in all
			card.shares[-1] = Vector2.ZERO
			for i: int in frames:
				view._calm_folk(1.0 / 60.0)
			var has: float = lerpf(bare, whole, minf(frames / 9.0, 1.0))
			var asked: float = CliOptions.current().test_hero_light
			check(whole > View3D.HERO_MOST and absf(_calm_of(card) - View3D.calm(has, view.light_on(at).y, asked if asked >= 0.0 else View3D.HERO_MOST)) < 0.01,
				"after %d frames his card has %.2f of %.2f" % [frames, has, whole])
		card.shares[-1] = Vector2.ZERO
		card.shared_at = at + Vector2(40, 0)
		view._calm_folk(0.001)
		check(card.shares[-1].x == 1.0, "put somewhere else, at once")
	else:
		check(false, "setup: open ground south of %s" % (at / Config.TILE))
	card.at = was
	card.shares.clear()
	view._lamps.erase(-1)
	lamp.free()
	# who is no player keeps all of his light
	var a: Arena = main.arenas[map]
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(20, 0), &"knife")
	main._physics_process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	var folk: Array[Cards3D.Card] = view.cards._alive.filter(func(c: Cards3D.Card) -> bool: return is_instance_valid(c.node) and c.node is Heretic)
	check(not folk.is_empty() and folk.all(func(c: Cards3D.Card) -> bool: return _calm_of(c) == 1.0), "a heretic beside him takes all of it (%d)" % folk.size())
	a.heretics.erase(h)
	check(view.cards.embers == null, "no coals down here")


## Out at night each heretic is seen by the coal he carries, on the side he looks to; the dead put theirs out, and a root has none.
func _check_coal(main: Main, view: View3D) -> void:
	var a: Arena = main.arenas[main.current_map]
	var had: Array[HereticSim] = a.heretics.duplicate()
	a.heretics.clear()
	for kind: StringName in [HereticSim.KNIFE, HereticSim.HOUND, HereticSim.ROOT] as Array[StringName]:
		a.spawn_heretic(main.player.sim_position + Vector2(20 + a.heretics.size() * 24, 0), kind)
	main._physics_process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	var lit: Dictionary[StringName, Vector3] = {}
	var one: Heretic = null
	for c: Cards3D.Card in view.cards._alive:
		if is_instance_valid(c.node) and c.node is Heretic and a.heretics.any(func(h: HereticSim) -> bool: return h.id == (c.node as Heretic).sim_id):
			lit[(c.node as Heretic).kind] = c.brand
			one = c.node if (c.node as Heretic).kind == HereticSim.KNIFE else one
	check(view.cards.embers.multimesh.visible_instance_count == 2 and lit.size() == 3 and lit[HereticSim.KNIFE].z == Embers3D.ON_HIM and lit[HereticSim.ROOT].z == 0.0,
		"a coal for the knife, its red for the hound, none for a root (%d, %s)" % [view.cards.embers.multimesh.visible_instance_count, lit])
	if one != null:
		one.facing = RigData.Dir.EAST
		var east: Vector2 = Embers3D.place(one)
		one.facing = RigData.Dir.WEST
		check(east.x > 0.0 and Embers3D.place(one) == Vector2(-east.x, east.y), "it hangs on the side he looks to (%s)" % east)
		one.kind = HereticSim.FIREBOMB
		var side: Vector2 = Embers3D.place(one)
		one.facing = RigData.Dir.SOUTH
		check(side == Vector2(-east.x, east.y) and Embers3D.place(one) == Vector2(Embers3D.TORCH.x, -Embers3D.TORCH.y),
			"who throws fire has a coal only while his torch is not drawn (%s)" % side)
		one.anim = HereticSim.Anim.DEATH
		check_eq(Embers3D.on(one), 0.0, "the dead have none")
		check(view.cards._of[one].mesh.material_overlay == view.cards._behind and view.cards._of[main.player].mesh.material_overlay == null, "his shape shows where he is hidden")
		var marks: String = view.cards._sheet_mat.shader.code
		check(marks.contains("stencil_mode write") and marks.count("#include") == marks.count("#include \"res://view3d/") and not marks.contains("view3d/res:"),
			"and over nobody's card: the sheet's shader marks them")
	a.heretics.assign(had)


## A foe who has just come: in a picture of whole dots he gathers flake by flake, and is whole once he makes ready to strike; in any other he is thinned out.
func _check_comes(main: Main, view: View3D) -> void:
	var a: Arena = main.arena_here()
	var had: Array[HereticSim] = a.heretics.duplicate()
	var h: HereticSim = a.spawn_heretic(main.player.sim_position + Vector2(40.0, 0.0), &"flagellant", false)
	main._physics_process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	var node: Heretic = main.combat_views[main.current_map].heretics[h.id]
	var was: MapCam = MapCam.now
	for dots: bool in [true, false] as Array[bool]:
		MapCam.now = MapCam.MA if dots else MapCam.OLD
		node.warned = false
		node.modulate.a = 0.25
		view.cards.follow(main.player.position, 0.016)
		var c: Cards3D.Card = view.cards._of[node]
		check_eq([c.gone, c.there], [-0.75, 1.0] if dots else [0.0, 0.25], "in dots %s: a quarter of him is there" % dots)
		check(c.mesh.visible, "in dots %s: and seen" % dots)
		node.warned = true
		view.cards.follow(main.player.position, 0.016)
		check_eq([c.gone, c.there], [0.0, 1.0] if dots else [0.0, 0.25], "in dots %s: as he makes ready to strike" % dots)
	MapCam.now = was
	for ticks: int in [1, h.telegraph() + 1] as Array[int]:
		h.state = HereticSim.State.ATTACK
		h.state_ticks = ticks
		node.warned = false
		node.show_sim(h)
		check(node.warned, "%d ticks into his attack his node is told" % ticks)
	node.modulate.a = 1.0
	a.heretics.assign(had)
	main._physics_process(1.0 / 60.0)
	view._process(1.0 / 60.0)


## Everybody in the picture who stands on feet darkens the ground under them, all in one draw.
func _check_foot_shade(main: Main, view: View3D) -> void:
	main._physics_process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	var walk: int = 0
	for c: Cards3D.Card in view.cards._alive:
		walk += int(is_instance_valid(c.node) and c.walks != null and c.mesh.visible and c.shade.z > 0.0 and c.gone < 0.9)
	var his: Cards3D.Card = view.cards._of[main.player]
	check(his.walks == main.player.character.body and his.shade.z >= 4.0 and his.shade.z <= 20.0, "the player's is about as wide as his feet (%s)" % his.shade)
	var stood: float = his.shade.x
	var turned: Vector2 = his.mesh.get_instance_shader_parameter(&"turns")
	check(turned.is_equal_approx(Vector2(stood / Cards3D.SMALL.x, 1.0)), "his shadow in the sun turns about the feet in his picture (%s)" % turned)
	his.walks.position.x += 6.0
	view.cards.follow(main.player.position, 1000.0)
	turned = his.mesh.get_instance_shader_parameter(&"turns")
	check(is_equal_approx(turned.x * Cards3D.SMALL.x, stood + 6.0), "and about where they are when his picture stands elsewhere (%s)" % turned)
	his.walks.position.x -= 6.0
	view.cards.follow(main.player.position, 1000.0)
	var corners: PackedVector3Array = Cards3D.unit().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(corners.has(Vector3(0.0, 1.0, 0.0)), "the card has a middle to turn about")
	check(walk > 0 and view.cards.shades.multimesh.visible_instance_count == walk, "one for each (%d of %d)" % [view.cards.shades.multimesh.visible_instance_count, walk])
	main.player.character.visible = false  # as the dead's
	view._process(1.0 / 60.0)
	check_eq(view.cards.shades.multimesh.visible_instance_count, walk - 1, "none under who is not drawn")
	main.player.character.visible = true


## The bar of a foe right before the player is under that foe's feet; everybody else's is over his head; and none lies on another.
func _check_low_bar(main: Main, view: View3D) -> void:
	var a: Arena = main.arenas[main.current_map]
	var had: Array[HereticSim] = a.heretics.duplicate()
	var one: Array[HereticSim] = _hurt_foes(main, view, [Vector2(0, 2)])
	var node: Heretic = main.combat_views[main.current_map].heretics[one[0].id]
	var card: Cards3D.Card = view.cards._of[node]
	for off: Vector2 in [Vector2(0, 2), Vector2(0, 22)] as Array[Vector2]:    # 22: where a knife stands to strike
		check(absf(_bars_at(main, view, one, [off])[0] - _feet_of(view, card) - Cards3D.LOW_BAR_Y) < 0.01 and card.low, "under his feet, not over the player's face (%s)" % off)
		check_eq(-node._number_up() - UiText.LINE, ceili(Cards3D.BAR_UNDER), "and right under it his damage number starts")
	one[0].hp = one[0].max_hp()
	_bars_at(main, view, one, [Vector2(0, 22)])
	check(not node.bar.visible and node._number_up() < 0, "the first blow's too, when he has no bar yet")
	one[0].hp = 1
	_bars_at(main, view, one, [Vector2(0, 22)])
	node._shown_key = -1
	node.show_sim(one[0])
	view.cards.follow(main.player.position)
	check(node.bar.position.y > 0.0, "and stays there when he is shown anew")
	for off: Vector2 in [Vector2(0, -6), Vector2(24, 2), Vector2(0, 28)] as Array[Vector2]:
		_bars_at(main, view, one, [off])
		check(not card.low and node.bar.position.y == node.bar_y(), "over his head where he does not hide the player (%s)" % off)
	for off: Vector2 in [Vector2(0, -6), Vector2(24, 2), Vector2(0, 28), Vector2(0, 60)] as Array[Vector2]:
		_bars_at(main, view, one, [off])
		var top: float = off.y - node.number_over() - Config.NUMBER_RISE_PX    # where its baseline ends, over the player's feet
		var on_face: bool = off.y > 0.0 and absf(off.x) < Cards3D.BAR_ASIDE and top - Config.NUMBER_LINE_PX < -Cards3D.CHIN
		check_eq(node._number_up() < 0, on_face, "a number that would go up over his face goes down, any other up (%s)" % off)
	var cam: MapCam = MapCam.now
	for look: MapCam in [MapCam.LAND, MapCam.CAVE] as Array[MapCam]:    # the lower the camera looks, the farther he hides him
		MapCam.now = look
		_bars_at(main, view, one, [Vector2(0, 34)])
		check(card.low, "a new map's camera: he hides him from farther")
		_bars_at(main, view, one, [Vector2(0, 54)])
		check(not card.low, "but not from anywhere")
		var over: float = node.number_over() + Config.NUMBER_RISE_PX + Config.NUMBER_LINE_PX - Cards3D.CHIN    # px of the picture, not of the ground
		for more: float in [-3.0, 5.0] as Array[float]:
			_bars_at(main, view, one, [Vector2(0, -20)])
			_bars_at(main, view, one, [Vector2(0, (over + more) * look.along / look.rise)])
			check_eq(node._number_up() < 0, more < 0.0, "nor does his number pass his face from anywhere (%.0f)" % more)
	MapCam.now = cam
	# a knife where it strikes, two more on the player's own place, two on one place beside him
	var places: Array[Vector2] = [Vector2(0, 22), Vector2.ZERO, Vector2.ZERO, Vector2(40, 0), Vector2(40, 0)]
	var foes: Array[HereticSim] = _hurt_foes(main, view, places)
	var at: Array[float] = _bars_at(main, view, foes, places)
	check(absf(minf(at[1], at[2]) - at[0] - Cards3D.BAR_ROW) < 0.01 and absf(maxf(at[1], at[2]) - at[0] - 2.0 * Cards3D.BAR_ROW) < 0.01,
		"those behind him have a row each under his, not on him (%s)" % [at])
	for i: int in 3:
		var low: Heretic = main.combat_views[main.current_map].heretics[foes[i].id]
		var from: float = _feet_of(view, view.cards._of[low]) - low._number_up() - UiText.LINE
		var last: float = maxf(at[1], at[2]) + Heretic.BAR_SIZE.y + 1.0
		check(from >= last - 0.01 and from < last + 1.0, "the number of each starts right under all three rows (%s, %.1f)" % [at, from])
	check(absf(absf(at[3] - at[4]) - Cards3D.BAR_ROW) < 0.01, "two on one place have theirs over each other (%s)" % [at])
	places[0].x = 12.0
	at = _bars_at(main, view, foes, places)
	check(minf(at[1], at[2]) < at[0] and absf(minf(at[1], at[2]) - _feet_of(view, view.cards._of[main.combat_views[main.current_map].heretics[foes[1].id]]) - Cards3D.LOW_BAR_Y) < 0.01,
		"beside him a bar stays at its own foe's feet (%s)" % [at])
	# a bar farther down than its line does not call a number away from its own foe's feet
	foes = _hurt_foes(main, view, [Vector2(-6, 2), Vector2(6, 23)])
	_bars_at(main, view, foes, [Vector2(-6, 2), Vector2(6, 23)])
	node = main.combat_views[main.current_map].heretics[foes[0].id]
	check_eq(-node._number_up() - UiText.LINE, ceili(Cards3D.BAR_UNDER), "another's bar farther down leaves it at his own feet")
	# one over a head that meets the striking knife's goes down, not onto it
	foes = _hurt_foes(main, view, [Vector2(0, 22), Vector2(0, 47)])
	at = _bars_at(main, view, foes, [Vector2(0, 22), Vector2(0, 47)])
	check(at[1] - at[0] >= Cards3D.BAR_ROW - 0.01, "a low bar and another's over his head do not meet (%s)" % [at])
	# raised, a bar is over its own foe's marks and the other's
	foes = _hurt_foes(main, view, [Vector2(40, 0), Vector2(40, 0)])
	for h: HereticSim in foes:
		h.stun_ticks = 600
	at = _bars_at(main, view, foes, [Vector2(40, 0), Vector2(40, 0)])
	node = main.combat_views[main.current_map].heretics[foes[0].id]
	check(node.marks_over_bar() > 0 and absf(at[0] - at[1]) >= node.marks_over_bar() + Heretic.BAR_SIZE.y + 2, "a raised bar clears the marks (%s, %d)" % [at, node.marks_over_bar()])
	# he behind walks off to the north, a frame at a time: his bar goes up the picture with him and never back
	foes = _hurt_foes(main, view, [Vector2(40, 0), Vector2(40, 0)])
	at = _bars_at(main, view, foes, [Vector2(40, 0), Vector2(40, -0.1)])
	var back: float = 0.0
	for i: int in 60:
		var now: Array[float] = _bars_at(main, view, foes, [Vector2(40, 0), Vector2(40, -0.1 - i * 0.3)], 1.0 / 60.0)
		back = maxf(back, now[1] - at[1])
		at = now
	check(back <= 1.01, "a bar shakes as its foe walks off (%.2f px back)" % back)    # an old map's words go by whole px
	a.heretics.assign(had)


## Knives round the player that came hurt: no blow is seen, whose flash is a lamp. They are whole at once, not fading in.
func _hurt_foes(main: Main, view: View3D, places: Array[Vector2]) -> Array[HereticSim]:
	var a: Arena = main.arenas[main.current_map]
	var foes: Array[HereticSim] = []
	a.heretics.clear()
	for by: Vector2 in places:
		foes.append(a.spawn_heretic(main.player.sim_position + by, HereticSim.KNIFE))
		foes[-1].hp = 5
	main._physics_process(1.0 / 60.0)
	view._process(1.0)
	return foes


## Where the bars of `foes` are drawn (px down the upper picture) once they stand at `places` round the player; after `delta` s, else at rest.
func _bars_at(main: Main, view: View3D, foes: Array[HereticSim], places: Array[Vector2], delta: float = 0.0) -> Array[float]:
	var at: Array[float] = []
	for i: int in foes.size():
		foes[i].pos = main.player.sim_position + places[i]
		main.combat_views[main.current_map].heretics[foes[i].id].show_sim(foes[i])
		main.combat_views[main.current_map].heretics[foes[i].id].modulate.a = 1.0
	for i: int in 1 if delta > 0.0 else 3:
		view.cards.follow(main.player.position, delta if delta > 0.0 else 1.0)
	for h: HereticSim in foes:
		var node: Heretic = main.combat_views[main.current_map].heretics[h.id]
		at.append((view.cards._of[node] as Cards3D.Card).loft_at.y + node.bar.position.y - node.bar_up)
	return at


## Where the feet of who is on `c` are seen (px down the upper picture).
func _feet_of(view: View3D, c: Cards3D.Card) -> float:
	return (c.at - view.cards.up_of(c.at)).y


## A placed lamp's light takes a crystal's colour and gives it back (CrystalLight), and so does its pane.
func _check_lamplight(main: Main, view: View3D) -> void:
	var w: GameWorld = main.world
	var c: Vector2i = Vector2i(main.player.position / Config.TILE) + Vector2i(-5, 0)
	var had: int = w.data.get_value(WorldData.Layer.PLACEABLE, c)
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
	var l: PointLight2D = w.fixtures.light_nodes[c]
	var drop: WorldData.Drop = WorldData.Drop.new(w.data.new_drop_id(), &"crystal_ice", 1, 0, (c + Vector2i.DOWN) * Config.TILE + Vector2i(8, 8))
	for put: bool in [false, true, false] as Array[bool]:
		if put:
			w.apply_edit(EditLog.WorldEdit.drop_put(drop))
		elif w.data.drops.has(drop.id):
			w.apply_edit(EditLog.WorldEdit.drop_remove(drop.id))
		w.fixtures._step_tints(CrystalLight.SEC)
		view._process(1.0 / 60.0)
		view._lamp(l, Vector3.ZERO)
		var want: Color = CrystalLight.light(w.data, &"crystal_ice") if put else View3D.LAMP_COLOUR
		check(view._lamps[l.get_instance_id()].light_color.is_equal_approx(want), "the lamp shines %s with%s a crystal by it" % [want, "" if put else "out"])
		var glass: Vector3 = view.cards._of[w.fixtures.nodes[c]].body.get_instance_shader_parameter(&"glass") if w.fixtures.nodes[c].has_meta(CrystalLight.GLASS) else Vector3.ZERO
		check_eq(glass != Vector3.ZERO, put, "and its pane")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, had))


## At night a procession's torch is a lamp to whoever stands by it: no more than HERO_MOST of all of them for him who bears it and for
## the player. By day it gives nothing, and takes nothing of him.
func _check_torches(main: Main, view: View3D) -> void:
	var a: Arena = main.arenas[main.current_map]
	var had: Array[HereticSim] = a.heretics.duplicate()
	a.heretics.clear()
	for by: Vector2 in [Vector2(12, -2), Vector2(-12, -2), Vector2(4, -12)] as Array[Vector2]:
		a.spawn_heretic(main.player.sim_position + by, HereticSim.KNIFE).torch = true
	main._physics_process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	var sky: Lighting = view.world.lighting
	var was: float = sky.daylight_shown
	for hour: float in [1.0, 0.0] as Array[float]:
		sky.show_daylight(hour)
		view._light(0.0)
		check_eq(view._hour, hour, "setup: the hour")
		for c: Cards3D.Card in view.cards._alive:
			c.mesh.visible = c.mesh.visible or c.node is Heretic  # they have only just come, and fade in
		view._calm_folk()
		var bearers: int = 0
		for c: Cards3D.Card in view.cards._alive:
			if is_instance_valid(c.node) and c.node is Heretic and (c.node as Heretic).torch != null:
				var gets: Vector2 = view.light_on(c.at)
				bearers += 1
				check(gets.y == 0.0 and (hour == 0.0 or gets.x > View3D.HERO_MOST + 0.3) and absf(gets.x * _calm_of(c) * view.lift - minf(gets.x * view.lift, View3D.HERO_MOST)) < 0.01 and (hour > 0.0 or _calm_of(c) == 1.0),
					"at %.0f his own torch gives him no more than HERO_MOST (%s, %.2f of it)" % [hour, gets, _calm_of(c)])
		check_eq(bearers, 3, "setup: three bear torches")
		var mine: Vector2 = view.light_on(view.cards._of[main.player].at)
		check(mine.y == 0.0 and (hour == 0.0 or mine.x > View3D.HERO_MOST) and mine.x * _calm_of(view.cards._of[main.player]) * view.lift <= View3D.HERO_MOST + 0.01, "nor the player more than HERO_MOST (%s)" % mine)
	sky.show_daylight(1.0)
	for c: Cards3D.Card in view.cards._alive:
		if is_instance_valid(c.node) and c.node is Heretic:
			(c.node as Heretic)._show_torch(false)  # he falls: a guest draws once more before his light is freed
	view._light(0.0)
	check_eq(view.light_on(view.cards._of[main.player].at).y, 0.0, "a torch that goes out is still a lamp")
	sky.show_daylight(was)
	view._light(0.0)
	a.heretics.assign(had)
	main._physics_process(1.0 / 60.0)


## A wall somebody built hides a lamp over all of its depth, its face over the tile below too; past it nothing does.
func _check_wall_shade(view: View3D) -> void:
	var d: WorldData = view.world.data
	var c: Vector2i = Vector2i(-1, -1)
	for y: int in range(4, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			var free: bool = c.x < 0
			for dy: int in range(-2, 4):
				for dx: int in range(-2, 3):
					free = free and not Movement.is_blocked(d, Vector2i(x + dx, y + dy)) and not Cave3D.rock(d, Vector2i(x + dx, y + dy))
			c = Vector2i(x, y) if free else c
	if not check(c.x >= 0, "setup: open ground for a wall"):
		return
	var kept: PackedByteArray = d.layers[WorldData.Layer.WALL].duplicate()
	var up: Vector3 = Vector3(0.0, View3D.CHEST, 0.0)
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.light_energy = 6.0
	lamp.shadow_enabled = true
	view._lamps[-1] = lamp
	var wrong: PackedStringArray = []
	var foot: Rect2 = Rect2()
	for built: bool in [false, true]:
		if built:
			d.layers[WorldData.Layer.WALL][c.y * d.size.x + c.x] = Walls.KIND_STONE
			foot = Walls3D.foot_of(d, c)
		for y: int in range(c.y * Config.TILE - 8, (c.y + 2) * Config.TILE + 9, 2):
			var here: Vector2 = Vector2(c.x * Config.TILE - 9.0, y + 0.5)
			lamp.position = view.ground.at(here + Vector2(34.0, 0.0)) + up
			view._lamps.erase(-1)
			var bare: float = view.light_on(here).x
			view._lamps[-1] = lamp
			var hidden: bool = view.light_on(here).x < bare + 0.01
			if hidden != (built and y + 0.5 > foot.position.y and y + 0.5 < foot.end.y):
				wrong.append("%d %s" % [y - c.y * Config.TILE, "hidden" if hidden else "lit"])
	check(foot.size.y > Config.TILE and wrong.is_empty(), "a wall hides the lamp over its %.0f px, no more and no less (wrong: %s)" % [foot.size.y, wrong])
	d.layers[WorldData.Layer.WALL] = kept
	view._lamps.erase(-1)
	lamp.free()


## Of five players three at most are looked at a frame, and each of them within two frames; between, his light still moves on.
func _check_crowd(main: Main, view: View3D) -> void:
	view.set_process(false)
	var card: Cards3D.Card = view.cards._of[main.player]
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.light_energy = 6.0
	lamp.shadow_enabled = true
	lamp.position = view.ground.at(card.at) + Vector3(0.0, View3D.CHEST, 1.5)
	view._lamps[-1] = lamp
	var friends: Array[Player] = []
	for i: int in 4:
		var friend: Player = Player.new()
		friend.process_mode = Node.PROCESS_MODE_DISABLED
		view.world.entities.add_child(friend)
		friend.setup(view.world.data, "miner", main.player.position)
		view.cards._dress(friend)
		view.cards._of[friend].at = card.at
		friends.append(friend)
	var folk: Array[Player] = view.cards.folk()
	check(folk.size() == 5, "setup: five of them (%d)" % folk.size())
	view._calm_folk()
	var looks: Dictionary[Player, int] = {}
	var most: int = 0
	var still: int = 0
	for frame: int in 4:
		await await_frames(1)
		for p: Player in folk:
			view.cards._of[p].shares[-1] = Vector2(0.0, 0.5)  # what no look gives: the lamp is seen whole, or by thirds
		view._calm_folk(0.015)
		var now: int = 0
		for p: Player in folk:
			var share: Vector2 = view.cards._of[p].shares[-1]
			now += int(share.y != 0.5)
			looks[p] = looks.get(p, 0) + int(share.y != 0.5)
			still += int(not is_equal_approx(share.x, 0.1))
		most = maxi(most, now)
	check(most <= 3 and folk.all(func(p: Player) -> bool: return looks[p] == 2), "looked at in turn (%d at most, %s in four frames)" % [most, looks.values()])
	check(still == 0, "all of them move on every frame (%d did not)" % still)
	for friend: Player in friends:
		friend.free()
	view._lamps.erase(-1)
	card.shares.clear()
	lamp.free()
	view.set_process(true)


## By night above ground his own faint light reaches farther with a torch in his hand, and stronger, with no other lamp; by day there is none of it.
func _check_torch_held(main: Main, view: View3D) -> void:
	var l: Lighting = view.world.lighting
	var was: Array = [l.evening_on, l.daylight_shown, main.player.torch_glow]
	var lamps: int = view.find_children("*", "OmniLight3D", true, false).size()
	l.evening_on = true
	for hour: float in [1.0, 0.0]:
		l.daylight_shown = hour
		var seen: Array[Vector2] = []
		for held: float in [0.0, 1.0]:
			main.player.torch_glow = held
			view._process(0.0)
			view._process(0.0)
			seen.append(Vector2(view.near_lamp.omni_range, view.near_lamp.light_energy if view.near_lamp.visible else 0.0))
		check(seen[1].x > seen[0].x * 1.2 and (seen[1].y > seen[0].y * 1.3 if hour > 0.0 else seen[1].y == 0.0), "hour %.0f: a torch in his hand (%s, bare %s)" % [hour, seen[1], seen[0]])
	check(view.find_children("*", "OmniLight3D", true, false).size() <= lamps, "no lamp more")
	var friend: Player = main.add_ally("miner", false)
	await await_frames(3)
	l.evening_on = true  # the frames between had the day's own
	l.daylight_shown = 1.0
	view._process(0.0)
	for lit: bool in [true, false] as Array[bool]:
		friend.torch_glow = float(lit)
		friend._light_body()
		var id: int = friend.body_light.get_instance_id()
		var till: int = Time.get_ticks_msec() + 3000  # it goes out bit by bit, by the frames' own time (_dies)
		while Time.get_ticks_msec() < till:
			view._process(0.0)
			if lit or not view._lamps.has(id) or not view._lamps[id].visible:
				break
			await await_frames(1)
		check_eq(view._lamps.has(id) and view._lamps[id].visible and view._lamps[id].light_energy > 0.5, lit, "a friend's torch lights the place by night (%s; hour %.2f, %.2f)" % [lit, view._hour, friend.body_light.energy])
	main.allies.erase(friend)
	main.world.entities.remove_child(friend)
	friend.free()
	l.evening_on = was[0]
	l.daylight_shown = was[1]
	main.player.torch_glow = was[2]
	view._process(0.0)


## Every 3D light there is a lamp of the map (View3D's own, the town's, a wide dungeon's) or one of DEEDS: a new one that is neither would not count.
func _check_grouped(view: View3D) -> void:
	var lost: PackedStringArray = []
	for n: Node in view.find_children("*", "OmniLight3D", true, false):
		var l: OmniLight3D = n as OmniLight3D
		if l != view.near_lamp and l != view.altar_lamp and not view._lamps.values().has(l) and not l.is_in_group(View3D.DEEDS) and not l.is_queued_for_deletion() \
			and (view.town == null or not view.town.is_ancestor_of(l)) and (view.delve == null or not view.delve.is_ancestor_of(l)):
			lost.append(str(view.get_path_to(l)))
	check(lost.is_empty(), "every light is a lamp or a deed (not: %s)" % ", ".join(lost))
	# and where one is made only for a moment, by the code
	for file: String in DirAccess.get_files_at("res://view3d"):
		if file.ends_with(".gd") and not file in ["view3d.gd", "town3d.gd"]:
			var code: String = FileAccess.get_file_as_string("res://view3d/" + file)
			check(code.count("OmniLight3D.new()") + code.count("Glow.new()") == code.count("add_to_group(View3D.DEEDS)"), "%s puts each light it makes in DEEDS" % file)


## Only the river village's day lifts the light on people: whatever it was, the hour puts it back.
func _check_lift(view: View3D, where: String) -> void:
	view.lift = 2.0
	view._set_hour(maxf(view._hour, 0.0))
	check_eq(view.lift, 1.0, "%s nothing is lifted" % where)


static func _calm_of(c: Cards3D.Card) -> float:
	var v: Variant = c.mesh.get_instance_shader_parameter(&"calm")
	if v == null:
		return 1.0
	var much: float = v
	return much


func _check_meshes() -> void:
	var without: PackedStringArray = []
	var keys: Array[StringName] = [&"stump"]
	for kind: int in [Village.Kind.OAK, Village.Kind.NEAR]:
		for k: String in Village.layout(kind).solids:
			keys.append(StringName(k))
	for i: int in SolidArt.TREES:
		keys.append(StringName("tree_%d" % i))
	for k: StringName in keys:
		var m: ArrayMesh = Solids3D.mesh(k)
		if m == null and SolidArt.spec(k).what != &"tower":  # the chapel's mesh has it
			without.append(k)
	check(without.is_empty(), "%d solids have meshes (without: %s)" % [keys.size(), ", ".join(without)])
	var was: bool = Solids3D.crowned
	Solids3D.crown(Village.Kind.RIVER)  # with its art: its leaves, a tree for each of the old ones, no wider than the fading of what hides a figure goes by
	for i: int in SolidArt.TREES if Solids3D.crowned else 0:
		var k: StringName = StringName("tree_%d" % i)
		var m: ArrayMesh = Solids3D.mesh(k)
		check(m != null and Solids3D._leaf(k) != Solids3D.TURNED, "%s has its crown and its leaves' colour" % k)
		Solids3D.crowned = false
		var old: ArrayMesh = Solids3D.mesh(k)
		Solids3D.crowned = true
		check(m != old, "%s is not the old one" % k)
		var grown: Vector3 = m.get_aabb().size / old.get_aabb().size if m != null else Vector3.ZERO
		check(minf(grown.x, grown.y) > 0.85 and maxf(grown.x, grown.y) < 1.15, "%s is as large as it was: %s" % [k, grown])
	Solids3D.crown(Village.Kind.OAK)
	check(not Solids3D.crowned and Solids3D._leaf(&"tree_0") == Solids3D.TURNED, "the oak village's land keeps the old crowns")
	Solids3D.crowned = was
	without.clear()
	for v: Array in Cards3D.bodies().values():
		var key: StringName = v[0]
		var file: String = v[3]
		if Solids3D.mesh(key, file) == null:
			without.append(key)
	check(without.is_empty(), "and so have what is placed, found or stands in a dungeon (without: %s)" % ", ".join(without))
	var flat: PackedStringArray = []
	for p: int in FixtureView.FABLE_FURNITURE:
		if not Cards3D.bodies().has(FixtureView.furniture_texture(p)):
			flat.append(str(p))
	check(flat.is_empty(), "every station, chest and circle is a solid (not: %s)" % ", ".join(flat))


func _card_of(view: View3D, n: Node) -> Cards3D.Card:
	return view.cards._of.get(n, null)


## What a player places, what lies about to be picked up, the flowers.
func _check_props(main: Main, view: View3D) -> void:
	var world: GameWorld = main.world
	var d: WorldData = world.data
	var at: Vector2i = Vector2i(main.player.position / Config.TILE) + Vector2i(-6, 4)
	var had: PackedInt32Array = []
	var cells: Array[Vector2i] = [at, at + Vector2i(1, 0), at + Vector2i(2, 0), at + Vector2i(4, 0)]
	for c: Vector2i in cells:
		had.append(d.get_value(WorldData.Layer.PLACEABLE, c))
	var chest: Rect2i = Rect2i(at, Config.CHEST_FOOTPRINT)
	d.put_placeable(chest, WorldData.PLACEABLE_CHEST)
	d.put_placeable(Rect2i(cells[3], Vector2i.ONE), WorldData.PLACEABLE_LANTERN)
	world.fixtures._add_tables()
	world.fixtures.update_cell(cells[3])
	await await_frames(2)
	var c: Cards3D.Card = _card_of(view, world.fixtures.nodes[at])
	if check(c != null and c.body != null, "a chest put down is a solid"):
		check(c.body.visible and c.body.mesh == Solids3D.mesh(&"storage_chest", "props") and c.cell < 0 and not c.mesh.visible, "and nothing but the solid")
	world.fixtures.show_chest_open(chest)
	await await_frames(2)
	c = _card_of(view, world.fixtures.nodes[at])
	check(c != null and c.body != null and c.body.mesh == Solids3D.mesh(&"storage_chest_open", "props"), "opened, its lid is up")
	c = _card_of(view, world.fixtures.nodes[cells[3]])
	if check(c != null and c.body != null, "a lantern post is a solid"):
		check((c.node.get_node(^"Glow") as CanvasItem).visibility_layer == Flat3D.NOWHERE, "whose glass shines by itself")
		c.node.modulate = Color(1.0, 0.55, 0.45)
		await await_frames(1)
		var tint: Vector3 = c.body.get_instance_shader_parameter(&"tint")
		check(tint.is_equal_approx(Vector3(1.0, 0.55, 0.45)), "a flash on the whole thing is on its solid (%s)" % tint)
	world.fixtures.show_chest_open(Rect2i())
	for i: int in cells.size():
		d.set_value(WorldData.Layer.PLACEABLE, cells[i], had[i])
	world.fixtures._add_tables()
	world.fixtures.update_cell(cells[3])
	await await_frames(2)
	var solid: int = 0
	var wrong: PackedStringArray = []
	var turns: Dictionary[float, bool] = {}
	for tile: Vector2i in world.items.plants:
		c = _card_of(view, world.items.plants[tile])
		var id: String = WorldItems.gatherable_at(d, tile)
		if c == null or (c.mesh.mesh == Cards3D.unit()) != id.begins_with("wild_"):
			wrong.append(id)
		elif not id.begins_with("wild_"):
			solid += 1
			turns[c.mesh.rotation.y] = true
	check(wrong.is_empty() and solid > 20, "%d stones and mushrooms are solids, the herbs are not (%s)" % [solid, ", ".join(wrong)])
	check(turns.size() > solid / 2, "and lie each their own way (%d)" % turns.size())
	var stand: int = 0
	var lies: Texture2D = DecorView.textures()[Decor3D.LIES[0]]
	view.decor.finish()
	for s: Sprite2D in world.decor.sprites.values():
		if (s.visibility_layer == Flat3D.NOWHERE) == (s.texture == lies):
			wrong.append(s.name)
		stand += int(s.texture != lies)
	check(wrong.is_empty() and stand > 100 and _flowers(view) == stand, "%d flowers and tufts stand, the leaves lie (%d)" % [stand, _flowers(view)])
	_check_drifts(view, d)
	_check_clumps(view)
	var one: Vector2i = Walls.NO_CELL
	for tile: Vector2i in world.decor.sprites:
		if world.decor.sprites[tile].texture != lies:
			one = tile
	d.layers[WorldData.Layer.WALL][(one.y - 1) * d.size.x + one.x] = Walls.KIND_STONE
	world.decor.update_cell(one + Vector2i(0, -1))
	await await_frames(2)
	check(world.decor.sprites.has(one) and _flowers(view) < stand, "nor the one a wall's face covers")
	d.layers[WorldData.Layer.WALL][(one.y - 1) * d.size.x + one.x] = Walls.KIND_NONE
	world.decor.update_cell(one + Vector2i(0, -1))
	await await_frames(2)
	d.set_value(WorldData.Layer.PLACEABLE, one, WorldData.PLACEABLE_TORCH)
	world.decor.update_cell(one)
	await await_frames(2)
	check_eq(_flowers(view), stand - 1, "a tile built on has none")
	d.set_value(WorldData.Layer.PLACEABLE, one, WorldData.PLACEABLE_NONE)
	world.decor.update_cell(one)
	await await_frames(2)


func _flowers(view: View3D) -> int:
	view.decor.finish()
	var n: int = 0
	for m: MultiMeshInstance3D in view.decor.get_children():
		if not m.is_queued_for_deletion():
			n += m.multimesh.instance_count
	for k: Vector2i in view.decor.drifts:
		n -= view.decor.drifts[k]
	return n


## R107: the meadow's drifts: some tiles thick, others bare, nothing in the village, on what is built or beside an herb.
func _check_drifts(view: View3D, d: WorldData) -> void:
	var thick: int = 0
	var bare: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			var n: int = Decor3D.cards_at(c).size() if Decor3D.may_grow(d, c) else 0
			thick += int(n >= 3)
			bare += int(n == 0 and DecorView.free_grass(d, c) and not Village.near(d, c))
	check(thick > 300 and bare > thick, "%d tiles thick, %d bare" % [thick, bare])
	var wrong: PackedStringArray = []
	var near: Dictionary[Vector2i, float] = {}
	for tile: Vector2i in view.world.items.plants:
		near = view.decor._growing(tile / DecorView.SQUARE)
		if near.get(tile + Vector2i(1, 1), 0.0) != -1.0 and (tile + Vector2i(1, 1)) / DecorView.SQUARE == tile / DecorView.SQUARE:
			wrong.append(str(tile))
	check(wrong.is_empty(), "every herb keeps its tiles clear (%s)" % ", ".join(wrong))
	for lies: int in WorldData.BAGS:
		var spot: Vector2i = view.world.items.plants.keys()[0] / DecorView.SQUARE * DecorView.SQUARE + Vector2i.ONE * (DecorView.SQUARE / 2)
		while near_of(view, spot) == -1.0 or d.get_value(WorldData.Layer.PLACEABLE, spot) != WorldData.PLACEABLE_NONE:
			spot += Vector2i.RIGHT
		d.set_value(WorldData.Layer.PLACEABLE, spot, lies)
		check_eq(near_of(view, spot), -1.0, "and so does what holds things (%s)" % WorldData.PLACEABLE_NAMES[lies])
		d.set_value(WorldData.Layer.PLACEABLE, spot, WorldData.PLACEABLE_NONE)
	# the grass gives way to who walks through it and rises behind them; who is gone leaves nothing
	view.decor.tread({1: Vector2(100, 100), 2: Vector2(300, 100)}, 0.1)
	view.decor.tread({1: Vector2(110, 100)}, 0.1)
	check(view.decor._trod.size() == 1 and view.decor._trod[1].x > 100.0 and view.decor._trod[1].x < 110.0, "the trodden place comes after the walker (%s)" % view.decor._trod)
	var trod_at: Vector3 = view.ground.at(Vector2(110, 100))
	var trod_told: Vector4 = view.decor.feet[0]
	check(view.decor.walk == 1 and view.decor.feet.size() == Decor3D.FEET and Vector2(trod_told.x, trod_told.y).is_equal_approx(Vector2(trod_at.x, trod_at.z)) and trod_told.z < trod_told.x,
			"and the village's beds are told the same (%s)" % trod_told)
	# it lies down where something was dropped, soon, and rises when that is gone; the nearest are told of, another map's never
	view.decor.press({7: Vector2(100, 100)}, Decor3D.DOWN_SEC * 0.5)
	check(is_equal_approx(view.decor._pressed[7].z, 0.5), "half down (%s)" % view.decor._pressed)
	view.decor.press({7: Vector2(100, 100)}, 1.0)
	check(is_equal_approx(view.decor._pressed[7].z, 1.0), "all the way and no farther")
	view.decor.press({}, Decor3D.UP_SEC * 0.5)
	check(is_equal_approx(view.decor._pressed[7].z, 0.5) and view.decor._lain == 1, "half up again")
	view.decor.press({}, Decor3D.UP_SEC)
	check(view.decor._pressed.is_empty() and view.decor._lain == 0, "nothing lies there now")
	# a tree by a square's edge: the next square knows of it; what grows at its foot stays when it is felled or burnt
	for c: Vector2i in view.world.fixtures.nodes:
		if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE and c.x % DecorView.SQUARE == DecorView.SQUARE - 1 and not Village.near(d, c):
			var at: int = view.decor._rev
			var foot: Dictionary[Vector2i, float] = view.decor._growing(c / DecorView.SQUARE)
			view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_STUMP))
			check(view.world.decor.changed[c / DecorView.SQUARE + Vector2i(1, 0)] > at, "felled by the edge: the next square is drawn again too")
			check(view.decor._growing(c / DecorView.SQUARE) == foot, "and its undergrowth stays")
			view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TREE))
			break


## Decor3D._growing of tile `c`.
static func near_of(view: View3D, c: Vector2i) -> float:
	return view.decor._growing(c / DecorView.SQUARE).get(c, 0.0)


## The river village's own plants on its open land (FieldPlants): flowers tell of healed land, a bed is of two colours at most, no more is drawn than of
## the old meadow. By the tile, the map and its seed alone. Their pictures are not here: stand-ins of one px.
func _check_clumps(view: View3D) -> void:
	var d: WorldData = SurfaceGen.generate(8, Config.MAP_SIZE, Village.Kind.RIVER)
	check(d.ash_first.size() > 100 and d.ash_first.keys().all(func(c: Vector2i) -> bool: return Purify.is_corrupted(d, c)), "the first ash is known (%d tiles)" % d.ash_first.size())
	var village: Rect2i = Village.rect(d)
	var light: SafeZone = SafeZone.for_world(d)
	var beside: Vector2i = Vector2i(village.get_center().x, village.position.y - 1)
	var ash: Vector2i = d.ash_first.keys()[0]
	check_eq(FieldPlants.bloom(d, ash, village, light), 1.0, "healed land")
	check_eq(FieldPlants.bloom(d, Vector2i(beside.x, 1), village, light), 0.0, "plain land")
	check_between(FieldPlants.bloom(d, beside, village, light), 0.1, 0.5, "a little of it by the village")
	check_eq(FieldPlants.bloom(d, beside, village, SafeZone.new((Vector2(beside) + Vector2(0.5, 0.5)) * Config.TILE, 20.0)), 1.0, "in the altar's light")
	var n: PackedInt32Array = [0, 0, 0]
	var petals: PackedInt32Array = [0, 0]
	var wrong: int = 0
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			n[2] += Decor3D.cards_at(c).size()
			for healed: int in 2:
				var clumps: Array[Vector3i] = FieldPlants.on(c, INF, healed)
				n[healed] += clumps.size()
				var colours: Vector2i = FieldPlants._colours(c, healed)
				for e: Vector3i in clumps:
					var kind: int = e.x / FieldPlants.IN_ROW
					if kind >= FieldPlants.Kind.WHITE and kind < FieldPlants.Kind.TUFT:
						petals[healed] += 1
						wrong += int(not kind in [colours.x, colours.y, colours.x + FieldPlants.ONE] or healed == 1 and kind in [FieldPlants.Kind.RED, FieldPlants.Kind.ONE_RED])
	check(petals[0] * 8 < n[0] and petals[1] * 2 > n[1], "flowers: %d of %d clumps on plain land, %d of %d on healed" % [petals[0], n[0], petals[1], n[1]])
	check_eq(wrong, 0, "one bed, two colours at most, no red on healed land")
	check(n[0] <= n[2], "%d clumps on plain land, %d cards of the old meadow" % [n[0], n[2]])
	var w: GameWorld = view.world
	var had: Array[Array] = FieldPlants._at
	var row: Array[Rect2i] = [Rect2i(0, 0, 1, 1)]
	FieldPlants._at = []
	for i: int in FieldPlants.Kind.size():
		FieldPlants._at.append(row)
	var grown: Array[Decor3D] = []
	for i: int in 2:  # the second as a world opened again: nothing remembered
		var m: Decor3D = Decor3D.new()
		m.setup(w.decor, view.ground, view.cards)
		m._fine = true
		m.follow(view.main.player.position)
		m.finish()
		grown.append(m)
	var same: bool = grown[0]._all.size() == grown[1]._all.size()
	for k: Vector2i in grown[0]._all:
		same = same and grown[0]._all[k].multimesh.instance_count == grown[1]._all[k].multimesh.instance_count and grown[0].drifts[k] == grown[1].drifts[k]
	check(same and not grown[0]._all.is_empty(), "the same clumps in a world opened again")
	var was: Rect2i = w.data.altar_rect
	w.data.altar_rect.position += Vector2i(6, 0)
	grown[0]._see_light()
	check(not grown[0]._due.is_empty() and grown[0]._due.size() < grown[0]._all.size(), "a moved altar: where its light was and is, it grows again (%d squares)" % grown[0]._due.size())
	w.data.altar_rect = was
	for m: Decor3D in grown:
		m.free()
	FieldPlants._at = had


## The pond's jetty: whoever walks on it stands on its planks, and the way up to them has no step. What a figure draws under its foot is taken as
## near as the ground there (foot.gdshaderinc).
func _check_jetty(view: View3D) -> void:
	var g: Ground3D = view.ground
	check_eq(g.decks.size(), 1, "one jetty")
	var r: Rect2 = g.decks[0]
	var on: int = 0
	var low: PackedStringArray = []
	for y: int in range(int(r.position.y) - 24, int(r.end.y) + 24):
		for x: int in range(int(r.position.x) - 24, int(r.end.x) + 24):
			var p: Vector2 = Vector2(x, y)
			if not Movement.can_stand(view.world.data, p):
				continue
			on += int(r.has_point(p))
			if g.height(p) < -0.2:
				low.append("%s %.2f" % [p, g.height(p)])
	check(on > 100 and low.is_empty(), "nobody on it or beside it stands on the pond's bed (%d px on the planks; %d low: %s)" % [on, low.size(), low.slice(0, 5)])
	var jump: float = 0.0
	for x: int in range(int(r.position.x) - 24, int(r.end.x)):
		jump = maxf(jump, absf(g.height(Vector2(x + 1, r.get_center().y)) - g.height(Vector2(x, r.get_center().y))))
	check(jump < 0.12, "no step on the way (%.2f)" % jump)
	view.cards.follow(view.main.player.position)
	var c: Cards3D.Card = view.cards._of[view.main.player]
	check_eq(c.under, 24.0 / c.src.size.y, "his cell hangs 24 px under his foot")
	# the same px of the picture: on the ground a tool's head on the card, 11 px under the foot, and the ground itself
	var foot: Vector3 = g.at(view.main.player.position)
	var fwd: Vector3 = -view.cam.global_basis.z
	var head: Vector3 = foot + Vector3(0, -11.0 * Ground3D.PX / cos(MapCam.OLD.angle), 0)
	var ground: Vector3 = foot + Vector3(0, 0, 11.0 * Ground3D.PX / MapCam.OLD.sine)
	check((head - ground).cross(fwd).length() < 0.02, "setup: one line of sight")
	check(absf((foot.y - head.y) / MapCam.OLD.sine - (head - ground).dot(fwd)) < 0.02, "the shader brings it as near as the ground (%.2f)" % (head - ground).dot(fwd))


## R89: the village's water frozen: a plate over it, and whoever walks there stands on the plate and not on the bed.
func _check_ice(view: View3D) -> void:
	var d: WorldData = view.world.data
	var deep: Array[Vector2i] = []
	for c: Vector2i in Village.layout_of(d).water:
		var at: Vector2i = Village.origin_of(d) + c
		if view.ground.height((Vector2(at) + Vector2(0.5, 0.5)) * Config.TILE) < -0.4:
			deep.append(at)
	check(deep.size() > 9 and view.ice != null, "the pond is deeper than its water's height on %d tiles" % deep.size())
	for on: bool in [true, false]:
		for c: Vector2i in deep:
			view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_ICE if on else WorldData.PLACEABLE_VILLAGE_WATER))
		view.ice.follow(0.0)
		view.ice.follow(1.0)
		var off: PackedStringArray = []
		for c: Vector2i in deep:
			var foot: float = view.ground.height((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE)
			if is_equal_approx(foot, Ice3D.TOP) != on or view.ice.plates.has(c) != on or view.ground.bed((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE) > -0.4:
				off.append("%s %.2f" % [c, foot])
		if on:
			var jump: float = 0.0
			for c: Vector2i in deep:  # from the ice to the banks round it, a px at a time
				for way: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT] as Array[Vector2]:
					for px: int in 40:
						var from: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE + way * px
						jump = maxf(jump, absf(view.ground.height(from + way) - view.ground.height(from)))
			check(jump < 0.12, "no step on the way off the ice (%.2f)" % jump)
		check(off.is_empty(), "%s: %s" % ["frozen, it is walked on over the water" if on else "thawed, the plates are gone", ", ".join(off)])
	check(Ice3D.TOP > View3D.POND_Y, "the ice lies over the water")
	# the warnings and rings, which the floor has, lie over what covers it too
	var over: Array[AABB] = []
	for n: Node in view.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == view._signs_mat:
			over.append((n as MeshInstance3D).transform * (n as MeshInstance3D).get_aabb())
	var bare: PackedStringArray = []
	for c: Vector2i in deep:
		var up: Vector3 = view.ground.at((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE)
		up.y = Ice3D.TOP
		if not over.any(func(b: AABB) -> bool: return b.position.y > up.y and b.position.y < up.y + 0.05 and b.grow(0.1).has_point(Vector3(up.x, b.position.y, up.z))):
			bare.append(str(c))
	check(bare.is_empty(), "the signs lie over the pond and its ice (not: %s)" % ", ".join(bare))
	var plank: Vector2 = view.ground.decks[0].get_center()
	check(over.any(func(b: AABB) -> bool: return b.position.y > Ground3D.DECK_TOP and b.grow(0.1).has_point(Vector3(plank.x * Ground3D.PX, b.position.y, plank.y / Ground3D.A * Ground3D.PX))),
		"and over the jetty's planks")



static func _bursts(view: View3D) -> int:
	return view.debris.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


## A crop springs up as it grows and throws leaves as it ripens, a seed's earth flies; a whole field at once no more than so much, none of it out of the
## window or in a world just taken over.
func _check_grows(view: View3D) -> void:
	var g: Grows3D = view.grows
	var w: GameWorld = view.world
	var veg: int = WorldData.Layer.VEGETATION
	var here: Vector2i = Vector2i((view.main.player.position / Config.TILE).floor())
	var kept: PackedByteArray = w.data.layers[veg].duplicate()
	var cells: Array[Vector2i] = []
	for y: int in range(-5, 6):
		for x: int in range(-9, 10):
			cells.append(here + Vector2i(x, y))
	var put: Callable = func(c: Vector2i, stage: int) -> void: w.apply_edit(EditLog.WorldEdit.new(veg, c, Farming.Field.new(Farming.KIND_HEALING, stage).value()))
	for c: Vector2i in cells:
		w.apply_edit(EditLog.WorldEdit.new(veg, c, 0))
	g.since = Time.get_ticks_msec()
	var before: int = _bursts(view)
	put.call(here, 0)
	put.call(here, 1)
	check(g.plots.is_empty() and _bursts(view) == before, "what comes in with a world just taken over did not grow now")
	g.since -= Grows3D.FRESH_MSEC
	w.apply_edit(EditLog.WorldEdit.new(veg, here, 0))
	await await_frames(1)
	before = _bursts(view)
	put.call(here, 0)
	check(g.plots.is_empty() and _bursts(view) == before + 1, "a seed: earth flies, nothing springs")
	put.call(here, 1)
	check(g.plots.has(here) and g._leaves.is_empty() and _bursts(view) == before + 1, "its next stage: it springs, no leaves")
	w.apply_edit(EditLog.WorldEdit.new(veg, here, 0))
	g.plots.clear()
	before = _bursts(view)
	put.call(here, 1)
	check(g.plots.has(here) and _bursts(view) == before, "one the wind has sown (WildGrowth.sown) springs too")
	g.plots[here] = 0.0
	g.follow(view, Grows3D.SEC * 0.3)
	var card: Cards3D.Card = _card_of(view, w.fields.crops[here])
	if card == null:
		view.cards._dress(w.fields.crops[here])
		card = _card_of(view, w.fields.crops[here])
	g.follow(view, 0.0)
	var high: float = card.mesh.scale.y
	g.follow(view, Grows3D.SEC)
	check(g.plots.is_empty() and high > card.mesh.scale.y * 1.05, "higher than it is, then as it is (%.3f, %.3f)" % [high, card.mesh.scale.y])
	var plain: Vector3 = card.mesh.scale
	view.cards.stretch(w.fields.crops[here], Grows3D.LOW)
	check(card.mesh.scale.y < plain.y * 0.99 and card.mesh.scale.x > plain.x * 1.01, "the lower the wider")
	w.fields.crops[here].visible = false
	view.cards.stretch(w.fields.crops[here], Grows3D.LOW)
	var hid: Vector3 = card.mesh.scale
	view.cards.stretch(w.fields.crops[here], Grows3D.LOW)
	check(card.mesh.scale == hid, "a hidden one does not shrink on")
	w.fields.crops[here].visible = true
	view.cards.stretch(w.fields.crops[here], 1.0)
	g.plots[here] = 0.0
	g._leaves[here] = true
	before = _bursts(view)
	for i: int in 3:
		g.follow(view, 0.0)
	g.follow(view, 0.01)
	g.follow(view, 0.01)
	check_eq(_bursts(view), before + 1, "leaves once, though a frame took no time")
	g.follow(view, Grows3D.SEC)
	w.apply_edit(EditLog.WorldEdit.new(veg, here, Farming.Field.new(Farming.KIND_HEALING, 1, true).value()))
	check(g.plots.is_empty(), "it is watered: it does not spring")
	put.call(here + Vector2i(17, 0), 1)
	check(g.plots.is_empty(), "out of the window: nothing")
	w.apply_edit(EditLog.WorldEdit.new(veg, here + Vector2i(17, 0), kept[(here.y * w.data.size.x) + here.x + 17]))
	for c: Vector2i in cells:
		put.call(c, Farming.RIPE_STAGE - 1)
	g.plots.clear()
	await await_frames(1)
	before = _bursts(view)
	for c: Vector2i in cells:
		put.call(c, Farming.RIPE_STAGE)
	var all: int = g.plots.size()
	var waits: Dictionary[float, bool] = {}
	for c: Vector2i in g.plots:
		waits[g.plots[c]] = true
	var longest: float = waits.keys().max()
	check(waits.size() > all / 4 and longest <= Grows3D.WAIT, "each waits a little of its own (%d of %d)" % [waits.size(), all])
	var were: Array[Vector2i] = g.plots.keys()
	g.follow(view, 0.0)
	var far: float = 0.0
	var left_out: float = INF
	for c: Vector2i in were:
		var off: float = Debris3D.on_tile(c).distance_to(view.main.player.position)
		if g.plots.has(c):
			far = maxf(far, off)
		else:
			left_out = minf(left_out, off)
	check(far <= left_out, "the nearest to him (%.0f, %.0f px)" % [far, left_out])
	check(all > Grows3D.MOST and g.plots.size() == Grows3D.MOST and g._leaves.size() == Grows3D.MOST_BITS, "a field of %d ripens at once: %d spring, %d throw leaves" % [
		all, g.plots.size(), g._leaves.size()])
	for i: int in 60:
		view.debris._frame = -1  # as another frame
		g.follow(view, 0.02)
	var thrown: int = _bursts(view) - before
	check(g.plots.is_empty() and thrown == Grows3D.MOST_BITS, "each once (%d)" % thrown)
	for c: Vector2i in cells:
		w.apply_edit(EditLog.WorldEdit.new(veg, c, kept[c.y * w.data.size.x + c.x]))
	g.plots.clear()
	await await_frames(1)


## A wall that breaks, comes down or goes up throws stone or dust; a door that opens does not.
func _check_debris(view: View3D) -> void:
	var rock: int = Walls.KIND_ROCK
	for row: Array in [[rock, Walls.pack(rock, 1), Debris3D.Kind.HIT], [Walls.pack(rock, 2), 0, Debris3D.Kind.BREAK], [0, Walls.KIND_STONE, Debris3D.Kind.PUT],
			[Walls.KIND_DOOR_OPEN, 0, Debris3D.Kind.BREAK], [Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN, Debris3D.Kind.NONE], [rock, rock, Debris3D.Kind.NONE]] as Array[Array]:
		var was: int = row[0]
		var now: int = row[1]
		check_eq(Debris3D.kind_of(was, now), row[2], "wall %d to %d" % [was, now])
	var c: Vector2i = Vector2i((view.main.player.position / Config.TILE).floor()) + Vector2i(2, 0)
	var before: int = view.debris.get_child_count()
	Debris3D.edited(view.world, EditLog.WorldEdit.new(WorldData.Layer.WALL, c, 0), Walls.KIND_STONE)
	check_eq(view.debris.get_child_count(), before + 2, "stone and dust")
	Debris3D.edited(view.world, EditLog.WorldEdit.new(WorldData.Layer.WALL, c + Vector2i(60, 0), 0), Walls.KIND_STONE)
	check_eq(view.debris.get_child_count(), before + 2, "far away: nothing")
	Debris3D.edited(view.world, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_CHEST), WorldData.PLACEABLE_NONE)
	check_eq(view.debris.get_child_count(), before + 3, "a chest put down: dust")
	Debris3D.edited(view.world, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_STUMP), WorldData.PLACEABLE_TREE)
	check_eq(view.debris.get_child_count(), before + 3, "a tree has its own way to go")
	var h: HereticSim = HereticSim.new()
	h.state = HereticSim.State.DEAD
	h.state_ticks = HereticSim.death_ticks() + Config.HERETIC_CORPSE_TICKS - Heretic.ASH_TICKS
	check_eq(h.ashen(Heretic.ASH_TICKS), 0.0, "a corpse lies whole")
	h.state_ticks += Heretic.ASH_TICKS
	check(h.finished() and h.ashen(Heretic.ASH_TICKS) == 1.0, "all ash when it is gone")


## Many struck down at once: the most that throw bits (Fall).
func _check_shed(view: View3D) -> void:
	var before: int = view.debris.get_child_count()
	for i: int in 20:
		view.debris.shed(view.main.player.position, Vector2.LEFT, true)
	check_eq(view.debris.get_child_count(), before + 2 * Debris3D.SHED_AT_ONCE, "of twenty struck down at once so many throw bits and dust")
	check((view.debris.get_child(-2) as Node3D).basis.z.is_equal_approx(Vector3.LEFT), "away from the blow")
	view.debris._sheds.clear()
	before = view.debris.get_child_count()
	for i: int in 20:
		view.debris.shed(view.main.player.position, Vector2.LEFT, true)
		for j: int in view.debris._sheds.size():
			view.debris._sheds[j].x = -1  # as other frames
	check_eq(view.debris.get_child_count(), before + 2 * Debris3D.shed_most, "and so many in a time")
	before = view.debris.get_child_count()
	for kind: int in Debris3D.LANDS.keys() + [Arena.BurstKind.TAUNT, Arena.BurstKind.HOLY]:
		view.debris._lands.clear()
		var b: Arena.Burst = Arena.Burst.new()
		b.kind = kind
		b.pos = view.main.player.position
		b.radius = 32.0
		view.debris.land(b)
		b.blow = true  # a basic blow's that borrows its picture
		view.debris.land(b)
	check_eq(view.debris.get_child_count(), before + 2 * Debris3D.LANDS.size(), "a skill that strikes the ground throws earth and dust, one of light nothing")
	for i: int in 9:
		var one: Arena.Burst = Arena.Burst.new()
		one.kind = Arena.BurstKind.SLAM
		one.pos = view.main.player.position
		one.radius = 40.0
		view.debris.land(one)
	check_eq(view.debris._lands.size(), Debris3D.lands_most, "and of nine at once so many")



## Ground taken back: a faint line round the shrine the row speaks of, on the ground's own tiles, and light round it once when the last ash is gone.
func _check_edge(view: View3D) -> void:
	var main: Main = view.main
	var rite: Rite3D = view.rite
	var c: Vector2i = Vector2i((main.player.position / Config.TILE).floor())
	var before: int = rite.get_child_count()
	rite.show_edge(c)
	rite.show_edge(c)
	check(rite.edge != null and rite.get_child_count() == before + 1, "one line, told each frame")
	var mid: Vector2 = rite.edge.get_instance_shader_parameter(&"mid")
	var reach: float = rite.edge.get_instance_shader_parameter(&"reach")
	var inside: Array[Vector2i] = []
	for y: int in range(-4, 5):
		for x: int in range(-4, 5):
			var q: Vector2 = ((Vector2(c + Vector2i(x, y)) + Vector2(0.5, 0.5)) * Config.TILE - mid).abs()
			var far: int = int(reach / Config.TILE + 0.5)
			if range(far + 1).all(func(i: int) -> bool: return (Vector2(i, far - i) * Config.TILE - Vector2(8, 8) - q).max(Vector2.ZERO).length() > 0.0):  # as in rite.gdshader
				inside.append(c + Vector2i(x, y))
	var count: Array[Vector2i] = Reclaimed.round_of(c)
	check(inside.size() == count.size() and count.all(func(t: Vector2i) -> bool: return inside.has(t)), "round the middles of the tiles that count and no other's (%d, %d)" % [inside.size(), count.size()])
	check_eq(rite.edge.get_instance_shader_parameter(&"grow"), 0.0, "no light has run yet")
	var faint: MeshInstance3D = rite.edge
	rite.take_back(c)
	rite.show_edge(Walls.NO_CELL)
	check(rite.runs == 1 and rite.edge == null and rite.run != null and faint.is_queued_for_deletion(), "taken back: the light's own line is there instead")
	main.ash_back = c
	view._follow_ash()
	check(rite.runs == 2 and main.ash_back == Walls.NO_CELL and main.current_map == Config.MAP_SURFACE, "the game says so once")
	var foe: HereticSim = HereticSim.new()
	foe.state = HereticSim.State.CHASE
	foe.pos = main.player.sim_position
	main.arena_here().heretics.append(foe)
	main.ash_back = c
	view._follow_ash()
	check(rite.run == null and rite.runs == 2 and main.ash_back == Walls.NO_CELL, "a fight: it goes, and none begins")
	main.arena_here().heretics.erase(foe)
	rite.runs = 1
	rite.show_edge(c)
	rite.show_edge(Walls.NO_CELL)
	check(rite.edge == null and rite.runs == 1, "gone with the row, and no light for that")


## A purification: one wave for the tiles of one moment, none for those that wait for the altar's ring; its plants come up one by one.
func _check_rite(view: View3D) -> void:
	_check_edge(view)
	var pv: PurifyView = view.world.purify_view
	check(not pv.drawn and not pv.ash_layer.visible, "the flat lines are not drawn")
	var c: Vector2i = Vector2i((view.main.player.position / Config.TILE).floor())
	pv.flash([c, c + Vector2i(1, 0), c + Vector2i(0, 1)] as Array[Vector2i])
	view.rite.follow()
	pv.flash([c + Vector2i(0, 2), c + Vector2i(20, 0)] as Array[Vector2i])  # a guest's come in parts; another's far off
	pv.advance(Rite3D.HOLD_TICKS)
	view.rite.follow()
	view.rite.follow()
	check_eq(view.rite.waves, 2, "one wave each for two places")
	pv.flash([c + Vector2i(3, 0)] as Array[Vector2i])
	view.rite.follow()  # a guest: the word that they wait comes after them
	pv.wait_for(func(_cell: Vector2i) -> int: return 20, 0)
	view.rite.follow()
	check_eq(view.rite.waves, 2, "none for what waits")
	var ashes: Array[bool] = []
	for f: PurifyView.Flash in pv.flashes:
		ashes.append(f.ash.is_visible_in_tree())
	check_eq(ashes, [false, false, false, false, false, true] as Array[bool], "whose ash lies there till the ring comes")
	var secs: float = view.rite.held.get(c + Vector2i(3, 0), 0.0)
	check(view.rite.held.size() == 1 and absf(secs - 20.0 / Config.NET_TICK_RATE) < 0.001, "and whose plants are told to wait (%s)" % view.rite.held)
	pv.advance(25)
	view.rite.follow()
	check(view.rite.held.is_empty(), "once")
	check_eq(view.rite.waves, 2, "nor when the ring has come")
	var wide: Array[Vector2i] = []
	for x: int in Rite3D.RAISED_FROM + 1:
		wide.append(c + Vector2i(x, 0))
	pv.flash(wide)
	view.rite.follow()
	pv.advance(Rite3D.HOLD_TICKS)
	view.rite.follow()
	check_eq(view.rite.waves, 2, "nor for more than a rite cleanses")
	pv.show_channels([PurifyView.Channel.new(c, 60)] as Array[PurifyView.Channel])
	view.rite.follow()
	check(view.rite.circles.size() == 1 and view.rite.circles[0].visible, "a circle round who channels")
	check_eq(view.rite.circles[0].get_instance_shader_parameter(&"reach"), 3.5 * Config.TILE, "as wide as it cleanses")
	pv.show_channels([PurifyView.Channel.new(c, 0, Config.PURIFY_SEAL_RADIUS_TILES)] as Array[PurifyView.Channel])
	view.rite.follow()
	check_eq(view.rite.circles[0].get_instance_shader_parameter(&"reach"), 7.5 * Config.TILE, "beside a stopped source")
	check_eq(view.rite.circles[0].get_instance_shader_parameter(&"grow"), 0.0, "before it is begun: its rim alone")
	pv.clear()
	view.rite.follow()
	check(not view.rite.circles[0].visible, "gone with the channel")
	# what grows there
	var d: Decor3D = view.decor
	d._clean[c] = false
	check(not Purify.is_corrupted(view.world.data, c), "setup: he stands on clean land")
	check(d._birth(c, false) > d._clock, "comes up after the cleansing")
	check_eq(d._birth(c, false), d._born.get(c, 0.0), "once")
	d.hold({c: 2.0})  # the ring's word after the square was built
	check(d._birth(c, false) > d._clock + 2.0, "after the altar's ring, if that is what cleanses it")
	d._clean[c] = false
	check(d._birth(c, false) > d._clock + 2.0, "and with the word first too")
	d._held.clear()
	# a map just entered: what the picture shows at once, the rest after it
	var fresh: Decor3D = Decor3D.new()
	fresh.setup(view.world.decor, view.ground, view.cards)
	fresh.follow(view.main.player.position)
	var first: int = fresh._all.size()
	check(fresh._all.has(c / DecorView.SQUARE) and first < d._all.size(), "%d of %d squares in the first frame" % [first, d._all.size()])
	fresh.follow(view.main.player.position)
	check(fresh._all.size() - first <= 3 and not fresh._due.is_empty(), "then a few")
	fresh.finish()
	d.finish()
	check_eq(fresh._all.size(), d._all.size(), "until it is whole")
	for k: Vector2i in d._all:
		if fresh.drifts[k] != d.drifts[k] or fresh._all[k].multimesh.instance_count != d._all[k].multimesh.instance_count:
			check(false, "square %s is the same either way" % k)
	fresh.free()
	# one who fades in: whole in the picture, thinned out by the shader
	check_eq(Cards3D._thin(view.main.player), 1.0, "a whole one is left alone")
	view.main.player.modulate.a = 0.3
	check_between(Cards3D._thin(view.main.player), 0.29, 0.31, "a third of him")
	view.main.player.modulate.a = 1.0

## The mill comes up in one piece: its sails keep to their axle, and nothing of it shows at first.
func _check_sails(view: View3D) -> void:
	var parts: Array[SolidStage.Seen] = []
	for e: SolidStage.Seen in view.solids.shown:
		if e.spec.what in [&"mill", &"sails"]:
			parts.append(e)
	if not check_eq(parts.size(), 2, "the mill and its sails"):
		return
	var hidden: Array[bool] = [parts[0].sprite.visible, parts[1].sprite.visible]
	var apart: Vector3 = view.solids.shown[parts[0]].position - view.solids.shown[parts[1]].position
	for a: float in [0.001, 0.4, 0.8, 1.0] as Array[float]:
		for e: SolidStage.Seen in parts:
			e.sprite.visible = true
			e.sprite.self_modulate.a = a
		for e: SolidStage.Seen in parts:
			view.solids._look(e)
		view.solids._lift()
		check((view.solids.shown[parts[0]].position - view.solids.shown[parts[1]].position).is_equal_approx(apart), "one piece at %.1f" % a)
		if a < 0.01:
			for e: SolidStage.Seen in parts:
				var n: MeshInstance3D = view.solids.shown[e]
				check(n.position.y + n.mesh.get_aabb().end.y < view.ground.bed(e.foot) + 0.1, "%s starts under the ground" % e.spec.what)
	check(view.solids.rising.is_empty(), "and stands")
	# the sails go round by the wind there is, the view's sky
	var sails: Node3D = view.solids.shown[parts[0] if parts[0].spec.what == &"sails" else parts[1]]
	var went: Array[float] = []
	for blows: float in [0.0, 0.5, 1.0] as Array[float]:
		view.solids.wind = blows
		var was: Basis = sails.basis.orthonormalized()
		view.solids.follow(0.1)
		went.append((was.inverse() * sails.basis.orthonormalized()).get_rotation_quaternion().get_angle())
	check(absf(went[0] - 0.1 * Solids3D.SAIL_SPEED) < 0.002 and went[0] < went[1] and went[1] < went[2] and absf(went[2] - 0.1 * Solids3D.SAIL_GALE) < 0.002,
		"the sails turn as ever in a calm, faster the more it blows (%s)" % [went])
	view.solids.wind = 0.0
	view._sky.wind = 1.0
	view._process(0.0)
	check(view.solids.wind > 0.9, "the wind the sails go by is the sky's (%.2f)" % view.solids.wind)
	view._sky = Weather.new()
	var early: PackedStringArray = []
	view._light(0.0)
	for l: Node in view.world.lighting.torches.get_children():
		if l is PointLight2D and not (l as PointLight2D).visible and view._lamps.has(l.get_instance_id()):
			early.append(l.name)
	check(early.is_empty(), "no lamp of a house that does not stand yet is lit (%s)" % ", ".join(early))
	for i: int in 2:
		parts[i].sprite.visible = hidden[i]
		view.solids._look(parts[i])


## The bell tower's stages stand in the plot, no higher than the last; its bell hangs in it, swings when it is struck, and comes to rest.
func _check_bell(view: View3D) -> void:
	var stage: SolidStage = view.solids.stage
	var foot: Vector2 = view.main.player.sim_position
	var tower: SolidStage.Seen = null
	var tall: float = 0.0
	for key: StringName in Solids3D.TOWERS:
		if tower != null:
			stage.drop(tower)
			tower.sprite.free()
		if not check(SolidArt.has(key) and Solids3D.mesh(key) != null, "%s is a solid" % key):
			return
		tower = stage.make(key, foot)
		view.main.world.entities.add_child(tower.sprite)
		view.solids.follow(0.0)
		var box: AABB = view.solids.shown[tower].mesh.get_aabb()
		check(box.position.x > -1.6 and box.end.x < 1.6 and box.position.z > -1.75 and box.end.z < 1.75 and box.position.y > -0.05, "%s stands in its 3 x 2 cells (%s)" % [key, box])
		check(box.end.y >= tall, "and is no lower than the one before (%.2f)" % box.end.y)
		tall = box.end.y
	var bell: SolidStage.Seen = stage.make(Solids3D.BELL, foot)
	tower.hang(bell.sprite, Solids3D.BELL_AT)
	view.main.world.entities.add_child(bell.sprite)
	view.solids.follow(0.0)
	var n: MeshInstance3D = view.solids.shown[bell]
	var up: float = n.position.y - view.solids.shown[tower].position.y
	check(up > 4.0 and up < tall - 1.4, "the bell hangs under the roof (%.2f of %.2f)" % [up, tall])
	view.solids.follow(0.1)
	check(n.basis.is_equal_approx(Basis.IDENTITY), "still till it is struck")
	var most: Array[float] = [0.0, 0.0]
	stage.strike(bell)
	for i: int in 600:
		view.solids.follow(1.0 / 60.0)
		most[int(i >= 120)] = maxf(most[int(i >= 120)], n.basis.get_rotation_quaternion().get_angle())
	check(most[0] > 0.3 and most[0] < 0.5 and most[1] > 0.02 and most[1] < most[0] * 0.5, "struck: it swings (%.2f), then less (%.2f)" % most)
	check(n.basis.is_equal_approx(Basis.IDENTITY) and view.solids._bells.is_empty(), "and is still again")
	for i: int in 3:  # three strokes, 2.5 s apart
		stage.strike(bell)
		for k: int in 150:
			view.solids.follow(1.0 / 60.0)
			most[0] = maxf(most[0], n.basis.get_rotation_quaternion().get_angle())
	check(most[0] < 0.6, "struck three times it goes no wilder (%.2f)" % most[0])
	for i: int in 600:
		view.solids.follow(1.0 / 60.0)
	stage.strike(bell)
	view.solids.setup(stage, view.solids.ground)
	view.solids.follow(0.1)
	check(n.basis.is_equal_approx(Basis.IDENTITY), "rung before anybody came to see it: still")
	stage.strike(bell)
	for e: SolidStage.Seen in [bell, tower] as Array[SolidStage.Seen]:
		stage.drop(e)
		e.sprite.free()
	view.solids.follow(0.1)
	view.solids.follow(0.1)
	check(stage.struck.is_empty() and view.solids._bells.is_empty(), "taken down as it rings: nothing is left of it")


## The miller's pinwheel (VillageView.TALES): its sails sit on its hub, as round as they were made, turn by the wind and go with it.
func _check_pinwheel(main: Main, view: View3D) -> void:
	var pot: Array = Cards3D.bodies().get(load(Cards3D.EVENING_POT), [&""])
	var is_a: StringName = pot[0]
	check(is_a == &"evening_pot" and Solids3D.mesh(is_a, "props") != null and Cards3D.FIRES.has(is_a), "the evening's pot is a solid, its fire before it")
	var thing: Node2D = Node2D.new()
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = VillageView.TALES[&"miller"]
	sp.centered = false
	sp.position = -VillageView.TALE_FOOT
	thing.add_child(sp)
	thing.position = main.player.position + Vector2(20.0, 30.0)
	main.world.entities.add_child(thing)
	await await_frames(2)
	var c: Cards3D.Card = _card_of(view, thing)
	if not check(c != null and c.body != null and c.wheel != null and c.wheel.mesh == Solids3D.mesh(&"pinwheel_sails", "props"), "the pinwheel is a solid, and so are its sails"):
		return
	var box: AABB = c.body.mesh.get_aabb()
	var hub: Vector3 = c.wheel.position
	check(absf(hub.x) < 0.01 and hub.y > box.end.y - 0.1 and hub.y < box.end.y and absf(hub.z - box.end.z) < 0.1, "they sit at the front of its top (%s in %s)" % [hub, box])
	var went: Array[float] = []
	for blows: float in [0.0, 1.0] as Array[float]:
		view.solids.wind = blows
		var was: Basis = (c.body.basis * c.wheel.basis).orthonormalized()
		view.cards._turn_wheel(c, 0.1)
		var now: Basis = c.body.basis * c.wheel.basis
		check(now.is_equal_approx(now.orthonormalized()) and now.z.is_equal_approx(Vector3.BACK), "round, and facing south")
		went.append((was.inverse() * now).get_rotation_quaternion().get_angle())
	check(absf(went[0] - 0.1 * Cards3D.WHEEL_SPEED) < 0.002 and absf(went[1] - 0.1 * Cards3D.WHEEL_GALE) < 0.002, "slowly in a calm, fast in a full wind (%s)" % [went])
	view.solids.wind = 0.0
	var wheel: MeshInstance3D = c.wheel
	thing.free()
	await await_frames(3)
	check(not is_instance_valid(wheel), "gone with it")


## `n` and what is under it, by instance id (some of it is freed on the way): its layer.
func _items_of(n: Node, out: Dictionary[int, int]) -> void:
	if n is CanvasItem:
		out[n.get_instance_id()] = (n as CanvasItem).visibility_layer
	for c: Node in n.get_children():
		_items_of(c, out)


## Behind the start menu lies the village that new worlds get, if its picture is there; its lights are in the picture, which fills any window.
func _check_title() -> void:
	var was: Village.Kind = Village.new_kind as Village.Kind
	for kind: Village.Kind in [Village.Kind.OAK, Village.Kind.RIVER] as Array[Village.Kind]:
		Village.new_kind = kind
		var back: TitleBack = TitleBack.new()
		var river: bool = kind == Village.Kind.RIVER and ResourceLoader.exists(TitleBack.RIVER)
		check_eq(back.picture.resource_path, TitleBack.RIVER if river else TitleBack.PICTURE.resource_path, "kind %d: its picture lies behind the menu" % kind)
		check_eq(back.lights, TitleBack.RIVER_LIGHTS if river else TitleBack.LIGHTS, "kind %d: with its lights" % kind)
		for view: Vector2 in [Vector2(1920, 1080), Vector2(1280, 960), Vector2(3440, 1440)] as Array[Vector2]:
			for t: float in [0.0, TitleBack.DRIFT_SEC * 0.25, TitleBack.DRIFT_SEC * 0.75] as Array[float]:
				check(TitleBack.picture_rect(back.picture.get_size(), view, t).encloses(Rect2(Vector2.ZERO, view)), "kind %d: it fills %s at second %.0f" % [kind, view, t])
		back.free()
	Village.new_kind = was
	for l: Vector4 in TitleBack.LIGHTS + TitleBack.RIVER_LIGHTS:
		check(Rect2(0, 0, 1, 1).has_point(Vector2(l.x, l.y)) and l.z > 0.0 and l.w > 0.0, "the light %s is in its picture" % l)


func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(3)
	if not check(main.world.data != null and main.player != null, "the game started"):
		return
	var world: GameWorld = main.world
	var win: Window = main.get_window()
	var scale_was: Window.ContentScaleMode = win.content_scale_mode
	var mask_was: int = main.get_viewport().canvas_cull_mask
	var layers_was: Dictionary[int, int] = {}
	_items_of(main, layers_was)
	var cover: TitleBack = TitleBack.new()  # a guest's JoinCover goes only after the game it covered is drawn
	add_node(cover)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	check(View3D.live == null and view._curtain.visible, "before its first frame the picture is dark")
	check(view._curtain.layer > main.hud.layer and view._curtain.layer < PauseMenu.LAYER, "the HUD too, the pause menu not")
	await await_frames(3)
	if not check(View3D.live == view and view.cam.is_current() and not view._curtain.visible, "then it draws"):
		return
	check(not view.bursts.is_empty() and view.bursts.all(func(b: Burst3D) -> bool: return b.view == main.combat_views[main.current_map]), "a burst's boards know the strips they stand in for")
	var floor_of: Array = View3D._floors[Config.MAP_SURFACE][0]
	check(floor_of.has(Village.Kind.OAK), "the kept floor is this village's (the near one lies on the same tiles, with other hills)")
	var marked: bool = view.cards._behind.get_shader_parameter(&"marked")
	check(not marked, "who is hidden by night is one dark shape here, as it was")
	check(not world.lighting.visible and view.cards.count().x > 300 and view.cards.count().z > 0, "the flat lights rest, the cards stand (%s)" % view.cards.count())
	# who keeps a small shrine is tied to it (Ward3D), of the fight that is shown
	var fight: Arena = main.arena_here()
	var up: Array[int] = fight.spread.standing_shrines()
	if check(not up.is_empty() and view.ward.shown() == 0, "setup: a small shrine stands, nobody keeps one"):
		var keeper: HereticSim = HereticSim.new()
		keeper.hp = 1
		keeper.keeper = true
		keeper.pos = fight.spread.sources[up[0]].centre_px() + Vector2(40, 0)
		fight.heretics.append(keeper)
		await await_frames(2)
		check_eq(view.ward.shown(), 1, "he is tied to it")
		fight.heretics.erase(keeper)
		await await_frames(2)
		check_eq(view.ward.shown(), 0, "gone: no tie")
	# the mouse: the ground at the middle of the picture is where the camera looks
	var middle: Vector2 = view.cam.unproject_position(view.ground.at(main.player.position))
	check(view.ground_under(middle).distance_to(main.player.position) < 1.5, "the ground under the player's feet is found there (%s, %s)" % [
		view.ground_under(middle), main.player.position])
	cover.free()
	check_eq(win.content_scale_mode, Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "the cover gone after the view came: still at the window's own size")
	# a wall
	var c: Vector2i = Vector2i(main.player.position / Config.TILE) + Vector2i(6, 0)
	world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x] = Walls.KIND_STONE
	world.builds.update_cell(c)
	await await_frames(1)
	check(view.walls.get_child_count() >= 1, "a wall built now stands")
	var foot: Rect2 = Walls3D.foot_of(world.data, c)
	check(Rect2(Vector2(c * Config.TILE), Vector2(Config.TILE, Config.TILE * 2)).encloses(foot) and foot.end.y == (c.y + 2) * Config.TILE,
		"over its own tile and the one its face hangs over (%s)" % foot)
	# pointed at anywhere on its top, the tile is the wall's; on its face the one below; beside it the ground's own
	var top_y: float = view.ground.height(foot.get_center()) + Walls3D.HEIGHT * Ground3D.PX
	var off_wall: int = 0
	for y: int in range(int(foot.position.y) + 1, int(foot.end.y), 2):
		var stone: Vector3 = Vector3(foot.get_center().x * Ground3D.PX, top_y, y / Ground3D.A * Ground3D.PX)
		off_wall += 0 if Aim.feet_cell(view.ground_under(view.cam.unproject_position(stone))) == c else 1
	check_eq(off_wall, 0, "its whole top picks its tile")
	var face: Vector3 = Vector3(foot.get_center().x * Ground3D.PX, view.ground.height(foot.get_center()) + 4.0 * Ground3D.PX, foot.end.y / Ground3D.A * Ground3D.PX)
	check_eq(Aim.feet_cell(view.ground_under(view.cam.unproject_position(face))), c + Vector2i.DOWN, "the foot of its face the tile below")
	# the target's brackets lie on its top (the ground they are drawn on is under it), and only there
	var aimed: TargetMarker = TargetMarker.new()
	aimed.visible = true
	aimed.position = Vector2(c * Config.TILE)
	view.ghost.point(aimed, world.data)
	var lies: Vector2 = Vector2(view.ghost.brackets.position.x, view.ghost.brackets.position.z * Ground3D.A) / Ground3D.PX
	check(view.ghost.brackets.visible and foot.has_point(lies) and view.ghost.brackets.position.y > top_y, "a wall aimed at has the brackets on it (%s)" % lies)
	aimed.position.y += Config.TILE
	view.ghost.point(aimed, world.data)
	check(view.ghost.brackets.visible and Vector2(view.ghost.brackets.position.x, view.ghost.brackets.position.z * Ground3D.A).distance_to(lies * Ground3D.PX) < 0.01,
		"its face aimed at (the tile below): on the same wall")
	aimed.position.y += Config.TILE
	view.ghost.point(aimed, world.data)
	check(not view.ghost.brackets.visible, "the ground before it shows its own")
	aimed.position.y -= 2 * Config.TILE
	aimed.position.x += 2 * Config.TILE
	view.ghost.point(aimed, world.data)
	check(not view.ghost.brackets.visible, "the ground beside it shows its own")
	aimed.free()
	world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x] = Walls.KIND_NONE
	world.builds.update_cell(c)
	await await_frames(2)
	check_eq(view.walls.get_child_count(), 0, "taken down, it is gone")
	_check_bank_walls(world, view)
	_check_coal(main, view)
	_check_foot_shade(main, view)
	_check_comes(main, view)
	_check_low_bar(main, view)
	_check_torches(main, view)
	_check_lamplight(main, view)
	# an inner corner: the wall going south of it meets the top that lies over its neighbour's face, and only that
	for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 2)] as Array[Vector2i]:
		world.data.layers[WorldData.Layer.WALL][(c.y + o.y) * world.data.size.x + c.x + o.x] = Walls.KIND_STONE
	check(Walls3D.top_mask(world.data, c + Vector2i(0, 1), c.y + 1) & 2 != 0 and Walls3D.top_mask(world.data, c + Vector2i(0, 2), c.y + 2) & 2 == 0,
		"no edge between two tops that meet")
	var turn: Vector2i = c + Vector2i(0, 2)
	world.data.layers[WorldData.Layer.WALL][turn.y * world.data.size.x + turn.x - 1] = Walls.KIND_STONE
	check(Walls3D.top_mask(world.data, turn, turn.y) & 8 != 0 and Walls3D.top_mask(world.data, turn, turn.y, true) & 8 == 0,
		"but one down to where a neighbour that begins farther south begins")
	world.data.layers[WorldData.Layer.WALL][turn.y * world.data.size.x + turn.x - 1] = Walls.KIND_NONE
	for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 2)] as Array[Vector2i]:
		world.data.layers[WorldData.Layer.WALL][(c.y + o.y) * world.data.size.x + c.x + o.x] = Walls.KIND_NONE
	# what would be built stands where it will, and the flat ghost leaves it to that
	var g: BuildGhost = main.build_ghost
	g.show_at(&"stone_wall", c, false)
	view.ghost.follow(0)
	var box: AABB = view.ghost.shown.transform * view.ghost.shown.get_aabb()
	var wall: Vector3 = view.ground.at(foot.position)
	check(g.stands and view.ghost.shown.visible and absf(box.position.x - wall.x) < 0.03 and absf(box.position.z - wall.z) < 0.03
		and absf(box.size.y - Walls3D.HEIGHT * Ground3D.PX) < 0.01, "a wall's ghost stands where the wall will (%s, %s)" % [box, wall])
	for p: int in WorldItems.FOOTPRINT_OF:
		var size: Vector2i = WorldItems.FOOTPRINT_OF[p]
		g.show_station(p, Rect2i(c, size), true, [] as Array[Vector2i])
		view.ghost.follow(0)
		box = view.ghost.shown.transform * view.ghost.shown.get_aabb()
		var on: Vector3 = view.ground.at((Vector2(c) + Vector2(size) * Vector2(0.5, 1.0)) * Config.TILE)
		check(view.ghost.shown.visible and absf(box.get_center().x - on.x) < 0.3 and absf(box.end.z - on.z) < 0.5, "station %d's ghost stands on its tiles (%s, %s)" % [p, box, on])
	g.hide_ghost()
	view.ghost.follow(0)
	check(not view.ghost.shown.visible, "nothing in hand: no ghost")
	await _check_props(main, view)
	_check_jetty(view)
	_check_ice(view)
	await _check_key_aim(main, view)
	# somebody comes and goes
	var guest: Sprite2D = Sprite2D.new()
	guest.texture = PlaceholderTexture2D.new()
	var plain: int = view.cards.count().x
	world.entities.add_child(guest)
	await await_frames(2)
	check_eq(view.cards.count().x, plain + 1, "a new thing has its card")
	guest.modulate.a = 0.5
	for i: int in plain / 40 + 2:
		await await_frames(1)
	check_eq(_card_of(view, guest).there, 0.5, "thinned as the flat one before whoever is behind it")
	guest.free()
	await await_frames(2)
	check_eq(view.cards.count().x, plain, "and loses it")
	# more torches than the sheet has cells: who comes then is drawn, and one flame less
	var lit: Array[Vector2i] = []
	var by: Vector2i = Vector2i(main.player.position / Config.TILE)
	for y: int in range(by.y - 9, by.y + 9):
		for x: int in range(by.x - 14, by.x + 14):
			if lit.size() < 170 and world.data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_NONE:
				lit.append(Vector2i(x, y))
				world.data.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_TORCH)
				world.fixtures.update_cell(Vector2i(x, y))
	await await_frames(2)
	check_eq(view.cards._free_small.size(), 0, "setup: %d torches fill the sheet" % lit.size())
	var late: Node2D = Node2D.new()
	late.position = main.player.position
	late.add_child(Sprite2D.new())
	world.entities.add_child(late)
	await await_frames(2)
	check(_card_of(view, late).cell >= 0 and _card_of(view, late).mesh.visible, "who comes to a base of torches has his picture")
	check(_card_of(view, main.player).mesh.visible, "and the player keeps his")
	late.free()
	# a torch put down beside the player burns too, though the sheet is full: the farthest one's flame is left out for it
	var near_by: Vector2i = lit[0]
	for l: Vector2i in lit:
		if l.distance_squared_to(by) < near_by.distance_squared_to(by):
			near_by = l
	world.data.set_value(WorldData.Layer.PLACEABLE, near_by, WorldData.PLACEABLE_NONE)
	world.fixtures.update_cell(near_by)
	await await_frames(3)
	check_eq(view.cards._free_small.size(), 0, "setup: full again")
	world.data.set_value(WorldData.Layer.PLACEABLE, near_by, WorldData.PLACEABLE_TORCH)
	world.fixtures.update_cell(near_by)
	await await_frames(3)
	var unlit: float = INF
	var burns: float = 0.0
	for k: Cards3D.Card in view.cards._alive:
		if k.body != null and k.lights.is_empty() and not k.big:
			if k.cell < 0:
				unlit = minf(unlit, k.at.distance_to(view.cards.hero_at))
			else:
				burns = maxf(burns, k.at.distance_to(view.cards.hero_at))
	check(burns <= unlit + Config.TILE + 0.1, "no flame is left out for one more than a tile farther (%.0f lit, %.0f not)" % [burns, unlit])
	for l: Vector2i in lit:
		world.data.set_value(WorldData.Layer.PLACEABLE, l, WorldData.PLACEABLE_NONE)
		world.fixtures.update_cell(l)
	await await_frames(2)
	check(view.cards._free_small.size() > 100, "the torches gone, the cells are free again (%d)" % view.cards._free_small.size())
	# an effect that starts on somebody in the picture glows as one he came with
	var me: Cards3D.Card = _card_of(view, main.player)
	var marks: EffectMarks = main.player.get_node("EffectMarks")
	for kinds: Array[int] in [[EffectMarks.Kind.POISON] as Array[int], [EffectMarks.Kind.BUFF, EffectMarks.Kind.POISON] as Array[int]]:
		marks.show_kinds(kinds)
		check(marks._sprites.all(func(m: Sprite2D) -> bool: return me.glows.has(m)), "%d marks over the player glow" % kinds.size())
	marks.show_kinds([])
	var ward: Node2D = Node2D.new()  # drawn unshaded, without a picture
	ward.name = &"Halo"
	ward.material = FixtureView.unshaded_material()
	var lit_one: Node2D = Node2D.new()
	lit_one.position = main.player.position
	lit_one.add_child(ward)
	world.entities.add_child(lit_one)
	await await_frames(2)
	check(_card_of(view, lit_one).glows.has(ward), "an animal's ring glows too")
	lit_one.free()
	await await_frames(2)
	check(me.glows.any(func(m: Variant) -> bool: return is_instance_valid(m) and m is AltarMark), "and so does the altar he carries")
	check(me.glows.has(main.player.talent_light), "and the light of his talents before his hand")
	var had: int = view.world.entities.get_child_count()
	var flash: AltarRaise = AltarRaise.new(Vector2(100, 100), 90.0, true)
	view.world.add_child(flash)
	flash.stand(view.world.entities)
	await await_frames(2)
	check(view.cards._of.has(flash.flare) and view.cards._of[flash.flare].loft.is_valid(), "the altar's flare stands over the picture, not on the ground")
	flash.free()
	await await_frames(2)
	check_eq(view.world.entities.get_child_count(), had, "and goes with its moment")
	_check_rite(view)
	_check_debris(view)
	_check_shed(view)
	await _check_grows(view)
	var seen_up: int = 0
	for e: SolidStage.Seen in view.solids.shown:
		if e.sprite.is_visible_in_tree() and e.spec != null and String(e.spec.key).contains("well"):
			var home: Vector3 = view.solids.shown[e].position
			e.sprite.self_modulate.a = 0.3
			view.solids._look(e)
			view.solids._lift()
			var low: float = view.solids.shown[e].position.y
			e.sprite.self_modulate.a = 1.0
			view.solids.follow(0.0)
			check(low < home.y - 0.2 and view.solids.shown[e].position == home and view.solids.rising.is_empty(), "what the village puts up comes out of the ground and stands")
			seen_up += 1
			break
	check_eq(seen_up, 1, "the well was put up")
	_check_sails(view)
	_check_bell(view)
	await _check_pinwheel(main, view)
	_check_danced(view)
	var tree_at: Vector2i = world.fixtures._turning.keys()[0]
	var felled: SolidStage.Seen = world.fixtures._turning[tree_at]
	var trunk: Node3D = view.solids.shown[felled]
	var stood: float = trunk.position.x
	world.solids.push(felled, 1.0)
	view.solids.follow(0.016)
	check(trunk.position.x > stood, "a chopped tree is pushed aside")
	world.solids.push(felled, 0.0)
	view.solids.follow(0.016)
	check(is_equal_approx(trunk.position.x, stood) and world.solids.pushed.is_empty(), "and stands again")
	felled.sprite.modulate.a = 0.4
	view.solids._look(felled)
	check(is_equal_approx(Village.real(trunk.get_meta(&"thin")), 0.4), "one with an enemy behind it is thinned")
	check(FileAccess.get_file_as_string("res://view3d/solid.gdshaderinc").contains("LEAST = %.1f;" % VillageView.BEHIND_ALPHA), "as little as a tree before a foe is left of, in the shader too")
	# through a camera of whole dots a tree that gives way goes from its top down (solid.gdshaderinc's gives_way): how high each is, and nothing but a tree is told
	for e: SolidStage.Seen in view.solids.shown:
		var n: MeshInstance3D = view.solids.shown[e] as MeshInstance3D
		if n == null:
			continue
		var told: Variant = n.get_instance_shader_parameter(&"tree_tall")
		if String(e.spec.key).begins_with("tree_"):
			check(typeof(told) == TYPE_FLOAT and is_equal_approx(Village.real(told), n.mesh.get_aabb().end.y), "%s: as high as its model" % e.spec.key)
		elif Village.real(told) != 0.0:
			fail("%s: it is no tree" % e.spec.key)
	var beyond: Array[Node] = view.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and range(10).any(func(i: int) -> bool: return (n as MeshInstance3D).mesh == Solids3D.mesh(StringName("tree_%d" % i))))
	check(beyond.size() > 20 and beyond.all(func(n: Node) -> bool: return Village.real((n as MeshInstance3D).get_instance_shader_parameter(&"tree_tall")) == -1.0), "the %d trees past the map's edge have bark too" % beyond.size())
	felled.sprite.modulate.a = 1.0
	# felled: its stump is there at once, and it goes over, lies and is gone
	world.data.set_value(WorldData.Layer.PLACEABLE, tree_at, WorldData.PLACEABLE_STUMP)
	world.fixtures.update_cell(tree_at)
	check(view.cards.players().has(main.player.position), "who may have felled it")
	view.solids.players = func() -> Array[Vector2]: return [world.fixtures.tree_foot(tree_at) + Vector2(400, 0), world.fixtures.tree_foot(tree_at) + Vector2(12, 4)]
	view.solids.follow(0.0)
	check(view.solids.falling.size() == 1 and not view.solids.shown.has(felled) and is_instance_valid(trunk), "a felled tree does not vanish")
	var stumps: Array = view.solids.shown.keys().filter(func(e: SolidStage.Seen) -> bool: return e.spec.key == &"stump")
	check(stumps.size() == 1, "setup: its stump")
	for e: SolidStage.Seen in stumps:
		check_eq(view.solids.shown[e].get_instance_shader_parameter(&"tree_tall"), -1.0, "a stump is told by it, for its rings")
	view.solids.follow(Solids3D.FALL_TIME)
	check(trunk.basis.y.normalized().y < 0.6 and trunk.basis.y.x < 0.0, "it goes over, away from the nearest player")
	for seen_by: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		var was: MapCam = MapCam.now
		MapCam.now = seen_by
		for k: int in 8:
			var away: Vector2 = Vector2.from_angle(k * TAU / 8.0)
			var to: Vector3 = Solids3D.goes(Vector2(100, 100), Vector2(100, 100) - away * 16.0)
			var seen: Vector2 = seen_by.in_picture(Vector2(to.x, to.z))
			check(absf(seen.x) > 0.8 and seen.dot(seen_by.in_picture(away)) > 0.5, "across the picture, away from who stands there (%s of %s)" % [seen, away])
			var there: Vector2 = Vector2(100, 100) + Vector2(to.x, to.z) * 40.0
			var past: Vector3 = Solids3D.goes(Vector2(100, 100), Vector2(100, 100) - away * 16.0, 48.0, [there] as Array[Vector2])
			var spared: Vector2 = seen_by.in_picture(Vector2(past.x, past.z))
			check(signf(spared.x) == signf(seen.x) and (seen.y < -0.1 or spared.y < seen.y - 0.1), "over a foe's head, not on him, if it can (%s, not %s)" % [spared, seen])
			for x: int in range(-60, 61, 20):
				for y: int in range(-60, 61, 20):
					var any: Vector3 = Solids3D.goes(Vector2(100, 100), Vector2(100, 100) - away * 16.0, 48.0, [there, Vector2(100 + x, 100 + y)] as Array[Vector2])
					if Vector2(any.x, any.z).dot(away) < -0.01:
						fail("and never to the side of who felled it, wherever they stand (%s for %s, a foe at %d, %d)" % [any, away, x, y])
		MapCam.now = was
	check(view.solids.foes == view.cards.foes_at, "the foes it asks for are those on the cards")
	var spare: MeshInstance3D = add_node(MeshInstance3D.new()) as MeshInstance3D
	spare.mesh = (trunk as MeshInstance3D).mesh
	for seen_by: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		var was: MapCam = MapCam.now
		MapCam.now = seen_by
		var root_at: Vector2 = Vector2(5000, 5000)
		var feller: Vector2 = root_at + Vector2(-12, 0)
		var bare: Vector3 = Solids3D.goes(root_at, feller)
		view.solids.players = func() -> Array[Vector2]: return [feller]
		view.solids.foes = func() -> Array[Vector2]: return [root_at + Vector2(bare.x, bare.z) * spare.mesh.get_aabb().end.y * 0.62 / Ground3D.PX]
		view.solids._fell(spare, root_at, Color.WHITE)
		var gone_over: Solids3D.Falling = view.solids.falling.pop_back()
		check_eq(gone_over.axis.is_equal_approx(Vector3.UP.cross(bare)), not seen_by.dotted, "only through a camera of whole dots does it mind who stands there")
		MapCam.now = was
	view.solids.foes = view.cards.foes_at
	var lay: float = trunk.position.y
	view.solids.follow(Solids3D.LIE_TIME + Solids3D.GONE_TIME * 0.5)
	check_eq(trunk.position.y, lay, "thinned out where it lies")
	var thinned: float = Village.real((trunk as MeshInstance3D).get_instance_shader_parameter(&"risen"))
	check_between(thinned, 0.3, 0.7, "by half now")
	var cam: MapCam = MapCam.now
	MapCam.now = MapCam.MA
	view.solids.follow(0.0)
	var half: float = trunk.position.y
	view.solids.follow(Solids3D.GONE_TIME * 0.45)
	var top: AABB = trunk.transform * (trunk as MeshInstance3D).mesh.get_aabb()
	check(half < lay - 0.1 and top.end.y < lay + 0.4 and trunk.position.y < half, "in a picture of whole dots it goes down into the ground (%.2f, %.2f, %.2f)" % [lay, half, trunk.position.y])
	check_eq(Village.real((trunk as MeshInstance3D).get_instance_shader_parameter(&"risen")), thinned, "and is thinned out no further")
	MapCam.now = cam
	view.solids.follow(Solids3D.GONE_TIME * 0.05 + 0.01)
	await await_frames(2)
	check(view.solids.falling.is_empty() and not is_instance_valid(trunk), "and is gone")
	var other: Vector2i = world.fixtures._turning.keys()[0]
	trunk = view.solids.shown[world.fixtures._turning[other]]
	world.data.set_value(WorldData.Layer.PLACEABLE, other, WorldData.PLACEABLE_BURNT)
	world.fixtures.update_cell(other)
	view.solids.follow(0.0)
	check(view.solids.burning.size() == 1 and view.solids.falling.is_empty() and is_instance_valid(trunk), "one the fire dust burns stands in flames, and does not go over")
	view.solids.follow(Solids3D.BURN_TIME)
	await await_frames(2)
	check(view.solids.burning.is_empty() and not is_instance_valid(trunk), "until nothing is left of it")
	# a lamp and whoever carries one go out for good while it is on
	var lamp: PointLight2D = TorchLight.make(80, 0.9, main.player.position)
	world.lighting.torches.add_child(lamp)
	var bearer: Node2D = Node2D.new()
	bearer.position = main.player.position
	bearer.add_child(TorchLight.make(80, 0.9, Vector2(0, -20)))
	world.entities.add_child(bearer)
	var lamps: int = view._lamps.size()
	await await_frames(2)
	check_eq(view._lamps.size(), lamps + 2, "their lights are lamps")
	# what is drawn over the ground, a light lying there, the shake
	var burst: Node2D = Node2D.new()
	burst.name = &"Burst_999"
	world.entities.add_child(burst)
	var fire: PointLight2D = TorchLight.make(40, 0.6, main.player.position)
	world.entities.add_child(fire)
	var raise: Node2D = Node2D.new()
	world.add_child(raise)
	world.move_child(raise, 0)
	await await_frames(2)
	check(view.cards._over.size() == 1 and view._lamps.size() == lamps + 3 and not fire.visible, "a burst lies over all, a light on the ground is a lamp")
	burst.free()
	# a number over someone on a bank goes up with him
	var feel: Feel = null
	for n: Node in main.get_children():
		feel = n as Feel if n is Feel else feel
	check(feel != null and feel.up_of.is_valid() and feel.raised(main.player.position) == Vector2.ZERO, "beside the player numbers stand as they are")
	var was_floor: float = view.cards.floor_at
	view.cards.floor_at -= 18.0 * Ground3D.PX
	check(feel != null and feel.raised(main.player.position).y > 12.0, "on a bank 18 px up they are moved up")
	view.cards.floor_at = was_floor
	var old_altar: Altar = Altar.new()
	old_altar.process_mode = Node.PROCESS_MODE_DISABLED
	view.world.entities.add_child(old_altar)
	view.cards._dress(old_altar)
	check(view.cards._of.has(old_altar) and view.cards._of[old_altar].mesh.layers & view.altar_lamp.shadow_caster_mask == 0, "an altar that is a picture throws no shadow of its own light")
	old_altar.free()
	# the dark ones give off some of their own colours at night, nobody else does
	for n: Node2D in [Heretic.new(), CreatureView.new()] as Array[Node2D]:
		n.process_mode = Node.PROCESS_MODE_DISABLED
		view.world.entities.add_child(n)
		view.cards._dress(n)
		var own: Variant = view.cards._of[n].mesh.get_instance_shader_parameter(&"own")
		check_eq(own, Cards3D.own_light(false) if n is Heretic else null, "own light: %s" % ("a heretic" if n is Heretic else "a beast"))
		n.free()
	check(Cards3D.own_light(false) == Vector2(Cards3D.OWN_LIGHT, 0.0) and Cards3D.own_light(true) == Vector2(0.0, Cards3D.OWN_LIGHT), "by the night above ground, always below")
	var glow: CliOptions = CliOptions.parse(PackedStringArray(["--test-night-glow=0.6"]))
	check(glow.errors.is_empty() and glow.test_night_glow == 0.6 and not CliOptions.parse(PackedStringArray(["--test-night-glow=x"])).errors.is_empty(), "--test-night-glow")
	# and aside of the middle it stays over the head, which leans outward there
	for away: Vector2 in [Vector2(150, 0), Vector2(-100, 0), Vector2(0, -90), Vector2(0, 60)] as Array[Vector2]:
		var feet: Vector2 = main.player.position + away
		var head: Vector2 = view.cam.unproject_position(view.ground.at(feet, 33.0 / cos(MapCam.OLD.angle)))
		var written: Vector2 = feet - Vector2(0, 33) - feel.raised(feet, 33.0)
		var shown: Vector2 = view.cam.unproject_position(Vector3(written.x * Ground3D.PX, view.cards.floor_at, written.y / Ground3D.A * Ground3D.PX))
		var px: float = view.get_viewport().get_visible_rect().size.y / main.camera.get_viewport_rect().size.y * main.camera.zoom.y
		check(head.distance_to(shown) < 1.5 * px, "a number stays over the head %s off (%.1f px away)" % [away, head.distance_to(shown) / px])
	# a bubble stays in the window over the hotbar wherever its speaker stands, on its own layer over the lens, by the window's px
	var speaker: Node2D = Node2D.new()
	var bubble: SpeechBubble = SpeechBubble.new()
	bubble.position.y = -34.0
	speaker.add_child(bubble)
	view.world.entities.add_child(speaker)
	bubble.lines = SpeechBubble.lines_of("안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요.")
	var speech: CanvasLayer = view.cards.speech
	check(speech.layer > (view.lens.get_parent() as CanvasLayer).layer and speech.layer < main.hud.layer, "speech lies over the lens, under the HUD")
	var window: Rect2 = view.get_viewport().get_visible_rect()
	window = window.grow_individual(0.0, -main.hud.step_end(), 0.0, Hud.prompt_rect("F", "말하기", 9, Vector2i(window.size)).position.y - window.size.y)
	for part: Vector2 in [Vector2(0.97, 0.5), Vector2(0.95, 0.93), Vector2(0.05, 0.93), Vector2(0.03, 0.75), Vector2(0.5, 0.12), Vector2(0.97, 0.1)] as Array[Vector2]:
		speaker.position = view.ground_under(view.get_viewport().get_visible_rect().size * part)
		var said: Rect2i = SpeechBubble.box(SpeechBubble.size_of(bubble.lines), Vector2i.ZERO, bubble._screen())
		var on: Rect2 = Rect2(bubble.shown_at() + Vector2(said.position), said.size)
		check(window.encloses(on), "a bubble of someone at %s of the window lies in it (%s of %s)" % [part, on, window.size])
		var head: Vector2 = view.cam.unproject_position(view.ground.at(speaker.position, Cards3D.head() / MapCam.now.rise))
		check(head.distance_to(bubble.shown_at() + Vector2(0.0, 34.0 - Cards3D.head())) < 1.5, "%s: and is held to the head as it is seen (%s)" % [part, head])
	speaker.position = view.ground_under(view.get_viewport().get_visible_rect().size * Vector2(0.4, 0.1))
	bubble.say("안녕하세요. 오늘은 볕이 좋아서 흙냄새가 진하네요.")
	bubble._process(0.0)
	var feet: Vector2 = view.cam.unproject_position(view.ground.at(speaker.position))
	check(bubble.shown_at().y + bubble.place().position.y >= feet.y and bubble.shown_at().y + bubble.place().position.y < feet.y + 8.0, "up there it stands under the feet (%s, %s)" % [bubble.shown_at() + Vector2(bubble.place().position), feet])
	_check_bubble_corners(main, view, speaker, bubble)
	await _check_hello_in_picture(main)
	# with a panel open at the right it is folded to the room left of that and its card, and unfolded as that is closed
	main.player.inventory.add(&"log", 1)
	main.toggle_hand()
	await await_frames(2)
	var beside: Rect2 = Rect2(main.hud.beside())
	speaker.position = view.ground_under(view.get_viewport().get_visible_rect().size * Vector2(0.33, 0.35))
	var was_said: float = view.cards.said
	view.cards.said = 1.25  # as in a full window
	bubble.say("정말 고마워요. 다음에 오시면 따뜻한 자리로 드릴게요.")
	bubble._process(0.0)
	check(main.crafting_open() and beside.has_area() and bubble._west, "a panel is open and it keeps off that (%s, %s)" % [beside, bubble.on_screen()])
	check(bubble.on_screen().end.x <= beside.position.x and bubble.on_screen().position.x >= 0 and " ".join(bubble.lines) == bubble.words, "all of it lies left of the card (%s)" % bubble.on_screen())
	check(bubble.lines.size() == SpeechBubble.lines_of(bubble.words).size() + 1, "in a line more")
	for off: float in [12.0, -40.0]:  # below the card, and up beside it, where it stands under the feet anyhow
		speaker.position = view.ground_under(Vector2(beside.end.x - 60.0, beside.end.y + off))
		bubble.say(bubble.words)
		bubble._process(0.0)
		check(bubble._under and not bubble._west and not Rect2(bubble.on_screen()).intersects(beside), "of somebody %d px below the card's foot it goes under both (%s)" % [off, bubble.on_screen()])
	speaker.position = view.ground_under(view.get_viewport().get_visible_rect().size * Vector2(0.33, 0.35))
	bubble.say(bubble.words)
	bubble._process(0.0)
	var folds: int = bubble.serial
	main.close_crafting()
	bubble._process(0.0)
	check(not bubble._west and bubble.lines == SpeechBubble.lines_of(bubble.words) and bubble.serial == folds + 1, "closed, it is as wide as ever")
	view.cards.said = was_said
	speaker.position = main.player.position + Vector2(40, -20)
	bubble.say("안녕하세요.")
	await await_frames(2)
	check(view.cards._of.has(speaker) and view.cards._of[speaker].says == bubble, "the bubble hangs on that layer")
	var drawn: Vector2 = view.cards.voice.position / view.cards.voice.scale + bubble.position
	check(drawn.distance_to(bubble.shown_at()) < 1.0, "and is drawn where it is reckoned to be (%s, %s)" % [drawn, bubble.shown_at()])
	check(view.cards.voice.position == view.cards.voice.position.round() and speech.offset == Vector2.ZERO and is_equal_approx(speech.scale.x * view.cards.screen, 1.0), "on whole px of the screen")
	speaker.free()
	raise.free()  # its layer was set: leaving must not trip over it
	fire.free()
	var spot: Vector2 = view.ground_under(Vector2(100, 80))
	view.cam.h_offset = 0.4
	view.cam.v_offset = -0.3
	check(view.ground_under(Vector2(100, 80)).distance_to(spot) < 0.6, "the shake does not move the aim")
	lamp.free()
	bearer.free()
	await await_frames(2)
	check_eq(view._lamps.size(), lamps, "and gone with them")
	var dying: OmniLight3D = view._omni(1.0, Color.WHITE)
	dying.light_energy = 200.0
	check(view._dies(dying) and dying.light_energy < 200.0, "one put out dies down")
	var till: int = Time.get_ticks_msec() + 3000  # it goes by the frames' own time (View3D.OUT_SEC)
	while view._dies(dying) and Time.get_ticks_msec() < till:
		await await_frames(1)
	check(not view._dies(dying) and not dying.visible, "until it is out")
	dying.free()
	await _check_walk(main, view)
	for px: Vector2i in [Vector2i(960, 540), Vector2i(1920, 1080), Vector2i(2880, 1920), Vector2i(7680, 2160), Vector2i(960, 1308), Vector2i(64, 40)] as Array[Vector2i]:
		var b: Array[Rect2i] = Lens3D.bands(px)
		check(b[0].end.y >= mini(ceili(px.y * Lens3D.TOP) + Lens3D.SPARE, px.y) and b[1].position.y <= maxi(floori(px.y * Lens3D.BOTTOM) - Lens3D.SPARE, 0), "%s: the copies reach past the soft bands" % px)
		check(b[1].end == px and b[1].position.y % Lens3D.WHOLE == 0, "and to the lower edge, on whole texels of the smaller ones")
	var lens: Array[ColorRect] = view.lens.rects
	check(lens[0].position == Vector2.ZERO and lens[0].size.y == lens[2].position.y and lens[2].size.y + lens[2].position.y == lens[1].position.y
			and lens[1].get_rect().end == win.get_visible_rect().size and lens[2].position == lens[2].position.round(), "the lens covers the screen once, cut on whole units")
	View3D.low = true
	check(win.scaling_3d_scale < 1.0 and not view.env.ssao_enabled and not view.lens.visible, "the cheap picture is smaller and plainer")
	View3D.low = false
	check(win.scaling_3d_scale == 1.0 and view.env.ssao_enabled and view.lens.visible, "and the full one back at once")
	# the full one comes down by itself where the graphics card is too slow (the Surface's numbers of 12-25)
	const DUE: float = 1000.0 / 60.0
	check_eq(View3D.eased_to(0, 16.65, 15.05, DUE), 0, "a 1080p window that holds 60 fps stays whole")
	check_eq(View3D.eased_to(0, 33.4, 32.7, DUE), 2, "a full screen at 30 fps comes down two steps")
	check_eq(View3D.eased_to(2, 20.0, 18.0, DUE), 3, "still late: one more")
	check_eq(View3D.eased_to(4, 40.0, 30.0, DUE), 4, "and no further")
	check_eq(View3D.eased_to(2, 18.52, 17.70, DUE), 3, "54 fps with the graphics card full is late too")
	check_eq(View3D.eased_to(2, 17.39, 16.50, DUE), 3, "57 fps with the card all but full too (the Surface's full screen, 12-26)")
	check_eq(View3D.eased_to(2, 17.01, 16.16, DUE), 3, "and 59 fps, one frame in eight late")
	check_eq(View3D.eased_to(0, 17.5, 15.88, DUE), 0, "a hitch or two with the card not full is not")
	check_eq(View3D.eased_to(0, 33.4, 5.0, DUE), 0, "a slow processor is not helped by it")
	# the Surface's 1080p window holds 60 fps, but for a hitch now and then: it stays whole
	view._ease_begin()
	for i: int in 1200:
		view._ease_frame(700.0 if i < 3 or i % 20 == 7 else 16.65, 15.05, DUE)
	check_eq(View3D.eased, 0, "three hitches in every 60 frames do not make it smaller")
	view._ease_begin()
	for i: int in 1200:
		view._ease_frame(33.4 if i % 30 == 7 else 16.65, 40.0 if i % 30 == 7 else 15.9, DUE)
	check_eq(View3D.eased, 0, "nor do hitches of the graphics card in a full window")
	view._ease_begin()
	for i: int in 3 * View3D.EASE_FRAMES + View3D.EASE_SKIP:
		view._ease_frame(18.52, 17.70, DUE)
	check_eq(View3D.eased, 1, "54 fps with the card full comes down")
	View3D.eased = 2
	view._ease_begin()
	for i: int in 3 * View3D.EASE_FRAMES + View3D.EASE_SKIP:
		view._ease_frame(23.0 if i % 9 == 4 else 16.7, 16.5 + 0.15 * (i % 3 - 1), DUE)
	check_eq(View3D.eased, 3, "so does one frame in nine late with the card all but full")
	View3D.eased = 0
	view._set_low()
	for i: int in View3D.EASE_FRAMES:
		view._ease_frame(33.4, 15.05, DUE)
	for i: int in View3D.EASE_FRAMES * 3:
		view._ease_frame(16.65, 15.05, DUE)
	check_eq(View3D.eased, 0, "nor does one slow second")
	view._ease_begin()
	for i: int in View3D.EASE_SKIP + View3D.EASE_FRAMES * View3D.EASE_TIMES:
		view._ease_frame(33.4, 32.7, DUE)
	check(View3D.eased == 2 and win.scaling_3d_scale < 1.0, "its full screen comes down (%d)" % View3D.eased)
	for i: int in 1200:
		view._ease_frame(16.65, 16.0, DUE)
	check_eq(View3D.eased, 2, "and stays there once it keeps up")
	View3D.eased = 1
	view._set_low()
	check(win.scaling_3d_scale < 1.0 and view.env.ssao_enabled and view.altar_lamp.shadow_enabled and view.lens.visible, "a step down is only smaller")
	for step: int in range(View3D.EASE_PLAIN, View3D.EASE_SCALES.size() - 1):
		View3D.eased = step
		view._set_low()
		check(not view.env.ssao_enabled and not view.altar_lamp.shadow_enabled and view.env.glow_enabled and view.lens.visible, "step %d keeps what shows" % step)
	View3D.eased = View3D.EASE_SCALES.size() - 1
	view._set_low()
	check(View3D.cheap() and not view.env.glow_enabled, "the last is drawn as the cheap one")
	view._ease_size = win.size + Vector2i.ONE
	view._ease()
	check(View3D.eased == 0 and win.scaling_3d_scale == 1.0 and view.env.glow_enabled, "another window size: seen anew")
	for same: bool in [true, false]:  # the next game's view
		View3D.eased = 2
		View3D._eased_in = win.size if same else win.size + Vector2i.ONE
		view._ease_size = Vector2i.ZERO
		view._ease()
		check_eq(View3D.eased, 2 if same else 0, "a game begun after the window was %s in the start menu" % ("left as it was" if same else "changed"))
	View3D.eased = 0
	view._set_low()
	_check_new_steps(view, win)
	# the map it leaves
	var hero: Player = main.player
	main.player = null
	await await_frames(2)
	check(view._curtain.visible, "nobody to follow: the picture is dark")
	main.player = hero
	await _rest(view)
	check(View3D.live == null and view.get_child_count() == 1, "left: nothing of it stays but the dark (%d)" % view.get_child_count())
	var changed: PackedStringArray = []
	for id: int in layers_was:
		var i: CanvasItem = instance_from_id(id) as CanvasItem
		if i != null and i.visibility_layer != layers_was[id]:
			changed.append(i.name)
	check(changed.is_empty(), "every layer is as it was (%s)" % ", ".join(changed))
	for i: Node in world.entities.get_children() + Array(world.decor.get_children()):  # what came meanwhile too
		if (i as CanvasItem).visibility_layer != 1 or (i.has_node(^"Sprite") and (i.get_node(^"Sprite") as CanvasItem).visibility_layer != 1):
			changed.append(i.name)
	check(changed.is_empty(), "and of what came meanwhile (%s)" % ", ".join(changed))
	var dark: PackedStringArray = []
	for l: Node in world.entities.find_children("*", "PointLight2D", true, false):
		if not (l as PointLight2D).visible:
			dark.append(l.get_parent().name)
	check(world.lighting.visible and dark.is_empty(), "the flat lights are back (%s)" % ", ".join(dark))
	check(win.content_scale_mode == scale_was and main.get_viewport().canvas_cull_mask == mask_was, "and the window's scale and mask")
	# on again, and away with the whole game
	view.set_process(true)
	await await_frames(2)
	check(View3D.live == view, "on again")
	_check_grouped(view)
	await _check_torch_held(main, view)
	view._calm_folk()
	check(view._deeds.is_empty() and _calm_of(view.cards._of[main.player]) == 1.0 and view.light_on(main.player.position).x < 1.0,
		"by day above ground nothing of him is taken (%s)" % view.light_on(main.player.position))
	CliOptions.current().weather = Weather.Kind.RAIN
	await await_frames(2)
	check(view._sky.damp > 0.0 and view._sky.rain > 0.0, "rain over the surface")
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
		await _check_dungeon(main, view, map)
	CliOptions.current().weather = -1
	await _check_kept(main, view)
	check(View3D.live == view and view.cave == null and view.world == world and view.sun.visible, "and the surface in 3D again")
	check(view._deeds.keys().all(func(id: int) -> bool: return view._lamps.has(id)), "nothing kept of the dungeon's fires")
	main.get_parent().remove_child(main)
	check(View3D.live == null and win.content_scale_mode == scale_was, "the game closed: nothing holds on to it")
	main.free()


## Nobody says hello from outside the picture, however near he is: he waits till he is in it.
func _check_hello_in_picture(main: Main) -> void:
	main.raise_village(true)
	main.day_clock.set_ticks(9000)
	main.step_folk()
	if not check(main.folk != null and not main.folk.views.filter(func(v: VillagerView) -> bool: return v.visible).is_empty(), "somebody is about"):
		return
	var his: VillagerView = main.folk.views.filter(func(v: VillagerView) -> bool: return v.visible)[0]
	var only_he: Callable = func(id: StringName) -> bool: return id == his.id
	var stood: Vector2 = main.player.sim_position
	for far: bool in [false, true]:
		main.player.teleport(his.position + (Vector2(24, 0) if not far else Vector2(900, 0) * (1.0 if his.position.x < main.world.data.size.x * Config.TILE / 2.0 else -1.0)))
		main.camera.follow()
		await await_frames(3)
		if is_instance_valid(SpeechBubble._last):
			SpeechBubble._last.hush()
		var feet: Vector2 = his.position + Vector2(24, 0)
		check_eq([View3D.pictured(his.position), main.folk.greeter(main.world.data, feet, only_he) == his.id, main.folk.can_say(his.id, feet, 64.0)], [not far, not far, not far], "%s, the player far off: %s" % [his.id, far])
	main.player.teleport(stood)
	main.camera.follow()
	await await_frames(3)


## Whoever speaks at an edge or in a corner of the picture, what he says lies on nothing the HUD has in its top corners; out of the picture it is not shown,
## keeps its time and is there again as he comes back.
func _check_bubble_corners(main: Main, view: View3D, speaker: Node2D, bubble: SpeechBubble) -> void:
	var hud: Hud = main.hud
	var fed: int = main.player.meal.soup
	main.player.meal.soup = 36000
	for text: String in ["해가 집니다 · 밤에는 이단이 늘어납니다", "제단 빛 안은 안전합니다", "마을 텃밭의 약초가 다 익었습니다 · 낫으로 거두세요"]:
		hud.note(text, 60000)
	var window: Vector2 = view.get_viewport().get_visible_rect().size
	var whole: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(window))
	check(hud.top_corners().size() >= 5, "the corners are full (%s)" % [hud.top_corners()])
	var moved: int = 0
	var px_was: float = view.cards.said
	for px: float in [1.0, 5.0 / 3.0] as Array[float]:  # a small window's, and a full one's, where the two sizes of px do not meet
		view.cards.said = px
		for part: Vector2 in [Vector2(0.02, 0.06), Vector2(0.98, 0.06), Vector2(0.02, 0.98), Vector2(0.98, 0.98), Vector2(0.5, 0.06), Vector2(0.5, 0.98), Vector2(0.02, 0.5), Vector2(0.98, 0.5), \
				Vector2(0.15, 0.2), Vector2(0.2, 0.4), Vector2(0.05, 0.4), Vector2(0.3, 0.1), Vector2(0.8, 0.3), Vector2(0.85, 0.15)] as Array[Vector2]:
			speaker.position = view.ground_under(window * part)
			bubble.say("안녕하세요! 바쁘지 않으시면 저 좀 도와주실래요?")
			bubble._process(0.0)
			var on: Rect2i = Rect2i(Rect2((Vector2(bubble.place().position) + bubble.shown_at()) * px, Vector2(bubble.place().size) * px))
			var hit: Array[Rect2i] = hud.top_corners().filter(func(r: Rect2i) -> bool: return r.intersects(on))
			moved += 1 if bubble._off != Vector2.ZERO else 0
			check(not bubble._away and SpeechBubble.anyone(speaker.get_parent()) and hit.is_empty() and whole.encloses(on), "said at %s of the picture (%.2f) it lies on nothing there (%s on %s)" % [part, px, on, hit])
	view.cards.said = px_was
	check(moved >= 3, "some had to go aside (%d)" % moved)
	for part: Vector2 in [Vector2(-0.3, 0.4), Vector2(1.3, 0.4), Vector2(0.5, -0.3), Vector2(0.5, 1.5)] as Array[Vector2]:
		speaker.position = view.ground_under(window * Vector2(0.5, 0.5))
		bubble.say("안녕하세요.")
		bubble._process(0.5)
		var left: float = bubble.left
		var stood: Rect2i = bubble.place()
		speaker.position = view.ground_under(window * part)
		bubble._process(1.0)
		check(bubble._away and bubble.modulate.a == 0.0 and bubble.left == left and not SpeechBubble.anyone(speaker.get_parent()), "out of the picture at %s: not shown, its time stands still, nobody waits for it" % part)
		speaker.position = view.ground_under(window * Vector2(0.5, 0.5))
		bubble._process(0.1)
		check(not bubble._away and bubble.modulate.a > 0.0 and bubble.left < left and bubble.place() == stood, "back in it, it goes on where it stood (%s, %s)" % [bubble.place(), stood])
	speaker.position = view.ground_under(window * Vector2(1.3, 0.4))
	bubble._process(SpeechBubble.WAITS + 0.1)
	check(not bubble.visible and not bubble.told, "gone too long: nothing more of it, and it was not heard out")
	main.player.meal.soup = fed
	hud._note_texts.clear()
	hud._note_until.clear()


## Below, as _check_dungeon left it: what a map's picture is made of is kept while another map is shown, and what changed meanwhile is built when he is back.
func _check_kept(main: Main, view: View3D) -> void:
	var below: GameWorld = view.world
	var id: int = below.data.map_id
	var rock: Cave3D = view.cave
	check(view._decor_kept != null and View3D._floors.has(id), "the meadow waits")
	var meadow: Decor3D = view._decor_kept
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(view.decor == meadow and view._decor_kept == null and view._caves_kept.has(id) and view._caves_kept[id] == rock, "it is the same one, and the rock waits")
	_check_meadow(view)
	# below, a wall is mined while nobody looks
	var d: WorldData = below.data
	var face: Vector2i = Walls.NO_CELL
	for y: int in range(4, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			if face == Walls.NO_CELL and Cave3D.faced(d, Vector2i(x, y)) and Walls.is_natural(d, Vector2i(x, y - 1)):
				face = Vector2i(x, y)
	var i: int = face.y * d.size.x + face.x
	var was: int = d.layers[WorldData.Layer.WALL][i]
	d.layers[WorldData.Layer.WALL][i] = Walls.KIND_NONE
	below.cave.redraw_wall(face)
	for s: Sprite2D in below.cave.faces.values():
		check(s.visibility_layer == 1, "the flat game has its pictures back meanwhile")
		break
	main.travel(id)
	await await_frames(3)
	check(view.cave == rock and not view._caves_kept.has(id) and view._floor_mat == rock.drawn, "down again: the same rock on the same floor")
	_check_rock(view, "what was mined meanwhile is gone from it")
	d.layers[WorldData.Layer.WALL][i] = was
	below.cave.redraw_wall(face)
	await await_frames(2)
	_check_rock(view, "and what is mined now")
	# above, a tile with flowers is taken while nobody looks
	var top: GameWorld = main.worlds[Config.MAP_SURFACE]
	var c: Vector2i = Vector2i.ZERO
	for at: Vector2i in top.decor.sprites:
		if mini(at.x, at.y) > 20:
			c = at
			break
	var ground_was: int = top.data.get_value(WorldData.Layer.FLOOR, c)
	top.data.set_value(WorldData.Layer.FLOOR, c, Terrain.ASH)
	top.data.set_value(WorldData.Layer.CORRUPTION, c, 1)
	top.decor.update_around(c)
	check(not top.decor.sprites.has(c), "nothing grows there now")
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(view.decor == meadow, "the same meadow")
	_check_meadow(view)
	check(not meadow._born.has(c), "what changed while he was away stands as it is: it does not come up before his eyes")
	top.data.set_value(WorldData.Layer.FLOOR, c, ground_was)
	top.data.set_value(WorldData.Layer.CORRUPTION, c, 0)
	top.decor.update_around(c)
	await await_frames(2)
	_check_meadow(view)
	# he leaves while the square he stands on is half built, and it changes again before he is back
	var here: Vector2 = main.player.position / Config.TILE
	for at: Vector2i in top.decor.sprites:
		if Decor3D._kinds.has(top.decor.sprites[at].texture) and here.distance_to(at) < here.distance_to(c):
			c = at
	ground_was = top.data.get_value(WorldData.Layer.FLOOR, c)
	var k: Vector2i = Vector2i((Vector2(c) / DecorView.SQUARE).floor())
	meadow._job = meadow._begin(k)
	while meadow._job.y <= c.y and not meadow._row(meadow._job):
		pass
	main.travel(id)
	await await_frames(3)
	top.data.set_value(WorldData.Layer.FLOOR, c, Terrain.ASH)
	top.decor.update_around(c)
	main.travel(Config.MAP_SURFACE)
	await await_frames(3)
	check(view.decor == meadow and here.distance_to(c) < 10.0, "a square in the picture (%.1f tiles away)" % here.distance_to(c))
	_check_meadow(view)
	top.data.set_value(WorldData.Layer.FLOOR, c, ground_was)
	top.decor.update_around(c)
	await await_frames(2)
	# another world was loaded: nothing of the old one stays
	rock.data = top.data
	view._forget(false)
	check(not view._caves_kept.has(id) and not is_instance_valid(rock), "the rock of a world that is gone goes too")


## The meadow is as one built just now.
func _check_meadow(view: View3D) -> void:
	var fresh: Decor3D = Decor3D.new()
	fresh.setup(view.world.decor, view.ground, view.cards)
	view.decor.finish()
	var off: int = 0
	for s: Sprite2D in view.world.decor.sprites.values():
		off += int(s.visibility_layer != (Flat3D.NOWHERE if Decor3D._kinds.has(s.texture) else 1))
	fresh.follow(view.main.player.position)
	fresh.finish()
	for k: Vector2i in fresh._all:
		if not view.decor._all.has(k) or fresh.drifts[k] != view.decor.drifts[k] or fresh._all[k].multimesh.instance_count != view.decor._all[k].multimesh.instance_count:
			off += 1
	check(off == 0 and fresh._all.size() == view.decor._all.size(), "the kept meadow is as a new one (%d of %d differ)" % [off, fresh._all.size()])
	fresh.free()


## The rock is as one built just now.
func _check_rock(view: View3D, what: String) -> void:
	var fresh: Cave3D = Cave3D.new()
	fresh.setup(view.world.cave, view._floor_mat)
	var off: int = 0
	for k: Vector2i in fresh._parts:
		var a: ArrayMesh = fresh._parts[k].mesh as ArrayMesh
		var b: ArrayMesh = view.cave._parts[k].mesh as ArrayMesh
		var same: bool = a.get_surface_count() == b.get_surface_count() and fresh._parts[k].get_child_count() == view.cave._parts[k].get_child_count()
		for n: int in a.get_surface_count() if same else 0:
			same = same and a.surface_get_arrays(n)[Mesh.ARRAY_VERTEX] == b.surface_get_arrays(n)[Mesh.ARRAY_VERTEX]
		off += int(not same)
	check(off == 0 and fresh._parts.size() > 20, "%s (%d of %d squares differ)" % [what, off, fresh._parts.size()])
	fresh.free()


## As when the player goes to another map: it lets go of everything.
func _rest(view: View3D) -> void:
	view.set_process(false)
	view._stop()
	await await_frames(2)


## R101: whoever walks goes on between two ticks: another player as the local one, so an enemy, an animal, a villager, the boss. A guest's foes glide after where he is told they are.
func _check_walk(main: Main, view: View3D) -> void:
	var c: Cards3D.Card = Cards3D.Card.new()
	var p: Player = Player.new()
	p.tick_from = Vector2(100.0, 50.0)
	p.sim_position = Vector2(101.0, 50.5)
	p.position = p.sim_position.round()
	c.node = p
	var at: Vector2 = view.cards._where(c, 0.016)
	check(at.x >= 100.0 and at.x <= 101.0 and is_equal_approx(at.y - 50.0, (at.x - 100.0) / 2.0), "another player is drawn on his way, not on a whole px (%s)" % at)
	p.free()
	var told: bool = view.cards.told
	view.cards.told = false
	TickWay.part = 0.5
	var foe: Heretic = Heretic.new()
	c.node = foe
	c.glides = true
	_walks_to(c, 10.25)
	check_eq(view.cards._where(c, 0.016), Vector2(10.25, 10.0), "an enemy that came is where it is")
	_walks_to(c, 10.75)
	for i: int in 2:
		check_eq(view.cards._where(c, 0.016), Vector2(10.5, 10.0), "a step on it is half way, in each frame that is half way to the next tick")
	TickWay.part = 1.0
	check_eq(view.cards._where(c, 0.016), Vector2(10.75, 10.0), "and gets there, not to the whole px")
	TickWay.part = 0.0
	_walks_to(c, 200.0)
	check_eq(view.cards._where(c, 0.016).x, 200.0, "one put elsewhere is there at once")
	foe.stands = Vector2(150.0, 10.0)
	check_eq(Cards3D.stands(foe), foe.position, "a node moved by something else is where that put it")
	for guest: bool in [false, true] as Array[bool]:
		view.cards.told = guest
		_walks_to(c, 200.0)
		TickWay.part = 1.0
		view.cards._where(c, 0.016)
		var least: float = INF
		var most: float = 0.0
		for i: int in 120:  # the hound's run, two frames a tick
			TickWay.part = 0.5 * (i % 2)
			if guest:
				_walks_to(c, 200.0 + 1.75 * i)
			elif i % 2 == 0:
				_walks_to(c, 200.0 + 3.5 * (i / 2))
			var was: float = c.at.x
			view.cards._where(c, 1.0 / 120.0)
			if i >= 40:
				least = minf(least, c.at.x - was)
				most = maxf(most, c.at.x - was)
		check(most - least < 0.02, "a fast one goes evenly, not by whole px (guest %s: %.2f to %.2f a frame)" % [guest, least, most])
		check(foe.stands.x - c.at.x <= (6.0 if guest else 3.51), "and not far behind (%.1f px)" % (foe.stands.x - c.at.x))
	TickWay.part = -1.0
	view.cards.told = told
	c.node.free()
	check(view.cards._of[main.player].at == view.cards.hero_at, "and the local player's lamp goes with his picture")


## A tick has put the foe of `c` at `x`.
func _walks_to(c: Cards3D.Card, x: float) -> void:
	(c.node as Heretic).stands = Vector2(x, 10.0)
	c.node.position = Vector2(roundf(x), 10.0)
	if c.way != null:
		c.way.tick = Engine.get_physics_frames() - 1
		c.way._first = c.way.tick


func _check_dungeon(main: Main, view: View3D, map: int) -> void:
	var from_above: bool = view.cave == null
	view._set_hour(0.5, true)
	var mist: float = view._mist
	check(main.travel(map), "down to dungeon %d" % map)
	var layers_was: Dictionary[int, int] = {}
	_items_of(main.current_world(), layers_was)
	await await_frames(3)
	if not check(View3D.live == view and view.world == main.current_world() and view.cave != null, "dungeon %d stands in 3D" % map):
		return
	check(view._sky.rain == 0.0 and view._sky.damp == 0.0 and view._sky.wind == 0.0 and view._sky.fog == 0.0, "no rain below while it rains above")
	var world: GameWorld = view.world
	var d: WorldData = world.data
	# walls against the rock south of them: their tops run on over it side by side
	var w: Vector2i = Vector2i(main.player.position / Config.TILE)
	var kept: PackedByteArray = d.layers[WorldData.Layer.WALL].duplicate()
	for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i]:
		d.layers[WorldData.Layer.WALL][(w.y + o.y) * d.size.x + w.x + o.x] = Walls.KIND_ROCK if o.y == 1 else Walls.KIND_STONE
	check(Walls3D.meets_rock(d, w) and Walls3D.top_mask(d, w, w.y + 1) & 2 != 0 and Walls3D.top_mask(d, w + Vector2i(1, 0), w.y + 1) & 8 != 0,
		"no edge between two walls against the rock")
	d.layers[WorldData.Layer.WALL] = kept
	check((mist > 0.9 or not from_above) and view._mist == 0.0, "the dawn's mist stays above ground (%.1f)" % view._mist)
	var cave: Cave3D = view.cave
	await _check_drips(main, view, map)
	_check_fall(main, view, map)
	_check_glints(main, view)
	_check_casts(main, view)
	_check_takes(main, view)
	_check_calm(main, view)
	_check_shade(main, view, map)
	_check_lift(view, "in dungeon %d" % map)
	_check_mirrored(main, view)  # after the two that weigh the lamps near him: its own go at the frame's end
	_check_wall_shade(view)
	await _check_crowd(main, view)
	_check_grouped(view)
	# his own light goes out as he falls: it dies down, though a dungeon's wide lights are made stronger for their height
	var own: PointLight2D = main.player.body_light
	var lamp_id: int = own.get_instance_id()
	check(view._lamps.has(lamp_id) and view._lamps[lamp_id].visible, "setup: he carries a light")
	var was_on: bool = own.enabled
	var energy: float = view._lamps[lamp_id].light_energy
	var whole: float = energy
	own.enabled = false
	for k: int in 40:
		view._light(0.0)
		if view._lamps[lamp_id].light_energy > energy:
			break
		energy = view._lamps[lamp_id].light_energy
	check(energy >= view._lamps[lamp_id].light_energy and energy < whole, "it only dies down (%.2f)" % view._lamps[lamp_id].light_energy)
	own.enabled = was_on
	view._light(0.0)
	check(view._lamps[lamp_id].visible and view._lamps[lamp_id].light_energy > 0.0, "and is there again")
	check(not view.sun.visible and view._leaves == null and not view._lamps.is_empty(), "no sun and no leaves there, but lamps")
	# the rock covers nothing one can walk on more than the flat picture does, and is where the picture has it
	var off: PackedStringArray = []
	var looks: int = 0
	var dir: Vector3 = Vector3(0.0, -sin(MapCam.OLD.angle), -cos(MapCam.OLD.angle))
	for y: int in range(1, d.size.y - 1):
		for x: int in range(1, d.size.x - 1):
			var c: Vector2i = Vector2i(x, y)
			for g: Vector2 in [Vector2(1, 1), Vector2(15, 8), Vector2(8, 15)] as Array[Vector2]:
				if cave.solid(Vector2(c * Config.TILE) + g) and not Movement.is_blocked(d, c):
					off.append("%s covered" % c)
			for up: float in [1.5, 9.5]:
				var p: Vector2 = Vector2(c * Config.TILE) + Vector2(8.0, up)
				var at: Array[Vector3] = cave.surface(p)
				looks += 1
				if cave.hit(at[0] - dir * 30.0, dir).distance_to(p) > 1.5:
					off.append("%s" % p)
	check(off.is_empty(), "a look at any px of dungeon %d finds that px, and no rock stands where one walks (%d looks; off: %s)" % [map, looks,
		", ".join(off.slice(0, 6))])
	# and by the real camera, round the player
	var missed: PackedStringArray = []
	for y: int in range(-6, 5):
		for x: int in range(-12, 13):
			var p: Vector2 = Vector2((Vector2i(main.player.position / Config.TILE) + Vector2i(x, y)) * Config.TILE) + Vector2(8.0, 9.5)
			var shown: Vector2 = view.ground_under(view.cam.unproject_position(cave.surface(p)[0]))
			if absf(shown.x - p.x) > 2.0 or absf(shown.y - p.y) > 2.0:
				missed.append("%s->%s" % [p, shown])
	check(missed.size() <= 3, "the mouse finds the px it is over (%d of 275 hidden or off: %s)" % [missed.size(), ", ".join(missed.slice(0, 5))])
	check(main.get_viewport().canvas_cull_mask & (Flat3D.WORLD | Flat3D.ABOVE | Flat3D.SIGNS) == 0, "the flat game draws nothing over it")
	check(view._hung.has(world.purify_view.glow.get_instance_id()) and view._hung.has(world.dust_view.stars.get_instance_id()), "what glows is among the signs")
	# mined: the shape follows
	var face: Vector2i = Walls.NO_CELL
	for y: int in range(4, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			if face == Walls.NO_CELL and Cave3D.faced(d, Vector2i(x, y)) and Walls.is_natural(d, Vector2i(x, y - 1)):
				face = Vector2i(x, y)
	var k: Vector2i = BuildView.square_of(face)
	var before: ArrayMesh = cave._parts[k].mesh as ArrayMesh
	var above: Vector2 = Vector2(face * Config.TILE) + Vector2(8.0, 30.0)
	check(cave.solid(above), "rock stands at %s" % face)
	var i: int = face.y * d.size.x + face.x
	var was: int = d.layers[WorldData.Layer.WALL][i]
	d.layers[WorldData.Layer.WALL][i] = Walls.KIND_NONE
	world.cave.redraw_wall(face)
	await await_frames(2)
	check(not cave.solid(above) and (cave._parts[k].mesh as ArrayMesh).surface_get_array_len(0) != before.surface_get_array_len(0),
		"mined, it is gone from the shape")
	d.layers[WorldData.Layer.WALL][i] = was
	world.cave.redraw_wall(face)
	await await_frames(2)
	check(cave.solid(above), "and back")
	# a built wall over rock goes on to it
	var gap: Vector2i = Walls.NO_CELL
	for y: int in range(4, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			if gap == Walls.NO_CELL and not Movement.is_blocked(d, Vector2i(x, y)) and Walls.is_natural(d, Vector2i(x, y + 1)):
				gap = Vector2i(x, y)
	i = gap.y * d.size.x + gap.x
	was = d.layers[WorldData.Layer.WALL][i]
	d.layers[WorldData.Layer.WALL][i] = Walls.KIND_STONE
	check_eq(Walls3D.foot_of(d, gap).end.y, (gap.y + 1) * Config.TILE + Cave3D.RISE, "a wall built at %s reaches the rock below it" % gap)
	d.layers[WorldData.Layer.WALL][i] = was
	# what stands there as a solid
	var bodies: PackedStringArray = []
	for c: Cards3D.Card in view.cards._alive:
		if c.body != null and Cards3D.bodies()[c.of.texture][3] == "dungeon":
			bodies.append(c.node.name)
	check(bodies.size() == (6 if map == Config.MAP_DUNGEON else 5), "the pillars, the shrine and the way out have bodies (%s)" % ", ".join(bodies))
	# its state changes: so does the body
	for c: Cards3D.Card in view.cards._alive:
		if c.body != null and c.node.name.begins_with("Pillar_"):
			var saint: bool = map == Config.MAP_DUNGEON2
			var had: Texture2D = c.of.texture
			c.of.texture = SaintArt.pillar(3) if saint else LeaderArt.pillar(3)
			view.cards._show_body(c)
			check_eq(c.body.get_instance_shader_parameter(&"veins"), 1.0 if saint else 0.0, "a pillar's lines live in the second dungeon only")
			check(c.body.mesh == Solids3D.mesh(&"pillar_saint_3" if saint else &"pillar_leader_3", "dungeon"), "a pillar that broke is a stump")
			c.of.texture = had
			break
	if map == Config.MAP_DUNGEON:
		await _check_relics(view, world)
	# left and back: the flat scene is whole again
	await _rest(view)
	var changed: PackedStringArray = []
	for id: int in layers_was:
		var item: CanvasItem = instance_from_id(id) as CanvasItem
		if item != null and item.visibility_layer != 1:
			changed.append(item.name)
	for l: Node in world.entities.find_children("*", "PointLight2D", true, false):
		if not (l as PointLight2D).visible or (l as PointLight2D).range_item_cull_mask == 0:
			changed.append(l.get_parent().name)
	for s: Sprite2D in world.cave.faces.values() + world.decor.sprites.values():  # some were made while it was on
		if s.visibility_layer != 1:
			changed.append(s.name)
	check(changed.is_empty() and world.lighting.visible, "left: dungeon %d is flat as it was (%s)" % [map, ", ".join(changed)])
	view.set_process(true)
	await await_frames(2)
	await _check_before_boss(main, view, map)  # last: it wakes


## R100: what lies on the first dungeon's floor and in its faces: a solid for each picture, on its tile; it follows a strike and a torch.
func _check_relics(view: View3D, world: GameWorld) -> void:
	var without: PackedStringArray = []
	for k: StringName in Relics3D.KEYS + Cave3D.IN_FACE + [Cave3D.TORN] as Array[StringName]:
		if Solids3D.mesh(k, "dungeon") == null:
			without.append(k)
	check(without.is_empty() and Relics3D.KEYS.size() == DecorView.CAVE_GRAVE and Relics3D.TURNS.size() == DecorView.CAVE_GRAVE
		and Cave3D.IN_FACE.size() == CaveView.FACE_DECOR_WEIGHTS.size(), "each picture has its solid (without: %s)" % ", ".join(without))
	var off: PackedStringArray = []
	for c: Vector2i in world.decor.sprites:
		var s: Sprite2D = world.decor.sprites[c]
		var i: int = DecorView.cave_textures().find(s.texture)
		if s.visibility_layer != (Flat3D.NOWHERE if i < DecorView.CAVE_GRAVE else 1):
			off.append("%s drawn" % c)
		if i < DecorView.CAVE_GRAVE:
			var reach: float = Relics3D._reach[i]
			var at: Vector2 = Relics3D.place(c, s, reach) - Vector2(c * Config.TILE)
			if reach > 8.0 or at.x < reach - 0.01 or at.x > 16.01 - reach or at.y < reach * Ground3D.A - 0.01 or at.y > 16.01 - reach * Ground3D.A:
				off.append("%s at %s, %.1f px round" % [c, at, reach])
	check(off.is_empty() and _lying(view) == world.decor.sprites.size(), "%d things lie on the floor, each on its own tile however it is turned (off: %s)" % [
		_lying(view), ", ".join(off)])
	# whatever has the floor's picture on it shows each px where the flat game has it: a boss's warning runs on over a slab, a crack over a fallen niche
	var struck: Dictionary[Vector2i, int] = {}
	for c: Vector2i in world.cave.faces:
		struck[c] = world.data.get_value(WorldData.Layer.WALL, c + Vector2i(0, -1))
	var hung: int = _hanging(view)
	check(hung == struck.size() and hung > 8, "%d faces have something in them" % hung)
	for c: Vector2i in struck:
		world.data.set_value(WorldData.Layer.WALL, c + Vector2i(0, -1), struck[c] | (1 << Walls.HITS_SHIFT))
		world.cave.redraw_wall(c + Vector2i(0, -1), true)
	await await_frames(2)
	var cloths: int = 0
	var hidden: PackedStringArray = []
	for c: Vector2i in struck:
		var s: Sprite2D = world.cave.faces[c]
		var cloth: bool = int(s.region_rect.position.x) / Config.TILE >= Cave3D.HOLES.size()
		cloths += 1 if cloth else 0
		if s.region_rect.position.y == 0.0 or s.visibility_layer != (Flat3D.NOWHERE if cloth else 1):
			hidden.append(str(c))
	check(hidden.is_empty() and _hanging(view) == cloths, "struck, the niches have fallen in and show their picture under the crack (not: %s)" % ", ".join(hidden))
	var strays: int = 0
	var seen: int = 0
	var all: Array[MeshInstance3D] = []
	all.assign(view.cave._parts.values() + view.relics.find_children("*", "MeshInstance3D", true, false))
	for n: MeshInstance3D in all:
		for i: int in n.mesh.get_surface_count():
			if n.mesh.surface_get_material(i) != view._floor_mat:
				continue
			var arr: Array = n.mesh.surface_get_arrays(i)
			var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			for k: int in pos.size():
				seen += 1
				var at: Vector2 = Ground3D.px_of(pos[k]) - Vector2(0.0, pos[k].y / Ground3D.PX * cos(MapCam.OLD.angle))
				strays += 1 if at.distance_to(uv[k]) > 0.05 else 0
	check(strays == 0 and seen > 10000, "every px of the rock, the slabs and the fallen niches is where the flat game has it (%d of %d are not)" % [strays, seen])
	for c: Vector2i in struck:
		world.data.set_value(WorldData.Layer.WALL, c + Vector2i(0, -1), struck[c])
		world.cave.redraw_wall(c + Vector2i(0, -1), true)
	await await_frames(2)
	check(_hanging(view) == hung, "and as they were")
	for pick: int in Cave3D.HOLES.size():
		view.cave._a.clear()
		view.cave._stones(Vector2.ZERO, pick)
		var away: int = 0
		var p: PackedVector3Array = view.cave._a.pos
		for k: int in range(0, p.size(), 3):
			away += 1 if (p[k + 2] - p[k]).cross(p[k + 1] - p[k]).dot(Vector3(0.0, sin(MapCam.OLD.angle), cos(MapCam.OLD.angle))) <= 0.0 else 0
		check(p.size() > 0 and away == 0, "each side of the stones in fallen niche %d faces the camera (%d do not)" % [pick, away])
	# the wall two rows up goes: its face no longer hangs over the tile, and what lies there moves
	var moved: int = 0
	var left: PackedStringArray = []
	for c: Vector2i in world.decor.sprites.keys():
		var wall: Vector2i = c + Vector2i(0, -2)
		if not Walls.is_natural(world.data, wall):
			continue
		var value: int = world.data.get_value(WorldData.Layer.WALL, wall)
		var old: Vector2 = (world.decor.sprites[c] as Sprite2D).position
		for w: int in [Walls.KIND_NONE, value] as Array[int]:
			world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, wall, w))
			view.cave.follow()
			view.relics.follow()
			var s: Sprite2D = world.decor.sprites.get(c, null)
			var i: int = DecorView.cave_textures().find(s.texture) if s != null else DecorView.CAVE_GRAVE
			if i >= DecorView.CAVE_GRAVE:
				continue
			moved += 1 if s.position != old else 0
			var at: Vector2 = Relics3D.place(c, s, Relics3D._reach[i])
			var there: bool = false
			for n: Node3D in view.relics._all[c / DecorView.SQUARE].get_children():
				there = there or n.position.distance_to(Cave3D._at(at.x, at.y, 0.0)) < 0.001
			if not there:
				left.append(str(c))
	check(moved > 0 and left.is_empty(), "%d things moved with the rock above them, their solids too (not: %s)" % [moved, ", ".join(left)])
	# a torch put down takes the thing on its tile
	var spot: Vector2i = world.decor.sprites.keys()[0]
	var lie: int = _lying(view)
	for put: bool in [true, false]:
		world.data.set_value(WorldData.Layer.PLACEABLE, spot, WorldData.PLACEABLE_TORCH if put else WorldData.PLACEABLE_NONE)
		world.decor.update_cell(spot)
		await await_frames(2)
		check_eq(_lying(view), lie - (1 if put else 0), "a torch %s at %s" % ["put down" if put else "taken up", spot])


static func _lying(view: View3D) -> int:
	return view.relics.find_children("*", "MeshInstance3D", true, false).size()


static func _hanging(view: View3D) -> int:
	var n: int = 0
	for part: MeshInstance3D in view.cave._parts.values():
		n += part.get_child_count()
	return n


## What is taken from the world flies to the player: the edit and the bag in either order; what comes from nowhere does not.
func _check_takes(main: Main, view: View3D) -> void:
	var t: Takes3D = view.takes
	var p: Player = main.player
	var w: GameWorld = view.world
	t.follow(p, 0.0)
	t._more.clear()
	t._places.clear()
	var bag: Array[ItemStack] = []
	for i: int in p.inventory.size():
		bag.append(p.inventory.stack_at(i).copy() if p.inventory.stack_at(i) != null else null)
	p.inventory.add(&"stone_a", 1)
	t.follow(p, 0.0)
	check_eq(t.flying.size(), 0, "a thing that no place gave (bought, made): nothing flies")
	var id: int = 990001
	w.data.drops[id] = WorldData.Drop.new(id, &"stone_a", 2, 0, Vector2i(p.position))
	w.apply_edit(EditLog.WorldEdit.drop_remove(id))
	t.follow(p, 0.0)
	check_eq(t.flying.size(), 1, "the place after the bag: it flies")
	t.follow(p, Takes3D.SEC * 2.0)
	check_eq(t.flying.size(), 0, "and is in the hand")
	p.inventory.add(&"log", 1)
	t.follow(p, 0.0)
	check_eq(t.flying.size(), 0, "what comes after it has no place of its own")
	t._more.clear()
	# handed over: it goes there, and only then what is given for it comes from there
	var there: Vector2 = p.position + Vector2(20, 0)
	Takes3D.handed(&"log", 5, p.position, there)
	p.inventory.add(&"money", 12)
	t.follow(p, 0.0)
	var out: Array[Takes3D.Flight] = t.flying.filter(func(f: Takes3D.Flight) -> bool: return f.to == there)
	var back: Array[Takes3D.Flight] = t.flying.filter(func(f: Takes3D.Flight) -> bool: return not f.to.is_finite())
	check(out.size() == Takes3D.EACH and back.size() == Takes3D.EACH and back.all(func(f: Takes3D.Flight) -> bool: return absf(f.from.x - there.x) <= 4.0),
		"%d there, %d back from there" % [out.size(), back.size()])
	t.follow(p, Takes3D.SEC * 0.6)
	check(out[0].pic.visible and not back[0].pic.visible, "the money has not set out yet")
	t.follow(p, Takes3D.SEC * 0.9)
	check(not t.flying.has(out[0]) and back[0].pic.visible, "the thing is there, the money on its way")
	t.follow(p, Takes3D.SEC * 4.0)
	p.inventory.add(&"stone_a", 1)
	w.data.drops[id] = WorldData.Drop.new(id, &"stone_a", 1, 0, Vector2i(p.position))
	w.apply_edit(EditLog.WorldEdit.drop_remove(id))
	t.follow(p, 0.0)
	check(t.flying.size() == 1 and t.flying[0].t == 0.0, "what he takes next flies at once")
	t.follow(p, Takes3D.SEC * 2.0)
	var c: Vector2i = Vector2i((p.position / Config.TILE).floor())
	check(not Takes3D.place_of(w.data, EditLog.WorldEdit.new(WorldData.Layer.WALL, c, Walls.pack(Walls.KIND_ROCK, 1))).is_finite(), "a hit that breaks nothing")
	check(not Takes3D.place_of(w.data, EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TREE)).is_finite(), "a tree that grows")
	var was_there: int = w.data.get_value(WorldData.Layer.VEGETATION, c)
	var bare: int = Farming.Field.new(Farming.KIND_NONE, 0, true).value()
	w.data.set_value(WorldData.Layer.VEGETATION, c, Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE, true).value())
	check(Takes3D.place_of(w.data, EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, bare)).is_finite(), "a harvest from a wet field")
	w.data.set_value(WorldData.Layer.VEGETATION, c, bare)
	check(not Takes3D.place_of(w.data, EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0)).is_finite(), "a field that dries")
	w.data.set_value(WorldData.Layer.VEGETATION, c, was_there)
	var ripe: int = Farming.Field.new(Farming.KIND_HEALING, Farming.RIPE_STAGE).value()
	var veg: int = WorldData.Layer.VEGETATION
	check_eq(Debris3D.field_colour(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL), Terrain.GRASS), Debris3D.EARTH, "tilled")
	check_eq(Debris3D.field_colour(EditLog.WorldEdit.new(veg, c, bare), 0), Debris3D.WATER, "watered")
	check_eq(Debris3D.field_colour(EditLog.WorldEdit.new(veg, c, bare), ripe), Debris3D.LEAF, "harvested")
	check_eq(Debris3D.field_colour(EditLog.WorldEdit.new(veg, c, 0), bare).a, 0.0, "dried: nothing flies")
	check(Debris3D.takes(EditLog.WorldEdit.new(veg, c, bare), ripe) and not Debris3D.takes(EditLog.WorldEdit.new(veg, c, bare), 0), "cut: the bits of a thing taken; watered: not")
	check_eq(Debris3D.field_colour(EditLog.WorldEdit.new(veg, c, ripe), Farming.Field.new(Farming.KIND_HEALING, 3).value()).a, 0.0, "grown: nothing")
	for wild: StringName in WorldItems.GATHERABLES:
		var its: int = WorldItems.value_of(wild)
		check(Debris3D.takes(EditLog.WorldEdit.new(veg, c, 0), its), "%s picked: bits of it fly" % wild)
		check_eq(Debris3D.field_colour(EditLog.WorldEdit.new(veg, c, its), 0).a, 0.0, "%s grown again in the morning: nothing" % wild)
	t._took(p.position)
	p.inventory.add(&"log", 9)
	t.follow(p, 0.0)
	check_eq(t.flying.size(), Takes3D.EACH, "the bag after the place: many of one thing are a few pictures")
	t.follow(p, Takes3D.SEC * 9.0)
	w.data.drops[id] = WorldData.Drop.new(id, &"log", 2, 0, Vector2i(p.position) + Vector2i(400, 0))
	w.apply_edit(EditLog.WorldEdit.drop_remove(id))
	check(t._places.is_empty(), "what a friend takes far away is not ours")
	var was: Array = [p.action_anim, p.action_item, p.action_tick, p.facing]
	p.action_anim = Config.DRINK_ANIM
	p.action_item = &"potion_healing"
	p.action_tick = 4
	p.facing = RigData.Dir.EAST
	t.drinks([p] as Array[Player])
	check_eq(t._drinks.size(), 1, "a drink is in the hand")
	p.action_tick = Potions.impact_tick(Config.DRINK_ANIM)
	t.drinks([p] as Array[Player])
	check_eq(t._drinks.size(), 0, "until it works")
	p.action_anim = was[0]
	p.action_item = was[1]
	p.action_tick = was[2]
	p.facing = was[3]
	check(Takes3D.may_cast("cleric") and not Takes3D.may_cast("miner"), "a cleric's heal looks as a drink does")
	for i: int in bag.size():
		p.inventory.slots[i] = bag[i]
	t.follow(p, 0.0)
	t._more.clear()


## A hit's spark lights the ground for a moment; a few lamps take turns, however many hits.
## A choice skill's picture begins with its cast, comes down with its blow and leaves nothing behind it; the light it took comes back.
static func _pluses(under: Node) -> int:
	return under.find_children("*", "GPUParticles3D", true, false).filter(func(g: GPUParticles3D) -> bool: return g.draw_pass_1 == CastFx._plus() and g.emitting).size()


## How much of its colour a lit speck of a skill has.
static func _spark(dots: bool) -> float:
	var much: float = View3D.bit_look(View3D.Bit.EMBER).get_shader_parameter(&"much") if dots else CastFx._bit_mat(false).albedo_color.r
	return much


## In a picture of whole dots one player's skills are held down as a crowd's (CastFx.DOTS_CROWD): the sheets, the specks, the lamps and what is solid; the archer's stars
## are stars there, one over each foe; the bulwark's specks fly out of the dome, not out of him. In the other pictures nothing of it is so.
func _check_in_dots(a: Arena, p: Player, view: View3D) -> void:
	var was: MapCam = MapCam.now
	for dots: bool in [true, false] as Array[bool]:
		MapCam.now = MapCam.MA if dots else MapCam.OLD
		var where: String = "in dots" if dots else "not in dots"
		view.casts.crowded([], [CastFx.BEAM, CastFx.SOLID], CastFx.CROWD_SEC)
		var lamp: CastFx.Glow = view.casts.lamp(Vector3(500.0, 0.0, 0.0), Color.WHITE, 3.0, 6.0)
		view.casts.share_light()
		check_eq([view.casts.crowd, view.casts.shader(CastFx.BEAM).get_shader_parameter(&"crowd")], [CastFx.DOTS_CROWD if dots else 0.0, CastFx.DOTS_CROWD if dots else 0.0], "%s: how far it is held down" % where)
		check(is_equal_approx(_spark(dots), CastFx.CROWD_BITS if dots else 1.0) and is_equal_approx(lamp.light_energy, 3.0 * (CastFx.CROWD_LAMPS if dots else 1.0)),
			"%s: the specks and the lamps" % where)
		if dots:
			check_eq(View3D.bit_look(View3D.Bit.PLUS).get_shader_parameter(&"much"), 1.0, "but not the pluses of one who heals")
		lamp.free()
		for id: StringName in [Skills.STAR_RAIN, Skills.BULWARK] as Array[StringName]:
			p.skills.choice = id
			p.action_target = p.sim_position + Vector2(48, 0)
			var foes: Array[HereticSim] = []
			for i: int in 2 if id == Skills.STAR_RAIN else 0:
				foes.append(a.spawn_heretic(p.action_target + Vector2(0, 20 * i)))
				a.casts.note(p.get_instance_id(), foes[i])
			var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
			view.casts.follow(a, true, 0.016)
			var its: CastFx.Show = view.casts._shows[c.id]
			for n: MeshInstance3D in its.rocks:
				var star: bool = n.material_override == view.casts.shader(CastFx.BEAM) and n.get_instance_shader_parameter(&"kind") == CastFx.Beam.STAR
				check(star == (dots and id == Skills.STAR_RAIN), "%s, %s: a star or a solid" % [where, id])
			check_eq(its.rocks.size(), 2 if id == Skills.STAR_RAIN else CastScenes.SHIELDS, "%s, %s: how many" % [where, id])
			for i: int in c.lands_at(c.spots.size() - 1) + 1:
				a.casts.step()
				view.casts.follow(a, true, 0.016)
			check_eq(its.done, c.spots.size(), "%s, %s: all of it came down" % [where, id])
			if id == Skills.BULWARK:
				for n: MeshInstance3D in its.rocks:
					var shines: float = n.get_instance_shader_parameter(&"glow")
					check(is_equal_approx(shines, CastFx.DOTS_SHINE if dots else 1.6), "%s: a shield shines %.2f" % [where, shines])
				var ringed: Array[Node] = its.root.find_children("*", "GPUParticles3D", true, false).filter(func(g: GPUParticles3D) -> bool:
					return (g.process_material as ParticleProcessMaterial).emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_RING)
				check_eq(ringed.size() == 1, dots, "%s: the specks fly out of the dome" % where)
			a.casts.clear()
			view.casts.follow(a, true, 0.016)
			for foe: HereticSim in foes:
				a.heretics.erase(foe)
		_check_lands(a, p, view, dots, where)
		_check_seen_past(a, p, view, dots, where)
		# 번쩍임 줄이기 (the settings): held down in either, and half of what is left.
		CastFx.less = true
		view.casts.crowded([], [CastFx.BEAM, CastFx.SOLID], CastFx.CROWD_SEC)
		var faint: CastFx.Glow = view.casts.lamp(Vector3(500.0, 0.0, 0.0), Color.WHITE, 3.0, 6.0)
		view.casts.share_light()
		var block: MeshInstance3D = view.casts.solid(CastScenes.shield_mesh(), Vector3.ZERO)
		view.casts.look(block, 1.6)
		var glows: float = block.get_instance_shader_parameter(&"glow")
		check_eq([view.casts.crowd, view.casts.shader(CastFx.BEAM).get_shader_parameter(&"low")], [1.0, CastFx.LOW * CastFx.LESS], "%s, less of it: the sheets" % where)
		check(is_equal_approx(CastFx._bit_mat(false).albedo_color.r, CastFx.CROWD_BITS * CastFx.LESS) and is_equal_approx(faint.light_energy, 3.0 * CastFx.CROWD_LAMPS * CastFx.LESS)
			and is_equal_approx(glows, CastFx.DOTS_SHINE * CastFx.LESS), "%s, less of it: the specks, the lamps and what is solid (%.2f)" % [where, glows])
		_check_lands(a, p, view, false, where + ", less of it")
		faint.free()
		block.free()
		CastFx.less = false
	MapCam.now = was
	view.casts.crowded([], [CastFx.BEAM, CastFx.MARK, Casts3D.DOME, Casts3D.ROSE_FLOOR, CastFx.SOLID], 1.0)


## The caps' burst and each of the rocks are not held down for the instant they come up (CastFx.lands), if `shine`, and are soon after; less of it among many.
func _check_lands(a: Arena, p: Player, view: View3D, shine: bool, where: String) -> void:
	for id: StringName in [Skills.MOON_CAPS, Skills.UPHEAVAL] as Array[StringName]:
		p.skills.choice = id
		p.action_target = p.sim_position + Vector2(48, 0)
		var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
		view.casts.follow(a, true, 0.016)
		var its: CastFx.Show = view.casts._shows[c.id]
		while its.done == 0:
			a.casts.step()
			view.casts.follow(a, true, 0.016)
		var ought: float = 0.0 if not shine else CastFx.LANDS_WIDE if id == Skills.MOON_CAPS else 1.0
		check(is_equal_approx(_hottest(its.root), ought), "%s, %s: it comes up %.2f hot, not %.2f" % [where, id, _hottest(its.root), ought])
		for t: Tween in view.get_tree().get_processed_tweens():
			t.custom_step(CastFx.LANDS_SEC + CastFx.ROCK_COOLS + 0.01)
		check_eq(_hottest(its.root), 0.0, "%s, %s: and is held down soon after" % [where, id])
		a.casts.clear()
		view.casts.follow(a, true, 0.016)
	if shine:
		var rock: MeshInstance3D = view.casts.solid(CastScenes.shield_mesh(), Vector3.ZERO)
		view.casts.many = 0.5
		view.casts.lands(rock)
		check(is_equal_approx(_hot(rock), 0.5), "%s: half as hot among two players' skills" % where)
		view.casts.many = 0.0
		rock.free()


## The judgement does not hide who struck it and whom, where a sheet of light is a wall (MapCam.dotted): the hole in the sword is as large as the player, and once it has
## landed half of what is behind the pillar of light shows.
func _check_seen_past(a: Arena, p: Player, view: View3D, dots: bool, where: String) -> void:
	p.skills.choice = Skills.JUDGEMENT
	p.action_target = p.sim_position + Vector2(48, 0)
	var c: ChoiceCasts.Cast = a.casts.begin(Skills.JUDGEMENT, p, 1)
	view.casts.follow(a, true, 0.016)
	var its: CastFx.Show = view.casts._shows[c.id]
	check_eq(its.blade.get_instance_shader_parameter(&"slim"), 1.0 if dots else 0.0, "%s: the sword's hole" % where)
	var before: Array[Node] = its.root.get_children()
	while its.done == 0:
		a.casts.step()
		view.casts.follow(a, true, 0.016)
	var pillars: Array[MeshInstance3D] = []
	for n: Node in its.root.get_children():
		var sheet: MeshInstance3D = n as MeshInstance3D
		if sheet != null and not before.has(n) and sheet.material_override == view.casts.shader(CastFx.BEAM) and sheet.get_instance_shader_parameter(&"kind") == CastFx.Beam.PILLAR:
			pillars.append(sheet)
	check_eq(pillars.size(), 1, "%s: a pillar of light as it lands" % where)
	for step: Array in [[0.0, 0.0], [CastFx.LANDS_SEC, 0.0], [CastFx.LANDS_SEC + 0.01, CastFx.PILLAR_CLEAR]] as Array[Array]:
		var sec: float = step[0]
		for t: Tween in view.get_tree().get_processed_tweens():
			t.custom_step(sec)
		var clear: Variant = pillars[0].get_instance_shader_parameter(&"clear")
		var ought: float = step[1]
		check_eq(clear if clear is float else 0.0, ought if dots else 0.0, "%s: how much shows through it" % where)
	a.casts.clear()
	view.casts.follow(a, true, 0.016)


static func _hottest(root: Node3D) -> float:
	var most: float = 0.0
	for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		most = maxf(most, _hot(n))
	return most


static func _hot(n: MeshInstance3D) -> float:
	var much: Variant = n.get_instance_shader_parameter(&"hot")
	return much if much is float else 0.0


## What strikes is sharp, what heals lets pluses rise (CastFx.Look): of all choice skills the rose window alone has them, as long as it heals and no longer; a
## blessing and a mist have them wherever they go; every blow's ring breaks into shards.
func _check_signs(a: Arena, p: Player, view: View3D) -> void:
	for look: int in [CastFx.Look.OLD, CastFx.Look.GREEN, -1] as Array[int]:
		CliOptions.current().test_cast_look = look
		for id: StringName in Config.CHOICE_ROWS:
			p.skills.choice = id
			p.action_target = p.sim_position + Vector2(48, 0)
			var foe: HereticSim = a.spawn_heretic(p.action_target)
			a.casts.note(p.get_instance_id(), foe)
			var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
			var most: int = 0
			var rings: Array[float] = []
			for i: int in c.lands_at(c.spots.size() - 1) + 1:
				a.casts.step()
				view.casts.follow(a, true, 0.016)
				if a.casts.list.has(c) and c.done == 0:
					most = maxi(most, _pluses(view.casts._shows[c.id].root))
			var root: Node3D = view.casts._shows[c.id].root
			for n: Node in root.find_children("*", "MeshInstance3D", true, false):
				var ring: MeshInstance3D = n
				if ring.material_override == view.casts.shader(CastFx.MARK) and ring.get_instance_shader_parameter(&"kind") == CastFx.Mark.SHOCK:
					rings.append(ring.get_instance_shader_parameter(&"points"))
			check_eq(most, 1 if id == Skills.ROSE_WINDOW and look != CastFx.Look.OLD else 0, "%s, look %d: pluses while it heals" % [id, look])
			check_eq(_pluses(root), 0, "%s, look %d: none after its last blow" % [id, look])
			if look != CastFx.Look.OLD and id != Skills.MOON_CAPS:
				var whole: int = rings.count(0.0)  # the archer's call strikes nobody
				check(rings.size() - rings.filter(func(n: float) -> bool: return n >= 8.0).size() == whole and whole == int(id == Skills.SPIRIT_HERD), "%s: its rings are in shards: %s" % [id, rings])
			elif look == CastFx.Look.OLD:
				check(rings.all(func(n: float) -> bool: return n == 0.0), "%s: as they were: %s" % [id, rings])
			a.casts.clear()
			view.casts.follow(a, true, 0.016)
			a.heretics.erase(foe)
	for kind: int in Arena.ZoneKind.values():
		var z: Arena.Zone = Arena.Zone.new()
		z.id = 77 + kind
		z.kind = kind
		z.pos = p.sim_position
		z.radius = 40.0
		a.zones.append(z)
		view.casts.follow(a, true, 0.016)
		z.pos += Vector2(16, 0)
		view.casts.follow(a, true, 0.016)
		check(view.casts._mends.size() == 1 and view.casts._mends[z.id].position.is_equal_approx(view.casts.over(z.pos, 0.2)), "zone %d: its pluses go with it" % kind)
		a.zones.erase(z)
		view.casts.follow(a, true, 0.016)
		check(view.casts._mends.is_empty(), "zone %d: and end with it" % kind)
	p.skills.choice = &""


## A session client's picture of all ten, from its mirror (NetCombat): from the word that comes of each, for one there from the start, and for one
## who comes when the first blows are long past.
func _check_mirrored(main: Main, view: View3D) -> void:
	var a: Arena = main.arenas[main.current_map]
	var p: Player = main.player
	var m: Arena = Arena.mirror(a.data)
	for id: StringName in Config.CHOICE_ROWS:
		p.action_target = p.sim_position + Vector2(48, 0)
		p.action_aim = Combat.aim_code(Vector2.RIGHT)
		p.skills.choice = id
		var struck: HereticSim = a.spawn_heretic(p.action_target)
		m.heretics.assign([struck])
		a.casts.note(p.get_instance_id(), struck)
		var word: NetProtocol.ShotEvent = ChoiceCasts.event(a.casts.begin(id, p, 1), 0, 100)
		for late: bool in [false, true]:
			var c: ChoiceCasts.Cast = ChoiceCasts.shown(word)
			c.owner_id = p.get_instance_id()
			var first: int = c.lands_at(0) + ChoiceCasts.LATE_TICKS + 1 if late else 0
			var left: bool = ChoiceCasts.begun(c, first)
			check(left == (not late or c.spots.size() > 1 and c.missed < c.spots.size() or c.cover > 0) and c.missed >= int(late), "%s: %s, %d missed" % [id, "late" if late else "in time", c.missed])
			if not left:
				continue
			for age: int in range(first, c.over_at()):
				m.casts.show_at(c, age)
				m.casts.list.assign([c])
				view.casts.follow(m, true, 0.016)
			check(view.casts._shows.has(c.id) and view.casts._shows[c.id].done == c.spots.size(), "%s: a mirror's, every blow of it was shown" % id)
			m.casts.list.clear()
			view.casts.follow(m, true, 0.016)
			check(view.casts._shows.is_empty(), "%s: over" % id)
		_check_goes_out(m, ChoiceCasts.shown(word), view)
		a.casts.clear()
		a.heretics.erase(struck)
	p.skills.choice = &""
	view.casts.follow(a, true, 0.016)


## A guest's own cast that his host never had: all of it goes out, soon. (One the host has told of is over as any.)
func _check_goes_out(m: Arena, c: ChoiceCasts.Cast, view: View3D) -> void:
	c.guess = true
	c.pace = NetCombat.OWN_PACE
	for age: int in 7:
		m.casts.show_at(c, age)
		m.casts.list.assign([c])
		view.casts.follow(m, true, 0.016)
	if c.skill == Skills.STAR_RAIN:
		c.spots.append(c.spots[0] + Vector2(0, 20))  # the host has one more
		view.casts.follow(m, true, 0.016)
		check_eq(view.casts._shows[c.id].rocks.size(), 2, "star_rain: a star more")
	var its: CastFx.Show = view.casts._shows[c.id]
	m.casts.list.clear()
	view.casts.follow(m, true, 0.016)
	check(view.casts._shows.is_empty() and not its.root.is_queued_for_deletion(), "%s: it does not vanish" % c.skill)
	for t: Tween in view.get_tree().get_processed_tweens():
		t.custom_step(Casts3D.FADE_SEC - 0.001)
	var left: float = 0.0
	for n: MeshInstance3D in its.root.find_children("*", "MeshInstance3D", true, false):
		if not n.is_queued_for_deletion():
			var there: float = n.get_instance_shader_parameter(&"there")
			var gone: float = n.get_instance_shader_parameter(&"gone")
			left = maxf(left, minf(there, 1.0 - gone))
	check(left < 0.05, "%s: but goes out (%.2f)" % [c.skill, left])
	for t: Tween in view.get_tree().get_processed_tweens():
		t.custom_step(0.01)
	check(its.root.is_queued_for_deletion(), "%s: and is gone" % c.skill)


func _check_casts(main: Main, view: View3D) -> void:
	var a: Arena = main.arenas[main.current_map]
	var p: Player = main.player
	var was: Vector2 = Vector2(view.sun.light_energy, view.env.ambient_light_energy)
	var had: int = view.casts.get_child_count()
	for id: StringName in Config.CHOICE_ROWS:
		p.action_target = p.sim_position + Vector2(48, 0)
		p.action_aim = Combat.aim_code(Vector2.RIGHT)
		p.skills.choice = id
		var struck: HereticSim = a.spawn_heretic(p.action_target) if id == Skills.STAR_RAIN else null
		if struck != null:
			a.casts.note(p.get_instance_id(), struck)
		var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
		view.casts.follow(a, true, 0.01)
		if id == Skills.BULWARK:
			c.broken.append(p.sim_position + Vector2(c.radius, 0))
		check(c.spots.size() > 0 and (c.every > 0 or view.casts.get_child_count() > had), "%s: it shows before it lands" % id)
		for i: int in c.lands_at(c.spots.size() - 1) + 2:
			a.casts.step()
			view.casts.follow(a, true, 0.016)
		check(view.casts._shows[c.id].done == c.spots.size(), "%s: every blow of it was seen" % id)
		check(view.casts._shows[c.id].seen == c.broken.size(), "%s: and what broke on it" % id)
		a.casts.clear()
		view.casts.follow(a, true, 0.016)
		check(view.casts._shows.is_empty(), "%s: over" % id)
		var full: int = view.casts.get_child_count()
		if struck != null:
			a.casts.note(p.get_instance_id(), struck)
		var cut: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
		a.casts.step()
		view.casts.follow(a, true, 0.016)
		check(view.casts.get_child_count() == full + 1 and cut.spots.size() > 0, "%s: one node holds all of it" % id)
		var its: Node3D = view.casts._shows[cut.id].root
		a.casts.clear()
		view.casts.follow(a, true, 0.016)
		check(its.is_queued_for_deletion(), "%s: gone before its time, nothing of it stays" % id)
		a.heretics.erase(struck)
	p.skills.choice = &""
	# the miner's rocks stand as long as they give cover, flash before it ends, and sink with it
	p.action_target = p.sim_position + Vector2(96, 0)
	var rocks: ChoiceCasts.Cast = a.casts.begin(Skills.UPHEAVAL, p, 1)
	var seen: Array[int] = [0, 0, 0]  # ticks they stood dark, stood lit, stood though they stop nothing
	while not a.casts.list.is_empty():
		a.casts.step()
		view.casts.follow(a, true, 0.016)
		if rocks.done == rocks.spots.size() and view.casts._shows.has(rocks.id) and not view.casts._shows[rocks.id].rocks.is_empty():
			var rim: Variant = view.casts._shows[rocks.id].rocks[0].get_instance_shader_parameter(&"rim")
			seen[2 if rocks.cover_left() == 0 else 0 if rim == null or rim == Vector3.ZERO else 1] += 1
	check(seen[0] + seen[1] == 2 * 60 and seen[1] > 14 and seen[1] < 28 and seen[2] == 0, "the rocks stand two seconds and flash at the end: %s" % [seen])
	check(view.casts._shows.is_empty(), "and nothing of them stays")
	# the forest's roots go with the foe while that slow lasts, longer than the cast's picture
	var held: HereticSim = a.spawn_heretic(p.sim_position + Vector2(40, 0))
	p.action_target = held.pos
	var wood: ChoiceCasts.Cast = a.casts.begin(Skills.NIGHT_FOREST, p, 1)
	for i: int in wood.lands_at(0) + 1:
		view.casts.follow(a, true, 0.016)
		if wood.done == 0:
			check_eq(view.casts._shows[wood.id].sown, wood.age >= Sent.TICKS, "the roots run when the seed is there (%d)" % wood.age)
		a.casts.step()
	view.casts.follow(a, true, 0.016)
	check_eq(view.casts._coils.size(), 1, "roots round the foe it met")
	a.casts.clear()
	held.pos += Vector2(16, 0)
	view.casts.follow(a, true, 0.016)
	check(view.casts._coils.size() == 1 and view.casts._coils[0].node.position.is_equal_approx(view.casts.over(held.pos)), "they walk with it")
	held.slow_ticks = 0
	view.casts.follow(a, true, 0.016)
	check(view.casts._coils.is_empty(), "and let go with the slow")
	for i: int in 2:
		view.casts._bind(held.pos, held, held.pos, 70, 1.0)
	check_eq(view.casts._coils.size(), 1, "two forests on one foe: one root round it")
	view.casts.follow(a, true, 0.016)
	check(view.casts._coils.is_empty(), "gone too")
	# a session client's mirror: the forest is up before the word that its foe is slowed
	a.casts.mirror = true
	var told: ChoiceCasts.Cast = ChoiceCasts.shown(ChoiceCasts.event(wood, 0, 100))
	a.casts.show_at(told, told.lands_at(0))
	a.casts.list.append(told)
	view.casts.follow(a, true, 0.016)
	check(told.met.has(held.get_instance_id()) and view.casts._coils.is_empty(), "a mirror's forest met it: no roots till it is slowed")
	a.slow_heretic(held, 70, 100)
	for i: int in 3:
		a.casts.show_at(told, told.age + 1)
		view.casts.follow(a, true, 0.016)
	check_eq(view.casts._coils.size(), 1, "then they go round it, once")
	a.casts.mirror = false
	a.casts.clear()
	held.slow_ticks = 0
	view.casts.follow(a, true, 0.016)
	a.heretics.erase(held)
	_check_signs(a, p, view)
	_check_in_dots(a, p, view)
	for id: StringName in [Skills.EVENING_BELL, Skills.BRIGHT_VEIN] as Array[StringName]:
		CliOptions.current().test_cast_look = CastFx.Look.OLD if id == Skills.EVENING_BELL else -1  # its flowers
		var drawn: Array[int] = []
		for low: bool in [false, true] as Array[bool]:
			View3D.low = low
			p.skills.choice = id
			var c: ChoiceCasts.Cast = a.casts.begin(id, p, 1)
			view.casts.follow(a, true, 0.01)
			for i: int in c.lands_at(c.spots.size() - 1) + 1:
				a.casts.step()
				view.casts.follow(a, true, 0.016)
			drawn.append(view.casts._shows[c.id].root.find_children("*", "MeshInstance3D", true, false).size())
			a.casts.clear()
			view.casts.follow(a, true, 0.016)
		View3D.low = false
		CliOptions.current().test_cast_look = -1
		check_eq(drawn[0] - drawn[1], 14, "%s: the cheap picture has half its flowers or stones: %s" % [id, drawn])
	for way: Array in [[Vector2(1, 0.2), RigData.Dir.EAST], [Vector2(-1, 0.2), RigData.Dir.WEST], [Vector2(0.2, -1), RigData.Dir.NORTH], [Vector2(0.2, 1), RigData.Dir.SOUTH]]:
		var dir: Vector2 = way[0]
		check_eq(Casts3D.way_of(dir), way[1], "the herd looks where it runs (%s)" % dir)
	# a skill held back shows its place, one strip for a line, and nothing once it is let go
	SkillAim.on = true
	for id: StringName in [Skills.JUDGEMENT, Skills.SPIRIT_HERD, Skills.EVENING_BELL] as Array[StringName]:
		p.skills.choice = id
		p.aim.slot = Skills.Slot.CHOICE
		view.casts.show_aim(p, a, p.sim_position + Vector2(60, 0))
		var lit: Array = view.casts._aims.filter(func(n: MeshInstance3D) -> bool: return n.visible)
		check(lit.size() == 1 and view.casts._shows.is_empty(), "%s: its place is shown (%d)" % [id, lit.size()])
		p.aim.slot = -1
		view.casts.show_aim(p, a, p.sim_position)
		check(not view.casts._aims[0].visible, "%s: and gone" % id)
	p.skills.choice = Skills.JUDGEMENT
	p.aim.slot = Skills.Slot.CHOICE
	view.casts.show_aim(p, a, p.sim_position)
	check(view.casts._aims[0].visible, "setup: held")
	view.casts.show_aim(p, Arena.new(), p.sim_position)
	check(view.casts._aims.all(func(n: MeshInstance3D) -> bool: return not n.visible), "gone to another map with the key down: nothing left of it on this one")
	p.aim.slot = Skills.Slot.SIGNATURE
	view.casts.show_aim(p, null, p.sim_position)
	check(view.casts._aims[0].visible == SkillAim.has_place(p.aim.skill(p)), "in a session too, where Main has no arena")
	p.skills.choice = Skills.STAR_RAIN
	p.aim.slot = Skills.Slot.CHOICE
	view.casts.show_aim(p, a, p.sim_position)
	check(not view.casts._aims[0].visible, "stars with nobody marked: nothing to show")
	var marked: Array[HereticSim] = []
	for i: int in 3:
		marked.append(a.spawn_heretic(p.sim_position + Vector2(20 + 12 * i, 0)))
		a.casts.note(p.get_instance_id(), marked[i])
	view.casts.show_aim(p, a, p.sim_position)
	var under: Array = view.casts._aims.filter(func(n: MeshInstance3D) -> bool: return n.visible).map(func(n: MeshInstance3D) -> Vector3: return n.position)
	check(under.size() == 3 and marked.all(func(h: HereticSim) -> bool: return under.has(view.casts.over(h.pos, 0.04))), "three marked: a light under each (%s)" % [under])
	var spot: MeshInstance3D = view.casts._aims[0]
	var small: float = Casts3D.AIM_FOE_PX * Casts3D.PX
	check_eq(spot.get_instance_shader_parameter(&"reach"), small, "a marked foe's light")
	check(spot.scale.is_equal_approx(Vector3(small * 2.1, 1.0, small * 2.1 / Ground3D.A)), "small, on a sheet that holds it (%s)" % spot.scale)
	for h: HereticSim in marked:
		a.heretics.erase(h)
	a.casts.clear()
	# a line: one strip from its first point to its last, as wide as it hits, cut where it ends
	p.skills.choice = Skills.SPIRIT_HERD
	view.casts.show_aim(p, a, p.sim_position + Vector2(60, 0))
	var herd: ChoiceCasts.Cast = a.casts.plan(Skills.SPIRIT_HERD, p, Skills.point_for(p, Skills.SPIRIT_HERD, p.sim_position + Vector2(60, 0)))
	var strip: MeshInstance3D = view.casts._aims[0]
	var mid: Vector2 = (herd.spots[0] + herd.spots[-1]) / 2.0
	check(herd.spots.size() > 1 and strip.position.is_equal_approx(view.casts.over(mid, 0.04)), "the strip lies on the middle of the line")
	check_eq(strip.get_instance_shader_parameter(&"kind"), CastFx.Mark.AIM, "its own look")
	check_eq(strip.get_instance_shader_parameter(&"mid"), strip.global_position, "drawn round there")
	check_eq(strip.get_instance_shader_parameter(&"reach"), herd.radius * Casts3D.PX, "as wide as it hits")
	check_eq(strip.get_instance_shader_parameter(&"along"), (herd.spots[-1] - herd.spots[0]) * Casts3D.PX, "from the first point to the last")
	var long: Vector2 = ((herd.spots[-1] - herd.spots[0]) * Casts3D.PX).abs() + Vector2.ONE * herd.radius * Casts3D.PX * 2.1
	check(strip.scale.is_equal_approx(Vector3(long.x, 1.0, long.y / Ground3D.A)), "its sheet holds all of it (%s)" % strip.scale)
	var cut_at: float = strip.get_instance_shader_parameter(&"cut")
	check(is_equal_approx(cut_at, (herd.reach - (mid - herd.from).dot(herd.dir)) * Casts3D.PX), "and cut where nobody is hit any more")
	p.aim.slot = -1
	SkillAim.on = false
	p.skills.choice = &""
	# the arrow rain and the rockfall: their place from the press till their own ring is there, for a session's client till the host's word of it
	for id: StringName in Casts3D.FROM_PRESS:
		var far: Vector2 = p.sim_position + Vector2(64, 0)
		p.action_skill = id
		p.action_target = far
		p.action_anim = Skills.anim(id)
		var shown: Array[bool] = []
		for tick: int in [1, Skills.impact_tick(id) - 1, Skills.impact_tick(id)]:
			p.action_tick = tick
			view.casts.show_aim(p, a, Vector2.ZERO)
			shown.append(view.casts._aims[0].visible)
		check_eq(shown, [true, true, false] as Array[bool], "%s: its place is lit from the press till it is on its way" % id)
		check(view.casts._aims[0].position.is_equal_approx(view.casts.over(far, 0.04)) and view.casts._aims.size() >= 1, "%s: there, whatever the mouse does since" % id)
		check_eq(view.casts._aims[0].get_instance_shader_parameter(&"reach"), Skills.num_f(id, "radius_px") * Casts3D.PX, "%s: as wide as it hits" % id)
		check_eq(view.casts._aims[0].get_instance_shader_parameter(&"grow"), Casts3D.FROM_PRESS_INSIDE, "%s: fainter inside than one he aims" % id)
		a.casts.mirror = true
		shown.clear()
		for tick: int in [Skills.impact_tick(id) - 1, Skills.impact_tick(id) + 5]:
			p.action_tick = tick
			view.casts.show_aim(p, a, Vector2.ZERO)
			shown.append(view.casts._aims[0].visible)
		a.add_strike(Arena.StrikeKind.ROCKS, far, 28.0, 10, 0, 0, 0)
		for left: int in 2:
			view.casts.show_aim(p, a, Vector2.ZERO)
			shown.append(view.casts._aims[0].visible)
			a.strikes.clear()  # down before he is done
		check_eq(shown, [true, true, false, false] as Array[bool], "%s: a client's stays till the host's ring is there, and does not come back" % id)
		for row: Array in [[Skills.impact_tick(id) - 1, false, "cut short, it is gone"], [Skills.impact_tick(id), true, "a client's stays when he is done before the host's word is here"]]:
			for tick: int in [1, row[0]]:
				p.action_anim = Skills.anim(id)
				p.action_skill = id
				p.action_target = far
				p.action_tick = tick
				view.casts.show_aim(p, a, Vector2.ZERO)
			p.action_anim = -1
			p.action_skill = &""
			p.action_target = Vector2.ZERO
			view.casts.show_aim(p, a, Vector2.ZERO)
			check_eq(view.casts._aims[0].visible, row[1], "%s: %s" % [id, row[2]])
		check(view.casts._aims[0].position.is_equal_approx(view.casts.over(far, 0.04)), "%s: and where it was" % id)
		view.casts._let_at -= Casts3D.FROM_PRESS_LATE + 1
		view.casts.show_aim(p, a, Vector2.ZERO)
		check(not view.casts._aims[0].visible, "%s: not for ever" % id)
		a.casts.mirror = false
	p.action_skill = &""
	var key: InputEventAction = InputEventAction.new()
	key.action = &"skill_3"
	key.pressed = true
	var shown: bool = main.hud.choice.visible
	var chose: StringName = p.skills.choice
	for there: bool in [true, false]:
		main.hud.choice.visible = there
		p._keys_taken = -1
		main._collection_input(key)
		check_eq(p._keys_taken, Engine.get_physics_frames() if there else -1, "key 3 is the panel's alone where there is one, else the slot says why not (%s)" % there)
	p.skills.choice = chose
	main.hud.choice.visible = shown
	view._darken(0.3)
	check(is_equal_approx(view.sun.light_energy, was.x * 0.7), "the light goes down")
	view._darken(0.0)
	check(Vector2(view.sun.light_energy, view.env.ambient_light_energy).is_equal_approx(was), "and comes back as it was")


## The game running, the key itself down (SkillAim): one light on the ground, where the skill would come down.
func _check_key_aim(main: Main, view: View3D) -> void:
	var p: Player = main.player
	var was: Array = [p.local_input, p.test_aim, p.skills.choice, p.controls]
	SkillAim.on = true
	p.skills.choice = Skills.JUDGEMENT
	p.local_input = true
	p.controls = true
	p.test_aim = Vector2(50, 10)
	Input.action_press(&"skill_3")
	for i: int in 3:
		await tree.physics_frame
	await await_frames(2)
	var on_ground: Array[MeshInstance3D] = view.casts._aims.filter(func(n: MeshInstance3D) -> bool: return n.visible)
	check(on_ground.size() == 1 and on_ground[0].position.is_equal_approx(view.casts.over(Skills.point_for(p, Skills.JUDGEMENT, p.mouse_world()), 0.04)),
		"key 3 down in the running game: one light, where it would come down (%d)" % on_ground.size())
	check_eq(on_ground[0].get_instance_shader_parameter(&"grow"), 1.0, "with all its light, whatever he pressed before")
	p.aim.slot = -1  # nothing is cast here
	Input.action_release(&"skill_3")
	await tree.physics_frame
	SkillAim.on = false
	p.local_input = was[0]
	p.test_aim = was[1]
	p.skills.choice = was[2]
	p.controls = was[3]


func _check_glints(main: Main, view: View3D) -> void:
	var feet: Vector2 = main.player.position
	check_eq(view.glints.lit(), 0, "no hit, no light")
	for i: int in Glints3D.MOST + 3:
		view.glints.flash(feet, 12.0, Color.WHITE, 1.0)
	view.glints.follow(0.01)
	check_eq(view.glints.lit(), Glints3D.MOST, "many hits: no more lamps than there are")
	view.glints.glimmer(feet, 12.0, Color.RED, 0.2, 5.0)
	check(not view.glints._lamps.any(func(l: OmniLight3D) -> bool: return l.light_color == Color.RED), "a light that breaks on a wall takes none of them")
	view.glints.follow(Glints3D.SEC)
	check_eq(view.glints.lit(), 0, "and out again")
	for i: int in 3:
		view.glints.glimmer(feet, 12.0, Color.RED, 0.2, 5.0)
	view.glints.follow(0.01)
	check_eq(view.glints.lit(), 1, "of those one at a time")
	for i: int in Glints3D.MOST:
		view.glints.flash(feet, 12.0, Color.WHITE, 1.0)
	check(not view.glints._lamps.any(func(l: OmniLight3D) -> bool: return l.light_color == Color.RED), "whose lamp a hit takes")
	view.glints.follow(0.01)
	view.glints.follow(Glints3D.SEC)
	var n: int = view.debris.get_child_count()
	var me: Array[Player] = [main.player]
	view.debris.dashes(me)
	check_eq(view.debris.get_child_count(), n, "who walks leaves no dust")
	var still: int = main.player.vitals.dash_ticks
	main.player.vitals.dash_ticks = 5
	view.debris.dashes(me)
	view.debris.dashes(me)
	check_eq(view.debris.get_child_count(), n + 1, "a dash does, not twice at one place")
	check_eq((view.debris.get_child(-1) as GPUParticles3D).amount, Debris3D.DASH_DUST, "as much as it has")
	var worn: ItemStack = main.player.inventory.armor
	main.player.inventory.armor = ItemStack.new(&"armor_rare", 1, ItemDB.Grade.NONE, Gear.max_durability(&"armor_rare"))
	view.debris._dashed.clear()
	view.debris.dashes(me)
	check_eq([view.debris.get_child_count(), (view.debris.get_child(-1) as GPUParticles3D).amount], [n + 2, Debris3D.DASH_DUST / 2], "in the armour that makes it lighter: half")
	main.player.inventory.armor = worn
	n += 1
	main.player.vitals.dash_ticks = still
	n += 1
	view.debris.mend(feet, Debris3D.MEND_LEAST - 1)
	check_eq(view.debris.get_child_count(), n, "the altar's slow mending: a number only")
	view.debris.mend(feet, 30)
	check_eq(view.debris.get_child_count(), n + 1, "a drink: motes")
	check_eq(view.glints.lit(), 0, "its light comes with the next frame")
	view.glints.follow(Glints3D.SEC)
	check_eq(view.glints.lit(), 1, "and stays longer than a hit's")
	view.glints.follow(1.0)
	Glints3D.splash(view.world, feet, Potions.Effect.POISON)
	Glints3D.burst(view.world, feet, Arena.BurstKind.SWEEP, 26.0)
	view.glints.follow(0.01)
	check_eq(view.glints.lit(), int(Feel.shown(view.world)), "a potion breaks with a light, a plain swing has none")
	for row: Array in [[Arena.BurstKind.SLAM, "ground_slam", &"sword"], [Arena.BurstKind.HOLY, "holy_burst", &"holy_light"]]:
		var skill: StringName = StringName(str(row[1]))
		var item: StringName = row[2]
		var kind: int = row[0]
		var small: float = Glints3D.share(kind, ThirdHit.num(item, "show_px"), true)
		check_eq(Glints3D.share(kind, Skills.num_f(skill, "radius_px"), false), 1.0, "%s lights as before" % skill)
		check(small > 0.0 and small <= Glints3D.BLOW_MOST, "the %s's third blow, with its picture, less (%s)" % [item, small])
		check(small < Glints3D.share(kind, Skills.num_f(skill, "radius_px"), false) / 2.0, "less than half of it")
	check(is_equal_approx(Glints3D.share(Arena.BurstKind.SLAM, 14.0, true), 0.35), "by how wide it is")
	check_eq(Glints3D.share(Arena.BurstKind.CAPTURE, 16.0, false), 1.0, "one with no strip of its own: as it is")
	view.glints.follow(1.0)
	var cv: CombatView = main._combat_view_of(main.current_map)
	if check(cv != null and Feel.shown(cv.entities), "setup: the map's fights are shown"):
		var lights: PackedFloat32Array = []
		for blow: bool in [false, true]:
			var at: int = view.glints._place()
			var b: Arena.Burst = cv.arena.add_burst(Arena.BurstKind.HOLY, feet, 24.0)
			b.blow = blow
			cv.sync([] as Array[Player])
			lights.append(view.glints._most[at])
			cv.arena.bursts.erase(b)
		cv.sync([] as Array[Player])
		check(lights[0] > 0.0 and is_equal_approx(lights[1], lights[0] * Glints3D.BLOW_MOST), "a basic blow's burst lights the ground less (%s)" % lights)
	view.glints.follow(1.0)
	if Feel._live != null:
		check(Feel._live.glow == Callable(view.glints, &"flash") and Feel._live.healed.is_valid(), "the sparks tell the 3D view")


## Whoever stands behind a boss that is see-through for it is drawn before it, in the order they stand in, but not through a pillar.
func _check_before_boss(main: Main, view: View3D, map: int) -> void:
	var fight: BossFight = main.arenas[map].boss
	var b: Vector2 = fight.sim.home
	var d: WorldData = view.world.data
	var a_px: float = Ground3D.PX / cos(MapCam.now.angle)
	var near: float = Cards3D.before_boss(b - Vector2(0, 10), b, d) - 10.0 * a_px  # over the boss's own depth
	var far: float = Cards3D.before_boss(b - Vector2(6, 40), b, d) - 40.0 * a_px
	check(near > far and far > 0.0, "map %d: both before the boss, the nearer one before the other (%.3f, %.3f)" % [map, near, far])
	check(Cards3D.before_boss(b - Vector2(0, Cards3D.SHEER_REACH.y), b, d) > Cards3D.SHEER_REACH.y * a_px, "as far as it hides anybody")
	for off: Vector2 in [Vector2(0, 0), Vector2(0, 6), Vector2(60, -20), Vector2(0, -90)] as Array[Vector2]:
		check_eq(Cards3D.before_boss(b + off, b, d), 0.0, "map %d: %s of it he is where he stands" % [map, off])
	var pillar: Vector2i = Vector2i(((b - Vector2(0, 24)) / Config.TILE).floor())
	d.blockers[pillar] = true
	check_eq(Cards3D.before_boss(b - Vector2(0, 44), b, d), 0.0, "not through a pillar between")
	d.blockers.erase(pillar)
	# in the picture
	var p: Player = main.player
	var was: Vector2 = p.sim_position
	p.teleport(b - Vector2(0, 24))
	await await_frames(24)
	var boss: Cards3D.Card = null
	for c: Cards3D.Card in view.cards._alive:
		if c.node is BossView:
			boss = c
	if check(boss != null, "map %d: the boss has its card" % map):
		check(boss.there < 0.5 and _card_of(view, p).fore > 0.3 and boss.fore == 0.0, "map %d: behind it he is drawn before it, seen through (%.2f, %.2f)" % [map, boss.there, _card_of(view, p).fore])
	p.teleport(b + Vector2(0, 40))
	await await_frames(24)
	if boss != null:
		check(boss.there == 1.0 and _card_of(view, p).fore == 0.0, "map %d: south of it nothing is moved" % map)
		var it: BossView = boss.node
		var asleep: bool = it.exposed
		it.exposed = true
		view._process(0.0)
		var told: bool = it.shadow.visible
		it.exposed = false
		view._process(0.0)
		check(told and not it.shadow.visible, "map %d: its flat shadow shows only while it is exposed" % map)
		it.exposed = asleep
	p.teleport(was)
	await await_frames(2)


## A boss's end is shown once, to those who saw it stand: not for one already dead when the map or its fight came.
func _check_fall(main: Main, view: View3D, map: int) -> void:
	var fight: BossFight = main.arenas[map].boss
	check(view.fall._fight == fight and fight == view.world.data.boss_fight, "the view watches the map's own fight")  # a session's is not in Main.arenas
	var hp: int = fight.sim.hp
	var state: int = fight.sim.state
	var fall: Fall3D = Fall3D.new()
	view.add_child(fall)
	fall.setup(view.rite)
	fall.follow(null)
	fall.follow(fight)
	fight.sim.state = BossSim.State.DEAD
	fall.follow(fight)
	fall.follow(fight)
	check_eq(fall.falls, 1, "a boss's end shows once")
	var late: Fall3D = Fall3D.new()
	view.add_child(late)
	late.setup(view.rite)
	late.follow(fight)
	late.follow(fight)
	check_eq(late.falls, 0, "one long dead shows nothing")
	fight.sim.state = state
	fight.sim.hp = hp
	var p: Player = main.player
	check(not fall.watch([p], p) and fall.wakes == 0, "one who stands wakes to nothing")
	p.vitals.life = Vitals.Life.DEAD
	fall.watch([p], p)
	p.vitals.life = Vitals.Life.ALIVE
	check(late.watch([p], p) and late.wakes == 1, "one who died wakes in gold, on another map too")
	check(not late.watch([p], p) and late.wakes == 1, "once")
	p.vitals.life = Vitals.Life.DOWN
	late.watch([p], p)
	p.vitals.life = Vitals.Life.ALIVE
	check(not late.watch([p], p) and late.wakes == 2, "helped up: gold, and the picture stays")
	Fall3D._lain[p.get_instance_id()] = -Time.get_ticks_msec()
	p.visible = false
	late.watch([p], null)
	p.visible = true
	check_eq(late.wakes, 2, "a friend on another map wakes there")
	var far: NetMember = NetMember.new()  # a host's friend whose body lies in a map that is not shown
	far.player = Player.new()
	main.net.members[7] = far
	check(view._everyone() == ([far.player] as Array[Player]), "a session's players are watched whatever map they are on")
	main.net.members.erase(7)
	check(view._everyone().has(p), "without one, those of this map")
	far.player.free()
	Fall3D._lain[p.get_instance_id()] = -(Time.get_ticks_msec() - Fall3D.LATE_MSEC - 50)
	late.watch([p], p)
	check_eq(late.wakes, 2, "not when it was out of sight")
	fall.free()
	late.free()


## Walls over the edge of a bank: none hangs in the air, none is sunk, and none is open to its neighbour (they stood at the height of their middle).
func _check_bank_walls(world: GameWorld, view: View3D) -> void:
	var hill: Ground3D = Ground3D.new()
	var hm: PackedFloat32Array = PackedFloat32Array()
	var c: Vector2i = Vector2i(main_cell(view)) + Vector2i(6, 0)
	for j: int in 21:
		for i: int in 21:
			hm.append(18.0 if i <= 10 else 0.0)
	hill.set_heights(hm, 21, 21, 4.0, Vector2(80, 80), Vector2((c - Vector2i(2, 2)) * Config.TILE) + Vector2(-4, 0))  # the edge runs through the tile's west side
	var flat: Ground3D = view.walls.ground
	view.walls.ground = hill
	for x: int in 3:
		world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x + x - 1] = Walls.KIND_STONE
	var w: Walls3D = view.walls
	var tops: Array[float] = []
	for x: int in 3:
		w._pos.clear()
		w._nrm.clear()
		w._uv.clear()
		w._uv2.clear()
		w._col.clear()
		w._wall(c + Vector2i(x - 1, 0))
		var foot: Rect2 = Walls3D.foot_of(world.data, c + Vector2i(x - 1, 0))
		var lie: Vector2 = Walls3D.stands(hill, foot)
		var low: float = INF
		var high: float = -INF
		var east: float = INF
		for i: int in w._pos.size():
			low = minf(low, w._pos[i].y)
			high = maxf(high, w._pos[i].y)
			if w._nrm[i] == Vector3.RIGHT and is_equal_approx(w._pos[i].x, foot.end.x * Ground3D.PX):
				east = minf(east, w._pos[i].y)
		check(low <= lie.x + 0.001 and absf(high - lie.y - Walls3D.HEIGHT * Ground3D.PX) < 0.001, "wall %d: from the lowest ground (%.2f <= %.2f) to its height over the highest" % [x, low, lie.x])
		if x > 0 and tops[-1] > high + 0.1:
			check(_east_low <= high + 0.001, "its higher neighbour's side is closed down to it (%.2f, %.2f)" % [_east_low, high])
		_east_low = east
		tops.append(high)
	check(tops[0] > tops[2] + 1.0, "setup: over the edge of a bank (%s)" % [tops])
	for x: int in 3:
		world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x + x - 1] = Walls.KIND_NONE
	# the ground falls away behind it: its whole face still picks the tile it hangs over, its top its own, and an open door reaches the ground
	hm.clear()
	for j: int in 21:
		for i: int in 21:
			hm.append(0.0 if j <= 12 else 18.0)
	hill.set_heights(hm, 21, 21, 4.0, Vector2(80, 80), Vector2((c - Vector2i(2, 2)) * Config.TILE) + Vector2(0, 0))
	view.ground = hill
	world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x] = Walls.KIND_STONE
	var foot: Rect2 = Walls3D.foot_of(world.data, c)
	var lie: Vector2 = Walls3D.stands(hill, foot)
	check(lie.y - lie.x > 1.0, "setup: a bank (%s)" % lie)
	var off: PackedStringArray = []
	for up: int in range(1, int(Walls3D.HEIGHT)):
		var stone: Vector3 = Vector3(foot.get_center().x * Ground3D.PX, lie.y + up * Ground3D.PX, foot.end.y / Ground3D.A * Ground3D.PX)
		var got: Vector2i = Aim.feet_cell(view.ground_under(view.cam.unproject_position(stone)))
		if got != c + Vector2i.DOWN and got != c:
			off.append("%d: %s" % [up, got])
	check(off.is_empty(), "nothing on its face picks what lies behind it (%s)" % ", ".join(off))
	# stepping off a bank does not throw the picture: the camera goes down after him
	var was: Vector2 = view.main.player.sim_position
	var most: float = 0.0
	view._high = 18.0 * Ground3D.PX
	view.ground = flat
	for i: int in 60:
		var before: float = view.cam.position.y
		view._follow(1.0 / 60.0)
		if i > 0:  # the first is from where this test had put it
			most = maxf(most, before - view.cam.position.y)
	check(most < 4.0 * Ground3D.PX and absf(view._high - flat.height(was)) < 0.02, "the camera eases to a new height (%.2f px at most, %.2f left)" % [most / Ground3D.PX, view._high - flat.height(was)])
	world.data.layers[WorldData.Layer.WALL][c.y * world.data.size.x + c.x] = Walls.KIND_NONE
	check_eq(Walls3D.foot_to_be(world.data, c), foot, "the ghost knows where it will stand")
	view.walls.ground = flat


var _east_low: float = INF


static func main_cell(view: View3D) -> Vector2i:
	return Vector2i(view.main.player.position / Config.TILE)


## Water drips on bare floor outside the boss's room, the same tiles each time; what is put on a spot stops it, and it comes back.
func _check_drips(main: Main, view: View3D, map: int) -> void:
	var d: WorldData = view.world.data
	var room: Rect2i = main.arenas[map].boss.room.room
	var spots: Array[Vector2i] = view.drips.spots
	var bad: int = 0
	for c: Vector2i in spots:
		bad += 0 if Drips3D.dry(d, c) and not room.has_point(c) else 1
	check(spots.size() > 5 and bad == 0 and room.has_area(), "map %d: %d drips, all on bare floor outside the boss's room (%d not)" % [map, spots.size(), bad])
	check(Drips3D.spots_of(d, room) == spots, "always the same ones")
	check_eq(view._floor_mat.get_shader_parameter(&"veins"), 1.0 if map == Config.MAP_DUNGEON2 else 0.0, "only the second dungeon's violet lines live")
	var i: int = -1
	for k: int in spots.size():
		if i < 0 and view.drips.shown(k):
			i = k
	var c: Vector2i = spots[i]
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH))
	for k: int in spots.size():
		view.drips.follow()
	check(not view.drips.shown(i), "a torch stands on one: it stops")
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, 0))
	for k: int in spots.size():
		view.drips.follow()
	check(view.drips.shown(i), "and falls again once it is gone")
	# a torch on the floor right under a wall's face shines from its flame, as one in the open does
	var under: Vector2i = Vector2i(-1, -1)
	for y: int in range(1, d.size.y):
		for x: int in d.size.x:
			if under.x < 0 and Walls.is_face(d, Vector2i(x, y - 1)) and Movement.can_stand(d, Arena.spawn_feet(Vector2i(x, y))) \
					and d.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_NONE:
				under = Vector2i(x, y)
	# a lantern before a wall somebody built shines on it, not from within it
	var open: Vector2i = c
	d.layers[WorldData.Layer.WALL][(open.y - 2) * d.size.x + open.x] = Walls.KIND_STONE
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, open, WorldData.PLACEABLE_LANTERN))
	await await_frames(2)
	var by_wall: OmniLight3D = view._lamps[view.world.fixtures.light_nodes[open].get_instance_id()]
	check(by_wall.position.z * Ground3D.A / Ground3D.PX > open.y * Config.TILE + 1.0, "a lantern right before a built wall hangs before its face")
	view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, open, 0))
	d.layers[WorldData.Layer.WALL][(open.y - 2) * d.size.x + open.x] = Walls.KIND_NONE
	var high: Array[float] = []
	for at: Array in [[under, WorldData.PLACEABLE_TORCH], [c, WorldData.PLACEABLE_TORCH], [under, WorldData.PLACEABLE_LANTERN]]:
		var t: Vector2i = at[0]
		var what: int = at[1]
		view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, t, what))
		await await_frames(2)
		var lamp: OmniLight3D = view._lamps[view.world.fixtures.light_nodes[t].get_instance_id()]
		high.append(lamp.position.y)
		check(absf(lamp.position.z - view.ground.at(Vector2(t.x, t.y + 1) * Config.TILE).z) < 1.0, "%s: by its own foot" % [at])
		view.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, t, 0))
	check(absf(high[0] - high[1]) < 0.05 and absf(high[2] - high[1]) < 0.05, "a floor torch and a lantern under a wall (%s) are as high as one in the open (%s)" % [under, high])


## R112: a new map comes down on steps of its own, quickly where it is far too much, and keeps its glow and its blur as long as it can.
func _check_new_steps(view: View3D, win: Window) -> void:
	const DUE: float = 1000.0 / 60.0
	const LAST_WHOLE: int = View3D.NEW_BARE - 1
	check_eq(View3D.scales(), View3D.EASE_SCALES, "an old map keeps its steps")
	for i: int in range(1, View3D.NEW_SCALES.size()):
		check(View3D.NEW_SCALES[i] <= View3D.NEW_SCALES[i - 1], "no step of a new map is larger than the one before")
	var was: MapCam = MapCam.now
	MapCam.use(MapCam.LAND)
	View3D._take_steps()
	check(View3D.eased == 0 and View3D.scales() == View3D.NEW_SCALES, "a new one begins on its own")
	check_eq(View3D.step_for(0, 42.0, DUE), LAST_WHOLE, "the Surface's full screen in the village's night: at once to the last step with the whole look")
	check_eq(View3D.step_for(0, 30.0, DUE), 2, "in a wide dungeon: the third")
	check_eq(View3D.step_for(LAST_WHOLE, 40.0, DUE), LAST_WHOLE + 1, "from there one at a time")
	check_eq(View3D.step_for(View3D.NEW_SCALES.size() - 1, 40.0, DUE), View3D.NEW_SCALES.size() - 1, "and no further than the last")
	check_eq(View3D.eased_to(LAST_WHOLE, 33.4, 32.0, DUE), LAST_WHOLE + 1, "nor by two")
	view._set_low()
	view._ease_begin()
	for i: int in View3D.EASE_SKIP + View3D.NEW_FRAMES * View3D.NEW_TIMES:
		view._ease_frame(45.0, 42.0, DUE)
	check(View3D.eased == LAST_WHOLE and is_equal_approx(win.scaling_3d_scale, View3D.NEW_SCALES[LAST_WHOLE]), "after %d frames (%d)" % [View3D.NEW_FRAMES * View3D.NEW_TIMES, View3D.eased])
	check(view.env.glow_enabled and not View3D.bare(), "with its glow and its blur")
	for i: int in 1200:
		view._ease_frame(16.65, 14.5, DUE)
	check_eq(View3D.eased, LAST_WHOLE, "and stays there once it keeps up")
	View3D.eased = 0
	view._ease_begin()
	for i: int in View3D.EASE_SKIP + View3D.EASE_FRAMES * View3D.EASE_TIMES:
		view._ease_frame(33.3, 23.5, DUE)
	check_eq(View3D.eased, 2, "every other frame missed, the card not a frame and a half: at once to the step that will do, too")
	View3D.eased = 0
	view._ease_begin()
	for i: int in 1200:
		view._ease_frame(700.0 if i < 3 or i % 20 == 7 else 16.65, 200.0 if i % 20 == 7 else 9.0, DUE)
	check_eq(View3D.eased, 0, "hitches do not bring it down")
	for step: int in range(View3D.NEW_BARE, View3D.NEW_SCALES.size()):
		View3D.eased = step
		view._set_low()
		check(View3D.bare() and view.env.glow_enabled == (step < View3D.NEW_SCALES.size() - 1), "step %d: without the blur, and the last without the glow" % step)
	View3D.eased = LAST_WHOLE
	View3D._eased_on[MapCam.LAND] = LAST_WHOLE
	MapCam.use(MapCam.CAVE)
	View3D._take_steps()
	check_eq(View3D.eased, LAST_WHOLE - 1, "another new map is tried a step higher")
	View3D._eased_on[MapCam.CAVE] = LAST_WHOLE - 1
	MapCam.use(MapCam.LAND)
	View3D._take_steps()
	check_eq(View3D.eased, LAST_WHOLE, "and each keeps its own")
	MapCam.use(was)
	View3D._take_steps()
	check(View3D.eased == 0 and View3D.scales() == View3D.EASE_SCALES, "an old map after it begins anew")
	View3D._eased_on.clear()
	view._set_low()
	view._ease_begin()
	view._say_waiting(View3D.WAIT_SEC * 0.6)
	check(view._wait_label == null, "a short dark needs no word")
	view._say_waiting(View3D.WAIT_SEC * 0.6)
	check(view._wait_label != null and view._wait_label.get_parent() == view._curtain, "a longer one says what it waits for")
	view._wait_label.queue_free()
	view._wait_label = null
	view._waited = 0.0


## The local player went a round with the village's dance: one more light and motes as they rest, once for each round.
func _check_danced(view: View3D) -> void:
	var middle: Vector2 = view.world.data.altar_center_px()
	var rest: int = Feast.TURNS_FROM + Feast.TURN_TICKS + Feast.round_ticks()
	view.feast.follow(true, rest, middle, 0.016)
	var kids: int = view.rite.get_child_count()
	view.feast.follow(true, rest + 1, middle, 0.016, 1)
	check_eq(view.rite.get_child_count(), kids + 2, "a round danced: a light and its motes")
	view.feast.follow(true, rest + 2, middle, 0.016, 1)
	check_eq(view.rite.get_child_count(), kids + 2, "once")
	view.feast.follow(false, rest + 3, middle, 0.016)
	view.feast.follow(true, rest + 4, middle, 0.016, 0)
	check(view.feast._rounds == 0, "the next evening from the start")
	view.main.along.rounds = 1
	view._follow(0.016)
	check_eq(view.feast._rounds, 1, "the game's own frame tells it of the rounds")
	view.main.along.rounds = 0
