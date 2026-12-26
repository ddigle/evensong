shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Weather3D's splashes: a drop has met the ground; two px fly apart over a flat pale line. INSTANCE_CUSTOM.x: when (Weather3D.now), y: how high they fly.
const float LASTS = 0.3;    // s
uniform float now = 0.0;
uniform vec3 tone : source_color = vec3(0.7, 0.8, 0.95);
varying flat float k;
varying flat float high;

void vertex() {
	k = (now - INSTANCE_CUSTOM.x) / LASTS;
	high = INSTANCE_CUSTOM.y;
	float there = step(0.0, k) * step(k, 1.0);
	VERTEX = (INV_VIEW_MATRIX[0].xyz * UV.x * 7.0 + vec3(0.0, 1.27, 0.0) * (UV.y + 0.5) * 5.0) * there / 16.0;    // an instance never turns; 1.27: a px high as the camera sees it
}

void fragment() {
	vec2 p = floor(vec2(UV.x + 0.5, UV.y + 0.5) * vec2(7.0, 5.0));
	float out_px = abs(p.x - 3.0);
	float far = floor(k * 3.99);
	float up = floor(high * 4.0 * k * (1.0 - k) + 0.5);
	float drop = step(abs(out_px - far), 0.1) * step(abs(p.y - up), 0.1);
	float line = step(out_px, far) * step(p.y, 0.1) * (1.0 - k) * 0.5;
	ALBEDO = tone;
	ALPHA = max(drop * 0.75, line);
	if (ALPHA < 0.05) {
		discard;
	}
}
