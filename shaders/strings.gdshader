shader_type spatial;
render_mode unshaded, cull_disabled;
// Dark fibers between two halves that are being pulled apart. They snap one after the other.
// VERTEX.x = angle around the string, VERTEX.y = 0..1 along it, VERTEX.z = which string.
#include "look.gdshaderinc"
uniform vec3 from;
uniform vec3 to;
uniform float rad = 0.04;      // how wide the bundle is at the ends
uniform float thick = 0.012;
uniform float cut = 0.0;       // 0 whole, 1 pulled back completely
uniform float strain = 0.0;    // 0..1, how close to snapping
uniform float sag = 0.1;
uniform float time_ = 0.0;
varying vec3 wpos;
varying vec3 wn;

vec3 rnd(float i) {
	return fract(sin(vec3(i * 12.98 + 1.0, i * 78.23 + 2.0, i * 37.72 + 3.0)) * 43758.5) * 2.0 - 1.0;
}

uniform vec3 tip_a;            // where the strings meet; after they snap each half has its own loose end
uniform vec3 tip_b;

void vertex() {
	float t = VERTEX.y;
	float i = VERTEX.z;
	vec3 r1 = rnd(i);
	vec3 r2 = rnd(i + 17.0);
	float mine = clamp((strain - (0.25 + 0.65 * abs(rnd(i + 9.0).y))) * 5.0, 0.0, 1.0);
	float cut_ = max(cut, mine * 0.9);
	bool first = t < 0.5;
	vec3 root = first ? from : to;
	vec3 tip = first ? tip_a : tip_b;
	float k = first ? t * 2.0 : (1.0 - t) * 2.0;      // 0 at the body, 1 in the middle
	vec3 d = normalize(to - from + vec3(0.0001, 0.0002, 0.0));
	vec3 side = normalize(cross(d, abs(d.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, d);
	vec3 r = first ? r1 : r2;
	float len = 1.0 - cut_ * (0.35 + 0.55 * abs(r1.z));      // loose ends shrink back unevenly
	float kk = k * len;
	vec3 rm = (r1 + r2) * 0.5;
	vec3 fan = mix(side * r.x + up * r.y, (side * rm.x + up * rm.y) * 0.55, pow(kk, 0.55)) * rad;
	vec3 p = mix(root, tip, kk) + fan;
	p.y -= sag * (1.0 - (1.0 - kk) * (1.0 - kk)) * (0.25 + 0.95 * abs(r1.z));
	p += side * sin(time_ * 11.0 + i * 2.0 + t * 7.0) * 0.010 * kk * cut_;
	float w = thick * (0.42 + 1.5 * pow(1.0 - kk, 3.0)) * (0.55 + 0.95 * abs(rnd(i + 5.0).x));
	if (cut_ > 0.0) {
		w *= 1.0 - 0.93 * smoothstep(0.55, 1.0, k);
	}
	vec3 n = side * cos(VERTEX.x) + up * sin(VERTEX.x);
	p += n * w;
	wpos = p;
	wn = n;
	VERTEX = p;        // these meshes always sit at the origin
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 base = vec3(0.060, 0.054, 0.060);
	vec3 c = base * lit_by(n, 0.95, 1.0);
	c += pow(max(dot(reflect(v, n), SUN), 0.0), 9.0) * 0.045;
	c *= 0.72 + 0.28 * smoothstep(0.0, 0.45, -dot(v, n));
	ALBEDO = haze(c, wpos, CAMERA_POSITION_WORLD);
}
