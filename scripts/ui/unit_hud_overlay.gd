class_name UnitHudOverlay
extends Control

## Crisp 2D screen-space unit names and HP bars projected from 3D unit positions.

var _camera: Camera3D
var _battlefield: Battlefield
var _entries: Dictionary = {} # UnitActor -> Dictionary {root, name_lbl, hp_fill}
var _inspected_unit: UnitActor = null
var _active_touch_id: int = -1
var _tooltip_panel: PanelContainer = null
var _tooltip_label: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_build_tooltip()


func _build_tooltip() -> void:
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "SkillTooltip"
	_tooltip_panel.visible = false
	_tooltip_panel.z_index = 40
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.11, 0.94)
	sb.border_color = Color(0.95, 0.84, 0.42, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	_tooltip_panel.add_theme_stylebox_override("panel", sb)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	_tooltip_panel.add_child(margin)

	_tooltip_label = Label.new()
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_label.add_theme_font_size_override("font_size", 14)
	_tooltip_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	margin.add_child(_tooltip_label)
	add_child(_tooltip_panel)


func _input(event: InputEvent) -> void:
	if _camera == null or _battlefield == null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _active_touch_id == -1:
			var picked: UnitActor = _pick_unit_near_screen_pos(t.position)
			if picked != null:
				_active_touch_id = t.index
				_inspected_unit = picked
				_update_tooltip()
		elif not t.pressed and t.index == _active_touch_id:
			_active_touch_id = -1
			_inspected_unit = null
			if _tooltip_panel != null:
				_tooltip_panel.visible = false
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and _active_touch_id == -1:
			if mb.pressed:
				_inspected_unit = _pick_unit_near_screen_pos(mb.position)
				_update_tooltip()
			else:
				_inspected_unit = null
				if _tooltip_panel != null:
					_tooltip_panel.visible = false


func pick_unit_near_screen_pos(screen_pos: Vector2) -> UnitActor:
	return _pick_unit_near_screen_pos(screen_pos)


func _pick_unit_near_screen_pos(screen_pos: Vector2) -> UnitActor:
	var best: UnitActor = null
	var best_dist: float = 64.0
	for u: UnitActor in _battlefield.get_alive_player_units():
		if not is_instance_valid(u) or not u.stats.is_alive():
			continue
		var wp: Vector3 = u.global_position + Vector3(0.0, 0.65, 0.0)
		if _camera.is_position_behind(wp):
			continue
		var sp: Vector2 = _camera.unproject_position(wp)
		var d: float = sp.distance_to(screen_pos)
		if d < best_dist:
			best_dist = d
			best = u
	return best


func _format_skill_tooltip(u: UnitActor) -> String:
	var s: UnitStatsRuntime = u.stats
	var title_name: String = s.evolution_name if s.evolution_name != "" else s.display_name
	var tag: String = "[技] " if s.has_skill else ""
	var lines: Array[String] = []
	lines.append("%s%s Lv.%d" % [tag, title_name, s.level])
	lines.append("攻 %d ｜ 血 %d/%d ｜ 暴擊 %d%%" % [int(round(s.attack)), int(ceil(s.hp)), int(round(s.max_hp)), int(round(s.crit_chance * 100.0))])
	if s.has_skill:
		var is_aoe: bool = (s.level >= 10 or s.aoe_heal)
		var sname: String = ""
		var sdesc: String = ""
		match s.class_type:
			GameConstants.ClassType.WARRIOR:
				sname = "聖劍全體斬" if is_aoe else "裂地斬"
				sdesc = "全體 2.1× 傷害" if is_aoe else "單體 2.8× 傷害"
			GameConstants.ClassType.ASSASSIN:
				sname = "千刃暗獄" if is_aoe else "影襲雙刃"
				sdesc = "全體 2.2× 傷害" if is_aoe else "低血單體 3.1× 傷害"
			GameConstants.ClassType.ARCHER:
				sname = "流星箭雨" if is_aoe else "穿透羽箭"
				sdesc = "全體 2.0× 傷害" if is_aoe else "單體 2.6× 傷害"
			GameConstants.ClassType.MAGE:
				sname = "炎獄隕石" if is_aoe else "爆裂火球"
				sdesc = "全體 2.3× 傷害" if is_aoe else "單體 2.8× 傷害"
			GameConstants.ClassType.PRIEST:
				sname = "女神祝福" if is_aoe else "聖光治癒"
				sdesc = "全體 2.8× 治療" if is_aoe else "低血單體 3.4× 治療"
		lines.append("技能：%s（%s）" % [sname, sdesc])
		lines.append("冷卻：%.1fs（剩餘 %.1fs）" % [s.skill_interval, maxf(0.0, s.skill_cooldown)])
	else:
		lines.append("技能：未解鎖（單組消 5 連珠解鎖）")

	if s.evolution_id != "":
		for b: Dictionary in EvolutionCatalog.get_branches(s.class_type):
			if str(b.get("id", "")) == s.evolution_id:
				lines.append("進化：%s（%s）" % [str(b.get("name", "")), str(b.get("desc", ""))])
				break
	elif s.level < 10:
		lines.append("進化：Lv.10 開放分支進化")
	if not s.equipped_items.is_empty():
		var eq_names: Array[String] = []
		for it: Dictionary in s.equipped_items:
			eq_names.append("%s%s" % [str(it.get("icon", "")), str(it.get("name", ""))])
		lines.append("裝備 (%d/3)：%s" % [s.equipped_items.size(), " / ".join(eq_names)])
	else:
		lines.append("裝備 (0/3)：可由道具欄拖曳裝備")
	return "\n".join(lines)


func _update_tooltip() -> void:
	if _tooltip_panel == null or _tooltip_label == null:
		return
	if _inspected_unit == null or not is_instance_valid(_inspected_unit) or not _inspected_unit.stats.is_alive():
		_tooltip_panel.visible = false
		return
	var head_y: float = 1.95 if (not _inspected_unit.stats.is_enemy and _inspected_unit.stats.class_type == GameConstants.ClassType.WARRIOR) else 1.58
	var wp: Vector3 = _inspected_unit.global_position + Vector3(0.0, head_y, 0.0)
	if _camera.is_position_behind(wp):
		_tooltip_panel.visible = false
		return
	_tooltip_label.text = _format_skill_tooltip(_inspected_unit)
	_tooltip_panel.visible = true
	_tooltip_panel.reset_size()
	var sp: Vector2 = _camera.unproject_position(wp)
	var psize: Vector2 = _tooltip_panel.get_combined_minimum_size()
	var px: float = clampf(sp.x - psize.x * 0.5, 8.0, maxf(8.0, size.x - psize.x - 8.0))
	var py: float = clampf(sp.y - psize.y - 14.0, 56.0, maxf(56.0, size.y - psize.y - 8.0))
	_tooltip_panel.position = Vector2(px, py)


func setup(p_camera: Camera3D, p_battlefield: Battlefield) -> void:
	_camera = p_camera
	_battlefield = p_battlefield
	CombatStats.set_floating_callback(spawn_floating_number)


func spawn_floating_number(world_pos: Vector3, amount: int, kind: String) -> void:
	if _camera == null or amount <= 0:
		return
	var anchor_pos: Vector3 = world_pos + Vector3(randf_range(-0.22, 0.22), 1.45, 0.0)
	if _camera.is_position_behind(anchor_pos):
		return
	var sp: Vector2 = _camera.unproject_position(anchor_pos)
	if sp.x < -30.0 or sp.x > size.x + 30.0 or sp.y < -30.0 or sp.y > size.y + 30.0:
		return

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 20
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06, 0.95))
	lbl.add_theme_constant_override("outline_size", 4)
	match kind:
		"heal":
			lbl.text = "+%d" % amount
			lbl.add_theme_font_size_override("font_size", 20)
			lbl.add_theme_color_override("font_color", Color(0.38, 1.0, 0.56, 1.0))
		"crit":
			lbl.text = "%d!" % amount
			lbl.add_theme_font_size_override("font_size", 26)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24, 1.0))
		"hurt":
			lbl.text = "-%d" % amount
			lbl.add_theme_font_size_override("font_size", 19)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42, 1.0))
		_:
			lbl.text = "-%d" % amount
			lbl.add_theme_font_size_override("font_size", 19)
			lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))

	lbl.position = sp - Vector2(28.0, 14.0)
	add_child(lbl)
	lbl.scale = Vector2(1.32, 1.32) if kind == "crit" else Vector2(1.12, 1.12)
	var tw: Tween = lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 48.0, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.34).set_delay(0.34)
	tw.chain().tween_callback(lbl.queue_free)


func show_skill_name_popup(world_pos: Vector3, accent_color: Color, skill_name: String = "") -> void:
	if _camera == null or skill_name == "":
		return
	var wp_lbl: Vector3 = world_pos + Vector3(0.0, 1.95, 0.0)
	if _camera.is_position_behind(wp_lbl):
		return
	var sp_lbl: Vector2 = _camera.unproject_position(wp_lbl)
	var lbl := Label.new()
	lbl.text = "⚡ %s！" % skill_name
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 45
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.62, 1.0).lerp(accent_color, 0.25))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06, 0.96))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = Vector2(clampf(sp_lbl.x - 56.0, 8.0, maxf(8.0, size.x - 140.0)), maxf(48.0, sp_lbl.y - 26.0))
	add_child(lbl)
	lbl.scale = Vector2(0.75, 0.75)
	var ltw: Tween = lbl.create_tween().set_parallel(true)
	ltw.set_ignore_time_scale(true)
	ltw.tween_property(lbl, "scale", Vector2(1.08, 1.08), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ltw.tween_property(lbl, "position:y", lbl.position.y - 36.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ltw.tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.50)
	ltw.chain().tween_callback(lbl.queue_free)


func _process(_delta: float) -> void:
	if _camera == null or _battlefield == null:
		return

	var alive: Array[UnitActor] = _battlefield.get_all_alive_units()
	var seen: Dictionary = {}

	for u: UnitActor in alive:
		if not is_instance_valid(u) or not u.stats.is_alive():
			continue
		seen[u] = true
		var entry: Dictionary = _entries.get(u, {})
		if entry.is_empty():
			entry = _create_entry(u)
			_entries[u] = entry

		var head_offset_y: float = 1.65 if (not u.stats.is_enemy and u.stats.class_type == GameConstants.ClassType.WARRIOR) else 1.25
		if u.stats.is_enemy and u.stats.unit_id == "boss_orc":
			head_offset_y = 3.25
		elif u.stats.is_enemy and u.scale.x > 1.4:
			head_offset_y = 2.35
		var world_pos: Vector3 = u.global_position + Vector3(0.0, head_offset_y, 0.0)
		var root: Control = entry["root"]
		if _camera.is_position_behind(world_pos):
			root.visible = false
			continue

		var screen_pos: Vector2 = _camera.unproject_position(world_pos)
		if screen_pos.x < -36.0 or screen_pos.x > size.x + 36.0 or screen_pos.y < -36.0 or screen_pos.y > size.y + 36.0:
			root.visible = false
			continue
		root.visible = true
		root.position = screen_pos - Vector2(root.size.x * 0.5, root.size.y)

		var name_lbl: Label = entry["name_lbl"]
		name_lbl.text = u.get_display_text()
		if not u.stats.is_enemy and u.stats.has_skill:
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.38, 1.0))
		elif u.stats.is_enemy:
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.22, 0.22, 1.0))
		else:
			name_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))

		var hp_fill: ColorRect = entry["hp_fill"]
		var ratio: float = u.stats.hp_ratio()
		hp_fill.size.x = 46.0 * ratio

	var to_remove: Array = []
	for u_key in _entries.keys():
		if not seen.has(u_key) or not is_instance_valid(u_key):
			to_remove.append(u_key)
	for u_key in to_remove:
		var e: Dictionary = _entries[u_key]
		var r: Control = e.get("root")
		if is_instance_valid(r):
			r.queue_free()
		_entries.erase(u_key)

	if _inspected_unit != null:
		_update_tooltip()


func _create_entry(u: UnitActor) -> Dictionary:
	var root := Control.new()
	root.size = Vector2(118.0, 28.0)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var name_lbl := Label.new()
	name_lbl.position = Vector2(0.0, 0.0)
	name_lbl.size = Vector2(118.0, 18.0)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.78, 1.0) if u.stats.is_enemy else Color(0.95, 0.98, 1.0, 1.0))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 0.95))
	name_lbl.add_theme_constant_override("outline_size", 3)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(name_lbl)

	var hp_bg := ColorRect.new()
	hp_bg.position = Vector2(24.0, 19.0)
	hp_bg.size = Vector2(48.0, 6.0)
	hp_bg.color = Color(0.08, 0.09, 0.12, 0.92)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bg)

	var hp_fill := ColorRect.new()
	hp_fill.position = Vector2(25.0, 20.0)
	hp_fill.size = Vector2(46.0, 4.0)
	hp_fill.color = Color(0.92, 0.28, 0.28, 1.0) if u.stats.is_enemy else Color(0.24, 0.86, 0.44, 1.0)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_fill)

	return {"root": root, "name_lbl": name_lbl, "hp_fill": hp_fill}
