shader_type canvas_item;
render_mode blend_add, unshaded;

// Lightweight edge Chromatic Aberration pulse (GL Compatibility / WebGL2 safe — zero screen-texture stall).
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float spread : hint_range(0.0, 0.08) = 0.025;
uniform vec4 accent_color : source_color = vec4(1.0, 0.85, 0.45, 1.0);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv);
	float edge = smoothstep(0.26, 0.72, dist);

	// Split red/cyan radial fringe flashes around edges on crit / skill impact
	float r_band = smoothstep(0.32, 0.68, length(uv + vec2(spread * intensity, 0.0)));
	float b_band = smoothstep(0.32, 0.68, length(uv - vec2(spread * intensity, 0.0)));
	float g_band = edge * 0.45;

	vec3 col = vec3(r_band * 1.0, g_band * accent_color.g, b_band * 1.05);
	col = mix(col, accent_color.rgb, 0.25);
	float a = edge * intensity * 0.46;
	COLOR = vec4(col, a);
}
