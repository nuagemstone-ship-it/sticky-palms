// Light shared by everything in the city. Set once per time of day by city.gd.
uniform vec3 key_color = vec3(0.80, 0.69, 0.50);      // sunlight
uniform vec3 shade_color = vec3(0.34, 0.40, 0.56);    // light from the sky, also in the shade
uniform vec3 moon_color = vec3(0.10, 0.13, 0.26);
uniform vec3 indoor_color = vec3(0.80, 0.74, 0.66);
uniform float night = 0.0;
const vec3 SUN = vec3(0.4209, 0.7817, 0.4610);

vec3 lively(vec3 c) {   // the paint on everything, a little more colourful
	return max(mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 1.14), vec3(0.0));
}

vec3 night_light(vec3 c) {   // stored as square roots so dark tones stay smooth
	return c * c * 4.0;
}

// This renderer shows numbers as they are, so light is worked out first and turned into screen colours at the very end.
vec3 to_screen(vec3 c) {
	return sqrt(max(c, vec3(0.0)));
}

void lamp_light(vec3 normal, vec3 light, float atten, vec3 color, inout vec3 diffuse) {
	diffuse += smoothstep(0.0, 0.9, clamp(dot(normal, light), 0.0, 1.0) * atten) * color / PI;
}
