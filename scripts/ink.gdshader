shader_type spatial;
render_mode unshaded, cull_front;
// The thin outline of round things: the same model once more, one pixel fatter, seen from the inside. It fades out in the distance.
#include "res://scripts/shade.gdshaderinc"
uniform float thick = 1.0;      // in pixels
uniform bool cards = false;     // trees and bushes: leave out the pictures of leaves
varying vec3 ink;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.y > 0.0) {   // sways with the leaves
		VERTEX.x += UV.y * sin(TIME * 1.7 + at.x * 1.3 + at.z * 0.9);
		VERTEX.z += UV.y * 0.7 * cos(TIME * 1.3 + at.x * 0.8 - at.z * 1.1);
	}
	ink = COLOR.rgb * COLOR.rgb;
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = mat3(MODELVIEW_MATRIX) * NORMAL;
	float w = thick * (1.0 - smoothstep(7.0, 18.0, length(p)));
	p *= 1.0015;   // just behind the thing itself
	vec4 c = PROJECTION_MATRIX * vec4(p, 1.0);
	vec2 d = vec2(PROJECTION_MATRIX[0][0] * n.x, PROJECTION_MATRIX[1][1] * n.y) * VIEWPORT_SIZE;
	c.xy += d / max(length(d), 0.00001) * w * 2.0 / VIEWPORT_SIZE * c.w;
	if (cards && (UV2.x > 0.02 || UV2.y < 0.98)) {   // a whole picture at once, so nothing gets stretched
		c = vec4(2.0, 2.0, 2.0, 1.0);
	}
	POSITION = c;
}

void fragment() {
	ALBEDO = to_screen(ink * mix(0.16, 0.030, night) + vec3(0.004, 0.006, 0.012));
}
