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

## [name, hue (0..1, < 0 = keep), saturation factor, value factor]. PROVISIONAL.
const HAIR_PRESETS: Array[Array] = [
	["갈색", -1.0, 1.0, 1.0],
	["검정", 0.95, 0.4, 0.42],
	["금발", 0.12, 0.8, 1.2],
	["붉은색", 0.015, 1.15, 1.08],
	["잿빛", 0.08, 0.12, 1.05],
]
const OUTFIT_PRESETS: Array[Array] = [
	["청회색", -1.0, 1.0, 1.0],
	["진홍", 0.99, 2.6, 1.15],
	["남색", 0.63, 1.9, 0.95],
	["이끼", 0.22, 1.7, 1.0],
	["보라", 0.8, 1.6, 1.0],
	["검정", 0.0, 0.35, 0.55],
]

## Shader arrays: 12 slots for hair + outfit sources (8 + 2).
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


static func hair_index(i: int) -> int:
	return clampi(i, 0, HAIR_PRESETS.size() - 1)


static func outfit_index(i: int) -> int:
	return clampi(i, 0, OUTFIT_PRESETS.size() - 1)


## The start menu's names of a preset.
static func hair_name(i: int) -> String:
	return str(HAIR_PRESETS[hair_index(i)][0])


static func outfit_name(i: int) -> String:
	return str(OUTFIT_PRESETS[outfit_index(i)][0])


## The material for the body sprite (null = the drawn colours: no shader at all).
static func material(hair: int, outfit: int) -> ShaderMaterial:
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
		src.append_array(OUTFIT)
		dst.append_array(ramp_for(OUTFIT, OUTFIT_PRESETS[outfit]))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter(&"src", PackedColorArray(src))
	m.set_shader_parameter(&"dst", PackedColorArray(dst))
	m.set_shader_parameter(&"count", src.size())
	return m
