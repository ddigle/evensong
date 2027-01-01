shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "res://view3d/zone.gdshaderinc"
#include "res://view3d/window.gdshaderinc"
// Casts3D: solids of coloured px (swords, rocks, crystals). COLOR.a: half of how much of `glow` that part takes (0 to 2). As in a house or a tree there is a hole in
// what stands before this machine's player: the great cap hid the herbalist and what was aimed at them for a second. The sword's (`slim`) is no larger than the
// player, and the line of its edge (UV2.y 2) goes on through it: with the wide hole in it, hilt and guard gone, it was a broken pillar.
global uniform vec3 hero;
instance uniform vec3 tint = vec3(1.0);
instance uniform float glow = 0.0;
instance uniform float gone = 0.0;     // how much has crumbled to bits of light
instance uniform float grown = 1.0;    // along UV2.x: vines
instance uniform vec3 rim = vec3(0.0);    // not where UV2.y is 1 or more: a broad smooth face took it whole
instance uniform float grain = 0.22;
instance uniform float slim = 0.0;
// With several players' skills in one place (0..1, CastFx.crowd) it takes this much of the lights about it: the flash of somebody's sword burned another's
// shields white.
uniform float crowd = 0.0;
uniform float takes = 0.2;    // PROVISIONAL (by eye)
instance uniform float hot = 0.0;    // but for the instant it comes up (CastFx.lands)
varying vec3 here;
varying vec3 out_way;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5);
}

void vertex() {
	here = VERTEX;
	out_way = NORMAL;
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = hash3(floor(here * 16.0 * look_grains() - out_way * 0.4 + 0.01));
	ivec2 dot_ = ivec2(FRAGCOORD.xy) % 4;
	float hole = slim > 0.5 ? body_at(w, CAMERA_POSITION_WORLD, hero) * step(UV2.y, 1.5) : window_at(w, CAMERA_POSITION_WORLD, hero);
	if (h < gone || UV2.x > grown || (look_dots > 1.5 ? opens(hole, h, w) : hole > (bayer[dot_.y * 4 + dot_.x] + 0.5) / 16.0)) {
		discard;
	}
	vec3 c = COLOR.rgb * tint * (1.0 + grain * (h * 2.0 - 1.0));
	ALBEDO = c * mix(1.0, takes, crowd * (1.0 - hot));
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	EMISSION = c * (glow * COLOR.a * 2.0 + zone_light(flat_px(w)) * 0.6) + rim * step(UV2.y, 0.5) * floor(edge * 4.0 + 0.5) / 4.0;
	EMISSION += rim * 3.0 * (1.0 - smoothstep(0.0, 0.14, h - gone)) * step(0.001, gone);
	float cut = by_cut(hole, h, w);
	ALBEDO *= cut;
	EMISSION *= cut;
}
