shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;
// The see-through model of the city over your wrist. COLOR = colour, COLOR.a = how solid. Bright enough for full sun, because a dark plate lies under it.
uniform float grow = 1.0;      // 0 = closed, 1 = open: the houses rise out of the plate
varying float up;

void vertex() {
	up = VERTEX.y;
	VERTEX.y *= grow;
	VERTEX.xz *= mix(0.86, 1.0, grow);
}

void fragment() {
	ALBEDO = sqrt(COLOR.rgb * COLOR.rgb * (0.80 + 16.0 * up) * (0.96 + 0.04 * sin(up * 1400.0 - TIME * 5.0)));
	ALPHA = COLOR.a * smoothstep(0.0, 0.5, grow);
}
