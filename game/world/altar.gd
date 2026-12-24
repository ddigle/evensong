class_name Altar
extends Node2D
## The altar on its footprint (placeholder art: 04-env altar_v04, an adoption candidate, ○ R29).
##
## The node sits at the bottom centre of the footprint, so a y-sorted parent draws characters whose
## feet are south of the footprint in front of it and the others behind. The art (48x57, opaque
## rows 5-47) is placed with its top-left on the footprint's top-left: its bottom outline row lands
## on the footprint's last pixel row.
##   Sprite  altar_v04.png (lit), world light layer
##   Flames  emissive mask = pixels that differ from altar_v04_unlit.png and are bright
##           (Config.FLAME_MIN_LUMA), drawn again unshaded so the evening never darkens them
## M10a (● R45 "차례 하나 = 등잔 하나"): during a group prayer (and for Config.PRAYER_RESULT_SHOW_TICKS after it) each of the nine
## lamps (Config.PRAYER_LAMP_FLAMES, in the turns' order) shows its state instead (show_lamps; ○ R45 outside a prayer the altar keeps
## its own picture, all nine lit): a lamp not lit gets its box (Config.PRAYER_LAMP_BOX) of the unlit picture over it (LampCover,
## the world light like the sprite), a lit one its flame from the mask (LampFlames, unshaded); the lamp being answered shows an
## ember in its bowl, a failed one flickers out (Config.PRAYER_FLICKER_*: a low guttering flame on and off) and then shows a soot
## mark. Both pictures are the 04-env art already here: no new art file. The ember, the guttering flame and the soot are
## PLACEHOLDER pixels (IMPL).
## M12a (● brief §5.7 R49: the altar's upgrade tier 1 looks like candA): at the world's altar tier 1 (WorldProgress, set_tier) the picture is
## 04-env altar_up1_candA_v02 (56x64: altar_v04's body unchanged at (4, 12) on a plinth, four gold corner candlesticks, an ivory cloth with a
## gold band; its _unlit, _litbase and _emissive companions copied with it) used exactly like altar_v04: the lit picture on the world light,
## the flames = what differs from its unlit picture and is bright, drawn again unshaded (the 9 lamps' 81 px and the candles' flames: every
## pixel on a lamp's box or a candle, tests/test_altar_tier.gd). The _litbase and _emissive companions are kept but not read (altar_v04's
## _litbase is not even copied: both tiers follow the one lit/unlit rule; README known issues "M12 candA 빛 마스크"). Its
## top-left goes TIER_ART's shift from altar_v04's (the art notes' "(-4, -7)": the body lands where altar_v04's stood) and the 9 prayer
## lamps (Config.PRAYER_LAMP_FLAMES, altar_v04's spots) are TIER_ART's lamp shift further into the picture: (4, 7), on the candA lamps
## (tests/test_altar_tier.gd checks every lamp's 9 flame px there).
## R93: in the new set it is a solid model (SolidArt altar_0..2, layout.json `altars`) that turns with the camera, its nine lamps' and its candles'
## flames each a little moving fire at its own point on it; a lamp not lit has none. Only a world with the front village keeps the flat picture.

const LIT: Texture2D = preload("res://art/env/altar_v04.png")
const UNLIT: Texture2D = preload("res://art/env/altar_v04_unlit.png")
## M12a: the tier-1 pictures (04-env candA v02, ● R49).
const LIT_UP1: Texture2D = preload("res://art/env/altar_up1_candA_v02.png")
const UNLIT_UP1: Texture2D = preload("res://art/env/altar_up1_candA_v02_unlit.png")
## M12a (IMPL, the art notes' numbers): per altar tier [lit, unlit, the picture's top-left from altar_v04's, the prayer lamps' shift in the
## picture from Config.PRAYER_LAMP_FLAMES]. 2-3 (R79): the old set has no tier-2 picture (tier 1's stands for it).
const TIER_ART: Array[Array] = [
	[LIT, UNLIT, Vector2i(0, 0), Vector2i(0, 0)],
	[LIT_UP1, UNLIT_UP1, Vector2i(-4, -7), Vector2i(4, 7)],
	[LIT_UP1, UNLIT_UP1, Vector2i(-4, -7), Vector2i(4, 7)],
]
## 2-3 (● R70 새 화풍, ArtStyle.fable): the front-village altar (assets/concept/04-env/fable-structures, src/build.py) drawn to the same
## contract as altar_v04 / candA: the same canvases (48x57, opaque bottom row 47; tier 1 56x64 with the tier-0 body at (4, 7)), the
## nine lamps' flames on Config.PRAYER_LAMP_FLAMES (9 px each in the 2 x 5, all the lit/unlit difference in Config.PRAYER_LAMP_BOX),
## tier 1's four candle flames 4 px each in columns 5-8 / 46-49. So the shifts below are TIER_ART's and the prayer lamps work alike.
const FABLE_LIT: Texture2D = preload("res://art/fable/altar_f01.png")
const FABLE_UNLIT: Texture2D = preload("res://art/fable/altar_f01_unlit.png")
const FABLE_LIT_UP1: Texture2D = preload("res://art/fable/altar_up1_f01.png")
const FABLE_UNLIT_UP1: Texture2D = preload("res://art/fable/altar_up1_f01_unlit.png")
## 2-3 (● gameplay-design §7 R79): tier 2's two, by the same contract (56x87, tier 0's body at (4, 30), the saint's halo behind the lamps).
const FABLE_LIT_UP2: Texture2D = preload("res://art/fable/altar_up2_f01.png")
const FABLE_UNLIT_UP2: Texture2D = preload("res://art/fable/altar_up2_f01_unlit.png")
const FABLE_TIER_ART: Array[Array] = [
	[FABLE_LIT, FABLE_UNLIT, Vector2i(0, 0), Vector2i(0, 0)],
	[FABLE_LIT_UP1, FABLE_UNLIT_UP1, Vector2i(-4, -7), Vector2i(4, 7)],
	[FABLE_LIT_UP2, FABLE_UNLIT_UP2, Vector2i(-4, -30), Vector2i(4, 30)],
]

## M10a: how a lamp looks (lamp_look): lit (its flame), unlit (not answered yet, or a flicker's off beat), the ember of the lamp
## being answered, out (soot), a failed one's guttering flame (a flicker's on beat).
enum Look { LIT, UNLIT, EMBER, SOOT, GUTTER }
## M10a (IMPL, placeholder pixels relative to a lamp's flame origin, on the unlit picture): the ember (a 2 x 2 copper light glow in the bowl
## under where the flame would be), the soot mark of a lamp gone out (ash black, a wisp above the bowl), and the guttering flame
## of one failing (low in the bowl: rust tips over a copper base).
const EMBER_PIXELS: Array[Vector2i] = [Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4)]
const EMBER: Color = Color8(0xdf, 0x90, 0x3f)
const SOOT_PIXELS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
const SOOT: Color = Color8(0x1a, 0x17, 0x14)
const GUTTER_TIP_PIXELS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)]
const GUTTER_TIP: Color = Color8(0xc4, 0x42, 0x1c)
const GUTTER_BASE_PIXELS: Array[Vector2i] = [Vector2i(0, 4), Vector2i(1, 4)]
const GUTTER_BASE: Color = Color8(0xc0, 0x6a, 0x2e)
## M10a: a flame's size in the mask (2 x 5 px at each Config.PRAYER_LAMP_FLAMES spot).
const FLAME_SIZE: Vector2i = Vector2i(2, 5)
## Polish 3 (art review 1211 #7, view only): the new set's tier-2 halo stands up to 30 px over the plinth, and on its start-village spot (the
## plaza) it crossed the chapel's door. Its picture's rows above the plinth's back edge (HALO_ROWS: the ring and the back candles' tops;
## fable-structures build.py HALO_ROWS) are drawn at HALO_OVER_ALPHA where a village piece drawn behind the altar (its feet north of the
## altar's) is opaque, so the door shows through the ring; over open ground, and away from the village, the ring is whole. The back
## candles (HALO_KEEP, their flames drawn unshaded over them) stay whole. PROVISIONAL alpha (by eye: the door reads through, the ring still shows).
const HALO_ROWS: int = 32
const HALO_KEEP: Array[Rect2i] = [Rect2i(4, 23, 5, 9), Rect2i(46, 23, 5, 9)]
const HALO_OVER_ALPHA: float = 0.45
## R93: the solid halo's middle: px of height, and how much higher on the screen than the flat picture's it lies in the middle view (off the art).
const HALO_Z: float = 41.0
const HALO_HIGHER: float = 7.0
const NO_VILLAGE: Vector2i = Vector2i(-1048576, -1048576)

static var _unshaded: CanvasItemMaterial
## M12a: the flame masks by tier. 2-3: and picture set (key tier * 2 + 1 for the new set).
static var _flame_images: Dictionary[int, Image] = {}
static var _tier_flames: Dictionary[int, ImageTexture] = {}
## Polish 3: the halo pictures made for a place (halo_over_village), by picture, top-left and feet line.
static var _halo_pictures: Dictionary[String, Texture2D] = {}

## 2-3: the picture set this altar draws (ArtStyle.fable when it was made).
var fable: bool = false
var footprint_px: Rect2i
var sprite: Sprite2D
var flames: Sprite2D
## M10a: the lamps' overlay (see the class comment) and what it shows (empty = the altar's own picture). Tests read `looks`.
var lamp_cover: Node2D
var lamp_flames: Node2D
var looks: PackedInt32Array = PackedInt32Array()
## M12a: the tier its picture shows (set_tier).
var tier: int = 0
## Polish 3: the start village's cell (0, 0) on this map (setup; NO_VILLAGE: none), for the tier-2 halo over its pieces.
var village_origin: Vector2i = NO_VILLAGE
var village_kind: int = Village.Kind.NONE
## R93: the solid's stage (setup), the altar on it (null: the flat picture) and its fires, the lamps' first.
var stage: SolidStage
var seen: SolidStage.Seen
var fires: Array[SolidStage.Seen] = []
var _shadow: Sprite2D
var _lamps_at: Array[Vector3] = []


func _init() -> void:
	fable = ArtStyle.fable
	sprite = Sprite2D.new()
	sprite.name = &"Sprite"
	sprite.texture = tier_row(0, fable)[0]
	sprite.centered = false
	sprite.light_mask = Config.LIGHT_LAYER_WORLD
	add_child(sprite)
	flames = Sprite2D.new()
	flames.name = &"Flames"
	flames.texture = tier_flame_texture(0, fable)
	flames.centered = false
	flames.material = unshaded_material()
	sprite.add_child(flames)
	lamp_cover = Node2D.new()
	lamp_cover.name = &"LampCover"
	lamp_cover.light_mask = Config.LIGHT_LAYER_WORLD
	lamp_cover.draw.connect(_draw_cover)
	sprite.add_child(lamp_cover)
	lamp_flames = Node2D.new()
	lamp_flames.name = &"LampFlames"
	lamp_flames.material = unshaded_material()
	lamp_flames.draw.connect(_draw_flames)
	sprite.add_child(lamp_flames)


## Places the altar on a footprint given in cells. Polish 3: `p_village_origin`, the start village's cell (0, 0) on the map if it holds one.
## R93: `p_stage`, what turns the solids of its map (null: the flat picture).
func setup(footprint_cells: Rect2i, p_village_origin: Vector2i = NO_VILLAGE, p_village_kind: int = Village.Kind.NONE, p_stage: SolidStage = null) -> void:
	_undress()
	stage = p_stage
	footprint_px = Rect2i(footprint_cells.position * Config.TILE, footprint_cells.size * Config.TILE)
	village_origin = p_village_origin
	village_kind = p_village_kind
	position = Vector2(footprint_px.position.x + footprint_px.size.x / 2.0, footprint_px.end.y)
	if _dress():
		return
	sprite.position = Vector2(footprint_px.position + tier_shift(tier, fable)) - position
	sprite.texture = picture()


## M12a: shows altar tier `t`'s picture (TIER_ART; beyond the last, the last).
func set_tier(t: int) -> void:
	tier = clampi(t, 0, TIER_ART.size() - 1)
	_undress()
	if _dress():
		return
	sprite.texture = picture()
	flames.texture = tier_flame_texture(tier, fable)
	if footprint_px.has_area():
		sprite.position = Vector2(footprint_px.position + tier_shift(tier, fable)) - position
	lamp_cover.queue_redraw()
	lamp_flames.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_undress()


## R93: the solid of its tier in place of the picture; false: this altar is a flat one.
func _dress() -> bool:
	var rows: Dictionary = Village.layout(Village.Kind.OAK).altars
	if not fable or stage == null or village_kind == Village.Kind.FRONT or not footprint_px.has_area() or not rows.has(str(tier)):
		return false
	var row: Dictionary = rows[str(tier)]
	var key: StringName = StringName(str(row["base"]))
	var fire: StringName = StringName(str(row["flame"]))
	if not SolidArt.has(key) or not SolidArt.has(fire):
		return false
	seen = stage.dress(sprite, key, position, 0.0, position)
	seen.turned = lamp_flames.queue_redraw
	_shadow = stage.shadow(key, position)
	flames.visible = false
	_lamps_at.clear()
	var lamps: Array = row["flames"]
	var candles: Array = row["candles"]
	for at: Array in lamps + candles:
		var p: Vector3 = Vector3(Village.real(at[0]), Village.real(at[1]), Village.real(at[2]))
		var f: SolidStage.Seen = stage.make(fire, position + Vector2(p.x, p.y), 0.0, position)
		sprite.add_child(f.sprite)
		seen.hang(f.sprite, p)
		fires.append(f)
		if _lamps_at.size() < lamps.size():
			_lamps_at.append(p)
	_show_fires()
	return true


func _undress() -> void:
	if seen == null:
		return
	if is_instance_valid(stage):
		stage.drop(seen)
		for f: SolidStage.Seen in fires:
			stage.drop(f)
	for f: SolidStage.Seen in fires:
		f.sprite.free()
	fires.clear()
	if is_instance_valid(_shadow):
		_shadow.free()
	seen = null
	sprite.frame = 0
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.offset = Vector2.ZERO
	sprite.material = null
	flames.visible = looks.is_empty()


## R93: how far from the flat picture's halo the shown one is (AltarRaise's flare is cut to that picture).
func halo_shift() -> Vector2:
	if seen == null:
		return Vector2.ZERO
	return Vector2(seen.lean.x * HALO_Z, (SolidArt.B_MID - seen.lean.y) * HALO_Z - HALO_HIGHER).round()


## R93: the lamps' fires as the prayer has them (the candles always burn).
func _show_fires() -> void:
	for i: int in _lamps_at.size():
		fires[i].sprite.visible = i >= looks.size() or looks[i] == Look.LIT
	lamp_flames.queue_redraw()


## M12a: the picture's top-left from altar_v04's at tier `t`. 2-3: of either picture set.
static func tier_shift(t: int, p_fable: bool = ArtStyle.fable) -> Vector2i:
	var v: Vector2i = tier_row(t, p_fable)[2]
	return v


## M12a: the prayer lamps' shift in tier `t`'s picture.
static func lamp_shift(t: int, p_fable: bool = ArtStyle.fable) -> Vector2i:
	var v: Vector2i = tier_row(t, p_fable)[3]
	return v


## 2-3: tier `t`'s row of TIER_ART, or of FABLE_TIER_ART for the new picture set.
static func tier_row(t: int, p_fable: bool = ArtStyle.fable) -> Array:
	var rows: Array[Array] = FABLE_TIER_ART if p_fable else TIER_ART
	return rows[clampi(t, 0, rows.size() - 1)]


## M12a: tier `t`'s unlit picture.
static func tier_unlit(t: int, p_fable: bool = ArtStyle.fable) -> Texture2D:
	var tex: Texture2D = tier_row(t, p_fable)[1]
	return tex


## M12a: tier `t`'s flame mask (tier 0: flame_image(), as before). 2-3: of either picture set, cached.
static func tier_flame_image(t: int, p_fable: bool = ArtStyle.fable) -> Image:
	var key: int = clampi(t, 0, TIER_ART.size() - 1) * 2 + (1 if p_fable else 0)
	if not _flame_images.has(key):
		var row: Array = tier_row(t, p_fable)
		var lit: Texture2D = row[0]
		var unlit: Texture2D = row[1]
		_flame_images[key] = LightGen.emissive_mask(lit.get_image(), unlit.get_image(), Config.FLAME_MIN_LUMA)
	return _flame_images[key]


static func tier_flame_texture(t: int, p_fable: bool = ArtStyle.fable) -> ImageTexture:
	var key: int = clampi(t, 0, TIER_ART.size() - 1) * 2 + (1 if p_fable else 0)
	if not _tier_flames.has(key):
		_tier_flames[key] = ImageTexture.create_from_image(tier_flame_image(t, p_fable))
	return _tier_flames[key]


## Top-left of the art in world pixels (M12a: its tier's picture, TIER_ART's shift).
func art_origin() -> Vector2i:
	return footprint_px.position + tier_shift(tier, fable)


## The lit picture the sprite shows: its tier's, and polish 3: the new set's tier 2 on a village map with its halo see-through over the village
## pieces drawn behind it (halo_over_village).
func picture() -> Texture2D:
	var lit: Texture2D = tier_row(tier, fable)[0]
	if lit != FABLE_LIT_UP2 or village_origin == NO_VILLAGE or not footprint_px.has_area():
		return lit
	var shift: Vector2i = village_origin * Config.TILE
	return halo_over_village(lit, art_origin() - shift, footprint_px.end.y - shift.y, village_kind)


## Polish 3: picture `lit` (the tier-2 one) with the pixels of its rows above HALO_ROWS (but HALO_KEEP) at HALO_OVER_ALPHA (R84: all of them) when
## an opaque pixel of a standing start-village piece (Village.Layout.sprites, not the flat bridge) whose feet are north of `feet` lies under them: `at` is the
## picture's top-left and `feet` the altar's feet line, both in village px of village `kind` (Village.Kind). `lit` itself when nothing is under the halo. Cached.
static func halo_over_village(lit: Texture2D, at: Vector2i, feet: int, kind: int) -> Texture2D:
	var key: String = "%s|%s|%d|%d" % [lit.resource_path, at, feet, kind]
	if _halo_pictures.has(key):
		return _halo_pictures[key]
	var img: Image = LightGen.to_rgba8(lit.get_image())
	var halo: Rect2i = Rect2i(at, Vector2i(img.get_width(), HALO_ROWS))
	var behind: Array[Array] = []  # [picture, its box in village px]
	for e: Variant in Village.layout(kind).sprites:
		var p: Dictionary = e
		if p.has("group") or p.has("until") or p.has("frames"):
			continue  # R92: what comes and goes with the village's plots, and the animated strips, never decide it (the picture is made once)
		if p.get("flat", false) == true or Village.num(p["y"]) + Village.num(p["foot"]) >= feet:
			continue
		var tex: Texture2D = load(Village.layout(kind).art + "props/%s.png" % str(p["name"])) as Texture2D
		var box: Rect2i = Rect2i(Vector2i(Village.num(p["x"]), Village.num(p["y"])), Vector2i(tex.get_size()))
		if box.intersects(halo):
			behind.append([LightGen.to_rgba8(tex.get_image()), box])
	# R84 (사람이 정함: the ring split into a faint arc and two gold legs): once any of the ring lies over a piece behind, the whole ring (but
	# HALO_KEEP) is drawn at HALO_OVER_ALPHA, one strength all round.
	var over: bool = false
	for y: int in HALO_ROWS:
		for x: int in img.get_width():
			if over or img.get_pixel(x, y).a == 0.0 or HALO_KEEP.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x, y))):
				continue
			var v: Vector2i = at + Vector2i(x, y)
			for b: Array in behind:
				var box2: Rect2i = b[1]
				var piece: Image = b[0]
				if box2.has_point(v) and piece.get_pixelv(v - box2.position).a >= 0.5:
					over = true
					break
	if over:
		for y2: int in HALO_ROWS:
			for x2: int in img.get_width():
				var c: Color = img.get_pixel(x2, y2)
				if c.a > 0.0 and not HALO_KEEP.any(func(r: Rect2i) -> bool: return r.has_point(Vector2i(x2, y2))):
					img.set_pixel(x2, y2, Color(c, c.a * HALO_OVER_ALPHA))
	_halo_pictures[key] = ImageTexture.create_from_image(img) if over else lit
	return _halo_pictures[key]


## Tier 0's flame mask (2-3: of the current picture set).
static func flame_image() -> Image:
	return tier_flame_image(0)


static func flame_texture() -> ImageTexture:
	return tier_flame_texture(0)


static func unshaded_material() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


# --- M10a: the lamps during a prayer ------------------------------------------------------------------------------

## How lamp state `state` (Prayer.Lamp) changed `age` ticks ago looks; `current` = it is being answered now.
static func lamp_look(state: int, age: int, current: bool) -> int:
	match state:
		Prayer.Lamp.LIT:
			return Look.LIT
		Prayer.Lamp.OUT:
			if age < Config.PRAYER_FLICKER_TICKS:
				return Look.GUTTER if (age / Config.PRAYER_FLICKER_STEP) % 2 == 0 else Look.UNLIT
			return Look.SOOT
	return Look.EMBER if current else Look.UNLIT


## Lamp `i`'s box in the picture (Config.PRAYER_LAMP_BOX around its flame). M12a: in tier `t`'s picture (its lamp shift).
static func lamp_box(i: int, t: int = 0, p_fable: bool = ArtStyle.fable) -> Rect2i:
	return Rect2i(lamp_flame(i, t, p_fable) + Config.PRAYER_LAMP_BOX.position, Config.PRAYER_LAMP_BOX.size)


## M12a: lamp `i`'s flame spot in tier `t`'s picture.
static func lamp_flame(i: int, t: int = 0, p_fable: bool = ArtStyle.fable) -> Vector2i:
	return Config.PRAYER_LAMP_FLAMES[i] + lamp_shift(t, p_fable)


## Shows the lamps as `p_looks` (Look per lamp, in Config.PRAYER_LAMP_FLAMES order); empty = the altar's own picture again.
func show_lamps(p_looks: PackedInt32Array) -> void:
	if p_looks == looks:
		return
	looks = p_looks.duplicate()
	if seen != null:
		_show_fires()
		return
	flames.visible = looks.is_empty()
	lamp_cover.queue_redraw()
	lamp_flames.queue_redraw()


## R93: where lamp `i`'s flame begins (lamp_flame) on the solid as it is turned now, from the altar's foot.
func _lamp_spot(i: int) -> Vector2i:
	var p: Vector3 = _lamps_at[i]
	return Vector2i(Vector2(p.x, p.y).round() + Vector2(seen.lean.x * p.z, -seen.lean.y * p.z).round()) - Vector2i(1, FLAME_SIZE.y - 1)


## R96: where lamp `i`'s flame is on the solid, from the altar's foot (px; z up).
func lamp_at(i: int) -> Vector3:
	return _lamps_at[i]


func _draw_cover() -> void:
	if seen != null:
		return
	for i: int in mini(looks.size(), Config.PRAYER_LAMP_FLAMES.size()):
		if looks[i] != Look.LIT:
			var b: Rect2 = Rect2(lamp_box(i, tier, fable))
			lamp_cover.draw_texture_rect_region(tier_unlit(tier, fable), b, b)


func _draw_flames() -> void:
	for i: int in mini(looks.size(), Config.PRAYER_LAMP_FLAMES.size() if seen == null else _lamps_at.size()):
		var f: Vector2i = lamp_flame(i, tier, fable) if seen == null else _lamp_spot(i)
		match looks[i]:
			Look.LIT when seen == null:
				var r: Rect2 = Rect2(Vector2(f), Vector2(FLAME_SIZE))
				lamp_flames.draw_texture_rect_region(tier_flame_texture(tier, fable), r, r)
			Look.EMBER:
				for q: Vector2i in EMBER_PIXELS:
					lamp_flames.draw_rect(Rect2(Vector2(f + q), Vector2.ONE), EMBER)
			Look.SOOT:
				for q: Vector2i in SOOT_PIXELS:
					lamp_flames.draw_rect(Rect2(Vector2(f + q), Vector2.ONE), SOOT)
			Look.GUTTER:
				for q: Vector2i in GUTTER_BASE_PIXELS:
					lamp_flames.draw_rect(Rect2(Vector2(f + q), Vector2.ONE), GUTTER_BASE)
				for q: Vector2i in GUTTER_TIP_PIXELS:
					lamp_flames.draw_rect(Rect2(Vector2(f + q), Vector2.ONE), GUTTER_TIP)
