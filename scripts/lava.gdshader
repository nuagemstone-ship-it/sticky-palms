shader_type spatial;
render_mode unshaded, cull_disabled;
// Slow, cosy lava with darker crust floating on it. UV.y = distance to the shore.
#include "res://scripts/haze.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow = vec3(1.0, 0.80, 0.24);
uniform vec3 deep = vec3(0.95, 0.30, 0.06);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.05 * sin(VERTEX.x * 0.8 + TIME * 0.7) + 0.05 * sin(VERTEX.z * 1.1 - TIME * 0.6);
}
float cut(float a, float x, float w) { return smoothstep(a - w, a + w, x); }
void fragment() {
	// broad bands that flow, in clear steps of colour from dark crust to nearly white. UV2.x = 1 where it runs down a wall
	float t = TIME, h;
	if (UV2.x > 0.5) {
		float across = abs(UV.x * 2.0 - 1.0);
		float a = texture(paint, vec2(UV.x * 0.30, UV.y * 0.075 - t * 0.050)).r;
		float b = texture(paint, vec2(UV.x * 0.55 + 0.4, UV.y * 0.11 - t * 0.075)).r;
		h = 0.86 - across * across * 0.46 + (a - 0.5) * 0.50 + (b - 0.5) * 0.24;
	} else {
		vec2 p = wp.xz * 0.34;
		p += 1.25 * vec2(sin(p.y * 0.83 + t * 0.050), sin(p.x * 0.71 - t * 0.043 + 1.7));
		p += 0.62 * vec2(sin(p.y * 1.93 - t * 0.071 + 0.6), sin(p.x * 1.77 + t * 0.063));
		h = 0.50 + 0.17 * sin(p.x * 0.92 + p.y * 0.35 + t * 0.06) + 0.15 * sin(p.y * 1.04 - p.x * 0.28 - t * 0.05 + 2.0) + 0.05 * sin(length(p) * 1.6 - t * 0.35);
		h = max(h, 0.86 - UV.y * 1.3 + (texture(paint, wp.xz * 0.12).r - 0.5) * 0.3);      // brightest where it touches the rock
	}
	float s = clamp(fwidth(h) * 0.8, 0.004, 0.06);
	vec3 col = vec3(0.115, 0.040, 0.050);
	col = mix(col, vec3(0.34, 0.040, 0.030), cut(0.34, h, s));
	col = mix(col, vec3(0.80, 0.120, 0.025), cut(0.42, h, s));
	col = mix(col, vec3(1.00, 0.270, 0.035), cut(0.52, h, s));
	col = mix(col, vec3(1.00, 0.520, 0.090), cut(0.63, h, s));
	col = mix(col, vec3(1.00, 0.830, 0.330), cut(0.76, h, s));
	ALBEDO = col;
	vec3 e = wp - CAMERA_POSITION_WORLD;
	FOG = haze(normalize(e), length(e) * 0.7);
}
