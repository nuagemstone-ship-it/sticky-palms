shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float t = texture(brush, p.xy * 6.0 + p.z * 3.0).r;
	float d = clamp(-p.z / 0.26, 0.0, 1.0);
	ALBEDO = mix(vec3(1.0, 0.93, 0.72), vec3(1.0, 0.42, 0.10), clamp(d * 1.4 + (t - 0.5), 0.0, 1.0)) * 1.4;
}
