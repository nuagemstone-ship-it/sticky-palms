shader_type spatial;
render_mode unshaded, depth_draw_never;
// Spray paint on the walls of the storm drains. Lit by the same light map as the concrete behind it.
#include "res://scripts/shade.gdshaderinc"
uniform sampler2D light_map : filter_linear;
uniform sampler2D art : filter_linear_mipmap_anisotropic;

void fragment() {
	vec4 a = texture(art, UV);
	vec4 m = texture(light_map, UV2);
	vec3 lite = night_light(m.rgb) + mix(shade_color * min(m.a * 2.0, 1.0) * 0.75, moon_color * m.a, night);
	ALBEDO = to_screen(a.rgb * a.rgb * lite);
	ALPHA = a.a * 0.92;
}
