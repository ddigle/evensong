extends "res://tests/base_test.gd"
## View only: a thrown potion that broke, and a bloated one that burst, in whole dots in the turned look (Splash3D, Burst3D), on the upper picture in every other
## (CombatView).

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")


func run() -> Array[String]:
	check_eq(Vector2i(ShotArt.sheet("smash").get_size()), Vector2i(Splash3D.COLUMNS, 3) * int(Splash3D.CELL * MapCam.DOTS_PX), "a row for each effect, by fine_splash.gdshader's cells")
	check_eq(Splash3D.cell_of(Potions.effect_of(&"potion_healing"), 0), 0, "the first: healing, as it breaks")
	check_eq(Splash3D.cell_of(2, Config.SPLASH_SHOW_TICKS - 1), Splash3D.COLUMNS * 3 - 1, "the last: the poison's last")
	check_eq(Splash3D.cell_of(1, Config.SPLASH_SHOW_TICKS * 9), Splash3D.COLUMNS * 2 - 1, "never the next one's")
	var data: WorldData = C.open_world(Vector2i(40, 30))
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.MA] as Array[MapCam]:
		MapCam.use(look)
		var a: Arena = K.kind_arena(data)
		var root: Node2D = add_node(Node2D.new()) as Node2D
		var entities: Node2D = Node2D.new()
		root.add_child(entities)
		var view: CombatView = CombatView.new()
		root.add_child(view)
		view.setup(a, entities)
		for i: int in Splash3D.MOST + 1:
			var s: Arena.Splash = Arena.Splash.new()
			s.id = i + 1
			s.item = &"potion_healing"
			s.pos = C.feet(Vector2i(4 + i, 15))
			s.age = i
			a.splashes.append(s)
		view.sync([], true)
		var flat: Sprite2D = view.splashes[1].get_node(^"Sprite") as Sprite2D
		check(flat.visible != look.dotted, "on the upper picture, but not where the picture is of whole dots")
		MapCam.use(MapCam.OLD if look.dotted else MapCam.MA)
		view.sync([], true)
		check(flat.visible == look.dotted, "one that broke while the looks changed is not seen twice")
		MapCam.use(look)
		view.sync([], true)
		var ground: Ground3D = Ground3D.new()
		ground.decks = [Rect2(a.splashes[3].pos - Vector2(40, 40), Vector2(80, 80))]
		var fine: Splash3D = add_node(Splash3D.new()) as Splash3D
		fine.follow(a, ground)
		check_eq(fine.broken.size(), Splash3D.MOST if look.dotted else 0, "there it is this one's, so many at most")
		check(fine.visible == look.dotted, "else nothing of it is drawn")
		if look.dotted:
			var foot: Vector3 = fine.broken[2].origin - Vector3(0.0, Splash3D.FOOT / cos(look.angle) * Ground3D.PX, 0.0)
			check(foot.is_equal_approx(ground.at(a.splashes[2].pos)), "it stands on the ground where it broke (%s)" % foot)
			check(fine.lies.size() == Splash3D.MOST and is_equal_approx(fine.lies[3], ground.height(a.splashes[3].pos)) and fine.lies[3] > fine.lies[9],
				"its shader knows how high that is: what is seen below it lies on that, not under it")
			check_eq(fine.cells[9], Splash3D.cell_of(0, 9), "at its age")
			a.splashes.clear()
			fine.follow(a, ground)
			check(not fine.visible and fine.broken.is_empty(), "over, it is gone")
			fine.follow(null, ground)
			check(not fine.visible, "and where no fight is there is none")
		fine.get_parent().remove_child(fine)
		fine.free()
		_check_wall(a, ground, look)
		_check_sack(a, view, ground, look)
		root.get_parent().remove_child(root)
		root.free()
	MapCam.use(MapCam.OLD)
	return failures


## What runs out of him lies on the ground, under a warning that is there; his sack and his flesh fly before it as they did. A friend's screen has the same.
func _check_spilt(sack: Burst3D, a: Arena, ground: Ground3D) -> void:
	var stands: ShaderMaterial = sack.multimesh.mesh.surface_get_material(0)
	var lies: ShaderMaterial = stands.next_pass
	if not check(lies != null and lies.shader.resource_path.ends_with("fine_spilt.gdshader"), "his liquid is drawn by itself"):
		return
	check_eq([stands.get_shader_parameter(&"spills"), lies.get_shader_parameter(&"fine"), lies.get_shader_parameter(&"reach")], [1.0, stands.get_shader_parameter(&"fine"), stands.get_shader_parameter(&"reach")], "of the same picture, and no dot twice")
	var code: String = FileAccess.get_file_as_string("res://view3d/fine_arrow.gdshaderinc")
	var near: float = code.get_slice("#elif defined(SPILT)\n\tfloat nearer = ", 1).get_slice(";", 0).to_float()
	check_has(code, "#ifdef SPILT\n\tif (c.g <= c.r) {", "the one draws the green")
	check_has(code, "#elif defined(SPLASHES)\n\tif (spills > 0.5 && c.g > c.r) {", "and the other the rest")
	check_has(code, "#ifdef SPILT\n\tnearer += under_it / look_sine;", "as deep as the ground all over")
	check_has(FileAccess.get_file_as_string("res://view3d/deep/warn.gdshaderinc"), "0.26", "setup: so near a sign is drawn")
	check(near > 0.0 and near < 0.26, "and this is under it (%.2f)" % near)
	var img: Image = ShotArt.sheet("sack").get_image()
	if img.is_compressed():
		img.decompress()
	var green: PackedInt32Array = []
	var rest: PackedInt32Array = []
	green.resize(Burst3D.COLUMNS)
	rest.resize(Burst3D.COLUMNS)
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.1:
				var of: PackedInt32Array = green if c.g > c.r else rest
				of[x * Burst3D.COLUMNS / img.get_width()] += 1
	check(green[2] > 3000 and rest[2] > 1000 and rest[0] > 1000, "the sheet has both (%s, %s)" % [green, rest])
	var guest: Arena.Burst = a.add_burst(Arena.BurstKind.BODY_BURST, C.feet(Vector2i(20, 15)), 32.0)
	guest.id = -41
	sack.follow(a, ground)
	check_eq(sack.multimesh.visible_instance_count, 3, "one that a guest's own screen foretells is drawn with the others, and so by the same two")
	a.bursts.erase(guest)
	sack.follow(a, ground)


func _check_sack(a: Arena, view: CombatView, ground: Ground3D, look: MapCam) -> void:
	for kind: int in Burst3D.OF:
		for row: Array in Burst3D.OF[kind]:
			var sheet: String = row[0]
			var cell: float = row[1]
			var foot: float = row[2]
			var radius: float = row[3]
			radius = 0.0 if is_nan(radius) else radius
			var where: Burst3D.Where = row[4] if row.size() > 4 else Burst3D.Where.MIDDLE
			var rows: int = Burst3D.SHAPES if where == Burst3D.Where.RIM or where == Burst3D.Where.FRONT else 1
			rows = {"flare": 2, "blaze": 3, "crumble": 2 * Debris3D.STONES.size() - 1}.get(sheet, rows)  # struck and spent; the flames' heights
			check_eq(Vector2i(ShotArt.sheet(sheet).get_size()), Vector2i(Burst3D.COLUMNS, rows) * int(cell * MapCam.DOTS_PX), "%s: by the same cells" % sheet)
			check(where == Burst3D.Where.SHORE or foot + radius * sin(MapCam.MA.angle) < cell / 2.0 and radius < cell / 2.0, "%s: its circle has room" % sheet)
	a.bursts.clear()
	for kind: int in [Arena.BurstKind.BODY_BURST, Arena.BurstKind.BODY_BURST, Arena.BurstKind.CRUSH] as Array[int]:
		var strip: StringName = SkillVfx.BURSTS[kind][0]
		a.add_burst(kind, C.feet(Vector2i(8 + 6 * a.bursts.size(), 15)), SkillVfx.drawn_radius(strip))
	a.bursts[1].age = Config.SKILL_BURST_TICKS - 1
	view.sync([], true)
	for b: Arena.Burst in a.bursts:
		var flat: Sprite2D = view.bursts[b.id].get_node(^"Sprite") as Sprite2D
		check(flat.visible == (not look.dotted or b.kind != Arena.BurstKind.BODY_BURST), "the old strip, but not where it is drawn anew (%d)" % b.kind)
		if b.kind == Arena.BurstKind.BODY_BURST:
			check(view.burst_grounds.has(b.id) and (view.burst_grounds[b.id].get_node(^"Sprite") as Sprite2D).visible != look.dotted, "and its ring on the ground (OurRings3D)")
	var sack: Burst3D = add_node(Burst3D.new(Arena.BurstKind.BODY_BURST)) as Burst3D
	var stands: float = Burst3D.OF[sack.kind][0][2]
	sack.follow(a, ground)
	check_eq(sack.cells, PackedInt32Array([0, Burst3D.COLUMNS - 1]) if look.dotted else PackedInt32Array(), "both of them at their age, the other blow not")
	if look.dotted:
		check((sack.broken[0].origin - Vector3(0.0, stands / cos(look.angle) * Ground3D.PX, 0.0)).is_equal_approx(ground.at(a.bursts[0].pos)), "where he stood")
		check(sack.turned[0] != sack.turned[1], "one after the other is seen the other way round")
		_check_spilt(sack, a, ground)
	var dug: Burst3D = add_node(Burst3D.new(Arena.BurstKind.ROOT_DUG)) as Burst3D
	a.add_burst(Arena.BurstKind.ROOT_DUG, C.feet(Vector2i(30, 15)), float(Config.TILE))
	view.sync([], true)
	dug.follow(a, ground)
	check_eq(dug.cells, PackedInt32Array([0]) if look.dotted else PackedInt32Array(), "the ground that breaks open, and no other burst")
	check((view.bursts[a.bursts[-1].id].get_node(^"Sprite") as Sprite2D).visible != look.dotted, "its strip elsewhere")
	a.bursts.pop_back()
	a.boss = BossFight.new()  # a root the saint calls breaks the same ground open
	for age: int in [0, Config.SKILL_BURST_TICKS - 1, Config.SKILL_BURST_TICKS]:
		var f: BossFight.Flash = BossFight.Flash.new()
		f.what = &"rise"
		f.age = age
		f.pos = C.feet(Vector2i(30 + age, 16))
		a.boss.flashes.append(f)
	var slam: BossFight.Flash = BossFight.Flash.new()
	slam.what = &"slam"
	a.boss.flashes.append(slam)
	dug.follow(a, ground)
	check_eq(dug.cells, PackedInt32Array([0, Burst3D.COLUMNS - 1]) if look.dotted else PackedInt32Array(), "a called root's, as long as any other, and no other blow's")
	check((SaintView.rise_sprite(a.boss.flashes[0]) == null) == look.dotted, "the large roots round it are of the other looks")
	check(SaintView.below(a.boss, a.boss.flashes[0].pos) != look.dotted, "and hide it there")
	var ups: Array[float] = []
	for at: BossFight.Flash in a.boss.flashes.slice(0, 3):
		ups.append(SaintView.risen(a.boss, at.pos))
	check_eq(ups, [0.0, 1.0, 1.0] as Array[float] if look.dotted else [1.0, 1.0, 1.0] as Array[float], "here it comes up out of the ground, and is up before that is over")
	a.boss.flashes[0].age = 4
	check((SaintView.risen(a.boss, a.boss.flashes[0].pos) > 0.3) and SaintView.risen(a.boss, Vector2(1, 1)) == 1.0, "quickly; another stands as it stood")
	var heaps: Burst3D = add_node(Burst3D.new(Arena.BurstKind.SLAM)) as Burst3D
	slam.pos = C.feet(Vector2i(20, 15))
	slam.radius = 48.0
	var far: Array[float] = []
	for age: int in [0, 4, Config.SKILL_BURST_TICKS - 1, Config.SKILL_BURST_TICKS]:
		slam.age = age
		heaps.follow(a, ground)
		check(heaps.cells.is_empty() == (not look.dotted or age == Config.SKILL_BURST_TICKS), "the saint's slam heaps the ground up, %d ticks after it" % age)
		if not heaps.broken.is_empty():
			far.append((heaps.broken[0].origin - ground.at(slam.pos)).slide(Vector3.UP).length() * Config.TILE)
	check(not look.dotted or far[0] > 15.0 and far[0] < far[1] and far[1] < far[2] and far[2] < slam.radius, "out to its circle and no farther (%s)" % [far])
	a.boss.flashes.clear()
	var like: Array[float] = []
	var breath: Arena.Burst = a.add_burst(Arena.BurstKind.BREATH, slam.pos, slam.radius)
	for age: int in [0, 4, Config.SKILL_BURST_TICKS - 1]:
		breath.age = age
		heaps.follow(a, ground)
		if not heaps.broken.is_empty():
			like.append((heaps.broken[0].origin - ground.at(slam.pos)).slide(Vector3.UP).length() * Config.TILE)
	check(Burst3D.has(Arena.BurstKind.BREATH) == look.dotted and like.size() == far.size() and range(far.size()).all(func(i: int) -> bool: return absf(like[i] - far[i]) < 0.1),
		"its breath's great circle lands as that does (%s)" % [like])
	a.bursts.erase(breath)
	heaps.get_parent().remove_child(heaps)
	heaps.free()
	a.boss = null
	dug.get_parent().remove_child(dug)
	dug.free()
	var small: float = Config.HERETIC_TRICKS[HereticSim.BLOATED]["pool_px"]
	var usual: float = Config.HERETIC_KINDS[HereticSim.BLOATED]["pool_radius_px"]
	for radius: float in [usual, 34.0, 20.0, small] as Array[float]:
		_check_cleared(a, view, ground, look, radius)
	_check_lands(a, view, ground, look)
	_check_splat(a, view, ground, look)
	_check_fall(a, ground, look)
	sack.get_parent().remove_child(sack)
	sack.free()
	a.bursts.clear()


## A root's spit that ended: it breaks once, for as long as its strip does.
func _check_splat(a: Arena, view: CombatView, ground: Ground3D, look: MapCam) -> void:
	check_eq(HereticArt.fx_once_rect("spit_hit", Burst3D.SPLAT_TICKS), Rect2i(), "as long as the strip")
	check(HereticArt.fx_once_rect("spit_hit", Burst3D.SPLAT_TICKS - 1).has_area(), "and no longer")
	var spit: BossFight.Bolt = BossFight.Bolt.new()
	spit.id = 77
	spit.dir = Vector2.RIGHT
	spit.origin = C.feet(Vector2i(8, 10))
	spit.pos = C.feet(Vector2i(12, 10))
	a.spits.append(spit)
	view.sync([], true)
	a.spits.clear()
	spit.done = true
	var splat: Burst3D = add_node(Burst3D.new(Burst3D.SPLAT)) as Burst3D
	splat.follow(a, ground)
	check(splat.cells.is_empty(), "nobody's: none")
	splat.view = view
	var seen: Array[int] = []
	var stands: float = Burst3D.OF[Burst3D.SPLAT][0][2]
	for i: int in Burst3D.SPLAT_TICKS + 2:
		view.sync([], true)
		check(i > 0 or not view.kinds_view.splashes.is_empty(), "it has a strip")
		splat.follow(a, ground)
		if not splat.cells.is_empty():
			seen.append(splat.cells[0])
			check(ground.at(spit.pos.round()).distance_to(splat.broken[0].origin - Vector3(0.0, stands / cos(look.angle) * Ground3D.PX, 0.0)) < 0.01, "where it ended")
		for s: Node2D in view.kinds_view.splashes:
			check((s.get_node(^"Sprite") as Sprite2D).visible != look.dotted, "its strip elsewhere")
	if look.dotted:
		check(seen.size() == Burst3D.SPLAT_TICKS and seen[0] == 0 and seen[-1] == Burst3D.COLUMNS - 1, "all of its pictures, once (%s)" % str(seen))
	else:
		check(seen.is_empty(), "none here")
	splat.get_parent().remove_child(splat)
	splat.free()


## A loose roof comes down: its stones fly in the world and break where each landed, and its dust rolls out from the middle; on the other looks the flat game draws them.
func _check_fall(a: Arena, ground: Ground3D, look: MapCam) -> void:
	var was: LooseRoof = a.roof
	a.roof = LooseRoof.new()
	a.roof.places = [Vector2i(20, 15)]
	var middle: Vector2 = LooseRoof.middle(a.roof.places[0])
	a.shake(middle, 10.0, 0)
	if not check(a.roof.falls.has(a.roof.places[0]), "it comes loose"):
		return
	var stones: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
	stones.setup(a.data, ground)
	var n: int = BossFightView.PEBBLES.size()
	stones._see_flying(a, null)
	check_eq(stones.flying.size(), n if look.dotted else 0, "its stones on their way")
	for s: Stuck3D.Arrow in stones.flying:
		check(s.at.distance_to(middle) <= LooseRoof.radius_px() and s.high > 20.0 and s.trail == Stuck3D.Trail.ROCK, "each over where it lands (%.1f)" % s.high)
	a.roof.falls[a.roof.places[0]].age = Config.ROOF_WARN_TICKS
	stones._see_flying(a, null)
	check(stones.flying.is_empty(), "landed")
	check_eq(_falls_seen(a, ground), {"roof": 1, "shatter": n} if look.dotted else {}, "then its dust, and each stone in pieces")
	a.roof.falls[a.roof.places[0]].age += BossFight.DEBRIS_SHOW_TICKS
	check_eq(_falls_seen(a, ground), {}, "and it has settled")
	var d: BossFight.Debris = BossFight.Debris.new()
	d.pos = middle
	d.radius = Config.SAINT_FALL_RADIUS_PX
	a.boss = BossFight.new()
	a.boss.debris.append(d)
	check(LeaderArt.falls_flat() != look.dotted, "the flat game draws them, or these do")
	var pillar: BossFight.Pillar = BossFight.Pillar.new()
	pillar.tile = Vector2i(24, 15)
	pillar.fall_radius = Config.SAINT_FALL_RADIUS_PX
	for falling: int in [-1, 24, 0] as Array[int]:
		pillar.falling = falling
		pillar.fallen = falling == 0
		a.boss.pillars.assign([pillar])
		stones._see_flying(a, null)
		check_eq(stones.flying.size(), n if look.dotted and falling > 0 else 0, "a pillar that stands, comes down (%d), lies there" % falling)
		for s: Stuck3D.Arrow in stones.flying:
			check(s.at.distance_to(pillar.centre()) <= pillar.fall_radius and s.high > 5.0, "its stones over its circle (%.1f)" % s.high)
	check_eq(_falls_seen(a, ground), {"roof_big": 1, "shatter": n} if look.dotted else {}, "a pillar of the saint's: as wide as its circle")
	a.boss = null
	a.roof = was
	stones.get_parent().remove_child(stones)
	stones.free()


## A wall that was broken: its lumps come down when it is gone from the picture, not while a wide dungeon still shows it; and no other look has them.
func _check_wall(a: Arena, ground: Ground3D, look: MapCam) -> void:
	var debris: Debris3D = add_node(Debris3D.new()) as Debris3D
	debris.ground = ground
	var one: Burst3D = add_node(Burst3D.new(Burst3D.WALL)) as Burst3D
	one.debris = debris
	var drawn: String = (Splash3D._looks["crumble"] as ShaderMaterial).shader.code
	check(drawn.contains("depth_draw_never") and drawn.contains("#define UNDER"), "a warning is drawn over its dust")
	var deep: Deep3D = Deep3D.new()
	var c: Vector2i = Vector2i(12, 12)
	debris.fall_of(c).stone = 1
	debris.fall_of(c).ore = Debris3D.ORES[2]
	check_eq(debris.falls.size(), 1, "the wall and its ore: one fall")
	deep._waiting.append(c)
	check(not debris.follow(deep) and debris.falls[0].age() < 0, "the dungeon still shows it: nothing comes down")
	one.follow(a, ground)
	check(one.cells.is_empty(), "and no lump is seen")
	deep._waiting.clear()
	deep._building.append(c)
	check(not debris.follow(deep), "nor while it is being built anew")
	deep._building.clear()
	check(debris.follow(deep) and debris.falls[0].age() == 0, "it is gone: in the same frame it comes down")
	one.follow(a, ground)
	check_eq(one.cells, PackedInt32Array([Burst3D.COLUMNS]) if look.dotted else PackedInt32Array(), "from its first picture on, in its own stone")
	debris.falls[0].began = Engine.get_physics_frames() - Debris3D.FALL_TICKS + 1
	one.follow(a, ground)
	check_eq(one.cells, PackedInt32Array([2 * Burst3D.COLUMNS - 1]) if look.dotted else PackedInt32Array(), "to its last")
	debris.falls[0].began -= 1
	debris.follow(null)
	check(debris.falls.is_empty(), "and it is over")
	deep._waiting.append(c)
	debris.fall_of(c).told = Engine.get_physics_frames() - Debris3D.HELD_TICKS - 1
	check(debris.follow(deep), "if the dungeon never shows it, it comes down all the same")
	deep.free()
	for n: Node in [one, debris] as Array[Node]:
		n.get_parent().remove_child(n)
		n.free()


func _falls_seen(a: Arena, ground: Ground3D) -> Dictionary:
	var out: Dictionary = {}
	for i: int in Burst3D.OF[Burst3D.FALL].size():
		var one: Burst3D = add_node(Burst3D.new(Burst3D.FALL, i)) as Burst3D
		one.follow(a, ground)
		if not one.cells.is_empty():
			out[str(Burst3D.OF[Burst3D.FALL][i][0])] = one.cells.size()
		one.get_parent().remove_child(one)
		one.free()
	return out


## A pool that is cleansed and a fire that is put out: one picture each, a large pool's the large one.
func _check_cleared(a: Arena, view: CombatView, ground: Ground3D, look: MapCam, radius: float) -> void:
	a.bursts.clear()
	a.add_burst(Arena.BurstKind.POOL_CLEAN, C.feet(Vector2i(10, 12)), radius)
	a.add_burst(Arena.BurstKind.FIRE_OUT, C.feet(Vector2i(20, 12)), 20.0)
	view.sync([], true)
	var seen: PackedStringArray = []
	for kind: int in [Arena.BurstKind.POOL_CLEAN, Arena.BurstKind.FIRE_OUT] as Array[int]:
		for i: int in Burst3D.OF[kind].size():
			var one: Burst3D = add_node(Burst3D.new(kind, i)) as Burst3D
			one.follow(a, ground)
			if not one.cells.is_empty():
				seen.append(str(Burst3D.OF[kind][i][0]))
			one.get_parent().remove_child(one)
			one.free()
	check_eq(seen, PackedStringArray(["clear_big" if radius > 28.0 else "clear" if radius > 19.0 else "clear_small", "doused"]) if look.dotted else PackedStringArray(), "a pool of %d px and a fire" % roundi(radius))
	for b: Arena.Burst in a.bursts:
		check((view.bursts[b.id].get_node(^"Sprite") as Sprite2D).visible != look.dotted, "their strips elsewhere")
	if look.dotted:
		_check_shore(a, ground)


## Fire put out where the lava had run over: round the pool, on the ground that burnt, and none upon the lava.
func _check_shore(a: Arena, ground: Ground3D) -> void:
	var at: Vector2 = C.feet(Vector2i(20, 12))
	for r: float in Config.LAVA_RADII:
		var pool: Vector3 = Vector3(at.x, at.y, r * Config.TILE)
		a.bursts.clear()
		var b: Arena.Burst = a.add_burst(Arena.BurstKind.FIRE_OUT, at, LavaSpill.reach(pool))
		for i: int in Burst3D.OF[Arena.BurstKind.FIRE_OUT].size():
			var one: Burst3D = add_node(Burst3D.new(Arena.BurstKind.FIRE_OUT, i)) as Burst3D
			b.age = 0
			one.follow(a, ground)
			check(Array(one.cells).all(func(c: int) -> bool: return c == Burst3D.SHORE_FROM), "%.0f: embers from the first, no circle of their own (%s)" % [pool.z, str(one.cells)])
			b.age = Config.SKILL_BURST_TICKS - 1
			one.follow(a, ground)
			check(one.cells.size() >= 6 if one.where == Burst3D.Where.SHORE else one.cells.is_empty(), "%.0f: %d of them" % [pool.z, one.cells.size()])
			for t: Transform3D in one.broken:
				var far: float = Ground3D.px_of(t.origin).distance_to(at)
				check(far > pool.z and far < LavaSpill.reach(pool), "%.0f: between the shore and the rim (%.1f)" % [pool.z, far])
			check(Array(one.cells).all(func(c: int) -> bool: return c == Burst3D.COLUMNS - 1), "%.0f: all at its last picture (%s)" % [pool.z, str(one.cells)])
			one.get_parent().remove_child(one)
			one.free()
	a.bursts.clear()


## The skills that strike the ground: the ridge goes out with its ring and stands in no wall, the arrows' and the rocks' are where those came down, the oath has two.
func _check_lands(a: Arena, view: CombatView, ground: Ground3D, look: MapCam) -> void:
	var at: Vector2 = C.feet(Vector2i(20, 15))
	for kind: int in [Arena.BurstKind.SLAM, Arena.BurstKind.RAIN, Arena.BurstKind.ROCKS, Arena.BurstKind.OATH, Arena.BurstKind.HOLY] as Array[int]:
		a.bursts.clear()
		var strip: StringName = SkillVfx.BURSTS[kind][0]
		var radius: float = SkillVfx.drawn_radius(strip)
		a.add_burst(kind, at, radius)
		for age: int in [0, 8, Config.SKILL_BURST_TICKS - 1] as Array[int]:
			a.bursts[0].age = age
			view.sync([], true)
			check((view.bursts[a.bursts[0].id].get_node(^"Sprite") as Sprite2D).visible != look.dotted, "%d: its strip elsewhere" % kind)
			for i: int in Burst3D.OF[kind].size():
				var one: Burst3D = add_node(Burst3D.new(kind, i)) as Burst3D
				one.follow(a, ground)
				if not look.dotted:
					check(one.broken.is_empty(), "%d: none here" % kind)
				else:
					var far: float = 0.0
					for t: Transform3D in one.broken:
						far = maxf(far, Ground3D.px_of(t.origin).distance_to(at))
					match one.where:
						Burst3D.Where.MIDDLE:
							check(one.broken.size() == 1 and far < 0.5, "%d: one, where it struck" % kind)
						Burst3D.Where.SPOTS:
							check(one.broken.size() == CombatView.STRIKE_SHAPES and far <= radius, "%d: one for each that fell, within the circle (%.1f)" % [kind, far])
						Burst3D.Where.RIM:
							check(one.broken.size() > 8 and absf(far + Burst3D.INSIDE[one.where] - radius) < 0.5, "%d: along the rim (%.1f)" % [kind, far])
							check(far + _widest(one) <= radius + 0.25, "%d: and nothing of it past that (%.1f)" % [kind, _widest(one)])
						Burst3D.Where.FRONT:
							check(one.broken.size() > 20 and absf(far - (radius - Burst3D.INSIDE[one.where]) * Burst3D.out_at(age)) < 0.5, "%d: as far as it has come (%.1f)" % [kind, far])
							check(far + _widest(one) <= radius + 0.25, "%d: and no clod of it past the circle (%.1f)" % [kind, _widest(one)])
					check(one.broken.size() < one.most, "%d: room for more than one" % kind)
				one.get_parent().remove_child(one)
				one.free()
	if look.dotted:
		_check_lands_of(a, ground, at)
	a.bursts.clear()


## A guest's own are numbered below nought till they are over; and the third blow of a sword or a bow has the slam's ring or the rain's, not all that they throw up.
func _check_lands_of(a: Arena, ground: Ground3D, at: Vector2) -> void:
	for row: Array in [[Arena.BurstKind.SLAM, 40.0, false], [Arena.BurstKind.OATH, 64.0, false], [Arena.BurstKind.SLAM, 14.0, true], [Arena.BurstKind.RAIN, 10.0, true]] as Array[Array]:
		var kind: int = row[0]
		var radius: float = row[1]
		var blow: bool = row[2]
		a.bursts.clear()
		var b: Arena.Burst = a.add_burst(kind, at, radius)
		b.id = -41
		b.blow = blow
		b.age = 3
		var drawn: int = 0
		for of: int in [Arena.BurstKind.SLAM, Arena.BurstKind.RAIN, Arena.BurstKind.OATH] as Array[int]:
			for i: int in Burst3D.OF[of].size():
				var one: Burst3D = add_node(Burst3D.new(of, i)) as Burst3D
				one.follow(a, ground)
				drawn += one.broken.size()
				check(Array(one.cells).all(func(c: int) -> bool: return c >= 0 and c < Burst3D.COLUMNS * Burst3D.SHAPES), "%d: each has a picture (%s)" % [kind, str(one.cells)])
				var sheet: String = Burst3D.OF[of][i][0]
				check(not blow or one.broken.is_empty() or sheet == "kick", "%d: a blow's is the small one" % kind)
				one.get_parent().remove_child(one)
				one.free()
		check(drawn == 1 if blow else drawn > 8, "%d: a blow's is one, a skill's are many (%d)" % [kind, drawn])


## How far to the side of its foot the widest of what `one` shows now goes (px).
func _widest(one: Burst3D) -> float:
	var sheet: String = Burst3D.OF[one.kind][one.which][0]
	var img: Image = ShotArt.sheet(sheet).get_image()
	if img.is_compressed():
		img.decompress()
	var cell: int = img.get_width() / Burst3D.COLUMNS
	var most: float = 0.0
	var seen: Dictionary[int, bool] = {}
	for c: int in one.cells:
		if seen.has(c):
			continue
		seen[c] = true
		var used: Rect2i = img.get_region(Rect2i(c % Burst3D.COLUMNS * cell, c / Burst3D.COLUMNS * cell, cell, cell)).get_used_rect()
		if used.has_area():
			most = maxf(most, maxf(cell / 2.0 - used.position.x, used.end.x - cell / 2.0))
	return most / MapCam.DOTS_PX
