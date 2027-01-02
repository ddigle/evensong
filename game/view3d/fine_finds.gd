class_name FineFinds
extends RefCounted
## View only: the stones and the mushrooms of the open and the stones round the rare zone (RareZoneView.stand), 64 dots to a tile, where the picture is in whole dots (MapCam.dotted; docs/design/art.md): the solids that stand
## for them elsewhere (hd2d-props) are smooth beside the figures there, and a mushroom is larger than a head. The nodes are the flat game's own (ItemView); a card only
## takes its picture from here.
## The sheet (assets/concept/04-env/fine-plants src/finds.py): a column for each of KINDS, VARIANTS rows, one of its own each. All are lit from the upper left: none is
## turned over.

const SHEET: String = "res://art/fable/finds_f01.png"
const KINDS: Array[StringName] = [&"stone_a", &"stone_b", &"stone_c", &"stone_mossy", &"stone_veined", &"stone_mould",
	&"mushroom_a", &"mushroom_b", &"mushroom_c", &"mushroom_d", &"mushroom_ash"]
const WAYSTONE: int = 11  ## the column after those
const CELL: int = 48
const VARIANTS: int = 3
const DOT: float = 1.0 / MapCam.DOTS_PX  # px
## A cell from the find's place, the bottom middle of its tile (px).
const BOX: Rect2 = Rect2(-CELL * DOT / 2.0, -CELL * DOT, CELL * DOT, CELL * DOT)

static var _sheet: Texture2D
static var _columns: Dictionary[Texture2D, int] = {}
static var _feet: Dictionary[Rect2, Vector3] = {}
static var _tops: Dictionary[Rect2, Vector2] = {}


static func sheet() -> Texture2D:
	if _sheet == null:
		_sheet = load(SHEET) as Texture2D
	return _sheet


## FootShade3D.feet_in() of `cell`, from its middle (world px).
static func feet(cell: Rect2) -> Vector3:
	if _feet.is_empty():
		_feet = FinePlants.all_feet(sheet(), CELL)
	return _feet.get(cell, Vector3.ZERO)


## Where what `s` shows is on the sheet; empty: it is none.
static func cell_of(s: Sprite2D) -> Rect2:
	if _columns.is_empty():
		for i: int in KINDS.size():
			_columns[ItemView.world_picture(KINDS[i])] = i
		_columns[RareZoneView.picture()] = WAYSTONE
	var column: int = _columns.get(s.texture, -1)
	if column < 0:
		return Rect2()
	return Rect2(Vector2(column, int(FinePlants.drawn(s, 2) * VARIANTS)) * CELL, Vector2(CELL, CELL))


## Where the top of `cell` is from its foot (px to the right, px up): there a waystone's candle burns.
static func top(cell: Rect2) -> Vector2:
	if not _tops.has(cell):
		var one: Image = sheet().get_image().get_region(Rect2i(cell))
		var high: int = one.get_used_rect().position.y
		var wick: Rect2i = one.get_region(Rect2i(0, high, CELL, 1)).get_used_rect()
		_tops[cell] = Vector2(wick.get_center().x - CELL / 2, CELL - high) * DOT
	return _tops[cell]


## The middle of the candle's flame on `cell` (px of it), and how much it lights of its stone (card.gdshader's brand); zero: it has none.
static func flame(cell: Rect2) -> Vector3:
	if not is_equal_approx(cell.position.x, WAYSTONE * CELL) or not cell.has_area():
		return Vector3.ZERO
	var wick: Vector2 = top(cell) / DOT
	return Vector3(wick.x + CELL / 2.0, CELL - wick.y - 6.0, 1.0)
