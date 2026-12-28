#ifndef TOWN_MASS
#define TOWN_MASS
uniform sampler2D mass_map : filter_linear, repeat_disable, hint_default_white;
uniform vec4 mass_box = vec4(-44.0, -36.0, 88.0, 66.0);    // units: x0, z0, wide, deep
uniform vec3 mass_pick = vec3(1.0, 0.0, 0.0);
uniform float mass_on = 0.0;
uniform vec3 mass_lit = vec3(1.0);    // what the lit side is multiplied by
uniform vec3 mass_dim = vec3(1.0);    // the far side
uniform vec3 mass_tone = vec3(0.0);    // steps of tone up on the lit side's light dots, down on the far side's light dots, up on the far side's darkest dots
uniform vec3 mass_petal = vec3(1.0);    // petals on the far side
float mass_at(vec2 xz) { return mass_on * clamp(dot(textureLod(mass_map, (xz - mass_box.xy) / mass_box.zw, 0.0).rgb, mass_pick) * 2.0 - 1.0, -1.0, 1.0); }
vec3 mass_tint(float m) { return m > 0.0 ? mix(vec3(1.0), mass_lit, m) : mix(vec3(1.0), mass_dim, -m); }
#endif
