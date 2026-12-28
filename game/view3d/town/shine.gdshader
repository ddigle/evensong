shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "cam.gdshaderinc"
// The lamp's light broken on the water: short level strokes, wider and rarer toward the viewer
uniform float much = 0.0;
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	float t = floor(town_clock * 7.0);
	float row = floor(UV.y * 66.0);    // one dot high
	float n = h1(vec2(row, floor(t / 3.0 + h1(vec2(row, 5.0)) * 3.0)));
	float mid = (h1(vec2(row, floor(t / 2.0) + 40.0)) - 0.5) * (0.10 + 0.42 * UV.y);
	float wide = (0.10 + 0.42 * UV.y) * n * (1.0 - 0.5 * UV.y);
	float x = (floor(UV.x * 24.0) + 0.5) / 12.0 - 1.0;
	float on = step(abs(x - mid), wide) * step(0.42 + 0.42 * UV.y, n);
	if (on < 0.5 || much <= 0.0) { discard; }
// laid over the water, not added to it: added to blue the lamp's yellow turns pink
	bool core = abs(x - mid) < 0.5 * wide && UV.y < 0.6;
	ALBEDO = (core ? vec3(1.0, 0.62, 0.11) : vec3(0.78, 0.36, 0.04)) * much;
	ALPHA = clamp(1.05 - 0.75 * UV.y, 0.0, 1.0) * (core ? 0.95 : 0.75);
}
