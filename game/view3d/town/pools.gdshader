shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Groups the plants by light: one pass over the finished 3D picture. Every point asks the shared field of sun pools (day.png) at its place:
// shade falls blue and deep at the foot of things and leaves the heads alone, a sunlit pool is a little lighter and warmer.
#include "cam.gdshaderinc"
#include "far.gdshaderinc"
#include "told.gdshaderinc"
#ifdef ON_FOLK    // laid once more, only where a card left its mark (Town3D._spare_folk): it gives back of the shade what they keep of the sun in it
global uniform float folk_spared;
const float NEARER = 0.5;    // card.gdshader writes a card so much nearer than it stands (units)
#endif
uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform sampler2D pools : filter_linear, repeat_disable;
uniform vec4 box;    // x0, z0, wide, deep: units
uniform vec3 shade = vec3(0.55, 0.78, 0.92);    // what the deepest shade leaves of the light
uniform vec3 sun = vec3(1.12, 1.08, 0.96);
uniform sampler2D ground : filter_linear, repeat_disable;    // height of the land, 1 = hill
uniform float hill = 1.2;    // units
uniform vec2 tall = vec2(0.10, 0.75);
uniform sampler2D sand : filter_linear, repeat_disable, hint_default_black;
uniform vec3 sand_tone = vec3(1.0);    // lit bare path: under a low sun it is darker than grass, not a coral ribbon
uniform vec3 sand_dark = vec3(1.0);
uniform vec2 slope = vec2(0.0);    // sun x / y, z / y
uniform float crown = 0.0;    // share of a mass's shade on what stands above tall.y
uniform float crown_sun = 0.0;    // and of its sun
uniform vec3 wet = vec3(1.0);    // far water is multiplied by this
uniform vec2 wet_far = vec2(24.0, 34.0);    // distance from the camera
uniform vec3 near_her = vec3(1.0);
uniform vec3 edge_a = vec3(1.0);
uniform vec3 edge_b = vec3(1.0);
uniform vec4 edge_at = vec4(30.0, 33.0, 33.0, 37.0);    // distance from the camera: edge_a from, whole; edge_b from, whole
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec2 uv = (p.xz - box.xy) / box.zw;
	float g = 0.03 + hill * texture(ground, uv).r;
	float up = p.y - g;
	vec2 to = p.xz - slope * max(up, 0.0);
	vec4 there = texture(pools, (to - box.xy) / box.zw);
	vec2 f2 = vec2(there.r, texture(pools, uv).g);
	float f = mix(f2.x, 0.5, VEILED * overcast);    // at a half there is neither shade nor sun
	float high = mix(there.b, 0.5, VEILED * overcast);    // for crowns and roofs: without their own shade
	float low = 1.0 - smoothstep(tall.x, tall.y, up);
	float body = 1.0 - smoothstep(tall.y, tall.y * 1.7, up);
	float dry = smoothstep(-0.28, -0.12, up);    // not on the wall's foot, the water and the stones in it
	float bare = texture(sand, uv).r;    // bare way
	vec3 k = mix(vec3(1.0), mix(shade, shade * sand_dark, bare), max(smoothstep(0.46, 0.08, f) * low, smoothstep(0.46, 0.08, high) * crown * (1.0 - low)) * dry);
	float lies = max(under_trees(p.xz) * grove_shade(p.z), (1.0 - away) * step(p.z, LAND.y));    // the wood behind the village lies in its shade
#ifdef ON_FOLK
	vec3 own = k;
	vec4 feet = texture(pools, (p.xz - LOOK_FROM.xz * NEARER - box.xy) / box.zw);    // the sun is low: over feet in a pool of it the field had the shade beside it on the face
	float f_ = max(f, mix(feet.r, 0.5, VEILED * overcast)), high_ = max(high, mix(feet.b, 0.5, VEILED * overcast));
	own = mix(vec3(1.0), mix(shade, shade * sand_dark, bare), max(smoothstep(0.46, 0.08, f_) * low, smoothstep(0.46, 0.08, high_) * crown * (1.0 - low)) * dry);
	own = mix(k, own, min(folk_spared * 2.0, 1.0));    // less and less in the evening, as the rest of it
	k = mix(vec3(1.0), k, lies);
	own = mix(vec3(1.0), own, lies);
	float w = warning_at(p);    // the first layer gives way to a warning by as much
	ALBEDO = mix(mix(own, vec3(1.0), folk_spared), vec3(1.0), w) / mix(k, vec3(1.0), w);
#else
	k *= mix(vec3(1.0), sun, max(smoothstep(0.55, 0.95, f) * body, smoothstep(0.55, 0.95, high) * crown_sun * (1.0 - body)) * dry);
	k *= mix(vec3(1.0), sand_tone, bare * smoothstep(0.40, 0.60, f) * smoothstep(0.55, 0.75, abs(normalize(cross(dFdx(p), dFdy(p))).y)));
	k *= mix(vec3(1.0), wet, f2.y * smoothstep(wet_far.x, wet_far.y, 24.82 + (-v.z / v.w - PLAY_DEEP) / PLAY_SLOPE) * smoothstep(0.35, 0.05, up));
	k = mix(vec3(1.0), k, lies);
	vec2 off = by_look(p.xz - FEET.xz);
	vec2 h = (off - vec2(0.0, -1.0 * PLAY_HIDE)) / vec2(1.6, 2.1 * PLAY_HIDE);
	float herself = step(abs(off.y), 0.14) * step(abs(off.x), 1.0) * step(0.05, p.y - FEET.y);
	k *= mix(vec3(1.0), near_her, smoothstep(1.0, 0.40, length(h)) * smoothstep(0.7, 0.35, abs(p.y - FEET.y)) * (1.0 - herself));
	float far_off = 24.82 + (-v.z / v.w - PLAY_DEEP) / PLAY_SLOPE;
	float low_cam = 1.0 - smoothstep(19.0, 23.0, CAMERA_POSITION_WORLD.y);    // only for a camera as near as the play camera (17 high): a picture from far above has no last band
	k *= mix(mix(vec3(1.0), edge_a, low_cam * smoothstep(edge_at.x, edge_at.y, far_off)), edge_b, low_cam * smoothstep(edge_at.z, edge_at.w, far_off));
	ALBEDO = mix(k, vec3(1.0), warning_at(p));
#endif
}
