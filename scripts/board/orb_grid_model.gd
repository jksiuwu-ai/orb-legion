class_name OrbGridModel
extends RefCounted

const EMPTY_CELL: int = -1

var cols: int = GameConstants.BOARD_COLS
var rows: int = GameConstants.BOARD_ROWS
var _grid: Array = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(p_cols: int = GameConstants.BOARD_COLS, p_rows: int = GameConstants.BOARD_ROWS, seed_val: int = -1) -> void:
	cols = p_cols
	rows = p_rows
	if seed_val >= 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()
	generate_initial_board()


func generate_initial_board() -> void:
	_grid.clear()
	for r: int in range(rows):
		var row_arr: Array[int] = []
		for c: int in range(cols):
			var candidates: Array[int] = []
			for cls_idx: int in range(GameConstants.CLASS_COUNT):
				if c >= 2 and row_arr[c - 1] == cls_idx and row_arr[c - 2] == cls_idx:
					continue
				if r >= 2 and _grid[r - 1][c] == cls_idx and _grid[r - 2][c] == cls_idx:
					continue
				candidates.append(cls_idx)
			var chosen: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
			row_arr.append(chosen)
		_grid.append(row_arr)


func is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < cols and cell.y >= 0 and cell.y < rows


func get_cell(cell: Vector2i) -> int:
	if not is_valid_cell(cell):
		return EMPTY_CELL
	return _grid[cell.y][cell.x]


func set_cell(cell: Vector2i, class_type: int) -> void:
	if is_valid_cell(cell):
		_grid[cell.y][cell.x] = class_type


func set_board_state(matrix: Array) -> void:
	_grid.clear()
	for r: int in range(rows):
		var row_copy: Array[int] = []
		for c: int in range(cols):
			row_copy.append(int(matrix[r][c]))
		_grid.append(row_copy)


func can_swap(a: Vector2i, b: Vector2i) -> bool:
	if not is_valid_cell(a) or not is_valid_cell(b) or a == b:
		return false
	return absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


func swap_cells(a: Vector2i, b: Vector2i) -> bool:
	if not can_swap(a, b):
		return false
	var tmp: int = _grid[a.y][a.x]
	_grid[a.y][a.x] = _grid[b.y][b.x]
	_grid[b.y][b.x] = tmp
	return true


func find_matches() -> Array[Dictionary]:
	var matches: Array[Dictionary] = []

	# Horizontal straight runs (>= 3)
	for r: int in range(rows):
		var c: int = 0
		while c < cols:
			var cls: int = _grid[r][c]
			if cls == EMPTY_CELL:
				c += 1
				continue
			var run_end: int = c + 1
			while run_end < cols and _grid[r][run_end] == cls:
				run_end += 1
			var run_len: int = run_end - c
			if run_len >= GameConstants.MIN_MATCH_LEN:
				var cells: Array[Vector2i] = []
				for x: int in range(c, run_end):
					cells.append(Vector2i(x, r))
				matches.append(_make_match_dict(cls, cells, "horizontal"))
			c = run_end

	# Vertical straight runs (>= 3)
	for c: int in range(cols):
		var r: int = 0
		while r < rows:
			var cls: int = _grid[r][c]
			if cls == EMPTY_CELL:
				r += 1
				continue
			var run_end: int = r + 1
			while run_end < rows and _grid[run_end][c] == cls:
				run_end += 1
			var run_len: int = run_end - r
			if run_len >= GameConstants.MIN_MATCH_LEN:
				var cells: Array[Vector2i] = []
				for y: int in range(r, run_end):
					cells.append(Vector2i(c, y))
				matches.append(_make_match_dict(cls, cells, "vertical"))
			r = run_end

	return _merge_intersecting_matches(matches)


func _merge_intersecting_matches(raw_matches: Array[Dictionary]) -> Array[Dictionary]:
	# Merge same-color straight runs that share at least one cell (L, T, cross shapes -> 5+ orb skill match!)
	var n: int = raw_matches.size()
	if n <= 1:
		return raw_matches
	var visited: Array[bool] = []
	visited.resize(n)
	visited.fill(false)

	var merged: Array[Dictionary] = []
	for i: int in range(n):
		if visited[i]:
			continue
		visited[i] = true
		var cls_val: int = int(raw_matches[i]["class_type"])
		var has_h: bool = (str(raw_matches[i]["orientation"]) == "horizontal")
		var has_v: bool = (str(raw_matches[i]["orientation"]) == "vertical")
		var cell_set: Dictionary = {}
		var cells_out: Array[Vector2i] = []
		for cell: Vector2i in raw_matches[i]["cells"]:
			if not cell_set.has(cell):
				cell_set[cell] = true
				cells_out.append(cell)

		# Keep absorbing intersecting same-color runs until fixed point (handles chained L/T/cross groups).
		var changed: bool = true
		while changed:
			changed = false
			for j: int in range(n):
				if visited[j] or int(raw_matches[j]["class_type"]) != cls_val:
					continue
				var overlaps: bool = false
				for cj: Vector2i in raw_matches[j]["cells"]:
					if cell_set.has(cj):
						overlaps = true
						break
				if not overlaps:
					continue
				visited[j] = true
				changed = true
				if str(raw_matches[j]["orientation"]) == "horizontal":
					has_h = true
				elif str(raw_matches[j]["orientation"]) == "vertical":
					has_v = true
				for cj: Vector2i in raw_matches[j]["cells"]:
					if not cell_set.has(cj):
						cell_set[cj] = true
						cells_out.append(cj)

		var orient: String = "cross" if (has_h and has_v) else ("horizontal" if has_h else "vertical")
		merged.append(_make_match_dict(cls_val, cells_out, orient))
	return merged


func resolve_all_cascades() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	while true:
		var matches: Array[Dictionary] = find_matches()
		if matches.is_empty():
			break

		var cleared_lookup: Dictionary = {}
		var cleared_cells: Array[Vector2i] = []
		for match_info: Dictionary in matches:
			var group_cells: Array[Vector2i] = match_info["cells"]
			for cell: Vector2i in group_cells:
				if not cleared_lookup.has(cell):
					cleared_lookup[cell] = true
					cleared_cells.append(cell)
					_grid[cell.y][cell.x] = EMPTY_CELL

		var drops: Array[Dictionary] = []
		var spawns: Array[Dictionary] = []

		for c: int in range(cols):
			var write_row: int = rows - 1
			for read_row: int in range(rows - 1, -1, -1):
				var cls: int = _grid[read_row][c]
				if cls != EMPTY_CELL:
					if read_row != write_row:
						_grid[write_row][c] = cls
						_grid[read_row][c] = EMPTY_CELL
						drops.append({
							"from": Vector2i(c, read_row),
							"to": Vector2i(c, write_row),
							"class_type": cls,
						})
					write_row -= 1

			var missing_count: int = write_row + 1
			for target_row: int in range(write_row, -1, -1):
				var new_cls: int = _rng.randi_range(0, GameConstants.CLASS_COUNT - 1)
				_grid[target_row][c] = new_cls
				spawns.append({
					"from_row": target_row - missing_count,
					"to": Vector2i(c, target_row),
					"class_type": new_cls,
				})

		steps.append({
			"matches": matches,
			"cleared_cells": cleared_cells,
			"drops": drops,
			"spawns": spawns,
		})

	return steps


func _make_match_dict(cls: int, cells: Array[Vector2i], orientation: String) -> Dictionary:
	var count: int = cells.size()
	return {
		"class_type": cls as GameConstants.ClassType,
		"cells": cells,
		"count": count,
		"orientation": orientation,
		"tier": GameConstants.tier_from_match_count(count),
	}
