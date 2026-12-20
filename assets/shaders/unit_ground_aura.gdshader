shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Body-enveloping outward-radiating aura shader (GL Compatibility / WebGL2 safe).
// Softened (+30% more transparent -> 0.70x opacity, 0.80 floor on Lv.1-3) with
// continuous staggered outward-expanding energy waves and per-unit phase_offset.

uniform vec4 base_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.50;
uniform float progress_t : hint_range(0.0, 1.0) = 0.0;
uniform float phase_offset : hint_range(0.0, 1.0) = 0.0;
uniform int tier_mode = 0;

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void vertex() {
	// Upright Y-axis billboard facing camera (matches Sprite3D BILLBOARD_FIXED_Y)
	vec3 look = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	vec3 up = vec3(0.0, 1.0, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(up * length(MODEL_MATRIX[1].xyz), 0.0),
		vec4(look * length(MODEL_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]
	);
}

float expanding_wave(float dist, float t_norm, float max_r, float width) {
	float r_w = mix(0.14, max_r, t_norm);
	float band = exp(-pow((dist - r_w) / width, 2.0));
	float fade_in = smoothstep(0.0, 0.14, t_norm);
	float fade_out = 1.0 - smoothstep(0.32, 1.0, t_norm);
	return band * fade_in * fade_out;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.16, (UV.y - 0.55) * 1.0);
	float dist = length(p) * 2.0; // 0 center .. ~1 outer edge
	float ang = atan(p.y, p.x);

	float top_fade = smoothstep(0.04, 0.30, UV.y);
	float bot_fade = 1.0 - smoothstep(0.82, 0.99, UV.y);
	float v_mask = top_fade * bot_fade;

	float wave_speed = 0.45;
	if (tier_mode == 1) wave_speed = 0.58;
	else if (tier_mode == 2) wave_speed = 0.68;
	else if (tier_mode == 3) wave_speed = 0.82;
	else if (tier_mode == 4) wave_speed = 0.98;
	else if (tier_mode == 5) wave_speed = 0.78;

	float t1 = fract(TIME * wave_speed + phase_offset);
	float t2 = fract(TIME * wave_speed + phase_offset + 0.5);
	float w1 = expanding_wave(dist, t1, 0.82, 0.11);
	float w2 = expanding_wave(dist, t2, 0.82, 0.11);

	float inner_dim = mix(0.28, 1.0, smoothstep(0.06, 0.44, dist));
	float soft_env = exp(-pow(max(0.0, dist - 0.24) / 0.36, 2.0));
	float swirl = 0.78 + 0.22 * sin(ang * 6.0 - TIME * 1.8 + dist * 5.0);

	vec3 col = base_color.rgb;
	float alpha = 0.0;
	float opacity_mult = (tier_mode == 0) ? 0.80 : 0.70;

	if (tier_mode == 0) {
		// Lv.1-3: 1 gentle slow outward wave
		alpha = (soft_env * 0.28 + w1 * 0.58) * inner_dim * v_mask * intensity;
	} else if (tier_mode == 1) {
		// Lv.4-6: 1 outward wave + soft breathing glow
		alpha = (soft_env * 0.34 + w1 * 0.74 * swirl) * inner_dim * v_mask * intensity;
	} else if (tier_mode == 2) {
		// Lv.7-9: 2 staggered outward waves with white-hot rim
		float waves = w1 * 0.78 + w2 * 0.62;
		col = mix(base_color.rgb, vec3(1.0, 0.98, 0.92), clamp(waves * 0.45, 0.0, 0.55));
		alpha = (soft_env * 0.38 + waves * swirl) * inner_dim * v_mask * intensity;
	} else if (tier_mode == 3) {
		// Lv.10-19: radiant GOLD twin outward energy waves
		vec3 gold = vec3(1.0, 0.84, 0.22);
		vec3 amber = vec3(1.0, 0.54, 0.14);
		vec3 hot = vec3(1.0, 0.98, 0.82);
		float waves = w1 * 0.92 + w2 * 0.78;
		col = mix(amber, gold, clamp(1.0 - dist * 0.5, 0.0, 1.0));
		col = mix(col, hot, clamp(waves * 0.48, 0.0, 0.58));
		alpha = (soft_env * 0.42 + waves * (0.85 + 0.22 * swirl)) * inner_dim * v_mask * intensity;
	} else if (tier_mode == 4) {
		// Lv.20+: flowing pastel RAINBOW holographic twin outward waves
		float hue_a = fract(dist * 0.85 - TIME * 0.62 + ang * 0.12 + phase_offset);
		float hue_b = fract(hue_a + 0.22);
		vec3 rb_a = hsv2rgb(vec3(hue_a, 0.64, 1.0));
		vec3 rb_b = hsv2rgb(vec3(hue_b, 0.54, 1.0));
		float waves = w1 * 1.02 + w2 * 0.90;
		col = mix(rb_a, rb_b, clamp(swirl * 0.55, 0.0, 1.0));
		col = mix(col, vec3(1.0, 0.99, 0.96), clamp(waves * 0.32, 0.0, 0.40));
		alpha = (soft_env * 0.48 + waves * 1.05) * inner_dim * v_mask * intensity;
	} else {
		// BOSS: crimson outward blood-flame waves
		vec3 crim = vec3(1.0, 0.14, 0.24);
		vec3 ember = vec3(1.0, 0.50, 0.18);
		float waves = w1 * 0.92 + w2 * 0.78;
		col = mix(crim, ember, clamp(waves * 0.55, 0.0, 0.65));
		alpha = (soft_env * 0.42 + waves) * inner_dim * v_mask * intensity;
	}

	float edge_mask = 1.0 - smoothstep(0.68, 0.96, dist);
	ALBEDO = col;
	ALPHA = clamp(alpha * edge_mask * opacity_mult, 0.0, 1.0);
}
