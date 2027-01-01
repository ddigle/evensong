shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, specular_disabled, diffuse_lambert_wrap;
#include "res://view3d/zone.gdshaderinc"
#include "res://view3d/signed.gdshaderinc"
#include "res://view3d/veins.gdshaderinc"
#include "res://view3d/ash.gdshaderinc"
uniform sampler2D bars : filter_linear, repeat_disable, hint_default_white;    // Puddles.bars
uniform vec4 bars_at = vec4(0.0, 0.0, 1.0, 1.0);    // world px: its corner and its size
// How much less water stands at `px` than its noise would have: none where the map bars it, with round corners; a little more inside the village, or its small lawns had none.
// PROVISIONAL (by eye).
float barred(vec2 px) {
	vec3 b = textureLod(bars, (px - bars_at.xy) / bars_at.zw, 0.0).rgb;
	return max(b.r - 0.35, 0.0) + 0.45 * b.g - 0.1 * b.b;
}
#define BARRED barred
#define NIGHT_BODY 0.24
#include "res://view3d/puddle.gdshaderinc"
uniform float rain = 0.0;    // as ground.gdshader's
uniform float moon = 0.0;
// The engine's haze (Town3D.depth_into: its colour and its energy; where it begins and ends, its curve and its density), which it lays whole on whatever is drawn: this
// film, all but clear where the rain has only soaked the land, was a grey sheet that ended in straight lines at the village's edge.
uniform vec4 haze_of : source_color = vec4(0.0);
uniform vec4 haze_at = vec4(0.0, 1.0, 1.0, 0.0);
// What the game draws lying on the river village's land (Flat3D's picture, from which VillageFloor has cut the grass): tilled and watered soil, ash, blood, drops' shades,
// and over it, without light, its signs (as ground.gdshader has them); and what the rain and the edge of the altar's safe zone do to the land. The land itself is drawn under it. UV is in world px.
uniform sampler2D flat_view : filter_linear, repeat_disable;
uniform vec2 rim_lies;    // how high the feet are at the lower and the upper water's rim (VillageLand): no zone's edge is drawn there, on the waves it is only noise
varying float high;
global uniform float shine;
const float RAIN_SHADE = 0.24;    // how much darker the wet land is. PROVISIONAL (by eye)
const float EDGE = 2.4;    // of zone_light(), on the land the altar's safe zone ends on: its own painting is lit by the town's lamps, so only the last EDGE_PX show the rule's edge. PROVISIONAL (by eye)
const float EDGE_PX = 40.0;
uniform float veins = 0.0;    // as ground.gdshader's
uniform float nearer = 0.12;    // in depth only: it lies on every stone of the paving, and no blade of grass under it shows through (units)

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

void vertex() {
	high = VERTEX.y;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + nearer, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	vec2 seam = floor(UV + 0.5);
	vec2 px = seam + clamp((UV - seam) / max(fwidth(UV), vec2(1e-5)), -0.5, 0.5);
	vec2 q = (px - flat_at) / flat_size;
	vec2 in_view = step(vec2(0.0), q) * step(q, vec2(1.0));
	float drawn = in_view.x * in_view.y;
	vec4 v = (signs_fine ? finer(flat_view, UV - flat_at, ivec4(ivec2(0), textureSize(flat_view, 0))) : textureLod(flat_view, q, 0.0)) * drawn;    // a pool's rim has teeth too
	float ash = ash_left(v);
	bool cut = false;
	vec4 blade = ash > 0.0 ? ash_blade(flat_view, flat_at, UV, 1.0, cut) : vec4(0.0);
	if (cut || blade.a > 0.0) {
		ash = 0.0;
		v = blade;
	} else if (ash > 0.0) {
		v = vec4(ash_under(v.rgb, ash, UV), 1.0);
	}
	vec3 c = v.rgb / max(v.a, 0.01);    // over nothing each drawing left its colour times its alpha
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)) * (1.0 - 0.3 * wet);
	float dark = 0.0;
	vec4 s = sign_at(UV, dark);
	float there = max(v.a, dark);
	float left = 1.0 - s.a;
	vec2 cell = floor(UV);
	vec3 ends = zone_crumbs(cell);
	vec3 rim = ends * smoothstep(zone.z - EDGE_PX, zone.z, distance(cell + 0.5, zone.xy)) * EDGE * vec3(0.10, 0.09, 0.05);
	rim *= step(0.02, min(abs(high - rim_lies.x), abs(high - rim_lies.y)));
	vec4 water = vec4(0.0, 0.0, 0.0, 1.0);
	if (wet > 0.0 && look_dots > 1.5 && there < 0.5) {
		water = puddle(UV, rain, moon);
	}
	float soaks = (1.0 - (1.0 - RAIN_SHADE * wet) * water.a) * (1.0 - there);
	if (max(max(there, s.a), max(soaks, rim.r)) < 0.004) {
		discard;
	}
	vec3 glows = vec3(shine * (1.0 - smoothstep(0.01, 0.04, abs(v.a - 0.9))));    // glow_mark.gdshader's
	if (ash > 0.0) {
		glows += vein_light(floor(UV * 4.0) * 0.25, TIME) * vein_of(c) * veins / max(dot(c, vec3(0.4)), 0.05);
	}
	ALBEDO = (c * v.a * (1.0 - dark) + water.rgb * (1.0 - there)) * left;
	EMISSION = ALBEDO * (ends + glows) + s.rgb + rim * (1.0 - there);
	ALPHA = 1.0 - (1.0 - there) * left * (1.0 - soaks);
	FOG = vec4(haze_of.rgb * haze_of.a * (look_dots > 1.5 ? ALPHA : 1.0), pow(smoothstep(haze_at.x, haze_at.y, length(VERTEX)), haze_at.z) * haze_at.w);
}
