shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// What would be put down here (Ghost3D): every other px of its picture, gold-edged colours of its own where it may stand, deep red where not.
uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform float fine = 1.0;    // solid.gdshader's
uniform float refused = 0.0;
varying vec3 facing;

void vertex() {
	facing = NORMAL;
}

void fragment() {
	vec2 px = floor(UV * vec2(textureSize(atlas, 0)));
	vec4 c = texelFetch(atlas, ivec2(px), 0);
	vec2 check = floor(px / fine);
	if (c.a < 0.5 || mod(check.x + check.y, 2.0) > 0.5) {
		discard;
	}
	float side = 0.72 + 0.28 * max(facing.y, 0.0) + 0.14 * max(facing.z, 0.0);    // so that its shape reads without light
	float grey = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c.rgb, vec3(0.31, 0.025, 0.025) * (0.6 + 1.5 * grey), refused) * COLOR.r * side;
}
