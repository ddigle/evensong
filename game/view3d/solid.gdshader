shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "veins.gdshaderinc"
#include "solid.gdshaderinc"
#include "bark.gdshaderinc"
// Solids: pixel textures kept crisp at any size, wind, shining panes, and a hole where the player stands behind.
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform float fine = 1.0;    // so many px of it each way are one of the flat game's (Solids3D.wear)
uniform float reddest = 2.0;    // red over green up to which a colour of it may be a leaf's: an old tree's olive, or none but true greens where gold and straw lie beside them
global uniform float wet;
global uniform float shine;    // how bright windows and flames are
instance uniform vec3 tint = vec3(1.0);    // over 1: a hit's flash
instance uniform float risen = 1.0;    // a felled tree on its way out: how much of it is there
instance uniform float veins = 0.0;    // 1: its violet parts are the second dungeon's corruption, which lives

instance uniform vec3 glass = vec3(0.0);    // a crystal's colour in the lamp's pane (CrystalLight; linear); none: its own
instance uniform vec3 core = vec3(1.0);     // and in the hottest of it

// What shines in its own colour, or in the crystal's: as bright, and as pale.
vec3 pane(vec3 c) {
	float most = max(c.r, max(c.g, c.b));
	float hue = clamp((most - min(c.r, min(c.g, c.b))) / max(most, 0.001), 0.0, 1.0);
	return glass == vec3(0.0) ? c : most * mix(core, glass, hue);
}

const float TRUE_HUE = 0.55;    // PROVISIONAL (by eye): 0 cuts each channel off by itself, 1 keeps the hue as it is drawn

// What is brighter than the screen can show, which cuts it off channel by channel: a warm yellow turned to lemon, a blue to white. Between that and its own
// hue; its strongest channel stays, for the bloom.
vec3 hot(vec3 c) {
	float most = max(c.r, max(c.g, c.b));
	return most <= 1.0 ? c : mix(mix(min(c, 1.0), c / most, TRUE_HUE), c, step(most - 0.001, c));
}

varying vec3 own_at;    // where it is in the model (units)

void vertex() {
	if (CUSTOM0.w > 0.5) {    // the leaves of a tree that goes over (Felled): told from their clump's middle, as the picture shows them
		float leans = 1.0 - smoothstep(0.6, 1.0, normalize(MODEL_MATRIX[1].xyz).y);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (mat3(MAIN_CAM_INV_VIEW_MATRIX) * CUSTOM0.xyz) * (CUSTOM0.w > 1.5 ? leans : 1.0);
	}
	own_at = VERTEX;
	VERTEX.x += sway(VERTEX, MODEL_MATRIX[3].xyz, UV2.x, TIME);
}

void fragment() {
	vec4 c = crisp(atlas, UV);
	c.rgb = UV2.y > 0.0 || c.r > reddest * c.g ? c.rgb : leafy(c.rgb);    // a lamp's yellow pane is no leaf
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (look_dots > 1.5 && tree_tall != 0.0 && UV2.y <= 0.0) {    // a crown's leaves are marked by it: one in autumn is as brown as bark
		c.rgb = wood_of(c.rgb, own_at, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * mat3(MODEL_MATRIX));
	}
	float lamp = clamp(UV2.y * smoothstep(0.35, 1.0, shine), 0.0, 1.0);    // a lit pane takes less of the light round it: its own, right before it, would double it
	ALBEDO = c.rgb * (1.0 - 0.16 * wet) * COLOR.r * tint * under_clouds(flat_px(w)) * (1.0 - 0.6 * lamp);
	EMISSION = c.rgb * (max(tint - 1.0, 0.0) + (look_dots > 1.5 ? zone_steps(flat_px(w)) : zone_dots(flat_px(w), floor(UV * vec2(textureSize(atlas, 0)) / fine))) * COLOR.r) + hot(pane(c.rgb) * UV2.y * shine);
	if (veins > 0.5) {
		vec2 px = floor(flat_px(w) + vec2(0.0, w.y * 32.0));    // up along the pillar
		EMISSION += vein_light(px, TIME) * vein_of(c.rgb) * 0.22;
	}
	float open_by = open_at(w, own_at, CAMERA_POSITION_WORLD);
	float cut = cut_of(open_by, w, own_at, c.rgb);
	ALBEDO *= cut;
	EMISSION *= cut;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float grain = grain_at(FRAGCOORD.xy);
	if (grain > risen) {
		discard;
	}
	if (!IN_SHADOW_PASS && (gives_way(grain, own_at, w) || holed(open_by, w, grain, c.rgb))) {
		discard;
	}
}
