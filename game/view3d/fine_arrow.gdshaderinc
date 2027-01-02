#include "zone.gdshaderinc"
#include "by_look.gdshaderinc"
#ifdef FLIES
#include "fine_tail.gdshaderinc"
#endif
#if defined(FLIES) || defined(LIES)
global uniform float look_sine;    // MapCam.sine
#endif
#ifdef LIES
const float LIT = 1.5;    // so much lighter is what lies than what flies: that shines by itself. PROVISIONAL (by eye)
#endif
// Stuck3D's arrows and all else that flies, through a camera whose picture is of whole dots (MapCam.dotted), dot for dot (ShotArt's "fine", four dots to a px of
// the game). INSTANCE_CUSTOM: which cell of it, and of one that stands (a row for what it is, a column for its way): how much of it is there, how light it is,
// and how far from its middle toward its point it shows (px): the rest is in what it struck. With FLIES those in the air: solid as a card is, so that what lies
// on the floor behind one is not drawn over it (DeepWarn), and bright as one (card.gdshader); of these it is how far it has flown (dots), which way (radians, in
// the picture), and what it leaves behind it (Stuck3D.Trail).
#ifdef BURNS
// Flames3D's fire, bright as what flies; of INSTANCE_CUSTOM the cell, the crystal whose hue it has (0: its own), and of a candle on a card that is dot for dot
// (foot.gdshaderinc, on_dots) how far over its foot its middle is (dots, to the right and up): it goes to its dot from there as the card does, or it would be
// beside its wick toward the picture's edges, where what is higher is nearer.
const float COLUMNS = 16.0;
uniform vec3 hues[3];    // CrystalLight.COLOURS'
uniform vec3 cores[3];

// As CrystalLight.flame, which reckons with the colours as they are written: as bright as it was, and as pale.
vec3 hued(vec3 c, int by) {
	vec3 s = pow(c, vec3(1.0 / 2.2));
	float most = max(max(s.r, s.g), max(s.b, 1e-4));
	return pow(mix(cores[by], hues[by], 1.0 - min(min(s.r, s.g), s.b) / most) * most, vec3(2.2));
}
#elif defined(SPLASHES)
const float COLUMNS = 8.0;    // Splash3D's: INSTANCE_CUSTOM is the cell, how high the ground is that it lies on (units), and whether it is seen the other way round
#else
const float COLUMNS = 32.0;    // ShotArt.DIRS
#endif
uniform sampler2D fine : source_color, filter_nearest, repeat_disable;
uniform float dots = 4.0;    // MapCam.DOTS_PX
uniform float reach = 1.5;    // from its middle to its edge (units)
global uniform float shine;
global uniform float folk_lift;    // more of the light for who and what stands there (Town3D.lift)
varying flat vec2 middle;
varying vec2 behind;    // px of the floor one sees it before
varying flat vec4 own;
varying flat vec2 stands;    // the px it stands on
#ifdef SPLASHES
uniform float spills = 0.0;    // 1: what ran out of it, all that is green, is not drawn here but lies on the ground (fine_spilt.gdshader)
#endif
#ifdef BURNS
#include "gale.gdshaderinc"
const float WICK = 20.0;    // dots: Flames3D.FOOT
varying flat float blown;    // how far the wind bends it: not a stick in the air (Flames3D.THROWN), nor a lamp's cup
#endif

void vertex() {
	own = INSTANCE_CUSTOM;
	stands = flat_px(MODEL_MATRIX[3].xyz);
#ifdef LIES
	float nearer = 0.1;    // whoever stands among them, and what fell there, is before all but those well in front of them
#elif defined(SPILT)
	float nearer = 0.24;    // as what lies on the ground: under a sign (deep/warn.gdshaderinc, 0.26) and under the shoes of who stands in it
#else
	float nearer = 0.5;    // in depth alone, as every card: or whom it flies from, and the face it is in, would hide it
#endif
#if defined(FLIES) || defined(LIES)
	// as foot.gdshaderinc: what is seen of it below the ground it is over (its tail, as it flies up the picture) has the depth of the ground there
#ifdef SPLASHES
	float ground = own.y;
#else
	float ground = 0.0;
#endif
	if (abs(VERTEX.y) < 1e-4) {    // the middle row goes to where the ground is
		VERTEX.y = clamp((ground - MODEL_MATRIX[3].y) / length(MODEL_MATRIX[1].xyz), -reach, 0.0);
	}
	float under_it = ground - (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
#ifdef SPILT
	nearer += under_it / look_sine;    // and so is what is seen over its middle: the ground behind that
#else
	nearer += max(under_it, 0.0) / look_sine;
#endif
#endif
	vec4 m = PROJECTION_MATRIX * VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle = floor((m.xy / m.w * 0.5 + 0.5) * VIEWPORT_SIZE);
#ifdef BURNS
	float by = floor(TIME * 10.5) / 10.5;    // as often as its pictures change
	blown = (own.x > 7.5 && own.x < 15.5) || own.x > 79.5 ? 0.0 : windy() * bent(MODEL_MATRIX[3].xz, by) * (1.0 + 0.25 * sin(by * 7.0 + MODEL_MATRIX[3].x * 3.0));
	if (own.w > 0.5) {
		vec3 foot = MODEL_MATRIX[3].xyz - (vec3(look_turn.x, 0.0, look_turn.y) * own.z + vec3(0.0, own.w / sqrt(1.0 - look_sine * look_sine), 0.0)) / (dots * 16.0);
		vec4 f = PROJECTION_MATRIX * VIEW_MATRIX * vec4(foot, 1.0);
		middle = floor((f.xy / f.w * 0.5 + 0.5) * VIEWPORT_SIZE + 0.5) + own.zw * sign(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
	}
#endif
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.xz -= INV_VIEW_MATRIX[2].xz * at.y / INV_VIEW_MATRIX[2].y;
	behind = flat_px(at);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + nearer, 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}

void fragment() {
	ivec2 size = textureSize(fine, 0);
	int cell = size.x / int(COLUMNS);
	ivec2 d = ivec2(floor(FRAGCOORD.xy) - middle);
#ifdef SPLASHES
	d.x = own.z > 0.5 ? -1 - d.x : d.x;
#endif
#ifdef BURNS
	float over_wick = max(WICK - float(d.y), 0.0) * blown;    // PROVISIONAL (by eye): each row of its dots is moved with the wind, the upper ones farther, and it is lower for it
	d -= ivec2(floor(vec2(over_wick * (0.12 + 0.007 * (WICK - float(d.y))), over_wick * 0.12) + 0.5));
#endif
	bool off = min(d.x, d.y) < -cell / 2 || max(d.x, d.y) >= cell / 2;
	vec4 c = off ? vec4(0.0) : texelFetch(fine, d + cell / 2 + ivec2(int(mod(own.x, COLUMNS)), int(own.x / COLUMNS)) * cell, 0);
#ifdef BURNS
	if (own.y > 0.5) {
		c.rgb = hued(c.rgb, int(own.y + 0.5) - 1);
	}
#endif
#if defined(FLIES) && !defined(BURNS)
	bool line = c.a > 0.1 && (int(own.w + 0.5) == 5 || int(own.w + 0.5) == 7) && c.g < 0.06;    // the dark one round what a root spat: it runs into its slime, with none between them
	if (own.w > 0.5 && (c.a < 0.1 || line)) {
		vec4 t = tail(int(own.w + 0.5), vec2(d) + 0.5, own.z, own.y);
		c = line && t.a < 0.1 ? c : t;
	}
#endif
#if !defined(FLIES) && !defined(LIES)
	float way = mod(own.x, COLUMNS) / COLUMNS * TAU;
	if (dot(vec2(d) + 0.5, vec2(cos(way), sin(way))) > own.w * dots) {
		discard;
	}
#endif
	if (c.a < 0.1) {
		discard;
	}
#ifdef SPILT
	if (c.g <= c.r) {
		discard;
	}
#elif defined(SPLASHES)
	if (spills > 0.5 && c.g > c.r) {
		discard;
	}
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(0.66 * -look_turn.y, 0.75, 0.66 * look_turn.x, 0.0)).xyz);    // as card.gdshader's, however it is turned
#ifdef FLIES
	ALBEDO = c.rgb * under_clouds(stands) * folk_lift;
	EMISSION = c.rgb * (zone_light(stands) + shine);
#ifdef UNDER
	ALPHA = c.a;    // after all that is solid, and no depth of its own
#endif
#elif defined(LIES)
	ALBEDO = c.rgb * LIT * under_clouds(stands);
	EMISSION = c.rgb * LIT * zone_light(stands);
	ALPHA = c.a * (1.0 - warned(behind));
#else
	ALBEDO = c.rgb * own.z * under_clouds(stands);
	EMISSION = c.rgb * own.z * zone_light(stands);
	ALPHA = own.y * c.a * (1.0 - warned(behind));
#endif
}
