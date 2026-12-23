shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Dark outline: the same shape again, a little bigger, seen from the inside.
#include "look.gdshaderinc"
uniform float wide = 1.0;
varying vec3 wpos;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * CUSTOM0.xyz);
	float d = distance(p, CAMERA_POSITION_WORLD);
	p += n * min(0.0011 + 0.0017 * d, 0.045) * wide;
	wpos = p;
	VERTEX = back(MODEL_MATRIX, p - MODEL_MATRIX[3].xyz);
}

void fragment() {
	ALBEDO = haze(INK, wpos, CAMERA_POSITION_WORLD);
}
