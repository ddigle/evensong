shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// What would be put down here (Ghost3D), through a camera of whole dots: itself, half clear, and red where it may not stand. Every other px left out, as ghost.gdshader
// has it, was a net there, in which neither a wall nor a bench was to be made out.
#include "zone.gdshaderinc"
#include "solid.gdshaderinc"
#include "warned.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform float refused = 0.0;
uniform float there = 0.66;    // so much of it is (Ghost3D)
uniform float gain = 1.0;    // and so much brighter than it is drawn: a dungeon's lamps are brighter than white
const float GIVES = 0.7;    // and so much less where a warning lies behind it. PROVISIONAL (by eye)
const vec3 RED = vec3(0.62, 0.07, 0.05);    // linear; PROVISIONAL (by eye): TargetMarker.REFUSED's hue
varying vec3 facing;
varying flat float foot;    // how high it stands

void vertex() {
	facing = NORMAL;
	foot = MODEL_MATRIX[3].y;
}

void fragment() {
	vec4 c = crisp(atlas, UV);
	if (c.a < 0.5) {
		discard;
	}
	float side = 0.72 + 0.28 * max(facing.y, 0.0) + 0.14 * max(facing.z, 0.0);    // ghost.gdshader's
	float grey = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = gain * mix(c.rgb, RED * (0.35 + 2.0 * grey), refused) * COLOR.r * side;
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ALPHA = there * (1.0 - GIVES * warned(ground_behind(w, CAMERA_POSITION_WORLD, foot, flat_origin, ground_depth)));
}
