shader_type canvas_item;
// The sharp middle of the lens (lens3d.gd): only the darker corners, laid over the picture, so nothing of it has to be copied.
uniform float blur = 1.0;

void fragment() {
	vec2 v = (SCREEN_UV - 0.5) * vec2(1.05, 1.0);
	COLOR = vec4(vec3(0.0), smoothstep(0.32, 0.95, length(v)) * 0.42 * blur);  // as in lens.gdshader
}
