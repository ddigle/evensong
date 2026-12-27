shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, diffuse_lambert_wrap;
// Drips3D: a damp spot on a dungeon's floor and the drop that falls on it again and again (the rings, the splash). All of it goes by TIME, in whole px.
// UV2.x is the part: 0 the spot, 1 the drop, 2.. the splash. INSTANCE_CUSTOM: where in its round it begins, the round's length (s), its size, its turn.
const float FALL = 0.5;     // s
const float RINGS = 0.9;
const float SPLASH = 0.32;
const float HIGH = 5.2;     // units
uniform sampler2D signs : source_color, filter_nearest, repeat_disable;    // Flat3D.signs, as ground.gdshader has it: water never hides a warning
uniform vec2 flat_at;
uniform vec2 flat_size;
global uniform float ground_depth;    // Ground3D.A
global uniform float look_sine;    // MapCam.sine
varying flat vec4 own;
varying vec2 world_px;
varying flat float since;   // s since the drop met the floor (below 0: not yet)
varying vec2 at;            // px from the spot's middle
varying flat float part;

void vertex() {
	own = INSTANCE_CUSTOM;
	part = UV2.x;
	since = mod(TIME + own.x * own.y, own.y) - FALL;
	at = VERTEX.xz * vec2(16.0, 16.0 * ground_depth);
	world_px = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz * vec2(16.0, 16.0 * ground_depth);
	if (part > 0.5) {
		vec3 mid = vec3(0.0);
		float show = 0.0;
		vec2 size = vec2(1.0);
		if (part < 1.5) {
			float k = (since + FALL) / FALL;
			mid.y = HIGH * (1.0 - k * k) + 0.06;
			show = step(k, 1.0);
			size = vec2(1.0, 2.0 + 3.0 * k);    // it draws out as it falls
		} else {
			float k = since / SPLASH;
			float a = (part - 2.0) * 1.5708 + own.w * 6.283;
			mid = vec3(cos(a), 0.0, sin(a)) * k * 0.42;
			mid.y = 1.5 * k * (1.0 - k) + 0.05;
			show = step(0.0, k) * step(k, 1.0);
		}
		VERTEX = mid + (INV_VIEW_MATRIX[0].xyz * UV.x * size.x + INV_VIEW_MATRIX[1].xyz * UV.y * size.y) * show / 16.0;    // an instance never turns
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (part > 0.5) {
		ALBEDO = vec3(0.7, 0.86, 0.95);
		EMISSION = vec3(0.1, 0.15, 0.19);
		ROUGHNESS = 0.3;
	} else {
		vec2 p = floor(at) + 0.5;
		float turn = own.w * 6.283;
		float a = atan(p.y * 1.5, p.x);
		float far = length(p * vec2(1.0, max(1.45 * (look_sine / ground_depth), 1.0)));    // as flat as it is drawn in the flat game's px, or round where they lie deeper
		float edge = own.z * (1.0 + 0.16 * sin(a * 3.0 + turn) + 0.1 * sin(a * 5.0 - turn * 2.0));
		if (far > edge) {
			discard;
		}
		float k = since / RINGS;
		float ring = 0.0;
		if (k > 0.0 && k < 1.0) {
			float r = k * own.z * 1.15;
			ring = (step(abs(far - r), 0.75) + 0.6 * step(abs(far - r * 0.5), 0.7) * step(0.25, k)) * (1.0 - k);
		}
		// wet stone: darker than the floor, a pale line where the light lies on the water's far edge, a glint that wanders with it
		float rim = step(edge - 1.0, far);
		float gleam = step(edge - 2.1, far) * (1.0 - rim) * step(p.y, -0.2 * edge) * step(-0.75, sin(p.x * 1.7 + turn * 3.0 + floor(TIME * 1.5)));
		gleam = max(gleam, step(length((p - vec2(-0.3, 0.2) * edge) * vec2(0.5, 1.0)), 0.6) * 0.7);
		float pale = clamp(max(ring, gleam * 0.42), 0.0, 1.0);
		ALBEDO = mix(vec3(0.03, 0.04, 0.052), vec3(0.62, 0.76, 0.84), pale);
		EMISSION = vec3(0.05, 0.075, 0.1) * pale;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ALPHA = mix(0.66, 0.95, pale) * (1.0 - 0.5 * rim) * (1.0 - textureLod(signs, (floor(world_px) + 0.5 - flat_at) / flat_size, 0.0).a);
		ROUGHNESS = 0.2;
		SPECULAR = 0.6;
	}
}
