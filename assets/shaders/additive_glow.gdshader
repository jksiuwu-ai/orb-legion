shader_type canvas_item;
render_mode blend_add, unshaded;

// Shared Additive fake glow shader using soft radial falloff (no HDR bloom required).
uniform sampler2D glow_tex : filter_linear;
uniform vec4 glow_color : source_color = vec4(1.0, 0.65, 0.20, 1.0);
uniform float brightness : hint_range(0.0, 3.0) = 1.25;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 t = texture(glow_tex, UV);
	float mask = t.a * max(t.r, max(t.g, t.b));
	COLOR = vec4(glow_color.rgb * brightness, mask * opacity * glow_color.a);
}
