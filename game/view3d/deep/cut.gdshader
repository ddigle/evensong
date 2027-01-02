shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Ore, rubble, the arch of the stairs and cracks: pictures with a cut-out shape on a wide dungeon's rock (DeepRock).
#include "res://view3d/deep/gate.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ways : hint_default_white, filter_nearest, repeat_disable;
uniform float deep = 0.8;
uniform float cap = 0.55;
uniform sampler2D land : filter_linear, repeat_disable;
uniform vec4 frame;
varying vec3 wn;
varying vec3 at;
void vertex() { wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
#include "res://view3d/deep/dots.gdshaderinc"
void fragment() {
#ifdef STANDS
	float by = gate_by(at, CAMERA_POSITION_WORLD);
#else
	float by = look_turn.y != 0.0 ? gate_by(at, CAMERA_POSITION_WORLD) : 0.0;    // as arch_open()
#endif
	vec4 c = crisp(atlas, UV);
	float in_ = texture(land, (at.xz - frame.xy) / frame.zw).a * 6.5 + 0.5;
	c.rgb *= mix(1.0, 0.30, smoothstep(0.8, 2.4, in_));
	if (by > 0.0 && holed(by, c.rgb, at)) { discard; }
	c.rgb *= hole_cut(by, c.rgb, at);
	ALBEDO = c.rgb * COLOR.rgb * (1.0 - min(UV2.y, 1.0));
	EMISSION = c.rgb * COLOR.rgb * UV2.y;
	NORMAL = normalize(mat3(VIEW_MATRIX) * way(texture(ways, UV).xyz * 2.0 - 1.0, wn, deep));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
