shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Smoke of all chimneys: eleven soft clouds of dots a chimney that rise three units, widen, bend with the wind and thin out. VERTEX = foot of the house under the mouth, UV2.x = height of the mouth, COLOR = phase, luck, 1 = the forge (darker, thicker).
#include "cam.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
uniform vec3 tint = vec3(0.6);
uniform float much = 0.45;
varying float age;
varying float luck;
varying float soot;
varying float wide;
varying float fore;    // 1 = this chimney stands far before the figure: its smoke would only be a grey veil over the place the player stands in
#include "veil.gdshaderinc"
void vertex() {
	age = fract(COLOR.r + town_clock * 0.085);
	luck = COLOR.g;
	soot = COLOR.b;
	vec3 c = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fore = smoothstep(6.0, 8.5, dot(LOOK_FROM, c + vec3(0.0, UV2.x, 0.0) - FEET));
	vec2 veil_q = house_veil(MODEL_MATRIX, VERTEX); fore = max(fore, house_gone(c + vec3(0.0, UV2.x, 0.0), CAMERA_POSITION_WORLD, veil_q.x, veil_q.y));
	c.y += UV2.x + age * (2.5 + 0.4 * luck);
	c.x += (0.25 + 0.75 * age) * (0.75 + 0.25 * luck) * age + 0.30 * sin(town_clock * 0.5 + age * 6.0) * age + 0.16 * (luck - 0.5);
	c.xy += windy() * gale * age * vec2(1.3 + 0.5 * front_at(c.xz, TIME), -0.5);    // PROVISIONAL (by eye)
	wide = mix(0.30, 1.20, pow(age, 0.7)) * (0.8 + 0.4 * luck) * (1.0 + 0.2 * soot);
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0) * 0.5 * wide;
	vec3 w = c + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float k = max(9.0, wide * 30.0);
	vec2 n = floor(UV * k + 0.001) / k * 2.0 - 1.0 + 1.0 / k;
	float a = atan(n.y, n.x);
	float r = length(n) * (1.0 + 0.16 * sin(a * 3.0 + luck * 20.0) + 0.10 * sin(a * 5.0 - luck * 31.0 + town_clock * 0.4));
	float f = r < 0.36 ? 1.0 : r < 0.58 ? 0.72 : r < 0.78 ? 0.40 : r < 0.96 ? 0.16 : 0.0;
	ALBEDO = tint * (0.80 + 0.28 * step(0.1, -n.y - n.x * 0.5)) * mix(1.0, 0.72, soot);
	ALPHA = f * much * smoothstep(0.0, 0.07, age) * pow(1.0 - age, mix(1.5, 4.0, fore)) * (1.0 - fore);
}
