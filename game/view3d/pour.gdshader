shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
// Pour3D: a drop is a line of whole dots, one wide, on its own dot of the picture. INSTANCE_CUSTOM.x: how many high, y: how light it is (0 .. 1), z: how far (units) toward
// the camera it is drawn.
const vec3 DEEP = vec3(0.20, 0.46, 0.70);    // linear; PROVISIONAL (by eye): Debris3D.WATER's blue, and what shines on it
const vec3 SHINE = vec3(0.62, 0.84, 0.95);
varying flat vec2 foot;    // the dot it stands on
varying flat vec2 drop;    // INSTANCE_CUSTOM's first two
varying flat vec2 stands;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	drop = INSTANCE_CUSTOM.xy;
	stands = flat_px(at);
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	vec4 near = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(0.0, 0.0, INSTANCE_CUSTOM.z, 0.0));
	VERTEX = vec3(0.0);    // lit as where it is
	foot = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
	float up = sign(PROJECTION_MATRIX[1][1]);    // the picture may be drawn upside down
	POSITION = vec4((foot + 0.5 + vec2(UV.x - 0.5, up * ((1.0 - UV.y) * drop.x - 0.5))) / VIEWPORT_SIZE * 2.0 - 1.0, near.z / near.w, 1.0);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.66 * -look_turn.y, 0.75, 0.66 * look_turn.x, 0.0)).xyz);    // as card.gdshader's
	vec3 c = mix(DEEP, SHINE, step(0.55, drop.y));
	ALBEDO = c * under_clouds(stands);
	EMISSION = c * (zone_light(stands) + 0.06);
}
