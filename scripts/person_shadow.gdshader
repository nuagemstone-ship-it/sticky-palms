shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// The shadow of somebody standing or walking: feet, body and a big round head, falling to the same side as every other shadow.
#include "res://scripts/shade.gdshaderinc"
uniform sampler2D top_day : filter_linear;
uniform sampler2D roofs : filter_nearest;
varying vec2 at;
varying float sunny;
varying float tall;

void vertex() {
	at = VERTEX.xz;
	tall = INSTANCE_CUSTOM.x;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 t = w.xz / 256.0 + 0.5;
	float h = textureLod(roofs, t, 0.0).r * 31.875;
	sunny = h > 0.5 ? (w.y > h - 0.5 ? 1.0 : 0.0) : smoothstep(0.3, 0.65, textureLod(top_day, t, 0.0).r);
}

float stick(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 0.00001), 0.0, 1.0)) - r;
}

void fragment() {
	vec2 way = -SUN.xz / SUN.y * tall;
	float under = 1.0 - smoothstep(-0.16, 0.10, length(at) - 0.13);
	float body = min(min(stick(at, vec2(0.0), way * 0.46, 0.085), stick(at, way * 0.46, way * 0.76, 0.115)), length(at - way * 0.96) - 0.115);
	float cast = 1.0 - smoothstep(-0.02, 0.035, body);
	ALBEDO = vec3(0.09, 0.11, 0.22);
	ALPHA = max(under * 0.42, cast * 0.46 * sunny * (1.0 - night));
}
