shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Rooms and storm drains. The light map holds the lamps (rgb) and the daylight falling in (a: up to half = soft, above = straight sun).
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/matter.gdshaderinc"
uniform sampler2D light_map : filter_linear;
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
	vec4 m = texture(light_map, UV2);
	int s = kind == 0 ? int(UV.x + 0.5) : 0;
	vec3 n;
	vec3 alb = stuff(wp, wn, s, COLOR.rgb, n);
	float sun = smoothstep(0.52, 0.74, m.a) * clamp(0.38 + 0.78 * dot(n, SUN), 0.0, 1.05);
	float sky = min(m.a * 2.0, 1.0);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 lamps = night_light(m.rgb) * (0.92 + 0.12 * wn.y + 0.5 * (dot(n, v) - dot(wn, v)));
	vec3 lite = lamps + mix(shade_color * sky * 0.75 + key_color * sun * 0.95, moon_color * (sky + sun), night);
	vec3 e = alb * lite;
	e += lite * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0) * GLOSS[s] * 1.4;
	if (kind == 1) {   // slits of daylight in the ceiling of the drains
		e = COLOR.rgb * mix(1.0, 0.05, night);
	} else if (kind == 4) {
		e = COLOR.rgb * 1.5 + 0.08;
	} else if (kind == 3) {
		e += COLOR.rgb * 0.5;
	}
	ALBEDO = to_screen(alb) * 0.7;
	EMISSION = to_screen(e);
	ROUGHNESS = 1.0;
}

void light() {
	lamp_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT);
}
