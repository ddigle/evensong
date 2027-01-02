shader_type spatial;
render_mode cull_disabled, specular_disabled;
// What stands in a wide dungeon (DeepThings). COLOR.rgb = painted shade / 2, COLOR.a = 0: a carved picture, each dot with its own normal; UV2.x = sway (DeepLot.WHOLE more: too thin to hide anybody), UV2.y = glow.
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D carved : filter_nearest, repeat_disable;
#include "res://view3d/by_look.gdshaderinc"
#include "res://view3d/deep/hole.gdshaderinc"
global uniform float shine;
uniform vec4 folk[12];
uniform int many = 0;
instance uniform vec3 tint = vec3(1.0);
instance uniform float veils = 1.0;    // 0: where the picture is of whole dots no hole opens in it, who is behind it shows through (Cards3D._by_pillar)
varying vec3 at;
varying vec3 wn;
varying flat float phase;
varying flat float whole;
const vec3 HOT = vec3(5.0, 2.1, 0.6);    // what holds a fire is lit by it (DeepLot.BURNS), where the picture is of whole dots
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	whole = step(50.0, UV2.x);
	float sway = UV2.x - 100.0 * whole;
	VERTEX.x += sway * (sin(TIME * 1.1 + w.x * 0.9 + w.z) + 0.4 * sin(TIME * 2.7 + w.x * 2.0));
	VERTEX.z += abs(sway) * 0.8 * sin(TIME * 0.9 + w.x * 1.7);
	at = w;
	phase = w.x * 0.7 + w.z * 1.3;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 size = vec2(textureSize(atlas, 0));
	vec2 px = UV * size;
	vec3 eye = CAMERA_POSITION_WORLD;
	float by = 0.0;
	for (int i = 0; i < many && (whole < 0.5 && veils > 0.5 || look_dots < 1.5); i++) {    // where the look through this dot meets the person's own plane
		vec2 near = by_look(at.xz - folk[i].xy);
		if (near.y < 0.25 || at.y < 0.35) { continue; }
		vec3 p = at + (at - eye) * near.y / by_look(eye.xz - at.xz).y;
		vec2 q = vec2(by_look(p.xz - folk[i].xy).x / folk[i].z, (p.y - folk[i].w * 0.5) / (folk[i].w * 0.62));
		by = max(by, hole_by(dot(q, q), floor(px)));
	}
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	vec4 c = textureLod(atlas, px / size, 0.0);
	if (by > 0.0 && holed(by, c.rgb, at)) { discard; }
	c.rgb *= hole_cut(by, c.rgb, at);
	vec3 n = FRONT_FACING ? wn : -wn;
	if (COLOR.a < 0.5) {    // the vertex normal only says which way the picture's right side points
		n = textureLod(carved, UV, 0.0).xyz * 2.0 - 1.0;
		vec3 along = normalize(vec3(wn.x, 0.0, wn.z));
		vec3 before = vec3(-along.z, 0.0, along.x);
		n = along * n.x + vec3(0.0, n.y, 0.0) + before * sign(before.x + before.z) * n.z;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n));
	ALBEDO = c.rgb * COLOR.rgb * 2.0 * tint;
	float blink = 0.92 + 0.08 * sin(TIME * 7.0 + phase * 9.0) * sin(TIME * 3.1 + phase);
	// above 4: only what burns in the picture itself (coals, the idol's eyes)
	EMISSION = UV2.y > 1.9 && UV2.y < 4.0 ? c.rgb * HOT * pow(max(UV2.y - 2.0, 0.0), 2.0) * blink * step(1.5, look_dots) : UV2.y > 4.0 ? c.rgb * 0.40 + c.rgb * (UV2.y - 4.0) * 1.6 * smoothstep(0.55, 0.8, c.r) * smoothstep(0.35, 0.6, c.r - c.b) * step(c.g, 0.62) * blink : UV2.y >= 0.0 ? c.rgb * UV2.y * blink : c.rgb * (0.16 - UV2.y * 1.2 * smoothstep(0.12, 0.35, c.g - c.b)) * (0.65 + 0.35 * sin(TIME * 1.3 + phase * 3.0));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
#include "res://view3d/deep/fire.gdshaderinc"
void light() {
	float d = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) { d = max(d, 0.55 + 0.45 * NORMAL.y); }    // the cave's own faint light comes from behind: what stands upright still shows its form
	vec3 l = LIGHT_IS_DIRECTIONAL ? ATTENUATION * LIGHT_COLOR / PI : fire(LIGHT_COLOR, ATTENUATION);
	DIFFUSE_LIGHT += clamp((d + 0.2) / 1.2, 0.0, 1.0) * l;
}
