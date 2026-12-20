class_name HUD
extends Control

@onready var _header_row: HBoxContainer = $TopBar/Margin/VBox/HeaderRow
@onready var _title_label: Label = $TopBar/Margin/VBox/HeaderRow/TitleLabel
@onready var _hint_label: Label = $TopBar/Margin/VBox/HeaderRow/HintLabel
@onready var _summary_label: Label = $TopBar/Margin/VBox/SummaryLabel
@onready var _combo_banner: PanelContainer = $ComboBanner
@onready var _combo_label: Label = $ComboBanner/Margin/VBox/ComboCountLabel
@onready var _combo_detail_label: Label = $ComboBanner/Margin/VBox/ComboDetailLabel

var _combo_tween: Tween
var _meter_panel: PanelContainer
var _meter_rows_box: VBoxContainer
var _meter_metric: String = "dmg" # "dmg" | "tank" | "heal"
var _meter_tab_btns: Dictionary = {}
var _meter_timer: float = 0.0
const ENABLE_DEV_MODE: bool = true

var _settings_popup: PanelContainer = null
var _volume_val_label: Label = null
var _dev_panel: PanelContainer = null
var _dev_god_btn: Button = null
var _dev_action_cb: Callable = Callable()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.text = "ORB LEGION"
	_hint_label.text = "Wave 1/5"
	_summary_label.text = "按住珠子與鄰珠交換即開始 5 秒倒數（直或橫 3+ 消珠）"
	_combo_banner.visible = false
	_combo_banner.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_combo_banner.anchor_left = 0.03
	_combo_banner.anchor_top = 0.40
	_combo_banner.anchor_right = 0.45
	_combo_banner.anchor_bottom = 0.48
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_combo_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var top_bar := get_node_or_null("TopBar") as PanelContainer
	if top_bar != null:
		top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_combo_banner.resized.connect(func() -> void: _combo_banner.pivot_offset = _combo_banner.size * 0.5)
	_build_combat_meter()
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(0.30))
	_build_settings_button_and_popup()


func _build_settings_button_and_popup() -> void:
	if _header_row.get_node_or_null("SettingsBtn") != null:
		return
	var btn := Button.new()
	btn.name = "SettingsBtn"
	btn.text = "設定"
	btn.custom_minimum_size = Vector2(54, 0)
	btn.add_theme_font_size_override("font_size", 15)
	btn.pressed.connect(func() -> void:
		if _settings_popup != null:
			_settings_popup.visible = not _settings_popup.visible
	)
	_header_row.add_child(btn)

	_settings_popup = PanelContainer.new()
	_settings_popup.name = "SettingsPopup"
	_settings_popup.visible = false
	_settings_popup.z_index = 100
	_settings_popup.anchor_left = 0.14
	_settings_popup.anchor_right = 0.86
	_settings_popup.anchor_top = 0.28
	_settings_popup.anchor_bottom = 0.50
	_settings_popup.offset_left = 0
	_settings_popup.offset_top = 0
	_settings_popup.offset_right = 0
	_settings_popup.offset_bottom = 0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.08, 0.11, 0.13, 0.96)
	psb.border_color = Color(0.88, 0.78, 0.42, 0.95)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(14)
	_settings_popup.add_theme_stylebox_override("panel", psb)
	add_child(_settings_popup)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_settings_popup.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "音效設定"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52, 1.0))
	vbox.add_child(title)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 12)
	vbox.add_child(vol_row)

	var vol_lbl := Label.new()
	vol_lbl.text = "主音量"
	vol_lbl.add_theme_font_size_override("font_size", 18)
	vol_row.add_child(vol_lbl)

	var bus_idx: int = AudioServer.get_bus_index("Master")
	var cur_lin: float = 0.0 if AudioServer.is_bus_mute(bus_idx) else clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_idx)), 0.0, 1.0)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.02
	slider.value = cur_lin
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 32)
	vol_row.add_child(slider)

	_volume_val_label = Label.new()
	_volume_val_label.custom_minimum_size = Vector2(54, 0)
	_volume_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_volume_val_label.add_theme_font_size_override("font_size", 18)
	_volume_val_label.text = "%d%%" % int(round(cur_lin * 100.0))
	vol_row.add_child(_volume_val_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var mute_btn := Button.new()
	mute_btn.text = "靜音"
	mute_btn.toggle_mode = true
	mute_btn.button_pressed = AudioServer.is_bus_mute(bus_idx)
	mute_btn.custom_minimum_size = Vector2(110, 40)
	btn_row.add_child(mute_btn)

	var close_btn := Button.new()
	close_btn.text = "關閉"
	close_btn.custom_minimum_size = Vector2(110, 40)
	close_btn.pressed.connect(func() -> void: _settings_popup.visible = false)
	btn_row.add_child(close_btn)

	if ENABLE_DEV_MODE:
		var dev_toggle := Button.new()
		dev_toggle.name = "DevModeToggleBtn"
		dev_toggle.text = "🛠 開發者模式（測試面板）"
		dev_toggle.custom_minimum_size = Vector2(0, 38)
		dev_toggle.add_theme_font_size_override("font_size", 15)
		dev_toggle.pressed.connect(func() -> void:
			if _dev_panel != null:
				_dev_panel.visible = not _dev_panel.visible
			_settings_popup.visible = false
		)
		vbox.add_child(dev_toggle)

	slider.value_changed.connect(func(v: float) -> void:
		var bi: int = AudioServer.get_bus_index("Master")
		if v <= 0.001:
			AudioServer.set_bus_mute(bi, true)
			mute_btn.button_pressed = true
		else:
			AudioServer.set_bus_mute(bi, false)
			AudioServer.set_bus_volume_db(bi, linear_to_db(v))
			mute_btn.button_pressed = false
		_volume_val_label.text = "%d%%" % int(round(v * 100.0))
	)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		if not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")):
			OrbFeedback.play_swap()
	)
	mute_btn.toggled.connect(func(pressed: bool) -> void:
		var bi: int = AudioServer.get_bus_index("Master")
		AudioServer.set_bus_mute(bi, pressed)
	)
	if ENABLE_DEV_MODE:
		_build_dev_panel()


func setup_dev_tools(on_action: Callable) -> void:
	_dev_action_cb = on_action


func get_dev_panel() -> PanelContainer:
	return _dev_panel


func set_dev_god_mode_state(enabled: bool) -> void:
	if _dev_god_btn != null:
		_dev_god_btn.button_pressed = enabled
		_dev_god_btn.text = "無敵：開" if enabled else "無敵：關"


func _build_dev_panel() -> void:
	if _dev_panel != null:
		return
	_dev_panel = PanelContainer.new()
	_dev_panel.name = "DevToolsPanel"
	_dev_panel.visible = false
	_dev_panel.z_index = 115
	_dev_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dev_panel.anchor_left = 0.015
	_dev_panel.anchor_right = 0.42
	_dev_panel.anchor_top = 0.14
	_dev_panel.anchor_bottom = 0.56
	_dev_panel.offset_left = 0
	_dev_panel.offset_top = 0
	_dev_panel.offset_right = 0
	_dev_panel.offset_bottom = 0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.09, 0.13, 0.94)
	psb.border_color = Color(0.45, 0.85, 1.0, 0.92)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(12)
	_dev_panel.add_theme_stylebox_override("panel", psb)
	add_child(_dev_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_dev_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "🛠 開發者測試"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.56, 0.92, 1.0, 1.0))
	hdr.add_child(title)
	var close_b := Button.new()
	close_b.text = "×"
	close_b.custom_minimum_size = Vector2(30, 26)
	close_b.pressed.connect(func() -> void: _dev_panel.visible = false)
	hdr.add_child(close_b)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	vbox.add_child(grid)

	var defs: Array[Array] = [
		["lv_add_1", "全員 +1等"],
		["lv_add_5", "全員 +5等"],
		["lv_set_10", "全員 Lv.10"],
		["lv_set_20", "全員 Lv.20"],
		["wave_next", "跳下波"],
		["wave_10", "跳 W10"],
		["wave_20", "跳 W20"],
		["wave_28", "跳 W28"],
		["wave_30", "跳 W30王"],
		["gold_500", "+500 G"],
		["open_shop", "開商店"],
		["give_relic", "領遺物"],
		["give_equip", "領裝備"],
		["heal_full", "全隊回滿"],
	]
	for d: Array in defs:
		var b := Button.new()
		b.text = d[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 32)
		b.add_theme_font_size_override("font_size", 13)
		var aid: String = d[0]
		b.pressed.connect(func() -> void:
			if _dev_action_cb.is_valid():
				_dev_action_cb.call(aid)
		)
		grid.add_child(b)

	_dev_god_btn = Button.new()
	_dev_god_btn.text = "無敵：關"
	_dev_god_btn.toggle_mode = true
	_dev_god_btn.custom_minimum_size = Vector2(0, 34)
	_dev_god_btn.add_theme_font_size_override("font_size", 14)
	_dev_god_btn.toggled.connect(func(pressed: bool) -> void:
		_dev_god_btn.text = "無敵：開" if pressed else "無敵：關"
		if _dev_action_cb.is_valid():
			_dev_action_cb.call("god_on" if pressed else "god_off")
	)
	vbox.add_child(_dev_god_btn)


func _process(delta: float) -> void:
	if _meter_panel == null or not _meter_panel.visible:
		return
	_meter_timer += delta
	if _meter_timer >= 0.2:
		_meter_timer = 0.0
		_refresh_combat_meter()


func _build_combat_meter() -> void:
	_meter_panel = PanelContainer.new()
	_meter_panel.name = "CombatMeterPanel"
	_meter_panel.anchor_left = 0.67
	_meter_panel.anchor_right = 0.985
	_meter_panel.anchor_top = 0.072
	_meter_panel.anchor_bottom = 0.255
	_meter_panel.offset_left = 0
	_meter_panel.offset_top = 0
	_meter_panel.offset_right = 0
	_meter_panel.offset_bottom = 0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.08, 0.09, 0.68)
	psb.border_color = Color(0.42, 0.72, 0.62, 0.45)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(8)
	_meter_panel.add_theme_stylebox_override("panel", psb)
	add_child(_meter_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	_meter_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	vbox.add_child(tabs)

	var tab_defs: Array[Array] = [
		["dmg", "傷"],
		["tank", "坦"],
		["heal", "補"],
	]
	for td: Array in tab_defs:
		var m_key: String = td[0]
		var btn := Button.new()
		btn.text = td[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 22)
		btn.add_theme_font_size_override("font_size", 12)
		btn.toggle_mode = true
		btn.button_pressed = (m_key == _meter_metric)
		btn.pressed.connect(func() -> void:
			_meter_metric = m_key
			for k in _meter_tab_btns.keys():
				(_meter_tab_btns[k] as Button).button_pressed = (k == m_key)
			_refresh_combat_meter()
		)
		_meter_tab_btns[m_key] = btn
		tabs.add_child(btn)

	_meter_rows_box = VBoxContainer.new()
	_meter_rows_box.add_theme_constant_override("separation", 2)
	vbox.add_child(_meter_rows_box)
	_refresh_combat_meter()


func _refresh_combat_meter() -> void:
	if _meter_rows_box == null:
		return
	for c: Node in _meter_rows_box.get_children():
		c.queue_free()

	var list: Array[Dictionary] = CombatStats.get_sorted_entries(_meter_metric)
	if list.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "尚無紀錄"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 11)
		empty_lbl.add_theme_color_override("font_color", Color(0.75, 0.85, 0.82, 0.72))
		_meter_rows_box.add_child(empty_lbl)
		return

	var max_val: float = maxf(1.0, float(list[0].get(_meter_metric, 1.0)))
	var bar_col: Color = Color(0.96, 0.45, 0.28, 0.85)
	if _meter_metric == "tank":
		bar_col = Color(0.36, 0.70, 1.0, 0.85)
	elif _meter_metric == "heal":
		bar_col = Color(0.36, 0.94, 0.56, 0.85)

	var limit: int = mini(5, list.size())
	for i: int in range(limit):
		var e: Dictionary = list[i]
		var val: float = float(e.get(_meter_metric, 0.0))
		var row := Control.new()
		row.custom_minimum_size = Vector2(0, 18)
		_meter_rows_box.add_child(row)

		var bg := ColorRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.08, 0.12, 0.14, 0.72)
		row.add_child(bg)

		var fill := ColorRect.new()
		fill.anchor_left = 0.0
		fill.anchor_top = 0.0
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(val / max_val, 0.04, 1.0)
		fill.offset_right = 0
		fill.color = bar_col
		row.add_child(fill)

		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.text = " %s  %d" % [str(e.get("name", "?")), int(round(val))]
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
		lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lbl)


func on_turn_started() -> void:
	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_banner.visible = false
	_summary_label.text = "拖動中... 放手或倒數結束即結算"


func show_combo_step(combo_count: int, match_info: Dictionary) -> void:
	var cls_type: GameConstants.ClassType = match_info["class_type"]
	var cfg: ClassConfig = ClassCatalog.get_config(cls_type)
	var orb_count: int = match_info["count"]
	var tier: GameConstants.SpawnTier = match_info["tier"]
	var tier_text: String = GameConstants.tier_display_name(tier)

	_combo_banner.visible = true
	_combo_banner.pivot_offset = _combo_banner.size * 0.5
	_combo_label.text = "%d COMBO!" % combo_count
	_combo_label.add_theme_color_override("font_color", cfg.accent_color if cfg != null else Color.WHITE)
	_combo_detail_label.text = "%s %d 粒 (%s版)" % [
		cfg.display_name if cfg != null else "未知",
		orb_count,
		tier_text,
	]

	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_banner.scale = Vector2(0.8, 0.8)
	_combo_banner.modulate.a = 1.0
	_combo_tween = create_tween()
	_combo_tween.tween_property(_combo_banner, "scale", Vector2(1.06, 1.06), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_combo_tween.tween_property(_combo_banner, "scale", Vector2.ONE, 0.08)


func show_turn_summary(all_matches: Array[Dictionary], total_combos: int) -> void:
	if total_combos <= 0 or all_matches.is_empty():
		_summary_label.text = "本次無達成直向或橫向 3 粒以上連線（0 Combo）"
		_combo_banner.visible = false
		return

	var parts: Array[String] = []
	for m: Dictionary in all_matches:
		var cfg: ClassConfig = ClassCatalog.get_config(m["class_type"])
		var tier_name: String = GameConstants.tier_display_name(m["tier"])
		parts.append("%s×%d(%s)" % [cfg.display_name if cfg != null else "?", int(m["count"]), tier_name])

	_summary_label.text = "結算 %d Combo：%s" % [total_combos, "、".join(parts)]

	if _combo_tween != null and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_tween = create_tween()
	_combo_tween.tween_interval(1.1)
	_combo_tween.tween_property(_combo_banner, "modulate:a", 0.0, 0.3)
	_combo_tween.tween_callback(func() -> void: _combo_banner.visible = false)


var _start_popup: PanelContainer
var _start_btn: Button
var _start_popup_dismissed: bool = false


func setup_start_button(on_start_pressed: Callable) -> void:
	if _start_popup != null:
		return
	_start_popup = PanelContainer.new()
	_start_popup.name = "StartBattlePopup"
	_start_popup.z_index = 60
	_start_popup.anchor_left = 0.20
	_start_popup.anchor_right = 0.80
	_start_popup.anchor_top = 0.69
	_start_popup.anchor_bottom = 0.855
	_start_popup.offset_left = 0
	_start_popup.offset_top = 0
	_start_popup.offset_right = 0
	_start_popup.offset_bottom = 0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.10, 0.11, 0.93)
	psb.border_color = Color(0.95, 0.84, 0.42, 0.98)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(16)
	psb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	psb.shadow_size = 14
	psb.shadow_offset = Vector2(0, 6)
	_start_popup.add_theme_stylebox_override("panel", psb)
	_start_popup.visible = false
	_start_popup.resized.connect(func() -> void: _start_popup.pivot_offset = _start_popup.size * 0.5)
	add_child(_start_popup)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_start_popup.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "隊伍準備就緒"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65, 1.0))
	vbox.add_child(title)

	_start_btn = Button.new()
	_start_btn.name = "StartBattleButton"
	_start_btn.text = "START 開戰"
	_start_btn.custom_minimum_size = Vector2(0, 56)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.add_theme_font_size_override("font_size", 24)
	_start_btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.56, 0.34, 0.98)
	sb.border_color = Color(0.95, 0.86, 0.42, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	_start_btn.add_theme_stylebox_override("normal", sb)
	var hb := sb.duplicate() as StyleBoxFlat
	hb.bg_color = Color(0.20, 0.68, 0.42, 1.0)
	_start_btn.add_theme_stylebox_override("hover", hb)
	_start_btn.add_theme_stylebox_override("pressed", hb)
	_start_btn.pressed.connect(func() -> void:
		_start_popup_dismissed = false
		_start_popup.visible = false
		on_start_pressed.call()
	)
	vbox.add_child(_start_btn)

	var dismiss_btn := Button.new()
	dismiss_btn.name = "DismissStartPopupBtn"
	dismiss_btn.text = "稍後調整站位 / 繼續轉珠"
	dismiss_btn.custom_minimum_size = Vector2(0, 32)
	dismiss_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dismiss_btn.add_theme_font_size_override("font_size", 14)
	dismiss_btn.add_theme_color_override("font_color", Color(0.82, 0.90, 0.88, 0.92))
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.16, 0.22, 0.24, 0.72)
	dsb.set_corner_radius_all(8)
	dsb.content_margin_left = 14
	dsb.content_margin_right = 14
	dismiss_btn.add_theme_stylebox_override("normal", dsb)
	var dhb := dsb.duplicate() as StyleBoxFlat
	dhb.bg_color = Color(0.24, 0.34, 0.36, 0.90)
	dismiss_btn.add_theme_stylebox_override("hover", dhb)
	dismiss_btn.add_theme_stylebox_override("pressed", dhb)
	dismiss_btn.pressed.connect(func() -> void:
		_start_popup_dismissed = true
		_start_popup.visible = false
	)
	vbox.add_child(dismiss_btn)


func set_start_button_visible(is_vis: bool, custom_text: String = "") -> void:
	if _start_popup == null or _start_btn == null:
		return
	if custom_text != "":
		_start_btn.text = custom_text
		var is_advance: bool = ("前進" in custom_text)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.76, 0.46, 0.14, 0.98) if is_advance else Color(0.14, 0.56, 0.34, 0.98)
		sb.border_color = Color(1.0, 0.90, 0.52, 1.0)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(12)
		_start_btn.add_theme_stylebox_override("normal", sb)
		var hb := sb.duplicate() as StyleBoxFlat
		hb.bg_color = sb.bg_color.lightened(0.14)
		_start_btn.add_theme_stylebox_override("hover", hb)
		_start_btn.add_theme_stylebox_override("pressed", hb)
	if not is_vis:
		_start_popup_dismissed = false
		_start_popup.visible = false
		return
	# When the game explicitly requests showing the start popup after an action, re-show even if previously dismissed.
	var was_visible: bool = _start_popup.visible
	_start_popup_dismissed = false
	_start_popup.visible = true
	if not was_visible:
		_start_popup.pivot_offset = _start_popup.size * 0.5
		_start_popup.scale = Vector2(0.80, 0.80)
		var tw: Tween = create_tween()
		tw.tween_property(_start_popup, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func setup_refresh_button(on_refresh: Callable) -> void:
	if _header_row.get_node_or_null("RefreshBtn") != null:
		return
	var btn := Button.new()
	btn.name = "RefreshBtn"
	btn.text = "重開"
	btn.custom_minimum_size = Vector2(58, 0)
	btn.add_theme_font_size_override("font_size", 16)
	btn.pressed.connect(on_refresh)
	_header_row.add_child(btn)


func setup_speed_buttons(on_speed_selected: Callable) -> void:
	if _header_row.get_node_or_null("SpeedBox") != null:
		return
	var box := HBoxContainer.new()
	box.name = "SpeedBox"
	box.add_theme_constant_override("separation", 4)
	_header_row.add_child(box)

	var speeds: Array[float] = [1.0, 2.0, 3.0]
	var buttons: Array[Button] = []
	for spd: float in speeds:
		var btn := Button.new()
		btn.text = "%dx" % int(spd)
		btn.toggle_mode = true
		btn.button_pressed = (spd == 1.0)
		btn.custom_minimum_size = Vector2(40, 0)
		btn.pressed.connect(func() -> void:
			for b: Button in buttons:
				b.button_pressed = (b == btn)
			on_speed_selected.call(spd)
		)
		buttons.append(btn)
		box.add_child(btn)


var _base_hp_text: String = "1000/1000"
var _wave_text: String = "W1/30"
var _gold_amount: int = 0


func update_gold(amount: int) -> void:
	_gold_amount = maxi(0, amount)
	_refresh_status_header()


func update_base_hp(current_hp: float, max_hp: float) -> void:
	_base_hp_text = "%d/%d" % [int(ceili(current_hp)), int(max_hp)]
	_refresh_status_header()


func update_wave(current_wave: int, total_waves: int) -> void:
	var tag: String = ""
	if total_waves == 30:
		if current_wave >= 30:
			tag = " 👑"
		elif WaveSpawner.is_mini_boss_wave(current_wave):
			tag = " ☠王"
		else:
			var nxt: int = int(ceil(float(current_wave) / 5.0)) * 5
			if nxt > current_wave and nxt <= 25:
				tag = " (王%d)" % nxt
			elif nxt > 25:
				tag = " (王30)"
	_wave_text = "W%d/%d%s" % [current_wave, total_waves, tag]
	_refresh_status_header()


func _refresh_status_header() -> void:
	_hint_label.text = "%s ｜ 💰%d" % [_wave_text, _gold_amount]


func show_game_result(victory: bool, on_restart: Callable) -> void:
	if get_node_or_null("ResultOverlay") != null:
		return
	var panel := PanelContainer.new()
	panel.name = "ResultOverlay"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.12
	panel.anchor_top = 0.34
	panel.anchor_right = 0.88
	panel.anchor_bottom = 0.62
	panel.offset_left = 0
	panel.offset_top = 0
	panel.offset_right = 0
	panel.offset_bottom = 0
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "勝利！通關全部波次" if victory else "失敗！我方全軍覆沒"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.35, 0.95, 0.52, 1.0) if victory else Color(0.95, 0.35, 0.35, 1.0))
	vbox.add_child(title)

	var btn := Button.new()
	btn.text = "重新開始"
	btn.custom_minimum_size = Vector2(160, 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(on_restart)
	vbox.add_child(btn)


func set_status_text(text: String) -> void:
	_summary_label.text = text


func setup_m3_debug_bar(on_spawn_class: Callable, on_spawn_enemy: Callable) -> void:
	if get_node_or_null("M3DebugBar") != null:
		return
	var panel := PanelContainer.new()
	panel.name = "M3DebugBar"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.anchor_left = 0.01
	panel.anchor_top = 0.88
	panel.anchor_right = 0.63
	panel.anchor_bottom = 0.98
	add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	panel.add_child(hbox)

	var class_buttons: Array[Array] = [
		[GameConstants.ClassType.WARRIOR, "1:戰士"],
		[GameConstants.ClassType.ARCHER, "2:弓手"],
		[GameConstants.ClassType.MAGE, "3:法師"],
		[GameConstants.ClassType.PRIEST, "4:牧師"],
		[GameConstants.ClassType.ASSASSIN, "5:刺客"],
	]
	for item: Array in class_buttons:
		var btn := Button.new()
		btn.text = item[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cls_val: GameConstants.ClassType = item[0]
		btn.pressed.connect(func() -> void: on_spawn_class.call(cls_val))
		hbox.add_child(btn)

	var enemy_btn := Button.new()
	enemy_btn.text = "E:敵人"
	enemy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_btn.pressed.connect(on_spawn_enemy)
	hbox.add_child(enemy_btn)
