class_name OrbBoardFx
extends Control

## Deluxe Additive-Glow 2D VFX Overlay for OrbBoard:
## 1) Additive blending (BLEND_MODE_ADD) multi-layer luminous visuals
## 2) Dynamic speed-reactive comet drag trail + rotating cursor halo + diamond sparks + ghost afterimages
## 3) Match bursts: white-hot core, inner/outer halos, rotating cross-star flare & counter-rotating rune ring
## 4) Ascending energy streaks firing straight up toward the HD-2D battlefield

const MAX_TRAIL_POINTS: int = 24

var _add_mat: CanvasItemMaterial
var _outer_trail: Line2D
var _mid_trail: Line2D
var _inner_trail: Line2D
var _cursor_halo: Panel
var _trail_points: Array[Vector2] = []
var _trail_color: Color = Color(1.0, 0.88, 0.36, 1.0)
var _last_drag_pos: Vector2 = Vector2.ZERO
var _has_last_drag: bool = false
var _fade_tween: Tween
var _afterimage_accum: float = 0.0
var _is_trailing: bool = false
var _halo_time: float = 0.0
var _warning_frame: Panel
var _warning_frame_style: StyleBoxFlat
var _warning_edges: Array[TextureRect] = []
var _warning_ratio: float = 1.0
var _warning_active: bool = false
var _warning_time: float = 0.0
var _halo_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 28

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_outer_trail = _make_ribbon(22.0)
	_mid_trail = _make_ribbon(11.0)
	_inner_trail = _make_ribbon(4.5)

	_cursor_halo = Panel.new()
	_cursor_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_halo.material = _add_mat
	_cursor_halo.size = Vector2(64.0, 64.0)
	_cursor_halo.pivot_offset = _cursor_halo.size * 0.5
	_cursor_halo.visible = false
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0, 0, 0, 0)
	hsb.border_color = Color(1.0, 0.92, 0.58, 0.62)
	hsb.set_border_width_all(3)
	hsb.set_corner_radius_all(32)
	_halo_style = hsb
	_cursor_halo.add_theme_stylebox_override("panel", hsb)
	add_child(_cursor_halo)

	_build_timer_warning_vfx()


func _build_timer_warning_vfx() -> void:
	# 1. Soft inner-edge red/amber vignette strips (top, bottom, left, right)
	var edge_defs: Array[Dictionary] = [
		{"l": 0.0, "t": 0.0, "r": 1.0, "b": 0.22, "from": Vector2(0.5, 0.0), "to": Vector2(0.5, 1.0)},
		{"l": 0.0, "t": 0.78, "r": 1.0, "b": 1.0, "from": Vector2(0.5, 1.0), "to": Vector2(0.5, 0.0)},
		{"l": 0.0, "t": 0.0, "r": 0.18, "b": 1.0, "from": Vector2(0.0, 0.5), "to": Vector2(1.0, 0.5)},
		{"l": 0.82, "t": 0.0, "r": 1.0, "b": 1.0, "from": Vector2(1.0, 0.5), "to": Vector2(0.0, 0.5)},
	]
	for ed: Dictionary in edge_defs:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 1.0, 1.0, 0.85))
		g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = ed["from"]
		gt.fill_to = ed["to"]
		gt.width = 64
		gt.height = 64
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.material = _add_mat
		tr.anchor_left = float(ed["l"])
		tr.anchor_top = float(ed["t"])
		tr.anchor_right = float(ed["r"])
		tr.anchor_bottom = float(ed["b"])
		tr.offset_left = 0
		tr.offset_top = 0
		tr.offset_right = 0
		tr.offset_bottom = 0
		tr.visible = false
		add_child(tr)
		_warning_edges.append(tr)

	# 2. Outer glowing warning border around the entire OrbBoard
	_warning_frame = Panel.new()
	_warning_frame.name = "WarningFrame"
	_warning_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warning_frame.material = _add_mat
	_warning_frame.visible = false
	_warning_frame_style = StyleBoxFlat.new()
	_warning_frame_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_warning_frame_style.border_color = Color(1.0, 0.35, 0.18, 0.0)
	_warning_frame_style.set_border_width_all(6)
	_warning_frame_style.set_corner_radius_all(12)
	_warning_frame.add_theme_stylebox_override("panel", _warning_frame_style)
	add_child(_warning_frame)


func set_timer_warning(ratio: float) -> void:
	_warning_ratio = clampf(ratio, 0.0, 1.0)
	_warning_active = (_warning_ratio <= 0.58)
	if not _warning_active:
		_hide_warning_nodes()


func clear_timer_warning() -> void:
	_warning_ratio = 1.0
	_warning_active = false
	_warning_time = 0.0
	_hide_warning_nodes()
	if _halo_style != null:
		_halo_style.border_color = Color(1.0, 0.92, 0.58, 0.62)


func _hide_warning_nodes() -> void:
	if _warning_frame != null:
		_warning_frame.visible = false
	for tr: TextureRect in _warning_edges:
		if is_instance_valid(tr):
			tr.visible = false


func _update_warning_vfx(delta: float) -> void:
	if not _warning_active:
		return
	var urgency: float = clampf((0.58 - _warning_ratio) / 0.58, 0.0, 1.0)
	_warning_time += delta * lerpf(5.5, 24.0, urgency)
	var pulse: float = 0.5 + 0.5 * sin(_warning_time)

	var warn_col: Color = Color(1.0, 0.72, 0.14, 1.0).lerp(Color(1.0, 0.16, 0.12, 1.0), clampf(urgency * 1.25, 0.0, 1.0))

	# Update outer additive-glow border
	if _warning_frame != null and _warning_frame_style != null:
		_warning_frame.visible = true
		var bw: int = 4 + int(round(urgency * 10.0 + pulse * urgency * 4.0))
		_warning_frame_style.set_border_width_all(bw)
		_warning_frame_style.border_color = Color(warn_col.r, warn_col.g, warn_col.b, lerpf(0.28, 0.95, urgency) * lerpf(0.55, 1.0, pulse))

	# Update inner 4-edge glowing vignette strips
	var edge_alpha: float = lerpf(0.12, 0.68, urgency) * lerpf(0.45, 1.0, pulse)
	for tr: TextureRect in _warning_edges:
		if is_instance_valid(tr):
			tr.visible = true
			tr.modulate = Color(warn_col.r, warn_col.g, warn_col.b, edge_alpha)

	# Sync dragging cursor halo color & frantic scale pulse
	if _halo_style != null:
		_halo_style.border_color = Color(warn_col.r, warn_col.g, warn_col.b, lerpf(0.62, 1.0, urgency))
	if _cursor_halo != null and _cursor_halo.visible:
		var hs: float = 1.0 + urgency * (0.18 + pulse * 0.34)
		_cursor_halo.scale = Vector2(hs, hs)


func _make_ribbon(w: float) -> Line2D:
	var line := Line2D.new()
	line.width = w
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	line.material = _add_mat
	add_child(line)
	return line


func _process(delta: float) -> void:
	if _is_trailing and _cursor_halo != null:
		_halo_time += delta * 6.5
		var pulse: float = 1.0 + sin(_halo_time) * 0.14
		_cursor_halo.scale = Vector2(pulse, pulse)
		_cursor_halo.rotation += delta * 3.2
	_update_warning_vfx(delta)


func begin_trail(pos: Vector2, color: Color) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	modulate.a = 1.0
	_is_trailing = true
	_trail_color = color
	_trail_points.clear()
	_trail_points.append(pos)
	_last_drag_pos = pos
	_has_last_drag = true
	_afterimage_accum = 0.0

	if _cursor_halo != null:
		var sb := _cursor_halo.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = Color(color.r, color.g, color.b, 0.95).lerp(Color(1.0, 0.96, 0.72, 0.95), 0.35)
		_cursor_halo.position = pos - _cursor_halo.size * 0.5
		_cursor_halo.visible = true
	_apply_trail_visuals(1.0)


func add_trail_point(pos: Vector2) -> void:
	var dist: float = pos.distance_to(_last_drag_pos) if _has_last_drag else 0.0
	if _cursor_halo != null:
		_cursor_halo.position = pos - _cursor_halo.size * 0.5
	if dist < 6.0:
		return
	_last_drag_pos = pos
	_has_last_drag = true

	_trail_points.append(pos)
	while _trail_points.size() > MAX_TRAIL_POINTS:
		_trail_points.pop_front()

	var speed_boost: float = clampf(dist / 26.0, 0.85, 1.65)
	_apply_trail_visuals(speed_boost)
	_spawn_diamond_spark(pos, _trail_color, 8.5 * speed_boost, 0.28)

	_afterimage_accum += dist
	if _afterimage_accum >= 28.0:
		_afterimage_accum = 0.0
		_spawn_afterimage(pos, _trail_color)


func end_trail() -> void:
	_is_trailing = false
	_has_last_drag = false
	if _cursor_halo != null:
		_cursor_halo.visible = false
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.24)
	_fade_tween.tween_callback(func() -> void:
		_trail_points.clear()
		_outer_trail.clear_points()
		_mid_trail.clear_points()
		_inner_trail.clear_points()
		modulate.a = 1.0
	)


func _apply_trail_visuals(speed_boost: float) -> void:
	_outer_trail.width = 22.0 * speed_boost
	_mid_trail.width = 11.0 * speed_boost
	_inner_trail.width = 4.5 * speed_boost

	var grad_out := Gradient.new()
	grad_out.set_color(0, Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.0))
	grad_out.set_color(1, Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.29))
	_outer_trail.gradient = grad_out

	var grad_mid := Gradient.new()
	grad_mid.set_color(0, Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.0))
	grad_mid.set_color(1, Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.60))
	_mid_trail.gradient = grad_mid

	var grad_in := Gradient.new()
	grad_in.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	grad_in.set_color(1, Color(1.0, 0.99, 0.92, 0.70))
	_inner_trail.gradient = grad_in

	var pts := PackedVector2Array(_trail_points)
	_outer_trail.points = pts
	_mid_trail.points = pts
	_inner_trail.points = pts


func spawn_swap_burst(center: Vector2, color: Color) -> void:
	_spawn_ring(center, color, 28.0, 1.75, 0.22, 3)
	for i: int in range(6):
		var ang: float = randf() * TAU
		var dist: float = randf_range(18.0, 42.0)
		var dot := _create_diamond(center, color.lerp(Color.WHITE, 0.35), 8.0)
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(dot, "position", center + Vector2(cos(ang), sin(ang)) * dist - dot.size * 0.5, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(dot, "modulate:a", 0.0, 0.24)
		tw.tween_property(dot, "scale", Vector2(0.15, 0.15), 0.24)
		tw.chain().tween_callback(dot.queue_free)


func spawn_match_burst(center: Vector2, color: Color, combo_count: int) -> void:
	var boost: float = 1.0 + minf(0.65, float(combo_count - 1) * 0.14)
	var gold := Color(1.0, 0.88, 0.38, 0.95)

	# 1. White-hot impact flash
	var flash := _create_circle(center, Color(1.0, 1.0, 0.95, 1.0), 46.0 * boost)
	var ftw: Tween = create_tween().set_parallel(true)
	ftw.tween_property(flash, "scale", Vector2(1.85, 1.85), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ftw.tween_property(flash, "modulate:a", 0.0, 0.20)
	ftw.chain().tween_callback(flash.queue_free)

	# 2. Inner colored ring + outer golden halo ring
	_spawn_ring(center, color, 48.0 * boost, 1.9, 0.28, 5)
	_spawn_ring(center, gold, 62.0 * boost, 1.65, 0.34, 3)

	# 3. Rotating 4-point cross-star flare
	_spawn_cross_star(center, color.lerp(Color.WHITE, 0.55), 54.0 * boost, 0.30)

	# 4. High combo / deluxe counter-rotating magic diamond circle
	if combo_count >= 2:
		_spawn_magic_diamond(center, gold, 70.0 * boost, 0.40)

	# 5. Radial diamond sparks (10 sparks)
	for i: int in range(10):
		var ang: float = (TAU / 10.0) * float(i) + randf_range(-0.18, 0.18)
		var dist: float = randf_range(38.0, 74.0) * boost
		var scol: Color = gold if i % 2 == 0 else color.lerp(Color.WHITE, 0.3)
		var dot := _create_diamond(center, scol, 11.0 * boost)
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(dot, "position", center + Vector2(cos(ang), sin(ang)) * dist - dot.size * 0.5, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(dot, "scale", Vector2(0.12, 0.12), 0.32)
		tw.tween_property(dot, "modulate:a", 0.0, 0.32)
		tw.chain().tween_callback(dot.queue_free)

	# 6. Ascending energy streak flying up toward the HD-2D battlefield
	_spawn_ascending_streak(center, color.lerp(gold, 0.35))


func _spawn_ring(center: Vector2, color: Color, rsz: float, end_scale: float, dur: float, width: int) -> void:
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.material = _add_mat
	ring.size = Vector2(rsz, rsz)
	ring.position = center - ring.size * 0.5
	ring.pivot_offset = ring.size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = color
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(int(rsz))
	ring.add_theme_stylebox_override("panel", sb)
	add_child(ring)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(end_scale, end_scale), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(ring.queue_free)


func _spawn_cross_star(center: Vector2, color: Color, length: float, dur: float) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = center
	add_child(holder)

	for rot_deg: float in [0.0, 90.0]:
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.material = _add_mat
		bar.color = color
		bar.size = Vector2(length, 8.0)
		bar.position = -bar.size * 0.5
		bar.pivot_offset = bar.size * 0.5
		bar.rotation_degrees = rot_deg
		holder.add_child(bar)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(holder, "rotation_degrees", 45.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "scale", Vector2(1.45, 1.45), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(holder.queue_free)


func _spawn_magic_diamond(center: Vector2, color: Color, sz: float, dur: float) -> void:
	var sq := Panel.new()
	sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sq.material = _add_mat
	sq.size = Vector2(sz, sz)
	sq.position = center - sq.size * 0.5
	sq.pivot_offset = sq.size * 0.5
	sq.rotation_degrees = 45.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = color
	sb.set_border_width_all(3)
	sq.add_theme_stylebox_override("panel", sb)
	add_child(sq)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(sq, "rotation_degrees", -45.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sq, "scale", Vector2(1.5, 1.5), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sq, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(sq.queue_free)


func _spawn_ascending_streak(center: Vector2, color: Color) -> void:
	var streak := ColorRect.new()
	streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	streak.material = _add_mat
	streak.color = color
	streak.size = Vector2(10.0, 56.0)
	streak.position = center - Vector2(5.0, 28.0)
	add_child(streak)

	var target_y: float = -180.0 - randf_range(0.0, 140.0)
	var target_x: float = streak.position.x + randf_range(-40.0, 40.0)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(streak, "position", Vector2(target_x, target_y), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(streak, "scale:y", 1.8, 0.36)
	tw.tween_property(streak, "modulate:a", 0.0, 0.36)
	tw.chain().tween_callback(streak.queue_free)


func _spawn_afterimage(pos: Vector2, color: Color) -> void:
	var ghost := _create_circle(pos, Color(color.r, color.g, color.b, 0.45), 52.0)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(ghost, "scale", Vector2(0.55, 0.55), 0.24)
	tw.tween_property(ghost, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(ghost.queue_free)


func _spawn_diamond_spark(pos: Vector2, color: Color, sz: float, dur: float) -> void:
	var offset := Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
	var dot := _create_diamond(pos + offset, Color(1.0, 0.96, 0.72, 0.95).lerp(color, 0.45), sz)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(dot, "position:y", dot.position.y - 24.0, dur)
	tw.tween_property(dot, "rotation_degrees", 135.0, dur)
	tw.tween_property(dot, "scale", Vector2(0.1, 0.1), dur)
	tw.tween_property(dot, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(dot.queue_free)


func _create_circle(center: Vector2, color: Color, sz: float) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.material = _add_mat
	p.size = Vector2(sz, sz)
	p.position = center - p.size * 0.5
	p.pivot_offset = p.size * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(sz))
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p


func _create_diamond(center: Vector2, color: Color, sz: float) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = _add_mat
	r.color = color
	r.size = Vector2(sz, sz)
	r.position = center - r.size * 0.5
	r.pivot_offset = r.size * 0.5
	r.rotation_degrees = 45.0
	add_child(r)
	return r
