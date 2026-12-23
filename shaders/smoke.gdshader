shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "look.gdshaderinc"
varying vec4 col;
varying vec3 wpos;
varying float seed;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 f = normalize(CAMERA_POSITION_WORLD - c);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 u = cross(f, r);
	seed = fract(c.x * 3.1 + c.z * 7.7);
	wpos = c + (r * VERTEX.x + u * VERTEX.y) * s;
	col = INSTANCE_CUSTOM;
	VERTEX = back(MODEL_MATRIX, wpos - MODEL_MATRIX[3].xyz);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = texture(brush, UV * 0.55 + seed).r;
	float a = smoothstep(1.0, 0.25, length(p) + (t - 0.5) * 0.9);
	ALBEDO = haze(lin(col.rgb) * (0.85 + 0.4 * t), wpos, CAMERA_POSITION_WORLD);
	ALPHA = a * col.a;
}
