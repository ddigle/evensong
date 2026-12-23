class_name VillageView
extends Node2D
## 2-2c (● R68): draws the start village (world/village.gd) of a map that holds it, in both picture sets (its cells block whatever the
## set). Its ground tiles (paths, cobble, the stream: Village.Layout.cells, the dev scene's PixelLab sets), decor stamps, shade and
## the bridge lie flat on this node, which GameWorld puts above the fields and below the decals; the buildings, the oak, the well and
## the other pieces stand in the y-sorted entities by their feet, so a character walks behind and in front of them; the villagers are
## still figures there too (view only: they block nothing and every machine draws the same). The village's cells cannot be edited
## (Village.open_for); all that changes after setup is the tall piece the local player walks behind: it turns see-through (show_behind), so
## he sees himself, and what lies there (a death bag, a drop), on his own screen.

const ART: String = "res://art/village/"
const VILLAGER_ART: String = "res://art/village_front/villager/"
const SETS: PackedStringArray = ["dg", "cg", "cd", "wg"]
## A piece the local player is behind: how much of it stays, how much changes a tick, the least height (feet to top, px) that hides anyone (the
## fences, benches and walls are lower), and how far round its picture it starts. PROVISIONAL (not in docs; by eye).
const BEHIND_ALPHA: float = 0.4
const BEHIND_STEP: float = 0.08
const BEHIND_MIN_PX: float = 45.0
const BEHIND_GROW_PX: float = 8.0
## The shade's colour (its alpha is the layout's) and how wide its dithered edge is (px). PROVISIONAL (art review 2026-12-11 (2), by eye:
## the north star's shadows are warm brown-black, brief §4 / §5.6, and black greyed the grass and the stream).
const SHADE_COLOR: Color = Color8(0x3f, 0x22, 0x1f)
const SHADE_EDGE_PX: float = 2.0
## Over the stream's water the shade is cool (review of quality 12-11: the warm brown made a mauve-grey band over the blue). PROVISIONAL (by eye:
## the water's deep blue-black, the same alpha).
const SHADE_WATER: Color = Color8(0x14, 0x1c, 0x2a)

var data: WorldData
## The standing pieces and villagers (children of the entities node, freed with this view's next setup).
var standing: Array[Node2D] = []
## The ground drawn by _build_ground and its sets' pictures, read by wet_at (the shade over the stream).
var _ground_layer: TileMapLayer
var _ground_images: Dictionary[int, Image] = {}
var _flat_images: Dictionary[Rect2i, Image] = {}  # the bridge's picture (open_water_at)


func setup(p_data: WorldData, entities: Node2D) -> void:
	data = p_data
	_ground_layer = null
	_ground_images.clear()
	for n: Node in get_children():
		n.free()
	for s: Node2D in standing:
		if is_instance_valid(s):
			s.free()
	standing.clear()
	if not Village.present(data):
		return
	var l: Village.Layout = Village.layout()
	var at: Vector2 = Vector2(Village.origin_for(data.size) * Config.TILE)
	_build_ground(l, at)
	_build_flat(l, at)
	for e: Variant in l.sprites:
		var p: Dictionary = e
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Village_%s" % str(p["name"])
		sp.texture = load(ART + "props/%s.png" % str(p["name"])) as Texture2D
		sp.centered = false
		sp.light_mask = Config.LIGHT_LAYER_WORLD
		var foot: int = Village.num(p["foot"])
		sp.offset = Vector2(0.0, -foot)  # the feet at the origin, so the y-sort goes by them
		sp.position = at + Vector2(Village.num(p["x"]), Village.num(p["y"]) + foot)
		if p.get("flat", false) == true:
			sp.offset = Vector2.ZERO
			sp.position.y -= foot
			add_child(sp)  # the bridge: characters walk on it
		else:
			entities.add_child(sp)
			standing.append(sp)
	for e: Variant in l.villagers:
		var v: Dictionary = e
		var fig: Sprite2D = Sprite2D.new()
		fig.name = "Villager"
		fig.texture = load(VILLAGER_ART + "%s.png" % str(v["dir"])) as Texture2D
		fig.centered = false
		fig.light_mask = Config.LIGHT_LAYER_ACTORS
		var feet: int = Village.num(v["foot"])
		fig.offset = Vector2(0.0, Village.num(v["y"]) - feet)
		fig.position = at + Vector2(Village.num(v["x"]), feet)
		entities.add_child(fig)
		standing.append(fig)


## Whether piece `piece` hides a player with his feet at `feet`: tall, drawn in front of him, its picture over his middle.
static func hides(piece: Sprite2D, feet: Vector2) -> bool:
	if -piece.offset.y < BEHIND_MIN_PX:
		return false
	return covers(Rect2(piece.position + piece.offset, piece.texture.get_size()), piece.position.y, feet, BEHIND_GROW_PX)


## Whether a picture drawn in box `box` (world px) with its feet line at `foot_y` hides a figure with its feet at `feet`: drawn in front of
## it (its feet line lower), the figure's middle inside the box grown by `grow`. Shared with FixtureView's trees (playtest start-12).
static func covers(box: Rect2, foot_y: float, feet: Vector2, grow: float) -> bool:
	return foot_y > feet.y and box.grow(grow).has_point(feet - Vector2(0.0, 8.0))


## One tick of a covering picture's fade: toward BEHIND_ALPHA while it hides someone (`behind`), back to whole after.
static func fade(piece: CanvasItem, behind: bool) -> void:
	piece.modulate.a = move_toward(piece.modulate.a, BEHIND_ALPHA if behind else 1.0, BEHIND_STEP)


## One tick (Main, the local player's feet): the pieces that hide him fade to BEHIND_ALPHA, the others come back.
func show_behind(feet: Vector2) -> void:
	for s: Node2D in standing:
		var piece: Sprite2D = s as Sprite2D
		if piece != null:
			fade(piece, hides(piece, feet))


## perf [11]: one tick of the pieces coming back while the surface is hidden (no one of this machine is behind them there). Returns whether
## all are whole again: then Main stops calling until the surface shows.
func rest() -> bool:
	var whole: bool = true
	for s: Node2D in standing:
		var piece: Sprite2D = s as Sprite2D
		if piece != null:
			fade(piece, false)
			whole = whole and piece.modulate.a >= 1.0
	return whole


func _exit_tree() -> void:
	for s: Node2D in standing:
		if is_instance_valid(s):
			s.queue_free()
	standing.clear()


## The paths, the cobble and the stream: Wang tiles whose corners are village cells (the dual grid, as GroundView), so a tile sits
## half a cell right and down of its cell. All-grass tiles are left to the surface's own ground. Art review 2026-12-11 (1): each set's
## picture is 4x4 blocks of tiles one under the other, the straight edges different in each (start-village build.py), and every cell
## draws the block edge_block picks for it, so a long border does not repeat one edge.
func _build_ground(l: Village.Layout, at: Vector2) -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(Config.TILE, Config.TILE)
	var blocks: int = 0
	for i: int in SETS.size():
		var src: TileSetAtlasSource = TileSetAtlasSource.new()
		src.texture = load(ART + "tiles/%s.png" % SETS[i]) as Texture2D
		src.texture_region_size = Vector2i(Config.TILE, Config.TILE)
		var rows: int = src.texture.get_height() / Config.TILE
		blocks = rows / 4 if i == 0 else mini(blocks, rows / 4)
		for y: int in rows:
			for x: int in 4:
				src.create_tile(Vector2i(x, y))
		ts.add_source(src, i)
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = "VillageGround"
	layer.tile_set = ts
	layer.light_mask = Config.LIGHT_LAYER_WORLD
	layer.position = at + Vector2(Config.TILE, Config.TILE) / 2.0
	for e: Variant in l.cells:
		var c: Array = e
		var alt: int = TileSetAtlasSource.TRANSFORM_FLIP_H if Village.num(c[5]) == 1 else 0
		var cell: Vector2i = Vector2i(Village.num(c[0]), Village.num(c[1]))
		layer.set_cell(cell, SETS.find(str(c[2])), Vector2i(Village.num(c[3]), Village.num(c[4]) + 4 * edge_block(cell, blocks)), alt)
	add_child(layer)
	_ground_layer = layer


## Which of `blocks` tile blocks village cell `c` draws: an integer hash of the cell (view only; every machine draws the same).
static func edge_block(c: Vector2i, blocks: int) -> int:
	var h: int = ((c.x * 73856093) ^ (c.y * 19349663)) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) % maxi(blocks, 1)


## Flowers, pebbles and leaves of the scene (one atlas), and its shade (the chapel's shadow, the oak's): warm, with a dithered edge.
func _build_flat(l: Village.Layout, at: Vector2) -> void:
	var atlas: Texture2D = load(ART + "decor.png") as Texture2D
	for e: Variant in l.decor:
		var d: Array = e
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = atlas
		sp.centered = false
		sp.region_enabled = true
		sp.region_rect = Rect2(Village.num(d[2]), Village.num(d[3]), Village.num(d[4]), Village.num(d[5]))
		sp.position = at + Vector2(Village.num(d[0]), Village.num(d[1]))
		sp.light_mask = Config.LIGHT_LAYER_WORLD
		add_child(sp)
	for e: Variant in l.shade:
		var entry: Array = e
		var flat: Array = entry[0]
		var pts: PackedVector2Array = []
		for k: int in range(0, flat.size() - 1, 2):
			pts.append(Vector2(Village.num(flat[k]), Village.num(flat[k + 1])))
		var box: Rect2i = shade_box(pts)
		var alpha: float = entry[1]
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Shade"
		sp.texture = ImageTexture.create_from_image(shade_image(pts, alpha, box, wet_at))
		sp.centered = false
		sp.position = at + Vector2(box.position)
		add_child(sp)


## The village px whole-pixel box round shade polygon `pts`.
static func shade_box(pts: PackedVector2Array) -> Rect2i:
	var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		r = r.expand(p)
	var lo: Vector2i = Vector2i(floori(r.position.x), floori(r.position.y))
	return Rect2i(lo, Vector2i(ceili(r.end.x), ceili(r.end.y)) - lo)


## Whether village px `v` of the ground drawn here is the stream's water (a blue pixel of the tile over it: the water-grass set's water is
## the only ground with more blue than red). The tile of cell c covers village px c * TILE + TILE / 2 on (_build_ground).
func wet_at(v: Vector2i) -> bool:
	if _ground_layer == null:
		return false
	var t: int = Config.TILE
	var half: int = t >> 1
	var cell: Vector2i = Vector2i(floori((v.x - half) / float(t)), floori((v.y - half) / float(t)))
	var src: int = _ground_layer.get_cell_source_id(cell)
	if src < 0:
		return false
	var atlas: TileSetAtlasSource = _ground_layer.tile_set.get_source(src) as TileSetAtlasSource
	if not _ground_images.has(src):
		_ground_images[src] = atlas.texture.get_image()
	var inside: Vector2i = v - (cell * t + Vector2i(half, half))
	if _ground_layer.get_cell_alternative_tile(cell) & TileSetAtlasSource.TRANSFORM_FLIP_H:
		inside.x = t - 1 - inside.x
	var px: Color = _ground_images[src].get_pixelv(_ground_layer.get_cell_atlas_coords(cell) * t + inside)
	return px.a > 0.5 and px.b > px.r


## The flat pieces (the bridge), by their boxes in village px: _flat_images, filled once.
func _flat_boxes() -> Array[Rect2i]:
	if _flat_images.is_empty():
		for e: Variant in Village.layout().sprites:
			var p: Dictionary = e
			if p.get("flat", false) == true:
				var img: Image = (load(ART + "props/%s.png" % str(p["name"])) as Texture2D).get_image()
				_flat_images[Rect2i(Vector2i(Village.num(p["x"]), Village.num(p["y"])), img.get_size())] = img
	return _flat_images.keys()


## Whether village px `v` is water with nothing lying over it: not under the bridge (the ice of DustView is drawn above the flat pieces).
func open_water_at(v: Vector2i) -> bool:
	if not wet_at(v):
		return false
	for box: Rect2i in _flat_boxes():
		if box.has_point(v) and _flat_images[box].get_pixelv(v - box.position).a > 0.5:
			return false
	return true


## Art review 2026-12-11 (2): a shade polygon (village px) as a picture over box `box`: SHADE_COLOR at `alpha` on every pixel whose
## centre lies inside, a checkerboard (by village px, so two shades agree) on those within SHADE_EDGE_PX of its side, so the edge is
## dithered and not a hard line across the grass and the stream. Review of quality 12-11: over water (`wet`, village px -> bool) it is
## SHADE_WATER, so the stream goes deeper blue under the chapel's shade and not mauve-grey.
static func shade_image(pts: PackedVector2Array, alpha: float, box: Rect2i, wet: Callable = Callable()) -> Image:
	var img: Image = Image.create_empty(box.size.x, box.size.y, false, Image.FORMAT_RGBA8)
	var c: Color = Color(SHADE_COLOR, alpha)
	var cw: Color = Color(SHADE_WATER, alpha)
	for y: int in box.size.y:
		for x: int in box.size.x:
			var v: Vector2i = box.position + Vector2i(x, y)
			var p: Vector2 = Vector2(v) + Vector2(0.5, 0.5)
			if not Geometry2D.is_point_in_polygon(p, pts):
				continue
			var edge: float = INF
			for k: int in pts.size():
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[k], pts[(k + 1) % pts.size()])
				edge = minf(edge, p.distance_to(q))
			if edge >= SHADE_EDGE_PX or posmod(v.x + v.y, 2) == 0:
				img.set_pixel(x, y, cw if wet.is_valid() and wet.call(v) else c)
	return img
