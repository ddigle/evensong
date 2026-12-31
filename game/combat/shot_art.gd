class_name ShotArt
extends RefCounted
## 2-3 (view only): the projectiles (CombatView draws them): the arrow and the piercing arrow, the holy bolt, a
## thrown potion and where it breaks, the arrows and rocks of the sky strikes. Byte copies of assets/concept/03-pixel/fable-shots
## (src/build.py --copy: hand-placed pixels and drawing rules, no generated picture).
## A shot is never rotated: its sheet has a cell per direction (DIRS, clockwise from east, the shot in the cell's middle), so a 1 px shaft
## stays whole and outlined whichever way it flies. Its frames step with the way it has come, not with the clock: a paused shot stands still.
## Sizes and places: Config.SHOT_DRAW_LIFT_PX, CombatView.flask_offset, SPLASH_HALF.

const DIR: String = "res://art/fable/shots/"
const DIRS: int = 32
## Sheets: [cell side, frames (rows)].
const SHOTS: Dictionary[StringName, Vector2i] = {&"arrow": Vector2i(17, 1), &"pierce": Vector2i(47, 3), &"bolt": Vector2i(39, 4)}
## A thrown potion's and its splash's sheets: a row per Potions.Effect; the bottle's cell is the item icons' 16x16, turning an eighth a frame.
const FLASK_CELL: int = 16
const FLASK_FRAMES: int = 8
const SPLASH_CELL: int = 55
const SPLASH_FRAMES: int = 6
## IMPL: px flown per frame (about 3 to 4 ticks each at the shots' speeds).
const SHOT_STEP_PX: float = 14.0
const FLASK_STEP_PX: float = 9.0
## The falling rocks' cell (three shapes in a row); a strike's picture has FALL_ROOM px over the ring's square for a shape's height.
const ROCK_CELL: int = 9
const FALL_ROOM: int = 12

static var _sheets: Dictionary[String, Texture2D] = {}
static var _cells: Dictionary[String, AtlasTexture] = {}
static var _falls: Dictionary[String, ImageTexture] = {}


## The sheet `name` (its name without _f01.png).
static func sheet(name: String) -> Texture2D:
	if not _sheets.has(name):
		_sheets[name] = load(DIR + name + "_f01.png")
	return _sheets[name]


## Cell (`column`, `row`) of sheet `name`, `side` px square.
static func cell(name: String, side: int, column: int, row: int) -> AtlasTexture:
	var key: String = "%s/%d/%d" % [name, column, row]
	if not _cells.has(key):
		var t: AtlasTexture = AtlasTexture.new()
		t.atlas = sheet(name)
		t.region = Rect2(column * side, row * side, side, side)
		_cells[key] = t
	return _cells[key]


## The column of who flies along `dir`: as the picture shows the way.
static func column_of(dir: Vector2) -> int:
	return posmod(roundi(Ground3D.lies_at(dir) / TAU * DIRS), DIRS)


## Which sheet shot `s` is drawn from.
static func sheet_of(s: Arena.Shot) -> StringName:
	if s.pierce:
		return &"pierce"
	return &"arrow" if s.kind == Combat.Kind.ARROW else &"bolt"


## Shot `s` now.
static func shot(s: Arena.Shot) -> AtlasTexture:
	var name: StringName = sheet_of(s)
	var size: Vector2i = SHOTS[name]
	return cell(name, size.x, column_of(s.dir), int(s.pos.distance_to(s.origin) / SHOT_STEP_PX) % size.y)


## Thrown potion `f` now, tumbling the way it flies; null for what is no potion (it keeps its item's icon).
static func flask(f: Arena.Flask) -> AtlasTexture:
	var effect: int = Potions.effect_of(f.item)
	if effect < 0:
		return null
	return cell("flask", FLASK_CELL, turned(f), effect)


## How far thrown bottle `f` has turned (of FLASK_FRAMES), over the way it goes in the picture.
static func turned(f: Arena.Flask) -> int:
	var by: int = int(f.pos.distance_to(f.origin) / FLASK_STEP_PX) % FLASK_FRAMES
	return by if MapCam.now.in_picture(f.target - f.origin).x >= 0.0 else posmod(-by, FLASK_FRAMES)


## A splash of a potion with effect `effect`, `age` ticks old.
static func splash(effect: int, age: int) -> AtlasTexture:
	return cell("splash", SPLASH_CELL, clampi(age * SPLASH_FRAMES / maxi(Config.SPLASH_SHOW_TICKS, 1), 0, SPLASH_FRAMES - 1), maxi(effect, 0))


## A strike's falling arrows or rocks (Arena.StrikeKind) over a circle of `radius`, on CombatView.fall_spots, the far ones
## first; FALL_ROOM px taller than its ring's square.
static func fall(kind: int, radius: float) -> ImageTexture:
	var key: String = "%d/%d" % [kind, roundi(radius)]
	if not _falls.has(key):
		_falls[key] = ImageTexture.create_from_image(fall_image(kind, radius))
	return _falls[key]


static func fall_image(kind: int, radius: float) -> Image:
	var half: int = CombatView.burst_half(radius)
	var out: Image = Image.create_empty(half * 2 + 1, half * 2 + 1 + FALL_ROOM, false, Image.FORMAT_RGBA8)
	var arrows: bool = kind == Arena.StrikeKind.ARROWS
	var source: Image = sheet("fall_arrow" if arrows else "fall_rock").get_image()
	source.convert(Image.FORMAT_RGBA8)
	var size: Vector2i = source.get_size() if arrows else Vector2i(ROCK_CELL, ROCK_CELL)
	var spots: Array[Vector2i] = CombatView.fall_spots(radius)
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y)
	for i: int in spots.size():
		var from: Rect2i = Rect2i(Vector2i(0 if arrows else (i % (source.get_width() / size.x)) * size.x, 0), size)
		out.blend_rect(source, from, Vector2i(half, half + FALL_ROOM) + spots[i] - Vector2i(size.x / 2, size.y - 1))
	return out
