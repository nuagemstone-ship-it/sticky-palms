shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Houses. COLOR = paint, COLOR.a * 8 = what it is, UV = material (painted walls) or window pattern, UV2 = place on the light maps.
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"
#include "res://scripts/matter.gdshaderinc"
#include "res://scripts/window.gdshaderinc"
uniform sampler2D day_map : filter_linear;      // r = sun, g = open sky
uniform sampler2D night_map : filter_linear;
varying vec3 wp;
varying flat vec3 wn;
varying flat int kind;

void vertex() {
	COLOR.rgb = lively(COLOR.rgb * COLOR.rgb);
	kind = int(COLOR.a * 8.0 + 0.5);
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec2 d = texture(day_map, UV2).rg;
	float seen = smoothstep(0.34, 0.62, d.r);
	float open = 0.30 + 0.70 * d.g;
	vec3 w = abs(wn);
	int m = kind == 0 ? int(UV.x + 0.5) : 0;
	vec3 n;
	vec3 alb = stuff(wp, wn, m, COLOR.rgb, n);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 day = shade_color * open * (0.90 + 0.18 * wn.y + 0.40 * (n.y - wn.y)) + key_color * seen * clamp(0.38 + 0.78 * dot(n, SUN), 0.0, 1.05) + key_color * 0.10 * d.g * (1.0 - w.y);
	vec3 dark = moon_color * (0.55 * open + 0.65 * seen) + (night > 0.0 ? night_light(texture(night_map, UV2).rgb) * (1.0 + 0.6 * (n.y - wn.y)) : vec3(0.0));
	vec3 lite = mix(day, dark, night);
	vec3 e = alb * lite;
	float rim = pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0) * GLOSS[m];
	vec3 sky = sky_plain(reflect(-v, n), night);
	e += sky * sky * rim * open;
	if (kind == 1 || kind == 2) {
		e = window(vec2(dot(wp, vec3(wn.z, 0.0, -wn.x)), wp.y), vec2(fract(UV.x), UV.y), floor(UV.x), kind == 2, day, v, wn);
	} else if (kind == 3) {
		e = mix(e * 0.80 + COLOR.rgb * 0.24, e + COLOR.rgb * 0.75, night);
	} else if (kind == 4) {
		e = mix(mix(COLOR.rgb, vec3(0.85), 0.62) * (0.62 + 0.45 * lite), COLOR.rgb * 1.75 + 0.12, night);
	} else if (kind >= 5) {   // rows of windows
		vec2 c = floor(UV), f = fract(UV), a = max(fwidth(UV), 0.0001);
		vec2 lo = kind == 5 ? vec2(0.05, 0.16) : vec2(0.25, 0.26), hi = kind == 5 ? vec2(0.95, 0.96) : vec2(0.75, 0.80);
		vec2 q = smoothstep(lo - a, lo + a, f) * (1.0 - smoothstep(hi - a, hi + a, f));
		float k = q.x * q.y;
		float far = clamp((max(a.x, a.y) - 0.18) * 3.0, 0.0, 1.0);
		k = mix(k, (hi.x - lo.x) * (hi.y - lo.y), far);
		float h = chance(c);
		e = mix(e, window(vec2(dot(wp, vec3(wn.z, 0.0, -wn.x)), wp.y), (f - lo) / (hi - lo), floor(h * 57.0) + 1.0, h < 0.40, day, v, wn), k);
		alb = mix(alb, vec3(0.03), k);
	}
	ALBEDO = to_screen(alb) * 0.7;
	EMISSION = to_screen(e);
	ROUGHNESS = 1.0;
}

void light() {
	lamp_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT);
}
