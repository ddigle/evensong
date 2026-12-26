shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Feast3D's petals: every instance goes round the altar in a rising turn, comes in and goes out on the way. INSTANCE_CUSTOM: four chances. UV: its corner.
uniform float much = 0.0;    // 0..1 of them are there
uniform float gone = 0.0;    // how far it has gone (radians)
uniform vec3 middle = vec3(0.0);
uniform float flat_y = 0.7071;    // the less, the deeper their round reaches (Feast3D: by the map's depth)

varying vec3 hue;
varying float there;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float life = fract(TIME * (0.07 + 0.05 * own.x) + own.y);
	float a = own.z * 6.2832 + gone * (0.7 + 0.5 * own.x);
	float reach = mix(2.4, 5.2, own.y) + 0.5 * sin(life * 9.0 + own.z * 20.0);
	vec3 at = middle + vec3(cos(a) * reach, 0.25 + life * 3.4 + 0.2 * sin(TIME * 1.7 + own.w * 40.0), sin(a) * reach / flat_y);
	float flip = TIME * (2.0 + 3.0 * own.x) + own.w * 6.2832;
	vec3 side = INV_VIEW_MATRIX[0].xyz * cos(flip) + INV_VIEW_MATRIX[2].xyz * sin(flip);
	vec3 up = normalize(INV_VIEW_MATRIX[1].xyz + 0.6 * INV_VIEW_MATRIX[0].xyz * sin(flip * 0.7));
	there = step(own.w, much) * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.8, 1.0, life));
	VERTEX = at + (side * UV.x * 5.0 + up * UV.y * 3.4) / 16.0;
	hue = own.w < 0.34 ? vec3(0.9, 0.5, 0.12) : (own.w < 0.68 ? vec3(0.8, 0.2, 0.16) : vec3(0.92, 0.76, 0.5));
}

void fragment() {
	ALBEDO = hue;
	ALPHA = there * step(abs(UV.x) + abs(UV.y), 0.62);
}
