class_name FieldPlants
extends RefCounted
## What grows on the open land round the river village (view only): clumps of the village's own plants, 32 dots to a tile as there, in the place of the
## old meadow's pictures (Decor3D, which draws them: the wind, the feet, the coming up are its own). The sheet goes with the village's art; a build
## without it, and every other world, has the old meadow.
## Flowers tell of healed land: they stand thick where the seed laid its first ash and none is now, and in the altar's light. Elsewhere it is green
## bushes and grass with a flower here and there, more of them toward the village. By the tile, the map and its seed alone: every machine shows the
## same, and so does a world opened again. Land the corruption crept over later and lost again is plain meadow: nothing keeps that it was taken.

const SHEET: String = "res://art/river_village/town/field_plants.webp"
## A cell of the sheet (dots): a row a Kind, up to IN_ROW clumps each, on the cell's foot; none after an empty cell.
const CELL: Vector2i = Vector2i(48, 32)
const IN_ROW: int = 8
const DOT: float = 1.0 / 32.0  # units
enum Kind { BUSH, SHRUB, GRASS, TALL, WHITE, BLUE, RED, YELLOW, ONE_WHITE, ONE_BLUE, ONE_RED, ONE_YELLOW, TUFT }
const ONE: int = Kind.ONE_WHITE - Kind.WHITE  # from a colour's clump to one flower of it

## PROVISIONAL (by eye on the desktop), all below. From what value of the drifts' noise (Decor3D.drift) bushes stand; flowers, on plain land and on healed land;
## over how much more of it a drift is at its thickest; how many clumps a tile has there.
const GREEN_FROM: float = 0.57
const FLOWER_FROM: float = 0.63
const HEALED_FROM: float = 0.27
const HEALED_TILES: float = 3.4  # its beds are small and close, with ways between them
const RISE: float = 0.14
const MOST: int = 3
const HEALED_MOST: float = 1.6  # there: whoever stands in it keeps his feet
const HEALED_SHARE: float = 0.64  # of a healed drift's clumps: flowers
const ONE_SHARE: float = 0.07  # of plain land's clumps: a flower by itself
const NEAR_BLOOM: float = 0.2  # how much like healed land it is at the village's edge, and over how many tiles that is gone
const NEAR_TILES: float = 14.0
## One bed keeps to a colour, or two that go together, over so many tiles.
const BED_TILES: float = 13.0
const BEDS: Array[Vector2i] = [Vector2i(Kind.BLUE, Kind.WHITE), Vector2i(Kind.YELLOW, Kind.WHITE), Vector2i(Kind.RED, Kind.RED)]
const HEALED_BEDS: int = 2  # the first ones: red ones round a broken shrine looked like blood and fire (four of four who were asked)

## Where a clump's foot (or its side) runs so level for so many dots it looks cut off: leaves hang there by as many dots as these, one to three of them wide
## (only where the picture is of whole dots, MapCam.dotted).
const LEVEL: int = 6
const BITES: PackedInt32Array = [0, 2, 1, 3, 0, 1, 2, 0, 3, 1, 0, 2, 1]
const CORNER: int = 3  # dots: how far its ends are rounded
const SIDE_MOST: int = 2

static var _at: Array[Array] = []  # by Kind: where its clumps are on Decor3D's sheet (Rect2i)


static func is_drawn(data: WorldData) -> bool:
	return Town3D.is_drawn(Village.kind_of(data)) and ResourceLoader.exists(SHEET)


## `sheet` with the clumps after what is on it, side by side from its upper edge down.
static func after(sheet: Image) -> Image:
	_at.clear()
	if not ResourceLoader.exists(SHEET):
		return sheet
	var all: Image = LightGen.to_rgba8((load(SHEET) as Texture2D).get_image())
	if MapCam.now.dotted:
		all = frayed(all)
	var from: Array[Rect2i] = []
	var wide: int = sheet.get_width()
	for y: int in all.get_height() / CELL.y:
		var row: Array[Rect2i] = []
		for x: int in all.get_width() / CELL.x:
			var cell: Rect2i = Rect2i(Vector2i(x, y) * CELL, CELL)
			var used: Rect2i = all.get_region(cell).get_used_rect()
			if not used.has_area():
				break
			from.append(Rect2i(cell.position + used.position, used.size))
			row.append(Rect2i(Vector2i(wide, 0), used.size))
			wide += used.size.x
		_at.append(row)
	var out: Image = Image.create_empty(wide, CELL.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(sheet, Rect2i(Vector2i.ZERO, sheet.get_size()), Vector2i.ZERO)
	var n: int = 0
	for row: Array[Rect2i] in _at:
		for r: Rect2i in row:
			out.blit_rect(all, from[n], r.position)
			n += 1
	return out


## `all` (cells of CELL) with the level feet and sides of its clumps in leaves.
static func frayed(all: Image) -> Image:
	var wide: int = all.get_width()
	var d: PackedByteArray = all.get_data()
	for i: int in all.get_height() / CELL.y * (wide / CELL.x):
		var cell: Rect2i = Rect2i(Vector2i(i % (wide / CELL.x), i / (wide / CELL.x)) * CELL, CELL)
		var used: Rect2i = all.get_region(cell).get_used_rect()
		if not used.has_area():
			continue
		used.position += cell.position
		_fray(d, wide, Vector2i(used.position.x, used.end.y - 1), Vector2i.RIGHT, Vector2i.UP, used.size, i, CORNER)
		_fray(d, wide, used.end - Vector2i.ONE, Vector2i.UP, Vector2i.LEFT, Vector2i(used.size.y, used.size.x), i, SIDE_MOST)
		_fray(d, wide, Vector2i(used.position.x, used.end.y - 1), Vector2i.UP, Vector2i.RIGHT, Vector2i(used.size.y, used.size.x), i + 1, SIDE_MOST)
	return Image.create_from_data(wide, all.get_height(), false, Image.FORMAT_RGBA8, d)


## One edge of a clump in `d` (RGBA, `wide` px a row), `size`.x long from `from` on `along` it, the clump lying `into` it: no more than `most` of it goes.
static func _fray(d: PackedByteArray, wide: int, from: Vector2i, along: Vector2i, into: Vector2i, size: Vector2i, seed_: int, most: int) -> void:
	var edge: PackedInt32Array = []
	for i: int in size.x:
		var n: int = 0
		while n < size.y and d[_alpha(from + along * i + into * n, wide)] < 128:
			n += 1
		edge.append(n)
	var at: int = 0
	while at < size.x:
		var end: int = at
		while end < size.x and edge[end] == edge[at]:
			end += 1
		if end - at >= LEVEL and edge[at] < size.y:
			var k: int = seed_
			var leaf: int = at
			for i: int in range(at, end):
				if i >= leaf + 1 + (k * 7 + seed_) % 3:
					leaf = i
					k += 1
				for n: int in mini(mini(maxi(BITES[k % BITES.size()], CORNER - mini(i - at, end - 1 - i)), most), size.y - edge[i]):
					d[_alpha(from + along * i + into * (edge[i] + n), wide)] = 0
		at = end


static func _alpha(p: Vector2i, wide: int) -> int:
	return (p.y * wide + p.x) * 4 + 3


## Where clump `e` (on()'s and instead()'s) is on the sheet.
static func cell_of(e: int) -> Rect2i:
	var row: Array[Rect2i] = _at[e / IN_ROW]
	return row[e % IN_ROW % row.size()]


## How much tile `c` of `data` is healed land, 0..1. `village`: Village.rect, `light`: the altar's.
static func bloom(data: WorldData, c: Vector2i, village: Rect2i, light: SafeZone) -> float:
	if data.ash_first.has(c) or light.is_in_safe_zone((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE):
		return 1.0
	var past: Vector2i = (village.position - c).max(c - village.end + Vector2i.ONE).max(Vector2i.ZERO)
	return NEAR_BLOOM * maxf(1.0 - Vector2(past).length() / NEAR_TILES, 0.0)


## Whether tile `c` lies beside something put down or built there (not a tree): a bed would hide its foot.
static func crowds(data: WorldData, c: Vector2i) -> bool:
	for y: int in range(c.y - 1, c.y + 2):
		for x: int in range(c.x - 1, c.x + 2):
			var stands: int = data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) if data.in_bounds(Vector2i(x, y)) else 0
			if stands != 0 and not stands in Decor3D.TRUNKS:
				return true
	return false


## The clumps on tile `c`: [Kind * IN_ROW + which of them, the foot's px in the tile] each, as Decor3D.cards_at's. `trunk`: how far the nearest one is
## (tiles), `healed`: bloom().
static func on(c: Vector2i, trunk: float, healed: float) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var green: float = (Decor3D.drift(c, 0) - GREEN_FROM) / RISE
	var bed: float = lerpf(Decor3D.drift(c, 1), Decor3D.smooth(Vector2(c).rotated(0.6) / HEALED_TILES, 5), healed)
	var flower: float = (bed - lerpf(FLOWER_FROM, HEALED_FROM, healed)) / RISE
	var many: float = clampf(maxf(green, flower), 0.0, 1.0) * lerpf(MOST, HEALED_MOST, healed)
	var shade: bool = trunk <= Decor3D.TREE_REACH
	if shade:
		many = maxf(many, 2.6 - trunk)
	if many <= 0.0:
		return out
	var colours: Vector2i = _colours(c, healed)
	for i: int in mini(int(many + WangTable.hash01(c.x + 211, c.y + 89)), MOST):
		var h: float = WangTable.hash01(c.x * 7 + i * 131, c.y * 13 + i * 17)
		var k: float = WangTable.hash01(c.x * 3 + i * 59, c.y * 11 + i * 101)
		var kind: int = Kind.GRASS
		if shade:  # no flower: a white one is a grey stone there
			kind = Kind.SHRUB if k < 0.5 else Kind.GRASS if k < 0.8 else Kind.TUFT
		elif flower > 0.0 and h < HEALED_SHARE * healed:
			kind = colours.x if k < 0.68 else colours.y
		elif h > 1.0 - ONE_SHARE * (1.0 + 2.0 * healed):
			kind = colours.x + ONE
		elif green > 0.4:
			kind = Kind.BUSH if k < 0.58 else Kind.SHRUB if k < 0.72 else Kind.TALL if k < 0.84 else Kind.GRASS
		else:
			kind = Kind.GRASS if k < 0.42 else Kind.SHRUB if k < 0.6 else Kind.TALL if k < 0.74 else Kind.TUFT
		out.append(Vector3i(kind * IN_ROW + int(WangTable.hash01(c.x + i * 29, c.y * 5 + 7) * IN_ROW),
			int(WangTable.hash01(c.x + i * 37, c.y + 401) * Config.TILE), int(WangTable.hash01(c.x + 733, c.y + i * 53) * Config.TILE)))
	return out


## The clump in the place of the small thing `picture` (DecorView.PATHS) by itself on tile `c`.
static func instead(picture: int, c: Vector2i, trunk: float, healed: float) -> int:
	var h: float = WangTable.hash01(c.x + 317, c.y + 59)
	var kind: int = Kind.TUFT
	if picture == Decor3D.FERN:
		kind = Kind.SHRUB
	elif picture == 2:  # a pebble in the grass
		kind = Kind.GRASS
	elif picture >= DecorView.TUFTS and trunk > Decor3D.TREE_REACH and h < 0.3 + 0.7 * healed:
		kind = _colours(c, healed).x + ONE
	return kind * IN_ROW + int(WangTable.hash01(c.x + 41, c.y + 887) * IN_ROW)


## The two colours of the bed tile `c` would be in.
static func _colours(c: Vector2i, healed: float) -> Vector2i:
	var bed: Vector2 = (Vector2(c).rotated(0.6) + Vector2(Decor3D.smooth(Vector2(c) / 5.0, 3), Decor3D.smooth(Vector2(c) / 5.0, 4)) * 7.0) / BED_TILES
	return BEDS[int(WangTable.hash01(floori(bed.x) + 905, floori(bed.y) + 383) * (HEALED_BEDS if healed >= 1.0 else BEDS.size()))]
