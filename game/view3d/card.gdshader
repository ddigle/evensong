shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "foot.gdshaderinc"
#include "window.gdshaderinc"
// A picture standing upright, lit as one: its normal looks up and at the camera. Its half-clear px come from card_soft.
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform float sway = 0.0;
global uniform float shine;
global uniform vec3 hero;
global uniform float gale;    // the wind over the ordinary (Weather)
global uniform float folk_lift;    // more of the light for who and what stands there, not for what grows (Town3D.lift)
instance uniform vec4 cell : instance_index(0);    // x, y, w, h in px of the sheet
instance uniform float rim : instance_index(1) = 0.0;    // how much of the moon its edge catches: whoever is to be seen coming in the dark
instance uniform float there : instance_index(2) = 1.0;    // how much of it is drawn: less where someone stands behind it
instance uniform float gone : instance_index(3) = 0.0;    // a corpse: how far it has fallen to ash
instance uniform vec2 own : instance_index(5) = vec2(0.0);    // how much its own colours shine: by the night, and by whatever light (4 is foot.gdshaderinc's)
instance uniform float calm : instance_index(6) = 1.0;    // how much of the light that falls on it it takes: a player's less, by the lamps round him (View3D.calm)
instance uniform vec3 body : instance_index(7) = vec3(0.0);    // the light it has of itself, the same all over it: a player's in a wide dungeon (View3D.bears)
instance uniform vec3 brand : instance_index(8) = vec3(0.0);    // the red of the coal he carries at night (Embers3D): where on his picture (px of the cell), how much
instance uniform float yields : instance_index(9) = 0.0;    // a foe: how much he thins out where he hides the player (Cards3D._yield)
uniform float hollow = 0.8;    // how much of a foe is left out over the player he hides (Cards3D.WINDOW)
uniform bool lined = false;    // his edge stays there, in red
uniform bool many = false;    // a MultiMesh: each has its cell in its custom data, and for the cell's y (0) when it comes up, if it is new
uniform float now = 0.0;    // Decor3D's clock
const int FEET = 16;    // Decor3D.FEET
uniform vec4 feet[FEET];    // who walks through the grass: x and z in the world of where they are, and of where it has not risen yet behind them
uniform int feet_n = 0;
varying flat vec4 box;
varying flat vec2 stands;    // the px its foot is on (of a MultiMesh too, whose NODE_POSITION_WORLD is the whole's)

void vertex() {
	NORMAL = normalize(vec3(0.0, 0.75, 0.66));
	float down = foot_row(VERTEX, UV, length(MODEL_MATRIX[1].xyz));
	vec3 at = MODEL_MATRIX[3].xyz;
	stands = flat_px(at);
	box = many ? INSTANCE_CUSTOM : cell;
	VERTEX.x += sway * VERTEX.y * (sin(TIME * 1.6 - at.x * 0.5 - at.z * 0.3) * (1.0 + 0.8 * gale) + gale * (1.1 + 0.7 * sin(TIME * 5.3 - at.x * 0.9)));
	if (many) {
		box.y = 0.0;
		if (INSTANCE_CUSTOM.y > 0.0) {
			float k = clamp((now - INSTANCE_CUSTOM.y) / 0.5, 0.0, 1.0);
			VERTEX.y *= k * (1.0 + 0.9 * (1.0 - k) * k);    // a little over its height, and back
		}
		vec2 here = at.xz + flat_origin / vec2(16.0, 16.0 * ground_depth);
		float lean = 0.0;
		float low = 0.0;
		for (int i = 0; i < feet_n; i++) {
			vec2 back = feet[i].zw - feet[i].xy;
			float t = clamp(dot(here - feet[i].xy, back) / max(dot(back, back), 1e-4), 0.0, 1.0);
			vec2 off = here - feet[i].xy - back * t;
			float n = (1.0 - smoothstep(0.2, 1.0, length(off * vec2(1.0, 0.8)))) * (1.0 - t * min(length(back), 1.0));
			lean += n * clamp(off.x / 0.3, -1.0, 1.0);    // through upright, so that no blade jumps across
			low = max(low, n);
		}
		VERTEX.x += clamp(lean, -1.0, 1.0) * VERTEX.y * 0.6;
		VERTEX.y *= 1.0 - 0.5 * low;
	}
	// nearer in depth only, so that what is drawn a little under the feet lies on the ground
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + (IN_SHADOW_PASS ? 0.0 : 0.5 + down), 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}


void fragment() {
	ivec2 b = ivec2(FRAGCOORD.xy / 2.0) % 4;
	vec2 size = vec2(textureSize(sheet, 0));
	float window = 0.0;
	bool line = false;
	if (yields > 0.0) {
		window = yields * figure_window_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, hero);
		if (lined && window > 0.5) {
			vec2 dot_ = floor(clamp(UV * box.zw, vec2(0.01), box.zw - 0.01) + box.xy) + 0.5;
			float inside = 1.0;
			for (int i = 0; i < 4; i++) {
				inside = min(inside, step(0.5, textureLod(sheet, (dot_ + vec2(i < 2 ? float(i * 2 - 1) : 0.0, i < 2 ? 0.0 : float(i * 2 - 5))) / size, 0.0).a));
			}
			line = inside < 0.5 && textureLod(sheet, dot_ / size, 0.0).a >= 0.5;
		}
	}
	if (!IN_SHADOW_PASS && (bayer[b.y * 4 + b.x] + 0.5) / 16.0 > min(there, line ? 1.0 : 1.0 - window * hollow)) {
		discard;
	}
	vec2 px = clamp(UV * box.zw, vec2(0.01), box.zw - 0.01) + box.xy;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	px = clamp(px, box.xy + 0.5, box.xy + box.zw - 0.5);
	vec4 c = textureLod(sheet, px / size, 0.0);
	if (gone > 0.0) {    // px by px, the upper ones first
		vec2 bit = floor(px) - box.xy;
		float last = 0.75 * fract(sin(dot(bit, vec2(12.99, 78.23))) * 43758.5) + 0.25 * bit.y / box.w;
		if (last < gone) {
			discard;
		}
		c.rgb = mix(c.rgb, vec3(0.19, 0.17, 0.17), smoothstep(0.35, 0.0, last - gone) * min(gone * 6.0, 1.0));
	}
	if (many) {
		c.rgb = leafy(c.rgb);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = c.rgb * under_clouds(stands) * calm * (many || sway > 0.0 ? 1.0 : folk_lift);
	float glows = sway > 0.0 ? 0.0 : 1.0 - smoothstep(0.01, 0.04, abs(c.a - 0.9));    // glow_mark.gdshader's
	EMISSION = c.rgb * (zone_light(stands) + glows * shine);
	EMISSION += c.rgb * (1.0 - glows) * (own.x * smoothstep(1.0, 1.9, shine) + own.y + body);
	if (rim > 0.0 && c.a >= 0.5) {
		vec2 here = floor(px) + 0.5;
		float open = step(textureLod(sheet, (here - vec2(0.0, 1.0)) / size, 0.0).a, 0.5) + 0.7 * step(textureLod(sheet, (here + vec2(1.0, 0.0)) / size, 0.0).a, 0.5);
		vec2 off = here - box.xy - brand.xy;
		float red = brand.z * exp(-dot(off, off) / 260.0);    // on his edge it goes farther than on his robe
		EMISSION += mix(vec3(0.42, 0.48, 0.66), vec3(3.2, 0.30, 0.14), red) * min(open, 1.0) * rim * smoothstep(1.0, 1.9, shine);
		EMISSION += vec3(0.60, 0.05, 0.03) * (0.06 + dot(c.rgb, vec3(0.3, 0.6, 0.1))) * brand.z * exp(-dot(off, off) / 70.0) * smoothstep(1.0, 1.9, shine);
	}
	if (line) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(0.85, 0.07, 0.04);    // card_behind's
	}
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
