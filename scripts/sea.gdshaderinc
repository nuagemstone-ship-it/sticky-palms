// What water does to light. Used by everything you see. Colours are worked out linear; to_screen() comes last.
global uniform vec3 sea_mid;        // the colour of the water around you, straight ahead
global uniform vec3 sea_up;         // ... looking up
global uniform vec3 sea_down;       // ... looking down
global uniform float sea_density;   // how soon things disappear in it
global uniform float sea_above;     // 1 = your eyes are above the surface
global uniform sampler3D sea_light : filter_linear, repeat_disable;     // glow of crystals, plants and lava (rgb), how much sky you see from there (a)
global uniform sampler2D sea_caustic : filter_linear_mipmap, repeat_enable;
const vec3 LIGHT_LO = vec3(-120.0, -66.0, -125.0);
const vec3 LIGHT_SIZE = vec3(240.0, 75.0, 250.0);      // cells of 2.5 m: 96 x 30 x 100
const vec3 SUN = vec3(0.28, 0.93, 0.21);

vec3 to_screen(vec3 c) { return sqrt(1.0 - exp(-c * 1.55)); }

vec3 water(vec3 dir) {
	float u = dir.y;
	vec3 c = mix(sea_mid, sea_up, smoothstep(0.05, 0.95, u));
	return mix(c, sea_down, smoothstep(0.0, -0.8, u));
}

vec3 through_water(vec3 c, vec3 dir, float d) {
	if (sea_above > 0.5) {
		return mix(c, vec3(0.50, 0.76, 0.95), 1.0 - exp(-d * 0.004));
	}
	c *= exp(-d * vec3(0.020, 0.005, 0.003));
	return mix(c, water(dir), 1.0 - exp(-pow(d * sea_density, 1.35)));
}

vec4 place(vec3 w) {
	vec4 l = textureLod(sea_light, ((w - LIGHT_LO) / LIGHT_SIZE).xzy, 0.0);
	return vec4(l.rgb * l.rgb * 2.0, l.a * l.a);
}

vec3 sunlight(float y) {
	float d = max(-y, 0.0);
	return vec3(1.55, 1.50, 1.36) * exp(-d * vec3(0.050, 0.017, 0.013));
}

float caustic(vec3 w, float t) {
	vec2 p = (w.xz - w.y * SUN.xz / SUN.y) * 0.115;
	float blur = clamp(-w.y * 0.10, 0.0, 3.5);
	float a = textureLod(sea_caustic, p + vec2(t * 0.013, t * 0.009), blur).r;
	float b = textureLod(sea_caustic, p.yx * 1.23 - vec2(t * 0.011, -t * 0.014), blur).r;
	return min(a, b) * 2.6 * exp(w.y * 0.035);
}
