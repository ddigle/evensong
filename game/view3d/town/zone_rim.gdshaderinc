// Where the altar's safe zone ends on the river village's land (zone.gdshaderinc first): laid.gdshader and zone_rim.gdshader.
uniform vec2 rim_lies;    // how high the feet are at the lower and the upper water's rim (VillageLand): no zone's edge is drawn there, on the waves it is only noise
varying float high;
const float EDGE_PX = 40.0;

float seed(ivec2 c) {
	uint n = uint(c.x) * 1597334677u ^ uint(c.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) & 0xffffu) / 65535.0;
}

// zone_light() at the px `cell`, thinning out over the last 16 px of the disc like zone_dots(), but in ragged crumbs (it looks 2 to 3 px smaller): the regular
// dots were a net over the dark earth beside the altar. PROVISIONAL (12-30): an even fade was liked a little better, but no one could tell where the zone ends.
vec3 zone_crumbs(vec2 cell) {
	vec2 px = cell + 0.5;
	float band = clamp((zone.z - distance(px, zone.xy)) / 16.0, 0.0, 1.0);
	return zone_light(px) * step(0.03 + 0.47 * (seed(ivec2(cell)) + seed(ivec2(floor(cell / vec2(2.0, 3.0))) + 7919)), band);
}

// How much of the edge shows at the px `cell`: all of it at the end, none EDGE_PX inside.
float rim_at(vec2 cell) {
	return smoothstep(zone.z - EDGE_PX, zone.z, distance(cell + 0.5, zone.xy)) * step(0.02, min(abs(high - rim_lies.x), abs(high - rim_lies.y)));
}
