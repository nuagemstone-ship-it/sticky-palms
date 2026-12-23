shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;
// Behind everything: the endless blue under water, or the sky above it.
#include "res://scripts/haze.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
global uniform float haze_under;
varying vec3 dir;
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 r = normalize(dir);
	if (haze_under > 0.5) {
		ALBEDO = haze_colour(r);
	} else {
		vec3 c = mix(vec3(0.56, 0.82, 0.92), vec3(0.09, 0.36, 0.78), smoothstep(0.0, 0.7, r.y));
		vec2 p = r.xz / max(r.y + 0.18, 0.08) * 0.10 + TIME * 0.0006;
		float k = texture(paint, p).r * 0.65 + texture(paint, p * 2.3 + 0.3).r * 0.35;
		c = mix(c, vec3(1.0, 0.99, 0.94), smoothstep(0.56, 0.60, k) * smoothstep(0.02, 0.2, r.y) * 0.9);
		float s = dot(r, normalize(vec3(0.28, 0.93, 0.21)));
		c = mix(c, vec3(1.0, 0.95, 0.72), smoothstep(0.985, 0.988, s) + 0.35 * smoothstep(0.90, 0.985, s));
		ALBEDO = c;
	}
	FOG = vec4(0.0);
}
