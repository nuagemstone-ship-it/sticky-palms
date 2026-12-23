
// The black and white skin. OPEN is only set for bodies that are damaged enough to look inside.
#include "look.gdshaderinc"
#include "skin.gdshaderinc"
#include "wounds.gdshaderinc"
uniform float hurt = 0.0;
varying vec3 wpos;
varying vec3 wn;
varying vec3 rpos;
varying vec3 rn;
varying vec3 rv;
varying vec3 root;     // blend with the parent, attached, stretched

void vertex() {
	int a = int(CUSTOM1.x + 0.5);
	rpos = VERTEX;
	rn = NORMAL;
	root = vec3(CUSTOM1.z, joints[a].x, joints[a].y);
	vec3 p = skinned(VERTEX, CUSTOM1, CUSTOM2.xyz);
	wpos = p;
	wn = normalize(bone(a, vec4(NORMAL, 0.0)));
	vec3 v = p - CAMERA_POSITION_WORLD;
	rv = vec3(bones[a * 3].x * v.x + bones[a * 3 + 1].x * v.y + bones[a * 3 + 2].x * v.z,
		bones[a * 3].y * v.x + bones[a * 3 + 1].y * v.y + bones[a * 3 + 2].y * v.z,
		bones[a * 3].z * v.x + bones[a * 3 + 1].z * v.y + bones[a * 3 + 2].z * v.z);
	VERTEX = p;        // these meshes always sit at the origin
#ifdef OPEN
	POSITION = nearer(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(p, 1.0)).xyz, xray * 0.30, 0.08);
#endif
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 r0 = normalize(rn);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float face = max(dot(-v, n), 0.0);
	float b = stroke(rpos, r0, 3.4);
#ifdef OPEN
	float rough = texture(brush, (abs(r0.y) > 0.7 ? rpos.xz : vec2(rpos.x + rpos.z, rpos.y)) * 3.1).r - 0.5;
	// a torn limb ends in a rough edge, a stretched one splits open
	if (root.y < 0.5) {
		if (root.x > 0.30 + rough * 1.1) {
			discard;
		}
	} else if (root.z > 0.012) {
		float band = 4.0 * root.x * (1.0 - root.x);
		if (band > 1.02 - smoothstep(0.0, 0.10, root.z) * 0.95 + rough * 0.7) {
			discard;
		}
	}
#endif
	vec3 base = lin(COLOR.rgb);
	base *= 1.0 + b * 0.70;
	vec3 lit = lit_by(n, COLOR.a, 1.0) + flash_light(wpos, n);
	vec3 r = reflect(v, n);
	float f = pow(1.0 - face, 3.0);
	vec3 c;
	if (UV.x > 1.5) {            // a clean cut: skin, then fibers
		float rim = UV.y;
		c = rim > 0.90 + b * 0.05 ? vec3(0.16, 0.155, 0.165) * lit : inside(rpos, r0, 0.5 + 0.5 * sin(rim * 21.0 + b * 3.0)) * lit * 1.5;
	} else if (UV.x > 0.5) {
		c = inside(rpos, r0, 0.7) * lit * 1.3;
	} else {
		c = base * lit;
		c += (sky_tone(r) * (0.030 + 0.22 * f) + pow(max(dot(r, SUN), 0.0), 18.0) * 0.05) * COLOR.a * (1.0 + b);
	}
	vec3 q = normalize(rv);
	vec3 slide = (q - r0 * dot(q, r0)) / max(-dot(q, r0), 0.25);   // looking down into a hole
	for (int i = 0; i < marks; i++) {
		vec4 a = marks_a[i];
		vec3 ab = marks_b[i].xyz - a.xyz;
		float kind = marks_b[i].w;
		vec3 ap = rpos - a.xyz;
		float t = clamp(dot(ap, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
		float d = length(ap - ab * t);
		if (d > a.w * 2.4) {
			continue;
		}
		if (kind > 2.5) {
#ifdef OPEN
			float edge = a.w * (0.86 + rough * 1.0);
			if (d < edge) {
				discard;
			}
			// split, lifted skin around the opening
			float k = 1.0 - clamp((d - edge) / (a.w * 0.42), 0.0, 1.0);
			c = mix(c, inside(rpos * 1.7, r0, 0.8) * lit * 1.4 + vec3(0.09) * lit * step(0.72, k), smoothstep(0.0, 0.35, k));
			float crack = abs(texture(brush, rpos.xy * 5.0 + rpos.z * 3.0).r - 0.5);
			c *= mix(0.25, 1.0, smoothstep(0.0, 0.05, crack + smoothstep(1.2, 2.2, d / a.w) * 0.2));
#endif
			continue;
		}
		if (kind > 1.5) {
			c *= mix(0.16, 1.0, smoothstep(a.w * 0.2, a.w * 2.2, d + b * a.w * 0.9));
			continue;
		}
		float rad = a.w * (1.0 + b * 0.55) * (kind > 0.5 ? mix(1.0, 0.25, abs(t * 2.0 - 1.0)) : 1.0);
		if (d < rad) {
			vec3 deep = ap + slide * rad * 1.5;
			float t2 = clamp(dot(deep, ab) / max(dot(ab, ab), 1e-8), 0.0, 1.0);
			float d2 = length(deep - ab * t2);
			c = mix(vec3(0.004), inside(rpos * 2.0, r0, 1.0) * lit * 1.8, smoothstep(rad * 0.75, rad * 1.5, d2));
		} else if (d < rad * 1.6) {
			float k = 1.0 - (d - rad) / (rad * 0.6);
			c = mix(c, vec3(0.125, 0.12, 0.13) * lit * (1.0 + b * 1.6), k * 0.95);
		}
	}
#ifdef OPEN
	if (xray > 0.5) {
		c = mix(vec3(0.030, 0.042, 0.058), vec3(0.105, 0.135, 0.165), pow(1.0 - face, 2.0)) * (1.0 + b * 0.5);
	}
#endif
	ALBEDO = haze(c + vec3(0.55, 0.53, 0.52) * hurt, wpos, CAMERA_POSITION_WORLD);
}
