shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;

// Shared hit-flash shader for Sprite3D units (GL Compatibility / WebGL2 safe).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * tint_color;
	if (tex.a < 0.05) {
		discard;
	}
	vec3 mixed = mix(tex.rgb, flash_color.rgb, flash_amount);
	ALBEDO = mixed;
	ALPHA = tex.a;
}
