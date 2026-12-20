shader_type spatial;
render_mode unshaded, cull_disabled;

// Seamless mirrored horizontal scroll + progressive enemy-territory atmosphere grading
// (GL Compatibility / WebGL2 safe). Enforces minimum 35% brightness floor and adds a
// warm blood-moon / lava horizon rim glow in deep waves so dark enemies stay crisp.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float scroll_x = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float horizon_glow_strength : hint_range(0.0, 0.65) = 0.0;
uniform vec4 horizon_glow_color : source_color = vec4(1.0, 0.34, 0.14, 1.0);

void fragment() {
	float t = mod(UV.x + scroll_x, 2.0);
	float mx = clamp(1.0 - abs(t - 1.0), 0.002, 0.998);
	vec3 base_rgb = texture(albedo_tex, vec2(mx, UV.y)).rgb;

	// Apply progressive tint while strictly preserving >= 35% luminance floor
	vec3 safe_tint = max(tint_color.rgb, vec3(0.35));
	vec3 graded = base_rgb * safe_tint;

	// Subtle warm blood-moon / lava rim band behind combat silhouette line (y ~ 0.32..0.72)
	float band_y = exp(-pow((UV.y - 0.50) * 3.1, 2.0));
	float moon_x = exp(-pow((UV.x - 0.34) * 3.2, 2.0)) * 0.55 + 0.45;
	vec3 warm_rim = horizon_glow_color.rgb * (band_y * moon_x * horizon_glow_strength);

	ALBEDO = clamp(graded + warm_rim, vec3(0.0), vec3(1.0));
	ALPHA = 1.0;
}
