shader_type spatial;
render_mode cull_back, specular_disabled;
// A wide dungeon's rock (DeepRock): hewn stones and broken faces, and the tops, which sink into the dark away from the floors.
#include "res://view3d/by_look.gdshaderinc"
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
uniform float spill = 0.8;   // how far a lamp's light bends up over the edge on to the tops
uniform vec4 gate = vec4(0.0);    // the rock round the stairs (x0, z0, x1, z1): the only one that stands up before a floor to its north; there a round window opens about people behind it
uniform vec4 folk[12];       // x, z, half width, height of each
uniform int many = 0;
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
	if (at.x > gate.x && at.x < gate.z && at.z > gate.y && at.z < gate.w && at.y > 0.35) {
		vec3 eye = CAMERA_POSITION_WORLD;
		for (int i = 0; i < many; i++) {
			if (folk[i].y > gate.y + 0.1) { continue; }
			vec3 p = at + (at - eye) * by_look(at.xz - folk[i].xy).y / by_look(eye.xz - at.xz).y;
			vec2 w = vec2(by_look(p.xz - folk[i].xy).x / folk[i].z, (p.y - folk[i].w * 0.5) / (folk[i].w * 0.62));
			float r = dot(w, w);
			vec2 dot_ = floor(vec2(at.x + at.z, at.y) * 32.0);
			if (r < 1.0 || (r < 1.45 && mod(dot_.x + dot_.y, 2.0) < 0.5)) { discard; }
		}
	}
	vec4 m = texture(land, (at.xz - frame.xy) / frame.zw);
	bool above = UV.y * float(textureSize(atlas, 0).y) < 767.9;
	vec4 c;
	vec3 d;
	float own = UV2.x * lift;
	if (above) {
		vec2 uv = UV * vec2(textureSize(atlas, 0)) / 768.0;
		if (wn.y < 0.6) { uv = (abs(wn.x) > abs(wn.z) ? vec2(at.z, -at.y) : vec2(at.x, -at.y)) / 24.0 + 0.37; }    // steep: laid on from the side, never stretched
		c = crisp(top_, uv);
		float steep = smoothstep(0.90, 0.62, wn.y);
		c.rgb = mix(c.rgb, mix(textureLod(top_, uv, 5.0).rgb, c.rgb, 0.6), steep);    // the cracks fade where the rock falls away: no crack cut off at an edge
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
		if (row < 962.5) {    // broken rock and bedrock
			vec2 uv = vec2(aside ? at.z + turn.x + at.x * 3.7 : at.x, -(at.y + turn.y)) * 32.0 / vec2(768.0, 192.0) - vec2(0.0, 0.02);
			if (!aside && abs(wn.y) < 0.8) { vec2 px = vec2(at.x, -at.y) * 32.0; vec2 seam = floor(px + 0.5); uv = (seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5)) / vec2(768.0, 192.0) - vec2(0.0, 0.02); }
			c = textureLod(raw_, uv, 0.0);
			d = texture(raw_n, uv).xyz * 2.0 - 1.0;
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
	vec3 k = COLOR.rgb;
	if (above) k = mix(k, k / vec3(0.62, 0.60, 0.62), smoothstep(1.012, 1.022, k.r / max(k.g, 1e-4)));
	ALBEDO = c.rgb * k;
	// the rock is a frame, not a place: lit at its lip, gone two tiles further in, in whole dots. In front of a room it climbs along the look, so there it stays lit for longer.
	vec2 q = floor(at.xz * 32.0);
	float grain = fract(sin(dot(floor(q / 2.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	float tiles = m.a * 6.5 + 0.5;
	if (above) { tiles = tiles * mix(1.0, 0.55, smoothstep(0.2, 0.45, -wn.z)) + grain * 0.34 - (c.g - 0.1) * 1.2; }
	float show_ = above ? 1.0 - smoothstep(lip.x, lip.y, tiles) : 1.0 - smoothstep(0.85, 2.4, tiles + grain * 0.2);
	show_ = floor(show_ * 7.0 + 0.5) / 7.0;
	show_ = max(show_ * show_, above ? 0.20 : 0.07);
	ALBEDO *= show_;
	EMISSION = ALBEDO * (own + (above ? m.rgb * air : vec3(0.0))) + night * (1.0 - show_);
	NORMAL = normalize(mat3(VIEW_MATRIX) * way(d, wn, deep));
}
#include "res://view3d/deep/fire.gdshaderinc"
void light() {
	float top = smoothstep(0.35, 0.7, wn.y);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 from = LIGHT_IS_DIRECTIONAL ? LIGHT : normalize(LIGHT + up * spill * top);
	float d = dot(NORMAL, from);
	vec3 l = LIGHT_IS_DIRECTIONAL ? ATTENUATION * LIGHT_COLOR / PI : fire(LIGHT_COLOR, ATTENUATION);
	DIFFUSE_LIGHT += clamp(d * 0.9 + 0.1, 0.0, 1.0) * smoothstep(-0.05, 0.1, d) * l / (1.0 + cap * max(l.r, max(l.g, l.b)));
}
