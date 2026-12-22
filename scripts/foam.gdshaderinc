// The edge of the sea, shared by the water and the sand so it is one smooth line.
// shore: a picture of the city from above with the metres to the water's edge (below zero = on land).
uniform sampler2D shore : filter_linear, repeat_disable;

float shore_at(vec2 p) {
	vec2 t = p / 256.0 + 0.5;
	return max(abs(t.x - 0.5), abs(t.y - 0.5)) > 0.4985 ? 30.0 : textureLod(shore, t, 0.0).r;
}

float wobble(vec2 p) {   // slow bends in every line, -1 to 1
	return 0.5 * sin(p.x * 0.43 + 1.3 * sin(p.y * 0.29)) + 0.5 * sin(p.x * 0.19 - p.y * 0.26 + 1.7);
}

// Metres behind the front of the wave that is washing in and out right now (below zero = dry).
float wash(vec2 p, float s, float t, float beach) {
	float w = wobble(p);
	return s + beach * (0.25 + 0.28 * w + 0.60 * sin(t * 0.62 + w * 1.6));
}

// How white the edge is: a round line in front, soft lace behind it that fades away.
float foam_edge(float e, float net, float w, float px) {
	float wide = 0.20 + 0.06 * w;
	float front = smoothstep(-px, px, e) * (1.0 - smoothstep(wide - px, wide + px * 2.0, e));
	float lace = smoothstep(0.30, 0.62, net) * smoothstep(0.06, 0.22, e) * (1.0 - smoothstep(0.35, 1.55, e)) * 0.75;
	return max(front, lace);
}
