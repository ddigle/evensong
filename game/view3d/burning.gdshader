shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "solid.gdshaderinc"
#include "bark.gdshaderinc"
// A tree the fire dust burns down (Solids3D): it goes black and is eaten from the crown down, the edge aglow. For that while instead of solid.gdshader.
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform float top = 1.0;    // its height
uniform float gone = 0.0;    // 0: whole, 1: nothing left
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void vertex() {
	at = VERTEX;
	VERTEX.x += sway(VERTEX, MODEL_MATRIX[3].xyz, UV2.x, TIME);
}

void fragment() {
	vec4 c = crisp(atlas, UV);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (look_dots > 1.5 && UV2.y <= 0.0) {
		c.rgb = wood_of(c.rgb, at, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * mat3(MODEL_MATRIX));
	}
	float left = mix(1.25, -0.2, gone) - at.y / top + (hash(floor(at * 8.0)) - 0.5) * 0.34;
	if (left < 0.0) {
		discard;
	}
	float grain = grain_at(FRAGCOORD.xy);
	if (!IN_SHADOW_PASS && (gives_way(grain, at, w) || holed(open_at(w, at, CAMERA_POSITION_WORLD), w, grain, c.rgb))) {
		discard;
	}
	float black = clamp(gone * 4.0, 0.0, 1.0) * smoothstep(0.85, 0.3, left);
	ALBEDO = mix(c.rgb * COLOR.r * under_clouds(flat_px(w)), vec3(0.018, 0.014, 0.012), black);
	float ember = hash(floor(at * 8.0) + 9.0);
	EMISSION = c.rgb * (look_dots > 1.5 ? zone_steps(flat_px(w)) : zone_dots(flat_px(w), floor(UV * vec2(textureSize(atlas, 0))))) * COLOR.r * (1.0 - black) + step(0.02, gone) * (vec3(1.5, 0.34, 0.04) * step(left, 0.05) + vec3(0.8, 0.13, 0.01) * step(left, 0.2) * step(0.8, ember));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
