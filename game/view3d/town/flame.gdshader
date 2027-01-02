shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Candle flames, all of one part in one mesh: every corner sits at the wick, UV says which corner, UV2 = size, phase. Drawn in dots of the figure (half a dot: 1/64 unit).
#include "cam.gdshaderinc"
#include "res://view3d/gale.gdshaderinc"
uniform float hot = 1.0;    // how far over white the heart burns, by the hour
uniform float dot_size = 0.015625;
varying flat float ph;
varying flat float big;
varying vec2 at;
uniform vec2 gone = vec2(0.0);
#include "fade.gdshaderinc"    // a building the player stands behind is not drawn: nor are its flames and halos
varying flat float left_;
varying flat float blown;    // how far the wind bends it
void vertex() {
	vec3 b = VERTEX;
	big = UV2.x;
	ph = UV2.y;
	at = vec2((UV.x - 0.5) * 16.0, (1.0 - UV.y) * 24.0 - 1.0);    // in half dots, foot of the flame at 0
	vec3 w = (MODEL_MATRIX * vec4(b, 1.0)).xyz;
	blown = windy() * bent(w.xz, TIME);
	veil_k = veil_behind(MODEL_MATRIX, VERTEX);
	left_ = veil_k > 0.5 ? 0.0 : gone.x < 0.0 ? 1.0 - gate_gone(FEET, gone.x > -1.5) : gone.y > 0.0 ? 1.0 - PLAY_BLUR * smoothstep(gone.x, gone.y, dot(LOOK_FROM, w - FEET)) : 1.0;
	w += INV_VIEW_MATRIX[0].xyz * at.x * dot_size + vec3(0.0, 1.0, 0.0) * at.y * dot_size;
	w += normalize(CAMERA_POSITION_WORLD - w) * 0.05;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float t = floor(town_clock * 12.0) / 12.0;
	float a = ph * 40.0;
	vec2 p = floor(at) + 0.5;
	float gust = 0.55 * sin(t * 1.3 + ph * 2.0) + 0.45 * sin(t * 3.7 + a);
	float tall_ = left_ * big * (10.0 + 1.3 * sin(t * 6.3 + a) + 0.8 * sin(t * 11.0 + a * 2.0));
	float y = p.y / tall_;
	float x = p.x - y * y * (2.2 * gust + 3.2 * blown);
	float wide = big * 2.7 * (y < 0.24 ? sqrt(clamp(1.0 - pow(1.0 - (y + 0.03) / 0.27, 2.0), 0.0, 1.0)) : pow(clamp(1.0 - (y - 0.24) / 0.76, 0.0, 1.0), 0.85));
	float d = abs(x) / max(wide, 0.001);
	if (left_ < 0.05 || y > 1.0 || p.y < 0.0 || d > 1.0) { discard; }
	float heart = (1.0 - d * d) * (1.0 - 0.75 * y);
	vec3 c = vec3(1.0, 0.24, 0.02);
	c = mix(c, vec3(1.0, 0.50, 0.09), smoothstep(0.10, 0.20, heart));
	c = mix(c, vec3(1.0, 0.82, 0.38), smoothstep(0.34, 0.48, heart));
	if (y < 0.12) { c *= 0.75; }
	ALBEDO = c * hot * (0.6 + 0.75 * smoothstep(0.1, 0.6, heart));
}
