shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// The surface of the sea, from above and from below: broad painted patches, soft light lines, and rings of foam around everything that sticks out.
#include "res://scripts/haze.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform sampler2D shore : filter_linear, repeat_disable;   // r = distance to the shore / 6 m, g = depth / 30 m
uniform vec4 map;      // x0, z0, width, depth of the map
uniform vec3 shallow = vec3(0.34, 0.88, 0.84);
uniform vec3 deep = vec3(0.03, 0.26, 0.50);
global uniform float haze_under;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float up = 0.07 * sin(wp.x * 0.45 + t * 0.9) + 0.06 * sin(wp.z * 0.55 - t * 0.8 + wp.x * 0.2);
	VERTEX.y += up;
	wp.y += up;
}
void fragment() {
	float t = TIME;
	vec2 m = texture(shore, (wp.xz - map.xy) / map.zw).rg;
	float a = texture(paint, wp.xz * 0.070 + vec2(t * 0.010, t * 0.006)).g;
	float b = texture(paint, wp.zx * 0.055 - vec2(t * 0.008, t * 0.011)).g;
	float far = m.r * 6.0, down = m.g * 30.0;
	float edge = far + 0.12 * sin(t * 1.4 + wp.x * 1.7 + wp.z * 2.1) - (1.0 - a) * 0.35;
	float foam = (1.0 - smoothstep(0.35, 0.45, edge)) + 0.6 * (smoothstep(0.85, 0.92, edge) - smoothstep(1.10, 1.18, edge));
	foam *= step(0.02, far + 0.02);
	float lines = smoothstep(0.50, 0.60, (1.0 - a) + (1.0 - b) * 0.8 - 0.25);
	vec3 e = wp - CAMERA_POSITION_WORLD;
	float d = length(e);
	vec3 r = e / d;
	vec3 col;
	if (haze_under > 0.5) {      // from below: bright where the sky shines through, dark painted patches everywhere else
		float w = smoothstep(0.30, 0.92, r.y + (a - 0.5) * 0.30);
		float k = smoothstep(0.42, 0.52, a * 0.6 + b * 0.5);
		col = mix(mix(vec3(0.10, 0.50, 0.66), vec3(0.03, 0.27, 0.50), k), mix(vec3(0.62, 0.96, 1.0), vec3(0.26, 0.74, 0.86), k), w);
		col += vec3(0.30, 0.38, 0.34) * lines * (0.25 + 0.5 * w);
		col = mix(col, vec3(0.86, 1.0, 1.0), clamp(foam, 0.0, 1.0) * 0.8);
		ALPHA = 0.90;
		FOG = haze(r, d * 0.75);
	} else {
		float k = 0.34 * smoothstep(0.7, 1.0, down + (a - 0.5)) + 0.33 * smoothstep(2.6, 3.2, down + (a - 0.5) * 1.5) + 0.33 * smoothstep(6.0, 7.0, down + (a - 0.5) * 3.0);
		float up = clamp(-r.y, 0.0, 1.0);
		col = mix(shallow, deep, k) + shallow * lines * 0.26 + vec3(0.75, 0.95, 1.0) * smoothstep(0.62, 0.70, a * b) * smoothstep(0.75, 0.25, up) * 0.35;
		col = mix(col, vec3(0.92, 1.0, 0.98), clamp(foam, 0.0, 1.0) * 0.9);
		ALPHA = clamp(mix(0.55, 0.92, k) + (1.0 - up) * 0.2 + foam * 0.35, 0.0, 0.97);
		FOG = haze(r, d);
	}
	ALBEDO = col;
	ALPHA *= 1.0 - step(0.95, m.g);      // no sea surface inside the dry tunnels that go below it
}
