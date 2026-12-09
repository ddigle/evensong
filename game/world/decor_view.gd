class_name DecorView
extends Node2D
## 2-2b (● R67, ArtStyle.fable): small ground decor on the surface's grass (assets/concept/04-env/fable-surface decor_f01_*:
## grass tufts, a pebble, flowers, leaves, a fern). The front-village picture is full of small props, and ground drawn from tiles
## alone looked regular (fable-draft prompts.md §6). View only: nothing goes into WorldData, nothing blocks or can be picked,
## and every machine draws the same (WangTable.hash01 of the tile). A tile gets decor when it and its 8 neighbours are grass
## and it holds nothing (no gatherable or crop, placeable, built wall or floor piece). GameWorld puts it right above the fields
## (grass only, so the two never meet; below the decals and the entities) and updates the tiles an edit touches. The old picture set has none.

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

var data: WorldData
var sprites: Dictionary[Vector2i, Sprite2D] = {}

static var _textures: Array[Texture2D] = []


static func textures() -> Array[Texture2D]:
	if _textures.is_empty():
		for p: String in PATHS:
			_textures.append(load(p) as Texture2D)
	return _textures


func setup(p_data: WorldData) -> void:
	data = p_data
	for s: Sprite2D in sprites.values():
		s.free()
	sprites.clear()
	if not ArtStyle.fable or data.map_id != Config.MAP_SURFACE:
		return
	for y: int in data.size.y:
		for x: int in data.size.x:
			update_cell(Vector2i(x, y))


## The decor picture tile `c` shows (an index into PATHS), or -1.
static func pick(p_data: WorldData, c: Vector2i) -> int:
	if not free_grass(p_data, c) or WangTable.hash01(c.x + 7919, c.y + 104729) >= DENSITY or Village.near(p_data, c):
		return -1  # 2-2c: the start village has its own stamps (VillageView)
	var k: float = WangTable.hash01(c.x * 3 + 11, c.y * 5 + 17)
	if k < TUFT_SHARE:
		return mini(TUFTS - 1, int(k / TUFT_SHARE * TUFTS))
	var others: int = PATHS.size() - TUFTS
	return TUFTS + mini(others - 1, int((k - TUFT_SHARE) / (1.0 - TUFT_SHARE) * others))


## Tile `c` and its 8 neighbours are grass and `c` holds nothing.
static func free_grass(p_data: WorldData, c: Vector2i) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if p_data.terrain_at(c + Vector2i(dx, dy)) != Terrain.GRASS:
				return false
	for layer: int in [WorldData.Layer.VEGETATION, WorldData.Layer.PLACEABLE, WorldData.Layer.WALL, WorldData.Layer.FLOOR_PIECE]:
		if p_data.get_value(layer, c) != 0:
			return false
	return true


## Redraws tile `c` (an edit of its vegetation, placeable, wall or floor piece).
func update_cell(c: Vector2i) -> void:
	if data == null or not ArtStyle.fable or data.map_id != Config.MAP_SURFACE:
		return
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


## A floor edit at vertex `v` changes whether v and its 8 neighbours are free grass.
func update_around(v: Vector2i) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			update_cell(v + Vector2i(dx, dy))
