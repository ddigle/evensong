// The corrupted land where the picture is of whole dots (MapCam.dotted): a dot of its painting to a dot of the picture (assets/concept/04-env/ash-ground/ash_dots.py).
// The flat game's picture has only a colour for it there (ash_flat.gdshaderinc), a px of which is four dots wide.
#include "res://world/ash_flat.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
uniform sampler2D ash_dots : filter_nearest, repeat_disable;    // sRGB, as it is
uniform bool ash_fine = false;

// How much of the land is to be seen where the picture's alpha is `a`; 0: none, or another ground.
float ash_left(float a) {
	float left = (1.0 - a) / (1.0 - ASH_SHARE);
	return ash_fine && left < 1.1 ? left : 0.0;
}

// The picture's colour `c` (sRGB, times its alpha) at world px `px` with the land's dots where its one colour was.
vec3 ash_under(vec3 c, float left, vec2 px) {
	ivec2 whole = textureSize(ash_dots, 0);
	ivec2 at = ivec2(floor(by_look(px) * vec2(4.0, 2.0)));    // 30 degrees over the ground, a px toward the camera is half as high as one across is wide
	at = ((at % whole) + whole) % whole;
	return max(c + left * (texelFetch(ash_dots, at, 0).rgb - ASH_FLAT * ASH_SHARE), 0.0);
}

// The meadow's last blades, which stand up before the land behind them: one in each column of dots, in tufts. PROVISIONAL (by eye): up to seven dots high.
float ash_hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

// What of the meadow hides the land at `px` in the flat game's `picture` (whose corner is at `corner`): its alpha is 0 where nothing does. Where the meadow is cut out
// of the picture (VillageFloor), `cut` is true: the painting beneath it is to be seen.
vec4 ash_blade(sampler2D picture, vec2 corner, vec2 px, out bool cut) {
	float column = floor(by_look(px).x * 4.0);
	float tuft = ash_hash(floor(column / 6.0) + 31.0);
	float high = 3.6 * tuft * (0.35 + 0.65 * ash_hash(column));    // px of the ground: two dots each
	vec2 down = vec2(-look_turn.y, look_turn.x);
	ivec2 most = textureSize(picture, 0) - 1;
	vec4 root = texelFetch(picture, clamp(ivec2(floor(px + down * high - corner)), ivec2(0), most), 0);
	cut = root.a == 0.0;
	if (cut || root.a < 0.999 || root.g < 0.7 * root.r || root.b > 0.75 * root.g) {
		return vec4(0.0);    // the land goes on, or a field or a floor lies there
	}
	vec4 c = texelFetch(picture, clamp(ivec2(floor(px + down * (high + 2.0) - corner)), ivec2(0), most), 0);
	c = c.a < 0.999 || c.b > 0.75 * c.g ? root : c;
	return vec4(c.rgb * mix(0.8, 1.25, ash_hash(column + 7.0)), 1.0);
}
