class_name OrbBoardController
extends AspectRatioContainer

signal turn_drag_started
signal timer_updated(remaining: float, total: float)
signal resolution_started
signal combo_step_triggered(combo_count: int, match_info: Dictionary)
signal turn_resolved(all_matches: Array[Dictionary], total_combos: int)

const SWAP_CORE_RADIUS_RATIO: float = 0.78
const ORB_SCENE: PackedScene = preload("res://scenes/board/orb_view.tscn")

@onready var _board_area: Control = $BoardArea
@onready var _orbs_layer: Control = $BoardArea/OrbsLayer

var _fx_layer: OrbBoardFx
var _shake_tween: Tween
var _model: OrbGridModel
var _views: Dictionary = {} # Vector2i -> OrbView
var _is_dragging: bool = false
var _is_resolving: bool = false
var _input_enabled: bool = true
var _has_swapped_this_turn: bool = false
var _timer_running: bool = false
var _drag_time_bonus: float = 0.0
var _time_remaining: float = GameConstants.DRAG_TIME_LIMIT
var _active_touch_id: int = -1
var _grabbed_cell: Vector2i = Vector2i(-1, -1)
var _grabbed_view: OrbView = null


func _ready() -> void:
	ratio = float(GameConstants.BOARD_COLS) / float(GameConstants.BOARD_ROWS)
	stretch_mode = AspectRatioContainer.STRETCH_FIT
	_model = OrbGridModel.new(GameConstants.BOARD_COLS, GameConstants.BOARD_ROWS)
	_board_area.gui_input.connect(_on_board_gui_input)
	_board_area.resized.connect(_on_board_resized)
	_fx_layer = OrbBoardFx.new()
	_fx_layer.name = "FxLayer"
	_board_area.add_child(_fx_layer)
	OrbFeedback.setup(self)
	call_deferred("_rebuild_all_views")


func get_model() -> OrbGridModel:
	return _model


func get_effective_drag_time() -> float:
	return GameConstants.DRAG_TIME_LIMIT + _drag_time_bonus


func add_drag_time_bonus(sec: float) -> void:
	_drag_time_bonus = maxf(0.0, _drag_time_bonus + sec)


func reset_drag_time_bonus() -> void:
	_drag_time_bonus = 0.0


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	modulate = Color.WHITE if enabled else Color(0.68, 0.72, 0.8, 0.9)


func _process(delta: float) -> void:
	if not _is_dragging or not _timer_running or _is_resolving:
		return
	_time_remaining = maxf(0.0, _time_remaining - delta)
	timer_updated.emit(_time_remaining, get_effective_drag_time())
	if _fx_layer != null:
		_fx_layer.set_timer_warning(_time_remaining / maxf(0.01, get_effective_drag_time()))
	if _time_remaining <= 0.0:
		_finish_drag_and_resolve()


func _rebuild_all_views() -> void:
	for child: Node in _orbs_layer.get_children():
		child.queue_free()
	_views.clear()

	var cell_sz: Vector2 = _get_cell_size()
	for r: int in range(_model.rows):
		for c: int in range(_model.cols):
			var cell := Vector2i(c, r)
			var cls := _model.get_cell(cell) as GameConstants.ClassType
			var view: OrbView = _create_orb_view(cls, cell_sz, _cell_top_left(cell, cell_sz))
			_views[cell] = view


func _on_board_resized() -> void:
	if _views.is_empty():
		return
	var cell_sz: Vector2 = _get_cell_size()
	for cell: Vector2i in _views.keys():
		var view: OrbView = _views[cell]
		if view == null:
			continue
		view.size = cell_sz
		if view != _grabbed_view and not _is_resolving:
			view.position = _cell_top_left(cell, cell_sz)


func _on_board_gui_input(event: InputEvent) -> void:
	if _is_resolving or not _input_enabled:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and not _is_dragging:
			_active_touch_id = touch.index
			_begin_drag(touch.position)
			accept_event()
		elif not touch.pressed and _is_dragging and touch.index == _active_touch_id:
			_finish_drag_and_resolve()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _is_dragging and drag.index == _active_touch_id:
			_update_drag(drag.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and _active_touch_id == -1:
			if mb.pressed and not _is_dragging:
				_begin_drag(mb.position)
				accept_event()
			elif not mb.pressed and _is_dragging:
				_finish_drag_and_resolve()
				accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_dragging and _active_touch_id == -1:
			_update_drag(mm.position)
			accept_event()


func _begin_drag(local_pos: Vector2) -> void:
	var cell: Vector2i = _pos_to_cell(local_pos)
	if not _model.is_valid_cell(cell) or not _views.has(cell):
		_active_touch_id = -1
		return

	_is_dragging = true
	_has_swapped_this_turn = false
	_timer_running = false
	_time_remaining = GameConstants.DRAG_TIME_LIMIT
	_grabbed_cell = cell
	_grabbed_view = _views[cell]
	_grabbed_view.z_index = 20
	_grabbed_view.scale = Vector2(1.14, 1.14)
	_grabbed_view.set_highlighted(true)
	_position_grabbed_view(local_pos)
	OrbFeedback.play_pickup()
	if _fx_layer != null:
		var cls := _model.get_cell(cell) as GameConstants.ClassType
		var cfg: ClassConfig = ClassCatalog.get_config(cls)
		var col: Color = cfg.primary_color if cfg != null else Color(1.0, 0.88, 0.36, 1.0)
		_fx_layer.begin_trail(_clamp_to_board(local_pos), col)


func _update_drag(local_pos: Vector2) -> void:
	if _grabbed_view == null:
		return
	var clamped: Vector2 = _clamp_to_board(local_pos)
	_position_grabbed_view(clamped)
	if _fx_layer != null:
		_fx_layer.add_trail_point(clamped)

	var raw_target: Vector2i = _pos_to_cell(clamped)
	if raw_target == _grabbed_cell or not _model.is_valid_cell(raw_target):
		return

	var delta_cell: Vector2i = raw_target - _grabbed_cell
	var step_target := _grabbed_cell + Vector2i(signi(delta_cell.x), signi(delta_cell.y))
	if not _model.can_swap(_grabbed_cell, step_target):
		return

	# Circular core threshold prevents accidental orthogonal swaps during diagonal drags
	var cell_sz: Vector2 = _get_cell_size()
	var target_center: Vector2 = (Vector2(step_target) + Vector2(0.5, 0.5)) * cell_sz
	var half_min: float = maxf(1.0, minf(cell_sz.x, cell_sz.y) * 0.5)
	var dist_ratio: float = clamped.distance_to(target_center) / half_min
	var is_fast_overshoot: bool = absi(delta_cell.x) > 1 or absi(delta_cell.y) > 1
	if not is_fast_overshoot and dist_ratio > SWAP_CORE_RADIUS_RATIO:
		return

	_perform_visual_swap(step_target)


func _perform_visual_swap(target_cell: Vector2i) -> void:
	var old_cell: Vector2i = _grabbed_cell
	if not _model.swap_cells(old_cell, target_cell):
		return
	# Trigger instant swap SFX first before tween/FX setup
	OrbFeedback.play_swap()

	var displaced_view: OrbView = _views[target_cell]
	_views[old_cell] = displaced_view
	_views[target_cell] = _grabbed_view
	_grabbed_cell = target_cell

	if displaced_view != null:
		displaced_view.pivot_offset = displaced_view.size * 0.5
		displaced_view.scale = Vector2(1.16, 0.86)
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(displaced_view, "position", _cell_top_left(old_cell, _get_cell_size()), 0.095).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(displaced_view, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Ultra-subtle tactile shake on every orb swap
	_play_board_micro_shake(1.8)

	if _fx_layer != null:
		var cls := _model.get_cell(target_cell) as GameConstants.ClassType
		var cfg: ClassConfig = ClassCatalog.get_config(cls)
		var col: Color = cfg.primary_color if cfg != null else Color(1.0, 0.88, 0.36, 1.0)
		var csz: Vector2 = _get_cell_size()
		_fx_layer.spawn_swap_burst((Vector2(target_cell) + Vector2(0.5, 0.5)) * csz, col)

	if not _has_swapped_this_turn:
		_has_swapped_this_turn = true
		_timer_running = true
		_time_remaining = get_effective_drag_time()
		turn_drag_started.emit()
		timer_updated.emit(_time_remaining, get_effective_drag_time())


func _finish_drag_and_resolve() -> void:
	if not _is_dragging:
		return
	_is_dragging = false
	_timer_running = false
	_active_touch_id = -1

	if _grabbed_view != null:
		_grabbed_view.z_index = 0
		_grabbed_view.scale = Vector2.ONE
		_grabbed_view.set_highlighted(false)
		_grabbed_view.position = _cell_top_left(_grabbed_cell, _get_cell_size())
	_grabbed_view = null
	_grabbed_cell = Vector2i(-1, -1)
	if _fx_layer != null:
		_fx_layer.end_trail()
		_fx_layer.clear_timer_warning()

	if not _has_swapped_this_turn:
		return

	_resolve_cascades_async()


func _resolve_cascades_async() -> void:
	_is_resolving = true
	resolution_started.emit()

	var steps: Array[Dictionary] = _model.resolve_all_cascades()
	var total_combos: int = 0
	var all_matches: Array[Dictionary] = []
	var cell_sz: Vector2 = _get_cell_size()

	for step_idx: int in range(steps.size()):
		var step: Dictionary = steps[step_idx]
		var is_skyfall: bool = step_idx > 0
		cell_sz = _get_cell_size()
		var cleared_colors: Dictionary = {}
		var step_matches: Array = step["matches"]
		for match_info: Dictionary in step_matches:
			match_info["is_skyfall"] = is_skyfall
			total_combos += 1
			all_matches.append(match_info)
			var mc_cfg: ClassConfig = ClassCatalog.get_config(int(match_info["class_type"]) as GameConstants.ClassType)
			var mc_col: Color = mc_cfg.primary_color if mc_cfg != null else Color(1.0, 0.9, 0.4, 1.0)
			for mc_cell: Vector2i in match_info["cells"]:
				cleared_colors[mc_cell] = mc_col
			_highlight_cells(match_info["cells"], true)
			OrbFeedback.play_combo(total_combos)
			_play_board_micro_shake(minf(7.0, 2.8 + float(total_combos - 1) * 0.85))
			combo_step_triggered.emit(total_combos, match_info)
			await get_tree().create_timer(0.18).timeout

		# Pop and remove cleared orbs
		var cleared_cells: Array = step["cleared_cells"]
		var pop_tween: Tween = create_tween().set_parallel(true)
		var to_free: Array[OrbView] = []
		for cell: Vector2i in cleared_cells:
			if _views.has(cell):
				var v: OrbView = _views[cell]
				_views.erase(cell)
				to_free.append(v)
				if _fx_layer != null:
					var m_col: Color = cleared_colors.get(cell, Color(1.0, 0.9, 0.4, 1.0))
					_fx_layer.spawn_match_burst((Vector2(cell) + Vector2(0.5, 0.5)) * cell_sz, m_col, maxi(1, total_combos))
				pop_tween.tween_property(v, "scale", Vector2(0.15, 0.15), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				pop_tween.tween_property(v, "modulate:a", 0.0, 0.15)
		if not to_free.is_empty():
			_play_board_micro_shake(minf(8.0, 3.0 + float(total_combos) * 1.1))
			await pop_tween.finished
			for v: OrbView in to_free:
				v.queue_free()

		# Gravity drops + skyfall refills
		var old_views: Dictionary = _views.duplicate()
		var dropped_sources: Dictionary = {}
		for drop: Dictionary in step["drops"]:
			dropped_sources[drop["from"]] = true

		var next_views: Dictionary = {}
		for cell_key: Vector2i in old_views.keys():
			if not dropped_sources.has(cell_key):
				next_views[cell_key] = old_views[cell_key]

		var fall_tween: Tween = create_tween().set_parallel(true)
		var has_falls: bool = false

		for drop: Dictionary in step["drops"]:
			var from_cell: Vector2i = drop["from"]
			var to_cell: Vector2i = drop["to"]
			var moving_view: OrbView = old_views.get(from_cell)
			if moving_view != null:
				next_views[to_cell] = moving_view
				fall_tween.tween_property(moving_view, "position", _cell_top_left(to_cell, cell_sz), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				has_falls = true

		for spawn: Dictionary in step["spawns"]:
			var to_cell: Vector2i = spawn["to"]
			var from_row: int = spawn["from_row"]
			var cls := int(spawn["class_type"]) as GameConstants.ClassType
			var start_pos := Vector2(to_cell.x * cell_sz.x, from_row * cell_sz.y)
			var spawned_view: OrbView = _create_orb_view(cls, cell_sz, start_pos)
			next_views[to_cell] = spawned_view
			fall_tween.tween_property(spawned_view, "position", _cell_top_left(to_cell, cell_sz), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			has_falls = true

		_views = next_views
		if has_falls:
			await fall_tween.finished
		await get_tree().create_timer(0.08).timeout

	_is_resolving = false
	turn_resolved.emit(all_matches, total_combos)


func _highlight_cells(cells: Array, highlighted: bool) -> void:
	for cell: Vector2i in cells:
		var v: OrbView = _views.get(cell)
		if v != null:
			v.set_highlighted(highlighted)
			var tw: Tween = create_tween()
			tw.tween_property(v, "scale", Vector2(1.12, 1.12), 0.08)
			tw.tween_property(v, "scale", Vector2.ONE, 0.08)


func _create_orb_view(cls: GameConstants.ClassType, cell_sz: Vector2, pos: Vector2) -> OrbView:
	var view := ORB_SCENE.instantiate() as OrbView
	_orbs_layer.add_child(view)
	view.size = cell_sz
	view.position = pos
	view.setup(cls)
	return view


func _position_grabbed_view(local_pos: Vector2) -> void:
	var cell_sz: Vector2 = _get_cell_size()
	_grabbed_view.position = local_pos - cell_sz * 0.5


func _get_cell_size() -> Vector2:
	return Vector2(
		maxf(1.0, _board_area.size.x / float(GameConstants.BOARD_COLS)),
		maxf(1.0, _board_area.size.y / float(GameConstants.BOARD_ROWS))
	)


func _cell_top_left(cell: Vector2i, cell_sz: Vector2) -> Vector2:
	return Vector2(cell.x * cell_sz.x, cell.y * cell_sz.y)


func _clamp_to_board(local_pos: Vector2) -> Vector2:
	return Vector2(
		clampf(local_pos.x, 0.0, maxf(1.0, _board_area.size.x - 0.5)),
		clampf(local_pos.y, 0.0, maxf(1.0, _board_area.size.y - 0.5))
	)


func _pos_to_cell(local_pos: Vector2) -> Vector2i:
	var clamped: Vector2 = _clamp_to_board(local_pos)
	var cell_sz: Vector2 = _get_cell_size()
	return Vector2i(
		clampi(int(clamped.x / cell_sz.x), 0, GameConstants.BOARD_COLS - 1),
		clampi(int(clamped.y / cell_sz.y), 0, GameConstants.BOARD_ROWS - 1)
	)


func _play_board_micro_shake(strength: float) -> void:
	if _orbs_layer == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_orbs_layer.position = Vector2.ZERO
	if _fx_layer != null:
		_fx_layer.position = Vector2.ZERO
	var off1 := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
	var off2 := Vector2(randf_range(-strength * 0.6, strength * 0.6), randf_range(-strength * 0.6, strength * 0.6))
	_shake_tween = create_tween()
	_shake_tween.tween_property(_orbs_layer, "position", off1, 0.035)
	if _fx_layer != null:
		_shake_tween.parallel().tween_property(_fx_layer, "position", off1, 0.035)
	_shake_tween.tween_property(_orbs_layer, "position", off2, 0.035)
	if _fx_layer != null:
		_shake_tween.parallel().tween_property(_fx_layer, "position", off2, 0.035)
	_shake_tween.tween_property(_orbs_layer, "position", Vector2.ZERO, 0.04)
	if _fx_layer != null:
		_shake_tween.parallel().tween_property(_fx_layer, "position", Vector2.ZERO, 0.04)
