shader_type spatial;
render_mode unshaded, cull_front;
#include "look.gdshaderinc"
#include "skin.gdshaderinc"
global uniform float xray;
varying vec3 wpos;

void vertex() {
	vec3 p = skinned(VERTEX, CUSTOM1, CUSTOM2.xyz);
	vec3 n = normalize(bone(int(CUSTOM1.x + 0.5), vec4(CUSTOM0.xyz, 0.0)));
	float d = distance(p, CAMERA_POSITION_WORLD);
	p += n * min(0.0010 + 0.0016 * d, 0.03) * (1.0 + xray * 0.9);
	wpos = p;
	VERTEX = p;        // these meshes always sit at the origin
}

void fragment() {
	ALBEDO = xray > 0.5 ? vec3(0.62, 0.78, 0.88) : haze(INK * 0.6, wpos, CAMERA_POSITION_WORLD);
}
