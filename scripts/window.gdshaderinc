// Simple cartoon glass: sky blue with slanted white stripes, sometimes a blind, and in shop windows a row of big bright things to buy.
// Needs shade.gdshaderinc and sky.gdshaderinc.
float chance(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// q: metres along the wall and up. f: 0 to 1 inside the pane. id: every window has its own number, 64 and up = shop window (1.42 m high).
vec3 window(vec2 q, vec2 f, float id, bool lit, vec3 lite, vec3 v, vec3 n) {
	float a = fract(id * 0.731), b = fract(id * 0.517);
	bool shop = id > 63.5;
	float side = 1.0 - clamp(dot(v, n), 0.0, 1.0);
	float s = fract((q.x + q.y * 0.62) / 2.6 + a * float(!shop)), w = fwidth(q.x + q.y * 0.62) / 2.6 + 0.004;
	float stripe = smoothstep(0.18 - w, 0.18 + w, s) * (1.0 - smoothstep(0.31 - w, 0.31 + w, s)) + 0.7 * smoothstep(0.36 - w, 0.36 + w, s) * (1.0 - smoothstep(0.41 - w, 0.41 + w, s));
	vec3 glass = mix(vec3(0.050, 0.215, 0.390), vec3(0.150, 0.430, 0.640), f.y);
	vec3 glow = mix(vec3(1.0, 0.50, 0.12), vec3(1.0, 0.76, 0.34), a);
	glow = b > 0.90 && !shop ? vec3(0.62, 0.42, 1.0) : glow;
	vec3 inside = glow * 0.92;
	if (shop) {
		vec2 g = vec2(q.x / 0.46, f.y * 1.42);
		float c = floor(g.x), h = chance(vec2(c, id)), h2 = fract(h * 7.31), h3 = fract(h * 13.7);
		float x = (g.x - c - 0.5) * 0.46, top = 0.16 + 0.30 * h2, wide = 0.10 + 0.075 * h3, e = fwidth(q.x) + 0.004;
		vec2 p = vec2(abs(x), g.y - 0.10);
		float shape = h < 0.35 ? length(p - vec2(0.0, wide)) - wide : (h < 0.7 ? length(max(abs(p - vec2(0.0, top * 0.5)) - vec2(wide - 0.03, top * 0.5 - 0.03), 0.0)) - 0.03 : max(p.x - wide * (1.0 - p.y / (top + 0.12)), -p.y));
		float k = 1.0 - smoothstep(-e, e, shape);
		float shelf = 1.0 - smoothstep(0.10 - e, 0.10 + e, g.y);
		vec3 thing = pow(0.55 + 0.45 * cos(6.2832 * (h3 + vec3(0.0, 0.36, 0.68))), vec3(1.6));
		glass = mix(mix(glass, vec3(0.70, 0.62, 0.48), shelf * 0.75), thing, k * 0.80);
		inside = mix(mix(inside, vec3(0.35, 0.16, 0.05), shelf), mix(thing, glow, 0.35), k);
	}
	float blind = !shop && b < 0.34 ? smoothstep(-0.02, 0.02, f.y - 0.34 - 0.4 * a) : 0.0;
	glass = mix(glass, vec3(0.92, 0.84, 0.68), blind * 0.92);
	glass = mix(glass, vec3(0.78, 0.94, 1.0), clamp(stripe, 0.0, 1.0) * mix(0.34, 0.20, max(blind, float(shop) * 0.4)));
	vec3 sky = sky_plain(reflect(-v, n), night);
	vec3 day = glass * (0.42 + 0.72 * clamp(lite, vec3(0.0), vec3(1.1))) + sky * sky * pow(side, 4.0) * 0.45;
	vec3 dark = lit ? inside * mix(0.92, 0.62, blind) : vec3(0.006, 0.014, 0.044) + vec3(0.02, 0.03, 0.06) * stripe + sky * sky * 0.30;
	return mix(day, dark, night);
}
