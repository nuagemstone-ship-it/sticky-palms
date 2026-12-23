shader_type spatial;
render_mode unshaded, cull_disabled;
// The surface of the sea, from below and from above.
#include "res://scripts/sea.gdshaderinc"
varying vec3 w;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	VERTEX.y += 0.10 * sin(w.x * 0.35 + t * 0.9) + 0.08 * sin(w.z * 0.42 - t * 0.8 + w.x * 0.15);
	w.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	vec3 e = w - CAMERA_POSITION_WORLD;
	float d = length(e);
	vec3 r = e / d;
	float t = TIME;
	float fade = exp(-d * 0.02);
	vec2 a = texture(sea_caustic, w.xz * 0.030 + vec2(t * 0.008, t * 0.006)).rr, b = texture(sea_caustic, w.zx * 0.047 - vec2(t * 0.010, -t * 0.007)).rr;
	float x1 = texture(sea_caustic, w.xz * 0.030 + vec2(t * 0.008 + 0.012, t * 0.006)).r, z1 = texture(sea_caustic, w.zx * 0.047 - vec2(t * 0.010 + 0.012, -t * 0.007)).r;
	vec2 lean = (vec2(x1 - a.x, z1 - b.x) * 1.5 + vec2(cos(w.x * 0.6 + t), cos(w.z * 0.7 - t)) * 0.05) * fade;
	vec3 c;
	if (sea_above < 0.5) {
		float up = r.y + lean.x * 0.5 + lean.y * 0.35;
		float window = smoothstep(0.60, 0.80, up);
		vec3 day = vec3(0.70, 1.02, 1.12) * (1.0 + 0.25 * smoothstep(0.8, 1.0, up));
		vec3 bent = normalize(r + vec3(lean.x, 0.0, lean.y) * 0.8);
		float s = max(dot(bent, normalize(vec3(0.21, 0.95, 0.16))), 0.0);
		day += vec3(1.0, 0.92, 0.70) * (smoothstep(0.985, 0.997, s) * 4.0 + pow(s, 24.0) * 0.8);
		vec3 mirror = mix(sea_mid, sea_up, 0.55) * (0.85 + 0.9 * min(a.x, b.x) * fade * 2.0);
		c = mix(mirror, day, window) + vec3(0.35, 0.5, 0.5) * smoothstep(0.35, 0.8, min(a.x, b.x) * 1.6) * fade * 0.8;
		c = through_water(c, r, d * 0.62);
	} else {
		vec3 n = normalize(vec3(-lean.x * 1.6, 1.0, -lean.y * 1.6));
		float f = 0.04 + 0.96 * pow(1.0 - max(dot(-r, n), 0.0), 5.0);
		vec3 q = reflect(r, n);
		vec3 sky = mix(vec3(0.62, 0.84, 0.98), vec3(0.10, 0.34, 0.80), pow(clamp(q.y, 0.0, 1.0), 0.55));
		c = mix(vec3(0.02, 0.36, 0.46), sky, f) + vec3(1.0, 0.9, 0.7) * smoothstep(0.97, 0.999, dot(q, SUN)) * 2.0;
		c = through_water(c, r, d);
	}
	ALBEDO = to_screen(c);
}
