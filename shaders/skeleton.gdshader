shader_type spatial;
render_mode unshaded, cull_back;
#include "look.gdshaderinc"
#include "skin.gdshaderinc"
#include "wounds.gdshaderinc"
uniform float soft = 0.0;      // organs: not in the x-ray
varying vec3 wpos;
varying vec3 wn;
varying vec3 rpos;
varying vec3 rn;
varying float broken;

void vertex() {
	int a = int(CUSTOM1.x + 0.5);
	rpos = VERTEX;
	rn = NORMAL;
	wpos = bone(a, vec4(VERTEX, 1.0));
	wn = normalize(bone(a, vec4(NORMAL, 0.0)));
	broken = joints[a].z;
	VERTEX = wpos;        // these meshes always sit at the origin
	POSITION = nearer(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(wpos, 1.0)).xyz, xray * 0.62, 0.0);
}

void fragment() {
	if (soft * xray > 0.5) {
		discard;
	}
	vec3 n = normalize(wn);
	vec3 r0 = normalize(rn);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float face = max(dot(-v, n), 0.0);
	float b = stroke(rpos, r0, 6.0);
	vec3 lit = lit_by(n, COLOR.a, 1.0) + flash_light(wpos, n);
	vec3 c;
	if (UV.x > 1.5) {        // sawn through: hard edge, dark marrow
		c = mix(vec3(0.045, 0.040, 0.043) * (1.0 + b * 2.0), vec3(0.74, 0.70, 0.62), smoothstep(0.50, 0.60, UV.y + b * 0.08)) * lit;
	} else {
		c = lin(COLOR.rgb) * (1.0 + b * 0.75) * lit;
	}
	float vein = abs(texture(brush, (abs(r0.y) > 0.6 ? rpos.xz : vec2(rpos.x + rpos.z * 0.7, rpos.y)) * 19.0).g - 0.55);
	for (int i = 0; i < marks; i++) {
		float kind = marks_b[i].w;
		if (kind > 0.5 && kind < 2.5) {
			continue;
		}
		float d = distance(rpos, marks_a[i].xyz);
		float reach = kind > 2.5 ? marks_a[i].w * 1.6 : marks_a[i].w * 4.0;
		if (d < reach) {
			float k = 1.0 - d / reach;
			c *= mix(1.0, 0.16, (1.0 - smoothstep(0.006, 0.020, vein)) * smoothstep(0.0, 0.4, k));
			c *= mix(1.0, 0.25, smoothstep(0.72, 0.86, k + b * 0.2));
		}
	}
	c *= 0.30 + 0.70 * smoothstep(0.02, 0.34, face);       // drawn edge
	if (xray > 0.5) {
		vec3 hue = mix(vec3(1.05, 1.10, 1.12), vec3(1.6, 0.62, 0.10) * (1.0 + 0.45 * sin(TIME * 7.0)), broken);
		c = mix(hue * 0.16, hue, smoothstep(0.0, 0.7, face) * COLOR.a) * (0.85 + b * 0.4);
		c *= (UV.x > 1.5 && UV.y < 0.5) ? 0.4 : mix(0.03, 1.0, smoothstep(0.12, 0.45, COLOR.g));
	}
	ALBEDO = haze(c, wpos, CAMERA_POSITION_WORLD);
}
