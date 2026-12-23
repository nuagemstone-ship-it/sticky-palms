shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// Rings of foam running away from the foot of a waterfall. UV.y = distance from the middle.
#include "res://scripts/haze.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = texture(paint, vec2(UV.x * 2.0, UV.y * 0.5 - TIME * 0.10)).g;
	float ring = fract(UV.y * 2.2 - TIME * 0.55 + n * 0.35);
	float a = smoothstep(0.42, 0.50, ring) * smoothstep(1.0, 0.92, ring) * (1.0 - smoothstep(0.55, 1.0, UV.y)) + (1.0 - smoothstep(0.18, 0.34, UV.y + n * 0.16));
	ALBEDO = vec3(0.92, 1.0, 0.99);
	ALPHA = clamp(a, 0.0, 1.0) * 0.88;
	vec3 e = wp - CAMERA_POSITION_WORLD;
	FOG = haze(normalize(e), length(e));
}
