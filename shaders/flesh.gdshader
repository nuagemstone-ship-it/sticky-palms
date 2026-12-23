shader_type spatial;
render_mode unshaded, cull_disabled;
// What is under the skin: the same body, a little smaller, dark and fibrous. Deep openings go through it to the bones.
#include "look.gdshaderinc"
#include "skin.gdshaderinc"
#include "wounds.gdshaderinc"
varying vec3 wpos;
varying vec3 wn;
varying vec3 rpos;
varying vec3 rn;
varying vec3 root;

void vertex() {
	int a = int(CUSTOM1.x + 0.5);
	vec3 c = CUSTOM2.xyz;
	vec3 v = VERTEX - c;
	v = VERTEX - normalize(CUSTOM0.xyz) * min(0.0125, length(v) * 0.30);
	root = vec3(CUSTOM1.z, joints[a].x, joints[a].y);
	rpos = v;
	rn = NORMAL;
	vec3 p = skinned(v, CUSTOM1, c);
	if (UV.x > 1.5) {       // the cut itself is drawn by the skin
		p = bone(a, vec4(c, 1.0));
	}
	wpos = p;
	wn = normalize(bone(a, vec4(NORMAL, 0.0)));
	VERTEX = p;        // these meshes always sit at the origin
}

void fragment() {
	if (xray > 0.5) {
		discard;
	}
	vec3 r0 = normalize(rn);
	float rough = texture(brush, (abs(r0.y) > 0.7 ? rpos.xz : vec2(rpos.x + rpos.z, rpos.y)) * 3.7 + 0.3).r - 0.5;
	if (root.y < 0.5 && root.x > 0.62 + rough * 1.0) {
		discard;
	}
	if (root.y > 0.5 && root.z > 0.18) {        // threads that part one after the other
		float band = 4.0 * root.x * (1.0 - root.x);
		float line = texture(brush, vec2(atan(rpos.z, rpos.x + 0.001) * 0.9, rpos.y * 0.3)).r;
		if (band > 0.55 && line < 0.36 + (root.z - 0.18) * 0.45) {
			discard;
		}
	}
	for (int i = 0; i < marks; i++) {
		if (marks_b[i].w > 2.5 && marks_b[i].w < 3.5) {
			float d = distance(rpos, marks_a[i].xyz);
			if (d < marks_a[i].w * (0.80 + rough * 0.9) && marks_a[i].w > 0.026) {
				discard;
			}
		}
	}
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c = inside(rpos, r0, FRONT_FACING ? 0.9 : 0.25) * (lit_by(n, 1.0, FRONT_FACING ? 1.0 : 0.15) + flash_light(wpos, n)) * 1.35;
	ALBEDO = haze(c, wpos, CAMERA_POSITION_WORLD);
}
