shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// The sea: clear and pale at the beach, then turquoise, then blue. UV.x = how deep it is here.
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"
#include "res://scripts/foam.gdshaderinc"
uniform sampler2DArray matter : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;

float beach_or_near(float depth) {   // rolling waves only over the sloping sand
	return 1.0 - smoothstep(1.6, 2.8, depth);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = smoothstep(0.5, 2.5, UV.x);
	VERTEX.y += k * (0.05 * sin(wp.x * 0.35 + TIME * 0.9) + 0.04 * sin(wp.z * 0.5 - TIME * 0.8));
}

void fragment() {
	float t = TIME;
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec4 a = texture(matter, vec3(wp.xz * 0.090 + vec2(t * 0.018, t * 0.012), 15.0));
	vec4 b = texture(matter, vec3(wp.zx * 0.052 - vec2(t * 0.009, t * 0.012), 15.0));
	vec2 k = (a.rg + b.rg - 1.0) * 0.55;
	float far = clamp(length(fwidth(wp.xz)) * 1.4, 0.0, 1.0);
	vec3 n = normalize(vec3(k.x * (1.0 - 0.7 * far), 1.0, k.y * (1.0 - 0.7 * far)));
	if (v.y < 0.0) {   // from below
		n = -n;
	}
	float s = shore_at(wp.xz);
	float beach = 1.0 - smoothstep(0.35, 1.3, UV.x);      // 1 where it gets shallow, 0 at the harbour walls
	float px = fwidth(s) * 0.75 + 0.012;
	float w = wobble(wp.xz);
	float e = wash(wp.xz, s, t, beach);
	// colours, brighter where the sun gets to the bottom
	vec3 c = mix(vec3(0.60, 0.96, 0.90), vec3(0.20, 0.86, 0.87), smoothstep(0.0, 4.5, s));
	c = mix(c, vec3(0.055, 0.66, 0.84), smoothstep(3.0, 16.0, s));
	c = mix(c, vec3(0.030, 0.50, 0.80), smoothstep(12.0, 60.0, s + 30.0 * smoothstep(29.0, 30.0, s)));
	c *= 0.97 + 0.07 * smoothstep(0.44, 0.60, a.b * 0.5 + b.b * 0.5);   // a few big soft shapes
	c = mix(c, vec3(0.80, 1.0, 0.96), smoothstep(0.55, 0.80, a.a) * 0.20 * (1.0 - smoothstep(2.0, 11.0, s)));   // the net of light on the bottom
	vec3 water = mix(c * c, vec3(0.010, 0.030, 0.075) + c * c * 0.055, night);
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	vec3 up = textureLod(clouds, sky_uv(r), 3.0 + far).rgb;
	vec3 m = add_clouds(sky_plain(r, night), up, night);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0);
	vec3 col = mix(water, m * m, min(f, 0.42));
	float sun = max(dot(normalize(r), SUN), 0.0);
	col += mix(vec3(1.0, 0.95, 0.82) * (5.0 * pow(sun, 380.0) + 0.35 * pow(sun, 40.0)), vec3(0.30, 0.34, 0.46) * (1.6 * pow(sun, 300.0) + 0.10 * pow(sun, 24.0)), night);
	// small waves coming in: thin arcs that taper at both ends
	float q = s / 4.2 + t * 0.085 + w * 0.14;
	float row = floor(q);
	float taper = smoothstep(0.05, 0.75, sin(wp.x * 0.21 + row * 2.3 + wp.z * 0.03));
	float arc = abs(fract(q) - 0.5) * 4.2;
	float roll = (1.0 - smoothstep(0.10 * taper - px * 0.5, 0.10 * taper + px, arc)) * step(0.02, taper) * smoothstep(1.3, 2.4, s) * (1.0 - smoothstep(8.0, 11.0, s)) * beach_or_near(UV.x);
	float net = texture(matter, vec3(wp.xz * 0.21 + vec2(t * 0.010, 0.0), 15.0)).a;
	float white = max(foam_edge(e, net, w, px), roll * 0.85);
	col = mix(col, mix(vec3(0.97, 1.0, 1.0), vec3(0.14, 0.18, 0.28), night), white);
	ALBEDO = to_screen(col);
	float film = max(smoothstep(-px, px, e), 1.0 - beach);
	ALPHA = clamp(max(film * mix(0.42, 0.96, 1.0 - exp(-max(s, 0.0) * 0.32)), white), 0.0, 0.985);
}
