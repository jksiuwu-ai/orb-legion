shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// True silhouette-edge aura shader (GL Compatibility / WebGL2 safe).
// Samples 8 radial directions at expanding wave radii around the character's EXACT
// texture alpha so light radiates directly off swords, capes, hair, and bows!
// Softened opacity (+30% more transparent -> 0.70x, 0.80 floor on Lv.1-3).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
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

float sample_solid(vec2 uv) {
	if (uv.x < 0.002 || uv.x > 0.998 || uv.y < 0.002 || uv.y > 0.998) {
		return 0.0;
	}
	float a = texture(albedo_tex, uv).a;
	// Threshold out stray ultra-low alpha dust near transparent PNG borders
	return smoothstep(0.20, 0.42, a);
}

float ring_max_alpha(vec2 uv, float radius) {
	// 8 balanced directions (fast on WebGL2 & mobile GPUs)
	vec2 d0 = vec2( 1.0,  0.0) * radius;
	vec2 d1 = vec2(-1.0,  0.0) * radius;
	vec2 d2 = vec2( 0.0,  1.0) * radius;
	vec2 d3 = vec2( 0.0, -1.0) * radius;
	vec2 d4 = vec2( 0.707,  0.707) * radius;
	vec2 d5 = vec2(-0.707,  0.707) * radius;
	vec2 d6 = vec2( 0.707, -0.707) * radius;
	vec2 d7 = vec2(-0.707, -0.707) * radius;
	float m = 0.0;
	m = max(m, sample_solid(uv + d0));
	m = max(m, sample_solid(uv + d1));
	m = max(m, sample_solid(uv + d2));
	m = max(m, sample_solid(uv + d3));
	m = max(m, sample_solid(uv + d4));
	m = max(m, sample_solid(uv + d5));
	m = max(m, sample_solid(uv + d6));
	m = max(m, sample_solid(uv + d7));
	return m;
}

void vertex() {
	// Match Sprite3D BILLBOARD_FIXED_Y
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

void fragment() {
	float center_a = sample_solid(UV);
	// Strictly stay outside opaque character pixels so faces & weapons stay crisp
	float outside_mask = 1.0 - smoothstep(0.35, 0.75, center_a);
	if (outside_mask <= 0.01) {
		discard;
	}

	float max_r = 0.014;
	float wave_speed = 0.55;
	if (tier_mode == 1) { max_r = 0.022; wave_speed = 0.68; }
	else if (tier_mode == 2) { max_r = 0.030; wave_speed = 0.78; }
	else if (tier_mode == 3) { max_r = 0.042; wave_speed = 0.92; }
	else if (tier_mode == 4) { max_r = 0.052; wave_speed = 1.08; }
	else if (tier_mode == 5) { max_r = 0.044; wave_speed = 0.85; }
	max_r *= (1.0 + progress_t * 0.14);

	// Tight hugging rim around exact silhouette
	float rim_tight = ring_max_alpha(UV, max_r * 0.36);

	// 2 staggered outward-expanding silhouette wave shells (with slight upward flame drift!)
	float t1 = fract(TIME * wave_speed + phase_offset);
	float t2 = fract(TIME * wave_speed + phase_offset + 0.5);
	vec2 drift1 = vec2(sin(TIME * 3.0 + UV.y * 10.0) * 0.0025, t1 * 0.010);
	vec2 drift2 = vec2(cos(TIME * 2.7 + UV.y * 12.0) * 0.0025, t2 * 0.010);
	float env1 = smoothstep(0.0, 0.14, t1) * (1.0 - smoothstep(0.30, 1.0, t1));
	float env2 = smoothstep(0.0, 0.14, t2) * (1.0 - smoothstep(0.30, 1.0, t2));
	float shell1 = ring_max_alpha(UV + drift1, max_r * mix(0.28, 1.05, t1)) * env1;
	float shell2 = ring_max_alpha(UV + drift2, max_r * mix(0.28, 1.05, t2)) * env2;

	vec3 col = base_color.rgb;
	float alpha = 0.0;
	float opacity_mult = (tier_mode == 0) ? 0.80 : 0.70;

	if (tier_mode == 0) {
		alpha = (rim_tight * 0.55 + shell1 * 0.42) * intensity;
	} else if (tier_mode == 1) {
		alpha = (rim_tight * 0.62 + shell1 * 0.60) * intensity;
	} else if (tier_mode == 2) {
		float waves = max(shell1, shell2 * 0.85);
		col = mix(base_color.rgb, vec3(1.0, 0.98, 0.92), rim_tight * 0.55);
		alpha = (rim_tight * 0.72 + waves * 0.78) * intensity;
	} else if (tier_mode == 3) {
		// Lv.10-19: radiant GOLD hugging silhouette & radiating outward
		vec3 gold = vec3(1.0, 0.84, 0.22);
		vec3 amber = vec3(1.0, 0.52, 0.12);
		vec3 hot = vec3(1.0, 0.98, 0.82);
		float waves = shell1 * 0.95 + shell2 * 0.85;
		col = mix(amber, gold, clamp(rim_tight * 0.75 + 0.25, 0.0, 1.0));
		col = mix(col, hot, clamp(rim_tight * 0.62, 0.0, 0.68));
		alpha = (rim_tight * 0.86 + waves * 0.82) * intensity;
	} else if (tier_mode == 4) {
		// Lv.20+: flowing pastel RAINBOW holographic aura hugging silhouette
		vec2 pc = UV - vec2(0.5);
		float ang = atan(pc.y, pc.x);
		float hue_a = fract(ang / 6.28318 + TIME * 0.52 + phase_offset);
		float hue_b = fract(UV.y * 0.90 - TIME * 0.62 + phase_offset);
		vec3 rb_a = hsv2rgb(vec3(hue_a, 0.66, 1.0));
		vec3 rb_b = hsv2rgb(vec3(hue_b, 0.56, 1.0));
		float waves = shell1 * 1.05 + shell2 * 0.92;
		col = mix(rb_a, rb_b, 0.45);
		col = mix(col, vec3(1.0, 0.99, 0.96), clamp(rim_tight * 0.36, 0.0, 0.42));
		alpha = (rim_tight * 0.95 + waves * 0.90) * intensity;
	} else {
		// BOSS: dramatic crimson blood-flame hugging silhouette
		vec3 crim = vec3(1.0, 0.14, 0.24);
		vec3 ember = vec3(1.0, 0.50, 0.18);
		float waves = shell1 * 0.95 + shell2 * 0.85;
		col = mix(crim, ember, clamp(rim_tight * 0.60, 0.0, 0.68));
		alpha = (rim_tight * 0.88 + waves * 0.82) * intensity;
	}

	ALBEDO = col;
	ALPHA = clamp(alpha * outside_mask * opacity_mult, 0.0, 1.0);
}
