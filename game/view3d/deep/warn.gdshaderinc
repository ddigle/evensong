// What a fight writes on a wide dungeon's floor (DeepWarn). INSTANCE_CUSTOM = shape (DeepSign.Shape), filled 0..1, size, second size; COLOR = way (rg), length, strength.
#include "res://view3d/by_look.gdshaderinc"
uniform vec3 tone : source_color = vec3(1.0, 0.16, 0.50);
uniform vec3 pale : source_color = vec3(1.0, 0.86, 0.93);
uniform vec3 ring : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 prayer : source_color = vec3(1.0, 0.74, 0.28);
uniform float burn = 1.45;
// Over the light of the skills' pictures (lit 0..1, CastFx.lit) a sign hides this much of it, or its tint would drown in five players' gold; of bare
// stones `bare`, much from a floor in warm lamplight, where the tint drowned too, and little from one in the shade. Never both.
// That dark is a pass of its own (warn_under.gdshader), once wherever a sign lies, and all their light goes over it: where two of them cross neither darkens
// the other, and the floor there is no darker than under one.
uniform float lit = 0.0;
uniform float hides = 0.92;    // PROVISIONAL (by eye)
uniform float bare = 0.75;    // PROVISIONAL (measured: desk-check crowd/faint.gd)
// The tint of a wide sign takes the floor's own drawing (DeepLook.under_signs): the dark leaves so little of it that such a sign was one flat colour. None of it
// in the dark, which is laid only once and has to be the same whoever comes first; and none in a small sign, where a dark joint under the part that is full
// made it look like the part that is not (DeepWarn.STONES_FROM).
uniform sampler2D paint : source_color, filter_nearest, repeat_enable;
uniform sampler2D shape : filter_nearest, repeat_enable;
uniform sampler2D ask : filter_linear, repeat_disable;
uniform vec2 size = vec2(64.0, 48.0);
uniform float paving = 0.17;    // how light the paving is on the whole
uniform float pools = 0.0;
uniform float grain = 0.8;    // 0 none .. 1 as the stones are; none about to land, when all of it is to light up. PROVISIONAL (by eye and measured: crowd/grain.txt)
uniform float wide = 2.1;    // how wide a sign has to be for it (units)
uniform sampler2D land : filter_linear, repeat_disable, hint_default_black;    // how high the ground is (px, Ground3D.heights): DeepWarn.over
global uniform vec2 flat_origin;    // as in zone.gdshaderinc: the picture's own world is laid about the village's middle (View3D._set_middle)
global uniform float ground_depth;
global uniform float past_roof;    // > 0: so much nearer (units) is drawn what warns while this machine's player is behind a roof (Roofs)
uniform vec4 land_at = vec4(0.0);    // its corner and size (units, x and z, as Ground3D.at tells them); no size: a floor
const float RUNS_OUT = 8.0;    // Ground3D.FADE_PX (units)
const float ICE = -0.09;    // Ground3D.ICE_TOP: over water a sign lies where ice would, be there any or not
float land_high(vec2 p) {
	vec2 in_ = clamp(p - land_at.xy, vec2(0.0), land_at.zw);
	vec2 dots = vec2(textureSize(land, 0));
	return max(textureLod(land, (in_ / land_at.zw * (dots - 1.0) + 0.5) / dots, 0.0).r / 16.0, ICE) * (1.0 - smoothstep(0.0, RUNS_OUT, distance(p - land_at.xy, in_)));
}
varying flat vec4 c_;
varying flat vec4 k_;
varying flat vec3 from_;
varying vec3 wp;
varying vec2 up_;
void vertex() {
	c_ = INSTANCE_CUSTOM;
	k_ = COLOR;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	from_ = MODEL_MATRIX[3].xyz;
	if (land_at.z > 0.0) {
		vec2 asked = (c_.x > 5.5 && c_.x < 6.5 ? from_.xz : wp.xz) + flat_origin / vec2(16.0, 16.0 * ground_depth);    // the flash stands on one place
		wp.y += land_high(asked);
	}
	up_ = (UV - 0.5) * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	// drawn as if it lay a little nearer: over grave slabs and the footing, never over a person's shoes (their cards do the same)
	vec4 here = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	float nearer = 0.26;
#ifdef STAR
	nearer = look_dots > 1.5 ? 0.74 : nearer;    // before all of who threatens: his card is drawn half a unit nearer than it stands, and leans toward whoever looks
#endif
	vec4 near = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp + normalize(CAMERA_POSITION_WORLD - wp) * (nearer + past_roof), 1.0);
	here.z = near.z / near.w * here.w;
	POSITION = here;
#ifdef UNDER
	if (c_.x > 4.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }    // the ring, the flash and the dots have no dark
#elif defined(STAR)
	if (abs(c_.x - 6.0) > 0.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }    // the flash alone
#else
	if (abs(c_.x - 6.0) < 0.5) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }    // it has a pass of its own (warn_star.gdshader)
#endif
}
// Whole lines are where it hurts, all along them; what is dotted (the way of what is thrown, over one's head) only tells.
void fragment() {
	int kind = int(c_.x + 0.5);
	float fill = c_.y;
	float hot = smoothstep(0.84, 0.92, fill);    // about to land
	float line = 0.0;    // the bright drawing
	float veil = 0.0;    // the tint on the stones
	float dark = 0.0;    // a dark dot beside every line
	float glow = 0.0;    // its light on the stones round it
	if (kind == 6) {
		float fine_ = look_dots > 1.5 ? 64.0 : 32.0;    // as many dots to a unit as the picture has
		vec2 d = abs(floor(up_ * fine_) + 0.5);
		float s = c_.z * fine_;
		float lo = min(d.x, d.y), hi = max(d.x, d.y);
		float star = step(hi, s) * step(lo, 1.0) + step(d.x + d.y, s * 0.46) + step(abs(d.x - d.y), 1.0) * step(hi, s * 0.42);
		float heart = step(d.x + d.y, s * 0.62);
		if (look_dots > 1.5) {    // four rays that thin out and four short ones between them, of bars it was a cross of bricks: as far and at the least as white in the middle as that
			vec2 a = vec2(abs(d.x - d.y), d.x + d.y) * 0.7071;
			star = step((lo - 0.5) * (1.0 + 6.0 * hi / s) + hi, s) + step(min(a.x, a.y) * 2.0 + max(a.x, a.y), s * 0.66) + step(d.x + d.y, s * 0.5 + 2.0);
			heart = max(step((lo - 0.5) * (1.4 + 5.0 * hi / s) + hi, s * 0.72), step(d.x + d.y, s * 0.5 + 1.0));
		}
		if (star < 0.5) { discard; }
		ALBEDO = mix(tone * 2.0, pale * 2.6, heart) * k_.a;
		ALPHA = k_.a;
	} else {
		vec2 d = floor(wp.xz * 32.0);
		bool dots = look_dots > 1.5;    // in a picture of whole dots a place is as small as those, and no px that lie askew in it
		vec2 q = (dots ? wp.xz : (d + 0.5) / 32.0) - from_.xz;
		vec2 dir = normalize(k_.rg + vec2(1e-5, 0.0));
		float odd = dots ? 0.5 : mod(d.x + d.y, 2.0);
		if (kind <= 1) {
			float u = (dot(q, dir) + k_.b * 0.5) * 32.0;
			float v = abs(dot(q, vec2(-dir.y, dir.x))) * 32.0;
			float L = k_.b * 32.0;
			float in_ = step(0.0, u) * step(u, L);
			float done = step(u, fill * L);
			if (kind == 0) {
				line = in_ * step(v, 1.05) * max(done, 0.80);
				line = max(line, in_ * done * step(v, 2.1) * 0.45);
				float tip = abs(u - fill * L) + v;    // the running head
				float ahead = fill * L + 5.0 - u;    // of dots: a point that runs ahead (a square on its corner lay there as a brick)
				line = max(line, dots ? step(0.0, ahead) * step(ahead, 12.0) * step(v, ahead * 0.42) : step(tip, 5.0));
				glow = in_ * exp(-max(v - 5.0, 0.0) / 5.0) * mix(0.35, 1.0, done);
				veil = in_ * step(v, 6.0) * mix(0.10, 0.34, done) * mix(0.5, 1.0, odd);
				dark = in_ * step(v, 3.4) * (1.0 - step(v, 2.1)) * 0.5;
			} else {
				float w = c_.z * 32.0;
				float round_ = step(0.5, c_.w);
				if (round_ > 0.5) { v = length(vec2(u - clamp(u, 0.0, L), v)); in_ = 1.0; done = step(u + w, fill * (L + w * 2.0)); }
				float body = in_ * step(v, w);
				float edge = body * step(w - 1.6, v) + step(v, w) * step(abs(u - L), 1.0) * (1.0 - round_);
				float arrow = step(mod(u + v * 0.9, 18.0), 4.0) * step(v, w - 3.0) * body;
				if (dots) {    // as even on both sides of the way as it is seen, and as far apart whichever way it goes: on the turned ground one arm lay level and the other stood
					vec2 tilt = vec2(1.0, abs(INV_VIEW_MATRIX[2].y));    // how much of a way toward the camera is seen
					vec2 on = by_look(dir) * tilt, off = by_look(vec2(-dir.y, dir.x)) * tilt;
					float side = dot(q, vec2(-dir.y, dir.x)) * 32.0, long = length(on);
					float lean = abs(on.x * off.y - on.y * off.x) / dot(on, on);    // 1: as sharp a point whichever way it goes, which stood up from the ground; half way to one that lies on it
					float back = (u + dot(off, on) / dot(on, on) * side + 0.9 * mix(1.0, lean, 0.5) * abs(side)) * long;
					float tip = (floor(back / 14.0) * 14.0 + 3.2) / long;    // past the end its arms alone were left, as scraps
					arrow = step(mod(back, 14.0), 3.2) * step(tip, L + (w - 3.0) * round_) * step(v, w - 3.0) * body;    // PROVISIONAL (by eye), all of it
				}
				line = max(edge, arrow * mix(0.52, 0.95, done));    // the edge whole from the first tick: a far half that was fainter read as safe
				veil = body * mix(0.22, 0.40, done);
				glow = in_ * exp(-max(v - w, 0.0) / 6.0) * mix(0.35, 1.0, done);
				dark = in_ * step(w, v) * step(v, w + 1.2) * 0.5;
			}
		} else if (kind == 7) {
			float u = (dot(q, dir) + k_.b * 0.5) * 32.0;
			float v = abs(dot(q, vec2(-dir.y, dir.x))) * 32.0;
			float in_ = step(0.0, u) * step(u, k_.b * 32.0);
			vec2 bead = vec2(mod(u - fill * 48.0, 14.0) - 7.0, v);
			float far = max(abs(bead.x), bead.y);
			line = in_ * step(far, 2.6);
			dark = in_ * step(far, 3.7) * 0.75;
		} else if (kind == 5) {
			float r = length(q) * 32.0;
			float R = c_.z * 32.0;
			float a = atan(q.y, q.x) / 6.2831853 * 4.0;
			float gold = step(0.5, fill);    // a prayer's: whole, thin, nothing in it
			line = step(abs(r - R), 0.75) * max(gold, step(0.10, abs(fract(a) - 0.5)));
			ALBEDO = mix(ring, prayer, gold) * line * k_.a;
			ALPHA = max(line * k_.a, step(abs(r - R), 1.75) * lit * hides);    // over light it has a dark rim
		} else {
			vec2 p = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
			float R = c_.z;
			float sec = 1.0;
			float side = 0.0;
			if (kind == 4) { p.x *= c_.z / c_.w; }
			float r = length(p) * 32.0;
			float Rd = R * 32.0;
			if (kind == 2) {
				float co = p.x / max(length(p), 1e-4);
				sec = step(c_.w, co) * step(9.0, r);
				vec2 e = vec2(c_.w, sqrt(1.0 - c_.w * c_.w));
				side = step(abs(p.x * e.y - abs(p.y) * e.x) * 32.0, 0.9) * step(9.0, r) * step(r, Rd) * step(0.0, p.x * e.x + abs(p.y) * e.y);
			}
			float body = step(r, Rd) * sec;
			float done = step(r, fill * Rd);
			float rim = step(abs(r - Rd + 1.0), 1.15) * sec;
			float head = step(abs(r - fill * Rd), 1.05) * sec * step(r, Rd);
			float t = atan(p.y, p.x);
			float rays = step(abs(fract(t / 6.2831853 * floor(R * 14.0)) - 0.5), 0.12) * step(fill * Rd * 0.72, r) * done * body;
			line = max(max(rim, side), max(head * 0.9, rays * 0.55));
			if (kind == 3 && c_.w > 0.5) {    // the great ones: notches outside the ring; within it only what fills (a second ring there was read as its edge)
				float n = abs(fract(t / 6.2831853 * c_.w) - 0.5) * 6.2831853 * r / c_.w;
				line = max(line, step(n, 1.6) * step(Rd, r) * step(r, Rd + 6.0));
			}
			veil = body * mix(0.21, 0.42, done) * mix(0.75, 1.0, odd);
			glow = exp(-max(r - Rd, 0.0) / 7.0) * sec * mix(0.55, 1.0, fill);
			dark = max(step(abs(r - Rd - 0.8), 0.9), 0.0) * sec * 0.5;
		}
		if (kind != 5) {
			float a = max(line, veil);
			glow = floor(glow * 6.0 + 0.35) / 6.0 * 0.30;
			if (a < 0.02 && glow > dark) { a = glow; }
			if (a + dark < 0.02) { discard; }
			vec3 c = mix(tone * mix(0.85, burn, line), pale * 1.5, max(hot * step(0.5, line), step(0.95, line) * 0.22));
			float thick = (a > 0.02 ? mix(a, max(a, 0.62), hot * step(0.05, veil) * step(line, 0.1)) : dark) * k_.a;
			// a line's own tint is wider than what it hits: on bare stones it stays a tint
			float gone = step(0.05, veil) * mix(kind == 0 ? 0.0 : bare, hides, lit) * k_.a;
#ifndef UNDER
			if (grain > 0.0 && c_.z >= wide && line < 0.1) {
				ivec2 i = ivec2(mod(d, 768.0));
				float up = dot(texelFetch(shape, i, 0).rg * 2.0 - 1.0, vec2(-0.55, -0.83));    // ground.gdshader's drawn light
				float stone = dot(texelFetch(paint, i, 0).rgb, vec3(0.3, 0.6, 0.1)) * (1.0 + clamp(up, 0.0, 0.8) * 1.1 - clamp(-up, 0.0, 0.8) * 0.6);
				vec4 on = textureLod(ask, (d + 0.5) / 32.0 / size, 0.0);
				float covered = max(max(smoothstep(0.25, 0.55, on.r), smoothstep(0.30, 0.50, on.b)), pools * smoothstep(0.55, 0.68, on.a));    // earth, sick skin, water
				c *= mix(1.0, clamp(stone / paving, 0.35, 1.7), grain * (1.0 - covered) * (1.0 - hot));
			}
#endif
#ifdef UNDER
			if (gone < 0.01) { discard; }
			ALBEDO = vec3(0.0);
			ALPHA = gone;
#else
			ALBEDO = mix(vec3(0.02, 0.0, 0.01), c, step(0.02, a)) * thick;
			ALPHA = max(thick - gone, 0.0) / (1.0 - gone);    // of the floor: what the dark has not taken already
#endif
		}
	}
}
