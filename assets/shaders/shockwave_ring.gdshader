shader_type canvas_item;
render_mode blend_add, unshaded;

// Procedural expanding shockwave ring with crisp inner rim & soft outer ripple (GL Compatibility safe).
uniform vec4 ring_color : source_color = vec4(1.0, 0.62, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float thickness : hint_range(0.02, 0.28) = 0.10;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p) * 2.0; // 0 center .. 1 edge
	float cur_r = mix(0.08, 0.94, 1.0 - pow(1.0 - progress, 2.2));
	float d = abs(r - cur_r);

	float outer = 1.0 - smoothstep(thickness * 0.25, thickness, d);
	float inner_hot = 1.0 - smoothstep(0.0, thickness * 0.35, d);
	// Secondary subtle trailing ripple
	float d2 = abs(r - max(0.0, cur_r - 0.14));
	float ripple = (1.0 - smoothstep(0.0, thickness * 0.55, d2)) * 0.42;

	float fade = 1.0 - smoothstep(0.25, 1.0, progress);
	float a = clamp((outer + ripple) * fade, 0.0, 1.0);
	vec3 col = mix(ring_color.rgb, core_color.rgb, clamp(inner_hot * 1.15, 0.0, 1.0));
	COLOR = vec4(col * 1.18, a);
}
