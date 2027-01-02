shader_type spatial;
render_mode cull_back, specular_disabled;
// A wide dungeon's rock (DeepRock): hewn stones and broken faces, and the tops, which sink into the dark away from the floors.
#include "res://view3d/deep/gate.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ways : hint_default_white, filter_nearest, repeat_disable;
uniform sampler2D top_ : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D top_n : filter_nearest, repeat_enable;
uniform sampler2D raw_ : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D raw_n : filter_nearest, repeat_enable;
uniform sampler2D land : filter_linear, repeat_disable;    // rgb = light of the lamps in the air, a = 0 at a floor .. 1 seven tiles into the rock
uniform vec4 frame;          // the land picture's corner and size in tiles
uniform float deep = 0.8;    // how far a dot's own way counts
uniform float lift = 1.0;    // times UV2.x: light of its own (tops)
uniform float near_ = 1.5;   // times that beside a floor
uniform vec3 night : source_color = vec3(0.09, 0.05, 0.08);   // what is left of the rock deep inside: a tone, no drawing
uniform vec2 lip = vec2(0.75, 2.6);   // tiles from the floor between which the tops sink into it
uniform float air = 0.10;    // how much of the lamps' air
uniform float cap = 0.55;    // right beside a flame the light is held back, the stone stays stone
uniform float front_much = 1.0;    // times FRONT
uniform float laid_on = 0.0;    // 1: what is drawn on a slope of the tops is laid on along the look. Large even stones laid on from above were squeezed into scales there (the third dungeon's)
uniform float spill = 0.8;   // how far a lamp's light bends up over the edge on to the tops
const vec3 FRONT = vec3(0.5, 0.35, 1.0);    // PROVISIONAL (judges): how much light of its own the rock before a room has on its slope, on its top, and on the crest between them
const int BEFORE = 7;    // and how far before it, in steps of AWAY (tiles)
const float AWAY = 1.3;
#ifdef STANDS    // DeepLook.standing: a pillar, which flashes when it is hit
instance uniform vec3 tint = vec3(1.0);
#endif
varying vec3 wn;
varying vec3 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec4 crisp(sampler2D tex, vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 px = uv * size;
	vec2 w = max(fwidth(px), vec2(1e-5));
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / w, -0.5, 0.5);
	return textureLod(tex, px / size, max(0.5 * (log2(max(w.x, 1.0)) + log2(max(w.y, 1.0))), 0.0));
}
vec3 way(vec3 d, vec3 n, float much) {
	vec3 t = abs(n.y) > 0.5 || abs(n.z) > abs(n.x) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 b = abs(n.y) > 0.5 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
	return normalize(n * max(d.z, 0.2) + (t * d.x + b * d.y) * much);
}
void fragment() {
	float by = gate_by(at, CAMERA_POSITION_WORLD);
	vec4 m = texture(land, (at.xz - frame.xy) / frame.zw);
	bool above = UV.y * float(textureSize(atlas, 0).y) < 767.9;
	vec4 c;
	vec3 d;
	float own = UV2.x * lift;
	bool over = above || UV2.y < -1.5;    // the heads of columns on a slope (DeepThird.heads) are lit as the tops are
	if (above) {
		vec2 uv = UV * vec2(textureSize(atlas, 0)) / 768.0;
		if (wn.y < 0.6) { uv = (abs(wn.x) > abs(wn.z) ? vec2(at.z, -at.y) : vec2(at.x, -at.y)) / 24.0 + 0.37; }    // steep: laid on from the side, never stretched
		float steep = smoothstep(0.96, 0.76, wn.y);
		if (laid_on > 0.5 && look_dots > 1.5 && steep > 0.25) {
			uv = (at.xz + vec2(look_turn.y, -look_turn.x) * at.y * 1.732) / 24.0;
			steep *= 0.5;
		}
		c = crisp(top_, uv);
		c.rgb = mix(c.rgb, mix(textureLod(top_, uv, 5.0).rgb, c.rgb, 0.3), steep);    // the cracks fade where the rock falls away: no crack cut off at an edge
		d = mix(texture(top_n, uv).xyz * 2.0 - 1.0, vec3(0.0, 0.0, 1.0), steep * 0.25);
		own = 0.10 * lift * near_;
	} else {
		// a side wall is seen along its face: its own dots would show as slivers. So the dots are taken from an upright pane that looks at us (through the tile's middle), square like
		// everybody's, and each asks the stone it lies on.
		vec2 turn = vec2(0.0);    // along the wall (z), up
		float span = 1.0;         // so many of the wall's dots lie under one of the picture's
		bool aside = abs(wn.x) > 0.8;
		if (aside) {
			vec3 eye = CAMERA_POSITION_WORLD;
			float zc = floor(at.z) + 0.5;
			vec3 p = eye + (at - eye) * (zc - eye.z) / (at.z - eye.z);
			vec2 px = p.xy * 32.0;
			vec2 seam = floor(px + 0.5);
			px = (seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5)) / 32.0;
			float off = px.x - eye.x;
			if (abs(off) > 0.6) { span = clamp((eye.z - zc) / abs(off), 1.0, 26.0); vec3 s = eye + (vec3(px, zc) - eye) * (at.x - eye.x) / off; turn = clamp(vec2(s.z - at.z, s.y - at.y), -0.14, 0.14); }
		}
		float row = UV.y * float(textureSize(atlas, 0).y);
		if (UV2.y < -0.5 && !over) {    // standing columns (DeepThird): the upper half of the picture, where UV says
			vec2 uv = vec2(UV.x, (row - 768.0) / 192.0);
			c = crisp(raw_, uv);
			d = texture(raw_n, uv).xyz * 2.0 - 1.0;
		} else if (row < 962.5) {    // broken rock and bedrock
			vec2 uv = vec2(aside ? at.z + turn.x + at.x * 3.7 : at.x, -(at.y + turn.y)) * 32.0 / vec2(768.0, 192.0) - vec2(0.0, 0.02);
			if (!aside && abs(wn.y) < 0.8) { vec2 px = vec2(at.x, -at.y) * 32.0; vec2 seam = floor(px + 0.5); uv = (seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5)) / vec2(768.0, 192.0) - vec2(0.0, 0.02); }
			c = textureLod(raw_, uv, 0.0);
			d = texture(raw_n, uv).xyz * 2.0 - 1.0;
			if (UV2.y > 0.0) {    // its joints are wide: where one met the edge over ore the wall ended in a black piece with straight sides. Up there the stone under it goes on, and the edge itself catches the light, as the hewn stones' does
				vec3 under = max(textureLod(raw_, uv + vec2(0.0, 14.0 / 192.0), 0.0).rgb, textureLod(raw_, uv + vec2(0.0, 25.0 / 192.0), 0.0).rgb);
				c.rgb = mix(c.rgb, max(c.rgb, under * 0.9), smoothstep(0.1, 0.5, UV2.y)) * (1.0 + 0.35 * smoothstep(0.84, 0.9, UV2.y));    // PROVISIONAL (by eye)
			}
			if (row > 865.0) { c.rgb *= 0.62; }
		} else {
			vec2 uv = UV + vec2(turn.x, -turn.y) * 32.0 / vec2(textureSize(atlas, 0));
			c = aside ? textureLod(atlas, uv, 0.0) : crisp(atlas, uv);
			if (aside && span > 3.0) {    // seen along its face everything drawn there is squeezed into upright slivers, a fence of planks. So its drawing fades to the stones' mean tone, the more the flatter it is seen
				float calm = smoothstep(3.0, 6.0, span);
				c.rgb = mix(c.rgb, textureLod(atlas, uv, 5.0).rgb * 0.92, calm * 0.82);
				d = mix(d, vec3(0.0, 0.0, 1.0), calm * 0.9);
			}
			d = texture(ways, uv).xyz * 2.0 - 1.0;
		}
	}
	if (over) { own = 0.10 * lift * near_; }
#ifdef STANDS
	vec3 k = COLOR.rgb * 2.0;    // DeepHall.HALF
#else
	vec3 k = COLOR.rgb;
#endif
	if (above) k = mix(k, k / vec3(0.62, 0.60, 0.62), smoothstep(1.012, 1.022, k.r / max(k.g, 1e-4)));
	if (by > 0.0 && holed(by, c.rgb, at)) { discard; }
	ALBEDO = c.rgb * k * hole_cut(by, c.rgb, at);
	// the rock is a frame, not a place: lit at its lip, gone two tiles further in, in whole dots. In front of a room it climbs along the look, so there it stays lit for longer.
	vec2 q = floor(at.xz * 32.0);
	float grain = fract(sin(dot(floor(q / 2.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	float tiles = m.a * 6.5 + 0.5;
	if (over) { tiles = tiles * mix(1.0, 0.55, smoothstep(0.2, 0.45, -wn.z)) + grain * 0.34 - (c.g - 0.1) * 1.2; }
	float show_ = over ? 1.0 - smoothstep(lip.x, lip.y, tiles) : 1.0 - smoothstep(0.85, 2.4, tiles + grain * 0.2);
	float lit = 0.0;
	if (over && look_dots > 1.5) {    // what rises before a room was a pit for who saw it first: dark, with an edge. Its slope and its top keep their stone, and where the one turns into the other it catches the light
		vec2 here = (at.xz - frame.xy) / frame.zw, behind = vec2(look_turn.y, -look_turn.x) / frame.zw;
		float back = m.a * 6.5 + 0.5 + grain * 0.3 - (c.g - 0.1) * 1.5, front = 0.0;
		for (int i = 1; i <= BEFORE; i++) {    // a room's floor behind it, as one looks: the farther it is, the softer the side of its light
			front = max(front, (1.0 - smoothstep(0.0, 0.07 + 0.05 * float(i), texture(land, here + behind * (float(i) * AWAY + grain * 0.5)).a)) * min(1.0, float(BEFORE + 1 - i) / 3.0));
		}
		float crest = smoothstep(3.2, 4.1, back) * (1.0 - smoothstep(4.5, 5.2, back));
		lit = front * max(mix(FRONT.x, FRONT.y, smoothstep(3.0, 6.0, back)), FRONT.z * crest);
		lit = floor(lit * front_much * smoothstep(0.5, 0.7, wn.y) * 12.0 + 0.5) / 12.0;    // where it falls away steeply it has few corners and no drawing: that stays in the dark
	}
	show_ = floor(show_ * 7.0 + 0.5) / 7.0;
	show_ = max(show_ * show_, over ? 0.20 : 0.07);
	ALBEDO *= show_;
	EMISSION = ALBEDO * (own + (over ? m.rgb * air : vec3(0.0))) + night * (1.0 - show_);
	EMISSION += c.rgb * k * lit * hole_cut(by, c.rgb, at);
#ifdef STANDS
	ALBEDO *= tint;
#endif
	NORMAL = normalize(mat3(VIEW_MATRIX) * way(d, wn, deep));
}
#include "res://view3d/deep/fire.gdshaderinc"
void light() {
	float top = smoothstep(0.35, 0.7, wn.y);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 from = LIGHT_IS_DIRECTIONAL ? LIGHT : normalize(LIGHT + up * spill * top);
	float d = dot(NORMAL, from);
	vec3 l = LIGHT_IS_DIRECTIONAL ? ATTENUATION * LIGHT_COLOR / PI : fire(LIGHT_COLOR, ATTENUATION);
	float round_ = UV2.y < -0.5 ? 0.34 : 0.1;    // a column's front is round enough to catch what comes along the wall: right beside a torch it was black
	DIFFUSE_LIGHT += clamp(d * (1.0 - round_) + round_, 0.0, 1.0) * smoothstep(0.05 - round_, 0.2 - round_, d) * l / (1.0 + cap * max(l.r, max(l.g, l.b)));
}
