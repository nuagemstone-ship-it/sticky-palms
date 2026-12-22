// Everybody in the city is a copy of one mesh. A copy's row in "who" says how it stands, looks and dresses; the bones come from
// "acts" (every movement, one row per frame) or from "live" (people lying about, moved by physics).
#include "res://scripts/shade.gdshaderinc"
uniform sampler2D acts : filter_linear, repeat_disable;
uniform sampler2D live : filter_nearest, repeat_disable;
uniform sampler2D who : filter_nearest, repeat_disable;
uniform vec2 acts_size = vec2(48.0, 1024.0);

void bone_rows(float row, float b, inout vec4 r0, inout vec4 r1, inout vec4 r2, float w) {
	if (row < -0.5) {
		ivec2 at = ivec2(int(b) * 3, int(-row - 0.5));
		r0 += texelFetch(live, at, 0) * w;
		r1 += texelFetch(live, at + ivec2(1, 0), 0) * w;
		r2 += texelFetch(live, at + ivec2(2, 0), 0) * w;
	} else {
		vec2 at = vec2(b * 3.0 + 0.5, row + 0.5) / acts_size;
		float s = 1.0 / acts_size.x;
		r0 += textureLod(acts, at, 0.0) * w;
		r1 += textureLod(acts, at + vec2(s, 0.0), 0.0) * w;
		r2 += textureLod(acts, at + vec2(s * 2.0, 0.0), 0.0) * w;
	}
}

// Moves a corner of the mesh to where the body is right now.
void move_skin(int id, vec2 skin, inout vec3 p, inout vec3 n) {
	vec4 a = texelFetch(who, ivec2(0, id), 0);
	float b1 = floor(skin.x / 16.0 + 0.001), b0 = skin.x - b1 * 16.0;
	if (b0 == 2.0) {   // the head turns by itself: people look at things
		vec4 h = texelFetch(who, ivec2(1, id), 0);
		vec3 neck = vec3(0.0, 0.845, 0.006);
		vec3 q = (p - neck) * h.w;
		float k = b1 == 2.0 ? 1.0 : skin.y;
		float cy = cos(h.x * k), sy = sin(h.x * k), cx = cos(h.y * k), sx = sin(h.y * k);
		mat3 m = mat3(vec3(cy, 0.0, -sy), vec3(0.0, 1.0, 0.0), vec3(sy, 0.0, cy)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cx, sx), vec3(0.0, -sx, cx));
		p = neck + m * q;
		n = m * n;
	}
	vec4 r0 = vec4(0.0), r1 = vec4(0.0), r2 = vec4(0.0);
	float u = 1.0 - a.z;
	bone_rows(a.x, b0, r0, r1, r2, skin.y * u);
	if (skin.y < 0.999) {
		bone_rows(a.x, b1, r0, r1, r2, (1.0 - skin.y) * u);
	}
	if (a.z > 0.001) {
		bone_rows(a.y, b0, r0, r1, r2, skin.y * a.z);
		if (skin.y < 0.999) {
			bone_rows(a.y, b1, r0, r1, r2, (1.0 - skin.y) * a.z);
		}
	}
	vec4 q4 = vec4(p, 1.0);
	p = vec3(dot(r0, q4), dot(r1, q4), dot(r2, q4));
	n = normalize(vec3(dot(r0.xyz, n), dot(r1.xyz, n), dot(r2.xyz, n)));
}

// Does this person wear this part?
bool worn(int id, float part) {
	vec4 g = texelFetch(who, ivec2(8, id), 0);
	int b = int(part + 0.5);
	return ((b < 24 ? int(g.x) >> b : int(g.y) >> (b - 24)) & 1) == 1;   // whole numbers, exact up to 24 bits
}
