class_name BuildGhost
extends Node2D
## M7b: where the selected build piece would go (items/building.gd; ○ gameplay-design §3.3 "그리드 스냅 배치"): the piece's
## own picture on the aimed tile (grid-snapped: the target tile), every other pixel only (a checkerboard on the world's
## pixel grid, so it reads as not yet built and every drawn pixel is exact), and a 1 px outline of the tiles it would block
## (a wall or a door: its tile and its face tile; a lantern post: its tile; a floor piece: its tile). Faith gold when it may
## go there, deep red (the checkerboard too) when not (Building.refusal). PLACEHOLDER drawn in code (brief §4 colours, like
## the M5b AltarGhost); unshaded so the evening does not hide it. Main shows it while the local player has a piece
## selected, between the ground and the entities like the target marker.

const GOLD: Color = Color8(0xf4, 0xc9, 0x5d)   # brief §4 faith
const RED: Color = Color8(0x5c, 0x10, 0x10)    # brief §4 deep red

var cell: Vector2i = Vector2i.ZERO
var piece: StringName = &""
var allowed: bool = false
## playtest (craft-2): a station or the chest instead of a piece (WorldItems.FOOTPRINT_OF; PLACEABLE_NONE = a piece): its picture on footprint
## `rect` (WorldItems.place_rect_from, where a click puts it), the footprint's 1 px outline, and its tiles that are themselves refused
## (`bad`: WorldItems.tile_refusal or someone's feet on them) under a deep red checkerboard. Gold / red as for a piece
## (WorldItems.place_refusal).
var placeable: int = WorldData.PLACEABLE_NONE
var rect: Rect2i = Rect2i()
var bad: Array[Vector2i] = []
## Main's cache: what the last answer was worked out for (cell, piece, world revision, pieces held, tick bucket).
var key: Array = []

## playtest2 base-7: the 1 px outline is drawn from this child above the entities (z 1; unshaded like the ghost): a ghost on the tile just
## above a station or a tree was hidden whole under its picture. The filled ghost stays below the entities (under the player).
var outline: Node2D = null
## The 3D view stands what would be put down there itself (Ghost3D): only what lies flat is drawn here (the outline, the refused tiles, a floor piece).
var stands: bool = false:
	set(v):
		stands = v
		_redraw()
## And through a camera of whole dots that lays these as well, in its own: nothing is drawn here.
var lies: bool = false:
	set(v):
		lies = v
		_redraw()

static var _images: Dictionary[String, ImageTexture] = {}


func _init() -> void:
	name = &"BuildGhost"
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	visible = false
	outline = Node2D.new()
	outline.name = &"Outline"
	outline.z_index = 1
	outline.use_parent_material = true
	outline.draw.connect(_draw_outline)
	add_child(outline)


func _redraw() -> void:
	queue_redraw()
	outline.queue_redraw()


## Shows piece `p_piece` on tile `p_cell` (allowed or not); an empty piece hides it.
func show_at(p_piece: StringName, p_cell: Vector2i, p_allowed: bool) -> void:
	visible = not p_piece.is_empty()
	position = Vector2(p_cell * Config.TILE)
	if placeable == WorldData.PLACEABLE_NONE and piece == p_piece and cell == p_cell and allowed == p_allowed:
		return
	placeable = WorldData.PLACEABLE_NONE
	piece = p_piece
	cell = p_cell
	allowed = p_allowed
	_redraw()


## playtest (craft-2): shows placeable `p` (a station, the chest) on footprint `p_rect` (allowed or not), tiles `p_bad` refused themselves.
func show_station(p: int, p_rect: Rect2i, p_allowed: bool, p_bad: Array[Vector2i]) -> void:
	visible = p_rect.has_area()
	position = Vector2(p_rect.position * Config.TILE)
	if placeable == p and rect == p_rect and allowed == p_allowed and bad == p_bad:
		return
	placeable = p
	piece = &""
	rect = p_rect
	allowed = p_allowed
	bad = p_bad.duplicate()
	_redraw()


func hide_ghost() -> void:
	visible = false
	key = []


## The tiles it would take (none: hidden): a station's footprint, a piece's outline_rect.
func tiles() -> Rect2i:
	if not visible:
		return Rect2i()
	return rect if placeable != WorldData.PLACEABLE_NONE else Rect2i(cell, outline_rect(piece).size / Config.TILE)


func _draw() -> void:
	if lies:
		return
	if placeable != WorldData.PLACEABLE_NONE:
		_draw_station()
		return
	if piece.is_empty() or (stands and piece != Building.STONE_FLOOR):
		return
	draw_texture(texture_for(piece, allowed), Vector2(art_offset(piece)))


## playtest2 base-7: the outline child's drawing (outline_points, gold or red).
func _draw_outline() -> void:
	if lies:
		return
	var c: Color = GOLD if allowed else RED
	for p: Vector2i in outline_points():
		outline.draw_rect(Rect2(Vector2(p), Vector2.ONE), c)


## The outline's pixels from the ghost's position: the piece's (outline_pixels) or the station's footprint border (none when hidden).
func outline_points() -> Array[Vector2i]:
	if placeable != WorldData.PLACEABLE_NONE:
		var out: Array[Vector2i] = []
		var at: Vector2i = rect.position * Config.TILE
		for p: Vector2i in AltarGhost.outline_pixels(rect):
			out.append(p - at)
		return out
	if piece.is_empty():
		return [] as Array[Vector2i]
	return outline_pixels(piece)


## playtest (craft-2): the station's picture (FixtureView.furniture_origin on the footprint, its opaque pixels on the world's even squares),
## the refused tiles' deep red checkerboard (the footprint's outline: the outline child's).
func _draw_station() -> void:
	var origin: Vector2i = FixtureView.furniture_origin(placeable, rect)
	var at: Vector2i = rect.position * Config.TILE
	if not stands:
		draw_texture(station_texture(placeable, allowed, posmod(origin.x + origin.y, 2)), Vector2(origin - at))
	for t: Vector2i in bad:
		var lo: Vector2i = (t - rect.position) * Config.TILE
		for y: int in Config.TILE:
			for x: int in Config.TILE:
				if posmod(x + y, 2) == 0:
					draw_rect(Rect2(Vector2(lo + Vector2i(x, y)), Vector2.ONE), RED)


## playtest (craft-2): placeable `p`'s ghost picture (FixtureView.furniture_texture's opaque pixels where (x + y + `parity`) is even), in its
## own colours when `p_allowed`, else all RED.
static func station_texture(p: int, p_allowed: bool, parity: int) -> ImageTexture:
	var k: String = "station/%d/%s/%d" % [p, p_allowed, parity]
	if not _images.has(k):
		var src: Image = LightGen.to_rgba8(FixtureView.furniture_texture(p).get_image())
		var out: Image = Image.create_empty(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
		for y: int in src.get_height():
			for x: int in src.get_width():
				var px: Color = src.get_pixel(x, y)
				if px.a8 < 128 or posmod(x + y + parity, 2) != 0:
					continue
				out.set_pixel(x, y, Color(px.r, px.g, px.b, 1.0) if p_allowed else RED)
		_images[k] = ImageTexture.create_from_image(out)
	return _images[k]


## Where the piece's picture's top-left sits from the tile's top-left (px).
static func art_offset(p_piece: StringName) -> Vector2i:
	if p_piece == Building.LANTERN:
		return FixtureView.post_origin(Vector2i.ZERO)
	return Vector2i.ZERO


## The piece's picture as built alone (no neighbours): a wall = the lone top + the lone face below it, a door = the lone top
## + the closed door, a floor = the lone floor piece, a lantern = the post (RGBA8).
static func piece_image(p_piece: StringName) -> Image:
	var sheet: Image = LightGen.to_rgba8(BuildView.sheet().get_image())
	var t: int = Config.TILE
	match p_piece:
		Building.STONE_WALL, Building.DOOR:
			var img: Image = Image.create_empty(t, t + BuildView.FACE_SIZE.y, false, Image.FORMAT_RGBA8)
			img.blit_rect(sheet, Rect2i(0, 0, t, t), Vector2i.ZERO)
			var face: Vector2i = Vector2i(0, BuildView.DOORS_Y if p_piece == Building.DOOR else BuildView.FABLE_FACES_Y)
			img.blend_rect(sheet, Rect2i(face, BuildView.FACE_SIZE), Vector2i(0, t))
			return img
		Building.STONE_FLOOR:
			return sheet.get_region(Rect2i(Vector2i(0, BuildView.FLOORS_Y), Vector2i(t, t)))
		Building.LANTERN:
			return LightGen.to_rgba8(FixtureView.FABLE_POST.get_image())
	return Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)


## The ghost picture: piece_image's opaque pixels on the world's even checkerboard squares ((x + y) even in world px, the
## tile's top-left being even), in their own colours when `p_allowed`, else all RED.
static func ghost_image(p_piece: StringName, p_allowed: bool) -> Image:
	var src: Image = piece_image(p_piece)
	var off: Vector2i = art_offset(p_piece)
	var out: Image = Image.create_empty(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var px: Color = src.get_pixel(x, y)
			if px.a8 < 128 or posmod(x + off.x + y + off.y, 2) != 0:
				continue
			out.set_pixel(x, y, Color(px.r, px.g, px.b, 1.0) if p_allowed else RED)
	return out


static func texture_for(p_piece: StringName, p_allowed: bool) -> ImageTexture:
	var k: String = "%s/%s" % [p_piece, p_allowed]
	if not _images.has(k):
		_images[k] = ImageTexture.create_from_image(ghost_image(p_piece, p_allowed))
	return _images[k]


## The tiles the piece would block, from its tile (a wall or a door: it and the tile below; else the tile alone).
static func outline_rect(p_piece: StringName) -> Rect2i:
	if Walls.is_wall_kind(Building.wall_kind_of(p_piece)):
		return Rect2i(0, 0, Config.TILE, 2 * Config.TILE)
	return Rect2i(0, 0, Config.TILE, Config.TILE)


## The outline's pixels (from the tile's top-left): the border of outline_rect.
static func outline_pixels(p_piece: StringName) -> Array[Vector2i]:
	var r: Rect2i = outline_rect(p_piece)
	var out: Array[Vector2i] = []
	var hi: Vector2i = r.end - Vector2i.ONE
	for x: int in range(r.position.x, hi.x + 1):
		out.append(Vector2i(x, r.position.y))
		out.append(Vector2i(x, hi.y))
	for y: int in range(r.position.y + 1, hi.y):
		out.append(Vector2i(r.position.x, y))
		out.append(Vector2i(hi.x, y))
	return out
