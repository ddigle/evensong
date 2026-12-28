shader_type spatial;
render_mode unshaded, blend_mul, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// Painted light and shade over a wide dungeon's stones (DeepAir): it multiplies. UV2 = strength, sort (DeepAir.Paint).
uniform vec3 her = vec3(0.0);
uniform vec4 reach = vec4(15.0, 13.0, 12.0, 0.80);
varying flat float k;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	k = UV2.x;
	if (UV2.y > 1.5 && UV2.y < 2.5) {
		vec2 d = w.xz - (UV * 2.0 - 1.0) * vec2(4.0, 3.4) - her.xz;
		k *= smoothstep(reach.w, 1.0, length(vec2(d.x / reach.x, d.y / (d.y < 0.0 ? reach.y : reach.z))));
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (UV2.y < 0.5) {
		float a = clamp((1.0 - length(q)) * 2.2, 0.0, 1.0);
		a = floor(a * 4.0 + 0.5) / 4.0;
		ALBEDO = mix(vec3(1.0), COLOR.rgb, a * k);
	} else if (UV2.y < 1.5) {
		float a = clamp(1.0 - length(vec2(q.x * (1.15 + 0.5 * q.y), q.y * 1.05)), 0.0, 1.0);
		ALBEDO = mix(vec3(1.0), COLOR.rgb, smoothstep(0.0, 0.6, a) * k);
	} else {
		float f = max(0.0, 1.0 - length(q));
		ALBEDO = vec3(1.0) + COLOR.rgb * k * f * f;
	}
}
