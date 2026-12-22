shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Round signs on the wrist map. INSTANCE_CUSTOM.xy = which one, z = how visible.
uniform sampler2D art : filter_linear_mipmap;
varying float seen;

void vertex() {
	UV = (UV + INSTANCE_CUSTOM.xy) * 0.25;
	seen = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec4 a = texture(art, UV);
	ALBEDO = a.rgb;
	ALPHA = a.a * seen;
}
