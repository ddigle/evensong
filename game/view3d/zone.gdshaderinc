// The altar's light = the safe zone (SafeZone.is_in_safe_zone): a disc in the game's flat px, so its edge is where the rule's is.
global uniform vec4 zone;       // middle x, y and radius in world px, strength

vec2 flat_px(vec3 at) {
	return vec2(at.x * 16.0, at.z * 16.0 * 0.62);
}

vec3 zone_light(vec2 px) {
	float d = distance(px, zone.xy);
	return vec3(1.0, 0.86, 0.62) * zone.w * step(d, zone.z) * mix(1.0, 0.72, d / max(zone.z, 1.0));
}
