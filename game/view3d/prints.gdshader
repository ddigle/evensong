shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_disabled, cull_disabled;
#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
#include "warned.gdshaderinc"
// Prints3D: a rare creature's print in the ground, on a cloth that follows it (BurningGround3D.cloth), in the picture's own dots. The picture (fine-plants,
// prints.py) has four dots to a px of the ground: red how deep the ground is pressed, green the rim it was pushed up to, blue what glimmers round it, and when.
uniform sampler2D picture : filter_nearest, repeat_disable;
uniform vec3 hues[3] : source_color;    // TracksView.SHIMMER, by column
uniform float cell = 44.0;    // Prints3D.CELL
instance uniform vec4 own;    // which way it points on the map, its column, how plain it is (0 .. 1)
instance uniform vec2 spot;    // where on the map it is (px)
// PROVISIONAL (by eye), all of these.
const vec3 EARTH = vec3(0.030, 0.021, 0.019);
const vec3 RAISED = vec3(0.62, 0.55, 0.36);
const vec2 DEEP = vec2(0.66, 0.96);    // where it is pressed least and most
const float HIGH = 0.9;
const float SHINES = 0.42;    // of the kind's own light on that rim: by it the trail is followed from print to print
const float GLIMMER = 0.9;
varying vec2 map;

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(w.xyz);
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec4 v = VIEW_MATRIX * w;    // drawn as if it lay a little nearer, as foot_shade.gdshader does
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.12, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

// What the picture has `seen` px from the map's corner, as the camera has it (by_look).
vec3 there(vec2 seen) {
	vec2 off = mat2(look_turn, vec2(-look_turn.y, look_turn.x)) * seen - spot;
	vec2 at = vec2(dot(off, vec2(-own.y, own.x)), -dot(off, own.xy)) * 4.0 + cell * 0.5;
	if (min(at.x, at.y) < 0.0 || max(at.x, at.y) >= cell) {
		return vec3(0.0);
	}
	return texelFetch(picture, ivec2(floor(at)) + ivec2(int(own.z) * int(cell), 0), 0).rgb;
}

void fragment() {
	vec2 dot_ = floor(by_look(map) * vec2(4.0, 2.0));
	vec3 c = there((dot_ + 0.5) / vec2(4.0, 2.0));
	if (c.r + c.g + c.b < 0.01) {    // a dot is two of the picture's deep: a line of one is not to fall between two dots
		c = there((dot_ + vec2(0.5, 0.05)) / vec2(4.0, 2.0));
	}
	float much = 0.0;
	ALBEDO = EARTH;
	if (c.r > 0.0) {
		much = mix(DEEP.x, DEEP.y, clamp((c.r - 0.43) / 0.57, 0.0, 1.0));
	} else if (c.g > 0.0) {
		ALBEDO = RAISED * under_clouds(map);
		EMISSION = RAISED * zone_light(map) + hues[int(own.z)] * SHINES;
		much = HIGH;
	} else if (c.b > 0.0) {
		float on = max(sin(TIME * 1.7 + c.b * 40.0), 0.0);
		ALBEDO = vec3(0.0);
		EMISSION = hues[int(own.z)] * (0.55 + 0.6 * on);
		much = GLIMMER * (0.25 + 0.75 * on);
	}
	ALPHA = much * own.w * (1.0 - warned(map));
}
