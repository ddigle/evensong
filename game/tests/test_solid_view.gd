extends "res://tests/base_test.gd"
## R93: the turning solids: which side shows goes by the camera and never moves the foot (SolidArt), the palette's two rows, the y-sort line, what
## hangs on a solid, a plot's pieces and stakes and its rise, the altar with its fires, the trees and the grass of the whole surface; nothing runs
## while the surface is hidden, and nothing of it in the dungeon.
## The first half draws a solid of its own (SolidArt.put), so it needs no art; the second is the oak village as it is.

const MARK: int = 7
const GLOW: int = 9


func run() -> Array[String]:
	var was: bool = ArtStyle.fable
	ArtStyle.fable = true
	_check_views()
	await _check_stage()
	SolidArt.reset()
	if check(SolidArt.has(&"inn") and SolidArt.has(&"altar_0"), "the oak village's solids are there (art/oak_village)"):
		_check_atlases()
		await _check_world()
		await _check_flat_worlds()
	ArtStyle.fable = was
	return failures


## A pole `z` px high (5 x 3 views, 2 phases): its foot px of index MARK, its top of index GLOW, at (K z, -B z) from it.
static func _pole(z: float) -> void:
	var pal: Image = Image.create_empty(256, 2, false, Image.FORMAT_RGBA8)
	pal.set_pixel(MARK, 0, Color8(200, 40, 40))
	pal.set_pixel(GLOW, 0, Color8(250, 220, 120))
	pal.set_pixel(GLOW, 1, Color8(0, 0, 0, 255))
	SolidArt.reset(pal)
	var s: SolidArt.Spec = SolidArt.Spec.new()
	s.key = &"pole"
	s.size = Vector2i(41, 60)
	s.foot = Vector2i(20, 55)
	s.nk = 5
	s.nb = 3
	s.phases = 2
	s.fps = 4.0
	s.top = z
	var atlas: Image = Image.create_empty(s.size.x * s.nk, s.size.y * s.nb * s.phases, false, Image.FORMAT_L8)
	for f: int in s.nk * s.nb * s.phases:
		var at: Vector2i = Vector2i(f % s.nk, f / s.nk) * s.size + s.foot
		var lean: Vector2 = s.lean_of(Vector2i(f % s.nk, (f / s.nk) % s.nb))
		atlas.set_pixelv(at, Color8(MARK, MARK, MARK))
		atlas.set_pixelv(at + Vector2i(Vector2(lean.x * z, -lean.y * z).round()), Color8(GLOW, GLOW, GLOW))
	SolidArt.put(s, ImageTexture.create_from_image(atlas))


func _check_views() -> void:
	_pole(40.0)
	var s: SolidArt.Spec = SolidArt.spec(&"pole")
	check_eq(SolidArt.view_of(s, Vector2.ZERO), Vector2i(2, 1), "in the middle: the middle view")
	check_eq(SolidArt.view_of(s, Vector2(-900.0, -900.0)), Vector2i(0, 0), "far to the upper left: leaning left, seen flat")
	check_eq(SolidArt.view_of(s, Vector2(900.0, 900.0)), Vector2i(4, 2), "far to the lower right: leaning right, seen from above")
	check(SolidArt.lean_at(Vector2(240.0, 135.0)).is_equal_approx(Vector2(0.19, 0.80)), "K and B at the screen's corner")
	check(SolidArt.lean_at(Vector2(9999.0, -9999.0)).is_equal_approx(Vector2(0.2375, 1.064)), "and at the most")
	var worst: float = 0.0
	var steps: Dictionary[Vector2i, bool] = {}
	for y: int in range(-160, 161, 4):
		for x: int in range(-300, 301, 4):
			var v: Vector2i = SolidArt.view_of(s, Vector2(x, y))
			steps[v] = true
			var off: Vector2 = (s.lean_of(v) - SolidArt.lean_at(Vector2(x, y))).abs() / Vector2(SolidArt.K_MAX * 2.0 / (s.nk - 1), SolidArt.B_REACH * 2.0 / (s.nb - 1))
			worst = maxf(worst, maxf(off.x, off.y))
	check(steps.size() == 15 and worst <= 0.5001, "every view is used, each time the nearest (%d, %.3f of a step off)" % [steps.size(), worst])
	check_eq(SolidArt.frame_of(s, Vector2i(3, 2), 1), 1 * 15 + 2 * 5 + 3, "phases lie below each other")
	check(SolidArt.shines(GLOW) and not SolidArt.shines(MARK) and SolidArt.color_of(MARK) == Color8(200, 40, 40) and SolidArt.color_of(0).a == 0.0,
		"the palette's rows: colours, and what shines by itself")
	var mid: Image = SolidArt.middle_view(&"pole")
	check(mid.get_pixel(20, 55) == Color8(200, 40, 40) and mid.get_pixel(20, 55 - 37) == Color8(250, 220, 120), "the middle view in its colours")


func _check_stage() -> void:
	var holder: Node2D = Node2D.new()
	add_node(holder)
	var stage: SolidStage = SolidStage.new()
	holder.add_child(stage)
	var foot: Vector2 = Vector2(400.0, 300.0)
	var e: SolidStage.Seen = stage.make(&"pole", foot, 6.0)
	holder.add_child(e.sprite)
	var bird: Sprite2D = Sprite2D.new()
	bird.position = foot + Vector2(4.0, 2.0)
	bird.offset = Vector2(-3.0, -5.0)
	holder.add_child(bird)
	e.hang(bird, Vector3(4.0, 2.0, 40.0))
	var lamp: Node2D = Node2D.new()
	holder.add_child(lamp)
	e.hang(lamp, Vector3(0.0, 0.0, 40.0))
	check_eq(e.sprite.position.y, foot.y + 6.0, "the y-sort line is its foot's and its `sort`")
	var bad: PackedStringArray = []
	var shown: Dictionary[int, bool] = {}
	for at: Vector2 in [Vector2(400, 300), Vector2(150, 300), Vector2(640, 420), Vector2(520, 180), Vector2(402, 303)] as Array[Vector2]:
		stage.look_from(at)
		shown[e.sprite.frame] = true
		# the foot px of the frame drawn lies on the foot, its top px where the lean puts the lamp
		var img: Image = e.sprite.texture.get_image()
		var cell: Vector2i = Vector2i(e.sprite.frame % e.spec.nk, e.sprite.frame / e.spec.nk) * e.spec.size
		var origin: Vector2 = e.sprite.position + e.sprite.offset
		if img.get_pixelv(cell + Vector2i(foot - origin)).r8 != MARK:
			bad.append("foot from %s" % at)
		if img.get_pixelv(cell + Vector2i(lamp.position - origin)).r8 != GLOW:
			bad.append("lamp from %s" % at)
		if bird.position + bird.offset - lamp.position != Vector2(1.0, -3.0):
			bad.append("bird from %s: %s" % [at, bird.position + bird.offset - lamp.position])
	check(bad.is_empty() and shown.size() >= 4, "from everywhere the foot stays, and what hangs on it with its top (%d views; %s)" % [shown.size(), bad])
	var looks: int = stage.looks
	stage.look_from(Vector2(402.3, 302.8))
	check_eq(stage.looks, looks, "the camera on the same px: nothing is looked at again")
	var first: int = e.sprite.frame
	stage.step(int(1000.0 * (e.spec.phases - fposmod(e.phase_at, 2.0)) / 4.0) + 10)
	var second: int = e.sprite.frame
	stage.step(int(1000.0 * (e.spec.phases - fposmod(e.phase_at, 2.0)) / 4.0) + 260)
	check(absi(second - e.sprite.frame) == 15 and (first == second or first == e.sprite.frame), "its phases step by blocks of the same view")
	stage.drop(e)
	stage.look_from(Vector2(0.0, 0.0))
	check_eq(e.sprite.frame % 15, first % 15, "dropped, it turns no more")
	await await_frames(1)


## Every solid of the layout: its picture is as large as it says, no texture past 8192 px, its views differ and all of them stand on the foot.
func _check_atlases() -> void:
	var wrong: PackedStringArray = []
	var px: int = 0
	var l: Village.Layout = Village.layout(Village.Kind.OAK)
	for k: String in l.solids:
		var s: SolidArt.Spec = SolidArt.spec(StringName(k))
		var size: Vector2i = Vector2i(SolidArt.texture(s.key).get_size())
		px += size.x * size.y
		if size != s.size * Vector2i(s.nk, s.nb * s.phases) or maxi(size.x, size.y) > 8192:
			wrong.append("%s %s" % [k, size])
	check(wrong.is_empty() and px < 40_000_000, "%d solids, %.1f M px (wrong: %s)" % [l.solids.size(), px / 1e6, ", ".join(wrong)])
	for i: int in SolidArt.TREES:
		check(SolidArt.has(StringName("tree_%d" % i)), "tree_%d" % i)
	check(SolidArt.has(&"stump"), "stump")


func _check_world() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(w)
	await await_frames(1)
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.OAK)
	w.load_data(d)
	_check_altar(w)
	_check_trees(w)
	_check_grass(w)
	# hidden: nothing of it runs
	w.visible = false
	var looks: int = w.solids.looks
	w.camera.position += Vector2(80.0, 0.0)
	await await_frames(3)
	check(w.solids.looks == looks and not w.solids.is_processing(), "hidden, nothing is turned")
	# a map that is hidden before it enters the tree (the dungeons) must not run either: its darkness would rule the surface's shining pixels
	var closed: Node2D = Node2D.new()
	closed.visible = false
	var idle: SolidStage = SolidStage.new()
	closed.add_child(idle)
	w.get_parent().add_child(closed)
	check(not idle.is_processing(), "a stage made on a hidden map does not run")
	closed.free()
	w.visible = true
	await await_frames(2)
	check(w.solids.looks > looks, "and at once again when it shows")
	var count: int = w.solids._seen.size()
	w.load_data(d)
	check(w.solids._seen.size() == count, "the same world again: %d turning things, not %d" % [count, w.solids._seen.size()])


func _check_altar(w: GameWorld) -> void:
	var a: Altar = w.altar
	var foot: Vector2 = Vector2(a.footprint_px.position.x + a.footprint_px.size.x / 2.0, a.footprint_px.end.y)
	check(a.seen != null and a.seen.spec.key == &"altar_0" and a.position == foot and a.fires.size() == 9, "the altar is a solid with nine lamps' fires")
	a.set_tier(2)
	check(a.seen.spec.key == &"altar_2" and a.fires.size() == 13 and w.solids._seen.has(a.seen), "tier 2: its own, with four candles")
	a.show_lamps(PackedInt32Array([Altar.Look.LIT, Altar.Look.UNLIT, Altar.Look.EMBER, Altar.Look.SOOT, Altar.Look.GUTTER, 0, 1, 1, 1]))
	var lit: Array[bool] = []
	for f: SolidStage.Seen in a.fires:
		lit.append(f.sprite.visible)
	check_eq(lit, [true, false, false, false, false, true, false, false, false, true, true, true, true] as Array[bool], "only the lit lamps burn, and the candles")
	var off: PackedStringArray = []
	for x: int in [-200, -60, 0, 90, 230]:
		w.solids.look_from(foot + Vector2(x, 40.0))
		for i: int in 9:
			var fire: Sprite2D = a.fires[i].sprite
			var at: Vector2i = Vector2i(fire.position + fire.offset) + a.fires[i].spec.foot
			if (a._lamp_spot(i) + Vector2i(1, Altar.FLAME_SIZE.y - 1) - at).length() > 1.5:
				off.append("%d from %d: %s %s" % [i, x, a._lamp_spot(i), at])
	check(off.is_empty(), "an ember sits where the flame would (%s)" % ", ".join(off))
	a.show_lamps(PackedInt32Array())
	check(a.fires.all(func(f: SolidStage.Seen) -> bool: return f.sprite.visible), "after the prayer all burn")
	var n: int = w.solids._seen.size()
	a.set_tier(0)
	check_eq(w.solids._seen.size(), n - 4, "back at tier 0: the candles' fires are gone")
	w.solids.look_from(foot)


func _check_trees(w: GameWorld) -> void:
	var d: WorldData = w.data
	var seen: Dictionary[StringName, int] = {}
	var wrong: int = 0
	var shadows: int = 0
	for i: int in d.size.x * d.size.y:
		var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
		if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_TREE:
			continue
		var key: StringName = SolidArt.tree_key(c, d.size)
		seen[key] = seen.get(key, 0) + 1
		var n: Node2D = w.fixtures.nodes[c]
		var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
		if sp.texture != SolidArt.texture(key) or n.position.y + sp.position.y != (c.y + 1) * Config.TILE:
			wrong += 1
		shadows += 1 if w.fixtures._shadows.has(c) else 0
	var total: int = seen.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	check(wrong == 0 and total > 20 and seen.size() >= 8, "every tree of the surface is a solid on its tile's lower edge: %s (%d wrong)" % [seen, wrong])
	check_eq(shadows, total, "each with its shadow")
	var o: Vector2i = Village.origin_of(d)
	check_eq(SolidArt.tree_key(o + Vector2i(3, 2), d.size), StringName("tree_%d" % ((3 * 7 + 2 * 13) % 10)), "in the village the tree its painted ground was made for")
	# felled: its stump, and the turning thing goes with the tree
	var tree: Vector2i = Walls.NO_CELL
	for c: Vector2i in w.fixtures.nodes:
		if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
			tree = c
			break
	var count: int = w.solids._seen.size()
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_STUMP))
	var stump: Sprite2D = w.fixtures.nodes[tree].get_node(^"Sprite") as Sprite2D
	check(stump.texture == SolidArt.texture(&"stump") and w.solids._seen.size() == count, "felled: a stump, a solid too")
	w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_NONE))
	check_eq(w.solids._seen.size(), count - 1, "gone: nothing of it is turned any more")


## Plain grass is the one big picture by world px all over the map; where soil or ash meets it, the sets' own edges.
func _check_grass(w: GameWorld) -> void:
	var d: WorldData = w.data
	var plain: int = 0
	var wrong: int = 0
	var macro: Dictionary[Vector2i, bool] = {}
	for y: int in range(1, d.size.y - 1, 2):
		for x: int in range(1, d.size.x - 1, 2):
			var c: Vector2i = Vector2i(x, y)
			var drawn: Vector3i = w.ground.drawn_at(c)
			var all: bool = true
			for corner: int in w.ground.drawn_corners(c):
				all = all and corner == Terrain.GRASS
			var is_macro: bool = drawn.x == TilesetBuilder.SRC_GRASS_MACRO
			if all != is_macro or is_macro and Vector2i(drawn.y, drawn.z) != Vector2i(x % TilesetBuilder.MACRO_TILES, y % TilesetBuilder.MACRO_TILES):
				wrong += 1
			elif all:
				plain += 1
				macro[Vector2i(drawn.y, drawn.z)] = true
	check(wrong == 0 and plain > 1000 and macro.size() > 200, "%d plain grass cells from %d places of the picture (%d wrong)" % [plain, macro.size(), wrong])


## The front village keeps its flat altar; a world without a village has the solid one; the old picture set has neither trees nor altar of it.
func _check_flat_worlds() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(w)
	await await_frames(1)
	w.load_data(SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.FRONT))
	check(w.altar.seen == null and w.altar.sprite.texture == Altar.FABLE_LIT, "the front village's altar as it was")
	w.load_data(SurfaceGen.generate(Config.DEFAULT_SEED))
	check(w.altar.seen != null, "no village: the solid altar")
	ArtStyle.fable = false
	w.load_data(SurfaceGen.generate(Config.DEFAULT_SEED))
	check(w.altar.seen == null and w.altar.sprite.texture == Altar.LIT and w.solids._seen.is_empty(), "the old set: nothing turns")
	w.free()
	var cave: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	ArtStyle.fable = true
	add_node(cave)
	await await_frames(1)
	cave.load_data(DungeonGen.generate(Config.DEFAULT_SEED))
	check(cave.solids._seen.is_empty() and cave.village_floor.get_child_count() == 0, "the dungeon: nothing turns")
