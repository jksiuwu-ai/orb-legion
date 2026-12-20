class_name InventoryPanel
extends PanelContainer

## Replaces the OrbBoard area when toggled open.
## Players can drag any gear card straight onto a 3D unit (deploy or bench) to equip it (max 3 slots/unit).

signal item_equip_requested(item_index: int, screen_pos: Vector2)
signal close_requested

var _grid: GridContainer
var _empty_label: Label
var _drag_preview: PanelContainer = null
var _dragging_idx: int = -1
var _active_touch_id: int = -1
var _items: Array[Dictionary] = []


func _ready() -> void:
	name = "InventoryPanel"
	visible = false
	z_index = 45
	anchors_preset = Control.PRESET_TOP_WIDE
	anchor_left = 0.03
	anchor_top = 0.575
	anchor_right = 0.97
	anchor_bottom = 0.985
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.10, 0.12, 0.96)
	sb.border_color = Color(0.95, 0.80, 0.36, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	add_theme_stylebox_override("panel", sb)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "🧰 道具欄（拖曳裝備到上方角色｜每人上限 3 件）"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50, 1.0))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "返回轉珠"
	close_btn.custom_minimum_size = Vector2(96, 32)
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_btn)

	_empty_label = Label.new()
	_empty_label.text = "目前尚無裝備\n前往高塔上的 🧰 裝備節點 或 ☠ 精英戰鬥 取得！"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_label.add_theme_font_size_override("font_size", 18)
	_empty_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.84, 0.82))
	vbox.add_child(_empty_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)


func refresh_items(items: Array[Dictionary]) -> void:
	_items = items
	for child: Node in _grid.get_children():
		child.queue_free()

	_empty_label.visible = items.is_empty()
	for i: int in range(items.size()):
		var it: Dictionary = items[i]
		var card := _build_item_card(i, it)
		_grid.add_child(card)


func _build_item_card(idx: int, it: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 74)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var col: Color = it.get("color", Color(0.85, 0.72, 0.36))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.16, 0.19, 0.96)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	card.add_theme_stylebox_override("panel", sb)

	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	card.add_child(m)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	m.add_child(vb)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = "%s %s" % [str(it.get("icon", "🧰")), str(it.get("name", "裝備"))]
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", col.lightened(0.28))
	vb.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.text = str(it.get("desc", ""))
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.96, 0.95))
	vb.add_child(desc_lbl)

	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var t := event as InputEventScreenTouch
			if t.pressed and _dragging_idx == -1:
				_active_touch_id = t.index
				_start_drag(idx, it, card.global_position + t.position)
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _dragging_idx == -1 and _active_touch_id == -1:
				_start_drag(idx, it, card.global_position + mb.position)
	)
	return card


func _start_drag(idx: int, it: Dictionary, screen_pos: Vector2) -> void:
	_dragging_idx = idx
	if is_instance_valid(_drag_preview):
		_drag_preview.queue_free()
	_drag_preview = PanelContainer.new()
	_drag_preview.top_level = true
	_drag_preview.z_index = 120
	_drag_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = it.get("color", Color(1.0, 0.84, 0.35))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.14, 0.94)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	_drag_preview.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = "  %s %s  " % [str(it.get("icon", "")), str(it.get("name", ""))]
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	_drag_preview.add_child(lbl)
	add_child(_drag_preview)
	_drag_preview.position = screen_pos - Vector2(68.0, 26.0)


func _input(event: InputEvent) -> void:
	if _dragging_idx == -1:
		return
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _active_touch_id and is_instance_valid(_drag_preview):
			_drag_preview.position = d.position - Vector2(68.0, 26.0)
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if not t.pressed and t.index == _active_touch_id:
			_finish_drag(t.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _active_touch_id == -1 and is_instance_valid(_drag_preview):
			_drag_preview.position = mm.position - Vector2(68.0, 26.0)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _active_touch_id == -1:
			_finish_drag(mb.position)


func _finish_drag(screen_pos: Vector2) -> void:
	var idx: int = _dragging_idx
	_dragging_idx = -1
	_active_touch_id = -1
	if is_instance_valid(_drag_preview):
		_drag_preview.queue_free()
		_drag_preview = null
	if idx >= 0 and idx < _items.size():
		item_equip_requested.emit(idx, screen_pos)
