shader_type spatial;
render_mode unshaded, cull_back;
#include "look.gdshaderinc"
varying vec3 wpos;
varying vec3 wn;
varying vec4 col;
void vertex() {
	// nothing big right in front of the eyes
	vec3 mid = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX *= smoothstep(0.12, 0.45, distance(mid, CAMERA_POSITION_WORLD));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	col = INSTANCE_CUSTOM;
}
void fragment() {
	vec3 base = lin(col.rgb);
	ALBEDO = haze(mix(base * lit_by(normalize(wn), 1.0, 1.0), base * 3.0, col.a), wpos, CAMERA_POSITION_WORLD);
}
