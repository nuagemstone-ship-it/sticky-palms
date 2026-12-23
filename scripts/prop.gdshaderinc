// Every model: corals, fish, tools, treasure. COLOR = paint (its square root), a * 2 = glow. UV.x = polished. UV.y = how far it sways.
#include "res://scripts/sea.gdshaderinc"
uniform vec3 tint = vec3(1.0);
uniform float flash = 0.0;
uniform float bright = 1.0;
varying vec3 w;
varying vec3 wn;
varying vec4 lit;
varying float shine;
varying float glow;
#ifdef SWIM
// 1 fish: tail beats sideways, 2 whale and dolphin: up and down, 3 ray: wings, 4 turtle: flippers, 5 jellyfish: bell, 6 seahorse / octopus: gentle
uniform int swim = 1;
uniform float beat = 1.0;
uniform float phase = 0.0;
uniform float len = 0.5;
#endif
void vertex() {
	COLOR.rgb *= COLOR.rgb;
	glow = COLOR.a * 2.0;
	shine = UV.x;
	if (UV.x < -0.5) {      // ink lines of older models: not here
		VERTEX = vec3(0.0);
	}
#ifdef SWIM
	float t = TIME * beat * 6.0 + phase;
	float back = VERTEX.z / len;      // 0 middle, + tail
	if (swim == 1) {
		VERTEX.x += sin(t - back * 3.2) * (0.035 + 0.16 * smoothstep(-0.3, 0.55, back)) * len;
	} else if (swim == 2) {
		VERTEX.y += sin(t - back * 2.6) * 0.13 * smoothstep(-0.25, 0.55, back) * len + sin(t * 0.5) * abs(VERTEX.x) * 0.12;
	} else if (swim == 3) {
		VERTEX.y += sin(t - abs(VERTEX.x) / len * 1.6) * pow(abs(VERTEX.x) / len, 1.4) * 0.42 * len;
	} else if (swim == 4) {
		float f = max(0.0, abs(VERTEX.x) / len - 0.30);
		VERTEX.y += sin(t - f * 2.0) * f * 0.85 * len;
		VERTEX.z += cos(t) * f * 0.25 * len;
	} else if (swim == 5) {
		float open = sin(t - VERTEX.y / len * 1.5);
		VERTEX.xz *= 1.0 + open * 0.13 * (1.0 - smoothstep(0.0, 0.5, VERTEX.y / len));
		VERTEX.x += sin(t * 0.5 + VERTEX.y / len * 2.4) * 0.14 * len * smoothstep(0.0, -1.6, VERTEX.y / len);
		VERTEX.z += cos(t * 0.43 + VERTEX.y / len * 2.0) * 0.14 * len * smoothstep(0.0, -1.6, VERTEX.y / len);
	} else {
		VERTEX.x += sin(t + VERTEX.y / len * 5.0) * 0.03 * len;
		VERTEX.z += UV.y * sin(t * 0.8 + VERTEX.x * 9.0);
	}
#endif
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.y > 0.0) {       // everything that grows moves with the swell
		vec3 foot = MODEL_MATRIX[3].xyz;
#ifdef FLORA
		float k = UV.y * length(MODEL_MATRIX[1].xyz);
		glow *= 0.72 + 0.28 * sin(TIME * 0.9 + foot.x * 0.7 + foot.z * 0.9);
#else
		float k = UV.y;
#endif
		vec3 off = vec3(sin(TIME * 0.85 + foot.x * 0.22 + w.y * 0.35), 0.0, cos(TIME * 0.67 + foot.z * 0.25 + w.y * 0.31) * 0.8) * k;
		w += off;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lit = place(w + wn * 0.25);
}
vec3 look(vec3 n, vec3 v, float d, vec3 paint, float t) {
	float up = n.y * 0.5 + 0.5;
	float s = clamp(dot(n, SUN) * 0.62 + 0.38, 0.0, 1.0);
	vec3 sun = sunlight(w.y);
	vec3 light = lit.rgb * (0.72 + 0.40 * up) + sun * lit.a * (s * (0.80 + 0.8 * caustic(w, t) * smoothstep(-0.3, 0.6, n.y)) + 0.16) + sea_mid * (lit.a * 0.40 * up + 0.12);
	float side = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	vec3 c = paint * light * bright + paint * glow * 1.5;
	c += (lit.rgb * 0.6 + sun * lit.a * 0.35) * pow(side, 3.0) * (0.12 + 0.5 * shine) * (0.5 + paint);
	if (shine > 0.02) {
		vec3 r = reflect(-v, n);
		float sky = smoothstep(0.55, 0.9, r.y);
		c += shine * (mix(water(r), vec3(0.9, 1.1, 1.1), sky * lit.a) + lit.rgb * 0.5) * (0.10 + 0.55 * pow(side, 3.0)) * (0.35 + paint) + shine * sun * lit.a * pow(max(dot(r, SUN), 0.0), 26.0) * 0.9 + shine * lit.rgb * pow(max(dot(n, normalize(v + vec3(0.2, 0.8, 0.3))), 0.0), 30.0) * 0.9;
	}
	return mix(c, vec3(1.3), flash);
}
void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - w;
	float d = length(to_eye);
	vec3 v = to_eye / d;
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	ALBEDO = to_screen(through_water(look(n, v, d, COLOR.rgb * tint, TIME), -v, d));
}
