// The look of everything: one tone of light per facet, a soft brush over it, coloured haze in the distance.
const vec3 SUN = vec3(-0.5012, 0.6923, -0.5191);
const vec3 SUN_COL = vec3(1.22, 1.04, 0.84);
const vec3 SKY_COL = vec3(0.40, 0.50, 0.74);
const vec3 LOW_COL = vec3(0.42, 0.34, 0.36);
const vec3 INK = vec3(0.020, 0.014, 0.026);

uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
global uniform vec4 flash_at;    // xyz where, w how strong: muzzle flashes and explosions light things up
global uniform vec3 haze_low;
global uniform vec3 haze_high;
global uniform float haze_k;

vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 lit_by(vec3 n, float shade, float sun) {
	float d = dot(n, SUN);
	float s = smoothstep(-0.15, 0.95, d) * sun;
	vec3 up = mix(LOW_COL, SKY_COL, n.y * 0.5 + 0.5);
	return (up + SUN_COL * s) * shade;
}

float stroke(vec3 p, vec3 n, float scale) {
	vec3 a = abs(n);
	vec2 uv = a.y > a.x && a.y > a.z ? p.xz : (a.x > a.z ? p.zy : p.xy);
	vec3 t = texture(brush, uv * scale).rgb;
	return (t.r - 0.5) * 1.0 + (t.g - 0.5) * 0.45;
}

vec3 sky_tone(vec3 v) {
	float h = clamp(v.y * 1.6 + 0.10, 0.0, 1.0);
	vec3 c = mix(haze_low, haze_high, sqrt(h));
	float s = max(dot(v, SUN), 0.0);
	return c + vec3(0.55, 0.28, 0.10) * pow(s, 6.0) * 0.5;
}

vec3 haze(vec3 c, vec3 world, vec3 eye) {
	vec3 v = world - eye;
	float d = length(v);
	float k = max(1.0 - exp(-max(d - 6.0, 0.0) * haze_k), smoothstep(5.0, 42.0, -world.y));      // everything far below melts away
	return mix(c, sky_tone(v / max(d, 0.001)), k);
}

vec3 flash_light(vec3 p, vec3 n) {
	vec3 to = flash_at.xyz - p;
	float d2 = dot(to, to);
	float facing = dot(n, to) / sqrt(d2 + 0.01) * 0.5 + 0.5;
	return min(vec3(1.0, 0.72, 0.38) * flash_at.w * facing * 0.42 / (1.0 + d2 * 1.6), vec3(1.5));
}

// From the world back into a turned and scaled object, without a full matrix inverse.
vec3 back(mat4 m, vec3 v) {
	return vec3(dot(m[0].xyz, v) / dot(m[0].xyz, m[0].xyz), dot(m[1].xyz, v) / dot(m[1].xyz, m[1].xyz), dot(m[2].xyz, v) / dot(m[2].xyz, m[2].xyz));
}
