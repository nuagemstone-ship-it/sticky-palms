shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void vertex() {
	float t = TIME * 26.0 + VERTEX.y * 14.0;
	VERTEX.xz += vec2(sin(t), cos(t * 1.3)) * 0.7 * (0.25 - VERTEX.y * VERTEX.y) * 4.0;
}
void fragment() {
	ALBEDO = vec3(0.55, 0.66, 0.78) * (0.55 + 0.45 * sin(UV.y * 60.0 - TIME * 40.0));
}
