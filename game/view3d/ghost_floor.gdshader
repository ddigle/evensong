shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What lies flat of it, a tile each (Ghost3D): a floor piece as ash.gdshaderinc would lay it there, or the red of a tile that is in the way.
#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
#include "warned.gdshaderinc"
uniform sampler2D slabs : source_color, filter_nearest, repeat_disable;
uniform float piece = 0.0;    // 1: a floor piece, else only the red
uniform float refused = 0.0;
uniform float gain = 1.0;    // ghost_seen.gdshader's
instance uniform vec2 corner = vec2(0.0);    // its tile's (world px)
const ivec2 SLABS_AT = ivec2(0, 704);    // ash.gdshaderinc's
const vec3 RED = vec3(0.62, 0.07, 0.05);    // ghost_seen.gdshader's
varying vec2 map;

void vertex() {
	vec4 at = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(at.xyz);
	at = VIEW_MATRIX * at;    // drawn as if it lay a little nearer, as aim_mark.gdshaderinc has it
	vec4 p = PROJECTION_MATRIX * at;
	vec4 q = PROJECTION_MATRIX * vec4(at.xy, at.z + 0.26, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec2 seen = (floor(by_look(map) * vec2(4.0, 2.0)) + 0.5) / vec2(4.0, 2.0);
	vec2 on = seen.x * look_turn + seen.y * vec2(-look_turn.y, look_turn.x) - corner;
	vec3 c = texelFetch(slabs, SLABS_AT + clamp(ivec2(on * 4.0), ivec2(0), ivec2(63)), 0).rgb;
	ALBEDO = gain * mix(c, RED * (piece > 0.5 ? 0.35 + 2.0 * dot(c, vec3(0.3, 0.59, 0.11)) : 1.0), refused);
	ALPHA = (piece > 0.5 ? 0.75 : 0.45) * (1.0 - warned(map));    // PROVISIONAL (by eye)
}
