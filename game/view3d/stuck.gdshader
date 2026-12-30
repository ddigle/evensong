shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
// Stuck3D: the arrows that stand where they stopped, all in one draw. INSTANCE_CUSTOM: which picture (an arrow's column; ENEMY: the crossbow's, which the
// instance turns), how much of it is there, how light it is, and how far from its middle toward its point it shows (px): the rest is in what it struck.
const float ENEMY = 32.0;
const float STANDS = 64.0;    // from here on Stuck3D.standing()'s
const float CELL = 19.0;    // px, the instance's side
const float ARROW_CELL = 17.0;
const float ENEMY_CELL = 16.0;
const float STANDS_LINE = 0.7;    // how much is left in the ground of the dark line round it: only what one can touch has all of it, and these are the floor's
uniform sampler2D standing : source_color, filter_linear, repeat_disable;
uniform sampler2D arrows : source_color, filter_linear, repeat_disable;
uniform sampler2D enemy : source_color, filter_linear, repeat_disable;
uniform sampler2D signs : source_color, filter_nearest, repeat_disable;    // Flat3D.signs, as crumbs.gdshader has it: none of these hides a warning
uniform vec2 flat_at;
uniform vec2 flat_size = vec2(1.0);
varying vec2 behind;    // px of the floor one sees it before
varying flat vec4 own;
varying flat vec2 stands;    // the px it stands on

void vertex() {
	own = INSTANCE_CUSTOM;
	stands = flat_px(MODEL_MATRIX[3].xyz);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.xz -= INV_VIEW_MATRIX[2].xz * at.y / INV_VIEW_MATRIX[2].y;
	behind = flat_px(at);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + 0.5, 1.0);    // nearer in depth alone, or the face it is in would hide it
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	bool stands_in = own.x >= STANDS;
	bool foe = own.x >= ENEMY && !stands_in;
	float side = stands_in ? CELL : foe ? ENEMY_CELL : ARROW_CELL;
	float angle = foe ? 0.0 : own.x / 32.0 * TAU;
	vec2 px = UV * CELL - (CELL - side) / 2.0;
	if (dot(px - side / 2.0, vec2(cos(angle), sin(angle))) > own.w || min(px.x, px.y) < 0.0 || max(px.x, px.y) > side) {
		discard;
	}
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);    // whole dots, as card.gdshader has them
	px = clamp(px, vec2(0.5), vec2(side - 0.5));
	vec4 c;
	if (stands_in) {
		float n = own.x - STANDS;
		c = textureLod(standing, (px + vec2(mod(n, 32.0), floor(n / 32.0)) * CELL) / vec2(textureSize(standing, 0)), 0.0);
	} else if (foe) {
		c = textureLod(enemy, px / vec2(textureSize(enemy, 0)), 0.0);
	} else {
		c = textureLod(arrows, (px + vec2(own.x * ARROW_CELL, 0.0)) / vec2(textureSize(arrows, 0)), 0.0);
	}
	if (c.a < 0.5) {
		discard;
	}
	float line = stands_in && max(c.r, max(c.g, c.b)) < 0.03 ? STANDS_LINE : 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.75, 0.66, 0.0)).xyz);    // as card.gdshader's, however it is turned
	ALBEDO = c.rgb * own.z * under_clouds(stands);
	EMISSION = c.rgb * own.z * zone_light(stands);
	ALPHA = own.y * line * (1.0 - textureLod(signs, (floor(behind) + 0.5 - flat_at) / flat_size, 0.0).a);
}
