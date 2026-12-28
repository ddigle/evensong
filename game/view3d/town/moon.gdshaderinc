#ifndef TOWN_MOON
#define TOWN_MOON
// White water keeps its light when the sun is low or gone: strands, foam and drops are the brightest cool thing in the picture. The hour's sky and sun alone would make them violet or brown, so they carry their own light.
uniform float cool = 0.0;
uniform vec3 cool_lo = vec3(0.07, 0.13, 0.36);
uniform vec3 cool_hi = vec3(0.26, 0.40, 0.66);
float whiteness(vec3 c) { return smoothstep(0.20, 0.85, dot(c, vec3(0.2126, 0.7152, 0.0722))); }
vec3 moonlit(vec3 c) { return c * mix(cool_lo, cool_hi, whiteness(c)); }    // c = its colour by day
// by day the sun is yellow and strong: white water would burn to a cream slab. It stays a cool white
vec3 daywhite(vec3 c, float sun_) { return c * mix(vec3(1.0), vec3(0.84, 0.95, 1.17), sun_ * whiteness(c)); }
#endif
