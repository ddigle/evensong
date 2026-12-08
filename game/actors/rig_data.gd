class_name RigData
extends RefCounted
## Tables for the layered character (actors/character.gd). Constants and pure functions only.
##
## Art (copied byte-identical from assets/concept/03-pixel, README "그림 출처"): style B (● R63, game-concept §14
## 2-1c, 03-pixel/prompts.md 21차, tools/art/style_b.py). One base body, every head pasted from its turnaround picture
## (face lock), feet on frame row y=31 (● R26), rows south / east / north, west = east mirrored (● R19).
## - base_body_v03_walk.png (6 frames, skeleton-v3) and base_body_v03_idle.png (4 frames): 32x32 cells.
## - base_body_v03_<action>.png, the slice body actions (brief §5.6 "슬라이스 몸 동작"): the hand tool is drawn
##   into the action (● R25). Actions with a tool or weapon use 64x64 cells holding the 32 frame at (16, 16), feet
##   on cell row y=47 (● R26 "동작 칸"); their first column is the start picture (= walk frame 0), so playback
##   starts at column 1. Throw has no tool: 32x32 cells, 7 frames, no start column.
## - base_body_v03_hurt.png (6 frames, 32 cells) and base_body_v03_death.png (7 frames, the last one lying): poses,
##   not body actions (no item plays them): Character.show_action shows them like an action (actors/player.gd
##   times them from the Vitals). The lying B body is wider than 32, so death uses a 64 cell like the actions (feet
##   y=47, no start column). The lying body hides the signature layer (PROVISIONAL: a standing shield or halo above
##   a lying body cannot be placed by a move, 03-pixel prompts.md "동작 중 표식 붙이기 시험").
## - The axe (M7b) is appended after DEATH (the wire and the anchor table keep the other numbers); is_action() and
##   ACTION_ANIMS include it.
## - sig_*.png: one signature layer per class (● R21), drawn on walk frame 0. The 5차~7차 layers fit the B body's
##   32 frame as drawn and only got the warm outline (v02, pouch v03); a layer moves by the per-frame torso or head
##   anchor (● R27, actors/rig_anchors.gd, measured by tools/build_rig_anchors.gd).
##
## 2-2b (● R67, ArtStyle.fable): the front-village body (assets/concept/04-env/fable-surface body_f01_walk / idle, 32 cells, rows
## south / east / north, feet on row 31, figure about 17px) replaces walk and idle. PROVISIONAL until the person judges the new
## style: the body actions and poses have no new pictures yet, so they show idle frame 0 of the new body (sheet, body_rect,
## body_offset; the timing stays the action's), and the signature layers are hidden (they were drawn for the 30px body).
##
## Layer position in frame coordinates (0..31, y down) for animation `anim`, sheet row, frame:
##   pos + (0, SHIFT[anim][row]) + anchor(anim, torso|head, row, frame) + (0, bob)  [layer_frame_pos]

enum Dir { SOUTH, EAST, NORTH, WEST }
## Walk and idle loop; the others are body actions (played once, actors/player.gd times them).
enum Anim { WALK, IDLE, PICKAXE, HOE, SICKLE, WATERING, SWORD, BOW, MAGIC, THROW, HURT, DEATH, AXE }

const DIR_NAMES: PackedStringArray = ["south", "east", "north", "west"]
const ANIM_NAMES: PackedStringArray = ["walk", "idle", "pickaxe", "hoe", "sickle", "watering", "sword", "bow", "magic",
	"throw", "hurt", "death", "axe"]
const BASE_ANIMS: Array[int] = [Anim.WALK, Anim.IDLE]
const ACTION_ANIMS: Array[int] = [Anim.PICKAXE, Anim.HOE, Anim.SICKLE, Anim.WATERING, Anim.SWORD, Anim.BOW, Anim.MAGIC,
	Anim.THROW, Anim.AXE]
## M4a: poses shown once like an action but played by no item (hurt, death).
const POSE_ANIMS: Array[int] = [Anim.HURT, Anim.DEATH]
## Sheet rows (south, east, north); west uses the east row mirrored.
const ROWS: int = 3

const WALK_SHEET: Texture2D = preload("res://art/chars/base_body_v03_walk.png")
const IDLE_SHEET: Texture2D = preload("res://art/chars/base_body_v03_idle.png")
const SHEETS: Array[Texture2D] = [
	WALK_SHEET, IDLE_SHEET,
	preload("res://art/chars/base_body_v03_pickaxe.png"), preload("res://art/chars/base_body_v03_hoe.png"),
	preload("res://art/chars/base_body_v03_sickle.png"), preload("res://art/chars/base_body_v03_watering.png"),
	preload("res://art/chars/base_body_v03_sword.png"), preload("res://art/chars/base_body_v03_bow.png"),
	preload("res://art/chars/base_body_v03_magic.png"), preload("res://art/chars/base_body_v03_throw.png"),
	preload("res://art/chars/base_body_v03_hurt.png"), preload("res://art/chars/base_body_v03_death.png"),
	preload("res://art/chars/base_body_v03_axe.png"),
]
const SHEET_PATHS: PackedStringArray = [
	"res://art/chars/base_body_v03_walk.png", "res://art/chars/base_body_v03_idle.png",
	"res://art/chars/base_body_v03_pickaxe.png", "res://art/chars/base_body_v03_hoe.png",
	"res://art/chars/base_body_v03_sickle.png", "res://art/chars/base_body_v03_watering.png",
	"res://art/chars/base_body_v03_sword.png", "res://art/chars/base_body_v03_bow.png",
	"res://art/chars/base_body_v03_magic.png", "res://art/chars/base_body_v03_throw.png",
	"res://art/chars/base_body_v03_hurt.png", "res://art/chars/base_body_v03_death.png",
	"res://art/chars/base_body_v03_axe.png",
]
## Frames per direction (brief §5.6: idle 4, walk 6, pickaxe / hoe / sickle / magic 6, watering /
## bow / sword 8, throw 7; M4a hurt 6, death 7; M7b axe 6).
const FABLE_WALK_SHEET: Texture2D = preload("res://art/fable/body_f01_walk.png")
const FABLE_IDLE_SHEET: Texture2D = preload("res://art/fable/body_f01_idle.png")
const FRAME_COUNTS: PackedInt32Array = [6, 4, 6, 6, 6, 8, 8, 8, 6, 7, 6, 7, 6]
## Cell size per sheet (● R26 "동작 칸": tool and weapon actions 64, the rest 32).
## v03: death 64 too (the lying B body is wider than 32).
const CELLS: PackedInt32Array = [32, 32, 64, 64, 64, 64, 64, 64, 64, 32, 32, 64, 64]
## First played column: the 64 cell sheets start with the reference picture (walk frame 0).
const FIRST_COLUMN: PackedInt32Array = [0, 0, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 1]
## Character origin (between the feet) inside a frame: bottom edge, horizontally centred. Sprites
## sit at -FRAME_ORIGIN, so the node position is the feet and y-sort sorts by the feet.
const FRAME_ORIGIN: Vector2i = Vector2i(16, 32)

## Vertical re-pivot per animation and sheet row (px down). The v02 body needed one (its sheets were drawn with the
## head on row 0, 03-pixel/prompts.md "발 맞춤"); the v03 sheets are cut with the feet on the frame bottom already
## (tools/art/style_b.py), so every value is 0. Kept so a later sheet can be re-pivoted without touching the rig.
const SHIFT: Array[Array] = [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0],
	[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]]
## The class signature an action holds in hand (● R27: the miner's pickaxe action and the archer's
## bow action hide the back signature; every other signature stays a layer during actions).
const HELD_SIGNATURE: Dictionary[int, StringName] = {Anim.PICKAXE: &"pickaxe", Anim.BOW: &"bow"}

## Anchor bands in frame rows (before SHIFT) and search radius (brief §5.6 R27: torso +/-4 px, head +/-8 px, most
## colour-matching pixels against walk frame 0). Tolerance = sum of RGB differences. v03: the B body stands on rows
## 2..31 with a head about half its height (head 2..15, torso 17..25).
const TORSO_BAND: Vector2i = Vector2i(17, 25)
const HEAD_BAND: Vector2i = Vector2i(2, 15)
const TORSO_RADIUS: int = 4
const HEAD_RADIUS: int = 8
const ANCHOR_TOLERANCE: int = 60

## Layer slots. Back = carried on the back (pickaxe, bow), arm = strapped to the arm (shield),
## waist = at the hip (pouch), float = floating outside the frame (halo).
const SLOT_BODY: StringName = &"body"
const SLOT_BACK: StringName = &"back"
const SLOT_ARM: StringName = &"arm"
const SLOT_WAIST: StringName = &"waist"
const SLOT_FLOAT: StringName = &"float"
const SLOTS: Array[StringName] = [SLOT_BACK, SLOT_ARM, SLOT_WAIST, SLOT_FLOAT]

## Draw order per sheet row, first = furthest back (brief §5.6: back gear behind the body facing
## south / east, in front facing north; shield, pouch and halo in front). West uses the east order
## on the mirrored image, so a back item stays behind the body.
const DRAW_ORDER: Array[Array] = [
	[SLOT_BACK, SLOT_BODY, SLOT_ARM, SLOT_WAIST, SLOT_FLOAT],
	[SLOT_BACK, SLOT_BODY, SLOT_ARM, SLOT_WAIST, SLOT_FLOAT],
	[SLOT_BODY, SLOT_BACK, SLOT_ARM, SLOT_WAIST, SLOT_FLOAT],
]

## Sheet layouts of signature layers.
const LAYOUT_COLUMNS: StringName = &"columns"    # 3 cells in a row: south, east, north
const LAYOUT_ROW_FIRST: StringName = &"row_first" # rows south, east, north; first cell of each row
const LAYOUT_SINGLE: StringName = &"single"      # one image for every direction

const ANCHOR_TORSO: StringName = &"torso"
const ANCHOR_HEAD: StringName = &"head"

## Floating layers bob up 1 px on walk frames 2-4 (03-pixel/prompts.md 5차, halo). Idle and the
## actions: no bob.
const FLOAT_BOB: Array[Array] = [[0, 0, -1, -1, -1, 0], [0, 0, 0, 0]]


## One class's signature layer.
class Signature:
	extends RefCounted
	var id: StringName
	var slot: StringName
	var texture: Texture2D
	var path: String
	var layout: StringName
	var anchor: StringName
	## Top-left of the layer image in walk-frame-0 coordinates (cell sheets: (0, 0)). The halo's bottom row is row 0:
	## just above the v03 head top facing south / north (row 2), on the hair tip in the side view (row 0).
	var pos_v01: Vector2i

	func _init(p_id: StringName, p_slot: StringName, p_path: String, p_layout: StringName, p_anchor: StringName,
			p_pos: Vector2i = Vector2i.ZERO) -> void:
		id = p_id
		slot = p_slot
		path = p_path
		texture = load(p_path) as Texture2D
		layout = p_layout
		anchor = p_anchor
		pos_v01 = p_pos

	## Source rect in the sheet for a sheet row.
	func source_rect(row: int) -> Rect2i:
		match layout:
			LAYOUT_COLUMNS:
				return Rect2i(Vector2i(row * Config.CHAR_FRAME.x, 0), Config.CHAR_FRAME)
			LAYOUT_ROW_FIRST:
				return Rect2i(Vector2i(0, row * Config.CHAR_FRAME.y), Config.CHAR_FRAME)
		return Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))

	func floats() -> bool:
		return slot == SLOT_FLOAT


static var _signatures: Dictionary[String, Signature] = {}


## Class -> signature layer (● R21, brief §5.6). The shield sheet holds per-frame cuts of walk
## south/east, but a hard part is one image per direction on anchors (● R27), so the first cell
## of each row is used (the same cell the R27 action test used).
static func signature_for(class_id: String) -> Signature:
	if _signatures.is_empty():
		_signatures["paladin"] = Signature.new(&"shield", SLOT_ARM, "res://art/chars/sig_paladin_shield_v02.png",
			LAYOUT_ROW_FIRST, ANCHOR_TORSO)
		_signatures["miner"] = Signature.new(&"pickaxe", SLOT_BACK, "res://art/chars/sig_miner_pickaxe_v02.png",
			LAYOUT_COLUMNS, ANCHOR_TORSO)
		_signatures["archer"] = Signature.new(&"bow", SLOT_BACK, "res://art/chars/sig_archer_bow_v02.png",
			LAYOUT_COLUMNS, ANCHOR_TORSO)
		_signatures["cleric"] = Signature.new(&"halo", SLOT_FLOAT, "res://art/chars/sig_cleric_halo_v02.png",
			LAYOUT_SINGLE, ANCHOR_HEAD, Vector2i(10, -4))
		_signatures["herbalist"] = Signature.new(&"pouch", SLOT_WAIST, "res://art/chars/sig_herbalist_pouch_v03.png",
			LAYOUT_COLUMNS, ANCHOR_TORSO)
	return _signatures.get(class_id, null)


static func sheet(anim: int) -> Texture2D:
	if ArtStyle.fable:
		return FABLE_WALK_SHEET if anim == Anim.WALK else FABLE_IDLE_SHEET
	return SHEETS[anim]


## 2-2b: an animation the front-village body has no picture for (shown as idle frame 0).
static func fable_still(anim: int) -> bool:
	return ArtStyle.fable and anim != Anim.WALK and anim != Anim.IDLE


static func frame_count(anim: int) -> int:
	return FRAME_COUNTS[anim]


## Seconds per frame. Actions: Config.ACTION_FRAME_TICKS simulation ticks.
static func frame_time(anim: int) -> float:
	match anim:
		Anim.WALK:
			return Config.WALK_FRAME_TIME
		Anim.IDLE:
			return Config.IDLE_FRAME_TIME
	return float(Config.ACTION_FRAME_TICKS) / Config.NET_TICK_RATE


static func is_action(anim: int) -> bool:
	return (anim >= Anim.PICKAXE and anim <= Anim.THROW) or anim == Anim.AXE  # M7b: the axe comes after the poses


## M4a: hurt and death (shown once like an action, played by no item).
static func is_pose(anim: int) -> bool:
	return anim == Anim.HURT or anim == Anim.DEATH


## Cell size (px, square) of an animation's sheet.
static func cell(anim: int) -> int:
	return CELLS[anim]


## Top-left of the 32 frame inside a cell: (16, 16) in the 64 cells (● R26), else (0, 0).
static func body_offset(anim: int) -> Vector2i:
	if fable_still(anim):
		return Vector2i.ZERO
	var pad: int = (cell(anim) - Config.CHAR_FRAME.x) / 2
	return Vector2i(pad, pad)


## True if `sig` is held in hand during `anim`, so it is not drawn as a layer (● R27). M4a: no
## signature on the falling / lying body (death, PROVISIONAL, see the class comment).
static func hides_signature(sig: Signature, anim: int) -> bool:
	if ArtStyle.fable:
		return true
	return sig != null and (HELD_SIGNATURE.get(anim, &"") == sig.id or anim == Anim.DEATH)


## Sheet row for a direction (west reuses east).
static func sheet_row(direction: int) -> int:
	return Dir.EAST if direction == Dir.WEST else direction


static func is_mirrored(direction: int) -> bool:
	return direction == Dir.WEST


## Source rect of a body frame (frame 0 = the first played column; in a 64 cell sheet -1 is the
## start picture).
static func body_rect(row: int, frame: int, anim: int = Anim.WALK) -> Rect2i:
	if fable_still(anim):
		return Rect2i(Vector2i(0, row * Config.CHAR_FRAME.y), Config.CHAR_FRAME)
	var c: int = cell(anim)
	return Rect2i(Vector2i((FIRST_COLUMN[anim] + frame) * c, row * c), Vector2i(c, c))


static func draw_order(row: int) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(DRAW_ORDER[row])
	return out


## Anchor offset (torso or head) of a frame against walk frame 0 (actors/rig_anchors.gd).
static func anchor(anim: int, part: StringName, row: int, frame: int) -> Vector2i:
	var table: Array[Array] = RigAnchors.HEAD if part == ANCHOR_HEAD else RigAnchors.TORSO
	var rows: Array = table[anim]
	var frames: Array = rows[row]
	var offset: Vector2i = frames[frame]
	return offset


## Re-pivot (px down) of an animation's sheet row (v03: all 0).
static func shift(anim: int, row: int) -> int:
	var rows: Array = SHIFT[anim]
	var value: int = rows[row]
	return value


## Extra vertical bob of floating layers on a frame (walk only).
static func bob(anim: int, frame: int) -> int:
	if anim >= FLOAT_BOB.size():
		return 0
	var frames: Array = FLOAT_BOB[anim]
	var value: int = frames[frame]
	return value


## Top-left of a signature layer in frame coordinates for a frame (see the class comment).
static func layer_frame_pos(sig: Signature, anim: int, row: int, frame: int) -> Vector2i:
	var pos: Vector2i = sig.pos_v01
	pos.y += shift(anim, row)
	pos += anchor(anim, sig.anchor, row, frame)
	if sig.floats():
		pos.y += bob(anim, frame)
	return pos


## 4-way facing from `from` towards `to` (the larger axis wins, ties go north/south).
static func facing_toward(from: Vector2, to: Vector2) -> int:
	var d: Vector2 = to - from
	if absf(d.x) > absf(d.y):
		return Dir.EAST if d.x > 0.0 else Dir.WEST
	return Dir.SOUTH if d.y > 0.0 else Dir.NORTH
