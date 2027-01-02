class_name DecorView
extends Node2D
## 2-2b (● R67): small ground decor on the surface's grass (assets/concept/04-env/fable-surface decor_f01_*:
## grass tufts, a pebble, flowers, leaves, a fern). The front-village picture is full of small props, and ground drawn from tiles
## alone looked regular (fable-draft prompts.md §6). View only: nothing goes into WorldData, nothing blocks or can be picked,
## and every machine draws the same (WangTable.hash01 of the tile). A tile gets decor when it and its 8 neighbours are grass
## and it holds nothing (no gatherable or crop, placeable, built wall or floor piece). GameWorld puts it right above the fields
## (grass only, so the two never meet; below the decals and the entities) and updates the tiles an edit touches.
##
## The first dungeon's floor has its own (assets/concept/04-env/fable-dungeon1 decor_floor_f01: stones, ash, bones, shards; decor_grave_f01:
## grave slabs flush with the floor), by the same rules: view only, by tile, on floor that holds nothing. Things lie along the walls more
## than in the open, where the fights are. What is on the walls' faces is CaveView's (under its cracks).

const PATHS: PackedStringArray = [
	"res://art/fable/decor_f01_1.png", "res://art/fable/decor_f01_2.png", "res://art/fable/decor_f01_3.png",
	"res://art/fable/decor_f01_4.png", "res://art/fable/decor_f01_5.png", "res://art/fable/decor_f01_6.png",
	"res://art/fable/decor_f01_7.png", "res://art/fable/decor_f01_8.png", "res://art/fable/decor_f01_9.png",
	"res://art/fable/decor_f01_10.png", "res://art/fable/decor_f01_11.png", "res://art/fable/decor_f01_12.png",
	"res://art/fable/decor_f01_13.png",
]
## The first TUFTS pictures are grass tufts.
const TUFTS: int = 2
## PROVISIONAL (not in docs; picked by eye against village_front_v01): the share of free grass tiles with decor, and of those
## the share that are grass tufts.
const DENSITY: float = 0.14
const TUFT_SHARE: float = 0.7
## A picture's feet sit this far above the tile's bottom edge, then move by up to OFFSET px each way (by tile) so the decor
## does not line up on the grid.
const FOOT_LIFT: int = 2
const OFFSET: Vector2i = Vector2i(4, 2)

const CAVE_DIR: String = "res://art/fable/dungeon1/"
## The floor sheet's 16x16 pictures in order: the stones, the ash and bones, the rare ones (an urn's shards, a heap of bones, a horned skull).
const CAVE_STONES: int = 4
const CAVE_BONES: int = 5
const CAVE_RARE: int = 3
## pick_cave of a grave slab (2 looks, 16x32: the tile and the one above it).
const CAVE_GRAVE: int = CAVE_STONES + CAVE_BONES + CAVE_RARE
## PROVISIONAL (not in docs; picked by eye in the game): the share of free floor tiles with decor beside a wall and in the open, of those the
## shares of stones and bones (the rest is rare ones). Graves lie in rows: in CAVE_GRAVE_SHARE of the CAVE_GRAVE_PLOT blocks of tiles, every
## second tile across and every third down, and CAVE_GRAVE_KEPT of those are still there.
const CAVE_DENSITY_WALL: float = 0.12
const CAVE_DENSITY_OPEN: float = 0.045
const CAVE_STONE_SHARE: float = 0.55
const CAVE_BONE_SHARE: float = 0.35
const CAVE_GRAVE_PLOT: Vector2i = Vector2i(6, 6)
const CAVE_GRAVE_SHARE: float = 0.22
const CAVE_GRAVE_KEPT: float = 0.8

var data: WorldData
## The buried room and what its floor shows once it is open (BuriedRoom), in the place of what would lie there by tile.
var _buried: Rect2i = Rect2i()
var _in_it: Dictionary[Vector2i, int] = {}
var sprites: Dictionary[Vector2i, Sprite2D] = {}
## Goes up when a surface tile is looked at again (an edit there) or a cave tile's decor changes; by square of SQUARE tiles, the revision of its last
## one (Decor3D and Relics3D redraw only those).
const SQUARE: int = 16
const AROUND: int = 3
var revision: int = 0
var changed: Dictionary[Vector2i, int] = {}
## Told of each of `sprites` that gets a picture, while another draws some of them in its own way (Decor3D).
var shown: Callable = Callable()

static var _textures: Array[Texture2D] = []
static var _cave_textures: Array[AtlasTexture] = []
static var _cave_looks: Dictionary[Vector2i, PackedInt32Array] = {}
static var _cave_spots: Dictionary[Vector2i, PackedByteArray] = {}


static func textures() -> Array[Texture2D]:
	if _textures.is_empty():
		for p: String in PATHS:
			_textures.append(load(p) as Texture2D)
	return _textures


func setup(p_data: WorldData) -> void:
	data = p_data
	changed.clear()
	for c: Vector2i in sprites:
		sprites[c].free()
		_mark(c)
	sprites.clear()
	if Config.look_of(data.map_id) == Config.MAP_DUNGEON2:
		return
	_buried = BuriedRoom.site(data)
	_in_it = BuriedRoom.relics(data)
	if data.map_id == Config.MAP_SURFACE:
		for y: int in range(0, data.size.y, SQUARE):
			for x: int in range(0, data.size.x, SQUARE):
				_mark(Vector2i(x, y))
		for y: int in data.size.y:
			for x: int in data.size.x:
				if _has_some(Vector2i(x, y)):
					_update_grass(Vector2i(x, y))
		return
	var spots: PackedByteArray = cave_spots(data.size)  # made here, not on the first blow
	for y: int in data.size.y:
		for x: int in data.size.x:
			if spots[y * data.size.x + x] != 0 or _in_it.has(Vector2i(x, y)):
				_update_cave(Vector2i(x, y))


## The decor picture tile `c` shows (an index into PATHS), or -1.
static func pick(p_data: WorldData, c: Vector2i) -> int:
	if not _has_some(c) or not free_grass(p_data, c) or Village.near(p_data, c):
		return -1  # 2-2c: the start village has its own stamps (VillageView)
	var k: float = WangTable.hash01(c.x * 3 + 11, c.y * 5 + 17)
	if k < TUFT_SHARE:
		return mini(TUFTS - 1, int(k / TUFT_SHARE * TUFTS))
	var others: int = PATHS.size() - TUFTS
	return TUFTS + mini(others - 1, int((k - TUFT_SHARE) / (1.0 - TUFT_SHARE) * others))


## Whether surface tile `c` has decor where it is free grass.
static func _has_some(c: Vector2i) -> bool:
	return WangTable.hash01(c.x + 7919, c.y + 104729) < DENSITY


## Tile `c` and its 8 neighbours are grass and `c` holds nothing.
static func free_grass(p_data: WorldData, c: Vector2i) -> bool:
	return free_ground(p_data, c, Terrain.GRASS)


static func free_ground(p_data: WorldData, c: Vector2i, terrain: int) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if p_data.terrain_at(c + Vector2i(dx, dy)) != terrain:
				return false
	for layer: int in [WorldData.Layer.VEGETATION, WorldData.Layer.PLACEABLE, WorldData.Layer.WALL, WorldData.Layer.FLOOR_PIECE]:
		if p_data.get_value(layer, c) != 0:
			return false
	return true


## Redraws tile `c` (an edit of its vegetation, placeable, wall or floor piece).
func update_cell(c: Vector2i) -> void:
	if data == null:
		return
	if data.map_id == Config.MAP_DUNGEON:  # a wall's face is the tile below it, and a tile's decor looks at the rock two rows up and down
		var spots: PackedByteArray = cave_spots(data.size)
		for y: int in range(maxi(c.y - 2, 0), mini(c.y + 4, data.size.y)):
			for x: int in range(maxi(c.x - 1, 0), mini(c.x + 2, data.size.x)):
				if spots[y * data.size.x + x] != 0:
					_update_cave(Vector2i(x, y))
		if _buried.has_point(c) and BuriedRoom.is_open(data):  # the last of its rock shows all of it
			for at: Vector2i in BuriedRoom.cells(_buried):
				_update_cave(at)
		return
	if data.map_id != Config.MAP_SURFACE:
		return
	_mark(c)
	_mark(c + Vector2i(0, 1))  # a built wall's face covers it
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)] as Array[Vector2i]:
		_mark((c + d * AROUND).clamp(Vector2i.ZERO, data.size - Vector2i.ONE))  # R107: what grows round it (Decor3D._growing)
	_update_grass(c)


func _update_grass(c: Vector2i) -> void:
	var want: int = pick(data, c)
	var s: Sprite2D = sprites.get(c, null)
	if want < 0:
		if s != null:
			s.free()
			sprites.erase(c)
		return
	var tex: Texture2D = textures()[want]
	if s == null:
		s = Sprite2D.new()
		s.centered = false
		s.light_mask = Config.LIGHT_LAYER_WORLD
		add_child(s)
		sprites[c] = s
	s.texture = tex
	var ox: int = int(WangTable.hash01(c.x + 31, c.y + 57) * (2 * OFFSET.x + 1)) - OFFSET.x
	var oy: int = int(WangTable.hash01(c.x + 71, c.y + 13) * (2 * OFFSET.y + 1)) - OFFSET.y
	var size: Vector2i = Vector2i(tex.get_size())
	s.position = Vector2(c.x * Config.TILE + Config.TILE / 2 + ox - size.x / 2,
		(c.y + 1) * Config.TILE - FOOT_LIFT + oy - size.y)
	if shown.is_valid():
		shown.call(s)


## Tile `c` may look different now.
func _mark(c: Vector2i) -> void:
	revision += 1
	changed[c / SQUARE] = revision


## A floor edit at vertex `v` changes whether v and its 8 neighbours are free grass.
func update_around(v: Vector2i) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			update_cell(v + Vector2i(dx, dy))


# --- the first dungeon ------------------------------------------------------------------------------------------------------------

## The floor sheet's pictures trimmed to what is drawn, then the grave slabs.
static func cave_textures() -> Array[AtlasTexture]:
	if _cave_textures.is_empty():
		for file: String in ["decor_floor_f01.png", "decor_grave_f01.png"]:
			var sheet: Texture2D = load(CAVE_DIR + file) as Texture2D
			var img: Image = LightGen.to_rgba8(sheet.get_image())
			for i: int in img.get_width() / Config.TILE:
				var cell: Rect2i = Rect2i(i * Config.TILE, 0, Config.TILE, img.get_height())
				var used: Rect2i = img.get_region(cell).get_used_rect()
				var a: AtlasTexture = AtlasTexture.new()
				a.atlas = sheet
				a.region = Rect2(cell.position + used.position, used.size)
				_cave_textures.append(a)
	return _cave_textures


## Open cave floor that holds nothing.
static func free_floor(p_data: WorldData, c: Vector2i) -> bool:
	return not Walls.is_face(p_data, c) and holds_nothing(p_data, c)


## The tile itself, whether or not rock stands behind it.
static func holds_nothing(p_data: WorldData, c: Vector2i) -> bool:
	if not p_data.in_bounds(c):
		return false
	for layer: int in [WorldData.Layer.VEGETATION, WorldData.Layer.PLACEABLE, WorldData.Layer.WALL, WorldData.Layer.FLOOR_PIECE]:
		if p_data.get_value(layer, c) != 0:
			return false
	return true


## The decor cave tile `c` shows (an index into cave_textures), or -1. What lies on the tiles around it does not count, only the rock does: a
## torch put down takes the decor of its own tile and changes nothing beside it.
static func pick_cave(p_data: WorldData, c: Vector2i) -> int:
	if not free_floor(p_data, c) or _grave_spot(p_data, c + Vector2i(0, 1)):
		return -1
	if _grave_spot(p_data, c):  # whole or not at all: its upper half is on the tile above
		return CAVE_GRAVE + int(WangTable.hash01(c.x * 3 + 11, c.y * 5 + 17) * 2.0) if free_floor(p_data, c + Vector2i(0, -1)) else -1
	if WangTable.hash01(c.x + 7919, c.y + 104729) >= (CAVE_DENSITY_OPEN if _all_ground(p_data, c, -1) else CAVE_DENSITY_WALL):
		return -1
	return cave_looks(p_data.size)[c.y * p_data.size.x + c.x] / 2


## The floor picture every tile of a cave of `size` shows if it shows one (picture * 2, + 1 mirrored; -1 never), by tile like the rest. Left to
## chance, the same stones lay side by side like a stamp: each tile takes, of its kind (stones, bones, rare ones), the picture whose nearest
## other one is farthest away, turned the other way round than that one. The tiles with decor even in the open choose first.
static func cave_looks(size: Vector2i) -> PackedInt32Array:
	if _cave_looks.has(size):
		return _cave_looks[size]
	var looks: PackedInt32Array = []
	looks.resize(size.x * size.y)
	looks.fill(-1)
	var at: Array[PackedVector2Array] = []
	at.resize(CAVE_GRAVE)
	for open: bool in [true, false]:
		for n: int in looks.size():
			var c: Vector2i = Vector2i(n % size.x, n / size.x)
			var h: float = WangTable.hash01(c.x + 7919, c.y + 104729)
			if h >= CAVE_DENSITY_WALL or (h < CAVE_DENSITY_OPEN) != open:
				continue
			var k: float = WangTable.hash01(c.x * 3 + 11, c.y * 5 + 17)
			var kind: Vector2i = Vector2i(0, CAVE_STONES)  # its first picture, how many
			if k >= CAVE_STONE_SHARE + CAVE_BONE_SHARE:
				kind = Vector2i(CAVE_STONES + CAVE_BONES, CAVE_RARE)
			elif k >= CAVE_STONE_SHARE:
				kind = Vector2i(CAVE_STONES, CAVE_BONES)
			var turn: int = int(WangTable.hash01(c.x * 7 + 43, c.y * 11 + 29) * kind.y * 2)  # chance decides while nothing is near
			var farthest: float = -1.0
			for i: int in kind.y:
				var picture: int = kind.x + (turn / 2 + i) % kind.y
				var nearest: float = INF
				var look: int = picture * 2 + turn % 2
				for p: Vector2 in at[picture]:
					if p.distance_squared_to(c) < nearest:
						nearest = p.distance_squared_to(c)
						look = looks[int(p.y) * size.x + int(p.x)] ^ 1
				if nearest > farthest:
					farthest = nearest
					looks[n] = look
			at[looks[n] / 2].append(c)
	_cave_looks[size] = looks
	return looks


## The tiles of a cave of `size` that show decor on some floor (1), by tile alone: the ones a picture may lie on (cave_looks) and the grave
## slabs' (_grave_tile). pick_cave is -1 on every other tile whatever the rock around it is (loop 12-23: a wall edit asked it of all 18
## tiles around, about 54 us).
static func cave_spots(size: Vector2i) -> PackedByteArray:
	if _cave_spots.has(size):
		return _cave_spots[size]
	var spots: PackedByteArray = []
	spots.resize(size.x * size.y)
	var looks: PackedInt32Array = cave_looks(size)
	for n: int in spots.size():
		spots[n] = 1 if looks[n] >= 0 or _grave_tile(Vector2i(n % size.x, n / size.x)) else 0
	_cave_spots[size] = spots
	return spots


## The rock leaves open floor on tile `c` and around it, from row `top` (-1 or less) to the row below it.
static func _all_ground(p_data: WorldData, c: Vector2i, top: int) -> bool:
	for dy: int in range(top, 2):
		for dx: int in range(-1, 2):
			if Walls.vertex(p_data, c + Vector2i(dx, dy)) != Walls.V_FLOOR:
				return false
	return true


## A grave slab belongs on cave tile `c` and the one above it.
static func _grave_spot(p_data: WorldData, c: Vector2i) -> bool:
	return _grave_tile(c) and _all_ground(p_data, c, -2)


## The part of _grave_spot that is by tile alone.
static func _grave_tile(c: Vector2i) -> bool:
	if posmod(c.x, 2) != 0 or posmod(c.y, 3) != 0 or WangTable.hash01(c.x + 7919, c.y + 104729) >= CAVE_GRAVE_KEPT:
		return false
	var plot: Vector2i = Vector2i((Vector2(c) / Vector2(CAVE_GRAVE_PLOT)).floor())
	return WangTable.hash01(plot.x + 619, plot.y + 283) < CAVE_GRAVE_SHARE


## Top-left (world px) of picture `i` on cave tile `c`: inside the tile (a grave: from the tile up), below the wall's face that hangs over a
## floor tile's first rows (a tall picture then goes a pixel or two past the tile's bottom: a wall's top there starts 3 px lower), moved by
## tile so nothing lines up on the grid.
static func cave_position(p_data: WorldData, c: Vector2i, i: int) -> Vector2:
	var size: Vector2i = Vector2i(cave_textures()[i].get_size())
	var at: Vector2i = c * Config.TILE
	if i >= CAVE_GRAVE:
		return Vector2(at.x + (Config.TILE - size.x) / 2, at.y + Config.TILE - 2 - size.y)
	var first: int = Config.FACE_TOP_PX + 1 if Walls.is_face(p_data, c + Vector2i(0, -1)) else 0
	var room: Vector2i = Vector2i(Config.TILE - size.x, maxi(Config.TILE - size.y - first, 0))
	return Vector2(at.x + int(WangTable.hash01(c.x + 31, c.y + 57) * (room.x + 1)),
		at.y + maxi(Config.TILE - size.y - int(WangTable.hash01(c.x + 71, c.y + 13) * (room.y + 1)), first))


func _update_cave(c: Vector2i) -> void:
	var want: int = pick_cave(data, c)
	if _buried.has_point(c) and BuriedRoom.is_open(data):
		want = _in_it.get(c, -1) if free_floor(data, c) else -1
	var s: Sprite2D = sprites.get(c, null)
	if want < 0:
		if s != null:
			s.free()
			sprites.erase(c)
			_mark(c)
		return
	if s == null:
		s = Sprite2D.new()
		s.centered = false
		s.light_mask = Config.LIGHT_LAYER_WORLD
		add_child(s)
		sprites[c] = s
	var at: Vector2 = cave_position(data, c, want)
	if s.texture != cave_textures()[want] or s.position != at:  # it moves when the wall whose face hangs over its tile comes or goes
		_mark(c)
	s.texture = cave_textures()[want]
	s.flip_h = want < CAVE_GRAVE and cave_looks(data.size)[c.y * data.size.x + c.x] % 2 == 1
	s.position = at
