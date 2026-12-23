// Moves the body with its bones. A limb that is pulled out of its socket keeps its first rings inside the parent
// and thins out in between. attach = 0: torn off.
uniform vec4 bones[45];      // three rows for each of the 15 bones: rest pose -> world
uniform vec4 joints[15];     // x attach, y how far it is stretched (m)

vec3 bone(int b, vec4 p) {
	return vec3(dot(bones[b * 3], p), dot(bones[b * 3 + 1], p), dot(bones[b * 3 + 2], p));
}

vec3 skinned(vec3 v, vec4 w, vec3 centre) {
	int a = int(w.x + 0.5);
	int b = int(w.y + 0.5);
	vec4 j = joints[a];
	float k = w.z * j.x;
	vec3 p = mix(bone(a, vec4(v, 1.0)), bone(b, vec4(v, 1.0)), k);
	vec3 c = mix(bone(a, vec4(centre, 1.0)), bone(b, vec4(centre, 1.0)), k);
	float thin = 1.0 / (1.0 + 3.6 * j.y);
	float mid = 4.0 * k * (1.0 - k);
	return c + (p - c) * mix(1.0, max(thin, 0.16), mid);
}

// Keeps a point where it is on the picture, but sorts it as if it were up to `by` metres closer to you.
// Right in front of the eyes it moves less, `less` keeps the skin behind the bones there.
vec4 nearer(mat4 proj, vec3 view, float by, float less) {
	vec4 a = proj * vec4(view, 1.0);
	float l = max(length(view), 0.001);
	vec4 b = proj * vec4(view * (1.0 - clamp(l * 0.5 - less, 0.0, by) / l), 1.0);
	return vec4(a.xy, b.z / b.w * a.w, a.w);
}
