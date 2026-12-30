shader_type spatial;
render_mode blend_mul, depth_draw_never, cull_disabled, specular_disabled, ambient_light_disabled, fog_disabled;
// The dark under a figure's feet (FootShade3D), in whole dots that go with the figure. What the feet keep off the ground is the light of the sky, not the sun's:
// where the sun falls on the ground it is faint, in the shade, by night and below it is whole.
uniform vec3 dark = vec3(0.10, 0.11, 0.24);    // PROVISIONAL (by eye), the town's contact.gdshader's blue
uniform float in_sun = 0.6;    // PROVISIONAL (by eye): how much of it is left there
const vec2 SUN = vec2(0.45, 1.05);    // PROVISIONAL (by eye): the sun's strength (View3D) from which there is less of it, and at which as little as there is: not in the rain
const float DOTS = 32.0;
varying flat vec3 spot;
varying vec2 on;

void vertex() {
	spot = INSTANCE_CUSTOM.xyz;
	on = VERTEX.xz * spot.xy;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + INSTANCE_CUSTOM.w, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	float r = length((floor(on * DOTS) + 0.5) / DOTS / spot.xy);
	float f = floor(clamp(1.75 - 1.75 * r, 0.0, 1.0) * 5.0 + 0.5) / 5.0 * spot.z;
	vec3 off = (vec3(1.0) - dark) * f;
	EMISSION = vec3(1.0) - off;
	ALBEDO = off * (1.0 - in_sun);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(ATTENUATION * smoothstep(SUN.x, SUN.y, max(LIGHT_COLOR.r, LIGHT_COLOR.g) / PI));
	}
}
