shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "zone.gdshaderinc"
#include "warned.gdshaderinc"
#include "foot.gdshaderinc"
#include "finer.gdshaderinc"
#include "halves.gdshaderinc"
// A picture standing upright, lit as one: its normal looks up and at the camera. Its half-clear px come from card_soft.
// With WITHIN (Cards3D.clear) only the inside of who is seen through, half clear, in the same light; with THROUGH (Cards3D.through) what a roof, or a trunk, hides of him, over it.
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform float sway = 0.0;
global uniform float shine;
#include "by_look.gdshaderinc"
#include "gale.gdshaderinc"
#ifdef THROUGH
// PROVISIONAL (judges, by still pictures): as he is anywhere, half clear, he stood on the roof for them; a dark shape with a pale edge is who is hidden behind it, and with
// something of his face in it he is still himself. An edge as bright down to his feet was a sticker on the roof.
uniform vec3 edge_tint = vec3(0.60, 0.68, 0.85);
const vec3 SHAPE = vec3(0.020, 0.026, 0.060);
const vec3 SHAPE_TINT = vec3(0.50, 0.56, 0.80);
const float SHAPE_SEEN = 0.35;    // so much of it is himself
const vec2 SHAPE_MUCH = vec2(0.80, 0.90);    // how much of it is drawn: inside, its edge
const float BRIEF = 1.0;    // so high over his feet (units) no grass hides him
global uniform float past_roof;    // over 0: he is behind a roof (Cards3D._look_past); 0: a trunk stands before him
uniform float by_stone = 0.0;    // over 0: what hides him is a pillar of a wide dungeon, and he is as dark as behind a roof
// PROVISIONAL (judges): what a trunk hides of him is himself, but for his feet (dots over them): dark, it parted his face in two. (It hides a sword, or an arm: right behind it
// it is cut.)
const vec2 OVER_ROOTS = vec2(6.0, 20.0);
const vec2 SHAPE_LOW = vec2(0.25, 56.0);    // of that, at his feet; and how far over them it is all of it (dots)
#endif
global uniform float folk_lift;    // more of the light for who and what stands there, not for what grows (Town3D.lift)
instance uniform vec4 cell : instance_index(0);    // x, y, w, h in px of the sheet
instance uniform float rim : instance_index(1) = 0.0;    // how much of the moon its edge catches: whoever is to be seen coming in the dark
instance uniform float there : instance_index(2) = 1.0;    // how much of it is drawn: less where someone stands behind it
instance uniform vec2 veil : instance_index(13) = vec2(1.0, 0.0);    // a foe before the player (Cards3D._veil): how much of him inside his outline is drawn, below this row of his cell (px)
instance uniform float gone : instance_index(3) = 0.0;    // a corpse: how far it has fallen to ash; below 0: how much is still wanting of who comes
instance uniform vec2 own : instance_index(5) = vec2(0.0);    // how much its own colours shine: by the night, and by whatever light (4 is foot.gdshaderinc's)
instance uniform float calm : instance_index(6) = 1.0;    // how much of the light that falls on it it takes: a player's and a heretic's less, by the lamps round him (View3D.calm)
instance uniform vec3 body : instance_index(7) = vec3(0.0);    // the light it has of itself, the same all over it: a player's in a wide dungeon (View3D.bears)
instance uniform vec3 brand : instance_index(8) = vec3(0.0);    // the red of the coal he carries at night (Embers3D): where on his picture (px of the cell), how much. Of a thing (no rim): the candle that burns on it (Cards3D._show_plain)
instance uniform vec2 turns : instance_index(10) = vec2(0.0);    // who stands on feet (Cards3D._shade): x where on the card their middle is (-0.5 .. 0.5), y 1; y -1: it throws no shadow in the sun
instance uniform float laid : instance_index(14) = 0.0;    // how far over he lies whose picture shows him lying (TallView.lies)
const float THICK = 0.12;    // PROVISIONAL (by eye): what keeps the light off the ground for him is then not his card, which stands, but lies where he is seen, so high (units)
const float OVER = 0.06;
global uniform vec3 town_sun;    // where the sun or the moon stands, on every map; the shorter, the less they turn to it (View3D._light)
const float LOW = 12.0;    // dots: what lies still and is no higher than this, a fallen leaf, is not trodden down
uniform bool many = false;    // a MultiMesh: each has its cell in its custom data, and for the cell's y (0) when it comes up, if it is new
uniform float now = 0.0;    // Decor3D's clock
uniform float fine_from = 1e6;    // from this px of the sheet on: the river village's own plants (FieldPlants) and the fine dead ones, in their own colours
uniform float clumps_to = 0.0;    // up to this one the village's, whose dots are two by two of the picture's
uniform float still_from = 1e6;    // and from this one what no wind moves nor any foot bends (Decor3D.DEAD_STILL)
instance uniform float fore : instance_index(9) = 0.0;    // this much nearer in depth alone: who stands behind a boss who is seen through (Cards3D.before_boss)
const float BEHIND = 0.1;    // PROVISIONAL (measured): the shadow map has it so far (units) behind itself, on the side away from the light: its own shadow lay on it as a net
const int FEET = 16;    // Decor3D.FEET
const vec3 ALIKE = vec3(7.0);    // PROVISIONAL (by eye, as EDGE): halves.gdshaderinc's `by`, of a clump's own colours
const float EDGE = 0.22;    // so much lighter or darker, of itself, is a leaf's brink
const float ON_FINE = 0.5;    // PROVISIONAL: so much of the coal's red falls on him where the picture is of whole dots (Embers3D.ON_FOLK): red all over, a plain one was an elite
const vec3 CANDLE = vec3(2.6, 1.46, 0.57);    // PROVISIONAL (by eye), as CANDLE_FALLS: Cards3D.CANDLELIGHT
const float CANDLE_FALLS = 400.0;    // dots, squared: half a tile from it nothing is left
uniform vec4 feet[FEET];    // who walks through the grass: x and z in the world of where they are, and of where it has not risen yet behind them
uniform int feet_n = 0;
const int LIES = 16;    // Decor3D.PRESSED
uniform vec4 lies[LIES];    // what lies in the grass: x and z in the world, and how far the grass is down there (0 .. 1)
uniform int lies_n = 0;
const float CLEAR = 0.15;    // PROVISIONAL (by eye): so far (units) before his own shadow he is lit
global uniform float folk_spared;    // how much of the sun whoever stands on feet keeps in the shade of what else stands about (View3D.SPARED)
varying flat float spared;
varying flat vec4 box;
varying float beside;    // how far from the middle of his feet (units, in the world)
varying vec3 spot;    // where in the world this dot of a MultiMesh's card is: VERTEX is where it would be before the card is turned
varying flat float root;    // how high its foot is
varying flat vec2 stands;    // the px its foot is on (of a MultiMesh too, whose NODE_POSITION_WORLD is the whole's)

const vec2 FLAKE = vec2(7.0, 5.0);    // PROVISIONAL (by eye): so wide and so high (dots) a flake is of what goes to ash. Dot by dot it was grey noise
float flakes(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + 1.0, vec2(12.99, 78.23)))) * 43758.5);
	return clamp((mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y) - 0.5) * 1.4 + 0.5, 0.0, 1.0);
}

void vertex() {
	NORMAL = normalize(vec3(0.0, 0.75, 0.66));
	float down = foot_row(VERTEX, UV, length(MODEL_MATRIX[1].xyz));
	vec3 at = MODEL_MATRIX[3].xyz;
	stands = flat_px(at);
	root = at.y + under * length(MODEL_MATRIX[1].xyz);
	box = many ? INSTANCE_CUSTOM : cell;
	float hand = as_far < 0.0 && dot(MODEL_MATRIX[0].xz, look_turn) < 0.0 ? -1.0 : 1.0;    // one that is turned over leans with the wind all the same
	bool still = many && INSTANCE_CUSTOM.x >= still_from;
	VERTEX.x += hand * (still ? 0.0 : sway) * VERTEX.y * (sin(TIME * 1.6 - at.x * 0.5 - at.z * 0.3) * (1.0 + 0.8 * gale) + mix(gale * (1.1 + 0.7 * sin(TIME * 5.3 - at.x * 0.9)), bent(at.xz, TIME) * (1.6 + 0.4 * sin(TIME * 5.3 - at.x * 0.9)), windy()));
	if (many) {
		box.y = 0.0;
		if (INSTANCE_CUSTOM.y > 0.0) {
			float k = clamp((now - INSTANCE_CUSTOM.y) / 0.5, 0.0, 1.0);
			VERTEX.y *= k * (1.0 + 0.9 * (1.0 - k) * k);    // a little over its height, and back
			VERTEX.x *= INSTANCE_CUSTOM.x < fine_from ? 1.0 : smoothstep(0.0, 0.5, k);    // a wide clump: no flat streak on the ground first
		}
		vec2 here = at.xz + flat_origin / vec2(16.0, 16.0 * ground_depth);
		bool fine = INSTANCE_CUSTOM.x >= fine_from && !still;    // a clump, wider than a tuft: it gives way from farther off, and lower, so that who stands in a bed keeps his feet
		float lean = 0.0;
		float low = 0.0;
		for (int i = 0; i < feet_n; i++) {
			vec2 back = feet[i].zw - feet[i].xy;
			float t = clamp(dot(here - feet[i].xy, back) / max(dot(back, back), 1e-4), 0.0, 1.0);
			vec2 off = here - feet[i].xy - back * t;
			float n = (1.0 - smoothstep(0.2, 1.0, length(off * (fine ? vec2(0.62, 0.55) : vec2(1.0, 0.8))))) * (1.0 - t * min(length(back), 1.0));
			lean += n * clamp(off.x / 0.3, -1.0, 1.0);    // through upright, so that no blade jumps across
			low = max(low, n);
		}
		float down_ = 0.0;
		for (int i = 0; i < lies_n; i++) {
			vec2 off = here - lies[i].xy;
			float n = (1.0 - smoothstep(0.45, 0.95, length(off))) * lies[i].z;
			lean += n * clamp(off.x / 0.3, -1.0, 1.0);
			down_ = max(down_, n);
		}
		VERTEX.y *= still ? 1.0 : 1.0 - 0.85 * down_;    // PROVISIONAL (by eye)
		VERTEX.x += clamp(lean, -1.0, 1.0) * VERTEX.y * (still ? 0.0 : fine ? 0.25 : 0.6);
		VERTEX.y *= still && INSTANCE_CUSTOM.w < LOW ? 1.0 : 1.0 - (fine ? 0.75 : 0.5) * low;
		VERTEX.x *= fine ? 1.0 - 0.65 * max(low, down_) : 1.0;    // smaller, not flat: pressed flowers lay round his feet like plates
	}
	beside = 0.0;
	spared = turns.y > 0.0 ? folk_spared : 0.0;
	vec2 turned = vec2(0.0);
	bool sunny = IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] > 0.5;    // the sun's map, not a lamp's
	float turning = turns.y * min(length(town_sun), 1.0);
	if (turns.y > 0.0) {
		if (sunny && VERTEX.x == 0.0) {    // Cards3D.unit's middle column goes over the feet
			VERTEX.x = turns.x;
			UV.x = 0.5 + turns.x;
		}
		beside = (VERTEX.x - turns.x) * dot(MODEL_MATRIX[0].xz, look_turn);
		if (sunny && VERTEX.y == 1.0) {    // the sun shines along the card, whose shadow was a thin line: his feet's row stays, and over it he turns to the sun
			vec2 to = normalize(INV_VIEW_MATRIX[2].xz + vec2(0.0, 1e-5));
			turned = ((to.y < 0.0 ? -1.0 : 1.0) * vec2(to.y, -to.x) - look_turn) * beside * turning * (1.0 - laid);
		}
	}
	if (many) {
		turned += (look_turn - vec2(1.0, 0.0)) * VERTEX.x * MODEL_MATRIX[0].x;    // each about its own foot
	}
	// nearer in depth only, so that what is drawn a little under the feet lies on the ground
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + VIEW_MATRIX * vec4(turned.x, 0.0, turned.y, 0.0);
	spot = (INV_VIEW_MATRIX * v).xyz;
	if (IN_SHADOW_PASS && !many) {    // off its own plane and not along the light, which by day runs along it: a dot of the map's breadth is enough then
		vec3 face = normalize(MODEL_MATRIX[2].xyz);
		vec3 lit = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - at;
		v.xyz -= mat3(VIEW_MATRIX) * face * BEHIND * clamp(dot(lit, face) * 20.0, -1.0, 1.0) * (sunny ? 1.0 - turning : 1.0) * (1.0 - laid);
		if (laid > 0.0) {    // along the sight to the ground behind it
			vec3 from = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
			vec3 down_there = from + (spot - from) * (from.y - root - THICK) / max(from.y - spot.y, 0.01);
			v.xyz = mix(v.xyz, (VIEW_MATRIX * vec4(down_there, 1.0)).xyz, laid);
		}
	}
	vec4 p = IN_SHADOW_PASS ? PROJECTION_MATRIX * v : as_far < 0.0 ? on_dots(PROJECTION_MATRIX, v.xyz, (VIEW_MATRIX * vec4(at, 1.0)).xyz, VIEWPORT_SIZE) : on_screen(PROJECTION_MATRIX, v.xyz);
#ifdef THROUGH
	float nearer = down + mix(THROUGH, 0.5, (spot.y - at.y) / BRIEF);    // from there up as near as he is drawn himself: at a house's corner there was a strip of neither
#else
	float nearer = 0.5 + down + fore;
#endif
	vec4 q = PROJECTION_MATRIX * vec4(v.xy, v.z + (IN_SHADOW_PASS ? 0.0 : nearer), 1.0);
	p.z = q.z / q.w * p.w;
	if (sunny && turns.y < 0.0) {    // so low that its shadow began a hand's breadth away from it: the dark under it is all it has (Cards3D._shade_plain)
		p = vec4(2.0, 2.0, 0.0, 1.0);
	}
	POSITION = p;
}


// Whether px `at` of the sheet has nothing beside it: without those a brown hound on brown stones was dots strewn about, not a hound.
bool outline(ivec2 at, ivec4 of) {
	ivec2 in_cell = at - of.xy;
	return in_cell.x < 1 || in_cell.y < 1 || in_cell.x > of.z - 2 || in_cell.y > of.w - 2
			|| texelFetch(sheet, at + ivec2(1, 0), 0).a < 0.5 || texelFetch(sheet, at - ivec2(1, 0), 0).a < 0.5
			|| texelFetch(sheet, at + ivec2(0, 1), 0).a < 0.5 || texelFetch(sheet, at - ivec2(0, 1), 0).a < 0.5;
}

// A dot of the cell `of`, or nothing: a clump goes to the edges of its cell.
vec4 beside_it(ivec2 at, ivec4 of) {
	return all(greaterThanEqual(at, of.xy)) && all(lessThan(at, of.xy + of.zw)) ? px_of(sheet, at, of) : vec4(0.0);
}


void fragment() {
	ivec2 b = ivec2(FRAGCOORD.xy / 2.0) % 4;
	float bit_of = (bayer[b.y * 4 + b.x] + 0.5) / 16.0;
	if (!IN_SHADOW_PASS && bit_of > there) {
		discard;
	}
	vec2 size = vec2(textureSize(sheet, 0));
	vec2 px = clamp(UV * box.zw, vec2(0.01), box.zw - 0.01) + box.xy;
	vec2 bare = px;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / max(fwidth(px), vec2(1e-5)), -0.5, 0.5);
	px = clamp(px, box.xy + 0.5, box.xy + box.zw - 0.5);
	vec4 c = coarse > 0.0 && !IN_SHADOW_PASS ? finer(sheet, bare, ivec4(box)) : textureLod(sheet, px / size, 0.0);
	if (many && box.x >= fine_from && box.x < clumps_to && cuts() && !IN_SHADOW_PASS) {
		ivec2 p = ivec2(floor(bare));
		vec4 up = beside_it(p - ivec2(0, 1), ivec4(box));
		vec4 down = beside_it(p + ivec2(0, 1), ivec4(box));
		c = px_of(sheet, p, ivec4(box));
		float lit = brink(c, up, down, fract(bare), ALIKE);
		c = quarter(c, up, down, beside_it(p - ivec2(1, 0), ivec4(box)), beside_it(p + ivec2(1, 0), ivec4(box)), fract(bare), ALIKE);
		c.rgb *= 1.0 + EDGE * lit;
	}
	if (many && box.x >= still_from && !IN_SHADOW_PASS) {
		c = px_of(sheet, ivec2(floor(bare)), ivec4(box));    // a leaf two dots high was gone where two rows of it were mixed
	}
	if (many && !IN_SHADOW_PASS && c.a >= 0.5 && warned(ground_behind(spot, CAMERA_POSITION_WORLD, root, flat_origin, ground_depth)) > 0.4) {
		discard;    // the grass leaves out the dots before a warning (Flat3D.signs)
	}
	bool within = veil.x < 1.0 && UV.y * box.w >= veil.y && !outline(ivec2(bare), ivec4(box));
#ifdef THROUGH
	if (c.a < 0.5) {
		discard;
	}
#elif defined(WITHIN)
	if (!within || c.a < 0.5) {
		discard;
	}
#else
	if (!IN_SHADOW_PASS && within && (look_dots > 1.5 || bit_of > veil.x)) {    // where the picture is of whole dots a net of them is seen as one: there WITHIN draws it
		discard;
	}
#endif
	if (gone != 0.0) {    // px by px, a figure of fine ones a flake at a time, the upper ones first
		vec2 bit = floor(px) - box.xy;
		float grit = fract(sin(dot(bit, vec2(12.99, 78.23))) * 43758.5);
		bool lumps = look_dots > 1.5 && as_far > 0.0 && coarse <= 0.0;
		float lump = lumps ? 0.2 * grit + 0.8 * flakes(bit / FLAKE) : grit;
		float last = mix(lump, bit.y / box.w, gone < 0.0 ? 0.7 : 0.25);    // who comes stands on his feet first: his head hung in the air before them
		if (last < abs(gone)) {
			discard;
		}
		c.rgb = mix(c.rgb, vec3(0.19, 0.17, 0.17), smoothstep(0.35, 0.0, last - gone) * clamp(gone * 6.0, 0.0, 1.0));
	}
	if (many && box.x < fine_from) {
		c.rgb = leafy(c.rgb);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	LIGHT_VERTEX = VERTEX;
	LIGHT_VERTEX += mat3(VIEW_MATRIX) * vec3(0.0, (THICK + OVER) * laid, 0.0);    // all of him over what lies there
	float turning = turns.y * min(length(town_sun), 1.0);
	if (turning > 0.0) {    // his own shadow stands turned to the sun over his feet: he is lit as if just before it, on the same ray, where all else shades him from
		// the sun as it did. The lamps light him there too: hence View3D._light
		vec3 to = normalize(town_sun);
		float level = max(length(to.xz), 0.2);
		LIGHT_VERTEX += mat3(VIEW_MATRIX) * to * (max(-beside * dot(to.xz, look_turn), 0.0) / (level * level) * (1.0 - laid) + CLEAR) * turning * (2.0 - turning);
	}
	ALBEDO = c.rgb * under_clouds(stands) * calm * (many || sway > 0.0 ? 1.0 : folk_lift);
	float glows = sway > 0.0 ? 0.0 : 1.0 - smoothstep(0.01, 0.04, abs(c.a - 0.9));    // glow_mark.gdshader's
	EMISSION = c.rgb * (zone_light(stands) + glows * shine);
	EMISSION += c.rgb * (1.0 - glows) * (own.x * smoothstep(1.0, 1.9, shine) + own.y + body);
	if (rim > 0.0 && c.a >= 0.5) {
		vec2 here = floor(px) + 0.5;
		float open = step(textureLod(sheet, (here - vec2(0.0, 1.0)) / size, 0.0).a, 0.5) + 0.7 * step(textureLod(sheet, (here + vec2(1.0, 0.0)) / size, 0.0).a, 0.5);
		vec2 off = (here - box.xy - brand.xy) * (as_far > 0.0 && coarse <= 0.0 ? 0.25 : 1.0);    // Cards3D.FINE: a figure of his own
		float much = brand.z * (as_far > 0.0 ? ON_FINE : 1.0);
		float red = much * exp(-dot(off, off) / 260.0);    // on his edge it goes farther than on his robe
		EMISSION += mix(vec3(0.42, 0.48, 0.66), vec3(3.2, 0.30, 0.14), red) * min(open, 1.0) * rim * smoothstep(1.0, 1.9, shine);
		EMISSION += vec3(0.60, 0.05, 0.03) * (0.06 + dot(c.rgb, vec3(0.3, 0.6, 0.1))) * much * exp(-dot(off, off) / 70.0) * smoothstep(1.0, 1.9, shine);
	}
	else if (brand.z > 0.0 && c.a >= 0.5) {    // it lights what it stands on and none of the ground: a bright round of that is a safe place
		vec2 off = floor(px) + 0.5 - box.xy - brand.xy;
		EMISSION += c.rgb * CANDLE * brand.z * exp(-dot(off, off) / CANDLE_FALLS) * smoothstep(0.4, 1.9, shine);
	}
#ifdef THROUGH
	bool edge = outline(ivec2(bare), ivec4(box));
	float over_feet = ((1.0 - under) - UV.y) * box.w * (coarse > 0.0 ? 4.0 : 1.0);
	float himself = past_roof + by_stone > 0.0 ? 0.0 : 1.0;
	ALBEDO *= himself;    // the rest by no light: it is a sign
	EMISSION = mix(edge ? edge_tint : mix(SHAPE, c.rgb * SHAPE_TINT, SHAPE_SEEN), EMISSION, himself);
	ALPHA = himself > 0.0 ? smoothstep(OVER_ROOTS.x, OVER_ROOTS.y, over_feet) : (edge ? SHAPE_MUCH.y : SHAPE_MUCH.x) * mix(SHAPE_LOW.x, 1.0, smoothstep(0.0, SHAPE_LOW.y, over_feet));
#elif defined(WITHIN)
	ALPHA = veil.x;
#else
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
}

// The engine's own (diffuse_lambert_wrap), but for what `spared` keeps of the sun.
void light() {
	float open = LIGHT_IS_DIRECTIONAL ? mix(ATTENUATION, 1.0, spared) : ATTENUATION;
	float wrap = (1.0 + ROUGHNESS) * (1.0 + ROUGHNESS);
	DIFFUSE_LIGHT += LIGHT_COLOR * (max((dot(NORMAL, LIGHT) + ROUGHNESS) / wrap, 0.0) / PI * open);
}
