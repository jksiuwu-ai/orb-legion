class_name UpgradeModal
extends Control

## Roguelite 3-choice upgrade modal shown between cleared waves.
## Offers star-up upgrades for alive allies plus global skill/vitality buffs.

signal upgrade_chosen(choice: Dictionary)

var _cards_row: VBoxContainer
var _title_label: Label


func _ready() -> void:
	visible = false
	# Cover ONLY the bottom OrbBoard area so the HD-2D battlefield stays 100% visible
	anchor_left = 0.04
	anchor_right = 0.96
	anchor_top = 0.56
	anchor_bottom = 0.99
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.05, 0.04, 0.84)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 400)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.14, 0.11, 0.08, 0.97)
	psb.border_color = Color(0.95, 0.78, 0.36, 1.0)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "Wave 通關！請選擇一項強化"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48, 1.0))
	vbox.add_child(_title_label)

	_cards_row = VBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 10)
	vbox.add_child(_cards_row)


func show_choices(choices: Array[Dictionary], cleared_wave: int, custom_title: String = "") -> void:
	_title_label.text = custom_title if custom_title != "" else ("Wave %d 通關！3 選 1 全局 Buff" % cleared_wave)
	for child: Node in _cards_row.get_children():
		child.queue_free()

	for choice: Dictionary in choices:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 108)
		btn.text = "%s\n%s" % [str(choice.get("title", "強化")), str(choice.get("desc", ""))]
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86, 1.0))

		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.24, 0.19, 0.13, 0.98)
		bsb.border_color = choice.get("color", Color(0.95, 0.78, 0.36, 1.0))
		bsb.set_border_width_all(3)
		bsb.set_corner_radius_all(12)
		btn.add_theme_stylebox_override("normal", bsb)

		var hsb := bsb.duplicate() as StyleBoxFlat
		hsb.bg_color = Color(0.36, 0.28, 0.18, 1.0)
		btn.add_theme_stylebox_override("hover", hsb)
		btn.add_theme_stylebox_override("pressed", hsb)

		var captured: Dictionary = choice
		btn.pressed.connect(func() -> void:
			visible = false
			upgrade_chosen.emit(captured)
		)
		_cards_row.add_child(btn)

	visible = true
