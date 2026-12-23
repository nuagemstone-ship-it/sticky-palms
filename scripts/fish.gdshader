shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// A shoal of fish in one draw call. Looks like every other model (see prop.gdshader), but swims:
// INSTANCE_CUSTOM.xyz = its place in the shoal, .a = its own rhythm (below 0: it was caught).
#include "res://scripts/haze.gdshaderinc"
uniform vec3 key_color = vec3(1.0, 0.86, 0.66);
uniform vec3 shade_color = vec3(0.36, 0.30, 0.42);
uniform float clock = 0.0;     // scripts/shoals.gd counts, so the spear knows exactly where every fish is
uniform float spread = 1.0;    // a frightened shoal bursts apart
uniform float amp = 0.25;      // how far a fish drifts around its place
uniform float beat = 9.0;      // tail beats
uniform float len = 0.2;       // length of the fish
uniform float puff = 0.0;      // puffers blow themselves up
varying float shine;
varying float soft;
varying vec3 eye;

void vertex() {
	COLOR.rgb *= COLOR.rgb;
	shine = UV.x;
	soft = UV2.x;
	float ph = INSTANCE_CUSTOM.a;
	if (UV.x < -0.5) {
		float d = length((MODELVIEW_MATRIX * vec4(INSTANCE_CUSTOM.xyz * spread, 1.0)).xyz);
		VERTEX += NORMAL * UV.y * clamp(0.32 + 0.20 * d, 0.42, 1.9);
	}
	VERTEX *= 1.0 + puff * 0.55 * (1.0 - smoothstep(0.10, 0.45, abs(VERTEX.z / len)));
	float tail = clamp(VERTEX.z / len + 0.5, 0.0, 1.0);
	VERTEX.x += sin(clock * beat + ph * 40.0 - tail * 2.6) * (0.015 + 0.15 * tail * tail) * len;
	float yaw = 0.30 * sin(clock * 0.7 + ph * 9.0);
	mat3 turn = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
	VERTEX = turn * VERTEX * (0.85 + 0.30 * fract(ph * 7.31)) * step(0.0, ph);
	NORMAL = turn * NORMAL;
	VERTEX += INSTANCE_CUSTOM.xyz * spread + amp * vec3(sin(clock * 0.7 + ph * 6.28), 0.5 * sin(clock * 0.9 + ph * 11.0), sin(clock * 0.5 + ph * 17.0));
	eye = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (shine < -0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = COLOR.rgb;
	} else {
		vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
		float d = dot(wn, vec3(0.36, 0.82, 0.44)) * 0.5 + 0.5;
		d = mix(d, clamp(dot(n, vec3(-0.46, 0.62, 0.63)) * 0.75 + 0.20, 0.0, 1.0), 0.42);
		float t = mix(d, floor(d * 5.0 + 0.5) * 0.2, 0.6);
		vec3 lit = mix(shade_color, key_color, t);
		vec3 h = normalize(VIEW + (VIEW_MATRIX * vec4(0.36, 0.82, 0.44, 0.0)).xyz);
		vec3 e = COLOR.rgb * (lit + COLOR.a * 2.0);
		e += shine * lit * 0.34 * smoothstep(0.90, 0.93, dot(n, h));
		ALBEDO = COLOR.rgb * 0.6;
		EMISSION = e;
	}
	ROUGHNESS = 1.0;
	vec3 e2 = eye - CAMERA_POSITION_WORLD;
	float far = length(e2);
	FOG = haze(e2 / far, far);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += smoothstep(0.0, 0.9, d) * LIGHT_COLOR / PI;
}
