shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Clean glass you can look through. It only shows where it catches the sky.
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"

void fragment() {
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float c = abs(dot(v, n));
	ALBEDO = mirror(reflect(-v, n), 1.5, night);
	ALPHA = 0.06 + 0.60 * pow(1.0 - c, 4.0);
}
