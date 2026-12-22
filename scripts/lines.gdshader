shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix;
// The thin outline of buildings and boxes: real lines, one pixel wide, a dark version of the colour they run along. They fade out in the distance.
#include "res://scripts/shade.gdshaderinc"
uniform float strength = 0.62;
varying vec3 ink;
varying float seen;

void vertex() {
	ink = COLOR.rgb * COLOR.rgb;
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seen = strength * (1.0 - smoothstep(10.0, 34.0, length(p)));
	POSITION = PROJECTION_MATRIX * vec4(p * 0.9975, 1.0);   // a hair in front of the wall
}

void fragment() {
	ALBEDO = to_screen(ink * mix(0.14, 0.022, night) + vec3(0.004, 0.006, 0.012));
	ALPHA = seen;
}
