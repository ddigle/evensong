class_name FinePlants
extends RefCounted
## View only: what grows on a field and the herbs in the open, 64 dots to a tile, in the place of their 16 px pictures where the picture is in whole dots
## (MapCam.dotted; docs/design/art.md): beside the figures there those were the coarsest thing to be seen. The nodes and what they show are the flat game's own
## (FieldView, ItemView); a card only takes its picture from here.
## The sheet (assets/concept/04-env/fine-plants src/build.py): VARIANTS rows for each herb, a plant of its own each; columns the stages 0..4, withered, the wild one,
## and the seed's mound on watered soil.

const SHEET: String = "res://art/fable/plants_f01.png"
const CELL: int = 80
const DOT: float = 1.0 / MapCam.DOTS_PX  # px
## A cell from the plant's place, the bottom middle of its tile (px).
const BOX: Rect2 = Rect2(-CELL * DOT / 2.0, -CELL * DOT, CELL * DOT, CELL * DOT)
const VARIANTS: int = 3
const WITHERED: int = 5
const WILD: int = 6
const WET_MOUND: int = 7

static var _sheet: Texture2D
static var _feet: Dictionary[Rect2, Vector3] = {}
static var _flat: Array[Texture2D] = []  # FieldView's, dry and watered: kept, or the one no field shows now would be read from the disk for every card


static func sheet() -> Texture2D:
	if _sheet == null:
		_sheet = load(SHEET) as Texture2D
	return _sheet


## Where the plant that `s` shows is on the sheet; empty: it is none.
static func cell_of(s: Sprite2D) -> Rect2:
	var row: int = -1
	var column: int = WILD
	if s.region_enabled:
		if _flat.is_empty():
			_flat = [FieldView.crop_sheet(false), FieldView.crop_sheet(true)]
		var wet: bool = s.texture == _flat[1]
		if not wet and s.texture != _flat[0]:
			return Rect2()
		var at: Vector2i = Vector2i(s.region_rect.position) / FieldView.CELL
		row = at.y
		column = WITHERED if at.x == FieldView.COLUMN_WITHERED else WET_MOUND if at.x == 0 and wet else at.x
	else:
		for kind: int in range(1, Farming.HERBS.size()):
			if s.texture == ItemView.world_picture(Farming.HERBS[kind]):
				row = kind - 1
	if row < 0:
		return Rect2()
	return Rect2(Vector2(column, row * VARIANTS + int(drawn(s, 0) * VARIANTS)) * CELL, Vector2(CELL, CELL))


## FootShade3D.feet_in() of `cell`, from its middle (world px).
static func feet(cell: Rect2) -> Vector3:
	if _feet.is_empty():
		_feet = all_feet(sheet(), CELL)
	return _feet.get(cell, Vector3.ZERO)


## The same of every cell of `tex`, each `side` dots.
static func all_feet(tex: Texture2D, side: int) -> Dictionary[Rect2, Vector3]:
	var out: Dictionary[Rect2, Vector3] = {}
	var img: Image = tex.get_image()
	for y: int in img.get_height() / side:
		for x: int in img.get_width() / side:
			var cell: Rect2i = Rect2i(Vector2i(x, y) * side, Vector2i(side, side))
			var feet_: Vector3 = FootShade3D.feet_in(img, cell, MapCam.DOTS_PX)
			out[Rect2(cell)] = Vector3(feet_.x - side / 2.0, feet_.y, feet_.z) * DOT
	return out


## Whether it is turned over: twice as many plants.
static func turned(s: Sprite2D) -> bool:
	return drawn(s, 1) < 0.5


## By its tile: the same plant as long as it stands, on every machine.
static func drawn(s: Sprite2D, what: int) -> float:
	var tile: Vector2i = Vector2i((s.position / Config.TILE - Vector2(0.0, 0.5)).floor())
	return WangTable.hash01(tile.x + 613 + 97 * what, tile.y + 227)
