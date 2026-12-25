// The altar's light = the safe zone (SafeZone.is_in_safe_zone): a disc in the game's flat px, so its edge is where the rule's is.
global uniform vec4 zone;       // middle x, y and radius in world px, strength

global uniform sampler2D cloud_noise : filter_linear, repeat_enable;
global uniform float clouds;    // how much of the light the clouds' shade takes (none at night and below ground)

vec2 flat_px(vec3 at) {
	return vec2(at.x * 16.0, at.z * 16.0 * 0.62);
}

vec3 zone_light(vec2 px) {
	float d = distance(px, zone.xy);
	return vec3(1.0, 0.86, 0.62) * zone.w * step(d, zone.z) * mix(1.0, 0.72, d / max(zone.z, 1.0));
}

// The clouds that drift over by day: what is left of the light at world px `px`. PROVISIONAL (by eye): how wide (760 px a turn of the noise) and how fast (whole turns in the
// 3600 s after which TIME begins again: no jump).
float under_clouds(vec2 px) {
	return clouds <= 0.0 ? 1.0 : 1.0 - clouds * smoothstep(0.52, 0.64, textureLod(cloud_noise, px / 760.0 + TIME * vec2(50.0, 18.0) / 3600.0, 0.0).r);
}
