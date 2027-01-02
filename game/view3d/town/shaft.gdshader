shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "cam.gdshaderinc"
#include "air.gdshaderinc"
uniform vec3 lamp_tone = vec3(1.0, 0.42, 0.09);
uniform float lamp_air = 0.0;
uniform vec3 beam_tone = vec3(1.0, 0.34, 0.05);
uniform vec3 beam_wet = vec3(0.95, 0.25, 0.14);    // over the river the light in the air is weaker and rose, so that the water keeps its blue-violet
uniform vec3 glow_tone = vec3(1.0, 0.36, 0.10);
// PROVISIONAL (by eye): a lamp's light in the air (Town3D.AIR_LAMP) leaves out what is as deep as the lamp itself, from BEFORE_LAMP to BEHIND_LAMP (units behind the
// light, both from one end to the other). It hid the lamp's own roof, hook and post: at night two panes of glass hung in the air. Whoever stands before it has it as ever.
const vec2 BEFORE_LAMP = vec2(-0.35, -0.15);
const vec2 BEHIND_LAMP = vec2(0.25, 0.65);
float round_lamp(float deep) {
	return max(smoothstep(-1.4, 0.2, deep) * smoothstep(BEFORE_LAMP.y, BEFORE_LAMP.x, deep), smoothstep(BEHIND_LAMP.x, BEHIND_LAMP.y, deep));
}
void vertex() {
	#include "air_vertex.gdshaderinc"
	if (kind > 0.25 && kind < 0.75) { w += 0.22 * vec3(sin(town_clock * (0.25 + 0.3 * seed.x) + seed.y * 40.0), 0.7 * sin(town_clock * (0.2 + 0.25 * seed.y) + seed.x * 40.0), 0.0); }
	at_ = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	POSITION = here > 0.002 ? PROJECTION_MATRIX * vec4(at_, 1.0) : vec4(3.0, 3.0, 3.0, 1.0);
}
void fragment() {
	float a;
	if (kind > 0.15 && kind < 0.25) {    // the warm air between the crowns that the beam comes out of
		float d = length(UV), f = max(1.0 - d * d, 0.0); vec2 q = UV * 1.6 + seed.x * 30.0;
		ALBEDO = glow_tone * glow_add * own * here * f * f * (0.70 + 0.5 * n2(q + town_clock * 0.02)) * open_(SCREEN_UV, INV_PROJECTION_MATRIX, at_.z, -0.6, 1.6);
	} else if (kind > 0.05 && kind < 0.15) {
		vec3 w_ = there(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		ALBEDO = mix(beam_tone, beam_wet, wet21(w_)) * beam_add * here * air21(UV) * open_(SCREEN_UV, INV_PROJECTION_MATRIX, at_.z, -0.1, 0.9);
	} else if (kind < 0.25) {
		a = beam(UV) * much * open_(SCREEN_UV, INV_PROJECTION_MATRIX, at_.z, -0.1, 0.9);
		ALBEDO = tone * a * here;
	} else if (kind > 0.75) {
		float d = length(UV), f = max(1.0 - d, 0.0);
		vec4 p_ = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth, SCREEN_UV, 0.0).r, 1.0);
		float deep = at_.z - p_.z / p_.w;
		ALBEDO = lamp_tone * lamp_air * own * here * (0.30 * f * f + 0.70 * f * f * f * f) * (kind < 0.95 ? round_lamp(deep) : smoothstep(-1.4, 0.2, deep));
	} else {
		float d = length(UV);
		a = (smoothstep(1.0, 0.45, d) + 0.25 * smoothstep(1.0, 0.0, d)) * pow(0.5 + 0.5 * sin(town_clock * (0.7 + seed.x) + seed.y * 70.0), 2.0) * step(0.0, open_(SCREEN_UV, INV_PROJECTION_MATRIX, at_.z, -0.02, 0.02) - 0.5);
		ALBEDO = vec3(1.0, 0.55, 0.19) * a * dust * own * here;
	}
}
