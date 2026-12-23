shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// The whale. Looks like every other model (prop.gdshader), but its whole body swings up and down from the shoulders to the tail.
#include "res://scripts/haze.gdshaderinc"
uniform vec3 key_color = vec3(1.0, 0.86, 0.66);
uniform vec3 shade_color = vec3(0.36, 0.30, 0.42);
uniform float clock = 0.0;     // scripts/whale.gd counts: faster when it swims faster
uniform float power = 1.0;
varying float shine;
varying vec3 eye;

float swing(float z) { float t = clamp((z + 3.0) / 11.0, 0.0, 1.0); return sin(clock - t * 2.4) * t * t * 1.55 * power; }

void vertex() {
	COLOR.rgb *= COLOR.rgb;
	shine = UV.x;
	if (UV.x < -0.5) {
		float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		VERTEX += NORMAL * UV.y * clamp(0.32 + 0.20 * d, 0.42, 1.9);
	}
	float a = (swing(VERTEX.z + 0.2) - swing(VERTEX.z - 0.2)) / 0.4;
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y - a * NORMAL.z, NORMAL.z + a * NORMAL.y));
	VERTEX.y += swing(VERTEX.z) + UV2.y * sin(clock * 0.5 + 0.8) * 0.75;      // UV2.y: the flippers row slowly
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
		ALBEDO = COLOR.rgb * 0.6;
		EMISSION = COLOR.rgb * (lit + COLOR.a * 2.0);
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
