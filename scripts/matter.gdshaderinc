// The sixteen materials painted by tools/matter.py: clean colours with a few big soft shapes. One look gives the soft bumps, lighter and darker, and the joints.
// 0 smooth, 1 plaster, 2 brick, 3 concrete, 4 asphalt, 5 slabs, 6 roof tiles, 7 sand, 8 grass, 9 planks, 10 ribbed metal,
// 11 tiles, 12 boards, 13 gravel, 14 setts, 15 marble, 16 water. The same order is in tools/city/geo.py.
uniform sampler2DArray matter : filter_linear_mipmap_anisotropic, repeat_enable;
const float METRES[17] = float[17](2.0, 4.2, 2.8, 5.0, 6.5, 2.0, 2.0, 5.5, 3.2, 2.0, 1.9, 1.5, 1.3, 3.2, 2.3, 5.0, 2.0);
const float SECOND[17] = float[17](1.0, 1.0, 1.0, 1.0, 1.0, 0.62, 0.50, 1.0, 1.0, 0.48, 1.0, 0.66, 0.62, 1.0, 0.64, 1.0, 1.0);   // how dark joints and gaps are
const float GLOSS[17] = float[17](0.10, 0.03, 0.03, 0.04, 0.05, 0.05, 0.12, 0.0, 0.0, 0.08, 0.30, 0.45, 0.06, 0.02, 0.05, 0.40, 1.0);

// p: place in the world, n: the way the surface faces. Gives the finished colour and the softly bumped normal.
vec3 stuff(vec3 p, vec3 n, int m, vec3 colour, out vec3 bump) {
	vec3 t = abs(n.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 b = cross(n, t);
	vec4 s = texture(matter, vec3(vec2(dot(p, t), dot(p, b)) / METRES[m], float(max(m - 1, 0))));
	float on = m == 0 || m == 7 || m == 8 ? 0.0 : 1.0;      // sand and grass are one plain colour
	vec2 k = (s.rg * 2.0 - 1.0) * on;
	bump = normalize(n + t * k.x + b * k.y);
	return mix(colour, colour * SECOND[m], s.a * on) * mix(1.0, 0.5 + s.b, on);
}
