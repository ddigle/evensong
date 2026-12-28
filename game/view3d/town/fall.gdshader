shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
#include "cam.gdshaderinc"
uniform vec3 sky_a = vec3(0.0);
uniform vec3 sky_b = vec3(0.0);
uniform vec3 sky_c = vec3(0.0);
uniform vec3 sky_d = vec3(0.0);

#include "river.gdshaderinc"
#include "moon.gdshaderinc"
#include "fall_lip.gdshaderinc"
uniform float drop = 48.0;
uniform vec3 shade = vec3(1.0);
uniform float day = 1.0;
uniform float night = 0.0;
varying vec2 at;
void vertex() { at = UV; }
float way(float y) { float h = max(y, 0.0) / drop; return 2.0 * drop * (sqrt(0.07 + h) - sqrt(0.07)); }    // faster and faster
// pieces that ride down a strand: 0 none .. 1 bright; f = how far behind its lower end
float piece(float lane, float y, float t, float len, float much, float speed) {
	float s = (way(y) - t * speed) / len + hash(vec2(lane, 7.0)) * 9.0, id = floor(s), f = s - id, a = hash(vec2(lane * 1.7 + 3.0, id + 40.0)), long_ = 0.45 + 0.55 * hash(vec2(lane, id + 90.0));
	return a < much && f < long_ ? 0.35 + 0.65 * hash(vec2(id + 11.0, lane + 5.0)) : 0.0;
}
float turn_(float y, float x, float lane, float t) { return drop - y - 2.0 - 9.0 * nz(vec2(lane * 3.0 + 9.0, 50.0 + t * 1.6)).r; }
void fragment() {
	int xi = int(floor(at.x)); float x = float(xi) + 0.5, y = floor(at.y) + 0.5, t = town_clock;
	vec4 a = col8(xi, 0), b = col8(xi, 1); float first = a.r / 4.0, much = a.g / 255.0, part = a.b / 4.0, lane = a.a, place = b.r, wide = b.g, crown = b.a / 8.0;
	first += first > 0.5 ? floor(2.6 * nz(vec2(x * 7.0, t * 7.0)).r - 1.0) : 0.0;
	if (y < first) { discard; }
	float h = clamp(y / drop, 0.0, 1.0), s = way(y) - t * 49.0;
// the glass: mint where it bends, clear blue, deeper below; broad soft bands that stand almost still, slim ones that run
	float broad = nz(vec2(x * 0.95, 30.0 + t * 0.7)).r, slim = nz(vec2(x * 3.3 + 60.0, 90.0 + s * 0.10)).g, th = crown8(x, crown, t);
	float tongue = hash(vec2(lane, 63.0)) < 0.40 * much + 0.16 && first < 0.5 ? (7.0 + 30.0 * hash(vec2(lane, 17.0))) * (0.55 + 0.75 * nz(vec2(lane * 5.0, 10.0 + t * 1.3)).r) * smoothstep(1.0, 2.5, crown) : 0.0;    // in some strands the white of the crown runs on far down
	float r = y - th;
	vec3 c = mix(hex(0xc4f0ea), hex(0x83cfde), smoothstep(0.0, 3.0, r + 2.0 * (slim - 0.5)));
	c = mix(c, hex(0x4fa8cc), smoothstep(2.0, 6.0, r + 4.0 * (broad - 0.5)));
	c = mix(c, hex(0x3484b2), smoothstep(5.0, 11.0, r + 6.0 * (broad - 0.5)));
	c = mix(c, hex(0x276693), smoothstep(10.0, 20.0, r + 6.0 * (broad - 0.5)));
	c *= mix(1.0, 0.74 + 0.36 * broad + 0.16 * slim, smoothstep(2.0, 9.0, r));
	if (hash(vec2(lane, 31.0)) < 0.42) { c *= mix(vec3(1.0), vec3(0.62, 0.74, 0.86), smoothstep(4.0, 14.0, r)); }    // some strands stay dark glass
	bool on = false;
	if (r < 0.0) { c = r > -1.0 ? hex(0xd2f4ec) : hex(0xf6f9ee); on = true; }
	else if (r < tongue) { float q = r / tongue + 0.30 * (nz(vec2(x * 2.0, s * 0.35)).b - 0.5) + (place > 0.5 && place > wide - 1.5 ? 0.22 : 0.0); c = q < 0.40 ? hex(0xf1f8ef) : q < 0.72 ? hex(0xc6efea) : hex(0x92d6e2); on = true; }
	else if (first > 0.5 && y < first + 2.0) { c = hex(0xbfeee8); on = true; }    // what comes out from under a stone
	else {
		float go = smoothstep(part - 2.0, part + 24.0, y), p1 = mix(0.24, 0.86, go) * mix(0.75, 1.15, much) * (hash(vec2(lane, 55.0)) < 0.34 ? 0.30 + 0.5 * h : 1.0), k = piece(lane, y, t, mix(34.0, 96.0, hash(vec2(lane, 77.0))), y > part ? p1 * 0.86 : 0.0, 49.0);
// a second film: single dots' threads across the broad strands
		float k2 = y > part + 3.0 ? piece(x + 200.0, y, t, mix(14.0, 40.0, hash(vec2(x, 13.0))), 0.08 + 0.22 * go, 55.0) : 0.0;
		k = max(k, k2);
		if (k > 0.0) { k += 0.10 * step(0.55, hash(vec2(lane, 23.0))) - 0.16 * step(hash(vec2(x, 29.0)), 0.30); }
		if (k > 0.0) {
			k += 0.40 * smoothstep(0.35, 1.0, h) - 0.24 + 0.16 * (hash(vec2(x, 3.0)) - 0.5); if (wide > 2.5 && place > wide - 1.5) { k -= 0.24; }    // the strand's right flank lies in its own shade
			c = k > 0.82 ? hex(0xf6f7ef) : k > 0.62 ? hex(0xcdf1ea) : k > 0.42 ? hex(0x9cdce6) : hex(0x67b9d3); on = k > 0.42;
		}
// the last dots before the foam: every strand goes white by itself
		float turn = drop - y - 2.0 - 9.0 * nz(vec2(lane * 3.0 + 9.0, 50.0 + t * 1.6)).r - 5.0 * nz(vec2(x * 7.0, s * 0.5)).g;
		float t1 = hash(vec2(x, 151.0)), end_ = drop * (0.55 + 0.75 * hash(vec2(x, 163.0))); bool slit = false;
		if (hash(vec2(lane, 171.0)) < mix(0.17, 0.30, day) && (wide < 1.5 || place < 0.5 || (wide > 3.5 && place < 1.5)) && r > 5.0 + 12.0 * hash(vec2(lane, 173.0)) && y < drop * (0.62 + 0.42 * hash(vec2(lane, 177.0))) && piece(lane + 700.0, y, t, 60.0, 0.86, 30.0) > 0.0) { c = hash(vec2(x, floor(y / 5.0))) < 0.4 ? hex(0x1c3a4c) : hex(0x16303f); on = false; slit = true; }
		if (!slit && t1 < mix(0.60, 0.42, day) && y > part * 0.6 && y < end_) { float p_ = piece(x + 900.0, y, t, mix(26.0, 64.0, hash(vec2(x, 157.0))), 0.30 + 0.45 * go, 52.0); if (p_ > 0.0) { c = p_ > 0.62 ? hex(0xf4f8f0) : hex(0xb4e6ea); on = true; } }
		turn += (hash(vec2(x, 181.0)) < 0.35 ? 6.0 : 0.0) - 13.0 * pow(hash(vec2(x, 183.0)), 5.0);    // the white foot is torn: some dots reach far up, some strands stay blue to the end
		if (turn < 0.0) { float f_ = nz(vec2(x * 3.3 + 70.0, s * 0.30)).b; c = f_ < 0.34 ? hex(0x9adce4) : f_ < 0.66 ? hex(0xc2eee6) : hex(0xf3f3f0); on = true; }
	}
	vec4 m_ = col8(xi, 2); float top_ = m_.r / 250.0 * drop, low_ = m_.g / 250.0 * drop;
	if (m_.r > 0.5) {
		float up_ = top_ - y, hem = 1.0 + 4.5 * nz(vec2(x * 4.0 + 17.0, 30.0 + t * 7.0)).r * nz(vec2(x * 1.6, 80.0 + t * 2.0)).g * 1.6;
		if (up_ < hem && up_ > -3.0) { c = up_ > hem - 1.2 ? hex(0x9cdce6) : hex(0xf4f8f0); on = true; }
		if (m_.g > 0.5 && y > low_ - 1.0) { float g_ = y - low_, go2 = 5.0 + 9.0 * hash(vec2(lane, 91.0)); if (g_ < go2 && turn_(y, x, lane, t) > 0.0) { c = mix(hex(0x1f5480), hex(0x2b6a98), broad); on = false; if (piece(x + 400.0, y, t, 12.0, 0.22, 49.0) > 0.0) { c = hex(0x7cc8da); } } }
	}
	ALBEDO = c * mix(on ? vec3(0.92, 1.22 - 0.40 * (shade.r - 1.0), 1.0) : mix(vec3(1.0), vec3(0.62, 0.70, 0.84), smoothstep(0.0, 14.0, r)), vec3(1.0), day);
	ALBEDO = daywhite(ALBEDO, day); float own_ = cool * whiteness(ALBEDO); vec3 moon_ = moonlit(ALBEDO) * own_; ALBEDO *= 1.0 - 0.92 * own_; lift = lifted(ALBEDO, day); ALBEDO *= lift * mix(shade * vec3(0.80, 1.12, 1.0), vec3(1.0), day);
	ALBEDO *= mix(vec3(1.0), vec3(1.0, 0.95, 0.90), night); EMISSION = moon_;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	{ float y_ = 1.0; EMISSION += ALBEDO * (sky_a + y_ * (sky_b + y_ * (sky_c + y_ * sky_d))); }
}
void light() {
	float d = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (max(d, -1.0) + 1.0) / 4.0 * smoothstep(0.0, 0.2, d) * mix(ATTENUATION * (1.0 - smoothstep(-2.0, 5.0, at.y)), 1.0, 0.9 * day) * LIGHT_COLOR / PI / lift * (LIGHT_IS_DIRECTIONAL ? mix(vec3(0.16, 0.30, 0.50), vec3(1.0), max(day, night)) : vec3(1.0));
}
