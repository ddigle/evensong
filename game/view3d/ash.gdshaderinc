// The corrupted land where the picture is of whole dots (MapCam.dotted): a dot of its painting to a dot of the picture (assets/concept/04-env/ash-ground/ash_dots.py).
// The flat game's picture has only a colour for it there (ash_flat.gdshaderinc), a px of which is four dots wide.
#include "res://world/ash_flat.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
uniform sampler2D ash_dots : filter_nearest, repeat_disable;    // sRGB, as it is
uniform bool ash_fine = false;
// The floor pieces as well (assets/concept/04-env/fable-stations/src/floors_fine.py): their slabs, and a texel a tile, 0 or 1 + its sides where the paving goes on
// (BuildView.paved).
uniform sampler2D slabs : filter_nearest, repeat_disable;    // sRGB, as it is
uniform sampler2D paved : filter_nearest, repeat_disable, hint_default_black;
// And tilled soil (assets/concept/04-env/meadow/soil_dots.py), dry, and watered under it; and a texel a tile: 0, 1 tilled, 2 watered too (FieldView.tilled).
uniform sampler2D soil_dots : filter_nearest, repeat_disable;    // sRGB, as it is
uniform sampler2D tilled : filter_nearest, repeat_disable, hint_default_black;
const ivec2 SLABS_AT = ivec2(0, 704);    // BuildView.FLOORS_Y, in its dots
const float SLAB_BLADES = 0.7;    // how high the meadow's blades stand before a floor or a field, of what they do before the corrupted land. PROVISIONAL (by eye)

// 0: no floor piece at world px `px`.
int paved_at(vec2 px) {
	ivec2 c = ivec2(floor(px / 16.0));
	return c == clamp(c, ivec2(0), textureSize(paved, 0) - 1) ? int(texelFetch(paved, c, 0).r * 255.0 + 0.5) : 0;
}

// 0: no field at world px `px`.
int tilled_at(vec2 px) {
	ivec2 c = ivec2(floor(px / 16.0));
	return c == clamp(c, ivec2(0), textureSize(tilled, 0) - 1) ? int(texelFetch(tilled, c, 0).r * 255.0 + 0.5) : 0;
}

// From the middle of the picture's dot `px` is in, as the land's are: by the place alone, which goes with whoever walks, every fourth dot was another one at each step.
vec2 dot_at(vec2 px) {
	vec2 dot_ = (floor(by_look(px) * vec2(4.0, 2.0)) + 0.5) / vec2(4.0, 2.0);
	return dot_.x * look_turn + dot_.y * vec2(-look_turn.y, look_turn.x);
}

vec3 soil_at(int state, vec2 px) {
	ivec2 side = ivec2(textureSize(soil_dots, 0).x);
	ivec2 at = ivec2(floor(dot_at(px) * 4.0)) % side;
	return texelFetch(soil_dots, clamp(at, ivec2(0), side - 1) + ivec2(0, (state - 1) * side.y), 0).rgb;    // no field is beyond the map's edge
}

vec3 slab_at(int piece, vec2 px) {
	ivec2 c = ivec2(floor(px / 16.0));
	vec2 on = dot_at(px);
	ivec2 tile = ivec2(piece - 1, (c.x & 3) + (c.y & 3) * 4);    // BuildView.floor_rect
	return texelFetch(slabs, SLABS_AT + tile * 64 + clamp(ivec2((on - vec2(c) * 16.0) * 4.0), ivec2(0), ivec2(63)), 0).rgb;
}

// How much of the land is to be seen where the picture is `v`; 0: none, or another ground. Two plates of ice, one over the other on a bank, hide as much, but they are blue.
float ash_left(vec4 v) {
	float left = (1.0 - v.a) / (1.0 - ASH_SHARE);
	return ash_fine && left < 1.1 && v.r > v.b ? left : 0.0;
}

// The picture's colour `c` (sRGB, times its alpha) at world px `px` with the land's dots where its one colour was.
vec3 ash_under(vec3 c, float left, vec2 px) {
	int piece = paved_at(px);
	if (piece > 0) {
		return max(c + left * (slab_at(piece, px) - ASH_FLAT * ASH_SHARE), 0.0);
	}
	int state = tilled_at(px);
	if (state > 0) {
		return max(c + left * (soil_at(state, px) - ASH_FLAT * ASH_SHARE), 0.0);
	}
	ivec2 whole = textureSize(ash_dots, 0);
	ivec2 at = ivec2(floor(by_look(px) * vec2(4.0, 2.0)));    // 30 degrees over the ground, a px toward the camera is half as high as one across is wide
	at = ((at % whole) + whole) % whole;
	return max(c + left * (texelFetch(ash_dots, at, 0).rgb - ASH_FLAT * ASH_SHARE), 0.0);
}

// The meadow's last blades, which stand up before the land behind them: one in each column of dots, in tufts. PROVISIONAL (by eye): up to seven dots high.
float ash_hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

float ash_blade_light(vec2 px) {
	return mix(0.8, 1.25, ash_hash(floor(by_look(px).x * 4.0) + 7.0));
}

// What of the meadow hides the land at `px` in the flat game's `picture` (whose corner is at `corner`): its alpha is 0 where nothing does. Where the meadow is cut out
// of the picture (VillageFloor), `cut` is true: the painting beneath it is to be seen. `curve`: what the picture's colours are raised to, as sRGB: 1, or 2.2 (a source_color).
vec4 ash_blade(sampler2D picture, vec2 corner, vec2 px, float curve, out bool cut) {
	float column = floor(by_look(px).x * 4.0);
	float tuft = ash_hash(floor(column / 6.0) + 31.0);
	float high = 3.6 * tuft * (0.35 + 0.65 * ash_hash(column)) * (paved_at(px) > 0 || tilled_at(px) > 0 ? SLAB_BLADES : 1.0);    // px of the ground: two dots each
	vec2 down = vec2(-look_turn.y, look_turn.x);
	ivec2 most = textureSize(picture, 0) - 1;
	vec4 root = texelFetch(picture, clamp(ivec2(floor(px + down * high - corner)), ivec2(0), most), 0);
	cut = root.a < 0.5;    // nothing, or no more than a shade on it
	float blue = pow(0.75, curve);
	if (cut || root.a < 0.999 || root.g < pow(0.7, curve) * root.r || root.b > blue * root.g) {
		return vec4(0.0);    // the land goes on, or a field or a floor lies there
	}
	vec4 c = texelFetch(picture, clamp(ivec2(floor(px + down * (high + 2.0) - corner)), ivec2(0), most), 0);
	c = c.a < 0.999 || c.b > blue * c.g ? root : c;
	return vec4(c.rgb * pow(ash_blade_light(px), curve), 1.0);
}
