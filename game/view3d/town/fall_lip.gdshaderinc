#ifndef TOWN_FALL_LIP
#define TOWN_FALL_LIP
uniform sampler2D fallcols : filter_nearest, repeat_disable;
vec4 col8(int x, int row) { return floor(texelFetch(fallcols, ivec2(clamp(x, 0, textureSize(fallcols, 0).x - 1), row), 0) * 255.0 + 0.5); }
// how many dots the pale crown hangs over the edge: it breathes, and in places it is hardly there
float crown8(float x, float crown, float t) { return max(floor(crown * (0.35 + 1.15 * nz(vec2(x * 1.3 + 9.0, 20.0 + t * 1.1)).r) + 1.3 * (nz(vec2(x * 5.0, 70.0 + t * 3.0)).g - 0.5) + 0.5), 0.0); }
#endif
