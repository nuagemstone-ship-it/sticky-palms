shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Shafts of sunlight. They stand on a grid that wraps around you and only shine where the sun really gets through.
#include "res://scripts/sea.gdshaderinc"
varying vec2 uv;
varying float amount;
void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 grid = INSTANCE_CUSTOM.xy * 44.0;
	vec2 at = grid + round((cam.xz - grid) / 44.0) * 44.0;
	uv = VERTEX.xy + vec2(0.5, 0.0);        // x 0..1, y 0 (top) .. 1 (bottom)
	float y = -0.2 - uv.y * 26.0;
	vec3 mid = vec3(at.x, y, at.y) + vec3(SUN.x, 0.0, SUN.z) / SUN.y * y;
	vec2 to = normalize(cam.xz - mid.xz + 0.001);
	float wide = (0.7 + 1.9 * INSTANCE_CUSTOM.z) * (1.0 + uv.y * 0.8);
	vec3 p = mid + vec3(-to.y, 0.0, to.x) * (uv.x - 0.5) * wide;
	float far = length(cam.xz - at);
	amount = smoothstep(21.5, 13.0, far) * smoothstep(2.0, 6.0, far) * place(p + vec3(0.0, 0.5, 0.0)).a;
	amount *= (0.45 + 0.55 * sin(TIME * (0.25 + 0.3 * INSTANCE_CUSTOM.w) + INSTANCE_CUSTOM.w * 40.0)) * (1.0 - sea_above) * exp(-uv.y * 1.6) * (1.0 - uv.y);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}
void fragment() {
	float x = uv.x * 2.0 - 1.0;
	float streak = 0.55 + 0.45 * sin(uv.x * 17.0 + TIME * 0.3);
	ALBEDO = vec3(0.45, 0.85, 0.85) * max(amount, 0.0) * pow(max(1.0 - x * x, 0.0), 1.5) * streak * 0.26;
}
