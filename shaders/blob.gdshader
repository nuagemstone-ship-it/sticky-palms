shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mul;
// Soft shadows under everything that moves.
varying float a;
void vertex() { a = INSTANCE_CUSTOM.a; }
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float k = smoothstep(1.0, 0.15, d) * a;
	ALBEDO = mix(vec3(1.0), vec3(0.42, 0.34, 0.48), k);
}
