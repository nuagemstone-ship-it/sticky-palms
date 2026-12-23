shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// A painted sky on a big ball: soft bands and brush clouds.
#include "look.gdshaderinc"
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	vec3 p = VERTEX * 330.0 + CAMERA_POSITION_WORLD;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec3 v = normalize(dir);
	vec3 c = sky_tone(v);
	float a = atan(v.x, v.z) / 6.2831853;
	float lod = 3.0 * smoothstep(0.75, 1.0, abs(v.y));        // chosen by hand: no dotted line where the circle closes
	float t = textureLod(brush, vec2(a * 3.0, v.y * 1.7), lod).g * 0.7 + textureLod(brush, vec2(a * 7.0 + 0.3, v.y * 4.6), lod).r * 0.3;
	float cloud = smoothstep(0.52, 0.66, t) * smoothstep(-0.05, 0.16, v.y) * (1.0 - smoothstep(0.55, 0.95, v.y));
	c = mix(c, haze_low * 1.12 + vec3(0.10, 0.07, 0.05), cloud * 0.55);
	c *= 1.0 + (textureLod(brush, vec2(a * 4.0, v.y * 2.2), lod).r - 0.5) * 0.10;
	ALBEDO = c;
}
