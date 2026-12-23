class_name ItemIcons
extends RefCounted
## Inventory icons. Items with art load their PNG (art/items/, 04-env candidates). Tools (and, M3a, the
## torch, drawn as a small lit lantern like the ground lantern it is placed as; M4a, the cleric's holy
## light, a gold sunburst; M6a, the alchemy table) have no icon art
## anywhere in assets/ yet, so their icons are PROVISIONAL placeholders drawn here from 16x16
## character maps (README "임시값"): the brief §4 palette's ash black outline and faith golds, the
## warm iron greys and copper of the 04-env items, no cool greys. Replace them when tool icons exist.
## M7a (PLACEHOLDERS too): a tier-1 weapon's icon is its base weapon's map with a small gold tier mark at the top left
## (TIER_MARK); the armour piece has a map of its own; the stations and the storage chest are their placed 04-env picture
## shrunk to fit 16x16 (fit_icon: the opaque box scaled down by a whole-pixel nearest step, centred on the bottom).
## M7b (PLACEHOLDERS too): the axe has a map of its own (a broad iron bit on a wooden haft, like the action sheet's axe); the
## build pieces are composed from parts of their placed art (ItemDB.BUILD_ICONS, compose_parts).
## M8a (PLACEHOLDER too): money is a silver coin with a gold lamp flame (MAPS "money").
## M11a (PLACEHOLDER too): the meat is a raw haunch on its bone (MAPS "meat").
## M11b (PLACEHOLDERS too): the snare is a noose of cord, the rare material a lit amber drop, the rare armour the iron shirt in hide with
## gold, and the collection panel's tally and benefit marks (no item: image_from_map).
## 2-3 (● R70, ArtStyle.fable): every item has a new-set icon, FABLE_DIR + "<id>_f01.png" (16x16, assets/concept/05-ui/fable-icons,
## src/build.py --copy): the mushrooms and stones are their fable world pictures byte for byte, the tier-1 weapons their base's icon
## with its wood turned iron, its iron brighter and a gold tier mark. Everything above is the old set (unchanged); the code
## pictures that are no item (the altar upgrade row, the collection marks) keep their old look in both sets.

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
	# 2-3 PLACEHOLDER: silver ore, a dark lump with pale metal in it.
	&"ore_silver": [
		"................",
		"................",
		"......kkkk......",
		"....kkmmhhkk....",
		"...kmmhsshmmk...",
		"..kmmmmhsmmkk...",
		"..kmkmmmmmhsmk..",
		".kmmkkmmmhsshk..",
		".kmhsmkkmmhhmmk.",
		".kmsshmmkmmmmmk.",
		".kmhhmmmmkkmhsk.",
		"..kmmmkmhsmmhk..",
		"..kkmmmmshmmkk..",
		"....kkkkkkkk....",
		"................",
		"................",
	],
	&"meat": [
		"................",
		"................",
		".....kkkkk......",
		"...kkrrrrrkk....",
		"..krrrPPrrrrk...",
		"..krrPrrrrrrk...",
		".krrrrrrrrrrRk..",
		".krrrrrrrrrRRk..",
		".krrrrrrrrRRk...",
		"..kRrrrrrRRkkk..",
		"...kkRRRRkkssk..",
		".....kkkk.kssk..",
		"...........kkk..",
		"................",
		"................",
		"................",
	],
	&"pickaxe": [
		"................",
		"....kkkkkk......",
		"...khhhhmmkk....",
		"..kmkkkkkdmmk...",
		"..kk....kdkkmk..",
		".......kdwk.kmk.",
		"......kdwk...kk.",
		".....kdwk.......",
		"....kdwk........",
		"...kdwk.........",
		"..kdwk..........",
		".kdwk...........",
		".kwk............",
		"..k.............",
		"................",
		"................",
	],
	&"hoe": [
		"................",
		"..........kkk...",
		".........kdwk...",
		"........kdwkkkkk",
		".......kdwkkmhhk",
		"......kdwk.kmhmk",
		".....kdwk..kmhmk",
		"....kdwk...kkkkk",
		"...kdwk.........",
		"..kdwk..........",
		".kdwk...........",
		"kdwk............",
		"kwk.............",
		".k..............",
		"................",
		"................",
	],
	&"sickle": [
		"................",
		"......kkkk......",
		"....kkhhhhkk....",
		"...khmkkkkmhk...",
		"..kmk....kkmhk..",
		"..kk.......kmk..",
		"...........kmk..",
		"..........kmhk..",
		".....kk..kmhk...",
		"....kdk.kmhk....",
		"...kdwkkhmk.....",
		"..kdwk.kkk......",
		".kdwk...........",
		".kwk............",
		"..k.............",
		"................",
	],
	&"watering_can": [
		"................",
		"................",
		"....kkkkk.......",
		"...kk...kk......",
		"..kk.....kk..kkk",
		".kkkkkkkkkk..kCk",
		".kCCCCCCCok..kck",
		".kCccccccok.kck.",
		".kcccccccokkck..",
		".kcccccccocck...",
		".kcccccccokk....",
		".kcccccccok.....",
		".kooooooook.....",
		"..kkkkkkkk......",
		"................",
		"................",
	],
	&"sword": [
		"................",
		"............kkk.",
		"...........khhk.",
		"..........khmhk.",
		".........khmhk..",
		"........khmhk...",
		".......khmhk....",
		"...kk.khmhk.....",
		"...kgkkmhk......",
		"....kgkmk.......",
		"....kdkgk.......",
		"...kdwkkgk......",
		"..kdwk..kk......",
		".kggk...........",
		".kkk............",
		"................",
	],
	&"torch": [
		"................",
		"......kkkk......",
		".....kggggk.....",
		"....kgkkkkgk....",
		"....kkllllkk....",
		"....kglggggk....",
		"....kgggllgk....",
		"....kgllgggk....",
		"....kkggggkk....",
		"....kgkkkkgk....",
		".....kmmmmk.....",
		"....kkkkkkkk....",
		"....kmhhhhmk....",
		"....kkkkkkkk....",
		"................",
		"................",
	],
	&"bow": [
		"................",
		".....kkk........",
		".....kdwkk......",
		"......kkwlk.....",
		"......ks.kwk....",
		"......ks..kwk...",
		"......ks...kwk..",
		"......ks...kwk..",
		"......ks...kwk..",
		"......ks...kwk..",
		"......ks..kwk...",
		"......ks.kwk....",
		"......kkkwlk....",
		".....kdwkk......",
		".....kkk........",
		"................",
	],
	# M4a: the cleric's holy light (the magic action's bolt): a small gold sunburst, ivory core.
	&"holy_light": [
		"................",
		".......kk.......",
		".......kgk......",
		"..kk...kgk...kk.",
		"..kgkk.kgk.kkgk.",
		"...kgkkkgkkkgk..",
		"....kkgllgkkk...",
		".kkkkglssslgkkk.",
		"kggggllsssllgggk",
		".kkkkglssslgkkk.",
		"....kkglllgkk...",
		"...kgkkkgkkkgk..",
		"..kgkk.kgk.kkgk.",
		"..kk...kgk...kk.",
		".......kgk......",
		".......kk.......",
	],
	# M6a: the alchemy table (no item art; the placed table is 04-env alchemy_table_v05): a small wooden table
	# with the three potions on it (red, amber, yellow with a rust spot).
	&"alchemy_table": [
		"................",
		"................",
		"..kk...kk...kk..",
		".krrk.kaak.kyyk.",
		".krrk.kaak.kyyk.",
		".krrk.kaak.kyuk.",
		"kkkkkkkkkkkkkkkk",
		"kllllllllllllllk",
		"kwwwwwwwwwwwwwwk",
		"kkkkkkkkkkkkkkkk",
		".kdk........kdk.",
		".kdk........kdk.",
		".kdk........kdk.",
		".kdk........kdk.",
		".kkk........kkk.",
		"................",
	],
	# M7a: the tier-1 armour (a banded iron shirt with gold shoulders and a copper hem; no armour art exists).
	&"armor_t1": [
		"................",
		"....kk....kk....",
		"...kggk..kggk...",
		"..kmhgkkkkghmk..",
		".kmhhhmggmhhhmk.",
		".kkkkkkkkkkkkkk.",
		"..kmhhhhhhhhmk..",
		"..kkkkkkkkkkkk..",
		"...kmhhchhhmk...",
		"...kkkkkkkkkk...",
		"...kmhhchhhmk...",
		"...kkkkkkkkkk...",
		"...kocococock...",
		"...kkkkkkkkkk...",
		"................",
		"................",
	],
	# 2-3 PLACEHOLDER: the silver armour (the armour's shape in pale plate with ivory light and no copper).
	&"armor_t2": [
		"................",
		"....kk....kk....",
		"...kssk..kssk...",
		"..khsskkkksshk..",
		".khsssshhsssshk.",
		".kkkkkkkkkkkkkk.",
		"..khsssssssshk..",
		"..kkkkkggkkkkk..",
		"...khsskkssmk...",
		"...kkkkkkkkkk...",
		"...khssssssmk...",
		"...kkkkkkkkkk...",
		"...khshshshsk...",
		"...kkkkkkkkkk...",
		"................",
		"................",
	],
	# 2-3 PLACEHOLDER: the silver ingot (a pale bar).
	&"ingot_silver": [
		"................",
		"................",
		"................",
		"................",
		".....kkkkkkkkk..",
		"....ksssssssshk.",
		"...kssssssshkhk.",
		"..kkkkkkkkkkhhk.",
		"..khssssssmkhk..",
		"..khhhhhhmmkk...",
		"..khmmmmmmmk....",
		"..kkkkkkkkkk....",
		"................",
		"................",
		"................",
		"................",
	],
	# M11b: the rare armour (the armour's shape in tanned hide and gold; a picture of the item only: ● R21 no new looks on the body).
	&"armor_rare": [
		"................",
		"....kk....kk....",
		"...kggk..kggk...",
		"..kcCgkkkkgCck..",
		".kcCCCcggcCCCck.",
		".kkkkkkkkkkkkkk.",
		"..kcCCCCCCCCck..",
		"..kkkkgggkkkkk..",
		"...kcCCgCCCck...",
		"...kkkkgkkkkk...",
		"...kcCCgCCCck...",
		"...kkkkkkkkkk...",
		"...kgogogogok...",
		"...kkkkkkkkkk...",
		"................",
		"................",
	],
	# M11b: the snare (○ gameplay-design §3.4 올가미: a noose of cord and its running end).
	&"snare": [
		"................",
		"....kkkkkk......",
		"...kllllllk.....",
		"..klwkkkkwlk....",
		"..klk....klk....",
		"..klk....klk....",
		"..klwkkkkwlk....",
		"...kllllllkk....",
		"....kkkkklwk....",
		".........kwlk...",
		"..........kwlk..",
		"...........kwlk.",
		"............klk.",
		".............k..",
		"................",
		"................",
	],
	# M11b: the rare material (the placeholder 희귀 정수: a drop of lit amber with a gold heart).
	&"rare_essence": [
		"................",
		"................",
		"................",
		".......kk.......",
		"......kggk......",
		".....kgssgk.....",
		".....kgssgk.....",
		"....kaggggak....",
		"....kaggggak....",
		"....kcaaaack....",
		".....kcccck.....",
		".....kkkkkk.....",
		"................",
		"................",
		"................",
		"................",
	],
	# M12a: the boss's relic (Config.BOSS_RELIC, PLACEHOLDER: a dark stone reliquary bound in clotted blood with the heretic leader's
	# demon-orange flame inside, ● brief §5.7 R49).
	&"boss_relic": [
		"................",
		"......kkkk......",
		".....kFFFFk.....",
		"....kFggggFk....",
		"....kkFFFFkk....",
		"...kkkkkkkkkk...",
		"..kTTkkkkkkTTk..",
		"..kTkDDDDDDkTk..",
		"..kTkDFggFDkTk..",
		"..kTkDFggFDkTk..",
		"..kTkDDDDDDkTk..",
		"..kTkkkkkkkkTk..",
		"..kTTTTTTTTTTk..",
		"..kkkkkkkkkkkk..",
		"................",
		"................",
	],
	# 2-3: the corrupted saint's relic (Config.SAINT_RELIC, PLACEHOLDER: a cracked halo over a torn white vestment with a corrupted heart).
	&"saint_relic": [
		".....kkkkkk.....",
		"...kkggggggkk...",
		"..kggkkkkkkggk..",
		"..kgk..kk..kgk..",
		".kgk...k....kgk.",
		".kgk........kgk.",
		"..kgk.kkkk.kgk..",
		"..kggkssssk.gk..",
		"...kksssssskk...",
		"..kssssssssssk..",
		"..kssssDDssssk..",
		"..khssDffDsshk..",
		"..khhssDDsskk...",
		"...khsskhssk....",
		"....kkk.kkk.....",
		"................",
	],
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
	# M7b: the axe (a broad iron bit with a light edge on a wooden haft; no axe icon art exists).
	&"axe": [
		"................",
		"......kkk.......",
		".....kmhhk......",
		"....kmmhhhk.....",
		"....kmmmhhkk....",
		"....kmmmkdwk....",
		".....kkkdwk.....",
		"......kdwk......",
		".....kdwk.......",
		"....kdwk........",
		"...kdwk.........",
		"..kdwk..........",
		".kdwk...........",
		".kwk............",
		"..k.............",
		"................",
	],
	# M8a: money (● R41; NamesKo.ITEMS' 은화, a silver coin): a pale iron coin with a gold lamp flame struck
	# on it, an ash-black rim (no coin art exists).
	&"money": [
		"................",
		"................",
		".....kkkkkk.....",
		"...kkhhhhhhkk...",
		"..khhsshhhhhmk..",
		"..khshhhghhhmk..",
		".khshhhgghhhmmk.",
		".khshhggghhhmmk.",
		".khhhhkggkhhmmk.",
		".khhhhkkkkhmmmk.",
		"..khhhkkkkhmmk..",
		"..kmhhhhhhmmmk..",
		"...kkmmmmmmkk...",
		".....kkkkkk.....",
		"................",
		"................",
	],
}
## M7a: the tier mark drawn over a better weapon's base icon (top left, 3x3, gold with an ash-black edge). 2-3 PLACEHOLDER: a silver weapon's is
## bigger and pale (5x5).
const TIER_MARK: Array = ["kgk", "ggg", "kgk"]
const TIER2_MARK: Array = ["kkskk", "kssmk", "ssssm", "kssmk", "kkmkk"]

static var _cache: Dictionary[StringName, Texture2D] = {}
## 2-3: the new set's icons, cached apart (tests and the start menu switch ArtStyle.fable between games).
static var _fable_cache: Dictionary[StringName, Texture2D] = {}


## The new-set icon file of `id` (exists for every item).
static func fable_path(id: StringName) -> String:
	return FABLE_DIR + "%s_f01.png" % id


## Icon of an item (null for unknown items or a missing file). With ArtStyle.fable the new set's (the old one where it has none).
static func texture_for(id: StringName) -> Texture2D:
	if not Element.of(id).is_empty():
		return _element_texture(id)
	if ArtStyle.fable:
		if not _fable_cache.has(id):
			var path: String = fable_path(id)
			_fable_cache[id] = load(path) as Texture2D if ItemDB.has(id) and ResourceLoader.exists(path) else _old_texture(id)
		return _fable_cache[id]
	return _old_texture(id)


## R89: a piece of gear with an element on it: its plain item's icon (of the set drawn now) with the element's small stone at the bottom right.
const ELEMENT_MARK: Array = [".kk.", "k21k", "k11k", "k10k", ".kk."]
const ELEMENT_COLORS: Dictionary[StringName, Array] = {
	Element.FIRE: [Color8(0xc4, 0x3a, 0x2c), Color8(0xe0, 0x86, 0x1a), Color8(0xf5, 0xd9, 0x72)],
	Element.ICE: [Color8(0x5d, 0x7b, 0x82), Color8(0x8f, 0xb0, 0xb4), Color8(0xd6, 0xe4, 0xe0)],
	Element.EARTH: [Color8(0x46, 0x69, 0x2e), Color8(0x6a, 0x8f, 0x3c), Color8(0xb9, 0xc6, 0x6a)],
}
static var _element_cache: Dictionary[String, Texture2D] = {}


static func _element_texture(id: StringName) -> Texture2D:
	var key: String = "%s %s" % [id, ArtStyle.fable]
	if not _element_cache.has(key):
		var under: Texture2D = texture_for(Element.plain(id))
		var img: Image = LightGen.to_rgba8(under.get_image())
		var ramp: Array = ELEMENT_COLORS[Element.of(id)]
		var at: Vector2i = Vector2i(SIZE - 4, SIZE - ELEMENT_MARK.size())
		for y: int in ELEMENT_MARK.size():
			var row: String = ELEMENT_MARK[y]
			for x: int in row.length():
				if row[x] == "k":
					img.set_pixel(at.x + x, at.y + y, PALETTE["k"])
				elif row[x] != ".":
					var c: Color = ramp[int(row[x])]
					img.set_pixel(at.x + x, at.y + y, c)
		_element_cache[key] = ImageTexture.create_from_image(img)
	return _element_cache[key]


## The old set's icon of `id` (cached).
static func _old_texture(id: StringName) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	var tex: Texture2D = null
	if def == null and MAPS.has(id):
		tex = ImageTexture.create_from_image(image_from_map(id))  # M12a: a code picture that is no item (the altar upgrade's row)
	if def != null:
		if not def.icon_code.is_empty():
			var img: Image = image_from_map(def.icon_code)
			if img != null:
				if def.tier >= 1 and not def.base.is_empty():
					_mark_tier(img, TIER_MARK if def.tier == 1 else TIER2_MARK)  # M7a: a better weapon = its base's icon + the mark
				tex = ImageTexture.create_from_image(img)
		elif not def.icon_parts.is_empty() and ResourceLoader.exists(def.icon_path):
			# M7b: a build piece's icon composed from parts of its art (ItemDB.BUILD_ICONS).
			tex = ImageTexture.create_from_image(compose_parts(LightGen.to_rgba8((load(def.icon_path) as Texture2D).get_image()),
				def.icon_parts))
		elif def.icon_fit and ResourceLoader.exists(def.icon_path):
			tex = ImageTexture.create_from_image(fit_icon(LightGen.to_rgba8((load(def.icon_path) as Texture2D).get_image())))
		elif ResourceLoader.exists(def.icon_path):
			tex = load(def.icon_path) as Texture2D
			if tex != null and def.icon_region.has_area():
				# M6a: an icon cut from a strip (the potions, ItemDB.STRIP_POTIONS) becomes its own 16x16 image.
				var strip: Image = LightGen.to_rgba8(tex.get_image())
				tex = ImageTexture.create_from_image(strip.get_region(def.icon_region))
	_cache[id] = tex
	return tex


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


## M7a: draws `mark` (TIER_MARK, TIER2_MARK) at the top left of `img`.
static func _mark_tier(img: Image, mark: Array) -> void:
	for y: int in mark.size():
		var row: String = mark[y]
		for x: int in row.length():
			if PALETTE.has(row[x]):
				img.set_pixel(x, y, PALETTE[row[x]])


## M7b: a 16x16 icon from parts of `src` (RGBA8): each [Rect2i source, Vector2i place] pair copied as it is (later parts
## over earlier ones; transparent pixels stay transparent).
static func compose_parts(src: Image, parts: Array) -> Image:
	var out: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for part: Array in parts:
		var r: Rect2i = part[0]
		var at: Vector2i = part[1]
		out.blend_rect(src, r, at)
	return out


## M7a: a 16x16 icon from a placed picture (`src`, RGBA8): its opaque box (alpha >= 128) shrunk by the smallest whole
## step that fits 16x16 (every step-th pixel, nearest; no new colours), centred across and standing on the bottom row.
static func fit_icon(src: Image) -> Image:
	var lo: Vector2i = Vector2i(src.get_width(), src.get_height())
	var hi: Vector2i = Vector2i(-1, -1)
	for y: int in src.get_height():
		for x: int in src.get_width():
			if src.get_pixel(x, y).a8 >= 128:
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
	var out: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	if hi.x < 0:
		return out
	var box: Vector2i = hi - lo + Vector2i.ONE
	var step: int = maxi(ceili(float(maxi(box.x, box.y)) / SIZE), 1)
	var w: int = ceili(float(box.x) / step)
	var h: int = ceili(float(box.y) / step)
	var at: Vector2i = Vector2i((SIZE - w) / 2, SIZE - h)
	for y: int in h:
		for x: int in w:
			var p: Color = src.get_pixel(lo.x + x * step, lo.y + y * step)
			if p.a8 >= 128:
				out.set_pixel(at.x + x, at.y + y, Color(p.r, p.g, p.b, 1.0))
	return out
