class_name EffectMarks
extends Node2D
## M6a: small marks above a head for the effects on it (a player's buff and poison, a heretic's poison), and
## the same icons for the HUD. PLACEHOLDERS drawn in code from 7x7 character maps (no effect art exists):
## the buff an amber arrow up, the poison a poison-herb yellow drop with a rust spot (● brief §5.7 R29: the
## potion colours follow the crops; ItemIcons.PALETTE). Unshaded so they read in the dark. The node sits on
## the feet; the icons are centred in a row MARK_Y px above them. Layout values are IMPL. M9a: a taunted heretic's mark (the
## paladin's taunt, Arena.taunt): a faith-gold "!" (a PLACEHOLDER like the others). M9b (PLACEHOLDERS too): a warded player's
## faith-gold shield (the paladin's oath), a stunned heretic's gold star, a slowed heretic's iron arrow down.
## M10a (a PLACEHOLDER too): a zealous player's sword (an iron blade, a gold guard: the group prayer's zeal = attack, or a
## meditation's). Not a flame: a player standing just south of the altar has it over the altar's lamps.
## M11b (a PLACEHOLDER too): the refused cross (the shop panel's refusal red) over a rare creature a blow did nothing to.
## 2-3 (ArtStyle.fable): the new set's own marks, 9x9 hand-placed pixels (FABLE_SHEET: one row, a cell per Kind; byte copies of assets/
## concept/05-ui/fable-marks, src/build.py --copy). A row of marks keeps its bottom edge where the old one had it (so whoever places the node
## by MARK_Y + SIZE, a creature, the boss, a pillar, needs no change), and a node nobody places sits just over the new body's head
## (FABLE_BOTTOM: the new bodies are 18 px tall, the cleric's halo reaches 22). The maps below are the old set (unchanged).

enum Kind { BUFF, POISON, TAUNT, WARD, STUN, SLOW, ZEAL, REFUSED }

const SIZE: int = 7
const GAP: int = 1
## Top row of the icons above the feet (clear of the cleric's halo and the heretic's HP bar).
const MARK_Y: int = -44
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

## 2-3: the new set's sheet, its cell, and the marks' bottom edge over a player's feet.
const FABLE_SHEET: String = "res://art/fable/marks/marks_f01.png"
const FABLE_SIZE: int = 9
const FABLE_BOTTOM: int = -24

static var _textures: Array[ImageTexture] = []
static var _fable: Array[AtlasTexture] = []

## What is shown (tests read it).
var shown: Array[int] = []
var _sprites: Array[Sprite2D] = []


func _init() -> void:
	name = &"EffectMarks"
	if ArtStyle.fable:
		put_bottom(FABLE_BOTTOM)


## 2-3: a mark's side in the set drawn now.
static func size() -> int:
	return FABLE_SIZE if ArtStyle.fable else SIZE


## 2-3: the row's bottom edge at `y` from the feet (the node moves, the icons keep their places in it).
func put_bottom(y: int) -> void:
	position.y = y - MARK_Y - SIZE


## The 7x7 image of effect `kind` (the old set).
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
	if ArtStyle.fable:
		if _fable.is_empty():
			_fable = cells(FABLE_SHEET, Vector2i(FABLE_SIZE, FABLE_SIZE))
		return _fable[kind]
	if _textures.is_empty():
		for k: int in MAPS.size():
			_textures.append(ImageTexture.create_from_image(image(k)))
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
	var s: int = size()
	var total: int = n * s + (n - 1) * GAP
	return Vector2i(-total / 2 + i * (s + GAP), MARK_Y + SIZE - s)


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
