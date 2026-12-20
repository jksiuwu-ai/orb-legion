class_name BenchBar
extends PanelContainer

## Horizontal 2D bench row directly above OrbBoard (6 pointy-top hexagon slots).
## Click a benched hero hex slot to deploy it onto the battlefield (if under deploy cap).

signal bench_unit_clicked(unit: UnitActor)

const MAX_SLOTS: int = 6

var _slots_row: HBoxContainer
var _battlefield: Battlefield
var _refresh_timer: float = 0.0
var _interactive: bool = true
var _last_sig: String = ""


class HexSlotGraphic extends Control:
	var fill_color: Color = Color(0.12, 0.22, 0.24, 0.62)
	var border_color: Color = Color(0.32, 0.56, 0.52, 0.48)
	var border_width: float = 2.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 4.0 or h <= 4.0:
			return
		var center := Vector2(w * 0.5, h * 0.5)
		var rx: float = (w * 0.5) - 3.0
		var ry: float = (h * 0.5) - 3.0
		# Pointy-top hexagon matching HexGrid orientation
		var r: float = minf(rx / 0.8660254, ry)
		var pts := PackedVector2Array()
		for i: int in range(6):
			var angle: float = deg_to_rad(-90.0 + float(i) * 60.0)
			pts.append(center + Vector2(cos(angle) * r, sin(angle) * r))
		draw_colored_polygon(pts, fill_color)
		var outline: PackedVector2Array = pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, border_color, border_width, true)


func _ready() -> void:
	anchor_left = 0.02
	anchor_right = 0.98
	anchor_top = 0.488
	anchor_bottom = 0.572
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 15

	# Transparent outer container so the 6 hexagons float cleanly above the OrbBoard
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.08, 0.10, 0.42)
	psb.border_color = Color(0.0, 0.0, 0.0, 0.0)
	psb.set_corner_radius_all(12)
	add_theme_stylebox_override("panel", psb)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	margin.add_child(hbox)

	var tag := Label.new()
	tag.text = "後備"
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.custom_minimum_size = Vector2(36, 0)
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(0.75, 0.95, 0.88, 0.95))
	tag.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.06, 0.9))
	tag.add_theme_constant_override("outline_size", 3)
	hbox.add_child(tag)

	_slots_row = HBoxContainer.new()
	_slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_row.add_theme_constant_override("separation", 4)
	hbox.add_child(_slots_row)


func setup(p_battlefield: Battlefield) -> void:
	_battlefield = p_battlefield
	refresh(true)


func set_interactive(enabled: bool) -> void:
	_interactive = enabled
	modulate = Color.WHITE if enabled else Color(0.78, 0.82, 0.88, 0.92)
	refresh(true)


func _process(delta: float) -> void:
	if _battlefield == null:
		return
	_refresh_timer += delta
	if _refresh_timer >= 0.25:
		_refresh_timer = 0.0
		refresh(false)


func refresh(force: bool = false) -> void:
	if _battlefield == null or _slots_row == null:
		return
	var bench_units: Array[UnitActor] = _battlefield.get_bench_player_units()
	var sig: String = str(_interactive) + "|"
	for u: UnitActor in bench_units:
		sig += "%d:%d:%s:%d;" % [u.get_instance_id(), u.stats.level, str(u.stats.has_skill), int(round(u.stats.hp))]
	if not force and sig == _last_sig:
		return
	_last_sig = sig

	for c: Node in _slots_row.get_children():
		c.queue_free()

	for i: int in range(MAX_SLOTS):
		if i < bench_units.size():
			_slots_row.add_child(_build_unit_slot(bench_units[i]))
		else:
			_slots_row.add_child(_build_empty_slot())


func _build_empty_slot() -> Control:
	var holder := Control.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var hex := HexSlotGraphic.new()
	hex.fill_color = Color(0.11, 0.21, 0.23, 0.56)
	hex.border_color = Color(0.32, 0.56, 0.52, 0.44)
	hex.border_width = 2.0
	holder.add_child(hex)
	return holder


func _build_unit_slot(u: UnitActor) -> Control:
	var s: UnitStatsRuntime = u.stats
	var cfg: ClassConfig = ClassCatalog.get_config(s.class_type)
	var base_border: Color = Color(1.0, 0.88, 0.28, 0.98) if s.has_skill else (cfg.primary_color if cfg != null else Color(0.60, 0.90, 0.72))

	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.disabled = not _interactive
	btn.flat = true
	var empty_sb := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty_sb)
	btn.add_theme_stylebox_override("hover", empty_sb)
	btn.add_theme_stylebox_override("pressed", empty_sb)
	btn.add_theme_stylebox_override("disabled", empty_sb)
	btn.add_theme_stylebox_override("focus", empty_sb)
	btn.resized.connect(func() -> void: btn.pivot_offset = btn.size * 0.5)

	var hex := HexSlotGraphic.new()
	hex.fill_color = Color(0.14, 0.26, 0.24, 0.92)
	hex.border_color = base_border
	hex.border_width = 3.0 if s.has_skill else 2.5
	btn.add_child(hex)

	btn.mouse_entered.connect(func() -> void:
		if _interactive:
			hex.fill_color = Color(0.22, 0.38, 0.34, 0.96)
			hex.queue_redraw()
			btn.scale = Vector2(1.05, 1.05)
	)
	btn.mouse_exited.connect(func() -> void:
		hex.fill_color = Color(0.14, 0.26, 0.24, 0.92)
		hex.queue_redraw()
		btn.scale = Vector2.ONE
	)

	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.14
	icon.anchor_right = 0.86
	icon.anchor_top = 0.10
	icon.anchor_bottom = 0.78
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _load_unit_icon(s.class_type)
	btn.add_child(icon)

	var lv_lbl := Label.new()
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lv_lbl.text = "Lv.%d" % s.level
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_lbl.offset_top = 4
	lv_lbl.add_theme_font_size_override("font_size", 11)
	lv_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	lv_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	lv_lbl.add_theme_constant_override("outline_size", 3)
	btn.add_child(lv_lbl)

	if s.has_skill:
		var sk_lbl := Label.new()
		sk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sk_lbl.text = "技"
		sk_lbl.position = Vector2(8, 12)
		sk_lbl.add_theme_font_size_override("font_size", 11)
		sk_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.25, 1.0))
		sk_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		sk_lbl.add_theme_constant_override("outline_size", 3)
		btn.add_child(sk_lbl)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	name_lbl.offset_top = -24
	name_lbl.offset_bottom = -9
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.text = s.evolution_name if s.evolution_name != "" else s.display_name
	name_lbl.add_theme_font_size_override("font_size", 10)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	name_lbl.add_theme_constant_override("outline_size", 3)
	btn.add_child(name_lbl)

	# Compact HP bar tucked inside bottom hex edge
	var hp_bg := ColorRect.new()
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.anchor_left = 0.24
	hp_bg.anchor_right = 0.76
	hp_bg.anchor_top = 0.87
	hp_bg.anchor_bottom = 0.92
	hp_bg.color = Color(0.05, 0.06, 0.08, 0.9)
	btn.add_child(hp_bg)

	var hp_fill := ColorRect.new()
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_fill.anchor_left = 0.0
	hp_fill.anchor_top = 0.0
	hp_fill.anchor_bottom = 1.0
	hp_fill.anchor_right = clampf(s.hp_ratio(), 0.0, 1.0)
	hp_fill.color = Color(0.28, 0.92, 0.48, 1.0)
	hp_bg.add_child(hp_fill)

	var captured: UnitActor = u
	btn.pressed.connect(func() -> void:
		if _interactive and is_instance_valid(captured) and captured.stats.is_alive():
			bench_unit_clicked.emit(captured)
	)
	return btn


func _load_unit_icon(class_type: GameConstants.ClassType) -> Texture2D:
	var path: String = ""
	match class_type:
		GameConstants.ClassType.WARRIOR:
			path = "res://assets/sprites/warrior_rune_idle.png"
		GameConstants.ClassType.ASSASSIN:
			path = "res://assets/sprites/rune_style/assassin.png"
		GameConstants.ClassType.ARCHER:
			path = "res://assets/sprites/rune_style/archer.png"
		GameConstants.ClassType.MAGE:
			path = "res://assets/sprites/rune_style/mage.png"
		GameConstants.ClassType.PRIEST:
			path = "res://assets/sprites/rune_style/priest.png"
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
