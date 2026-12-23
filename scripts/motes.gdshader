shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// What drifts in the water around you: fine specks, a few soft blurry ones close by, small bubbles on their way up.
// One mesh, one draw call. Every quad lives in a box that moves with you and comes back in on the other side.
// VERTEX = place in the box (0 to 1), UV = corner, COLOR = (size, rhythm, kind, strength); kind: 0 speck, 0.5 blurry, 1 bubble
global uniform vec3 haze_mid;
global uniform vec3 haze_up;
uniform vec3 mid = vec3(0.0);
uniform float level = 0.0;
uniform float clock = 0.0;
uniform float show = 1.0;
const vec3 BOX = vec3(9.5, 7.5, 9.5);
varying vec2 at;
varying float kind;
varying float alpha;

void vertex() {
	at = UV;
	kind = COLOR.b;
	float ph = COLOR.g * 40.0;
	vec3 p = VERTEX * BOX;
	if (kind > 0.75) {
		p.y += clock * (0.22 + 0.20 * COLOR.r);
		p.xz += 0.09 * vec2(sin(clock * 1.9 + ph), cos(clock * 1.6 + ph * 1.7));
	} else {      // the swell carries everything back and forth together, and each one also wanders by itself
		p += vec3(0.30 * sin(clock * 0.45), -0.035 * clock, 0.22 * cos(clock * 0.38));
		p += 0.16 * vec3(sin(clock * 0.31 + ph), sin(clock * 0.27 + ph * 1.3), cos(clock * 0.23 + ph * 0.7));
	}
	vec3 rel = mod(p - mid + BOX * 0.5, BOX) - BOX * 0.5;
	vec3 w = mid + rel;
	float d = length(rel);
	vec3 edge = abs(rel) / (BOX * 0.5);
	float far = 1.0 - smoothstep(0.62, 0.98, max(edge.x, max(edge.y, edge.z)));
	float size = kind > 0.75 ? 0.009 + 0.017 * COLOR.r : (kind > 0.25 ? 0.024 + 0.034 * COLOR.r : 0.0036 + 0.0062 * COLOR.r);
	float seen = max(size, d * 0.0014);          // never smaller than a pixel, it would flicker
	alpha = COLOR.a * far * smoothstep(0.22, 0.75, d) * clamp(size / seen, 0.25, 1.0) * show;
	alpha *= smoothstep(0.0, 0.35, level - w.y) * (0.72 + 0.28 * sin(clock * 0.9 + ph));
	if (kind > 0.25 && kind < 0.75) {
		alpha *= 1.0 - smoothstep(1.4, 2.8, d);   // only what is close is out of focus
	}
	vec2 q = (UV * 2.0 - 1.0) * seen * step(0.002, alpha);
	VERTEX = rel + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;      // the mesh stands at mid and never turns; both eyes see the same thing
}

void fragment() {
	float r = length(at * 2.0 - 1.0);
	float a;
	vec3 c = mix(haze_up, vec3(1.0), 0.62);
	if (kind > 0.75) {
		a = smoothstep(0.55, 0.90, r) * (1.0 - smoothstep(0.90, 1.0, r)) * 0.75 + 0.10 * (1.0 - smoothstep(0.80, 1.0, r));
		a += 1.0 - smoothstep(0.10, 0.24, length(at - vec2(0.34, 0.66)));
		c = mix(c, vec3(1.0), 0.4);
	} else if (kind > 0.25) {
		a = (1.0 - smoothstep(0.0, 1.0, r));
		a *= a;
	} else {
		a = 1.0 - smoothstep(0.25, 1.0, r);
	}
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0) * alpha;
}
