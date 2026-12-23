shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Painted rock. tools/seagen.py gives every facet one flat colour (COLOR) and one tone of baked light (UV + UV2.x), so light and shadow follow the shapes.
// A calm brush texture lies over it. UV2.y = how much sky this spot sees: there the sunlight dances on the ground.
#include "res://scripts/haze.gdshaderinc"
uniform sampler2D caustic : filter_linear_mipmap, repeat_enable;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying vec3 baked;
varying vec3 wp;
varying flat vec3 wn;
varying float sun;

void vertex() {
	COLOR.rgb *= COLOR.rgb;
	baked = vec3(UV, UV2.x);
	wp = VERTEX;
	wn = NORMAL;
	sun = UV2.y * smoothstep(0.15, 0.7, NORMAL.y) * smoothstep(0.1, -1.2, VERTEX.y) * exp(VERTEX.y * 0.035);
}

void fragment() {
	vec3 w = abs(wn);
	vec2 uv = w.y > max(w.x, w.z) ? wp.xz : (w.x > w.z ? wp.zy : wp.xy);
	vec3 p = texture(paint, uv * 0.15).rgb;
	float b = 1.0 + (p.r - 0.5) * 0.22 + (p.g - 0.5) * 0.08;
	vec3 e = wp - CAMERA_POSITION_WORLD;
	float d = length(e);
	ALBEDO = COLOR.rgb * b;
	EMISSION = baked * b;
	if (sun > 0.02) {
		float a = texture(caustic, wp.xz * 0.085 + vec2(TIME * 0.012, TIME * 0.007)).r;
		float c = texture(caustic, wp.zx * 0.070 - vec2(TIME * 0.009, TIME * 0.013)).r;
		EMISSION *= 1.0 + sun * (smoothstep(0.16, 0.42, min(a, c)) * 0.85 - 0.06) * exp(-d * 0.03);
	}
	ROUGHNESS = 1.0;
	FOG = haze(e / d, d);
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += smoothstep(0.0, 0.9, d) * LIGHT_COLOR / PI;
}
