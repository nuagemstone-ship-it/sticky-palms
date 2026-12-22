shader_type spatial;
render_mode unshaded, depth_draw_never;
// The thin stream in the storm drains: clear, moving, catching the lamps.
#include "res://scripts/shade.gdshaderinc"
uniform sampler2DArray matter : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

void fragment() {
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec4 a = texture(matter, vec3(wp.xz * 0.75 + vec2(TIME * 0.07, TIME * 0.05), 15.0));
	vec4 b = texture(matter, vec3(wp.zx * 0.46 - vec2(TIME * 0.05, TIME * 0.06), 15.0));
	vec3 n = normalize(vec3((a.r + b.r - 1.0) * 0.42, 1.0, (a.g + b.g - 1.0) * 0.42));
	float out_ = max(smoothstep(16.0, 0.0, 53.0 - wp.z), smoothstep(16.0, 0.0, min(wp.x + 117.5, 108.5 - wp.x)));   // daylight at the ends
	vec3 sky = mix(vec3(0.62, 0.86, 1.0), vec3(0.03, 0.05, 0.12), night);
	vec3 r = reflect(-v, n);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0);
	float lamp = pow(clamp(1.0 - abs(fract(wp.x * 0.156 + wp.z * 0.156) - 0.5) * 1.2, 0.0, 1.0), 3.0);
	vec3 room = mix(vec3(0.10, 0.095, 0.085), vec3(0.75, 0.56, 0.34), lamp * smoothstep(0.25, 0.9, r.y));
	vec3 col = vec3(0.020, 0.030, 0.026) + room * (0.10 + f) + sky * out_ * (0.06 + f * 0.9);
	ALBEDO = to_screen(col);
	ALPHA = clamp(0.40 + 0.55 * f + 0.10 * lamp * f, 0.0, 0.92);
}
