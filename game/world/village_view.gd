class_name VillageView
extends Node2D
## 2-2c (● R68, R92): draws the village (world/village.gd: the front one or the oak one) of a map that holds it, in both picture sets (its cells
## block whatever the set). Its ground tiles (paths, cobble, water: Village.Layout.cells, the dev scene's PixelLab sets), decor stamps, shade and
## flat pieces (the bridge, the dock) lie on this node, which GameWorld puts above the fields and below the decals; the buildings, the oak, the
## well and the other pieces stand in the y-sorted entities by their feet, so a character walks behind and in front of them. The tall piece the
## local player walks behind turns see-through (show_behind), so he sees himself, and what lies there (a death bag, a drop), on his own screen.
##
## R92, the oak village: some pieces, shades and lights belong to a plot (Village.Plot) and show once it stands, others (the stakes on it) until then:
## update_cell reads that back from the cells after every edit, here and on a session's client, with a short moment (_rise) when it changes.
## Smoke, sails, hens and the cat are strips stepped by the wall clock, only while the surface shows. Its lamps and windows shine as the torches do
## (Lighting.show_daylight: by the hour; light only, never safety). A decor stamp goes when its grass does (the front village's never did).
## The front village's two still villagers are no longer drawn (R92).

const ART: String = Village.DIRS[Village.Kind.FRONT]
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
## R92: a window's or a fire's light at night (a lamp's is a lantern's, Config.LANTERN_LIGHT_*). PROVISIONAL (not in docs; weaker than a wall torch).
const GLOW_ENERGY: float = 0.55
## R92: a plot that rises: its pieces fade in over this long, with up to this many puffs of dust (the chimney's smoke strip, tinted) at its foot.
## PROVISIONAL (not in docs; about as long as the altar's ring of light takes to pass, AltarRaise).
const RISE_SEC: float = 1.2
const RISE_PUFFS: int = 10
const DUST_ART: String = "res://art/oak_village/props/smoke.png"
const DUST_FRAMES: int = 6
const DUST_COLOR: Color = Color8(0xc9, 0xa8, 0x7a)


## Something drawn or lit that comes or goes with a plot (`group`: from it on, `until`: before it; &"" = always). A strip has `frames` > 1.
class Part:
	var node: CanvasItem
	var group: StringName = &""
	var until: StringName = &""
	var frames: int = 1
	var fps: float = 0.0
	var phase: float = 0.0
	## What is drawn right over this piece (the mill's sails, a house's smoke): it turns see-through with it.
	var over: Array[Sprite2D] = []


var data: WorldData
## The standing pieces (children of the entities node, freed with this view's next setup), those of plots that do not stand (hidden) too.
var standing: Array[Node2D] = []
var kind: int = Village.Kind.NONE
var _layout: Village.Layout
var _origin: Vector2i = Vector2i.ZERO
var _entities: Node2D
## Which plots stand, as shown now; what belongs to one; the strips; the pieces tall enough to hide someone; the lights (Lighting.torches').
var _raised: Dictionary[StringName, bool] = {}
var _parts: Array[Part] = []
var _animated: Array[Part] = []
var _tall: Array[Part] = []
var _lights: Array[PointLight2D] = []
## R92: the decor stamps by village cell (the oak village's only).
var _stamps: Dictionary[Vector2i, Sprite2D] = {}
var _tweens: Array[Tween] = []
var _puffs: Array[Sprite2D] = []
## The ground drawn by _build_ground and its sets' pictures, read by wet_at (the shade over the stream).
var _ground_layer: TileMapLayer
var _ground_images: Dictionary[int, Image] = {}
var _flat_images: Dictionary[Rect2i, Image] = {}  # the flat pieces' pictures (open_water_at)


## `lights`: where its lamps' and windows' lights go (GameWorld: Lighting.torches; null: none).
func setup(p_data: WorldData, entities: Node2D, lights: Node2D = null) -> void:
	_clear()
	data = p_data
	_entities = entities
	kind = Village.kind_of(data)
	_layout = Village.layout(kind)
	if kind != Village.Kind.NONE:
		_origin = Village.origin_of(data)
		for p: Village.Plot in _layout.plots:
			_raised[p.id] = Village.raised(data, p.id)
		var at: Vector2 = Vector2(_origin * Config.TILE)
		_build_ground(_layout, at)
		_build_flat(_layout, at)
		_build_pieces(at)
		if lights != null:
			_build_lights(at, lights)
		for part: Part in _parts:
			part.node.visible = _shown(part)
	_follow_visibility()


func _clear() -> void:
	settle()
	_ground_layer = null
	_ground_images.clear()
	_flat_images.clear()
	_raised.clear()
	_parts.clear()
	_animated.clear()
	_tall.clear()
	_stamps.clear()
	for n: Node in get_children():
		n.free()
	for list: Array in [standing, _lights]:
		for v: Variant in list:
			if is_instance_valid(v):
				var n: Node = v
				n.free()
	standing.clear()
	_lights.clear()


func _part(node: CanvasItem, group: Variant, until: Variant = "") -> Part:
	var part: Part = Part.new()
	part.node = node
	part.group = StringName(str(group))
	part.until = StringName(str(until))
	_parts.append(part)
	return part


func _shown(part: Part) -> bool:
	return (part.group.is_empty() or _raised.get(part.group, false)) and (part.until.is_empty() or not _raised.get(part.until, false))


func _build_pieces(at: Vector2) -> void:
	var last: Array[Part] = []  # the tall ones so far: the file lists the pieces by their feet
	for e: Variant in _layout.sprites:
		var p: Dictionary = e
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Village_%s" % str(p["name"])
		sp.texture = load(_layout.art + "props/%s.png" % str(p["name"])) as Texture2D
		sp.centered = false
		sp.light_mask = Config.LIGHT_LAYER_WORLD
		var foot: int = Village.num(p["foot"])
		sp.offset = Vector2(0.0, -foot)  # the feet at the origin, so the y-sort goes by them
		sp.position = at + Vector2(Village.num(p["x"]), Village.num(p["y"]) + foot)
		var part: Part = _part(sp, p.get("group", ""), p.get("until", ""))
		part.frames = Village.num(p.get("frames", 1))
		if part.frames > 1:
			sp.hframes = part.frames
			part.fps = Village.num(p["fps"])
			part.phase = float(posmod(Village.num(p["x"]) * 7 + Village.num(p["y"]) * 3, part.frames * 10)) / 10.0
			_animated.append(part)
		if p.get("flat", false) == true:
			sp.offset = Vector2.ZERO
			sp.position.y -= foot
			add_child(sp)  # the bridge, the dock: characters walk on it
			continue
		_entities.add_child(sp)
		standing.append(sp)
		var under_it: Part = null
		if part.frames > 1:
			for t: Part in last:
				var body: Sprite2D = t.node as Sprite2D
				# build.py puts a building's strips one px in front of it
				if t.group == part.group and is_equal_approx(sp.position.y, body.position.y + 1.0) and box_of(body).intersects(box_of(sp)):
					under_it = t
		if under_it != null:
			under_it.over.append(sp)
		elif foot >= BEHIND_MIN_PX:
			last.append(part)
			_tall.append(part)


## R92: a light for each lamp and window of the oak village, on with the plot it is of (the front village's one lamp is FixtureView's).
func _build_lights(at: Vector2, lights: Node2D) -> void:
	for e: Variant in _layout.lamps:
		var a: Array = e
		_add_light(lights, "VillageLamp", Config.LANTERN_LIGHT_RADIUS_PX, Config.LANTERN_LIGHT_ENERGY, at + Vector2(Village.num(a[0]), Village.num(a[1])), a[2])
	for e: Variant in _layout.glows:
		var a: Array = e
		_add_light(lights, "VillageGlow", Village.num(a[2]), GLOW_ENERGY, at + Vector2(Village.num(a[0]), Village.num(a[1])), a[3])


func _add_light(lights: Node2D, called: String, radius: int, energy: float, at: Vector2, group: Variant) -> void:
	var l: PointLight2D = TorchLight.make(radius, energy, at)
	l.name = called
	lights.add_child(l)
	_lights.append(l)
	_part(l, group)


# --- R92: what changes with the cells --------------------------------------------------------------------------------------------------

## Map tile `c` was edited (GameWorld.apply_edit; its placeable, or what lies or grows on it): its decor stamp, and its plot when that now stands.
func update_cell(c: Vector2i) -> void:
	if kind == Village.Kind.NONE:
		return
	var v: Vector2i = c - _origin
	if _stamps.has(v):
		_stamps[v].visible = DecorView.free_grass(data, c)
	var p: Village.Plot = _layout.plot_at.get(v, null)
	if p == null:
		return
	var now: bool = Village.raised(data, p.id)
	if now == _raised[p.id]:
		return
	_raised[p.id] = now
	var fresh: Array[Part] = []
	for part: Part in _parts:
		if part.group == p.id or part.until == p.id:
			part.node.visible = _shown(part)
			if part.node.visible and part.group == p.id and not part.node is Light2D:
				fresh.append(part)
	if now and is_visible_in_tree():
		_rise(p, fresh)


## A floor edit at vertex `c`: it and its 8 neighbours may not be free grass any more (DecorView.update_around's rule).
func update_around(c: Vector2i) -> void:
	if _stamps.is_empty():
		return
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			update_cell(c + Vector2i(dx, dy))


## View only: plot `p`'s pieces fade in where they stand while dust goes up along its foot.
func _rise(p: Village.Plot, fresh: Array[Part]) -> void:
	var t: Tween = create_tween().set_parallel(true)
	_tweens.append(t)
	for part: Part in fresh:
		part.node.self_modulate.a = 0.0  # not modulate: show_behind's
		t.tween_property(part.node, ^"self_modulate:a", 1.0, RISE_SEC)
	var foot: Array[Vector2i] = []
	for c: Vector2i in p.cells:
		if not p.cells.has(c + Vector2i.DOWN):
			foot.append(c)
	var step: int = maxi(1, ceili(float(foot.size()) / RISE_PUFFS))
	for i: int in range(0, foot.size(), step):
		var puff: Sprite2D = Sprite2D.new()
		puff.name = "VillageDust"
		puff.texture = load(DUST_ART) as Texture2D
		puff.hframes = DUST_FRAMES
		puff.modulate = DUST_COLOR
		puff.light_mask = Config.LIGHT_LAYER_WORLD
		puff.offset = Vector2(0.0, -puff.texture.get_height() / 2.0)
		puff.position = Vector2((_origin + foot[i]) * Config.TILE) + Vector2(Config.TILE / 2.0, Config.TILE + 2.0)
		_entities.add_child(puff)
		_puffs.append(puff)
		t.tween_property(puff, ^"frame", DUST_FRAMES - 1, RISE_SEC * 0.6).set_delay(RISE_SEC * 0.05 * (i % 5))
	t.chain().tween_callback(_risen.bind(t))


## A rise is over: its tween goes, and the dust once no plot rises any more.
func _risen(t: Tween) -> void:
	_tweens.erase(t)
	if _tweens.is_empty():
		settle()


## The plots that stand, as shown (VillagerFolk: whose people are here).
func standing_plots() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _raised:
		if _raised[id]:
			out.append(id)
	return out


## Every plot as it stands, no moment left (a world just opened shows its houses as they are).
func settle() -> void:
	for t: Tween in _tweens:
		t.kill()
	_tweens.clear()
	for part: Part in _parts:
		if is_instance_valid(part.node):
			part.node.self_modulate.a = 1.0
	for puff: Sprite2D in _puffs:
		if is_instance_valid(puff):
			puff.queue_free()
	_puffs.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_follow_visibility()


## The strips step only while this map shows, and only when there are any.
func _follow_visibility() -> void:
	set_process(not _animated.is_empty() and is_visible_in_tree())


func _process(_delta: float) -> void:
	show_frames(Time.get_ticks_msec())


## The strips as they stand `ms` milliseconds in.
func show_frames(ms: int) -> void:
	for part: Part in _animated:
		if part.node.visible:
			var sp: Sprite2D = part.node as Sprite2D
			var f: int = int(ms * part.fps / 1000.0 + part.phase) % part.frames
			if sp.frame != f:
				sp.frame = f


## The box piece `piece` is drawn in (world px; a strip: one frame of it).
static func box_of(piece: Sprite2D) -> Rect2:
	return Rect2(piece.position + piece.offset, Vector2(piece.texture.get_width() / float(piece.hframes), piece.texture.get_height()))


## Whether piece `piece` hides a player with his feet at `feet`: tall, drawn in front of him, its picture over his middle.
static func hides(piece: Sprite2D, feet: Vector2) -> bool:
	if -piece.offset.y < BEHIND_MIN_PX:
		return false
	return covers(box_of(piece), piece.position.y, feet, BEHIND_GROW_PX)


## Whether a picture drawn in box `box` (world px) with its feet line at `foot_y` hides a figure with its feet at `feet`: drawn in front of
## it (its feet line lower), the figure's middle inside the box grown by `grow`. Shared with FixtureView's trees (playtest start-12).
static func covers(box: Rect2, foot_y: float, feet: Vector2, grow: float) -> bool:
	return foot_y > feet.y and box.grow(grow).has_point(feet - Vector2(0.0, 8.0))


## One tick of a covering picture's fade: toward BEHIND_ALPHA while it hides someone (`behind`), back to whole after.
static func fade(piece: CanvasItem, behind: bool) -> void:
	piece.modulate.a = move_toward(piece.modulate.a, BEHIND_ALPHA if behind else 1.0, BEHIND_STEP)


## One tick (Main, the local player's feet): the pieces that hide him fade to BEHIND_ALPHA, the others come back. A piece fades whole: with what
## is drawn over it, and behind the mill's sails too.
func show_behind(feet: Vector2) -> void:
	for part: Part in _tall:
		var piece: Sprite2D = part.node as Sprite2D
		var behind: bool = piece.visible and hides(piece, feet)
		if piece.visible and not behind:
			for o: Sprite2D in part.over:
				behind = behind or o.texture.get_height() >= BEHIND_MIN_PX and hides(o, feet)
		_fade_part(part, behind)


func _fade_part(part: Part, behind: bool) -> void:
	if not behind and part.node.modulate.a >= 1.0:
		return
	fade(part.node, behind)
	for o: Sprite2D in part.over:
		o.modulate.a = part.node.modulate.a


## perf [11]: one tick of the pieces coming back while the surface is hidden (no one of this machine is behind them there). Returns whether
## all are whole again: then Main stops calling until the surface shows.
func rest() -> bool:
	var whole: bool = true
	for part: Part in _tall:
		_fade_part(part, false)
		whole = whole and part.node.modulate.a >= 1.0
	return whole


func _exit_tree() -> void:
	settle()
	for s: Node2D in standing:
		if is_instance_valid(s):
			s.queue_free()
	standing.clear()
	_parts.clear()
	_animated.clear()
	_tall.clear()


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
	var atlas: Texture2D = load(l.art + "decor.png") as Texture2D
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
		if l.kind == Village.Kind.OAK:
			var v: Vector2i = Vector2i(sp.position - at) / Config.TILE
			sp.visible = DecorView.free_grass(data, _origin + v)
			_stamps[v] = sp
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
		if entry.size() > 2:
			_part(sp, entry[2])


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
		for e: Variant in _layout.sprites:
			var p: Dictionary = e
			if p.get("flat", false) == true:
				var img: Image = (load(_layout.art + "props/%s.png" % str(p["name"])) as Texture2D).get_image()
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
