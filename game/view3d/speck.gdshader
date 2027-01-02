shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, depth_draw_never;
#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
#include "gale.gdshaderinc"
// View3D._specks through a camera whose picture is of whole dots (MapCam.dotted): each a small picture of its own, dot for dot, where a plain square was four times
// as coarse as whoever it flies past. ShotArt's "bits": a cell to each of 8 pictures, a row for what it is; they say how light a dot is, the colour is the speck's.
const int CELL = 15;
const float PLAIN = 200.0 / 255.0;    // as light as its colour
uniform sampler2D bits : filter_nearest, repeat_disable;
uniform int row = 0;
uniform int rows = 1;    // some are of the next one
uniform float turns = 0.0;    // so many pictures a second, over and over; 0: once in its life
uniform float glows = 1.0;    // 0: by the light that falls on it, as a leaf
uniform float much = 1.0;    // of its colour (CastFx.crowded)
uniform float flocks = 0.0;    // 1: a front of the wind brings them, between two there are few
uniform vec3 other = vec3(1.0);    // times this is the colour of some of them
instance uniform vec3 tint = vec3(1.0);    // of all of one throw (Debris3D._tint)
varying flat vec2 middle;
varying flat ivec2 cell;
varying flat vec3 hue;
varying flat vec2 stands;

void vertex() {
	float odd = fract(float(INSTANCE_ID) * 0.61803);
	int shown = turns > 0.0 ? int(mod(TIME * turns * (0.8 + 0.4 * odd) + odd * 8.0, 8.0)) : clamp(int(INSTANCE_CUSTOM.y * 8.0), 0, 7);
	cell = ivec2(shown, row + int(odd * 5.0) % rows);
	hue = COLOR.rgb * tint * mix(vec3(1.0), other, fract(odd * 7.0));
	stands = flat_px(MODEL_MATRIX[3].xyz);
	if (flocks > 0.5) {
		float least = fract(odd * 11.0) * 0.9;
		COLOR.a *= smoothstep(least, least + 0.1, front_at(MODEL_MATRIX[3].xz, TIME));
	}
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
	POSITION = vec4((middle + (UV - 0.5) * float(CELL) + 0.5) / VIEWPORT_SIZE * 2.0 - 1.0, m.z / m.w, 1.0);
}

void fragment() {
	ivec2 d = ivec2(floor(FRAGCOORD.xy) - middle) + CELL / 2;
	if (min(d.x, d.y) < 0 || max(d.x, d.y) >= CELL) {
		discard;
	}
	vec4 c = texelFetch(bits, cell * CELL + d, 0);
	if (c.a < 0.5) {
		discard;
	}
	vec3 lit = hue * much * pow(c.r / PLAIN, 2.2);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.66 * -look_turn.y, 0.75, 0.66 * look_turn.x, 0.0)).xyz);    // as card.gdshader's
	ALBEDO = lit * (1.0 - glows) * under_clouds(stands);
	EMISSION = lit * mix(zone_light(stands), vec3(1.0), glows);
	ALPHA = COLOR.a;
}
