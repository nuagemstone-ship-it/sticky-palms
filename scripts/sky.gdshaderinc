// The sky: its colours by day and night, and the clouds from tools/sky.c. Glass, metal and water reflect the same picture.
uniform sampler2D clouds : filter_linear_mipmap, repeat_disable;   // r cloud, g how brightly lit, b roofs around you (for reflections)

vec3 sky_plain(vec3 d, float dark) {
	float y = max(d.y, 0.0);
	vec3 c = mix(mix(vec3(0.70, 0.91, 1.00), vec3(0.12, 0.11, 0.26), dark), mix(vec3(0.30, 0.70, 1.00), vec3(0.035, 0.05, 0.16), dark), smoothstep(0.0, 0.22, y));
	return mix(c, mix(vec3(0.09, 0.46, 0.96), vec3(0.010, 0.016, 0.065), dark), smoothstep(0.16, 0.85, y));
}

vec2 sky_uv(vec3 d) {
	return d.xz / (1.0 + max(d.y, 0.0)) * 0.49 + 0.5;
}

vec3 add_clouds(vec3 c, vec3 k, float dark) {
	vec3 low = mix(vec3(0.62, 0.78, 0.94), vec3(0.045, 0.055, 0.130), dark);
	vec3 high = mix(vec3(1.0, 1.0, 0.98), vec3(0.17, 0.19, 0.31), dark);
	return mix(c, mix(low, high, k.g), k.r);
}

// What a shiny surface sees in direction r. blur: 0 = a mirror, 5 = brushed metal.
vec3 mirror(vec3 r, float blur, float dark) {
	float down = smoothstep(0.05, -0.25, r.y);
	r.y = abs(r.y) + 0.015;
	vec3 k = textureLod(clouds, sky_uv(normalize(r)), blur).rgb;
	vec3 c = add_clouds(sky_plain(r, dark), k, dark);
	c = mix(c, mix(vec3(0.30, 0.33, 0.34), vec3(0.10, 0.09, 0.12), dark), k.b * 0.80);
	return mix(c, mix(vec3(0.47, 0.46, 0.43), vec3(0.09, 0.08, 0.10), dark), down);
}
