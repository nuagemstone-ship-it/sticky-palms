shader_type spatial;
render_mode unshaded;
// Glass of a shop that is closed: the same simple window as on the houses. UV.x: its number + 0 to 1 across, UV.y: 0 to 1 up.
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"
#include "res://scripts/window.gdshaderinc"
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = to_screen(window(vec2(dot(wp, vec3(n.z, 0.0, -n.x)), wp.y), vec2(fract(UV.x), UV.y), floor(UV.x), false, shade_color * 0.9 + key_color * 0.35, v, n));
}
