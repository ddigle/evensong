class_name BodyColors
extends RefCounted
## 2-2 (● concept-art-brief §5.6 R64: per-player colours by palette swap, chosen when the character is made): the base body's hair and
## outfit colours swapped for a preset's. The body sheets (art/fable/body_f01_*) use HAIR (the head's eight browns) and OUTFIT (the tunic's two
## blue-greys) nowhere else (fable-surface src/rig.py), so a shader that swaps exact colours touches nothing else. The darkest hair shade
## (#582e26) is shared with the boots and stays, and so do the skin, the eyes and the signature layers.
##
## A preset is a hue and saturation / value factors applied to the source ramp (its light-to-dark order kept), so every preset is a ramp
## of the same steps. Preset 0 of each is the drawn colour (no swap). PROVISIONAL (brief §5.6 sets no colours): the agent chose them to
## stay inside the warm, dim world (brief §4); the person changes any after playing.
## A preset's index is saved in the character file and sent on the wire: keep the order and the count.

## The drawn ramps, light to dark (sheet colours).
const HAIR: Array[Color] = [Color8(0xd7, 0x80, 0x4e), Color8(0xc9, 0x7a, 0x4d), Color8(0xbf, 0x74, 0x60), Color8(0xbf, 0x5e, 0x3d),
	Color8(0xaf, 0x6b, 0x44), Color8(0xae, 0x73, 0x44), Color8(0x8a, 0x40, 0x32), Color8(0x73, 0x44, 0x30)]
const OUTFIT: Array[Color] = [Color8(0x5d, 0x7b, 0x82), Color8(0x41, 0x4e, 0x5e)]
## R108: the cloth of each class's own clothes (art/fable/body_f02_*, costumes.py OUTFIT: the cape, the hood, the coat, the hat and skirt), light to
## dark; nothing else on those sheets has these colours. An outfit preset swaps this instead of the tunic; preset 0 is the clothes as drawn.
const COSTUME: Dictionary[String, Array] = {
	"paladin": [Color8(0xdd, 0x64, 0x50), Color8(0xb9, 0x3a, 0x3c), Color8(0x7c, 0x24, 0x32)],
	"miner": [Color8(0xe0, 0xa0, 0x44), Color8(0xb3, 0x74, 0x30)],
	"archer": [Color8(0x74, 0xa4, 0x52), Color8(0x4b, 0x7a, 0x3e), Color8(0x2e, 0x52, 0x31)],
	"cleric": [Color8(0x50, 0x73, 0xb4), Color8(0x35, 0x51, 0x8c), Color8(0x23, 0x38, 0x66)],
	"herbalist": [Color8(0xb1, 0x84, 0xc6), Color8(0x82, 0x58, 0xa0), Color8(0x57, 0x36, 0x72)],
}
## PROVISIONAL (by eye, all classes and presets side by side): how light a preset makes the lightest cloth, against the plain tunic in it.
const COSTUME_LIGHT: float = 1.25

## [name, hue (0..1, < 0 = keep), saturation factor, value factor]. PROVISIONAL.
const HAIR_PRESETS: Array[Array] = [
	["갈색", -1.0, 1.0, 1.0],
	["검정", 0.95, 0.4, 0.42],
	["금발", 0.12, 0.8, 1.2],
	["붉은색", 0.015, 1.15, 1.08],
	["잿빛", 0.08, 0.12, 1.05],
]
const OUTFIT_PRESETS: Array[Array] = [
	["기본", -1.0, 1.0, 1.0],
	["진홍", 0.99, 2.6, 1.15],
	["남색", 0.63, 1.9, 0.95],
	["이끼", 0.22, 1.7, 1.0],
	["보라", 0.8, 1.6, 1.0],
	["검정", 0.0, 0.35, 0.55],
]

## Shader arrays: 12 slots for hair + outfit sources (8 + 2 or 3).
const SHADER_CODE: String = """
shader_type canvas_item;
uniform vec4 src[12];
uniform vec4 dst[12];
uniform int count = 0;
varying vec4 tint;
void vertex() {
	tint = COLOR;  // the node's modulate (the hit flash): fragment's COLOR already holds the texture, so it is kept apart
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	for (int i = 0; i < count; i++) {
		if (distance(c.rgb, src[i].rgb) < 0.002) {
			c.rgb = dst[i].rgb;
			break;
		}
	}
	COLOR = c * tint;
}
"""

static var _shader: Shader


## One preset's ramp from `ramp` (preset 0: `ramp` itself).
static func ramp_for(ramp: Array[Color], preset: Array) -> Array[Color]:
	var out: Array[Color] = []
	var hue: float = preset[1]
	var sat: float = preset[2]
	var val: float = preset[3]
	for c: Color in ramp:
		if hue < 0.0:
			out.append(c)
		else:
			out.append(Color.from_hsv(hue, clampf(c.s * sat, 0.0, 1.0), clampf(c.v * val, 0.0, 1.0)))
	return out


## A class's cloth in an outfit preset: the hue and the strength the preset gives the plain tunic, the cloth's own steps of light.
static func costume_ramp(class_id: String, preset: Array) -> Array[Color]:
	var ramp: Array[Color] = []
	ramp.assign(COSTUME[class_id])
	var hue: float = preset[1]
	if hue < 0.0:
		return ramp
	var tunic: Color = ramp_for(OUTFIT, preset)[0]
	var out: Array[Color] = []
	for c: Color in ramp:
		out.append(Color.from_hsv(hue, tunic.s, clampf(c.v / ramp[0].v * tunic.v * COSTUME_LIGHT, 0.0, 1.0)))
	return out


static func hair_index(i: int) -> int:
	return clampi(i, 0, HAIR_PRESETS.size() - 1)


static func outfit_index(i: int) -> int:
	return clampi(i, 0, OUTFIT_PRESETS.size() - 1)


## The start menu's names of a preset.
static func hair_name(i: int) -> String:
	return str(HAIR_PRESETS[hair_index(i)][0])


static func outfit_name(i: int) -> String:
	return str(OUTFIT_PRESETS[outfit_index(i)][0])


## The material for the body sprite in the clothes of `class_id`, or the plain tunic (null = the drawn colours: no shader at all).
static func material(hair: int, outfit: int, class_id: String = "") -> ShaderMaterial:
	hair = hair_index(hair)
	outfit = outfit_index(outfit)
	if hair == 0 and outfit == 0:
		return null
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var src: Array[Color] = []
	var dst: Array[Color] = []
	if hair != 0:
		src.append_array(HAIR)
		dst.append_array(ramp_for(HAIR, HAIR_PRESETS[hair]))
	if outfit != 0:
		if COSTUME.has(class_id):
			src.append_array(COSTUME[class_id])
			dst.append_array(costume_ramp(class_id, OUTFIT_PRESETS[outfit]))
		else:
			src.append_array(OUTFIT)
			dst.append_array(ramp_for(OUTFIT, OUTFIT_PRESETS[outfit]))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter(&"src", PackedColorArray(src))
	m.set_shader_parameter(&"dst", PackedColorArray(dst))
	m.set_shader_parameter(&"count", src.size())
	return m
