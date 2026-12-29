class_name ItemIcons
extends RefCounted
## Inventory icons. 2-3 (● R70): every item has a picture, FABLE_DIR + "<id>_f01.png" (16x16, assets/concept/05-ui/fable-icons,
## src/build.py --copy): the mushrooms and stones but mushroom_d are their world pictures (art/fable/item_*) byte for byte, the tier-1 weapons their base's
## icon with its wood turned iron, its iron brighter and a gold tier mark. R89: gear with an element on it is its plain item's with a stone.
## The pictures that are no item (M12a: the altar upgrades' rows; M11b: the collection panel's tally and benefit marks, image_from_map) are
## PLACEHOLDERS drawn here from 16x16 character maps (MAPS): the brief §4 palette's ash black outline and faith golds, the warm iron greys and
## copper of the 04-env items, no cool greys.

const SIZE: int = 16
const FABLE_DIR: String = "res://art/fable/icons/"
## Map characters -> colour (brief §4 base / faith rows, 04-env iron and copper item colours).
const PALETTE: Dictionary[String, Color] = {
	"k": Color8(0x1a, 0x17, 0x14),  # outline (§4 base)
	"d": Color8(0x6f, 0x55, 0x22),  # wood dark (§4 faith)
	"w": Color8(0x9c, 0x6a, 0x1f),  # wood (§4 faith)
	"l": Color8(0xc9, 0x93, 0x2b),  # wood light (§4 faith)
	"m": Color8(0xa3, 0x9d, 0x92),  # iron (04-env iron)
	"h": Color8(0xd2, 0xcb, 0xb8),  # iron light (04-env iron)
	"g": Color8(0xf4, 0xc9, 0x5d),  # gold (§4 faith)
	"o": Color8(0x8c, 0x4a, 0x22),  # copper dark (04-env copper)
	"c": Color8(0xc0, 0x6a, 0x2e),  # copper (04-env copper)
	"C": Color8(0xdf, 0x90, 0x3f),  # copper light (04-env copper)
	"s": Color8(0xef, 0xe3, 0xc6),  # bow string (§4 faith ivory)
	# M6a: the potion colours (● brief §5.7 R29: healing red, buff amber / orange, poison = the poison herb's
	# yellow with rust spots; the "지금 그림" values there: buff #e0861a, rust #c4421c, poison #d5ce40, #a5a132).
	"r": Color8(0xb8, 0x2e, 0x24),  # healing red
	"a": Color8(0xe0, 0x86, 0x1a),  # buff amber
	"y": Color8(0xd5, 0xce, 0x40),  # poison yellow
	"Y": Color8(0xa5, 0xa1, 0x32),  # poison yellow dark
	"u": Color8(0xc4, 0x42, 0x1c),  # rust spot
	# M11a: the meat, the healing red's ramp and a bone ivory ("s" is the §4 faith ivory).
	"R": Color8(0x7e, 0x24, 0x1e),  # meat dark
	"P": Color8(0xd8, 0x6a, 0x54),  # meat fat
	# M12a: the demon row of brief §4 (● R49 heretic-side fire = demon orange, the candB flames' colours) and a dark stone grey.
	"F": Color8(0xff, 0x7a, 0x1a),  # demon orange (the heretic flame's core)
	"f": Color8(0xc8, 0x32, 0x1f),  # scarlet
	"B": Color8(0x8f, 0x1a, 0x1a),  # blood
	"D": Color8(0x5c, 0x10, 0x10),  # clotted blood
	"t": Color8(0x4a, 0x42, 0x3a),  # dark stone (§4 base)
	"T": Color8(0x6b, 0x5e, 0x4f),  # stone (the dungeon floor's)
}

## Plain Arrays on purpose: in Godot 4.7.2 a const Dictionary[..., PackedStringArray] built from
## array literals reads back garbage (24 empty strings) and crashed image_from_map (measured, M2a).
const MAPS: Dictionary[StringName, Array] = {
	# M12a: the relic bench's altar upgrade row (no item: the world's altar goes up a tier, Crafting; PLACEHOLDER: the altar with its
	# lamps and a gold arrow up).
	&"altar_upgrade": [
		".......gg.......",
		"......gggg......",
		".....gg..gg.....",
		".......gg.......",
		"..kkkkkkkkkkkk..",
		"..khhhhhhhhhhk..",
		"..khgmhgmhgmhk..",
		"..khmmhmmhmmhk..",
		"..khgmhgmhgmhk..",
		"..khmmhmmhmmhk..",
		"..kmmmmmmmmmmk..",
		".kkkkkkkkkkkkkk.",
		".kgssssssssssgk.",
		".kgsssssssssskk.",
		".kkkkkkkkkkkkkk.",
		"................",
	],
	# The relic bench's rows that call a dead boss back (no item; PLACEHOLDER: the leader's hood with two burning eyes, the saint's broken halo).
	&"call_leader": [
		"................",
		".......kk.......",
		"......kBBk......",
		".....kBBBBk.....",
		"....kBBffBBk....",
		"....kBfDDfBk....",
		"...kBBDDDDBBk...",
		"...kBDFDDFDBk...",
		"...kBDFDDFDBk...",
		"...kBDDDDDDBk...",
		"...kBBDDDDBBk...",
		"..kBBkBDDBkBBk..",
		"..kBBkBBBBkBBk..",
		".kBBBfBBBBfBBBk.",
		".kkkkkkkkkkkkkk.",
		"................",
	],
	&"call_saint": [
		"................",
		"....ggg..g......",
		"...g......gg....",
		"...g........g...",
		"....gg....gg....",
		"......kkkk......",
		".....khhhhk.....",
		"....khhhhhhk....",
		"....khYhhYhk....",
		"....khYhhYhk....",
		"....kmhhhhmk....",
		".....kmhhmk.....",
		"....kssmmssk....",
		"...kssYssYssk...",
		"...kkkkkkkkkk...",
		"................",
	],
	# 2-3: the second upgrade's row (PLACEHOLDER: the altar with two gold arrows up).
	&"altar_upgrade2": [
		"...gg......gg...",
		"..gggg....gggg..",
		".gg..gg..gg..gg.",
		"...gg......gg...",
		"..kkkkkkkkkkkk..",
		"..khhhhhhhhhhk..",
		"..khgmhgmhgmhk..",
		"..khmmhmmhmmhk..",
		"..khgmhgmhgmhk..",
		"..khmmhmmhmmhk..",
		"..kmmmmmmmmmmk..",
		".kkkkkkkkkkkkkk.",
		".kgssssssssssgk.",
		".kgsssssssssskk.",
		".kkkkkkkkkkkkkk.",
		"................",
	],
	# M11b: the collection panel's picture of the kills entry (a tally on a bone tag; no item).
	&"tally": [
		"................",
		"................",
		"...kkkkkkkkkk...",
		"..ksssssssssskk.",
		"..kskskskskssk..",
		"..kskskskskssk..",
		"..kskskskskssk..",
		"..kskskskskssk..",
		"..kskskskskssk..",
		"..ksssssssssk...",
		"...kkkkkkkkkk...",
		"................",
		"................",
		"................",
		"................",
		"................",
	],
	# M11b: the three benefit marks of the collection panel (no item): the archer's arrow, everyone's shield, the world's lamp.
	&"benefit_class": [
		"................",
		"..........kkkkk.",
		"..........khhhk.",
		"...........khhk.",
		"..........kmkhk.",
		".........kdkkkk.",
		"........kdk.....",
		".......kdk......",
		"......kdk.......",
		".....kdk........",
		"..kkkdk.........",
		"..ksdk..........",
		"..kssk..........",
		"..ksskk.........",
		"...kkk..........",
		"................",
	],
	&"benefit_all": [
		"................",
		"................",
		"....kkkkkkkk....",
		"...kggggggggk...",
		"...kgmmhhmmgk...",
		"...kgmmhhmmgk...",
		"...kghhhhhhgk...",
		"....kgmhhmgk....",
		".....kgmmgk.....",
		"......kggk......",
		".......kk.......",
		"................",
		"................",
		"................",
		"................",
		"................",
	],
	&"benefit_world": [
		"................",
		".......kk.......",
		"......kggk......",
		".....kgssgk.....",
		".....kgssgk.....",
		"......kggk......",
		"....kkkkkkkk....",
		"...kcCCCCCCck...",
		"....kcCCCCck....",
		".....kkkkkk.....",
		"......kook......",
		".....koCCok.....",
		"....kooooook....",
		"....kkkkkkkk....",
		"................",
		"................",
	],
}
static var _cache: Dictionary[StringName, Texture2D] = {}


## The icon file of `id` (exists for every item but the ones with an element, texture_for).
static func fable_path(id: StringName) -> String:
	return FABLE_DIR + "%s_f01.png" % id


## Icon of an item, or a code picture that is no item (MAPS); null for an unknown one.
static func texture_for(id: StringName) -> Texture2D:
	if not Element.of(id).is_empty():
		return _element_texture(id)
	if not _cache.has(id):
		var tex: Texture2D = null
		if ItemDB.has(id):
			var path: String = fable_path(id)
			tex = load(path) as Texture2D if ResourceLoader.exists(path) else null
		elif MAPS.has(id):
			tex = ImageTexture.create_from_image(image_from_map(id))
		if tex == null:
			return null  # not kept: an item of a trial (ItemDB.set_trial) may come into the table later
		_cache[id] = tex
	return _cache[id]


## The outline an empty slot of worn part `part` (WornPanel.PARTS) shows: no item's icon (fable-icons/src/slots.py). Null for no such part.
static func outline_of(part: StringName) -> Texture2D:
	var id: StringName = StringName("slot_%s" % part)
	if not _cache.has(id):  # kept: what is drawn holds no texture
		_cache[id] = load(fable_path(id)) as Texture2D if ResourceLoader.exists(fable_path(id)) else null
	return _cache[id]


## R89: a piece of gear with an element on it: its plain item's icon with the element's small stone at the right, just over the durability
## bar (Hud.DUR_AT), which hid all of it but its top while it lay in the corner.
const ELEMENT_MARK: Array = [".kk.", "k21k", "k11k", "k10k", ".kk."]
## PROVISIONAL (by eye): in the icon.
const ELEMENT_AT: Vector2i = Vector2i(12, 8)
const ELEMENT_COLORS: Dictionary[StringName, Array] = {
	Element.FIRE: [Color8(0xc4, 0x3a, 0x2c), Color8(0xe0, 0x86, 0x1a), Color8(0xf5, 0xd9, 0x72)],
	Element.ICE: [Color8(0x5d, 0x7b, 0x82), Color8(0x8f, 0xb0, 0xb4), Color8(0xd6, 0xe4, 0xe0)],
	Element.EARTH: [Color8(0x46, 0x69, 0x2e), Color8(0x6a, 0x8f, 0x3c), Color8(0xb9, 0xc6, 0x6a)],
}
static var _element_cache: Dictionary[StringName, Texture2D] = {}


static func _element_texture(id: StringName) -> Texture2D:
	if not _element_cache.has(id):
		var under: Texture2D = texture_for(Element.plain(id))
		var img: Image = LightGen.to_rgba8(under.get_image())
		var ramp: Array = ELEMENT_COLORS[Element.of(id)]
		for y: int in ELEMENT_MARK.size():
			var row: String = ELEMENT_MARK[y]
			for x: int in row.length():
				if row[x] == "k":
					img.set_pixel(ELEMENT_AT.x + x, ELEMENT_AT.y + y, PALETTE["k"])
				elif row[x] != ".":
					var c: Color = ramp[int(row[x])]
					img.set_pixel(ELEMENT_AT.x + x, ELEMENT_AT.y + y, c)
		_element_cache[id] = ImageTexture.create_from_image(img)
	return _element_cache[id]


## The 16x16 RGBA image of a code-drawn icon, or null.
static func image_from_map(code: StringName) -> Image:
	if not MAPS.has(code):
		return null
	var rows: Array = MAPS[code]
	var img: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var height: int = mini(rows.size(), SIZE)
	for y: int in height:
		var row: String = rows[y]
		var width: int = mini(row.length(), SIZE)
		for x: int in width:
			var ch: String = row[x]
			if PALETTE.has(ch):
				img.set_pixel(x, y, PALETTE[ch])
	return img
