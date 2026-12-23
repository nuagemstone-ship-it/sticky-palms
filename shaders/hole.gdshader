shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
varying float seed;
void vertex() { seed = INSTANCE_CUSTOM.r; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float d = length(p) * (1.0 + 0.22 * sin(a * 5.0 + seed * 20.0) + 0.12 * sin(a * 9.0 + seed * 50.0));
	float core = 1.0 - smoothstep(0.34, 0.44, d);
	float ring = 1.0 - smoothstep(0.55, 0.95, d);
	ALBEDO = mix(vec3(0.33, 0.29, 0.27), vec3(0.015), core);
	ALPHA = max(core, ring * 0.65);
}
