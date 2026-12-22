shader_type spatial;
render_mode unshaded, cull_front;
// The thin outline around people, drawn like the one around everything else (see ink.gdshader).
#include "res://scripts/people.gdshaderinc"
varying vec3 ink;

void vertex() {
	int id = int(INSTANCE_CUSTOM.x + 0.5);
	int k = int(COLOR.a * 15.0 + 0.5);
	vec4 fit = texelFetch(who, ivec2(8, id), 0);
	vec4 skin = texelFetch(who, ivec2(9, id), 0);
	vec3 c = COLOR.rgb * COLOR.rgb;
	if (!worn(id, UV2.x)) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float hem = k == 7 ? UV.x - fit.z : (k == 8 ? UV.x - fit.w : -1.0);
		int at = k == 1 || k == 9 || (hem > 0.0) ? 9 : (k == 5 || k == 10 ? 14 : (k == 2 || k == 7 ? 10 : (k == 3 || k == 8 ? 12 : (k == 4 ? 13 : (k == 6 ? 15 : -1)))));
		ink = at < 0 ? c : c * texelFetch(who, ivec2(at, id), 0).rgb;
		VERTEX += NORMAL * (UV2.y * skin.a * 0.055 + (hem < 0.0 && (k == 7 || k == 8) ? 0.0055 : 0.0));
		move_skin(id, CUSTOM0.xy, VERTEX, NORMAL);
		vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 n = mat3(MODELVIEW_MATRIX) * NORMAL;
		float w = 1.0 - smoothstep(5.0, 11.0, length(p));
		p *= 1.0015;
		vec4 q = PROJECTION_MATRIX * vec4(p, 1.0);
		vec2 d = vec2(PROJECTION_MATRIX[0][0] * n.x, PROJECTION_MATRIX[1][1] * n.y) * VIEWPORT_SIZE;
		q.xy += d / max(length(d), 0.00001) * w * 2.0 / VIEWPORT_SIZE * q.w;
		POSITION = q;
	}
}

void fragment() {
	ALBEDO = to_screen(ink * mix(0.16, 0.030, night) + vec3(0.004, 0.006, 0.012));
}
