shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Roads, pavements, lawns, sand. COLOR = paint, COLOR.a * 64 = material (+ 32: painted lines).
// The light maps are pictures of the city seen from above.
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"
#include "res://scripts/matter.gdshaderinc"
#include "res://scripts/foam.gdshaderinc"
uniform sampler2D top_day : filter_linear_mipmap_anisotropic;
uniform sampler2D top_night : filter_linear_mipmap;
varying vec3 wp;
varying flat vec3 wn;
varying flat int kind;

void vertex() {
	COLOR.rgb = lively(COLOR.rgb * COLOR.rgb);
	kind = int(COLOR.a * 64.0 + 0.5);
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	int m = kind & 31;
	vec3 n;
	vec3 c = stuff(wp, wn, m, COLOR.rgb, n);
	float dry = 1.0;
	if (m == 7 || m == 8) {   // sand and grass: one colour. Soft big patches that you only notice from far away.
		float away = smoothstep(6.0, 26.0, length(VERTEX));
		float dab = smoothstep(0.35, 0.65, texture(matter, vec3(m == 8 ? vec2(wp.x * 0.085 + wp.z * 0.050, wp.z * 0.034 - wp.x * 0.012) : wp.xz * 0.020, 0.0)).b * 8.0 - 3.5);
		c *= 1.0 - away * (m == 8 ? 0.115 : 0.040) * (1.0 - dab);
	} else {
		c *= 0.965 + 0.070 * smoothstep(0.42, 0.58, texture(matter, vec3(wp.xz * 0.031, 0.0)).b * 8.0 - 3.5);   // very big, soft patches so nothing looks repeated
	}
	vec2 t = wp.xz / 256.0 + 0.5;
	vec2 d = texture(top_day, t).rg;
	float vis = smoothstep(0.30, 0.64, d.r);
	float open = 0.26 + 0.74 * d.g;
	vec3 day = shade_color * open * (0.62 + 0.42 * wn.y + 0.5 * (n.y - wn.y)) + key_color * vis * clamp(0.38 + 0.78 * dot(n, SUN), 0.0, 1.05);
	vec3 dark = moon_color * (0.55 * open + 0.65 * vis) + (night > 0.0 ? night_light(texture(top_night, t).rgb) * (1.0 + 0.8 * (n.y - wn.y)) : vec3(0.0));
	vec3 e = c * mix(day, dark, night);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 sky = sky_plain(reflect(-v, n), night);
	e += sky * sky * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0) * GLOSS[m] * open;
	if (m == 7) {   // the beach gets a little darker to the water, and the waves wash over it
		float s = shore_at(wp.xz);
		if (s > -4.0) {
			float px = fwidth(s) * 0.75 + 0.012;
			float w = wobble(wp.xz);
			float front = wash(wp.xz, s, TIME, 1.0);
			e *= mix(vec3(1.0), vec3(0.84, 0.79, 0.74), smoothstep(-2.8, -0.1, s));
			e = mix(e, mix(vec3(0.34, 0.92, 0.80), vec3(0.03, 0.06, 0.13), night) * (0.55 + 0.45 * vis), smoothstep(-px, px, front) * 0.30);
			float net = texture(matter, vec3(wp.xz * 0.21 + vec2(TIME * 0.010, 0.0), 15.0)).a;
			e = mix(e, mix(vec3(0.97, 1.0, 1.0), vec3(0.14, 0.18, 0.28), night), foam_edge(front, net, w, px) * (1.0 - smoothstep(0.5, 1.6, s)));
		}
	}
	EMISSION = to_screen(e);
	ALBEDO = to_screen(c) * 0.7;
	ROUGHNESS = 1.0;
}

void light() {
	lamp_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT);
}
