class_name SkillIcons
extends RefCounted
## M9a, 2-3 (● R73): the HUD's skill icons: every skill, the choice skills (key 3) and the lock have a picture, FABLE_DIR +
## "<id>_f01.png" (16x16 like the item icons, drawn at the slot's (1, 1); assets/concept/05-ui/fable-skills, src/build.py --copy). The 3x5
## "R" glyph is for the signature key (the HUD's digits draw 1 2 3). Layout values are IMPL.

## The signature key's glyph, 3x5 like Hud.DIGITS.
const R_GLYPH: Array = ["110", "101", "110", "101", "101"]

const FABLE_DIR: String = "res://art/fable/skills/"
const LOCK_ID: StringName = &"lock"

static var _textures: Dictionary[StringName, Texture2D] = {}


static func path_of(id: StringName) -> String:
	var shown: StringName = Config.THIEF_PICTURES.get(id, id)
	return FABLE_DIR + String(shown) + "_f01.png"


## The picture of skill `id` (or LOCK_ID); null when it has none (cached either way).
static func texture_for(id: StringName) -> Texture2D:
	if not _textures.has(id):
		var path: String = path_of(id)
		_textures[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[id]


static func lock_texture() -> Texture2D:
	return texture_for(LOCK_ID)
