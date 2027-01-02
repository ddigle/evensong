class_name SkillVfx
extends RefCounted
## 2-3 (● gameplay-design §8 R73, view only): the skill effects. PixelLab vfx_workbench strips made for this
## game (assets/concept/03-pixel/fable-skill-vfx, copied byte for byte to res://art/fable/skills/vfx/<name>_f01.png): the frames in one
## row, each cell centred on the skill's point. CombatView draws them: a burst (one
## shot over Config.SKILL_BURST_TICKS), a strike's warning (over its delay), a zone (looping). A burst with no strip (a snare's catch)
## gets CombatView's code rings. The rules, the timing and the wire are untouched: the picture only reads the burst's kind, age, radius and aim.

const DIR: String = "res://art/fable/skills/vfx/"
## R75: the second dungeon's strips lie with the corrupted's sheets (assets/concept/03-pixel/fable-corrupted/vfx).
const CORRUPTED_DIR: String = HereticArt.CORRUPTED_DIR + "vfx/"
const CORRUPTED: Array[StringName] = [&"pool_clear", &"pool_clear_big", &"burst", &"burst_ground", &"root_dug"]
## Strip name -> [frames, cell w, cell h, the radius drawn (px)]. A cell is drawn at 1x unless the skill's radius is more than
## SCALE_SLACK_PX off the drawn one (then scaled by the ratio, e.g. a changed Config radius before a new strip is made).
const SHEETS: Dictionary[StringName, Array] = {
	&"taunt": [6, 136, 136, 64], &"taunt_wide": [6, 232, 232, 112], &"slam": [6, 88, 88, 40], &"heal": [6, 32, 36, 10],
	&"oath": [6, 146, 146, 64], &"holy": [6, 60, 60, 24], &"rain_land": [6, 74, 74, 32], &"rocks_land": [6, 68, 68, 28],
	&"rocks_land_ground": [6, 68, 68, 28], &"taunt_ground": [6, 136, 136, 64], &"taunt_wide_ground": [6, 232, 232, 112],
	&"slam_ground": [6, 88, 88, 40], &"oath_ground": [6, 146, 146, 64], &"holy_ground": [6, 60, 60, 24], &"rain_land_ground": [6, 74, 74, 32],
	&"crush": [6, 64, 64, 28], &"heavy": [6, 62, 62, 24], &"heavy_ground": [6, 36, 26, 24], &"sweep": [6, 64, 64, 26], &"shield_break": [6, 44, 44, 10],
	&"fire_out": [6, 56, 52, 20], &"daze": [6, 36, 32, 10], &"stun_stars": [8, 28, 16, 0],
	&"rain_warn": [8, 84, 84, 32], &"rocks_warn": [8, 76, 76, 28], &"blessing": [8, 140, 140, 64], &"mist": [8, 76, 76, 32],
	&"pool_clear": [8, 56, 56, 20], &"pool_clear_big": [8, 84, 80, 34], &"burst": [8, 92, 86, 32], &"burst_ground": [8, 68, 68, 32], &"root_dug": [6, 48, 52, 16],
}
## Arena.BurstKind -> its strips (the one drawn nearest the burst's radius is used: the taunt's 64 or, with the kinds, 112).
const BURSTS: Dictionary[int, Array] = {
	Arena.BurstKind.TAUNT: [&"taunt", &"taunt_wide"], Arena.BurstKind.SLAM: [&"slam"], Arena.BurstKind.HEAL: [&"heal"],
	Arena.BurstKind.OATH: [&"oath"], Arena.BurstKind.HOLY: [&"holy"], Arena.BurstKind.RAIN: [&"rain_land"],
	Arena.BurstKind.ROCKS: [&"rocks_land"], Arena.BurstKind.CRUSH: [&"crush"], Arena.BurstKind.HEAVY: [&"heavy"],
	Arena.BurstKind.SWEEP: [&"sweep"], Arena.BurstKind.SHIELD_BREAK: [&"shield_break"], Arena.BurstKind.FIRE_OUT: [&"fire_out"],
	Arena.BurstKind.DAZE: [&"daze"], Arena.BurstKind.POOL_CLEAN: [&"pool_clear", &"pool_clear_big"],
	Arena.BurstKind.BODY_BURST: [&"burst"], Arena.BurstKind.ROOT_DUG: [&"root_dug"], Arena.BurstKind.BREATH: [&"burst"],
}
## Strip -> [what of it is on the ground, a strip of its own; how far along the aim the blow lands (px, as drawn)]. CombatView shows that one on the
## ground layer, under everybody and never turned, and sorts the burst itself by where it lands (a blow struck north is behind the striker). The split
## ground, and every ring: it lies as the rules' circle does, as far from the middle north as east. Upright on a new map's low camera (MapCam.LAND) it
## stood over ground twice as far off as the blow reaches; and over the people the rockfall's was taken for a foe's fire.
const GROUND: Dictionary[StringName, Array] = {&"heavy": [&"heavy_ground", 15.0], &"rocks_land": [&"rocks_land_ground", 0.0],
	&"taunt": [&"taunt_ground", 0.0], &"taunt_wide": [&"taunt_wide_ground", 0.0], &"slam": [&"slam_ground", 0.0], &"oath": [&"oath_ground", 0.0],
	&"holy": [&"holy_ground", 0.0], &"rain_land": [&"rain_land_ground", 0.0], &"burst": [&"burst_ground", 0.0]}
## Strip -> how many of its frames, from the first, are the blade itself, which goes round him level, at his waist. Cards3D leans that picture back till the
## look meets it at ARC_SEEN degrees: 90 is upright, facing the camera; the camera's own (MapCam) or less is level. The heavy blow's others are the star and
## the stones where it lands: they stand.
const BLADES: Dictionary[StringName, int] = {&"crush": 6, &"sweep": 6, &"heavy": 1}
## PROVISIONAL (by eye, the desktop 12-30, of 90, 40 and 0): upright the blade goes past his feet where it should go through him, level it is a thread to the
## north and the south.
const ARC_SEEN: float = 40.0
const WAIST_PX: float = 12.0
const STRIKES: Dictionary[int, StringName] = {Arena.StrikeKind.ARROWS: &"rain_warn", Arena.StrikeKind.ROCKS: &"rocks_warn"}
const ZONES: Dictionary[int, StringName] = {Arena.ZoneKind.BLESSING: &"blessing", Arena.ZoneKind.MIST: &"mist"}
## IMPL: how far over the feet (px) a burst's cell is centred: the heal's pluses and the shield's shards on the body's middle
## (Heretic.FX_LIFT_PX, where the priest's shield sits), the long stun's stars popping from the head. R75: a cleared pool's steam rises
## out of its cell's lower part (the strips' anchor).
const LIFT_PX: Dictionary[int, int] = {Arena.BurstKind.HEAL: 12, Arena.BurstKind.SHIELD_BREAK: 12, Arena.BurstKind.DAZE: 24,
	Arena.BurstKind.POOL_CLEAN: 4}
## IMPL: a stunned heretic's looping stars sit this far over its feet (round its head, under its HP bar; an elite's ×Heretic.ELITE_SCALE).
const STUN_STARS_LIFT_PX: float = 21.0
## IMPL: a looping strip's frames last this many ticks (10 fps at Config.NET_TICK_RATE 60, as drawn).
const LOOP_FRAME_TICKS: int = 6
const SCALE_SLACK_PX: float = 3.0

## IMPL: how wide an arc a strip draws (degrees), for one a narrower blow borrows: that shows only as much of it as it strikes (cut).
const ARC_DEG: Dictionary[StringName, float] = {&"sweep": 240.0}

## Those that are drawn anew at so many dots to a px, by the same cells and frames, for a picture of whole dots (MapCam.dotted; assets/concept/03-pixel/
## fable-skill-vfx/src/fine.py): the old ones' lines are four dots wide there, and a blade's crescent hid whom it struck. The others' px are cut (look).
const FINE: Array[StringName] = [&"crush", &"sweep", &"heavy", &"heal", &"shield_break", &"daze"]
const FINE_DOTS: int = 4

const MIST_LIT: Color = Color(0.66, 0.92, 0.45)  ## PROVISIONAL (by eye), and so is
const MIST_DARK: Color = Color(0.1, 0.24, 0.1)

static var _finer: Dictionary[Texture2D, ShaderMaterial] = {}
static var _textures: Dictionary[StringName, Texture2D] = {}
static var _cuts: Dictionary[String, Texture2D] = {}


static func path(sheet: StringName) -> String:
	return (CORRUPTED_DIR if CORRUPTED.has(sheet) else DIR) + String(sheet) + "_f01.png"


## Whether `sheet` is shown as FINE has it.
static func is_fine(sheet: StringName) -> bool:
	return MapCam.now.dotted and FINE.has(sheet)


## The strip's texture.
static func texture(sheet: StringName) -> Texture2D:
	if sheet == &"mist" and CliOptions.current().test_cast_look != 0:
		return _green_mist()
	var key: StringName = StringName(sheet + "_fine") if is_fine(sheet) else sheet
	if not _textures.has(key):
		_textures[key] = load(DIR + key + "_f01.png" if key != sheet else path(sheet)) as Texture2D
	return _textures[key]


## The healing mist's ring in the green of what heals (CastFx.PLUS_HUES), with nothing in it: its pluses are Casts3D's. As it was drawn, a red ring with red
## bubbles, eight of eight who did not know it took it for poison or a blow and would have stepped out.
static func _green_mist() -> Texture2D:
	if not _cuts.has("mist"):
		var img: Image = (load(path(&"mist")) as Texture2D).get_image().duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var wide: int = img.get_width() / frames(&"mist")
		var middle: Vector2 = Vector2(wide - 1, img.get_height() - 1) / 2.0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.0:
					var ring: bool = Vector2(x % wide, y).distance_to(middle) > drawn_radius(&"mist") - 3.5
					img.set_pixel(x, y, Color.TRANSPARENT if not ring else MIST_LIT if c.v > 0.5 else MIST_DARK)
		_cuts["mist"] = ImageTexture.create_from_image(img)
	return _cuts["mist"]


## Strip `sheet` with nothing outside the `arc_deg` round +x in any of its frames (the strip itself where it draws no more than that).
static func cut(sheet: StringName, arc_deg: float) -> Texture2D:
	if arc_deg >= ARC_DEG.get(sheet, 0.0):
		return texture(sheet)
	var key: String = "%s/%d%s" % [sheet, roundi(arc_deg), " fine" if is_fine(sheet) else ""]
	if not _cuts.has(key):
		var img: Image = texture(sheet).get_image().duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var wide: int = img.get_width() / frames(sheet)
		var middle: Vector2 = Vector2(wide - 1, img.get_height() - 1) / 2.0
		for y: int in img.get_height():  # a row at a time, not a px: it is made in the middle of a fight
			var first: int = clampi(ceili(middle.x + absf(y - middle.y) / tan(deg_to_rad(arc_deg) / 2.0)), 0, wide)
			for i: int in frames(sheet):
				img.fill_rect(Rect2i(i * wide, y, first, 1), Color.TRANSPARENT)
		_cuts[key] = ImageTexture.create_from_image(img)
	return _cuts[key]


static func frames(sheet: StringName) -> int:
	var row: Array = SHEETS[sheet]
	var n: int = row[0]
	return n


## Whether frame `frame` of strip `sheet` is a blade on its way round.
static func is_blade(sheet: StringName, frame: int) -> bool:
	return frame < BLADES.get(sheet, 0)


static func arc_seen() -> float:
	var asked: float = CliOptions.current().test_arc
	return asked if asked >= 0.0 else ARC_SEEN


## The strip for burst kind `kind` reaching `radius` (&"" = none: draw the rings).
static func burst_sheet(kind: int, radius: float) -> StringName:
	var best: StringName = &""
	for s: StringName in BURSTS.get(kind, []):
		if best == &"" or absf(drawn_radius(s) - radius) < absf(drawn_radius(best) - radius):
			best = s
	return best


static func strike_sheet(kind: int) -> StringName:
	return STRIKES[kind]


static func zone_sheet(kind: int) -> StringName:
	return ZONES[kind]


static func drawn_radius(sheet: StringName) -> float:
	var row: Array = SHEETS[sheet]
	var r: float = row[3]
	return r


## A one-shot strip's frame `age` ticks into `span` (its frames spread evenly, the last held).
static func once_frame(sheet: StringName, age: int, span: int) -> int:
	var n: int = frames(sheet)
	return clampi(age * n / maxi(span, 1), 0, n - 1)


## A looping strip's frame at `ticks` (one per LOOP_FRAME_TICKS).
static func loop_frame(sheet: StringName, ticks: int) -> int:
	return (maxi(ticks, 0) / LOOP_FRAME_TICKS) % frames(sheet)


## The strip's scale for a skill reaching `radius` (1 within SCALE_SLACK_PX of the drawn radius).
static func scale_for(sheet: StringName, radius: float) -> float:
	var drawn: float = drawn_radius(sheet)
	if drawn <= 0.0 or absf(radius - drawn) <= SCALE_SLACK_PX:
		return 1.0
	return radius / drawn


## What the strip `tex` over the picture is drawn with, unshaded: where that is of whole dots its px are cut finer (finer.gdshader), for they are four of those wide (`fine`: they are not, FINE).
static func look(tex: Texture2D, fine: bool = false) -> Material:
	if fine or not MapCam.now.dotted:
		return FixtureView.unshaded_material()
	if not _finer.has(tex):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = View3D.shader("res://view3d/finer.gdshader")
		m.set_shader_parameter(&"strip", tex)
		_finer[tex] = m
	return _finer[tex]


## Where burst `b`'s ground part is: as far along its aim as its blow lands (GROUND).
static func lands(b: Arena.Burst) -> Vector2:
	var sheet: StringName = burst_sheet(b.kind, b.radius)
	if not GROUND.has(sheet):
		return b.pos
	var far: float = GROUND[sheet][1]
	return b.pos.round() + (Combat.aim_vector(b.aim) * far * scale_for(sheet, b.radius)).round()


static func burst_lift(kind: int) -> int:
	return LIFT_PX.get(kind, 0)


## Shows frame `frame` of strip `sheet` on `sprite`: centred `lift` px over its node, turned `angle` (an arc drawn facing +x turned to
## its aim), scaled `scale`, no wider than `arc_deg` (cut).
static func show(sprite: Sprite2D, sheet: StringName, frame: int, lift: float = 0.0, angle: float = 0.0, scale: float = 1.0,
		arc_deg: float = 360.0) -> void:
	var tex: Texture2D = cut(sheet, arc_deg)
	if sprite.texture != tex:
		sprite.texture = tex
		sprite.hframes = frames(sheet)
		sprite.centered = true
		sprite.region_enabled = false
	sprite.frame = clampi(frame, 0, frames(sheet) - 1)
	sprite.position = Vector2(0.0, -lift)
	sprite.rotation = angle
	sprite.scale = Vector2(scale, scale) / (FINE_DOTS if is_fine(sheet) else 1)
