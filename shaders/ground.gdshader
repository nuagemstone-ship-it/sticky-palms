shader_type spatial;
render_mode unshaded, cull_back;
// The plate and the buildings. COLOR.a = corner darkness, UV.x = glow, UV.y = sun (1) or shadow (0), both baked.
#include "look.gdshaderinc"
uniform float grain = 0.30;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 base = lin(COLOR.rgb);
	float b = stroke(wpos, n, grain);
	base *= 1.0 + b * 0.34;
	vec3 c = base * (lit_by(n, COLOR.a, UV.y) + flash_light(wpos, n));
	c = mix(c, base * 2.4 + 0.03, clamp(UV.x, 0.0, 1.0));
	ALBEDO = haze(c, wpos, CAMERA_POSITION_WORLD);
}
