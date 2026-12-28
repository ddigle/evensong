class_name SkillIcons
extends RefCounted
## M9a, 2-3 (● R73): the HUD's skill icons: every skill and the lock (the choice slot: not in the slice) have a picture, FABLE_DIR +
## "<id>_f01.png" (16x16 like the item icons, drawn at the slot's (1, 1); assets/concept/05-ui/fable-skills, src/build.py --copy). The 3x5
## "R" glyph is for the signature key (the HUD's digits draw 1 2 3). Layout values are IMPL.

## The signature key's glyph, 3x5 like Hud.DIGITS.
const R_GLYPH: Array = ["110", "101", "110", "101", "101"]

const FABLE_DIR: String = "res://art/fable/skills/"
## PROVISIONAL: the choice skills wear another skill's picture in their own colour until they have theirs.
const STAND_INS: Dictionary[StringName, Array] = {
	&"judgement": [&"crushing_blow", Color(1.0, 0.84, 0.42)], &"upheaval": [&"ground_slam", Color(1.0, 0.66, 0.36)],
	&"spirit_herd": [&"fan_shot", Color(0.62, 1.0, 0.86)], &"night_forest": [&"healing_mist", Color(0.66, 1.0, 0.46)],
	&"bulwark": [&"guardian_oath", Color(1.0, 0.84, 0.42)], &"star_rain": [&"arrow_rain", Color(0.8, 0.9, 1.0)],
	&"evening_bell": [&"holy_burst", Color(1.0, 0.8, 0.4)], &"rose_window": [&"blessing", Color(1.0, 0.62, 0.8)],
	&"bright_vein": [&"rockfall", Color(0.6, 0.95, 1.0)], &"moon_caps": [&"potion_throw", Color(0.72, 0.6, 1.0)],
}
const LOCK_ID: StringName = &"lock"

static var _textures: Dictionary[StringName, Texture2D] = {}


static func path_of(id: StringName) -> String:
	return FABLE_DIR + String(id) + "_f01.png"


## The picture of skill `id` (or LOCK_ID); null when it has none (cached either way).
static func texture_for(id: StringName) -> Texture2D:
	if not _textures.has(id) and STAND_INS.has(id):
		var of: StringName = STAND_INS[id][0]
		var tint: Color = STAND_INS[id][1]
		_textures[id] = tinted(texture_for(of), tint)
	if not _textures.has(id):
		var path: String = path_of(id)
		_textures[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[id]


static func tinted(from: Texture2D, tint: Color) -> Texture2D:
	if from == null:
		return null
	var img: Image = LightGen.to_rgba8(from.get_image())
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			var l: float = c.get_luminance()
			img.set_pixel(x, y, Color(c.lerp(tint * minf(l * 1.6, 1.0), 0.75), c.a))
	return ImageTexture.create_from_image(img)


static func lock_texture() -> Texture2D:
	return texture_for(LOCK_ID)
