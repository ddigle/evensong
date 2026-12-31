shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A picture of whole dots (MapCam.dotted) in a window where one is no whole number of px: the engine enlarges it dot by dot, so some come out a px larger than others.
// This gives each its true size: a px that an edge between two goes through has as much of either as lies in it. Every other px keeps its dot's colour.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 dots = vec2(960.0, 540.0);    // the picture in dots (Cards3D.dots)

vec3 dot_at(vec2 d, vec2 size) {    // the px over its middle has its colour
	vec3 c = texelFetch(screen, ivec2((clamp(d, vec2(0.0), dots - 1.0) + 0.5) * size), 0).rgb;
	return c * c;    // about as much light as it is
}

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE / dots;    // of a dot (px)
	vec2 at = FRAGCOORD.xy / size - 0.5;
	vec2 first = floor(at);
	vec2 past = clamp((at - first - 0.5) * size + 0.5, 0.0, 1.0);    // how much of this px lies in the dot after that
	vec3 c = mix(mix(dot_at(first, size), dot_at(first + vec2(1.0, 0.0), size), past.x),
		mix(dot_at(first + vec2(0.0, 1.0), size), dot_at(first + vec2(1.0, 1.0), size), past.x), past.y);
	COLOR = vec4(sqrt(c), 1.0);
}
