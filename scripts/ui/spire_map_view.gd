class_name SpireMapView
extends Control

## Full-screen scrollable Slay the Spire climb map with emerald forest backdrop,
## glowing reachable nodes, connecting path lines, and top relic display bar.

signal node_selected(node_data: Dictionary)

const ROW_HEIGHT: float = 122.0
const TOP_PAD: float = 100.0
const BOTTOM_PAD: float = 120.0

var _bg_rect: TextureRect
var _relic_label: Label
var _floor_label: Label
var _scroll: ScrollContainer
var _canvas: Control
var _lines_ctrl: Control
var _floors: Array[Array] = []
var _node_lookup: Dictionary = {} # id -> {data, pos, btn}
var _reachable_ids: Dictionary = {}
var _current_floor: int = -1
var _owned_relics: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 90
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _build_ui() -> void:
	# Background: uses generated forest_spire_map.jpg if present, else forest_2d_stage.png
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.modulate = Color(0.76, 0.90, 0.84, 1.0)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_rect)
	refresh_background()

	# Soft vertical tint so node icons & path lines pop crisply
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.03, 0.08, 0.08, 0.36)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

	# Scrollable map canvas (Boss at top, Floor 1 at bottom)
	_scroll = ScrollContainer.new()
	_scroll.anchor_left = 0.0
	_scroll.anchor_right = 1.0
	_scroll.anchor_top = 0.115
	_scroll.anchor_bottom = 0.955
	_scroll.offset_left = 0
	_scroll.offset_top = 0
	_scroll.offset_right = 0
	_scroll.offset_bottom = 0
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(720.0, float(SpireMapGenerator.TOTAL_FLOORS) * ROW_HEIGHT + TOP_PAD + BOTTOM_PAD)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_canvas)

	_lines_ctrl = Control.new()
	_lines_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lines_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines_ctrl.draw.connect(_draw_paths)
	_canvas.add_child(_lines_ctrl)

	# Top header bar showing Tower Title + Current Floor + Owned Relics
	var header := PanelContainer.new()
	header.anchor_left = 0.03
	header.anchor_right = 0.97
	header.anchor_top = 0.015
	header.anchor_bottom = 0.11
	header.offset_left = 0
	header.offset_top = 0
	header.offset_right = 0
	header.offset_bottom = 0
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.10, 0.10, 0.88)
	hsb.border_color = Color(0.88, 0.78, 0.42, 0.85)
	hsb.set_border_width_all(2)
	hsb.set_corner_radius_all(14)
	header.add_theme_stylebox_override("panel", hsb)
	add_child(header)

	var hmargin := MarginContainer.new()
	hmargin.add_theme_constant_override("margin_left", 14)
	hmargin.add_theme_constant_override("margin_right", 14)
	hmargin.add_theme_constant_override("margin_top", 8)
	hmargin.add_theme_constant_override("margin_bottom", 8)
	header.add_child(hmargin)

	var hvbox := VBoxContainer.new()
	hvbox.add_theme_constant_override("separation", 4)
	hmargin.add_child(hvbox)

	var title_row := HBoxContainer.new()
	hvbox.add_child(title_row)

	var title := Label.new()
	title.text = "🌲 翡翠高塔 — 選擇前進路徑"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	title_row.add_child(title)

	_floor_label = Label.new()
	_floor_label.text = "第 1/10 層"
	_floor_label.add_theme_font_size_override("font_size", 18)
	_floor_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.72, 1.0))
	title_row.add_child(_floor_label)

	_relic_label = Label.new()
	_relic_label.text = "遺物：尚無"
	_relic_label.add_theme_font_size_override("font_size", 14)
	_relic_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.90, 0.92))
	_relic_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hvbox.add_child(_relic_label)

	# Bottom legend
	var legend := Label.new()
	legend.anchor_left = 0.0
	legend.anchor_right = 1.0
	legend.anchor_top = 0.955
	legend.anchor_bottom = 0.995
	legend.offset_left = 0
	legend.offset_top = 0
	legend.offset_right = 0
	legend.offset_bottom = 0
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	legend.text = "⚔ 戰鬥   ☠ 精英   🔮 遺物   🧰 裝備   👑 塔頂BOSS"
	legend.add_theme_font_size_override("font_size", 15)
	legend.add_theme_color_override("font_color", Color(0.92, 0.96, 0.90, 0.90))
	legend.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.90))
	legend.add_theme_constant_override("outline_size", 4)
	add_child(legend)


func refresh_background() -> void:
	var path: String = "res://assets/textures/forest_spire_map.jpg"
	if ResourceLoader.exists(path):
		_bg_rect.texture = load(path) as Texture2D
	else:
		_bg_rect.texture = load("res://assets/textures/forest_2d_stage.png") as Texture2D


func set_map_state(floors: Array[Array], reachable_ids: Dictionary, current_floor: int, owned_relics: Array[Dictionary]) -> void:
	_floors = floors
	_reachable_ids = reachable_ids
	_current_floor = current_floor
	_owned_relics = owned_relics

	_floor_label.text = "第 %d/%d 層" % [clampi(current_floor + 2, 1, SpireMapGenerator.TOTAL_FLOORS), SpireMapGenerator.TOTAL_FLOORS]
	if _owned_relics.is_empty():
		_relic_label.text = "遺物：尚無（選擇🔮遺物節點獲得）"
	else:
		var parts: Array[String] = []
		for r: Dictionary in _owned_relics:
			parts.append("%s%s" % [str(r.get("icon", "")), str(r.get("name", ""))])
		_relic_label.text = "遺物：" + "  ".join(parts)

	_rebuild_nodes()
	call_deferred("_scroll_to_active_floor")


func _rebuild_nodes() -> void:
	for k in _node_lookup.keys():
		var info: Dictionary = _node_lookup[k]
		var b: Button = info.get("btn")
		if is_instance_valid(b):
			b.queue_free()
	_node_lookup.clear()

	# Also clear floor labels
	for child: Node in _canvas.get_children():
		if child != _lines_ctrl:
			child.queue_free()

	var canvas_w: float = maxf(680.0, size.x if size.x > 100.0 else 720.0)
	var total_h: float = float(_floors.size()) * ROW_HEIGHT + TOP_PAD + BOTTOM_PAD
	_canvas.custom_minimum_size = Vector2(canvas_w, total_h)

	for f_idx: int in range(_floors.size()):
		var row: Array = _floors[f_idx]
		var y_pos: float = total_h - BOTTOM_PAD - float(f_idx) * ROW_HEIGHT

		var flbl := Label.new()
		flbl.text = "%dF" % (f_idx + 1)
		flbl.position = Vector2(18.0, y_pos - 14.0)
		flbl.add_theme_font_size_override("font_size", 18)
		flbl.add_theme_color_override("font_color", Color(0.75, 0.90, 0.80, 0.72))
		flbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
		flbl.add_theme_constant_override("outline_size", 3)
		_canvas.add_child(flbl)

		for nd: Dictionary in row:
			var nid: String = str(nd["id"])
			var ntype: String = str(nd["type"])
			var meta: Dictionary = SpireMapGenerator.get_node_meta(ntype)
			var is_boss: bool = (ntype == "boss")
			var is_reach: bool = _reachable_ids.has(nid)
			var is_visited: bool = bool(nd.get("visited", false))

			var btn_sz := Vector2(118.0, 82.0) if is_boss else Vector2(92.0, 72.0)
			var x_pos: float = float(nd["x_norm"]) * canvas_w
			var pos := Vector2(x_pos, y_pos)

			var btn := Button.new()
			btn.text = "%s\n%s" % [str(meta["icon"]), str(meta["label"])]
			btn.size = btn_sz
			btn.position = pos - btn_sz * 0.5
			btn.disabled = not is_reach
			btn.add_theme_font_size_override("font_size", 19 if is_boss else 16)

			var col: Color = meta["color"]
			var sb := StyleBoxFlat.new()
			if is_reach:
				sb.bg_color = col.darkened(0.32)
				sb.border_color = Color(1.0, 0.92, 0.42, 1.0)
				sb.set_border_width_all(4)
				sb.shadow_color = Color(col.r, col.g, col.b, 0.65)
				sb.shadow_size = 12
			elif is_visited:
				sb.bg_color = Color(0.18, 0.28, 0.24, 0.82)
				sb.border_color = Color(0.45, 0.78, 0.56, 0.75)
				sb.set_border_width_all(2)
			else:
				sb.bg_color = Color(0.08, 0.13, 0.14, 0.74)
				sb.border_color = Color(col.r, col.g, col.b, 0.45)
				sb.set_border_width_all(2)
			sb.set_corner_radius_all(18 if is_boss else 14)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("disabled", sb)
			var hb := sb.duplicate() as StyleBoxFlat
			hb.bg_color = col.darkened(0.12)
			btn.add_theme_stylebox_override("hover", hb)
			btn.add_theme_stylebox_override("pressed", hb)
			btn.add_theme_color_override("font_color", Color.WHITE)
			btn.add_theme_color_override("font_disabled_color", Color(0.82, 0.88, 0.86, 0.78))

			if is_reach:
				var nd_copy: Dictionary = nd
				btn.pressed.connect(func() -> void: node_selected.emit(nd_copy))
				btn.pivot_offset = btn_sz * 0.5
				var tw: Tween = btn.create_tween().set_loops()
				tw.tween_property(btn, "scale", Vector2(1.07, 1.07), 0.55).set_trans(Tween.TRANS_SINE)
				tw.tween_property(btn, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)

			_canvas.add_child(btn)
			_node_lookup[nid] = {"data": nd, "pos": pos, "btn": btn}

	_lines_ctrl.queue_redraw()


func _draw_paths() -> void:
	for k in _node_lookup.keys():
		var info: Dictionary = _node_lookup[k]
		var nd: Dictionary = info["data"]
		var p0: Vector2 = info["pos"]
		var from_visited: bool = bool(nd.get("visited", false))
		for nxt_id_v in nd.get("next", []):
			var nid: String = str(nxt_id_v)
			if not _node_lookup.has(nid):
				continue
			var p1: Vector2 = _node_lookup[nid]["pos"]
			var is_active: bool = _reachable_ids.has(nid) and (from_visited or _current_floor < 0)
			var line_col := Color(1.0, 0.90, 0.40, 0.92) if is_active else (Color(0.45, 0.85, 0.62, 0.55) if from_visited else Color(0.65, 0.78, 0.76, 0.35))
			var width: float = 5.0 if is_active else 3.0
			_lines_ctrl.draw_line(p0, p1, line_col, width, true)


func _scroll_to_active_floor() -> void:
	var target_floor: int = clampi(_current_floor + 1, 0, _floors.size() - 1)
	var total_h: float = _canvas.custom_minimum_size.y
	var y_pos: float = total_h - BOTTOM_PAD - float(target_floor) * ROW_HEIGHT
	var target_scroll: int = maxi(0, int(y_pos - _scroll.size.y * 0.62))
	_scroll.scroll_vertical = target_scroll
