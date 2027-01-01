shader_type spatial;
render_mode blend_mul, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled, specular_disabled;
#include "res://view3d/zone.gdshaderinc"
#include "res://view3d/by_look.gdshaderinc"
#include "zone_rim.gdshaderinc"
// From dusk to dawn, in the look of whole dots: the land on which the altar's safe zone ends is lit in its own colours, as the open land is (ground.gdshader), under what lies on it.
// laid.gdshader, whose next pass this is, can only add light.
const vec3 GAIN = vec3(5.0, 3.9, -1.0);    // of zone_light()'s red: less blue than there was, or the night's blue stays as it is. PROVISIONAL (by eye and by how far the edge stands out of soil, grass and stone)
const vec3 GAIN_MORE = vec3(5.0, 3.0, 0.5);    // and so much more under a closed sky, when the moon lights less: twice the same made the sand yellow
const vec3 LAMPS = vec3(0.35, 0.65, 0.2);    // PROVISIONAL (by eye): from so much of a lamp's light on, and from so much on no more than this share. Sand beside one is bright as it is: lit as dark soil is it burnt out
uniform float nearer = 0.12;    // as laid.gdshader's
global uniform float overcast;    // View3D._set_sky
varying vec3 more;    // by so much the land is lit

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
	more = (GAIN + GAIN_MORE * overcast) * ends;
	ALBEDO = vec3(1.0);
	EMISSION = vec3(1.0) + more;
}

void light() {    // beside a lamp little of it is left
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT = (more + DIFFUSE_LIGHT) * mix(1.0, LAMPS.z, smoothstep(LAMPS.x, LAMPS.y, ATTENUATION * LIGHT_COLOR.r / PI)) - more;
	}
}
