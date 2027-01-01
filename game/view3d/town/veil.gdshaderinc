#ifndef TOWN_VEIL
#define TOWN_VEIL
#include "fade.gdshaderinc"
#ifndef HOUSE_BESIDE
#define HOUSE_BESIDE 0.10    // how far (units) before a house's wall what is asked about still belongs to it
#endif
varying flat float veil_b;    // how far the window about the player is open, 0 .. 1; 2 more: this is a part of the very building the player is behind; 4 more for each building up to the one that it is a part of
const float WX[10] = float[10](2.00, -24.50, 11.50, 15.00, 19.50, 23.00, -14.50, 13.50, 18.50, -2.00);    // chapel, farmhouse, inn, inn_wing, smithy, forge, windmill, house_w, house_e, the bell tower: middle of the foot
const float WZ[10] = float[10](-6.70, 0.00, -2.90, -1.35, -2.90, -2.70, -11.20, -14.00, -14.60, -12.50);
const float WW[10] = float[10](2.50, 1.93, 1.93, 1.54, 1.93, 1.50, 2.10, 1.93, 1.93, 1.10);    // half its breadth, half its depth
const float WD[10] = float[10](2.00, 1.54, 1.54, 1.93, 1.54, 1.30, 2.10, 1.54, 1.54, 0.98);
const float WG[10] = float[10](0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 1.20, 1.20, 1.20, 1.20);
const float WT[10] = float[10](4.90, 3.75, 3.91, 3.99, 3.73, 2.60, 8.40, 5.20, 4.96, 6.30);
const vec2 WINDOW_ = vec2(1.02, 1.08);    // half as wide and as high as the open window, units at the player's place
// Where the picture is of whole dots: his own size and a little. PROVISIONAL (judges): the round one took the ridge, the chimney and the bell with it, though none of them was before him.
const vec2 WINDOW_HIS = vec2(0.66, 0.93);
#define WINDOW_OPEN (look_dots > 1.5 ? WINDOW_HIS : WINDOW_)
const float WINDOW_EDGE = 0.10;
#define TAN_ (LOOK_FROM.y / length(LOOK_FROM.xz))
// of the camera's tilt
// Building `i`: x = how far the thing itself, if it is `his`, has melted (a roof that would only lie along the picture's lower edge or across its lower middle), y = how far the window is open
vec2 house_seen(int i, bool his) {
	Foot f = foot_of(vec2(WX[i], WZ[i]) - FEET.xz, vec2(WW[i], WD[i]));
	vec2 k = vec2(0.0);
	if (f.enters < -0.4) return k;
	if (his && f.enters > 0.0) k.x = max(k.x, smoothstep(-0.35, 0.15, f.front - PLAY_EDGE.x - PLAY_EDGE.y * (mix(WG[i], WT[i], 0.45) - FEET.y)));
	if (his && f.enters > 0.0 && FEET.y - WG[i] > 0.9) k.x = max(k.x, smoothstep(5.0, 6.4, f.aside));
	float hides = WT[i] - FEET.y - (f.enters + f.leaves) * 0.5 * TAN_;    // so much of the player's own height lies behind the ridge
	float before_ = (1.0 - smoothstep(f.wide - 0.05, f.wide + 0.60, f.aside)) * smoothstep(-0.35, 0.10, f.enters);
	k.y = before_ * smoothstep(0.05, 0.60, hides);
	if (his) k.x = max(k.x, before_ * smoothstep(-0.25, 0.20, -hides));
	return k;
}
vec2 house_veil(mat4 m, vec3 v) {
	vec3 w = (m * vec4(v, 1.0)).xyz;
	vec2 k = vec2(0.0);
	float own_ = 0.0;
	float which_ = 0.0;
	bool alone_ = false;
	for (int i = 0; i < 10; i++) { alone_ = alone_ || distance(m[3].xz, vec2(WX[i], WZ[i])) < 0.3; }
	for (int i = 0; i < 10; i++) {
		bool his = alone_ ? distance(m[3].xz, vec2(WX[i], WZ[i])) < 0.3 : abs(w.x - WX[i]) < WW[i] + 0.35 && abs(w.z - WZ[i]) < WD[i] + (w.y > WG[i] + 1.6 ? 0.50 : HOUSE_BESIDE);
		if (i == 9 && !his) continue;    // the tower: nothing but its own parts, for it may not have been built yet
		vec2 one_ = house_seen(i, his);
		k = max(k, one_);
		if (his && one_.y > 0.02) { own_ = 2.0; }
		if (his) { which_ = float(i + 1); }
	}
	return k + vec2(0.0, own_ + 4.0 * which_);
}
// 1 = this place lies over the player in the picture and before the player, 0 = beside or behind the player
float house_near(vec3 p, vec3 eye, float open_) {
	open_ = mod(open_, 4.0);
	bool own_ = open_ > 1.5;
	open_ -= own_ ? 2.0 : 0.0;
	// Turned, the player stands by a corner of the back wall: its posts, a little farther than the player, were left standing alone in the window.
	if (open_ < 0.02 || by_look(p.xz - FEET.xz).y < (own_ && look_turn.y != 0.0 ? -2.0 : 0.04)) return 0.0;
	vec3 mid_ = FEET + vec3(0.0, 0.80, 0.0);
	vec3 way = p - eye;
	vec3 at_ = eye + way * dot(mid_ - eye, LOOK_FROM) / min(dot(way, LOOK_FROM), -0.001) - mid_;
	vec3 up_ = vec3(look_turn.y * LOOK_FROM.y, length(LOOK_FROM.xz), -look_turn.x * LOOK_FROM.y);
	vec2 q = vec2(dot(at_.xz, look_turn), dot(at_, up_)) / WINDOW_OPEN;
	return clamp((open_ * (1.0 + WINDOW_EDGE) - length(q)) / WINDOW_EDGE, 0.0, 1.0);
}
// The stall between the field and the square: from the turned look its awning lies over the field's two near beds and over who stands between it and them. For who works there it
// goes; posts, boards and goods stay, and the awning's shade. Not for the row where the merchant is, nor beyond: each who came to buy saw a stall without a roof.
const vec4 STALL = vec4(9.0, 1.9, 1.8, 1.6);    // middle, and half its breadth and depth
const float AWNING = 1.32;    // the stall's cloth begins so high
const vec4 FIELD = vec4(7.575, 0.05, 1.725, 1.35);    // the cells from which it goes, likewise
float awning_gone(vec3 w) {
	if (look_turn.y == 0.0 || w.y < AWNING || any(greaterThan(abs(w.xz - STALL.xy), STALL.zw))) return 0.0;
	vec2 off = abs(FEET.xz - FIELD.xy) - FIELD.zw;
	return 1.0 - smoothstep(0.0, 0.6, max(off.x, off.y));
}
// What stands on a building's roof, a chimney or the chapel's bell: middle (x, z), the roof's height there, its top; 0 = it has none. RUNS_: how steeply that roof rises with z,
// for a chimney goes down to the roof itself: cut level, the slope uphill of it went with it and left a square hole.
const vec4 TALL_[10] = vec4[10](vec4(2.41, -6.07, 4.05, 5.50), vec4(-22.92, -0.48, 3.29, 4.53), vec4(12.44, -2.36, 3.47, 4.19), vec4(0.0), vec4(18.53, -3.19, 3.57, 4.38), vec4(22.33, -3.27, 3.08, 3.70), vec4(0.0), vec4(14.54, -14.35, 4.94, 5.76), vec4(17.37, -14.12, 4.61, 5.46), vec4(0.0));
const float RUNS_[10] = float[10](0.0, 0.86, -1.03, 0.0, 1.02, -0.35, 0.0, 1.15, -0.97, 0.0);
const vec4 STANDS = vec4(0.30, 0.48, 0.40, 0.38);    // half as thick as a shaft; as its cap, and from so far below its top; what of it is reckoned for the picture
const vec2 HIM = vec2(0.40, 0.90);    // PROVISIONAL (by eye): half as wide and as high as the player and a little: what stands there is before him
// Where the picture is of whole dots: how far it is gone, with `rise` more above it (its smoke). All of it or none: the window left its upper end in the air, and where the roof
// no longer hides the player it still stood before his face. It sinks as he comes up to it. `open_`: as in house_near.
float tall_goes(float open_, float rise) {
	int i = int(open_ / 4.0) - 1;
	if (i < 0 || TALL_[i].w <= 0.0 || by_look(TALL_[i].xy - FEET.xz).y < 0.04) return 0.0;
	open_ = mod(open_, 4.0);
	open_ -= open_ > 1.5 ? 2.0 : 0.0;
	vec3 up_ = vec3(look_turn.y * LOOK_FROM.y, length(LOOK_FROM.xz), -look_turn.x * LOOK_FROM.y);
	vec3 low_ = vec3(TALL_[i].x, TALL_[i].z, TALL_[i].y) - FEET - vec3(0.0, 0.80, 0.0);
	float from_ = dot(low_, up_);
	vec2 q = vec2(max(abs(dot(low_.xz, look_turn)) - STANDS.w, 0.0), clamp(0.0, from_, from_ + (TALL_[i].w - TALL_[i].z + rise) * up_.y));
	return 1.0 - smoothstep(1.0, 1.25, length(q / mix(HIM, WINDOW_OPEN * (1.0 + 0.5 * WINDOW_EDGE), clamp(open_, 0.0, 1.0))));
}
// PROVISIONAL (by eye): what is left of the light of a wall or a roof just where it is cut.
const float SAWN = 0.3;
const vec2 GOES = vec2(0.3, 0.7);    // PROVISIONAL (by eye): between these of veil_k a house goes: in a few steps, for one who stops in them looks into an empty house without a roof
// Where the picture is of whole dots: how many of them the point `w` lies within what is left out (below 0: so many before it). By a net of dots a roof's edge was worm-eaten,
// and a house that gives way a grey gauze. So the window has a clean edge, a house goes from its ridge down, and the stall's cloth is drawn aside.
float house_out(vec3 w, vec3 eye) {
	int i = int(veil_b / 4.0) - 1;
	float roof_ = i < 0 ? 0.0 : TALL_[i].z + RUNS_[i] * (w.z - TALL_[i].y);
	bool tall_ = i >= 0 && TALL_[i].w > 0.0 && w.y > roof_ + 0.03 && w.y < TALL_[i].w + 0.1 && all(lessThan(abs(w.xz - TALL_[i].xy), vec2(i == 0 || w.y > TALL_[i].w - STANDS.z ? STANDS.y : STANDS.x)));
	float out_ = tall_ ? (w.y - mix(TALL_[i].w + 0.2, roof_, tall_goes(veil_b, 0.0))) * 64.0 * length(LOOK_FROM.xz) : (house_near(w, eye, veil_b) - 0.5) * WINDOW_EDGE * WINDOW_OPEN.x * 64.0;
	if (veil_k > GOES.x && i >= 0) { out_ = max(out_, (w.y - mix(WT[i] + 1.0, WG[i] - 0.1, smoothstep(GOES.x, GOES.y, veil_k))) * 64.0 * length(LOOK_FROM.xz)); }
	float cloth = awning_gone(w);
	if (cloth > 0.0) { out_ = max(out_, (cloth * 2.1 * STALL.z - (w.x - STALL.x + STALL.z)) * 64.0); }
	return out_;
}
// What is left of the light of the dot at `v` (the eye's space): 0 = it is left out, so that the player behind it shows.
float house_left(vec3 v, mat4 inv, vec2 px) {
	if ((veil_k < 0.02 && mod(veil_b, 4.0) < 0.02 && look_turn.y == 0.0) || dot(inv[2].xyz, LOOK_FROM) < 0.995) return 1.0;    // only for the play camera's own look: shadows stay
	vec3 w = (inv * vec4(v, 1.0)).xyz;
	if (look_dots > 1.5) {
		float out_ = house_out(w, inv[3].xyz);
		return out_ > 0.0 ? 0.0 : out_ > -1.0 ? SAWN : 1.0;
	}
	float k = max(max(veil_k, awning_gone(w)), house_near(w, inv[3].xyz, veil_b));    // (which is 0 where no window is open)
	return k > 0.02 && k > fract(52.9829 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) * 0.98 ? 0.0 : 1.0;
}
// How far what has no edge of its own (smoke, a lamp's light) is gone with its house.
float house_goes(float k) { return look_dots > 1.5 ? smoothstep(GOES.x, GOES.y, k) : k; }
float house_gone(vec3 p, vec3 eye, float k, float b) { return max(house_goes(k), house_near(p, eye, b)); }
// The same of a chimney's smoke: it goes with its chimney. PROVISIONAL (by eye): so much of it (units) counts as the chimney does.
float smoke_gone(vec3 p, vec3 eye, float k, float b) { return look_dots > 1.5 ? max(house_goes(k), tall_goes(b, 1.2)) : house_gone(p, eye, k, b); }
#endif
