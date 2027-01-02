class_name LavaView
extends Node2D
## View only: the third dungeon's pools of lava (DungeonGen.lava_pools) on the flat picture of the ground, and what of them the ice dust froze over (`cold`).
## Through a camera of whole dots (MapCam.dotted) the 3D view lays them (Lava3D). All in borrowed looks until the third dungeon has pictures of its own (DeepLook.melts: then its floor shows the lava).

const RIM: Color = Color8(0xff, 0x9a, 0x3c)
const HOT: Color = Color8(0xd8, 0x4a, 0x14)
const DARK: Color = Color8(0x5a, 0x14, 0x0a)
const RIM_PX: float = 2.0
## Frozen over: stone, its edge white with frost.
const CRUST: Color = Color8(0x46, 0x50, 0x5c)
const CRUST_PALE: Color = Color8(0x58, 0x64, 0x70)
const FROST: Color = Color8(0xb8, 0xcc, 0xd8)
const ROUND: int = 32  ## a pool's sides

var data: WorldData
var pools: Array[Vector3] = []
## The frozen tiles, each with what of it lies in its pool (world px).
var cold: Dictionary[Vector2i, PackedVector2Array] = {}
## Goes up when one comes or goes (Lava3D).
var revision: int = 0


func setup(p_data: WorldData) -> void:
	data = p_data
	pools = DungeonGen.lava_pools(data)
	material = FixtureView.unshaded_material()
	cold.clear()
	revision += 1
	var grid: PackedByteArray = data.layers[WorldData.Layer.PLACEABLE]
	var i: int = grid.find(WorldData.PLACEABLE_LAVA_COLD)
	while i >= 0:
		update_cell(Vector2i(i % data.size.x, i / data.size.x))
		i = grid.find(WorldData.PLACEABLE_LAVA_COLD, i + 1)
	queue_redraw()


## Tile `c` holds what it holds now.
func update_cell(c: Vector2i) -> void:
	var is_cold: bool = data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_LAVA_COLD
	if is_cold == cold.has(c):
		return
	if is_cold:
		cold[c] = _in_pool(c)
	else:
		cold.erase(c)
	revision += 1
	queue_redraw()


## What of tile `c` lies within its pool (all of it, when there is none: a world with a tile of it alone).
func _in_pool(c: Vector2i) -> PackedVector2Array:
	var from: Vector2 = Vector2(c * Config.TILE)
	var side: float = Config.TILE
	var tile: PackedVector2Array = [from, from + Vector2(side, 0.0), from + Vector2(side, side), from + Vector2(0.0, side)]
	for p: Vector3 in pools:
		if Purify.pool_on(p, [c] as Array[Vector2i]):
			var disc: PackedVector2Array = []
			for k: int in ROUND:
				disc.append(Vector2(p.x, p.y) + Vector2.from_angle(TAU * k / ROUND) * p.z)
			var both: Array[PackedVector2Array] = Geometry2D.intersect_polygons(tile, disc)
			return both[0] if not both.is_empty() else tile
	return tile


func _process(_delta: float) -> void:
	visible = not MapCam.now.dotted


func _draw() -> void:
	if not DeepLook.melts(data):
		for p: Vector3 in pools:
			draw_circle(Vector2(p.x, p.y), p.z, RIM)
			draw_circle(Vector2(p.x, p.y), p.z - RIM_PX, HOT)
			draw_circle(Vector2(p.x, p.y), p.z * 0.55, DARK)
	for c: Vector2i in cold:
		draw_colored_polygon(cold[c], CRUST if (c.x + c.y) % 2 == 0 else CRUST_PALE)
	for c: Vector2i in cold:
		var n: int = cold[c].size()
		for k: int in n:
			var a: Vector2 = cold[c][k]
			var b: Vector2 = cold[c][(k + 1) % n]
			if not cold.has(Vector2i(((a + b) / 2.0 + (b - a).orthogonal().normalized() * 2.0).floor()) / Config.TILE):
				draw_line(a, b, FROST, 1.0)
