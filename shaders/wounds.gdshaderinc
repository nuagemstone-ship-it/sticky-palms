// What happened to a body: holes, cuts, soot and places that are torn open. All in the rest pose.
uniform vec4 marks_a[24];    // xyz start, w radius
uniform vec4 marks_b[24];    // xyz end, w kind: 0 hole, 1 cut, 2 soot, 3 torn open
uniform int marks = 0;
global uniform float xray;

// The inside: dark, dry fibers.
vec3 inside(vec3 p, vec3 n, float rim) {
	vec3 a = abs(n);
	vec2 uv = a.y > a.x && a.y > a.z ? p.xz : (a.x > a.z ? p.zy : p.xy);
	float f = texture(brush, uv * vec2(9.0, 3.2)).r;
	float g = texture(brush, uv * vec2(21.0, 9.0) + 0.4).r;
	float lines = smoothstep(0.50, 0.80, f) * 0.75 + smoothstep(0.55, 0.85, g) * 0.35;
	return mix(vec3(0.030, 0.026, 0.031), vec3(0.150, 0.138, 0.146), lines) * (0.55 + 0.75 * rim);
}
