shader_type canvas_item;
render_mode blend_add, unshaded;

// Procedural crescent slash arc shader (GL Compatibility / WebGL2 safe).
// TODO: Swap to painted slash flipbook AnimatedSprite2D when final art sprite sheet is ready.
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.48, 0.12, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float arc_width : hint_range(0.02, 0.40) = 0.19;
uniform float arc_radius : hint_range(0.15, 0.48) = 0.31;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p);
	float ang = atan(p.y, p.x); // -PI..PI

	// Sweep angle from -2.2 rad to +2.2 rad with tapered sharp tips
	float span = 2.1;
	float norm_a = (ang + span) / (2.0 * span);
	float tip_mask = smoothstep(0.0, 0.18, norm_a) * (1.0 - smoothstep(0.76, 1.0, norm_a));

	// Dynamic wipe head & receding tail driven by progress
	float head = progress * 1.35;
	float tail = max(0.0, progress * 1.15 - 0.65);
	float wipe = smoothstep(tail, tail + 0.20, norm_a) * (1.0 - smoothstep(head - 0.12, head + 0.04, norm_a));

	// Asymmetric sharp crescent profile
	float local_w = arc_width * (0.25 + 0.85 * sin(clamp(norm_a, 0.0, 1.0) * 3.14159));
	float dist = abs(r - arc_radius);
	float body = 1.0 - smoothstep(local_w * 0.18, local_w, dist);
	float hot_core = 1.0 - smoothstep(0.0, local_w * 0.38, dist);

	float alpha = body * tip_mask * wipe * (1.0 - smoothstep(0.68, 1.0, progress));
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(hot_core * 1.25, 0.0, 1.0));
	COLOR = vec4(col * 1.25, clamp(alpha, 0.0, 1.0));
}
