shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://view3d/zone.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
#include "zone_rim.gdshaderinc"
// From dusk to dawn, in the look of whole dots: the land on which the altar's safe zone ends is lit in its own colours, as the open land is (ground.gdshader), under what lies on it.
// laid.gdshader, whose next pass this is, can only add light.
const vec3 GAIN = vec3(5.0, 3.9, -1.0);    // of zone_light()'s red: less blue than there was, or the night's blue stays as it is. PROVISIONAL (by eye and by how far the edge stands out of soil, grass and stone)
const vec3 GAIN_MORE = vec3(5.0, 3.0, 0.5);    // and so much more under a closed sky, when there is less to light: twice the same made the sand yellow
uniform float nearer = 0.12;    // as laid.gdshader's
global uniform float overcast;    // View3D._set_sky

void vertex() {
	high = VERTEX.y;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + nearer, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = rim_lights() > 0.0 ? p : vec4(3.0, 3.0, 3.0, 1.0);    // none by day
}

void fragment() {
	vec2 cell = floor(UV);
	float ends = zone_crumbs(cell).r * rim_at(cell) * rim_lights();
	if (ends < 0.004) {
		discard;
	}
	ALBEDO = vec3(1.0) + (GAIN + GAIN_MORE * overcast) * ends;
}
