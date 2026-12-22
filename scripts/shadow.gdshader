shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// A soft shadow on the ground under something that can move. INSTANCE_CUSTOM: which way it falls (x, z), half its length, half its width.
#include "res://scripts/shade.gdshaderinc"
uniform sampler2D top_day : filter_linear;
varying vec2 at;
varying vec4 how;
varying float sunny;

void vertex() {
	at = VERTEX.xz;
	how = INSTANCE_CUSTOM;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	sunny = smoothstep(0.3, 0.65, textureLod(top_day, w.xz / 256.0 + 0.5, 0.0).r);
}

float box(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float under = 1.0 - smoothstep(-0.16, 0.10, box(at, vec2(how.w - 0.04, how.z - 0.04), 0.2));
	float cast = 1.0 - smoothstep(-0.05, 0.07, min(box(at - how.xy, vec2(how.w - 0.06, how.z - 0.30), 0.25), box(at - how.xy * 0.5, vec2(how.w, how.z), 0.22)));
	ALBEDO = vec3(0.09, 0.11, 0.22);
	ALPHA = max(under * 0.50, cast * 0.46 * sunny * (1.0 - night * 0.75));
}
