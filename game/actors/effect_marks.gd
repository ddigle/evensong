class_name EffectMarks
extends Node2D
## M6a: small marks above a head for the effects on it (a player's buff and poison, a heretic's poison), and
## the same icons for the HUD: 9x9 hand-placed pixels (SHEET: one row, a cell per Kind; byte copies of assets/concept/05-ui/fable-marks,
## src/build.py --copy). The buff an arrow up, the poison a yellow drop (● brief §5.7 R29: the potion colours follow the crops); M9a: a taunted
## heretic's "!" (the paladin's taunt, Arena.taunt); M9b: a warded player's shield (the paladin's oath), a stunned heretic's star, a slowed
## one's arrow down; M10a: a zealous player's sword (the group prayer's zeal = attack, or a meditation's. Not a flame: a player standing just
## south of the altar has it over the altar's lamps); M11b: the refused cross over a rare creature a blow did nothing to. Unshaded so they
## read in the dark. The node sits on the feet; the icons are centred in a row whose bottom edge is MARK_Y + SIZE px from it (so whoever
## places the node, a creature, the boss, a pillar, goes by those two), and a node nobody places sits just over a player's head
## (FABLE_BOTTOM: the bodies are 18 px tall, the cleric's lamp reaches 23). Layout values are IMPL.

enum Kind { BUFF, POISON, TAUNT, WARD, STUN, SLOW, ZEAL, REFUSED }

## The row's place in the node: its bottom edge is MARK_Y + SIZE.
const SIZE: int = 7
const MARK_Y: int = -44
const GAP: int = 1
## The marks from before R67 as 7x7 character maps (ItemIcons.PALETTE): the game draws nothing from them, only tests read them (test_potions,
## test_capture, test_skills_m9b).
const MAPS: Array[Array] = [
	["...k...", "..kak..", ".kaaak.", "kkaaakk", "..kak..", "..kak..", "..kkk.."],
	["...k...", "..kyk..", ".kyyyk.", "kyyuyYk", "kyyyyYk", ".kYYYk.", "..kkk.."],
	["..kkk..", "..kgk..", "..kgk..", "..kgk..", "..kkk..", "..kgk..", "..kkk.."],
	["kkkkkkk", "kgggggk", "kggsggk", "kgsssgk", ".kgsgk.", "..kgk..", "...k..."],
	["...k...", "..kgk..", "kkkgkkk", "kgggggk", ".kgsgk.", "kgk.kgk", "kk...kk"],
	["..kkk..", "..khk..", "..khk..", "kkkhkkk", ".khhhk.", "..khk..", "...k..."],
	["...k...", "..khk..", "..khk..", ".kkhkk.", "kgggggk", ".kkakk.", "...k..."],
	["rr...rr", "rrr.rrr", ".rrrrr.", "..rrr..", ".rrrrr.", "rrr.rrr", "rr...rr"],
]

## The sheet, its cell, and the marks' bottom edge over a player's feet.
const SHEET: String = "res://art/fable/marks/marks_f01.png"
const FABLE_SIZE: int = 9
const FABLE_BOTTOM: int = -24

static var _textures: Array[AtlasTexture] = []

## What is shown (tests read it).
var shown: Array[int] = []
var _sprites: Array[Sprite2D] = []


func _init() -> void:
	name = &"EffectMarks"
	put_bottom(FABLE_BOTTOM)


## 2-3: the row's bottom edge at `y` from the feet (the node moves, the icons keep their places in it).
func put_bottom(y: int) -> void:
	position.y = y - MARK_Y - SIZE


## The 7x7 image of effect `kind` (MAPS).
static func image(kind: int) -> Image:
	var img: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rows: Array = MAPS[kind]
	for y: int in SIZE:
		var row: String = rows[y]
		for x: int in SIZE:
			var ch: String = row[x]
			if ItemIcons.PALETTE.has(ch):
				img.set_pixel(x, y, ItemIcons.PALETTE[ch])
	return img


static func texture(kind: int) -> Texture2D:
	if _textures.is_empty():
		_textures = cells(SHEET, Vector2i(FABLE_SIZE, FABLE_SIZE))
	return _textures[kind]


## 2-3: the cells of the one-row sheet `path`, `cell` px each.
static func cells(path: String, cell: Vector2i) -> Array[AtlasTexture]:
	var sheet: Texture2D = load(path)
	var out: Array[AtlasTexture] = []
	for i: int in sheet.get_width() / cell.x:
		var t: AtlasTexture = AtlasTexture.new()
		t.atlas = sheet
		t.region = Rect2(Vector2(i * cell.x, 0), Vector2(cell))
		out.append(t)
	return out


## The effects on vitals `v` (buff, poison), in Kind order.
static func kinds_of(v: Vitals) -> Array[int]:
	var out: Array[int] = []
	if v.buffed():
		out.append(Kind.BUFF)
	if v.poisoned():
		out.append(Kind.POISON)
	return out


## Top-left (relative to the feet) of icon `i` of `n` in the row.
static func icon_offset(i: int, n: int) -> Vector2i:
	var total: int = n * FABLE_SIZE + (n - 1) * GAP
	return Vector2i(-total / 2 + i * (FABLE_SIZE + GAP), MARK_Y + SIZE - FABLE_SIZE)


## Shows these effects (Kind values; an empty list hides them all).
func show_kinds(kinds: Array[int]) -> void:
	if kinds == shown:
		return
	shown = kinds.duplicate()
	for s: Sprite2D in _sprites:
		remove_child(s)
		s.free()
	_sprites.clear()
	for i: int in kinds.size():
		var s: Sprite2D = Sprite2D.new()
		s.name = StringName("Mark_%d" % kinds[i])
		s.texture = texture(kinds[i])
		s.centered = false
		s.position = Vector2(icon_offset(i, kinds.size()))
		s.material = FixtureView.unshaded_material()
		s.light_mask = Config.LIGHT_LAYER_ACTORS
		add_child(s)
		_sprites.append(s)
