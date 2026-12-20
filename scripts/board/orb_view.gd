class_name OrbView
extends Control

var class_type: GameConstants.ClassType = GameConstants.ClassType.WARRIOR
var _config: ClassConfig
var _is_highlighted: bool = false
var _role_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_label()
	resized.connect(_on_resized)
	_apply_config()


func setup(p_class_type: GameConstants.ClassType) -> void:
	class_type = p_class_type
	_config = ClassCatalog.get_config(class_type)
	_ensure_label()
	_apply_config()
	queue_redraw()


func set_highlighted(highlighted: bool) -> void:
	_is_highlighted = highlighted
	queue_redraw()


func _ensure_label() -> void:
	if _role_label != null:
		return
	_role_label = get_node_or_null("RoleLabel") as Label
	if _role_label == null:
		_role_label = Label.new()
		_role_label.name = "RoleLabel"
		_role_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_role_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_role_label)


func _apply_config() -> void:
	if _config == null:
		_config = ClassCatalog.get_config(class_type)
	if _role_label != null and _config != null:
		_role_label.text = _config.short_label
		_role_label.add_theme_color_override("font_color", Color.WHITE)
		_role_label.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.09, 0.96))
		_role_label.add_theme_constant_override("outline_size", 7)
	_update_metrics()


func _on_resized() -> void:
	_update_metrics()
	queue_redraw()


func _update_metrics() -> void:
	pivot_offset = size * 0.5
	if _role_label != null:
		var font_px: int = maxi(14, int(minf(size.x, size.y) * 0.36))
		_role_label.add_theme_font_size_override("font_size", font_px)


func _draw() -> void:
	if _config == null:
		_config = ClassCatalog.get_config(class_type)
	if _config == null:
		return

	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.43
	if radius <= 2.0:
		return

	var base_col: Color = _config.primary_color.lightened(0.20) if _is_highlighted else _config.primary_color
	var deep_col: Color = base_col.darkened(0.52)
	var mid_col: Color = base_col.darkened(0.18)
	var bright_col: Color = base_col.lightened(0.36)

	# 1. Dual-layer grounded drop shadow
	draw_circle(center + Vector2(0.0, radius * 0.13), radius * 1.02, Color(0.0, 0.0, 0.0, 0.28))
	draw_circle(center + Vector2(0.0, radius * 0.08), radius * 0.96, Color(0.0, 0.0, 0.0, 0.42))

	# 2. 3D sphere radial gradient (dark rim -> saturated body -> sunlit upper-left core)
	var light_origin: Vector2 = center + Vector2(-radius * 0.26, -radius * 0.28)
	draw_circle(center, radius, deep_col)
	draw_circle(center.lerp(light_origin, 0.18), radius * 0.92, mid_col)
	draw_circle(center.lerp(light_origin, 0.36), radius * 0.80, base_col)
	draw_circle(center.lerp(light_origin, 0.58), radius * 0.58, base_col.lerp(bright_col, 0.58))
	draw_circle(center.lerp(light_origin, 0.78), radius * 0.36, bright_col.lerp(Color.WHITE, 0.25))

	# 3. Inner glass bounce light along bottom-right curvature
	draw_arc(
		center,
		radius * 0.78,
		deg_to_rad(18.0),
		deg_to_rad(118.0),
		22,
		Color(bright_col.r, bright_col.g, bright_col.b, 0.48),
		maxf(2.0, radius * 0.13),
		true
	)

	# 4. Crisp geometric class emblem engraved inside the crystal
	_draw_emblem(center, radius * 0.62, _config.symbol_shape, Color(1.0, 1.0, 1.0, 0.26))

	# 5. Dual glossy specular glints (upper-left curved reflection)
	draw_circle(center + Vector2(-radius * 0.34, -radius * 0.36), radius * 0.24, Color(1.0, 1.0, 1.0, 0.34))
	draw_circle(center + Vector2(-radius * 0.38, -radius * 0.41), radius * 0.11, Color(1.0, 1.0, 1.0, 0.78))
	draw_circle(center + Vector2(-radius * 0.14, -radius * 0.48), radius * 0.06, Color(1.0, 1.0, 1.0, 0.52))

	# 6. Recessed inner bevel + bright outer metallic/crystal rim
	draw_arc(center, radius * 0.96, 0.0, TAU, 40, Color(0.04, 0.04, 0.06, 0.45), 2.5, true)
	var ring_col: Color = Color.WHITE if _is_highlighted else _config.accent_color.lightened(0.22)
	var ring_width: float = 4.5 if _is_highlighted else 2.6
	draw_arc(center, radius, 0.0, TAU, 40, ring_col, ring_width, true)


func _draw_emblem(center: Vector2, r: float, shape: String, col: Color) -> void:
	match shape:
		"shield":
			var pts := PackedVector2Array([
				center + Vector2(-r * 0.65, -r * 0.6),
				center + Vector2(r * 0.65, -r * 0.6),
				center + Vector2(r * 0.65, r * 0.05),
				center + Vector2(0.0, r * 0.8),
				center + Vector2(-r * 0.65, r * 0.05),
			])
			draw_colored_polygon(pts, col)
		"arrow":
			var pts := PackedVector2Array([
				center + Vector2(0.0, -r * 0.82),
				center + Vector2(r * 0.72, r * 0.45),
				center + Vector2(0.0, r * 0.15),
				center + Vector2(-r * 0.72, r * 0.45),
			])
			draw_colored_polygon(pts, col)
		"diamond":
			var pts := PackedVector2Array([
				center + Vector2(0.0, -r * 0.85),
				center + Vector2(r * 0.85, 0.0),
				center + Vector2(0.0, r * 0.85),
				center + Vector2(-r * 0.85, 0.0),
			])
			draw_colored_polygon(pts, col)
		"cross":
			var w: float = r * 0.32
			draw_rect(Rect2(center - Vector2(w, r * 0.78), Vector2(w * 2.0, r * 1.56)), col, true)
			draw_rect(Rect2(center - Vector2(r * 0.78, w), Vector2(r * 1.56, w * 2.0)), col, true)
		"blade":
			var pts_a := PackedVector2Array([
				center + Vector2(-r * 0.72, -r * 0.72),
				center + Vector2(-r * 0.15, -r * 0.55),
				center + Vector2(r * 0.72, r * 0.72),
				center + Vector2(r * 0.15, r * 0.55),
			])
			var pts_b := PackedVector2Array([
				center + Vector2(r * 0.72, -r * 0.72),
				center + Vector2(r * 0.55, -r * 0.15),
				center + Vector2(-r * 0.72, r * 0.72),
				center + Vector2(-r * 0.55, r * 0.15),
			])
			draw_colored_polygon(pts_a, col)
			draw_colored_polygon(pts_b, col)
