class_name ShopModal
extends PanelContainer

## Compact portrait-friendly Equipment-only Shop Modal (GL Compatibility safe).
## - NO Relics are sold here (Relics come exclusively from starter/mini-boss/events).
## - Equipment prices stay FIXED at EQUIP_PRICE (100 G) for the entire 30-wave run.
## - First reroll per visit is FREE; subsequent rerolls cost REROLL_PRICE (25 G).

signal item_bought(item: Dictionary, price: int)
signal heal_bought(price: int)
signal reroll_requested(cost: int)
signal closed

const EQUIP_PRICE: int = 100
const HEAL_PRICE: int = 60
const REROLL_PRICE: int = 25

var _gold: int = 0
var _equip_price: int = EQUIP_PRICE
var _items: Array[Dictionary] = []
var _sold_flags: Array[bool] = []
var _heal_sold: bool = false
var _free_reroll_available: bool = true

var _gold_lbl: Label
var _sub_lbl: Label
var _list_box: VBoxContainer
var _heal_btn: Button
var _reroll_btn: Button


func _ready() -> void:
	name = "ShopModal"
	visible = false
	z_index = 120
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 0.06
	anchor_right = 0.94
	anchor_top = 0.22
	anchor_bottom = 0.78
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0

	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.09, 0.11, 0.97)
	psb.border_color = Color(0.98, 0.80, 0.30, 0.98)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(16)
	psb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	psb.shadow_size = 16
	psb.shadow_offset = Vector2(0, 6)
	add_theme_stylebox_override("panel", psb)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "🛒 神秘裝備商店"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48, 1.0))
	header.add_child(title)

	_gold_lbl = Label.new()
	_gold_lbl.text = "💰 0 G"
	_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold_lbl.add_theme_font_size_override("font_size", 21)
	_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24, 1.0))
	header.add_child(_gold_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "全場裝備整局固定 100 G（遺物僅由小王／事件獲得）"
	_sub_lbl.add_theme_font_size_override("font_size", 13)
	_sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.82, 0.90))
	vbox.add_child(_sub_lbl)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_list_box)

	_heal_btn = Button.new()
	_heal_btn.custom_minimum_size = Vector2(0, 48)
	_heal_btn.add_theme_font_size_override("font_size", 17)
	_heal_btn.pressed.connect(func() -> void:
		if _heal_sold or _gold < HEAL_PRICE:
			return
		heal_bought.emit(HEAL_PRICE)
	)
	vbox.add_child(_heal_btn)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bot_row)

	_reroll_btn = Button.new()
	_reroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reroll_btn.custom_minimum_size = Vector2(0, 46)
	_reroll_btn.add_theme_font_size_override("font_size", 16)
	_reroll_btn.pressed.connect(func() -> void:
		var cost: int = 0 if _free_reroll_available else REROLL_PRICE
		if _gold < cost:
			return
		_free_reroll_available = false
		reroll_requested.emit(cost)
	)
	bot_row.add_child(_reroll_btn)

	var leave_btn := Button.new()
	leave_btn.text = "➡ 繼續下一波"
	leave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_btn.custom_minimum_size = Vector2(0, 46)
	leave_btn.add_theme_font_size_override("font_size", 17)
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.14, 0.48, 0.30, 0.96)
	lsb.border_color = Color(0.88, 0.80, 0.42, 0.92)
	lsb.set_border_width_all(2)
	lsb.set_corner_radius_all(10)
	leave_btn.add_theme_stylebox_override("normal", lsb)
	leave_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	bot_row.add_child(leave_btn)


func open_shop(gold: int, items: Array[Dictionary], equip_price: int = EQUIP_PRICE) -> void:
	_gold = gold
	_equip_price = equip_price
	_items = items
	_sold_flags.clear()
	for _i in range(items.size()):
		_sold_flags.append(false)
	_heal_sold = false
	_free_reroll_available = true
	if _sub_lbl != null:
		_sub_lbl.text = "全場裝備整局固定 %d G（遺物僅由小王／事件獲得）" % _equip_price
	if get_parent() != null:
		get_parent().move_child(self, -1)
	visible = true
	_refresh_ui()


func refresh_stock(gold: int, items: Array[Dictionary]) -> void:
	_gold = gold
	_items = items
	_sold_flags.clear()
	for _i in range(items.size()):
		_sold_flags.append(false)
	_refresh_ui()


func update_state_after_buy(gold: int, bought_idx: int) -> void:
	_gold = gold
	if bought_idx >= 0 and bought_idx < _sold_flags.size():
		_sold_flags[bought_idx] = true
	_refresh_ui()


func update_state_after_heal(gold: int) -> void:
	_gold = gold
	_heal_sold = true
	_refresh_ui()


func _refresh_ui() -> void:
	_gold_lbl.text = "💰 %d G" % _gold
	for c: Node in _list_box.get_children():
		c.queue_free()

	for i in range(_items.size()):
		var it: Dictionary = _items[i]
		var sold: bool = (i < _sold_flags.size() and _sold_flags[i])
		var row_panel := PanelContainer.new()
		var rsb := StyleBoxFlat.new()
		var acc: Color = it.get("color", Color(0.95, 0.78, 0.28))
		rsb.bg_color = Color(0.10, 0.14, 0.17, 0.94) if not sold else Color(0.08, 0.09, 0.10, 0.65)
		rsb.border_color = acc if not sold else Color(0.32, 0.34, 0.36, 0.50)
		rsb.set_border_width_all(2)
		rsb.set_corner_radius_all(10)
		row_panel.add_theme_stylebox_override("panel", rsb)
		_list_box.add_child(row_panel)

		var rm := MarginContainer.new()
		rm.add_theme_constant_override("margin_left", 10)
		rm.add_theme_constant_override("margin_right", 10)
		rm.add_theme_constant_override("margin_top", 8)
		rm.add_theme_constant_override("margin_bottom", 8)
		row_panel.add_child(rm)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		rm.add_child(rh)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		rh.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s %s" % [str(it.get("icon", "")), str(it.get("name", ""))]
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", acc.lightened(0.28) if not sold else Color(0.55, 0.55, 0.55))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(it.get("desc", ""))
		desc_lbl.add_theme_font_size_override("font_size", 14)
		desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.90) if not sold else Color(0.50, 0.50, 0.50))
		info.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(98, 44)
		buy_btn.add_theme_font_size_override("font_size", 16)
		if sold:
			buy_btn.text = "已購買 ✓"
			buy_btn.disabled = true
		else:
			buy_btn.text = "💰 %d G" % _equip_price
			buy_btn.disabled = (_gold < _equip_price)
			var idx: int = i
			var item_ref: Dictionary = it
			buy_btn.pressed.connect(func() -> void:
				if _gold < _equip_price or _sold_flags[idx]:
					return
				_sold_flags[idx] = true
				item_bought.emit(item_ref, _equip_price)
			)
		rh.add_child(buy_btn)

	if _heal_sold:
		_heal_btn.text = "💊 營地治療已購買 ✓"
		_heal_btn.disabled = true
	else:
		_heal_btn.text = "💊 營地治療：全隊回復 30%% HP（%d G）" % HEAL_PRICE
		_heal_btn.disabled = (_gold < HEAL_PRICE)

	if _free_reroll_available:
		_reroll_btn.text = "🔄 刷新裝備（免費 1 次）"
		_reroll_btn.disabled = false
	else:
		_reroll_btn.text = "🔄 刷新裝備（%d G）" % REROLL_PRICE
		_reroll_btn.disabled = (_gold < REROLL_PRICE)
