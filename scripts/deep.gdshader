shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
// The endless blue behind everything, and the sky when you come up for air.
#include "res://scripts/sea.gdshaderinc"
varying vec3 dir;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
float soft(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 r = normalize(dir);
	if (sea_above < 0.5) {
		ALBEDO = to_screen(water(r));
	} else {
		vec3 c = mix(vec3(0.62, 0.84, 0.98), vec3(0.07, 0.28, 0.78), pow(clamp(r.y, 0.0, 1.0), 0.55));
		float s = max(dot(r, SUN), 0.0);
		c += vec3(1.0, 0.85, 0.55) * (pow(s, 900.0) * 6.0 + pow(s, 12.0) * 0.25);
		vec2 p = r.xz / max(r.y + 0.12, 0.05) * 1.3 + TIME * 0.004;
		float k = soft(p) * 0.55 + soft(p * 2.3) * 0.28 + soft(p * 5.1) * 0.17;
		c = mix(c, vec3(1.15), smoothstep(0.52, 0.78, k) * smoothstep(0.02, 0.25, r.y) * 0.85);
		ALBEDO = to_screen(c);
	}
}
