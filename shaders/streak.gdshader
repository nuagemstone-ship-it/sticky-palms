shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float a;
void vertex() { a = INSTANCE_CUSTOM.a; }
void fragment() {
	float k = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.78, 0.42) * k * a * UV.y;
}
