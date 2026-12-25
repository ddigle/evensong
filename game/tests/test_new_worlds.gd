extends "res://tests/base_test.gd"
## What a player needs in a fresh world, over many seeds with and without the start village (problems()): both dungeon entrances
## there, walked to and not behind a tree or a building, each with a tile its corruption may take (● gameplay-design §3.7, §7 R75); a
## shrine in each of the ash zones, on the zone's own ash, walked to, with room to spread; the altar, the merchant and a first storage
## chest in sight; and nothing put or spawned where nobody can walk.

const FIRST_SEED: int = 1
const SEEDS: int = 10
## Seeds that were wrong once, with the village: the second entrance behind a crown (6, 235, 292), a zone with no or little ash (35, 81,
## 100, 359), a creature in the closed strip by the stream (43, 73), a shrine on the grass beside its zone (32639, 770259: a gatherable on the
## zone's middle, the first free tile beside it in the village's margin).
const WRONG_WITH: PackedInt32Array = [6, 35, 43, 73, 81, 100, 235, 292, 359, 32639, 770259]
## Without it: the first entrance's corruption had no tile to take.
const WRONG_WITHOUT: PackedInt32Array = [45, 48, 110, 144]
## Hidden at most (share of the opaque pixels under what is drawn in front).
const MOST_HIDDEN: float = 0.1
## An ash zone has at least this many tiles.
const LEAST_ASH: int = 30


func run() -> Array[String]:
	var t0: int = Time.get_ticks_msec()
	var n: int = 0
	for village: int in [Village.Kind.NONE, Village.Kind.FRONT, Village.Kind.OAK, Village.Kind.NEAR]:
		var seeds: PackedInt32Array = WRONG_WITH.duplicate() if village != Village.Kind.NONE else WRONG_WITHOUT.duplicate()
		for s: int in range(FIRST_SEED, FIRST_SEED + SEEDS):
			if not seeds.has(s):
				seeds.append(s)
		for s: int in seeds:
			n += 1
			var bad: PackedStringArray = problems(new_world(s, village), s)
			check(bad.is_empty(), "seed %d village %s: %s" % [s, Village.Kind.keys()[village], ", ".join(bad)])
	note("%d worlds, %d ms" % [n, Time.get_ticks_msec() - t0])
	return failures


static func put(d: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(d, e)


## A fresh surface as the game starts it: generated, then the rare zone, the shrines, the second entrance (Main.setup_spread's order) and
## the merchant.
static func new_world(s: int, village: int) -> WorldData:
	var d: WorldData = SurfaceGen.generate(s, Config.MAP_SIZE, village)
	d.rare_zone = RareZone.place(d, s)
	put(d, SurfaceGen.ash_shrine_edits(SurfaceGen.ash_shrine_spots(d, d.ash_centres)))
	put(d, SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(d)))
	put(d, Merchant.settle_edits(d))
	return d


## What is wrong with fresh world `d` of seed `s` (empty: nothing).
static func problems(d: WorldData, s: int) -> PackedStringArray:
	var bad: PackedStringArray = []
	var home: Vector2i = Aim.feet_cell(AltarMove.slot_feet(d.altar_rect, d)[0])
	var walk: Dictionary[Vector2i, bool] = DungeonGen.reachable(d, home)
	var sight: Sight = Sight.new(d)
	for way: Array in [["entrance", SurfaceGen.entrance_rect(d), FixtureView.FABLE_ENTRANCE],
			["entrance2", SurfaceGen.entrance2_rect(d), FixtureView.FABLE_ENTRANCE2_SEALED]]:
		var called: String = way[0]
		var rect: Rect2i = way[1]
		var tex: Texture2D = way[2]
		if not rect.has_area():
			bad.append("no %s" % called)
			continue
		if not walk.has(Aim.feet_cell(DungeonGen.arrival_below(rect))):
			bad.append("%s not reached" % called)
		var hidden: float = sight.hidden_picture(tex, FixtureView.arch_origin(rect, rect.end.y * Config.TILE - 1), rect.end.y * Config.TILE)
		if hidden > MOST_HIDDEN:
			bad.append("%s hidden %d%%" % [called, roundi(hidden * 100.0)])
		if sight.hidden_body(DungeonGen.arrival_below(rect)) > 0.5:
			bad.append("%s arrival hidden" % called)
	# the sources of the corruption, and the ash zones' shrines
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(d, null, s, d.ash_centres)
	var guard: SafeZone = CorruptionSpread.guard_zone(d)
	for src: CorruptionSpread.Source in sp.sources:
		if sp.candidates(src, guard).is_empty():
			bad.append("no tile for %s" % src.describe())
	var shrines: Array[Rect2i] = d.footprints(WorldData.PLACEABLE_ASH_SHRINE)
	if d.ash_centres.size() != Config.ASH_ZONE_COUNT or shrines.size() != Config.ASH_ZONE_COUNT:
		bad.append("%d zones with %d shrines" % [d.ash_centres.size(), shrines.size()])
	for z: Vector3i in d.ash_centres:
		var land: int = d.layers[WorldData.Layer.CORRUPTION].count(z.z)
		if land < LEAST_ASH:
			bad.append("zone %d has %d tiles" % [z.z, land])
	for r: Rect2i in shrines:
		if d.terrain_at(r.position) != Terrain.ASH or d.get_value(WorldData.Layer.CORRUPTION, r.position) == 0:
			bad.append("shrine %s off the ash" % r.position)
		var beside: bool = false
		for step: Vector2i in DungeonGen.STEPS:
			beside = beside or walk.has(r.position + step)
		if not beside:
			bad.append("shrine %s not reached" % r.position)
	# the base: the altar, the merchant, a first chest
	var altar_px: Rect2i = Rect2i(d.altar_rect.position * Config.TILE, d.altar_rect.size * Config.TILE)
	if sight.hidden_box(altar_px, altar_px.end.y) > MOST_HIDDEN:
		bad.append("altar hidden")
	var m: Vector2i = Merchant.tile_of(d)
	if m == Walls.NO_CELL or sight.hidden_body(Merchant.feet_of(m)) > MOST_HIDDEN:
		bad.append("merchant %s" % ("missing" if m == Walls.NO_CELL else "hidden"))
	if chest_spot(d, walk, sight) == Walls.NO_CELL:
		bad.append("no chest in sight")
	# nothing where nobody can walk: the herd, the heretics' tiles by the ash; and Building.reaches (what the night's free spawns and the herd
	# ask of a tile) knows every closed pocket of the map
	var herd: Creatures = Creatures.new()
	herd.setup(d, s)
	for c: CreatureSim in herd.list:
		if not walk.has(Aim.feet_cell(c.pos)):
			bad.append("%s shut in at %s" % [c.kind, Aim.feet_cell(c.pos)])
	for c: Vector2i in Arena.surface_spawn_cells(d, SafeZone.for_world(d)):
		if not walk.has(c):
			bad.append("a heretic's tile shut in at %s" % c)
	var none: Dictionary[Vector2i, bool] = {}
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if not walk.has(c) and not Movement.is_blocked(d, c) and Building.reaches(d, c, none):
				bad.append("a closed pocket wider than the walk-out check at %s" % c)
	return bad


## The target tile nearest the altar where a first storage chest goes down in sight, placed from a tile the player walks to (above or below
## it); Walls.NO_CELL: none.
static func chest_spot(d: WorldData, walk: Dictionary[Vector2i, bool], sight: Sight) -> Vector2i:
	var mid: Vector2i = d.altar_rect.get_center()
	for r: int in range(2, 14):
		for y: int in range(mid.y - r, mid.y + r + 1):
			for x: int in range(mid.x - r, mid.x + r + 1):
				var c: Vector2i = Vector2i(x, y)
				if maxi(absi(x - mid.x), absi(y - mid.y)) != r or d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE:
					continue
				var rect: Rect2i = WorldItems.place_rect(WorldData.PLACEABLE_CHEST, c)
				if sight.hidden_box(Rect2i(rect.position * Config.TILE, rect.size * Config.TILE), rect.end.y * Config.TILE) > MOST_HIDDEN:
					continue
				for step: Vector2i in [Vector2i.DOWN, Vector2i.UP]:
					var inv: Inventory = Inventory.new()
					inv.add(&"storage_chest", 1)
					if walk.has(c + step) and WorldItems.place(d, Arena.spawn_feet(c + step), inv, 0, c).ok():
						return c
	return Walls.NO_CELL


## What the standing village pieces and the trees of a map cover (a stump counts as the tree it grows back to).
class Sight:
	extends RefCounted
	class Piece:
		extends RefCounted
		var image: Image
		var spec: SolidArt.Spec  # a solid: its shape instead of a picture
		var size: Vector2i
		var at: Vector2i = Vector2i.ZERO
		var foot: int = 0

		func covers(p: Vector2i) -> bool:
			if spec != null:
				if spec.key.begins_with("tree"):
					return spec.covers(Vector2(p - at - spec.foot))
				var lean: float = SolidArt.K_MAX * spec.top
				var l0: Vector2i = p - at - spec.foot
				return l0.x >= minf(lean - spec.foot.x, 0.0) and l0.x <= maxf(spec.size.x - spec.foot.x - lean, 0.0) \
					and l0.y <= 0 and l0.y >= -minf(SolidArt.B_MID * spec.top, spec.foot.y)
			var l: Vector2i = p - at
			if l.x < 0 or l.y < 0 or l.x >= image.get_width() or l.y >= image.get_height():
				return false
			return image.get_pixel(l.x, l.y).a > 0.5

	static var _images: Dictionary[String, Image] = {}
	static var _body: Array[Vector2i] = []
	var pieces: Array[Piece] = []

	static func image_of(tex: Texture2D) -> Image:
		if not _images.has(tex.resource_path):
			var im: Image = tex.get_image()
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			_images[tex.resource_path] = im
		return _images[tex.resource_path]

	func _init(d: WorldData) -> void:
		var grid: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE]
		for i: int in grid.size():
			if grid[i] == WorldData.PLACEABLE_TREE or grid[i] == WorldData.PLACEABLE_STUMP:
				var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
				_add_solid(SolidArt.tree_key(c, d.size), Vector2i(FixtureView.tree_foot(c)), 0)  # R93
		if not Village.present(d):
			return
		var o: Vector2i = Village.origin_of(d) * Config.TILE
		for e: Variant in Village.layout_of(d).sprites:
			var p: Dictionary = e
			if p.get("flat", false) != true:
				var tex: Texture2D = load(Village.layout_of(d).art + "props/%s.png" % str(p["name"])) as Texture2D
				var at: Vector2i = o + Vector2i(Village.num(p["x"]), Village.num(p["y"]))
				_add(image_of(tex), at, at.y + Village.num(p["foot"]))
		for e: Variant in Village.layout_of(d).pieces:
			var p: Dictionary = e
			if not p.has("until"):  # R92: the oak village with all its houses up
				_add_solid(StringName(str(p["solid"])), o + Vector2i(Village.num(p["x"]), Village.num(p["y"])), Village.num(p.get("sort", 0)))

	## R93: a solid model on foot `at`.
	func _add_solid(key: StringName, at: Vector2i, sort: int) -> void:
		var s: SolidArt.Spec = SolidArt.spec(key)
		_add(null, at - s.foot, at.y + sort)
		pieces[pieces.size() - 1].spec = s
		pieces[pieces.size() - 1].size = s.size

	func _add(image: Image, at: Vector2i, foot: int) -> void:
		var p: Piece = Piece.new()
		p.image = image
		if image != null:
			p.size = image.get_size()
		p.at = at
		p.foot = foot
		pieces.append(p)

	## The pieces drawn in front of feet at `foot_y` whose pictures overlap px rect `box`.
	func before(box: Rect2i, foot_y: int) -> Array[Piece]:
		var out: Array[Piece] = []
		for p: Piece in pieces:
			if p.foot > foot_y and Rect2i(p.at, p.size).intersects(box):
				out.append(p)
		return out

	## The share of `points` under the pieces drawn in front.
	func hidden(points: Array[Vector2i], box: Rect2i, foot_y: int) -> float:
		var front: Array[Piece] = before(box, foot_y)
		if front.is_empty() or points.is_empty():
			return 0.0
		var n: int = 0
		for q: Vector2i in points:
			for p: Piece in front:
				if p.covers(q):
					n += 1
					break
		return float(n) / points.size()

	func hidden_box(box: Rect2i, foot_y: int) -> float:
		if before(box, foot_y).is_empty():
			return 0.0
		var pts: Array[Vector2i] = []
		for y: int in range(box.position.y, box.end.y, 2):
			for x: int in range(box.position.x, box.end.x, 2):
				pts.append(Vector2i(x, y))
		return hidden(pts, box, foot_y)

	func hidden_picture(tex: Texture2D, at: Vector2i, foot_y: int) -> float:
		var im: Image = image_of(tex)
		var box: Rect2i = Rect2i(at, im.get_size())
		if before(box, foot_y).is_empty():
			return 0.0
		var pts: Array[Vector2i] = []
		for y: int in im.get_height():
			for x: int in im.get_width():
				if im.get_pixel(x, y).a > 0.5:
					pts.append(at + Vector2i(x, y))
		return hidden(pts, box, foot_y)

	## A standing figure (the merchant facing south) with its feet at `feet`.
	func hidden_body(feet: Vector2) -> float:
		var f: Vector2i = Vector2i(feet.round())
		var at: Vector2i = f - Vector2i(RigData.FRAME_ORIGIN)
		var box: Rect2i = Rect2i(at, Vector2i(32, 32))
		if before(box, f.y).is_empty():
			return 0.0
		if _body.is_empty():
			var im: Image = image_of(MerchantView.SHEET)
			for y: int in 32:
				for x: int in 32:
					if im.get_pixel(x, y).a > 0.5:
						_body.append(Vector2i(x, y))
		var pts: Array[Vector2i] = []
		for q: Vector2i in _body:
			pts.append(at + q)
		return hidden(pts, box, f.y)
