shader_type canvas_item;
// The miniature look: sharp round the hero's row, soft toward the top and the bottom of the screen, a little darker in the corners.
// Only the bands lens3d.gd copies are to be read here: k is 0 at their edges (Lens3D.TOP, BOTTOM) and hardly more for a good way in.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float y = uv.y - 0.52;
	float k = (y < 0.0 ? smoothstep(0.23, 0.6, -y) : smoothstep(0.24, 0.52, y) * 0.62) * blur;
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	if (k > 0.01) {
		vec2 r = SCREEN_PIXEL_SIZE * (k * 0.0095 / SCREEN_PIXEL_SIZE.y);
		float lod = clamp(log2(k * 0.0095 / SCREEN_PIXEL_SIZE.y * 0.6), 0.0, 3.0);
		vec3 s = textureLod(screen, uv, lod).rgb;
		float n = 1.0;
		for (int i = 0; i < 9; i++) {
			float a = float(i) * 2.39996;
			vec2 o = vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 9.0);
			vec3 q = textureLod(screen, uv + o * r, lod).rgb;
			float w = 1.0 + dot(q, vec3(0.7));  // lights spread a little more than the rest
			s += q * w;
			n += w;
		}
		c = mix(c, s / n, smoothstep(0.0, 0.12, k));
	}
	vec2 v = (uv - 0.5) * vec2(1.05, 1.0);
	c *= 1.0 - smoothstep(0.32, 0.95, length(v)) * 0.42 * blur;  // as in lens_sharp.gdshader
	COLOR = vec4(c, 1.0);
}
