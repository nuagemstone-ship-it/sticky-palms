shader_type spatial;
render_mode unshaded, cull_disabled;
// Stylized magma: broad flowing bands in clear steps of colour, from dark crust to nearly white. UV2.x = 1 on the falls, where it runs down.
#include "res://scripts/sea.gdshaderinc"
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float step_(float a, float x, float s) { return smoothstep(a - s, a + s, x); }
void fragment() {
	vec3 e = w - CAMERA_POSITION_WORLD;
	float d = length(e), t = TIME;
	float h;
	if (UV2.x > 0.5) {
		float across = abs(UV.x - 1.0);
		h = 0.86 - across * across * 0.50 + 0.11 * sin(UV.y * 1.7 - t * 1.9 + across * 3.0) + 0.08 * sin(UV.y * 3.1 - t * 2.6 + UV.x * 5.0);
	} else {
		vec2 p = w.xz * 0.34;
		p += 1.25 * vec2(sin(p.y * 0.83 + t * 0.050), sin(p.x * 0.71 - t * 0.043 + 1.7));
		p += 0.62 * vec2(sin(p.y * 1.93 - t * 0.071 + 0.6), sin(p.x * 1.77 + t * 0.063));
		h = 0.50 + 0.17 * sin(p.x * 0.92 + p.y * 0.35 + t * 0.06) + 0.15 * sin(p.y * 1.04 - p.x * 0.28 - t * 0.05 + 2.0) + 0.05 * sin(length(p) * 1.6 - t * 0.35);
	}
	float s = clamp(fwidth(h) * 0.8, 0.002, 0.06);
	vec3 c = vec3(0.070, 0.016, 0.030);                        // crust
	c = mix(c, vec3(0.42, 0.022, 0.018), step_(0.34, h, s));
	c = mix(c, vec3(1.15, 0.085, 0.012), step_(0.42, h, s));
	c = mix(c, vec3(2.20, 0.36, 0.020), step_(0.52, h, s));
	c = mix(c, vec3(3.40, 1.05, 0.060), step_(0.63, h, s));
	c = mix(c, vec3(4.30, 2.50, 0.42), step_(0.75, h, s));
	c *= 0.94 + 0.08 * sin(t * 0.9 + h * 9.0);
	ALBEDO = to_screen(through_water(c, e / d, d * 0.75));
}
