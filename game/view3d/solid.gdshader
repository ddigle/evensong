shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "veins.gdshaderinc"
#include "solid.gdshaderinc"
// Solids: pixel textures kept crisp at any size, wind, shining panes, and a hole where the player stands behind.
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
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

void vertex() {
	VERTEX.x += sway(VERTEX, MODEL_MATRIX[3].xyz, UV2.x, TIME);
}

void fragment() {
	vec4 c = crisp(atlas, UV);
	c.rgb = leafy(c.rgb);
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ALBEDO = c.rgb * (1.0 - 0.16 * wet) * COLOR.r * tint * under_clouds(flat_px(w));
	EMISSION = c.rgb * (max(tint - 1.0, 0.0) + zone_dots(flat_px(w), floor(UV * vec2(textureSize(atlas, 0)))) * COLOR.r) + pane(c.rgb) * UV2.y * shine;
	if (veins > 0.5) {
		vec2 px = floor(flat_px(w) + vec2(0.0, w.y * 32.0));    // up along the pillar
		EMISSION += vein_light(px, TIME) * vein_of(c.rgb) * 0.22;
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float grain = grain_at(FRAGCOORD.xy);
	if (grain > risen) {
		discard;
	}
	if (!IN_SHADOW_PASS && (grain > thin || holed(w, CAMERA_POSITION_WORLD, grain))) {
		discard;
	}
}
