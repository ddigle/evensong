class_name Altar2Start
extends RefCounted
## 2-3, --altar2 (offline, to look at and try the altar's second upgrade): a relic bench and an anvil near the altar and corruption at the
## edge of the tier-2 light, put into the world as edits. Main sets the altar's tier, the player and what it holds (Config.ALTAR2_TEST_KIT).

## IMPL: how far from the altar's middle the place by the bench is looked for (tiles, nearest first), and how far when there is none: a village
## whose own ground takes nothing may reach 23 tiles from its altar (the river village did, before its greens: Village.has_green).
const NEAR: int = 4
const FARS: PackedInt32Array = [16, 28]
## IMPL: the open rows wanted below it, tried in turn (a house or a tree close before it would hide the player), all but the last time south
## of the altar (the village's church and its great tree stand north of it).
const CLEAR_ROWS: PackedInt32Array = [3, 2, 0]


## Puts the bench, the anvil and the corruption into `w`; returns the tile to stand on (by the bench: Tab opens it; a step right: the anvil's),
## or (-1, -1) when there is no room for them near the altar.
static func set_up(w: GameWorld) -> Vector2i:
	var d: WorldData = w.data
	var mid: Vector2i = Aim.feet_cell(d.altar_center_px())
	for at: Vector2i in _corruption_cells(d, mid):
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, at, 1))
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, at, Terrain.ASH))
	for reach: int in FARS:
		for rows: int in CLEAR_ROWS:
			var at: Vector2i = _stand(w, mid, reach, rows)
			if at.x >= 0:
				return at
	return Vector2i(-1, -1)


## Puts both beside the nearest tile within `reach` that takes them, with `rows` open rows below it; returns it, or (-1, -1).
static func _stand(w: GameWorld, mid: Vector2i, reach: int, rows: int) -> Vector2i:
	var d: WorldData = w.data
	var best: Vector2i = Vector2i(-1, -1)
	var put: Array[EditLog.WorldEdit] = []
	for y: int in range(mid.y - reach, mid.y + reach + 1):
		for x: int in range(mid.x - reach, mid.x + reach + 1):
			var f: Vector2i = Vector2i(x, y)
			var far: int = (f - mid).length_squared()
			if far < NEAR * NEAR or (best.x >= 0 and far >= (best - mid).length_squared()) or (rows > 0 and y <= d.altar_rect.end.y) \
					or not _open(d, f, rows):
				continue
			var bench: Array[EditLog.WorldEdit] = _station(d, &"relic_bench", f + Vector2i(-1, -1))
			var anvil: Array[EditLog.WorldEdit] = _station(d, &"anvil", f + Vector2i(2, -1))
			if not bench.is_empty() and not anvil.is_empty():
				best = f
				put = bench + anvil
	for e: EditLog.WorldEdit in put:
		w.apply_edit(e)
	return best


## Tile `f` can be stood on, and so can the `rows` rows below it, as wide as the bench and the anvil.
static func _open(d: WorldData, f: Vector2i, rows: int) -> bool:
	if not Movement.can_stand(d, Arena.spawn_feet(f)):
		return false
	for y: int in rows:
		for x: int in range(-2, 5):
			if not Movement.can_stand(d, Arena.spawn_feet(f + Vector2i(x, y))):
				return false
	return true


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
