shader_type canvas_item;
// The corrupted floor of the second dungeon: the tile gives the outline, the colour comes from one large painting by the place in the world, so that
// no two pieces of it look alike.
uniform sampler2D painting : source_color, filter_nearest, repeat_enable;
varying vec2 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() { COLOR.rgb = textureLod(painting, (floor(world) + 0.5) / 512.0, 0.0).rgb; }
