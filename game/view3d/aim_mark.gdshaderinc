#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
uniform sampler2D drawn : filter_nearest, repeat_disable;    // AimMark3D's channels: line, its rim, bright, its edge
uniform vec3 line : source_color = vec3(1.0);
uniform vec3 bright : source_color = vec3(1.0);
uniform vec3 edge : source_color = vec3(0.0);
uniform float strength = 0.6;    // the line's
uniform float rim = 0.0;
uniform float whole = 1.0;
uniform float lines = 1.0;    // BEHIND: whether the line is seen there too
varying flat vec2 middle;
varying vec2 map;    // the world px it lies on

void vertex() {
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
	// drawn as if it lay a little nearer, as deep/warn.gdshaderinc does: over what is low, never over a person
	vec4 at = MODEL_MATRIX * vec4(VERTEX, 1.0);
	map = flat_px(at.xyz);
	at = VIEW_MATRIX * at;
	vec4 p = PROJECTION_MATRIX * at;
	vec4 q = PROJECTION_MATRIX * vec4(at.xy, at.z + 0.26, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	ivec2 size = textureSize(drawn, 0);
	ivec2 d = ivec2(floor(FRAGCOORD.xy) - middle) + size / 2;
	if (d.x < 0 || d.y < 0 || d.x >= size.x || d.y >= size.y) {
		discard;
	}
	vec4 on = texelFetch(drawn, d, 0);
#ifdef BEHIND
	on.rg *= vec2(lines, 0.0);
#endif
	float a = max(max(on.r * strength, on.g * rim * 0.9), max(on.b, on.a * 0.85)) * whole * (1.0 - warned(map));
	if (a < 0.01) {
		discard;
	}
	ALBEDO = on.b > 0.5 ? bright : on.r > 0.5 ? line : edge;
	ALPHA = a;
}
