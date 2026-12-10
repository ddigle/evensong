class_name Altar2Start
extends RefCounted
## 2-3, --altar2 (offline, to look at and try the altar's second upgrade): a relic bench and an anvil near the altar and corruption at the
## edge of the tier-2 light, put into the world as edits. Main sets the altar's tier, the player and what it holds (Config.ALTAR2_TEST_KIT).

## IMPL: how far from the altar's middle the place by the bench is looked for (tiles, nearest first).
const NEAR: int = 4
const FAR: int = 16


## Puts the bench, the anvil and the corruption into `w`; returns the tile to stand on (by the bench: Tab opens it; a step right: the anvil's),
## or (-1, -1) when there is no room for them near the altar.
static func set_up(w: GameWorld) -> Vector2i:
	var d: WorldData = w.data
	var mid: Vector2i = Aim.feet_cell(d.altar_center_px())
	for at: Vector2i in _corruption_cells(d, mid):
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, at, 1))
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, at, Terrain.ASH))
	for r: int in range(NEAR, FAR + 1):
		for y: int in range(mid.y - r, mid.y + r + 1):
			for x: int in range(mid.x - r, mid.x + r + 1):
				var f: Vector2i = Vector2i(x, y)
				if maxi(absi(x - mid.x), absi(y - mid.y)) != r or not Movement.can_stand(d, Arena.spawn_feet(f)):
					continue
				var bench: Array[EditLog.WorldEdit] = _station(d, &"relic_bench", f + Vector2i(-1, -1))
				var anvil: Array[EditLog.WorldEdit] = _station(d, &"anvil", f + Vector2i(2, -1))
				if bench.is_empty() or anvil.is_empty():
					continue
				for e: EditLog.WorldEdit in bench + anvil:
					w.apply_edit(e)
				return f
	return Vector2i(-1, -1)


## The edits that put station item `item` on tile `c` by the placing rules, from the tile below it (none: they refuse it).
static func _station(d: WorldData, item: StringName, c: Vector2i) -> Array[EditLog.WorldEdit]:
	var hand: Inventory = Inventory.new()
	hand.add(item, 1)
	return WorldItems.place(d, Arena.spawn_feet(c + Vector2i(0, 1)), hand, 0, c).edits


## The plain grass tiles of four patches round the altar (Config.ALTAR2_TEST_ASH_TILES: their middles' distance and their radius).
static func _corruption_cells(d: WorldData, mid: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: int = Config.ALTAR2_TEST_ASH_TILES.y
	for side: Vector2i in CorruptionSpread.STEPS:
		var centre: Vector2i = mid + side * Config.ALTAR2_TEST_ASH_TILES.x
		for y: int in range(centre.y - r, centre.y + r + 1):
			for x: int in range(centre.x - r, centre.x + r + 1):
				var c: Vector2i = Vector2i(x, y)
				if (c - centre).length_squared() <= r * r and d.in_bounds(c) and d.terrain_at(c) == Terrain.GRASS \
						and d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE \
						and d.get_value(WorldData.Layer.WALL, c) == 0 and not d.has_floor_piece(c) and d.can_set_terrain(c, Terrain.ASH):
					out.append(c)
	return out
