// The altar's light = the safe zone (SafeZone.is_in_safe_zone): a disc in the game's flat px, so its edge is where the rule's is.
global uniform vec4 zone;       // middle x, y and radius in world px, strength

global uniform sampler2D cloud_noise : filter_linear, repeat_enable;
global uniform float clouds;    // how much of the light the clouds' shade takes (none at night and below ground)

global uniform float ground_depth;    // Ground3D.A, the depth of the map that is drawn
global uniform vec2 flat_origin;    // the world px that lies in the middle of the 3D world (View3D.middle; (0, 0) but for the river village)

vec2 flat_px(vec3 at) {
	return vec2(at.x * 16.0, at.z * 16.0 * ground_depth) + flat_origin;
}

global uniform vec3 leaf_tint;    // what the grass and the leaves of the open land are multiplied by: (1, 1, 1) but round the river village (Town3D.LEAF)

// `c` as it is drawn, if it is a green.
vec3 leafy(vec3 c) {
	return c * mix(vec3(1.0), leaf_tint, smoothstep(0.3, 0.6, 1.0 - c.b / max(c.g, 0.001)) * smoothstep(1.8, 1.4, c.r / max(c.g, 0.001)));
}

const float bayer[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

vec3 zone_light(vec2 px) {
	float d = distance(px, zone.xy);
	return vec3(1.0, 0.86, 0.62) * zone.w * step(d, zone.z) * mix(1.0, 0.72, d / max(zone.z, 1.0));
}

// zone_light() at world px `px`, thinning out dot by dot over the last px of the disc (Config.SAFE_EDGE_BAND_PX); `cell`: the px of the picture it falls on.
vec3 zone_dots(vec2 px, vec2 cell) {
	ivec2 b = ivec2(cell) % 4;
	float band = clamp((zone.z - distance(px, zone.xy)) / 16.0, 0.0, 1.0);
	return zone_light(px) * step((bayer[abs(b.y) * 4 + abs(b.x)] + 0.5) / 16.0, band);
}

// The same on what stands, where the picture is of whole dots: a px of its sheet is a brick four dots wide there, and a workbench on the edge looked laid of them. It
// goes out in steps instead.
vec3 zone_steps(vec2 px) {
	return zone_light(px) * floor(clamp((zone.z - distance(px, zone.xy)) / 16.0, 0.0, 1.0) * 6.0 + 0.5) / 6.0;
}

// The clouds that drift over by day: what is left of the light at world px `px`. PROVISIONAL (by eye): how wide (760 px a turn of the noise) and how fast (whole turns in the
// 3600 s after which TIME begins again: no jump).
float under_clouds(vec2 px) {
	return clouds <= 0.0 ? 1.0 : 1.0 - clouds * smoothstep(0.52, 0.64, textureLod(cloud_noise, px / 760.0 + TIME * vec2(50.0, 18.0) / 3600.0, 0.0).r);
}
