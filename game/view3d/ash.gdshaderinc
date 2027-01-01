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
