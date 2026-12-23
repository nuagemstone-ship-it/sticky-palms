shader_type spatial;
render_mode unshaded;
// Clean low-poly rock: one colour and one step of light per facet, all baked by tools/worldgen.py. No textures on it. Only the sand has soft ripples.
// COLOR = paint, a = sand. CUSTOM0 = the glow around it (rgb) and the sky above it (a), corners a little darker.
#include "res://scripts/sea.gdshaderinc"
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 w;
varying vec3 wn;
varying vec4 lit;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	lit = vec4(CUSTOM0.rgb * CUSTOM0.rgb * 2.0, CUSTOM0.a * CUSTOM0.a);
}
void fragment() {
	vec3 n = normalize(wn);
	float sand = COLOR.a;
	vec3 to_eye = CAMERA_POSITION_WORLD - w;
	float d = length(to_eye);
	vec3 v = to_eye / d;
	float near = exp(-d * 0.07);
	vec3 c = COLOR.rgb * COLOR.rgb;
	c *= mix(1.0, 0.94 + (texture(ground, w.xz * 0.21).g - 0.4) * 0.24 * (0.35 + 0.65 * near), sand);
	float s = clamp(dot(n, SUN) * 0.78 + 0.22, 0.0, 1.0);
	s = mix(floor(s * 5.0 + 0.5) * 0.2, s, sand);          // sunlight in steps on rock
	vec3 sun = sunlight(w.y);
	float dance = caustic(w, TIME) * smoothstep(0.0, 0.7, n.y) * mix(0.55, 1.0, sand);
	vec3 light = lit.rgb + sun * lit.a * (s * (0.66 + dance) + 0.16) + sea_mid * lit.a * (0.55 + 0.45 * n.y) * 0.55 + sea_mid * 0.10;
	c *= light;
	// close to the lava rock glows from below, in soft bands
	vec3 q = (w - vec3(0.0, -50.0, 86.0)) / vec3(27.0, 14.0, 21.0);
	float hot = smoothstep(1.15, 0.7, length(q)) * smoothstep(-51.2, -55.4, w.y);
	hot = floor(hot * 5.0 + 0.5) * 0.2;
	c += vec3(1.05, 0.17, 0.02) * hot * hot * (0.88 + 0.12 * sin(TIME * 0.8 + w.x * 0.3));
	ALBEDO = to_screen(through_water(c, -v, d));
}
