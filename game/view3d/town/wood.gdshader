shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

// Trunks and conifers of ev_trees in one material. UV2.x = 0 brown bark, 1 birch, 2 needles, 3 cherry bark; UV2.y = how bright. COLOR.r crease (x .8), g the crown's shade.
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D birch : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D needles : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 leaf_sun = vec3(1.0);
uniform vec3 fill = vec3(0.0);
uniform vec3 moon = vec3(0.0);
uniform float night = 0.0;
uniform vec2 crisp = vec2(21.0, 1.15);    // as in leaf.gdshader
uniform float hushed = 1.0;    // night: the shade's own light sinks
const float RIM_TONE = 2.0;    // PROVISIONAL (by eye): these pictures are dark ones (window.gdshaderinc's rim_at)
varying flat float kind;
varying vec3 real_n;
#include "cam.gdshaderinc"
varying flat float gone_k;
varying flat vec2 foot_;    // the middle of its crown: of most trees the trunk stands within 0.15 of it
varying float goes_;    // how much of the tree is gone before this is (from_top)
#include "far.gdshaderinc"
#include "res://view3d/window.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
float crown_gone(vec3 heart) {
	vec2 to = by_look(heart.xz - FEET.xz);
	return smoothstep(-2.2, -1.8, to.y - PLAY_EDGE.x - PLAY_EDGE.y * (heart.y - FEET.y)) * (1.0 - smoothstep(5.0, 6.0, abs(to.x)));
}
void vertex() {
	gone_k = wood_gone(CUSTOM0.z);
	kind = UV2.x;
	foot_ = CUSTOM0.xz;
	goes_ = from_top(VERTEX.y - CUSTOM0.y, kind > 1.5 && kind < 2.5 ? 2.0 * (CUSTOM0.y - CUSTOM0.w) : CROWN_HIGH);    // a conifer is a crown from its foot up
	if (UV2.x > 1.5 && UV2.x < 2.5) {
		VERTEX.x += pow(max(VERTEX.y, 0.0) / 5.0, 1.5) * 0.04 * (sin(town_clock * 2.244 - VERTEX.x * 0.36) + 2.5 * windy() * bent(foot_, TIME));
	}
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		float near = max(crisp.x + (VIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0)).z, 0.0);    // soft start: a crown only a little too near hardly moves, so it keeps its order against its neighbours
		float back = min(near * near / (near + 1.2) * crisp.y, max(VERTEX.y - CUSTOM0.w - 1.0, 0.0) * 1.08);
		gone_k = max(gone_k, dot(INV_VIEW_MATRIX[2].xyz, LOOK_FROM) > 0.995 ? crown_gone(CUSTOM0.xyz) : 0.0);
		VERTEX = gone_k > 0.99 ? CAMERA_POSITION_WORLD : CAMERA_POSITION_WORLD + (VERTEX - CAMERA_POSITION_WORLD) * (1.0 - back / (VIEW_MATRIX * vec4(VERTEX, 1.0)).z);
	}
}
void fragment() {
	vec3 at_ = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool leaf = kind > 1.5 && kind < 2.5;
	float seen_ = IN_SHADOW_PASS ? 0.0 : leaf ? crown_at(at_, NO_TRUNK, CAMERA_POSITION_WORLD, hero) : trunk_at(at_, foot_, 0.15, CAMERA_POSITION_WORLD, hero);    // the player behind it shows
	float tone_ = 0.0;
	if (look_dots > 1.5) {
		if (gone_k > 0.0 && sunk_to(gone_k, goes_ + (leaf ? 0.16 * (bays(at_, WANDER.y) - 0.5) : 0.0))) discard;
		if (seen_ > 0.0) {
			vec4 own_ = leaf ? textureLod(needles, UV, 0.0) : kind > 0.5 && kind < 1.5 ? textureLod(birch, UV, 0.0) : textureLod(bark, UV, 0.0);
			tone_ = RIM_TONE * own_.g;
		}
		if (opens(seen_, tone_, at_)) discard;
	} else if (far_open(max(gone_k, seen_), FRAGCOORD.xy)) {
		discard;
	}
	real_n = NORMAL;
	vec3 nw = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec4 n = texture(needles, UV);
	ALPHA = leaf ? n.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float crease = COLOR.r / 0.8;
	if (leaf) {
		float left = smoothstep(-0.55, 0.45, dot(nw, normalize(vec3(-0.8, 0.45, 0.35))));    // painted: the side away from the light is blue and dark
		vec3 c = n.rgb * mix(vec3(0.42, 0.62, 0.86), vec3(1.25, 1.18, 0.9), left) * crease * UV2.y;
		c = mix(c, n.rgb * mix(vec3(0.07, 0.18, 0.38), vec3(0.40, 0.62, 0.62), left * left) * crease * UV2.y, night);    // by night dark teal like the leaves beside them, needle by needle, the moon on the left boughs
		ALBEDO = c;
		AO = 0.85;
		EMISSION = c * fill * vec3(0.3, 0.7, 0.5) + c * moon * 1.6 + c * night * 0.55;
	} else {
		vec3 c = (kind > 0.5 && kind < 1.5 ? texture(birch, UV).rgb : texture(bark, UV).rgb * (kind > 2.5 ? vec3(1.30, 0.94, 0.90) : vec3(0.95, 0.88, 0.86))) * UV2.y;
		float turn = dot(nw, normalize(vec3(sign(town_sun.x) * 0.9, 0.25, 0.25)));
		c *= mix(vec3(0.43, 0.48, 0.59), vec3(1.0), smoothstep(-0.25, 0.5, turn)) * mix(1.0, 1.8, smoothstep(0.1, 0.8, turn));
		bool pale = kind > 0.5 && kind < 1.5;
		ALBEDO = c * mix(0.4, 1.4, min(pale ? max(crease, 0.55) : crease, 1.0)) * mix(vec3(0.40, 0.46, 0.62), vec3(1.0), smoothstep(0.5, 0.88, pale ? max(COLOR.g, 0.80) : COLOR.g));
		ALBEDO *= mix(pale ? vec3(0.45) : vec3(0.62, 0.60, 0.62), vec3(1.0), smoothstep(0.05, 0.48, COLOR.g));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nw * vec3(1.0, 0.25, 1.0)), 0.0)).xyz);
		AO = COLOR.g;
		float side = smoothstep(-0.3, 0.9, dot(nw, town_sun));
		EMISSION = ALBEDO * (fill * vec3(1.5, 0.75, 0.45) * (0.5 + 5.0 * side) * 0.7 + vec3(0.11, 0.12, 0.15) * hushed) * COLOR.g;
	}
	AO_LIGHT_AFFECT = 0.0;
	{ float y_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y; EMISSION += ALBEDO * AO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
	float cut = by_cut(seen_, tone_, at_);
	ALBEDO *= cut;
	EMISSION *= cut;
}
void light() {
	bool leaf = kind > 1.5 && kind < 2.5;
	float d = dot(real_n, LIGHT);
	DIFFUSE_LIGHT += (d + 1.0) * 0.25 * smoothstep(-0.2, 0.2, d) * (leaf && LIGHT_IS_DIRECTIONAL ? max(ATTENUATION, 0.45) : ATTENUATION) * LIGHT_COLOR * (leaf ? leaf_sun : vec3(1.0)) / PI * (leaf ? 1.25 : 1.0);
	vec3 all = DIFFUSE_LIGHT * ALBEDO;
	float top = max(all.r, max(all.g, all.b));
	DIFFUSE_LIGHT *= top > 0.45 ? (0.45 + 0.25 * (1.0 - exp(-(top - 0.45) / 0.25))) / top : 1.0;
}
