shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// People: skin, clothes and a face that is drawn right here, so it can move smoothly from calm to terrified.
#include "res://scripts/people.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"
uniform sampler2D top_day : filter_linear;
uniform sampler2D top_night : filter_linear;
uniform sampler2D roofs : filter_nearest;
varying flat int me;
varying flat int kind;
varying vec3 cloth;       // the colour here ...
varying vec3 under;       // ... and below the end of a sleeve or trouser leg
varying float hem;        // above zero: past the end of it
varying vec3 rest;        // where this was before the body moved, for patterns and the face
varying float back;       // is this the back of the head?
varying vec4 spot;
varying float inside;

void vertex() {
	int id = int(INSTANCE_CUSTOM.x + 0.5);
	me = id;
	int k = int(COLOR.a * 15.0 + 0.5);
	kind = k;
	rest = VERTEX;
	back = NORMAL.z;
	hem = -1.0;
	vec3 paint = COLOR.rgb * COLOR.rgb;
	if (!worn(id, UV2.x)) {
		VERTEX = vec3(0.0, -20.0, 0.0);   // everything in one point: nothing to draw
	} else {
		vec4 fit = texelFetch(who, ivec2(8, id), 0);   // parts, parts, sleeve, trouser leg
		vec4 skin = texelFetch(who, ivec2(9, id), 0);  // and how round the belly is
		vec3 c = vec3(1.0);
		vec3 c2 = vec3(1.0);
		if (k == 1 || k == 9) {
			c = skin.rgb;
		} else if (k == 5 || k == 10) {
			c = texelFetch(who, ivec2(14, id), 0).rgb;
		} else if (k == 7) {
			c = texelFetch(who, ivec2(10, id), 0).rgb;
			c2 = skin.rgb;
			hem = UV.x - fit.z;
		} else if (k == 8) {
			c = texelFetch(who, ivec2(12, id), 0).rgb;
			c2 = skin.rgb;
			hem = UV.x - fit.w;
		} else if (k >= 2 && k <= 6) {
			c = texelFetch(who, ivec2(k == 2 ? 10 : (k == 3 ? 12 : (k == 4 ? 13 : 15)), id), 0).rgb;
		}
		cloth = lively(paint * c);
		under = lively(paint * c2);
		VERTEX += NORMAL * (UV2.y * skin.a * 0.055 + (hem < 0.0 && (k == 7 || k == 8) ? 0.0055 : 0.0));
		move_skin(id, CUSTOM0.xy, VERTEX, NORMAL);
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 t = at.xz / 256.0 + 0.5;
		vec2 r = textureLod(roofs, t, 0.0).rg;
		float h = r.x * 31.875;
		inside = 0.0;
		if (h > 0.5 && at.y > h - 0.5) {
			spot = vec4(vec3(0.0), r.y);
		} else if (at.y < -0.6 && at.z < 53.0 && at.x > -117.5 && at.x < 108.5) {
			spot = vec4(0.0);
			inside = 0.42;
		} else if (h > 0.5) {
			spot = vec4(0.0);
			inside = 1.0;
		} else {
			spot = vec4(night_light(textureLod(top_night, t, 0.0).rgb), smoothstep(0.3, 0.65, textureLod(top_day, t, 0.0).r));
		}
	}
}

float oval(vec2 p, vec2 r) {   // distance to an oval, good enough for a face
	float k = length(p / r);
	return (k - 1.0) * min(r.x, r.y);
}

float stick(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r;
}

// Eyes, brows and mouth. p = place on the face in metres.
vec3 draw_face(vec3 c, vec2 p, bool beard) {
	vec4 e = texelFetch(who, ivec2(2, me), 0);   // eyes open, brows up, brows angry (+) or sad (-), looking left or right
	vec4 m = texelFetch(who, ivec2(3, me), 0);   // looking up or down, mouth wide, mouth open, smile (+) or frown (-)
	vec4 w = texelFetch(who, ivec2(12, me), 0);  // a = lipstick
	float px = max(fwidth(p.x), fwidth(p.y)) * 0.75 + 0.0003;
	#define ON(d) (1.0 - smoothstep(-px, px, (d)))
	if (!beard) {
		c = mix(c, c * vec3(1.03, 0.80, 0.76), 0.55 * (1.0 - smoothstep(0.010, 0.030, length((vec2(abs(p.x) - 0.068, p.y + 0.030)) * vec2(1.0, 1.35)))));   // rosy cheeks
		vec2 q = vec2(abs(p.x) - 0.0455, p.y - 0.022);
		float s = sign(p.x);
		float open = clamp(e.x, 0.0, 1.35);
		vec2 r = vec2(0.0265 + 0.003 * max(open - 1.0, 0.0), 0.0335 * max(open, 0.04));
		float white = oval(q, r);
		float lid = q.y - (0.026 + e.y * 0.010) * min(open, 1.0) - q.x * e.z * 0.55;   // angry brows push the lids down
		float eye = max(white, lid);
		if (open > 0.12) {
			c = mix(c, vec3(0.045, 0.028, 0.030), ON(eye - 0.0034) * 0.9);
			c = mix(c, vec3(0.93, 0.93, 0.91), ON(eye));
			vec2 g = q - vec2(e.w * s * 0.0105 - 0.002, m.x * 0.010);
			float big = open > 1.05 ? 0.0118 : 0.0150;
			c = mix(c, vec3(0.018, 0.013, 0.016), ON(max(length(g) - big, eye)));
			c = mix(c, vec3(1.0), ON(length(g - vec2(0.0048 * s, 0.0055)) - 0.0040));
		} else {
			c = mix(c, vec3(0.045, 0.028, 0.030), ON(abs(q.y + 0.004 - 5.0 * (0.0008 - q.x * q.x) * (m.w > 0.45 ? 1.6 : -1.0)) - 0.0024 + max(0.0, abs(q.x) - 0.024)));
		}
		vec3 hair = texelFetch(who, ivec2(14, me), 0).rgb;
		vec2 b = q - vec2(0.001, 0.0475 + e.y * 0.016);
		float tilt = e.z * 0.34 - 0.06;
		float brow = stick(b, vec2(-0.021, -tilt * -0.021 * -1.0), vec2(0.023, tilt * 0.023), 0.0056 - 0.0022 * smoothstep(0.0, 0.026, b.x));
		c = mix(c, lively(hair * 0.55 + vec3(0.004)), ON(brow));
	}
	vec2 a = p - vec2(0.0, -0.0545);
	float wide = 0.012 + 0.026 * m.y;
	float o = max(m.z, 0.0) * 0.040;
	float u = clamp(a.x / wide, -1.0, 1.0);
	float bow = m.w * 0.020 * (u * u - 0.45);
	float top = bow + o * 0.38 * sqrt(max(1.0 - u * u, 0.0));
	float low = bow - o * 0.62 * sqrt(max(1.0 - u * u, 0.0));
	float d = max(max(a.y - top, low - a.y), abs(a.x) - wide) - 0.0028;
	c = mix(c, w.a > 0.5 ? vec3(0.62, 0.055, 0.075) : c * vec3(0.55, 0.36, 0.34), ON(d - (w.a > 0.5 ? 0.0036 : 0.0018)));
	vec3 mouth = vec3(0.11, 0.012, 0.020);
	if (o > 0.004) {
		mouth = mix(mouth, vec3(0.62, 0.14, 0.15), ON(oval(a - vec2(0.0, bow - o * 0.55), vec2(wide * 0.62, o * 0.32))));
		mouth = mix(mouth, vec3(0.93, 0.92, 0.88), ON(-(a.y - (top - min(o * 0.34, 0.0085)))));
	}
	return mix(c, mouth, ON(d));
}

// Stripes, flowers, uniforms: painted onto the shirt by where it was before the body moved.
vec3 pattern(vec3 c, int which, vec3 two) {
	vec2 p = rest.xy;
	float px = max(fwidth(p.x), fwidth(p.y)) + 0.0002;
	#define EDGE(d) (1.0 - smoothstep(-px, px, (d)))
	if (which == 1) {        // sailor stripes
		return mix(c, two, EDGE(abs(fract(p.y / 0.050) - 0.5) * 0.050 - 0.0115));
	} else if (which == 2) { // a broad band
		return mix(c, two, EDGE(abs(p.y - 0.685) - 0.026));
	} else if (which == 3) { // holiday shirt: big simple flowers and leaves
		vec2 g = vec2(p.x + rest.z * 0.9, p.y) / 0.062;
		vec2 cell = floor(g);
		vec2 q = fract(g) - 0.5 + 0.16 * vec2(sin(cell.y * 5.1 + cell.x * 2.3), cos(cell.x * 4.7 + cell.y));
		float an = atan(q.y, q.x);
		float f = length(q) - 0.27 - 0.10 * cos(an * 5.0 + cell.x);
		vec3 o = mix(c, two, 1.0 - smoothstep(-px * 20.0, px * 20.0, f));
		return mix(o, vec3(0.95, 0.72, 0.12), 1.0 - smoothstep(-px * 20.0, px * 20.0, length(q) - 0.085));
	} else if (which == 4) { // open jacket over a shirt
		float gap = 0.020 + 0.30 * max(p.y - 0.66, 0.0);
		return rest.z < 0.0 ? mix(c, two, EDGE(abs(p.x) - gap)) : c;
	} else if (which == 5) { // buttons down the front and two pockets
		if (rest.z < -0.02) {
			vec2 b = vec2(p.x, (fract(p.y / 0.052) - 0.5) * 0.052);
			c = mix(c, c * 0.62, EDGE(abs(p.x - 0.010) - 0.0014));
			c = mix(c, two, EDGE(length(b) - 0.0052));
			vec2 k = vec2(abs(p.x) - 0.058, p.y - 0.672);
			c = mix(c, c * 0.66, EDGE(abs(max(abs(k.x) - 0.026, abs(k.y) - 0.020)) - 0.0016));
		}
		return c;
	} else if (which == 6) { // a round print on the chest
		return rest.z < 0.0 ? mix(c, two, EDGE(length(p - vec2(0.0, 0.675)) - 0.040)) : c;
	} else if (which == 7) { // half and half
		return mix(c, two, EDGE(p.y - 0.640));
	} else if (which == 8) { // checks
		return c * (1.0 - 0.30 * step(0.5, fract((p.x + rest.z) / 0.044)) - 0.30 * step(0.5, fract(p.y / 0.044)));
	}
	return c;
}

void fragment() {
	vec3 c = hem > 0.0 ? under : cloth;
	if (kind == 9 || kind == 10) {
		if (back < -0.05) {
			c = draw_face(c, vec2(rest.x, rest.y - 0.935), kind == 10);
		}
	} else if (kind == 2 || (kind == 7 && hem <= 0.0)) {
		vec4 two = texelFetch(who, ivec2(11, me), 0);
		int which = int(two.a + 0.5);
		if (which > 0 && (kind == 2 || which == 1 || which == 3 || which == 8)) {
			c = pattern(c, which, two.rgb);
		}
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float d = dot(wn, SUN);
	float up = wn.y * 0.5 + 0.5;
	float s = pow(clamp(d * 0.88 + 0.12, 0.0, 1.0), 0.85) * spot.a;
	vec3 day = shade_color * (0.66 + 0.40 * up) + key_color * s * 1.05;
	vec3 dark = moon_color * (0.75 + 0.75 * max(d * 0.6 + 0.4, 0.0) * (0.4 + 0.6 * spot.a)) + spot.rgb * (0.62 + 0.38 * up);
	vec3 lit = mix(day, dark, night);
	if (inside > 0.01) {
		lit = indoor_color * (0.60 + 0.50 * up) * inside;
	}
	float side = 1.0 - clamp(dot(wn, v), 0.0, 1.0);
	vec3 e = c * lit + lit * side * side * side * 0.10;
	if (kind == 11) {   // dark glasses
		vec3 r = reflect(-v, wn);
		e += sky_plain(vec3(r.x, abs(r.y), r.z), night) * (0.10 + 0.5 * pow(side, 3.0)) * lit;
	} else if (kind == 12) {   // a lit screen
		e = c * 0.85;
	}
	vec4 hit = texelFetch(who, ivec2(1, me), 0);
	e = mix(e, vec3(1.0, 0.9, 0.85) * 0.9, hit.z);   // a white blink when something hits them
	ALBEDO = to_screen(c) * 0.6;
	EMISSION = to_screen(e);
	ROUGHNESS = 1.0;
}

void light() {
	lamp_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT);
}
