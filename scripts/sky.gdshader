shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://scripts/sky.gdshaderinc"
uniform float night = 0.0;
const vec3 SUN = vec3(0.4209, 0.7817, 0.4610);
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 c = sky_plain(d, night);
	vec3 k = texture(clouds, sky_uv(d)).rgb;
	float s = dot(d, SUN);
	if (night < 0.5) {
		c += vec3(1.0, 0.92, 0.72) * (0.20 * smoothstep(0.80, 1.0, s) + 0.30 * smoothstep(0.985, 1.0, s));
		c = mix(c, vec3(1.0, 0.99, 0.92), smoothstep(0.9982, 0.9992, s));
	} else {
		float m = smoothstep(0.99885, 0.9990, s) * (0.86 + 0.14 * hash(floor(d * 260.0)));
		c += vec3(0.92, 0.94, 0.86) * m + vec3(0.06, 0.08, 0.14) * smoothstep(0.90, 1.0, s);
		vec3 g = floor(d * 110.0), f = fract(d * 110.0) - 0.5;
		float h = hash(g);
		c += vec3(0.8, 0.85, 1.0) * step(0.987, h) * smoothstep(0.26, 0.06, length(f)) * smoothstep(0.04, 0.25, d.y) * (h - 0.98) * 45.0;
	}
	ALBEDO = add_clouds(c, k, night);
}
