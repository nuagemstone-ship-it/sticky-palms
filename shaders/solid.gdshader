shader_type spatial;
render_mode unshaded, cull_back;
// Weapons, tools, machines. COLOR.a = how dark this corner is, UV.x = glow, UV.y = metal.
#include "look.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0);
uniform float dim = 1.0;
uniform float grain = 2.6;
uniform float heat = 0.0;
varying vec3 wpos;
varying vec3 wn;
varying vec3 rpos;
varying vec3 rn;
varying float hot;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	rpos = VERTEX;
	rn = NORMAL;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 base = lin(COLOR.rgb) * tint;
	float b = stroke(rpos, rn, grain);
	base *= 1.0 + b * 0.55;
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 c = base * (lit_by(n, COLOR.a, 1.0) + flash_light(wpos, n));
	vec3 r = reflect(v, n);
	float f = pow(1.0 - max(dot(-v, n), 0.0), 3.0);
	c += (sky_tone(r) * (0.35 + 0.65 * smoothstep(-0.1, 0.35, r.y)) * base * 1.6 + pow(max(dot(r, SUN), 0.0), 24.0) * 0.55) * UV.y * COLOR.a * (1.0 + b * 0.5);
	c += f * 0.10 * SKY_COL * COLOR.a;
	c = mix(c, base * 2.6 + 0.04, clamp(UV.x, 0.0, 1.0));
	c += vec3(1.0, 0.30, 0.06) * heat;
	ALBEDO = haze(c, wpos, CAMERA_POSITION_WORLD) * dim;
}
