// Fog that knows where you look: lighter towards the surface, darker towards the deep. The colours glide from place to place (scripts/world.gd).
global uniform vec3 haze_mid;
global uniform vec3 haze_up;
global uniform vec3 haze_down;
global uniform float haze_k;
vec3 haze_colour(vec3 dir) {
	vec3 c = mix(haze_mid, haze_up, smoothstep(0.05, 0.95, dir.y));
	return mix(c, haze_down, 1.0 - smoothstep(-0.85, 0.0, dir.y));
}
// The engine wants fog in linear light, but takes ALBEDO and EMISSION as they look on screen.
vec3 to_linear(vec3 c) { return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }
vec4 haze(vec3 dir, float d) { return vec4(to_linear(haze_colour(dir)), 1.0 - exp(-pow(d * haze_k, 1.25))); }
