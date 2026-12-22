// Every model, softly lit. COLOR = paint (stored as its square root), COLOR.a * 2 = glow (above 1: only at night).
// UV.x: 0 matte, up to 1 = polished. UV.y = how much it sways in the wind.
#include "res://scripts/shade.gdshaderinc"
#include "res://scripts/sky.gdshaderinc"
uniform sampler2D top_day : filter_linear;
uniform sampler2D top_night : filter_linear;
uniform sampler2D roofs : filter_nearest;       // r = height of the roof / 32 m, g = sun on the roof
uniform int source = 0;                         // where the light comes from: 0 looked up by place, 1 baked into the model, 2 given per copy, 3 baked, inside a building
uniform vec3 tint = vec3(1.0);
#ifdef LEAVES
uniform sampler2D leaves : filter_linear_mipmap;
varying vec2 card;
varying vec3 crown;
#endif
#ifdef PAINT
varying vec3 coat;                              // cars, clothes: each copy has its own colour
#endif
varying vec4 spot;                              // rgb = lamps around it at night, a = how much sun reaches it
varying float shine;
varying float inside;                           // 0 outside, above 0 = in a room, below 0 = baked inside (-1 - how much sky)

void vertex() {
	COLOR.rgb = lively(COLOR.rgb * COLOR.rgb);
	shine = UV.x;
	inside = 0.0;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (source == 1 || source == 3) {
		vec2 hi = floor(CUSTOM0.xy / 256.0), lo = CUSTOM0.xy - hi * 256.0;   // four bytes in two numbers, see tools/bake.gd
		spot = vec4(night_light(vec3(lo.x, hi.x, lo.y) / 255.0), hi.y / 255.0);
		inside = source == 3 ? -1.0 - UV2.x : 0.0;
	} else if (source == 2) {
		spot = INSTANCE_CUSTOM;
	} else {
		vec2 t = at.xz / 256.0 + 0.5;
		vec2 r = textureLod(roofs, t, 0.0).rg;
		float h = r.x * 31.875;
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
	if (UV.y > 0.0) {
		VERTEX.x += UV.y * sin(TIME * 1.7 + at.x * 1.3 + at.z * 0.9);
		VERTEX.z += UV.y * 0.7 * cos(TIME * 1.3 + at.x * 0.8 - at.z * 1.1);
	}
#ifdef PAINT
	coat = mix(vec3(1.0), INSTANCE_CUSTOM.rgb, UV2.x);
#endif
#ifdef LEAVES
	card = UV2;
	crown = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
#endif
}

void fragment() {
	vec3 paint_c = COLOR.rgb * tint;
#ifdef PAINT
	paint_c *= coat;
#endif
#ifdef LEAVES
	vec4 leaf = texture(leaves, card);
	if (leaf.a < 0.5) {
		discard;
	}
	paint_c *= leaf.rgb * leaf.rgb * 2.0;
	vec3 wn = normalize(crown);
#else
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
#endif
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float d = dot(wn, SUN);
	float up = wn.y * 0.5 + 0.5;
#ifdef LEAVES
	float s = (pow(clamp(d * 0.72 + 0.28, 0.0, 1.0), 0.9) + 0.35 * pow(max(dot(-v, SUN), 0.0), 3.0)) * spot.a;   // light shines through leaves
#else
	float s = pow(max(d, 0.0), 0.75) * spot.a;
#endif
	vec3 day = shade_color * (0.66 + 0.40 * up) + key_color * s * 1.05;
	vec3 dark = moon_color * (0.75 + 0.75 * max(d * 0.6 + 0.4, 0.0) * (0.4 + 0.6 * spot.a)) + spot.rgb * (0.62 + 0.38 * up);
	vec3 lit = mix(day, dark, night);
	if (inside > 0.01) {
		lit = indoor_color * (0.60 + 0.50 * up) * inside;
	} else if (inside < -0.01) {
		float sky = -1.0 - inside;
		lit = spot.rgb * (0.70 + 0.42 * up) + mix(shade_color * sky * (0.55 + 0.4 * up) + key_color * s, moon_color * (sky + s), night);
	}
	float side = 1.0 - clamp(dot(wn, v), 0.0, 1.0);
	float g = COLOR.a * 2.0;
	vec3 e = paint_c * lit + COLOR.rgb * (g > 1.0 ? (g - 1.0) * 2.2 * night : g);
	if (shine > 0.02) {   // sky and sun on anything smooth
		vec3 r = reflect(-v, wn);
		vec3 m = shine > 0.45 && inside == 0.0 ? mirror(r, 4.0, night) : mix(sky_plain(vec3(r.x, abs(r.y), r.z), night), mix(vec3(0.47, 0.46, 0.43), vec3(0.09, 0.08, 0.10), night), smoothstep(0.15, -0.25, r.y));
		vec3 see = inside == 0.0 ? m * m * (0.55 + 0.45 * spot.a) : lit * (0.5 + 0.5 * smoothstep(-0.4, 0.8, r.y));
		e += see * shine * (0.05 + 0.95 * pow(side, 4.0)) * 0.75 + paint_c * see * shine * shine * 0.55;
		e += key_color * shine * spot.a * (1.0 - night) * 0.8 * pow(max(dot(r, SUN), 0.0), 40.0);
	}
	ALBEDO = to_screen(paint_c) * 0.6;
	EMISSION = to_screen(e);
	ROUGHNESS = 1.0;
}

void light() {
	lamp_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT);
}
