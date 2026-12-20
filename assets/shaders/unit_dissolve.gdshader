shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;

// Shared death dissolve shader with elemental glowing edge (GL Compatibility safe).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_width : hint_range(0.01, 0.25) = 0.09;
uniform vec4 edge_color : source_color = vec4(1.0, 0.45, 0.12, 1.0);

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.05) {
		discard;
	}
	float n = texture(noise_tex, UV).r;
	float edge = dissolve_amount + edge_width;
	if (n < dissolve_amount) {
		discard;
	}
	float glow = 1.0 - smoothstep(dissolve_amount, edge, n);
	ALBEDO = mix(tex.rgb, edge_color.rgb * 1.45, glow);
	ALPHA = tex.a;
}
