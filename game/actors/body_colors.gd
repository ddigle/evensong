class_name BodyColors
extends RefCounted
## 2-2 (● concept-art-brief §5.6 R64: per-player colours by palette swap, chosen when the character is made): the base body's hair and
## outfit colours swapped for a preset's. The body sheets (art/chars/base_body_v03_*) use HAIR and OUTFIT only on the hair and the shirt
## (tools/art/swap_groups.py moved every other pixel of those colours by 1), so a shader that swaps exact colours touches nothing else.
## The darkest hair shade (#411a26) is shared with the boots and stays, and so do the skin, the eyes and the signature layers.
##
## A preset is a hue and saturation / value factors applied to the source ramp (its light-to-dark order kept), so every preset is a ramp
## of the same steps. Preset 0 of each is the drawn colour (no swap). PROVISIONAL (brief §5.6 sets no colours): the agent chose them to
## stay inside the warm, dim world (brief §4); the person changes any after playing.
## 2-3 (ArtStyle.fable): the front-village body has its own ramps (FABLE_HAIR: the head's eight browns, its darkest #582e26 shared
## with the boots stays; FABLE_OUTFIT: the tunic's two blue-greys; tools/art/swap_groups.py --fable moved every other pixel of these
## colours by 1) and its own factors, so a preset index (saved in the character file, sent on the wire) names the same colour in both
## sets. Only preset 0 differs: the drawn tunic is blue-grey there, not 생성.

## The drawn ramps, light to dark (sheet colours).
const HAIR: Array[Color] = [Color8(0xab, 0x5e, 0x37), Color8(0x79, 0x3f, 0x2d), Color8(0x6d, 0x35, 0x2a), Color8(0x52, 0x26, 0x25)]
const OUTFIT: Array[Color] = [Color8(0xf1, 0xe3, 0xc5), Color8(0xbb, 0xa1, 0x8e), Color8(0xb6, 0x99, 0x8a), Color8(0xaa, 0x88, 0x81),
	Color8(0xa1, 0x7d, 0x7b), Color8(0x97, 0x71, 0x72)]

## [name, hue (0..1, < 0 = keep), saturation factor, value factor]. PROVISIONAL.
const HAIR_PRESETS: Array[Array] = [
	["갈색", -1.0, 1.0, 1.0],
	["검정", 0.95, 0.45, 0.45],
	["금발", 0.11, 0.85, 1.55],
	["붉은색", 0.02, 1.25, 1.2],
	["잿빛", 0.08, 0.15, 1.3],
]
const OUTFIT_PRESETS: Array[Array] = [
	["생성", -1.0, 1.0, 1.0],
	["진홍", 0.99, 3.2, 0.78],
	["남색", 0.62, 2.4, 0.62],
	["이끼", 0.22, 2.2, 0.66],
	["보라", 0.8, 2.0, 0.66],
	["검정", 0.0, 0.6, 0.38],
]

## 2-3: the front-village body (art/fable/body_f01_*), light to dark.
const FABLE_HAIR: Array[Color] = [Color8(0xd7, 0x80, 0x4e), Color8(0xc9, 0x7a, 0x4d), Color8(0xbf, 0x74, 0x60), Color8(0xbf, 0x5e, 0x3d),
	Color8(0xaf, 0x6b, 0x44), Color8(0xae, 0x73, 0x44), Color8(0x8a, 0x40, 0x32), Color8(0x73, 0x44, 0x30)]
const FABLE_OUTFIT: Array[Color] = [Color8(0x5d, 0x7b, 0x82), Color8(0x41, 0x4e, 0x5e)]
## Same names and order as HAIR_PRESETS / OUTFIT_PRESETS (preset 0 = the drawn colour). PROVISIONAL, tuned on the fable ramps.
const FABLE_HAIR_PRESETS: Array[Array] = [
	["갈색", -1.0, 1.0, 1.0],
	["검정", 0.95, 0.4, 0.42],
	["금발", 0.12, 0.8, 1.2],
	["붉은색", 0.015, 1.15, 1.08],
	["잿빛", 0.08, 0.12, 1.05],
]
const FABLE_OUTFIT_PRESETS: Array[Array] = [
	["청회색", -1.0, 1.0, 1.0],
	["진홍", 0.99, 2.6, 1.15],
	["남색", 0.63, 1.9, 0.95],
	["이끼", 0.22, 1.7, 1.0],
	["보라", 0.8, 1.6, 1.0],
	["검정", 0.0, 0.35, 0.55],
]

## Shader arrays: 12 slots for hair + outfit sources (old ramps 4 + 6, fable 8 + 2).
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


## 2-3: the ramps and presets of the picture set ArtStyle draws.
static func hair_ramp() -> Array[Color]:
	return FABLE_HAIR if ArtStyle.fable else HAIR


static func outfit_ramp() -> Array[Color]:
	return FABLE_OUTFIT if ArtStyle.fable else OUTFIT


static func hair_presets() -> Array[Array]:
	return FABLE_HAIR_PRESETS if ArtStyle.fable else HAIR_PRESETS


static func outfit_presets() -> Array[Array]:
	return FABLE_OUTFIT_PRESETS if ArtStyle.fable else OUTFIT_PRESETS


## The start menu's names of a preset (the set ArtStyle draws).
static func hair_name(i: int) -> String:
	return str(hair_presets()[hair_index(i)][0])


static func outfit_name(i: int) -> String:
	return str(outfit_presets()[outfit_index(i)][0])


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
		src.append_array(hair_ramp())
		dst.append_array(ramp_for(hair_ramp(), hair_presets()[hair]))
	if outfit != 0:
		src.append_array(outfit_ramp())
		dst.append_array(ramp_for(outfit_ramp(), outfit_presets()[outfit]))
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter(&"src", PackedColorArray(src))
	m.set_shader_parameter(&"dst", PackedColorArray(dst))
	m.set_shader_parameter(&"count", src.size())
	return m
