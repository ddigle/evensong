class_name SkillIcons
extends RefCounted
## M9a, 2-3 (● R73): the HUD's skill icons: every skill, the choice skills (key 3) and the lock have a picture, FABLE_DIR +
## "<id>_f01.png" (16x16 like the item icons, drawn at the slot's (1, 1); assets/concept/05-ui/fable-skills, src/build.py --copy). KEY_GLYPHS
## are the letters on their keys (the HUD's digits draw 1 2 3). Layout values are IMPL.

## What stands on a skill slot's key (Hud), 3x5 as Hud.DIGITS, the rows one after the other. No signs: so small, a [ is a C. The four arrows are the
## controller's cross (Hud.CROSS_SIGNS).
const KEY_GLYPHS: Dictionary[String, String] = {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111", "F": "111100110100100",
	"G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100", "Q": "010101101110011", "R": "110101110101101",
	"S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111",
	"▲": "000010111111000", "▼": "000111111010000", "◀": "001011111011001", "▶": "100110111110100",
}

const FABLE_DIR: String = "res://art/fable/skills/"
const LOCK_ID: StringName = &"lock"

static var _textures: Dictionary[StringName, Texture2D] = {}


static func path_of(id: StringName) -> String:
	return FABLE_DIR + String(id) + "_f01.png"


## The picture of skill `id` (or LOCK_ID); null when it has none (cached either way).
static func texture_for(id: StringName) -> Texture2D:
	if not _textures.has(id):
		var path: String = path_of(id)
		_textures[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[id]


static func lock_texture() -> Texture2D:
	return texture_for(LOCK_ID)
