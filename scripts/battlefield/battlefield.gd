class_name Battlefield
extends Node3D

@onready var _ground: MeshInstance3D = $Ground
@onready var _lanes_root: Node3D = $Lanes
@onready var _player_base: PlayerBase = $PlayerBase
@onready var _spawn_points_root: Node3D = $EnemySpawnPoints
@onready var _player_units_root: Node3D = $PlayerUnits
@onready var _enemies_root: Node3D = $Enemies

var _enemy_base: PlayerBase
var _combat_manager: LaneCombatManager
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _deploy_zone_label: Label3D
var _bench_zone_label: Label3D
var _enemy_zone_label: Label3D
var _hex_tile_mats: Array[Dictionary] = [] # [{mat, base_a}]
var _fireflies_mat: StandardMaterial3D = null
var _props_root: Node3D = null
var _hex_fade_tween: Tween = null


func _ready() -> void:
	_rng.randomize()
	_setup_ground()
	_setup_lanes()
	_setup_player_base()
	_setup_enemy_base()
	_setup_enemy_spawns()
	_setup_background_props()

	_combat_manager = LaneCombatManager.new()
	_combat_manager.name = "LaneCombatManager"
	add_child(_combat_manager)
	_combat_manager.setup(_player_base, _enemy_base)


func get_player_base() -> PlayerBase:
	return _player_base


func get_combat_manager() -> LaneCombatManager:
	return _combat_manager


func set_combat_paused(paused: bool) -> void:
	if _combat_manager != null:
		_combat_manager.set_process(not paused)


func reset_overtime() -> void:
	if _combat_manager != null:
		_combat_manager.reset_overtime()


func get_alive_enemy_count() -> int:
	if _combat_manager == null:
		return 0
	return _combat_manager.get_alive_enemy_count()


func get_alive_player_units() -> Array[UnitActor]:
	if _combat_manager == null:
		return []
	return _combat_manager.get_alive_player_units()


func get_deployed_player_units() -> Array[UnitActor]:
	if _combat_manager == null:
		return []
	return _combat_manager.get_deployed_player_units()


func get_bench_player_units() -> Array[UnitActor]:
	var out: Array[UnitActor] = []
	for u: UnitActor in get_alive_player_units():
		if u.stats.is_benched:
			out.append(u)
	return out


func remove_player_unit(actor: UnitActor) -> void:
	if _combat_manager != null:
		_combat_manager.remove_player_unit(actor)
	if is_instance_valid(actor):
		actor.queue_free()


func get_all_alive_units() -> Array[UnitActor]:
	if _combat_manager == null:
		return []
	return _combat_manager.get_all_alive_units()


func set_global_skill_bonus(bonus: float) -> void:
	if _combat_manager != null:
		_combat_manager.set_global_skill_bonus(bonus)


func set_phase_labels(is_combat: bool, cur_deploy: int = 0, max_deploy: int = 3) -> void:
	if _deploy_zone_label != null:
		_deploy_zone_label.text = "我方陣地" if is_combat else ("我方陣地 %d/%d" % [cur_deploy, max_deploy])
		_deploy_zone_label.modulate = Color(0.75, 1.0, 0.80, 0.92)
	if _bench_zone_label != null:
		_bench_zone_label.visible = true
	if _enemy_zone_label != null:
		_enemy_zone_label.visible = true


func update_deploy_label(cur_deploy: int, max_deploy: int) -> void:
	if _deploy_zone_label != null:
		_deploy_zone_label.text = "我方陣地 %d/%d" % [cur_deploy, max_deploy]


func clear_all_enemies() -> void:
	if _combat_manager != null:
		_combat_manager.clear_all_enemies()


func spawn_enemy_at(data: EnemyData, x_pos: float, z_pos: float, hp_mult: float = 1.0, atk_mult: float = 1.0) -> UnitActor:
	var stats: UnitStatsRuntime = UnitStatsRuntime.from_enemy(data, 0, x_pos, z_pos, hp_mult, atk_mult)
	var actor := UnitActor.new()
	_enemies_root.add_child(actor)
	actor.setup(stats, data.color)
	_combat_manager.register_unit(actor)
	return actor


func return_all_units_to_base() -> void:
	if _combat_manager != null:
		_combat_manager.return_all_units_to_base()


func set_wave_firefly_color(wave_1based: int, total_waves: int = 30) -> void:
	if _fireflies_mat == null:
		return
	var t: float = clampf(float(wave_1based - 1) / maxf(1.0, float(total_waves - 1)), 0.0, 1.0)
	var col: Color
	if t < 0.30:
		col = Color(0.62, 1.0, 0.88, 0.78).lerp(Color(1.0, 0.86, 0.42, 0.82), t / 0.30)
	elif t < 0.65:
		col = Color(1.0, 0.86, 0.42, 0.82).lerp(Color(1.0, 0.50, 0.24, 0.86), (t - 0.30) / 0.35)
	else:
		col = Color(1.0, 0.50, 0.24, 0.86).lerp(Color(1.0, 0.34, 0.20, 0.92), (t - 0.65) / 0.35)
	_fireflies_mat.albedo_color = col


func _spawn_foot_dust(world_pos: Vector3) -> void:
	if _props_root == null:
		return
	var dust := CPUParticles3D.new()
	dust.position = world_pos + Vector3(0.22, 0.08, 0.0)
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.amount = 6
	dust.lifetime = 0.42
	dust.direction = Vector3(1.0, 0.45, 0.0)
	dust.spread = 38.0
	dust.initial_velocity_min = 0.85
	dust.initial_velocity_max = 1.65
	dust.gravity = Vector3(0.0, -0.5, 0.0)
	dust.scale_amount_min = 0.65
	dust.scale_amount_max = 1.25
	var sm := SphereMesh.new()
	sm.radius = 0.10
	sm.height = 0.14
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.86, 0.80, 0.68, 0.46)
	sm.material = dm
	dust.mesh = sm
	_props_root.add_child(dust)
	dust.emitting = true
	var dtw: Tween = dust.create_tween()
	dtw.tween_property(dm, "albedo_color:a", 0.0, 0.40)
	dtw.tween_callback(dust.queue_free)


func _fade_hex_tiles(mult: float, dur: float) -> void:
	if _hex_fade_tween != null and _hex_fade_tween.is_valid():
		_hex_fade_tween.kill()
	_hex_fade_tween = create_tween()
	for entry: Dictionary in _hex_tile_mats:
		var m := entry["mat"] as StandardMaterial3D
		if m != null:
			var target_a: float = float(entry["base_a"]) * mult
			_hex_fade_tween.parallel().tween_property(m, "albedo_color:a", target_a, dur)


func play_march_left_transition(duration: float = 0.75) -> void:
	# Fade hex grid edges gently down while marching so ground feels like open running terrain
	_fade_hex_tiles(0.22, 0.18)
	var units: Array[UnitActor] = get_deployed_player_units()
	for a: UnitActor in units:
		if not is_instance_valid(a) or not a.stats.is_alive():
			continue
		a.cancel_move_tween()
		a.set_moving(true)
		var orig_x: float = a.stats.deploy_x
		var orig_z: float = a.stats.deploy_z
		var start_x: float = a.position.x
		var start_z: float = a.position.z
		var march_x: float = start_x - 2.15
		a.stats.x = orig_x
		a.stats.z = orig_z
		a.stats.hex_cell = HexGrid.find_nearest_cell(Vector3(orig_x, 0.0, orig_z), 0, HexGrid.ROWS - 1)
		a.stats.cooldown_timer = 0.0
		a.stats.move_cooldown = 0.0
		a.sync_hp()
		_spawn_foot_dust(a.position)
		var tw: Tween = a.create_tween()
		a.set_move_tween(tw)
		# Phase 1: brisk march LEFT with lively hop + second dust puff
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(a):
				a.position.x = lerpf(start_x, march_x, t)
				a.position.z = lerpf(start_z, orig_z, t)
				a.position.y = absf(sin(t * PI * 3.0)) * 0.16
		, 0.0, 1.0, duration * 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(a):
				_spawn_foot_dust(a.position)
		)
		# Phase 2: settle back smoothly into formation column as next wave enters from the left
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(a):
				a.position.x = lerpf(march_x, orig_x, t)
				a.position.y = 0.0
		, 0.0, 1.0, duration * 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(a):
				a.position.y = 0.0
				a.set_moving(false)
		)
	var restore_tw: Tween = create_tween()
	restore_tw.tween_interval(duration * 0.65)
	restore_tw.tween_callback(func() -> void: _fade_hex_tiles(1.0, 0.28))


func spawn_initial_party(roster_queue: ClassRosterQueue) -> void:
	if roster_queue == null:
		return
	var formation: Array[Dictionary] = [
		{"cls": GameConstants.ClassType.WARRIOR,  "col": 5, "row": 3},
		{"cls": GameConstants.ClassType.ASSASSIN, "col": 5, "row": 1},
		{"cls": GameConstants.ClassType.ARCHER,   "col": 7, "row": 2},
		{"cls": GameConstants.ClassType.MAGE,     "col": 7, "row": 4},
		{"cls": GameConstants.ClassType.PRIEST,   "col": 8, "row": 3},
	]
	for entry: Dictionary in formation:
		var cls_type: GameConstants.ClassType = entry["cls"]
		var data: CharacterData = roster_queue.next_character(cls_type)
		if data == null:
			continue
		var col: int = int(entry["col"])
		var row: int = int(entry["row"])
		var wp: Vector3 = HexGrid.cell_to_world(col, row)
		var stats: UnitStatsRuntime = UnitStatsRuntime.from_character(data, 0, wp.x, GameConstants.SpawnTier.NORMAL, wp.z)
		stats.hex_cell = Vector2i(col, row)
		stats.deploy_x = wp.x
		stats.deploy_z = wp.z
		var cfg: ClassConfig = ClassCatalog.get_config(cls_type)
		var color: Color = cfg.primary_color if cfg != null else Color.WHITE
		var actor := UnitActor.new()
		_player_units_root.add_child(actor)
		actor.setup(stats, color)
		_combat_manager.register_unit(actor)


func find_alive_class_unit(cls_type: GameConstants.ClassType) -> UnitActor:
	if _combat_manager == null:
		return null
	for a: UnitActor in _combat_manager.get_alive_player_units():
		if a.stats.class_type == cls_type:
			return a
	return null


func cast_class_skill(cls_type: GameConstants.ClassType, orb_count: int, combo_count: int, global_skill_bonus: float = 1.0) -> String:
	var caster: UnitActor = find_alive_class_unit(cls_type)
	if caster == null:
		return ""
	return ClassSkills.cast_skill(self, caster, orb_count, combo_count, global_skill_bonus)


func spawn_or_empower_unit(data: CharacterData, tier: GameConstants.SpawnTier, orb_count: int) -> Dictionary:
	var existing: UnitActor = _combat_manager.find_alive_player_unit(data.id)
	if existing != null:
		_play_star_up_fly_fx(data, existing, orb_count, tier)
		return {"action": "empower", "actor": existing}
	var actor: UnitActor = spawn_player_unit(data, -1, tier)
	return {"action": "spawn", "actor": actor}


func _play_star_up_fly_fx(data: CharacterData, target_actor: UnitActor, orb_count: int, tier: GameConstants.SpawnTier) -> void:
	var cfg: ClassConfig = ClassCatalog.get_config(data.class_type)
	var col: Color = cfg.primary_color if cfg != null else Color(1.0, 0.88, 0.25, 1.0)
	var start_pos := Vector3(target_actor.stats.x, 1.4, 6.2)
	var end_pos: Vector3 = target_actor.global_position + Vector3(0.0, 0.65, 0.0)
	VfxFactory.spawn_helix_flight(
		self,
		start_pos,
		end_pos,
		col,
		Color(1.0, 0.88, 0.25, 1.0),
		true,
		0.42,
		func() -> void:
			if is_instance_valid(target_actor) and target_actor.stats.is_alive():
				VfxFactory.spawn_star_up_burst(self, target_actor.global_position)
				target_actor.empower_unit(orb_count, tier)
	)


func buff_class_units(class_type: GameConstants.ClassType, orb_count: int) -> int:
	if _combat_manager == null:
		return 0
	var buffed: int = 0
	for a: UnitActor in _combat_manager.get_alive_player_units():
		if a.stats.class_type == class_type:
			_play_skyfall_buff_fx(a, orb_count)
			buffed += 1
	return buffed


func _play_skyfall_buff_fx(target_actor: UnitActor, orb_count: int) -> void:
	var start_pos := Vector3(target_actor.stats.x, 1.35, 6.2)
	VfxFactory.spawn_emerald_arrow_volley(
		self,
		start_pos,
		target_actor,
		func() -> void:
			if is_instance_valid(target_actor) and target_actor.stats.is_alive():
				VfxFactory.spawn_buff_burst(self, target_actor.global_position)
				target_actor.apply_skyfall_buff(orb_count)
	)


func play_level_up_fly_fx(target_actor: UnitActor, lv_amount: int, unlock_skill: bool, on_complete: Callable = Callable()) -> void:
	if not is_instance_valid(target_actor) or not target_actor.stats.is_alive():
		if on_complete.is_valid():
			on_complete.call()
		return
	var cfg: ClassConfig = ClassCatalog.get_config(target_actor.stats.class_type)
	var col: Color = cfg.primary_color if cfg != null else Color(1.0, 0.88, 0.25, 1.0)
	var start_pos := Vector3(HexGrid.combat_center_x(), 1.4, 7.2)
	var end_pos: Vector3 = target_actor.global_position + Vector3(0.0, 0.65, 0.0)
	VfxFactory.spawn_helix_flight(
		self,
		start_pos,
		end_pos,
		col,
		Color(1.0, 0.88, 0.25, 1.0),
		true,
		0.42,
		func() -> void:
			if is_instance_valid(target_actor) and target_actor.stats.is_alive():
				target_actor.level_up_visual(lv_amount, unlock_skill)
				VfxFactory.spawn_star_up_burst(self, target_actor.global_position)
				OrbFeedback.play_level_up()
			if on_complete.is_valid():
				on_complete.call()
	)


func spawn_player_unit_to_bench(data: CharacterData, orb_count: int, spawn_level: int = 1) -> UnitActor:
	var slot_idx: int = _find_free_bench_slot()
	if slot_idx < 0:
		return null
	var cell := Vector2i(slot_idx, HexGrid.BENCH_ROW)
	var wp: Vector3 = HexGrid.bench_cell_to_world(slot_idx)
	var tier: GameConstants.SpawnTier = GameConstants.tier_from_match_count(orb_count)
	var stats: UnitStatsRuntime = UnitStatsRuntime.from_character(data, 0, wp.x, tier, wp.z)
	stats.hex_cell = cell
	stats.deploy_x = wp.x
	stats.deploy_z = wp.z
	stats.is_benched = true
	stats.has_skill = (orb_count >= 5)
	stats.set_level(spawn_level)

	var cfg: ClassConfig = ClassCatalog.get_config(data.class_type)
	var col: Color = cfg.primary_color if cfg != null else Color.WHITE
	var actor := UnitActor.new()
	_player_units_root.add_child(actor)
	actor.setup(stats, col)
	actor.setup_skill_aura()
	# Real 3D unit flies from OrbBoard onto the 3D Bench hex tile with companion helix VFX!
	var start_pos := Vector3(HexGrid.combat_center_x(), 1.4, 7.2)
	var end_pos := Vector3(wp.x, 0.0, wp.z)
	actor.play_fly_in_from(start_pos, end_pos)
	var is_skilled: bool = (orb_count >= 5)
	VfxFactory.spawn_helix_flight(
		self,
		start_pos,
		end_pos + Vector3(0.0, 0.5, 0.0),
		col,
		Color(1.0, 0.88, 0.25, 1.0) if is_skilled else col.lightened(0.35),
		is_skilled,
		0.42,
		func() -> void:
			if is_instance_valid(actor) and actor.stats.is_alive():
				if is_skilled:
					VfxFactory.spawn_star_up_burst(self, actor.global_position)
				else:
					VfxFactory.spawn_buff_burst(self, actor.global_position)
	)
	_combat_manager.register_unit(actor)
	return actor


func _find_free_bench_slot() -> int:
	var occ: Dictionary = {}
	for u: UnitActor in get_bench_player_units():
		occ[u.stats.hex_cell.x] = true
	for i: int in range(HexGrid.BENCH_COUNT):
		if not occ.has(i):
			return i
	return -1


func deploy_unit_from_bench(actor: UnitActor) -> bool:
	if not is_instance_valid(actor) or not actor.stats.is_alive() or not actor.stats.is_benched:
		return false
	var cell: Vector2i = _find_free_deploy_cell(actor.stats.class_type)
	if cell.x < 0:
		return false
	var wp: Vector3 = HexGrid.cell_to_world(cell.x, cell.y)
	actor.stats.hex_cell = cell
	actor.stats.x = wp.x
	actor.stats.z = wp.z
	actor.stats.deploy_x = wp.x
	actor.stats.deploy_z = wp.z
	actor.stats.is_benched = false
	actor.visible = true

	var cfg: ClassConfig = ClassCatalog.get_config(actor.stats.class_type)
	var col: Color = cfg.primary_color if cfg != null else Color.WHITE
	var start_pos := Vector3(HexGrid.combat_center_x(), 1.2, 6.2)
	var end_pos := Vector3(wp.x, 0.0, wp.z)
	actor.play_fly_in_from(start_pos, end_pos)
	var is_skilled: bool = actor.stats.has_skill
	VfxFactory.spawn_helix_flight(
		self,
		start_pos,
		end_pos + Vector3(0.0, 0.5, 0.0),
		col,
		Color(1.0, 0.88, 0.25, 1.0) if is_skilled else col.lightened(0.35),
		is_skilled,
		0.40,
		func() -> void:
			if is_instance_valid(actor) and actor.stats.is_alive() and not actor.stats.is_benched:
				if is_skilled:
					VfxFactory.spawn_star_up_burst(self, actor.global_position)
				else:
					VfxFactory.spawn_buff_burst(self, actor.global_position)
	)
	OrbFeedback.play_swap()
	return true


func recall_unit_to_bench(actor: UnitActor) -> bool:
	if not is_instance_valid(actor) or not actor.stats.is_alive() or actor.stats.is_benched:
		return false
	if get_bench_player_units().size() >= BenchBar.MAX_SLOTS:
		return false
	actor.stats.is_benched = true
	actor.stats.hex_cell = Vector2i(-1, -1)
	actor.visible = false
	OrbFeedback.play_pickup()
	return true


func _find_free_deploy_cell(cls_type: GameConstants.ClassType) -> Vector2i:
	var occ: Dictionary = get_occupied_player_hexes()
	var row_order: Array[int] = [3, 2, 4, 1, 5, 0, 6]
	var col_order: Array[int] = [5, 6, 7, 8]
	if cls_type in [GameConstants.ClassType.ARCHER, GameConstants.ClassType.MAGE, GameConstants.ClassType.PRIEST]:
		col_order = [7, 8, 6, 5]
	for c: int in col_order:
		for r: int in row_order:
			var cell := Vector2i(c, r)
			if not occ.has(cell):
				return cell
	return Vector2i(-1, -1)


func spawn_player_unit(data: CharacterData, _lane_idx: int = -1, tier: GameConstants.SpawnTier = GameConstants.SpawnTier.NORMAL) -> UnitActor:
	var preferred := Vector3(HexGrid.cell_to_world(HexGrid.PLAYER_COL_MIN + 1, 3).x, 0.0, _rng.randf_range(-1.6, 2.4))
	var snapped: Vector3 = snap_to_free_player_hex(preferred)
	var spawn_x: float = snapped.x
	var spawn_z: float = snapped.z
	var stats: UnitStatsRuntime = UnitStatsRuntime.from_character(data, 0, spawn_x, tier, spawn_z)
	var cfg: ClassConfig = ClassCatalog.get_config(data.class_type)
	var col: Color = cfg.primary_color if cfg != null else Color.WHITE

	var actor := UnitActor.new()
	_player_units_root.add_child(actor)
	actor.setup(stats, col)
	actor.setup_skill_aura()
	actor.play_fly_in_from(Vector3(spawn_x, 1.4, 6.2), Vector3(spawn_x, 0.0, spawn_z))
	_combat_manager.register_unit(actor)
	return actor


func spawn_enemy(data: EnemyData, _lane_idx: int = -1, hp_mult: float = 1.0, atk_mult: float = 1.0) -> UnitActor:
	var occ: Dictionary = {}
	for u: UnitActor in get_all_alive_units():
		if u.stats.is_enemy:
			occ[u.stats.hex_cell] = true
	var row_order: Array[int] = [3, 2, 4, 1, 5, 0, 6]
	row_order.shuffle()
	var spawn_cell := Vector2i(HexGrid.ENEMY_COL_MIN, row_order[0])
	var found: bool = false
	for c: int in [0, 1, 2, 3]:
		for r: int in row_order:
			var candidate := Vector2i(c, r)
			if not occ.has(candidate):
				spawn_cell = candidate
				found = true
				break
		if found:
			break
	var wp: Vector3 = HexGrid.cell_to_world(spawn_cell.x, spawn_cell.y)
	var actor: UnitActor = spawn_enemy_at(data, wp.x, wp.z, hp_mult, atk_mult)
	actor.stats.hex_cell = spawn_cell
	# Slide in smoothly from slightly further left
	actor.play_fly_in_from(Vector3(wp.x - 1.8, 0.4, wp.z), Vector3(wp.x, 0.0, wp.z))
	return actor


func _setup_ground() -> void:
	# Replaced by single unified 2D forest stage illustration (zero floor/background seam)
	_ground.visible = false


func _setup_lanes() -> void:
	for child: Node in _lanes_root.get_children():
		child.queue_free()
	_hex_tile_mats.clear()

	# Build 9x7 flat semi-transparent 2D tactical hex pads:
	# [0..3] Enemy | [4] Divider | [5..8] Player Zone (bench is now 2D BenchBar above OrbBoard)
	var hex_mesh := CylinderMesh.new()
	hex_mesh.top_radius = HexGrid.HEX_RADIUS * 0.95
	hex_mesh.bottom_radius = HexGrid.HEX_RADIUS * 0.95
	hex_mesh.height = 0.01
	hex_mesh.radial_segments = 6

	for r: int in range(HexGrid.ROWS):
		for c: int in range(HexGrid.COLS):
			var tile := MeshInstance3D.new()
			tile.name = "Hex_%d_%d" % [c, r]
			tile.mesh = hex_mesh
			tile.position = HexGrid.cell_to_world(c, r) + Vector3(0.0, 0.01, 0.0)
			var mat := StandardMaterial3D.new()
			var alt: bool = ((r + c) % 2 == 0)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			if c <= HexGrid.ENEMY_COL_MAX:
				mat.albedo_color = Color(0.32, 0.16, 0.20, 0.24) if alt else Color(0.24, 0.12, 0.16, 0.14)
			elif c == HexGrid.CENTER_COL:
				mat.albedo_color = Color(0.04, 0.08, 0.10, 0.38)
			else:
				mat.albedo_color = Color(0.56, 0.90, 0.58, 0.26) if alt else Color(0.46, 0.80, 0.48, 0.15)
			tile.material_override = mat
			_hex_tile_mats.append({"mat": mat, "base_a": mat.albedo_color.a})
			_lanes_root.add_child(tile)

	# Front horizontal row of 6 REAL 3D Bench hexagon tiles matching battlefield style!
	for i: int in range(HexGrid.BENCH_COUNT):
		var btile := MeshInstance3D.new()
		btile.name = "BenchHex_%d" % i
		btile.mesh = hex_mesh
		btile.position = HexGrid.bench_cell_to_world(i) + Vector3(0.0, 0.01, 0.0)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.albedo_color = Color(0.28, 0.56, 0.68, 0.34) if (i % 2 == 0) else Color(0.20, 0.44, 0.56, 0.24)
		btile.material_override = bmat
		_lanes_root.add_child(btile)

	# Crisp zone header labels floating slightly above row 0 & beside the 3D bench row
	var font := load("res://assets/fonts/msjhbd.ttc") as Font
	var top_z: float = HexGrid.cell_to_world(0, 0).z - 0.95
	_enemy_zone_label = _make_zone_label(font, "敵方陣地", Vector3((HexGrid.cell_to_world(HexGrid.ENEMY_COL_MIN, 0).x + HexGrid.cell_to_world(HexGrid.ENEMY_COL_MAX, 0).x) * 0.5, 0.18, top_z), Color(1.0, 0.72, 0.72, 0.92))
	_deploy_zone_label = _make_zone_label(font, "我方陣地 0/3", Vector3((HexGrid.cell_to_world(HexGrid.PLAYER_COL_MIN, 0).x + HexGrid.cell_to_world(HexGrid.PLAYER_COL_MAX, 0).x) * 0.5, 0.18, top_z), Color(0.75, 1.0, 0.78, 0.92))
	_bench_zone_label = _make_zone_label(font, "後備", Vector3(HexGrid.bench_cell_to_world(0).x - 1.15, 0.18, HexGrid.BENCH_Z), Color(0.72, 0.92, 1.0, 0.92))


func _make_zone_label(font: Font, text: String, pos: Vector3, col: Color) -> Label3D:
	var lbl := Label3D.new()
	lbl.font = font
	lbl.text = text
	lbl.font_size = 44
	lbl.pixel_size = 0.011
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.03, 0.06, 0.07, 0.95)
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos
	_lanes_root.add_child(lbl)
	return lbl


func get_occupied_player_hexes(ignore_unit: UnitActor = null) -> Dictionary:
	var occ: Dictionary = {}
	for u: UnitActor in get_alive_player_units():
		if u == ignore_unit:
			continue
		occ[u.stats.hex_cell] = true
	return occ


func find_player_unit_at_cell(cell: Vector2i, ignore_unit: UnitActor = null) -> UnitActor:
	for u: UnitActor in get_alive_player_units():
		if u == ignore_unit:
			continue
		if u.stats.hex_cell == cell:
			return u
	return null


func snap_to_free_player_hex(world_pos: Vector3, ignore_unit: UnitActor = null) -> Vector3:
	var occ: Dictionary = get_occupied_player_hexes(ignore_unit)
	var cell: Vector2i = HexGrid.find_nearest_player_area_cell(world_pos, occ)
	return HexGrid.cell_to_world(cell.x, cell.y)


func _setup_player_base() -> void:
	_player_base.position = Vector3(GameConstants.PLAYER_BASE_X, 0.0, 0.0)
	_player_base.visible = false


func _setup_enemy_base() -> void:
	_enemy_base = null


func _create_base_hp_bar(parent_node: Node3D, y_pos: float, fill_color: Color) -> MeshInstance3D:
	var bg := MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(2.3, 0.22, 0.14)
	bg.mesh = bg_box
	bg.position = Vector3(0.0, y_pos, 0.0)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.08, 0.09, 0.12, 0.92)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bg_mat
	parent_node.add_child(bg)

	var fill := MeshInstance3D.new()
	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(2.2, 0.16, 0.16)
	fill.mesh = fill_box
	fill.position = Vector3(0.0, y_pos, 0.0)
	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = fill_color
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.material_override = fill_mat
	parent_node.add_child(fill)
	return fill


func _setup_enemy_spawns() -> void:
	for child: Node in _spawn_points_root.get_children():
		child.queue_free()

	for i: int in range(GameConstants.LANE_Z.size()):
		var marker := Marker3D.new()
		marker.name = "Spawn%d" % i
		marker.position = Vector3(GameConstants.ENEMY_SPAWN_X, 0.0, GameConstants.LANE_Z[i])
		_spawn_points_root.add_child(marker)


func _setup_background_props() -> void:
	_props_root = Node3D.new()
	_props_root.name = "BackgroundProps"
	add_child(_props_root)

	# Note: the unified 2D forest stage backdrop (forest_2d_stage.png) is now attached
	# directly to BattleCamera using backdrop_mirror_scroll.gdshader for seamless horizontal scrolling.

	# Light floating fireflies (shift from cyan-mint -> dusk amber -> lava sparks as waves climb)
	var motes := CPUParticles3D.new()
	motes.name = "ForestFireflies"
	motes.position = Vector3(0.5, 2.2, -0.8)
	motes.amount = 28
	motes.lifetime = 5.5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(12.0, 2.2, 3.6)
	motes.gravity = Vector3(0.0, -0.04, 0.0)
	motes.initial_velocity_min = 0.06
	motes.initial_velocity_max = 0.16
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.045
	mote_mesh.height = 0.09
	_fireflies_mat = StandardMaterial3D.new()
	_fireflies_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fireflies_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fireflies_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_fireflies_mat.albedo_color = Color(0.62, 1.0, 0.88, 0.78)
	mote_mesh.material = _fireflies_mat
	motes.mesh = mote_mesh
	_props_root.add_child(motes)
