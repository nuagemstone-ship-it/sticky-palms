shader_type spatial;
render_mode unshaded;
// Paper on a wall: the map, posters, the pin board. Lit like the room.
#include "res://scripts/shade.gdshaderinc"
uniform sampler2D art : filter_linear_mipmap_anisotropic;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // which part of the picture: from x, y, size x, y

void fragment() {
	vec3 c = texture(art, part.xy + UV * part.zw).rgb;
	ALBEDO = to_screen(c * c * vec3(1.04, 0.99, 0.92) * mix(1.0, 0.72, night));
}
