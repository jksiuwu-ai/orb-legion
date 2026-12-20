class_name HexGrid
extends RefCounted

## Pointy-top 9x7 horizontal 2D tactical hex grid helper.
## Cols 0..3 = LEFT Enemy zone
## Col 4     = Battlefield divider (no deployment)
## Cols 5..8 = RIGHT Player zone (bench is now a 2D horizontal bar above OrbBoard!)

const COLS: int = 9
const ROWS: int = 7
const ENEMY_COL_MIN: int = 0
const ENEMY_COL_MAX: int = 3
const CENTER_COL: int = 4
const PLAYER_COL_MIN: int = 5
const PLAYER_COL_MAX: int = 8
const BENCH_ROW: int = 7
const BENCH_COUNT: int = 6
const BENCH_Z: float = 5.58
const PLAYER_ROW_MIN: int = 0
const PLAYER_ROW_MAX: int = 6
const ENEMY_ROW_MIN: int = 0
const ENEMY_ROW_MAX: int = 6
const HEX_RADIUS: float = 0.68
const GAP: float = 0.05
const ORIGIN_Z: float = 1.05


static func bench_cell_to_world(slot_idx: int) -> Vector3:
	var step_x: float = sqrt(3.0) * HEX_RADIUS + GAP
	var total_w: float = float(BENCH_COUNT - 1) * step_x
	var x: float = float(slot_idx) * step_x - total_w * 0.5
	return Vector3(x, 0.0, BENCH_Z)


static func is_bench_cell(cell: Vector2i) -> bool:
	return cell.y == BENCH_ROW and cell.x >= 0 and cell.x < BENCH_COUNT


static func is_deploy_col(col: int) -> bool:
	return col >= PLAYER_COL_MIN and col <= PLAYER_COL_MAX


static func is_bench_col(_col: int) -> bool:
	return false


static func is_player_area_col(col: int) -> bool:
	return is_deploy_col(col)


static func is_combat_col(col: int) -> bool:
	return col >= ENEMY_COL_MIN and col <= PLAYER_COL_MAX


static func find_nearest_player_or_bench_cell(world_pos: Vector3) -> Vector2i:
	var best_cell := Vector2i(0, BENCH_ROW)
	var best_dist: float = INF
	# Check deploy zone (cols 5..8, rows 0..6)
	for r: int in range(PLAYER_ROW_MIN, PLAYER_ROW_MAX + 1):
		for c: int in range(PLAYER_COL_MIN, PLAYER_COL_MAX + 1):
			var wp: Vector3 = cell_to_world(c, r)
			var d: float = Vector2(world_pos.x - wp.x, world_pos.z - wp.z).length()
			if d < best_dist:
				best_dist = d
				best_cell = Vector2i(c, r)
	# Check 6 real 3D bench hexes in the front horizontal row
	for i: int in range(BENCH_COUNT):
		var bwp: Vector3 = bench_cell_to_world(i)
		var bd: float = Vector2(world_pos.x - bwp.x, world_pos.z - bwp.z).length()
		if bd < best_dist:
			best_dist = bd
			best_cell = Vector2i(i, BENCH_ROW)
	return best_cell


static func cell_world_any(cell: Vector2i) -> Vector3:
	if is_bench_cell(cell):
		return bench_cell_to_world(cell.x)
	return cell_to_world(cell.x, cell.y)


static func prep_center_x() -> float:
	return combat_center_x()


static func combat_center_x() -> float:
	return (cell_to_world(ENEMY_COL_MIN, 2).x + cell_to_world(PLAYER_COL_MAX, 3).x) * 0.5


static func cell_to_world(col: int, row: int) -> Vector3:
	var step_x: float = sqrt(3.0) * HEX_RADIUS + GAP
	var step_z: float = 1.5 * HEX_RADIUS + GAP
	var row_offset_x: float = (step_x * 0.5) if (row % 2 == 1) else 0.0
	var total_w: float = float(COLS - 1) * step_x + step_x * 0.5
	var total_h: float = float(ROWS - 1) * step_z
	var x: float = float(col) * step_x + row_offset_x - total_w * 0.5
	var z: float = float(row) * step_z - total_h * 0.5 + ORIGIN_Z
	return Vector3(x, 0.0, z)


static func is_valid_cell(col: int, row: int) -> bool:
	return col >= 0 and col < COLS and row >= 0 and row < ROWS


static func find_nearest_player_area_cell(
	world_pos: Vector3,
	occupied: Dictionary = {}
) -> Vector2i:
	return find_nearest_cell(
		world_pos,
		PLAYER_ROW_MIN,
		PLAYER_ROW_MAX,
		occupied,
		PLAYER_COL_MIN,
		PLAYER_COL_MAX
	)


static func find_nearest_cell(
	world_pos: Vector3,
	min_row: int = 0,
	max_row: int = ROWS - 1,
	occupied: Dictionary = {},
	min_col: int = 0,
	max_col: int = COLS - 1
) -> Vector2i:
	var best_cell := Vector2i(min_col, min_row)
	var best_dist: float = INF
	for r: int in range(min_row, max_row + 1):
		for c: int in range(min_col, max_col + 1):
			var cell := Vector2i(c, r)
			if occupied.has(cell):
				continue
			var wp: Vector3 = cell_to_world(c, r)
			var d: float = Vector2(world_pos.x - wp.x, world_pos.z - wp.z).length()
			if d < best_dist:
				best_dist = d
				best_cell = cell
	return best_cell


static func get_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = []
	if cell.y % 2 == 1:
		dirs = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(1, 1)]
	else:
		dirs = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 1), Vector2i(0, 1)]
	var out: Array[Vector2i] = []
	for d: Vector2i in dirs:
		var n: Vector2i = cell + d
		if is_valid_cell(n.x, n.y):
			out.append(n)
	return out


static func _offset_to_cube(cell: Vector2i) -> Vector3i:
	var q: int = cell.x - ((cell.y - (cell.y & 1)) >> 1)
	var r: int = cell.y
	return Vector3i(q, r, -q - r)


static func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var ca: Vector3i = _offset_to_cube(a)
	var cb: Vector3i = _offset_to_cube(b)
	return maxi(absi(ca.x - cb.x), maxi(absi(ca.y - cb.y), absi(ca.z - cb.z)))
