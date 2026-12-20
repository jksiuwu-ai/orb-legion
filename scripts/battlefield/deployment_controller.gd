class_name DeploymentController
extends Node

## Unified 3D drag-and-drop across the Player Deploy zone (cols 5..8) and
## the 6 real 3D Bench hexes in front of the battlefield (row BENCH_ROW).

signal unit_moved
signal unit_recalled
signal deploy_cap_reached(cur_count: int, max_count: int)

const PICK_RADIUS: float = 0.95
const DEPLOY_Z_MIN: float = -3.0
const DEPLOY_Z_MAX: float = 6.2

var enabled: bool = false
var strategy_only: bool = false
var combat_bench_only: bool = false
var max_deploy_count: int = 3
var board_top_ratio: float = 0.62
var blocker_controls: Array[Control] = []
var _camera: Camera3D
var _battlefield: Battlefield
var _dragged_unit: UnitActor = null
var _origin_cell: Vector2i = Vector2i.ZERO
var _active_touch_id: int = -1


func setup(p_camera: Camera3D, p_battlefield: Battlefield) -> void:
	_camera = p_camera
	_battlefield = p_battlefield


func set_enabled(p_enabled: bool) -> void:
	enabled = p_enabled
	if not enabled:
		_dragged_unit = null
		_active_touch_id = -1


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or _camera == null or _battlefield == null:
		return

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _dragged_unit == null:
			_active_touch_id = t.index
			_try_pick(t.position)
		elif not t.pressed and t.index == _active_touch_id:
			_release()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _dragged_unit != null and d.index == _active_touch_id:
			_move_dragged_to_screen_pos(d.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and _active_touch_id == -1:
			if mb.pressed and _dragged_unit == null:
				_try_pick(mb.position)
			elif not mb.pressed:
				_release()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragged_unit != null and _active_touch_id == -1:
			_move_dragged_to_screen_pos(mm.position)


func _is_screen_pos_blocked(screen_pos: Vector2) -> bool:
	var vp: Viewport = get_viewport()
	if vp != null:
		var vp_h: float = vp.get_visible_rect().size.y
		if vp_h > 1.0 and screen_pos.y > vp_h * board_top_ratio:
			return true
	for ctrl: Control in blocker_controls:
		if is_instance_valid(ctrl) and ctrl.is_visible_in_tree():
			if ctrl.get_global_rect().has_point(screen_pos):
				return true
	return false


func _try_pick(screen_pos: Vector2) -> void:
	if _is_screen_pos_blocked(screen_pos):
		return
	var hit: Vector3 = _screen_to_ground(screen_pos)
	if is_nan(hit.x):
		return
	var pick_xz := Vector2(hit.x, hit.z)
	var best: UnitActor = null
	var best_dist: float = PICK_RADIUS
	for u: UnitActor in _battlefield.get_alive_player_units():
		if combat_bench_only and not u.stats.is_benched:
			continue
		var d: float = Vector2(u.stats.x, u.stats.z).distance_to(pick_xz)
		if d < best_dist:
			best_dist = d
			best = u
	if best != null:
		if combat_bench_only:
			var cur_deployed: int = _battlefield.get_deployed_player_units().size()
			if cur_deployed >= max_deploy_count:
				deploy_cap_reached.emit(cur_deployed, max_deploy_count)
				return
		_dragged_unit = best
		_origin_cell = best.stats.hex_cell
		_dragged_unit.set_moving(true)


func _move_dragged_to_screen_pos(screen_pos: Vector2) -> void:
	if not is_instance_valid(_dragged_unit) or not _dragged_unit.stats.is_alive():
		_release()
		return
	var hit: Vector3 = _screen_to_ground(screen_pos)
	if is_nan(hit.x):
		return
	var min_x: float = minf(HexGrid.bench_cell_to_world(0).x, HexGrid.cell_to_world(HexGrid.PLAYER_COL_MIN, 0).x) - 0.5
	var max_x: float = maxf(HexGrid.bench_cell_to_world(HexGrid.BENCH_COUNT - 1).x, HexGrid.cell_to_world(HexGrid.PLAYER_COL_MAX, 0).x) + 0.5
	_dragged_unit.stats.x = clampf(hit.x, min_x, max_x)
	_dragged_unit.stats.z = clampf(hit.z, DEPLOY_Z_MIN, DEPLOY_Z_MAX)
	_dragged_unit.sync_position()


func _release() -> void:
	if is_instance_valid(_dragged_unit):
		var target_cell: Vector2i = HexGrid.find_nearest_player_or_bench_cell(
			Vector3(_dragged_unit.stats.x, 0.0, _dragged_unit.stats.z)
		)
		var occupant: UnitActor = _battlefield.find_player_unit_at_cell(target_cell, _dragged_unit)

		if combat_bench_only:
			# During combat, bench units can ONLY be dropped onto an empty player deploy cell when space is available.
			var cur_deployed_c: int = _battlefield.get_deployed_player_units().size()
			if occupant != null or HexGrid.is_bench_cell(target_cell) or cur_deployed_c >= max_deploy_count:
				_place_unit_at_cell(_dragged_unit, _origin_cell)
				if cur_deployed_c >= max_deploy_count:
					deploy_cap_reached.emit(cur_deployed_c, max_deploy_count)
			else:
				_place_unit_at_cell(_dragged_unit, target_cell)
		elif occupant != null:
			# Swap positions cleanly between any deploy/bench units (total deploy count unchanged)
			_place_unit_at_cell(occupant, _origin_cell)
			_place_unit_at_cell(_dragged_unit, target_cell)
		else:
			var moving_bench_to_deploy: bool = HexGrid.is_bench_cell(_origin_cell) and not HexGrid.is_bench_cell(target_cell)
			var cur_deployed: int = _battlefield.get_deployed_player_units().size()
			if moving_bench_to_deploy and cur_deployed >= max_deploy_count:
				_place_unit_at_cell(_dragged_unit, _origin_cell)
				deploy_cap_reached.emit(cur_deployed, max_deploy_count)
			else:
				_place_unit_at_cell(_dragged_unit, target_cell)
				if HexGrid.is_bench_cell(target_cell) and not HexGrid.is_bench_cell(_origin_cell):
					unit_recalled.emit()
		_dragged_unit.set_moving(false)
		unit_moved.emit()
	_dragged_unit = null
	_active_touch_id = -1


func _place_unit_at_cell(u: UnitActor, cell: Vector2i) -> void:
	var wp: Vector3 = HexGrid.cell_world_any(cell)
	u.stats.hex_cell = cell
	u.stats.x = wp.x
	u.stats.z = wp.z
	u.stats.deploy_x = wp.x
	u.stats.deploy_z = wp.z
	u.stats.is_benched = HexGrid.is_bench_cell(cell)
	u.visible = true
	u.sync_position()


func _screen_to_ground(screen_pos: Vector2) -> Vector3:
	var origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var dir: Vector3 = _camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return Vector3(NAN, NAN, NAN)
	var t: float = -origin.y / dir.y
	if t < 0.0:
		return Vector3(NAN, NAN, NAN)
	return origin + dir * t
