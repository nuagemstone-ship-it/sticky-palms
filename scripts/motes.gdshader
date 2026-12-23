shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Tiny things floating in the water, always around you.
#include "res://scripts/sea.gdshaderinc"
varying vec2 uv;
varying vec3 c;
void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = INSTANCE_CUSTOM.xyz * 15.0 + vec3(sin(TIME * 0.21 + INSTANCE_CUSTOM.w * 30.0), -TIME * 0.04 + sin(TIME * 0.3 + INSTANCE_CUSTOM.x * 20.0) * 0.4, cos(TIME * 0.17 + INSTANCE_CUSTOM.w * 50.0)) * 0.6;
	p = cam + mod(p - cam, 15.0) - 7.5;
	uv = VERTEX.xy * 2.0;
	float d = length(p - cam);
	vec4 l = place(p);
	c = (l.rgb * 0.7 + vec3(0.55, 0.75, 0.70) * l.a * exp(p.y * 0.03) + sea_mid * 0.25) * smoothstep(7.4, 4.0, d) * smoothstep(0.25, 0.8, d) * (p.y < -0.1 ? 1.0 : 0.0);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xy += VERTEX.xy * (0.008 + 0.016 * INSTANCE_CUSTOM.w);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() { ALBEDO = c * max(1.0 - dot(uv, uv), 0.0) * 0.8; }
