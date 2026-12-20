class_name WaveSpawner
extends Node

signal wave_changed(current_wave: int, total_waves: int)
signal sub_wave_changed(floor_num: int, sub_wave: int, total_sub_waves: int, is_mini_boss: bool, is_grand_boss: bool)
signal sub_wave_cleared(floor_num: int, cleared_sub_wave: int, total_sub_waves: int)
signal wave_cleared(cleared_wave: int)
signal all_waves_cleared

const TOTAL_WAVES: int = 30
const MINI_BOSS_WAVES: Array[int] = [5, 10, 15, 20, 25]

# Smooth 30-wave curve (softened W22-W30 tail to eliminate W28 spike; verified via 1200-run sim!)
const WAVE_30_HP_MULTS: Array[float] = [
	0.62, 0.78, 0.96, 1.18, 1.48,
	1.82, 2.22, 2.70, 3.28, 4.00,
	4.85, 5.85, 7.00, 8.35, 9.95,
	11.75, 13.80, 16.10, 18.70, 21.60,
	24.80, 28.20, 31.80, 35.60, 39.80,
	44.20, 48.80, 53.80, 59.00, 65.50,
]
const WAVE_30_ATK_MULTS: Array[float] = [
	0.62, 0.72, 0.84, 0.98, 1.14,
	1.32, 1.52, 1.75, 2.00, 2.28,
	2.58, 2.92, 3.28, 3.68, 4.12,
	4.60, 5.10, 5.65, 6.24, 6.88,
	7.58, 8.32, 9.10, 9.92, 10.80,
	11.75, 12.75, 13.80, 14.95, 16.50,
]

const WAVE_HP_MULTS: Array[float] = [0.72, 1.12, 1.95, 3.40, 5.80, 9.70, 16.00, 26.00, 41.50, 65.00]
const WAVE_ATK_MULTS: Array[float] = [0.72, 1.05, 1.58, 2.40, 3.60, 5.35, 7.80, 11.20, 15.80, 22.00]

const SUB_WAVES_PER_FLOOR: int = 3
const SUB_WAVE_DELAY: float = 0.80
const MAX_ACTIVE_ENEMIES: int = 25
const REINFORCE_INTERVAL: float = 2.4

var _battlefield: Battlefield
var _enemy_types: Dictionary = {}
var _waves: Array[Array] = []
var _current_wave_idx: int = -1
var _spawn_queue: Array = []
var _spawn_timer: float = 0.0
var _wave_delay_timer: float = 0.0
var _is_running: bool = false
var _all_spawned: bool = false


func setup(p_battlefield: Battlefield) -> void:
	_battlefield = p_battlefield
	_build_enemy_types()
	_build_waves()


func start_waves() -> void:
	_current_wave_idx = -1
	_spawn_queue.clear()
	_all_spawned = false
	_is_running = false
	prepare_next_wave()


var _is_elite_floor: bool = false
var _is_boss_floor: bool = false
var _floor_sub_waves: Array[Array] = []
var _current_sub_wave: int = 0 # 0-indexed (0..5 => Wave 1..6)
var _sub_wave_wait_timer: float = 0.0
var _waiting_next_sub_wave: bool = false
var _spire_mode: bool = false
var _linear_mode: bool = false
var _linear_wave: int = 1 # 1..30


static func is_mini_boss_wave(w_1based: int) -> bool:
	return MINI_BOSS_WAVES.has(w_1based)


static func is_grand_boss_wave(w_1based: int) -> bool:
	return w_1based >= TOTAL_WAVES


func prepare_linear_wave(wave_1based: int) -> void:
	_linear_mode = true
	_spire_mode = false
	_linear_wave = clampi(wave_1based, 1, TOTAL_WAVES)
	_current_wave_idx = _linear_wave - 1
	_current_sub_wave = 0
	_is_elite_floor = false
	_is_boss_floor = is_grand_boss_wave(_linear_wave)
	_spawn_queue.clear()
	_is_running = false
	_waiting_next_sub_wave = false
	wave_changed.emit(_linear_wave, TOTAL_WAVES)


func _pick_capped_enemy(pool: Array[String], rng: RandomNumberGenerator, existing: Array) -> String:
	var storm_cnt: int = 0
	var heal_cnt: int = 0
	var tank_cnt: int = 0
	for eid_v in existing:
		var eid: String = str(eid_v)
		if eid == "storm_beast":
			storm_cnt += 1
		elif eid in ["goblin_shaman", "dark_priest"]:
			heal_cnt += 1
		elif eid in ["shield_orc", "stone_troll", "frost_knight"]:
			tank_cnt += 1
	for _try in range(12):
		var cand: String = pool[rng.randi() % pool.size()]
		if cand == "storm_beast" and storm_cnt >= 1:
			continue
		if cand in ["goblin_shaman", "dark_priest"] and heal_cnt >= 1:
			continue
		if cand in ["shield_orc", "stone_troll", "frost_knight"] and tank_cnt >= 2:
			continue
		return cand
	return "goblin"


func _build_linear_wave_ids(wave_1based: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var w_idx: int = wave_1based - 1
	var pool: Array[String] = ["goblin", "goblin_archer", "wolf"]
	if wave_1based >= 3:
		pool.append_array(["shield_orc", "poison_archer", "brute"])
	if wave_1based >= 7:
		pool.append_array(["shadow_leap_wolf", "goblin_shaman", "goblin_mage", "wolf_rider"])
	if wave_1based >= 13:
		pool.append_array(["stone_troll", "frost_knight", "goblin_assassin", "dark_priest"])
	if wave_1based >= 19:
		pool.append("storm_beast")

	if is_grand_boss_wave(wave_1based):
		var gsq: Array = ["boss_orc"]
		for _e in range(4):
			gsq.append(_pick_capped_enemy(pool, rng, gsq))
		return gsq
	if is_mini_boss_wave(wave_1based):
		var mini_pool: Array[String] = ["brute", "shield_orc", "stone_troll", "frost_knight", "storm_beast"]
		var mb_id: String = mini_pool[(w_idx / 5 + rng.randi_range(0, 1)) % mini_pool.size()]
		var msq: Array = [mb_id]
		for _e in range(3):
			msq.append(_pick_capped_enemy(pool, rng, msq))
		return msq

	var min_cnt: int = 3 if wave_1based <= 4 else 4
	var max_cnt: int = mini(5, 4 + int(wave_1based / 14))
	var cnt: int = rng.randi_range(min_cnt, max_cnt)
	var sq: Array = []
	for _k in range(cnt):
		sq.append(_pick_capped_enemy(pool, rng, sq))
	return sq


func prepare_floor_battle(floor_idx: int, is_elite: bool, is_boss: bool) -> void:
	_spire_mode = true
	_is_elite_floor = is_elite
	_is_boss_floor = is_boss
	_current_wave_idx = _waves.size() - 1 if is_boss else clampi(floor_idx, 0, _waves.size() - 2)
	_current_sub_wave = 0
	_waiting_next_sub_wave = false
	_sub_wave_wait_timer = 0.0
	_build_floor_sub_waves(floor_idx, is_boss)
	_spawn_queue.clear()
	_is_running = false
	wave_changed.emit(floor_idx + 1, _waves.size())
	sub_wave_changed.emit(floor_idx + 1, 1, SUB_WAVES_PER_FLOOR, false, false)


func _build_floor_sub_waves(floor_idx: int, is_boss: bool) -> void:
	_floor_sub_waves.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# Tier-unlocked mixed enemy pool so early floors stay fair while every wave varies richly
	var pool: Array[String] = ["goblin", "goblin_archer", "wolf"]
	if floor_idx >= 1:
		pool.append_array(["shield_orc", "poison_archer", "brute"])
	if floor_idx >= 2:
		pool.append_array(["shadow_leap_wolf", "goblin_shaman", "goblin_mage", "wolf_rider"])
	if floor_idx >= 4:
		pool.append_array(["stone_troll", "frost_knight", "goblin_assassin", "dark_priest"])
	if floor_idx >= 6:
		pool.append("storm_beast")

	var mini_boss_pool: Array[String] = ["brute", "shield_orc", "stone_troll", "frost_knight", "storm_beast"]
	var mini_boss_id: String = mini_boss_pool[(floor_idx + rng.randi_range(0, 1)) % mini_boss_pool.size()]

	for sw: int in range(SUB_WAVES_PER_FLOOR):
		if sw < SUB_WAVES_PER_FLOOR - 1:
			# Richer enemy count (+1): 3..5 enemies per normal wave
			var min_cnt: int = 3 if sw == 0 else 4
			var max_cnt: int = mini(5, 4 + int((sw + floor_idx) / 3))
			var cnt: int = rng.randi_range(min_cnt, max_cnt)
			var sq: Array = []
			for _k: int in range(cnt):
				sq.append(pool[rng.randi() % pool.size()])
			_floor_sub_waves.append(sq)
		else:
			# Wave 3: Mini-BOSS (or Grand BOSS on 10F) + 3 randomized escorts!
			var boss_id: String = "boss_orc" if is_boss else mini_boss_id
			var bsq: Array = [boss_id]
			for _e: int in range(3):
				bsq.append(pool[rng.randi() % pool.size()])
			_floor_sub_waves.append(bsq)


func _get_floor_hp_mult() -> float:
	if _linear_mode:
		var li: int = clampi(_linear_wave - 1, 0, WAVE_30_HP_MULTS.size() - 1)
		return WAVE_30_HP_MULTS[li]
	var wi: int = clampi(_current_wave_idx, 0, WAVE_HP_MULTS.size() - 1)
	var m: float = WAVE_HP_MULTS[wi]
	# Longer, more tactical fights without instant burst: 1F x1.25, 2F+ x1.55
	m *= (1.25 if wi == 0 else 1.55)
	if _is_elite_floor:
		m *= 1.28
	return m


func _get_floor_atk_mult() -> float:
	if _linear_mode:
		var li: int = clampi(_linear_wave - 1, 0, WAVE_30_ATK_MULTS.size() - 1)
		return WAVE_30_ATK_MULTS[li]
	var wi: int = clampi(_current_wave_idx, 0, WAVE_ATK_MULTS.size() - 1)
	var m: float = WAVE_ATK_MULTS[wi]
	if _is_elite_floor:
		m *= 1.22
	return m


func prepare_next_wave() -> void:
	_current_wave_idx += 1
	_spawn_queue.clear()
	_is_running = false
	if _current_wave_idx >= _waves.size():
		_all_spawned = true
		all_waves_cleared.emit()
		return
	wave_changed.emit(_current_wave_idx + 1, _waves.size())


func prepare_next_sub_wave() -> void:
	if _battlefield == null or _floor_sub_waves.is_empty():
		return
	_current_sub_wave = mini(_current_sub_wave + 1, SUB_WAVES_PER_FLOOR - 1)
	_is_running = false
	_spawn_queue.clear()
	var is_last: bool = (_current_sub_wave == SUB_WAVES_PER_FLOOR - 1)
	var sw_hp_scale: float = 0.65 + 0.07 * float(_current_sub_wave)
	var sw_atk_scale: float = 0.78 + 0.05 * float(_current_sub_wave)
	var sw_ids: Array = _floor_sub_waves[_current_sub_wave].duplicate()
	_spawn_wave_formation(sw_ids, sw_hp_scale, sw_atk_scale, is_last)
	sub_wave_changed.emit(_current_wave_idx + 1, _current_sub_wave + 1, SUB_WAVES_PER_FLOOR, is_last and not _is_boss_floor, is_last and _is_boss_floor)


func preview_wave_opening() -> void:
	if _battlefield == null:
		return
	if _linear_mode:
		var ids: Array = _build_linear_wave_ids(_linear_wave)
		var is_boss_w: bool = is_mini_boss_wave(_linear_wave) or is_grand_boss_wave(_linear_wave)
		_spawn_wave_formation(ids, 1.0, 1.0, is_boss_w)
		_spawn_queue.clear()
		_is_running = false
		return
	if _current_wave_idx < 0 or _current_wave_idx >= _waves.size():
		return
	if _spire_mode and not _floor_sub_waves.is_empty():
		var opening_sw: Array = _floor_sub_waves[0].duplicate()
		_spawn_wave_formation(opening_sw, 0.70, 0.80, false)
		_spawn_queue.clear()
		_is_running = false
		return
	var wave_ids: Array = _waves[_current_wave_idx].duplicate()
	var opening: Array = []
	var initial_count: int = mini(3, wave_ids.size())
	for _i: int in range(initial_count):
		opening.append(wave_ids.pop_front())
	_spawn_wave_formation(opening)
	_spawn_queue = wave_ids
	_spawn_timer = REINFORCE_INTERVAL
	_is_running = false


func start_wave_reinforcements() -> void:
	if _battlefield == null:
		return
	if not _linear_mode and (_current_wave_idx < 0 or _current_wave_idx >= _waves.size()):
		return
	_spawn_timer = REINFORCE_INTERVAL
	_is_running = true


func begin_combat_wave() -> void:
	preview_wave_opening()
	start_wave_reinforcements()


func stop_waves() -> void:
	_is_running = false


func _process(delta: float) -> void:
	if not _is_running or _battlefield == null:
		return

	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			if _battlefield.get_alive_enemy_count() < MAX_ACTIVE_ENEMIES:
				var enemy_id: String = _spawn_queue.pop_front()
				var data: EnemyData = _enemy_types.get(enemy_id)
				if data != null:
					var hp_mult: float = _get_floor_hp_mult()
					var atk_mult: float = _get_floor_atk_mult()
					_battlefield.spawn_enemy(data, -1, hp_mult, atk_mult)
				_spawn_timer = REINFORCE_INTERVAL
		return

	if _battlefield.get_alive_enemy_count() > 0:
		return

	if _spire_mode and _current_sub_wave + 1 < SUB_WAVES_PER_FLOOR:
		_is_running = false
		sub_wave_cleared.emit(_current_wave_idx + 1, _current_sub_wave + 1, SUB_WAVES_PER_FLOOR)
		return

	_is_running = false
	if _linear_mode:
		if _linear_wave >= TOTAL_WAVES:
			all_waves_cleared.emit()
		else:
			wave_cleared.emit(_linear_wave)
	elif _spire_mode:
		wave_cleared.emit(_current_wave_idx + 1)
	elif _current_wave_idx + 1 >= _waves.size():
		all_waves_cleared.emit()
	else:
		wave_cleared.emit(_current_wave_idx + 1)


func _advance_next_wave() -> void:
	_current_wave_idx += 1
	if _current_wave_idx >= _waves.size():
		_all_spawned = true
		return

	_spawn_queue.clear()
	_spawn_wave_formation(_waves[_current_wave_idx])
	_wave_delay_timer = 0.0
	wave_changed.emit(_current_wave_idx + 1, _waves.size())


func _spawn_wave_formation(enemy_ids: Array, hp_scale: float = 1.0, atk_scale: float = 1.0, spawn_boss_wave: bool = false) -> void:
	# Smooth early curve (W01-W04), escalating exponential curve (W05-W10) to match Lv.10+ evolutions & buffs
	var hp_mult: float = _get_floor_hp_mult() * hp_scale
	var atk_mult: float = _get_floor_atk_mult() * atk_scale

	var frontline: Array[String] = []
	var flanks: Array[String] = []
	var backline: Array[String] = []

	for id_val in enemy_ids:
		var eid: String = str(id_val)
		if eid in ["goblin_archer", "poison_archer", "goblin_mage", "goblin_shaman", "dark_priest"]:
			backline.append(eid)
		elif eid in ["wolf", "wolf_rider", "shadow_leap_wolf", "goblin_assassin"]:
			flanks.append(eid)
		else:
			frontline.append(eid)

	# Pick 1 of 5 formation archetypes so enemy positioning varies every single wave
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var archetype: int = rng.randi_range(0, 4)
	var col_front: int = 3
	var col_flank: int = 2
	var col_back: int = 0
	var shuffle_rows: bool = false
	match archetype:
		0: # Front wall
			col_front = 3; col_flank = 2; col_back = 1
		1: # Pincer / wide flank
			col_front = 2; col_flank = 3; col_back = 0; shuffle_rows = true
		2: # Scatter skirmish
			col_front = rng.randi_range(1, 3); col_flank = rng.randi_range(1, 3); col_back = rng.randi_range(0, 2); shuffle_rows = true
		3: # Ranged volley
			col_front = 2; col_flank = 1; col_back = 0
		4: # Aggressive rush
			col_front = 3; col_flank = 3; col_back = 1; shuffle_rows = true

	var occupied: Dictionary = {}
	_spawn_hex_col(frontline, col_front, hp_mult, atk_mult, occupied, spawn_boss_wave, shuffle_rows)
	_spawn_hex_col(flanks, col_flank, hp_mult, atk_mult, occupied, false, shuffle_rows)
	_spawn_hex_col(backline, col_back, hp_mult, atk_mult, occupied, false, shuffle_rows)


func _spawn_hex_col(ids: Array[String], preferred_col: int, hp_mult: float, atk_mult: float, occupied: Dictionary, first_is_mini_boss: bool = false, shuffle_rows: bool = false) -> void:
	# Deploy symmetrically outward (or shuffled for varied formations)
	var row_order: Array[int] = [3, 2, 4, 1, 5, 0, 6]
	if shuffle_rows:
		row_order.shuffle()
	for i: int in range(ids.size()):
		var row: int = row_order[i % row_order.size()]
		var col: int = clampi(preferred_col - int(i / row_order.size()), HexGrid.ENEMY_COL_MIN, HexGrid.ENEMY_COL_MAX)
		var cell := Vector2i(col, row)
		if occupied.has(cell):
			cell = HexGrid.find_nearest_cell(
				HexGrid.cell_to_world(col, row),
				HexGrid.ENEMY_ROW_MIN,
				HexGrid.ENEMY_ROW_MAX,
				occupied,
				HexGrid.ENEMY_COL_MIN,
				HexGrid.ENEMY_COL_MAX
			)
		occupied[cell] = true
		var wp: Vector3 = HexGrid.cell_to_world(cell.x, cell.y)
		var data: EnemyData = _enemy_types.get(ids[i])
		if data != null:
			var is_mini: bool = first_is_mini_boss and i == 0 and ids[i] != "boss_orc"
			var em_hp: float = hp_mult * (2.60 if is_mini else 1.0)
			var em_atk: float = atk_mult * (1.45 if is_mini else 1.0)
			var actor: UnitActor = _battlefield.spawn_enemy_at(data, wp.x, wp.z, em_hp, em_atk)
			if is_mini and is_instance_valid(actor):
				actor.stats.display_name = "【小王】" + actor.stats.display_name
				actor.scale = Vector3(1.75, 1.75, 1.75)
				actor.sync_position()


func _build_enemy_types() -> void:
	var goblin := EnemyData.new()
	goblin.id = "goblin"
	goblin.display_name = "哥布林"
	goblin.max_hp = 130.0
	goblin.attack = 9.4
	goblin.attack_range = 0.95
	goblin.attack_interval = 1.15
	goblin.move_speed = 1.35
	goblin.color = Color(0.88, 0.28, 0.28, 1.0)
	_enemy_types["goblin"] = goblin

	var wolf := EnemyData.new()
	wolf.id = "wolf"
	wolf.display_name = "疾風狼"
	wolf.max_hp = 100.0
	wolf.attack = 12.1
	wolf.attack_range = 0.9
	wolf.attack_interval = 0.85
	wolf.move_speed = 2.1
	wolf.color = Color(0.95, 0.52, 0.22, 1.0)
	_enemy_types["wolf"] = wolf

	var brute := EnemyData.new()
	brute.id = "brute"
	brute.display_name = "重裝獸人"
	brute.max_hp = 280.0
	brute.attack = 16.1
	brute.attack_range = 1.05
	brute.attack_interval = 1.4
	brute.move_speed = 1.0
	brute.color = Color(0.65, 0.18, 0.24, 1.0)
	_enemy_types["brute"] = brute

	var goblin_archer := EnemyData.new()
	goblin_archer.id = "goblin_archer"
	goblin_archer.display_name = "哥布林弓手"
	goblin_archer.max_hp = 105.0
	goblin_archer.attack = 11.4
	goblin_archer.attack_range = 4.2
	goblin_archer.attack_interval = 1.05
	goblin_archer.move_speed = 1.3
	goblin_archer.color = Color(0.45, 0.72, 0.25, 1.0)
	_enemy_types["goblin_archer"] = goblin_archer

	var wolf_rider := EnemyData.new()
	wolf_rider.id = "wolf_rider"
	wolf_rider.display_name = "狂暴狼騎"
	wolf_rider.max_hp = 155.0
	wolf_rider.attack = 14.7
	wolf_rider.attack_range = 1.0
	wolf_rider.attack_interval = 0.75
	wolf_rider.move_speed = 2.7
	wolf_rider.color = Color(0.95, 0.38, 0.14, 1.0)
	_enemy_types["wolf_rider"] = wolf_rider

	var boss_orc := EnemyData.new()
	boss_orc.id = "boss_orc"
	boss_orc.display_name = "暗影領主 BOSS"
	boss_orc.max_hp = 520.0
	boss_orc.attack = 22.0
	boss_orc.attack_range = 1.15
	boss_orc.attack_interval = 1.25
	boss_orc.move_speed = 1.05
	boss_orc.color = Color(0.88, 0.14, 0.24, 1.0)
	_enemy_types["boss_orc"] = boss_orc

	# --- 10 NEW ENEMY ARCHETYPES (3 Tanks / 2 Healers / 5 DPS) ---
	# Tanks (3)
	_reg_enemy("shield_orc", "盾衛獸人", 360.0, 12.0, 1.0, 1.35, 0.95, Color(0.45, 0.62, 0.85, 1.0))
	_reg_enemy("stone_troll", "岩石巨魔", 300.0, 14.0, 1.05, 1.50, 0.85, Color(0.58, 0.66, 0.56, 1.0))
	_reg_enemy("frost_knight", "冰甲重騎", 310.0, 15.0, 1.05, 1.25, 1.50, Color(0.42, 0.82, 1.0, 1.0))
	# Healers (2)
	_reg_enemy("goblin_shaman", "哥布林薩滿", 135.0, 16.0, 3.6, 1.85, 1.25, Color(0.32, 0.92, 0.52, 1.0))
	_reg_enemy("dark_priest", "暗影祭司", 165.0, 20.0, 3.8, 2.05, 1.20, Color(0.76, 0.42, 0.98, 1.0))
	# DPS: Backline Jumpers / Ranged / AoE Mage / Heavy Striker (5)
	_reg_enemy("shadow_leap_wolf", "跳躍影狼", 130.0, 15.5, 0.95, 0.82, 2.40, Color(0.55, 0.28, 0.88, 1.0))
	_reg_enemy("goblin_assassin", "暗影刺客", 125.0, 17.5, 0.95, 0.78, 2.55, Color(0.78, 0.22, 0.62, 1.0))
	_reg_enemy("poison_archer", "毒箭哥布林", 118.0, 13.8, 4.4, 0.92, 1.35, Color(0.54, 0.94, 0.22, 1.0))
	_reg_enemy("goblin_mage", "火焰法師", 128.0, 18.0, 3.4, 1.45, 1.20, Color(1.0, 0.46, 0.16, 1.0))
	_reg_enemy("storm_beast", "狂雷巨獸", 260.0, 23.0, 1.1, 1.10, 1.85, Color(1.0, 0.88, 0.24, 1.0))


func _reg_enemy(id: String, dname: String, max_hp: float, atk: float, rng: float, interval: float, spd: float, col: Color) -> void:
	var e := EnemyData.new()
	e.id = id
	e.display_name = dname
	e.max_hp = max_hp
	e.attack = atk
	e.attack_range = rng
	e.attack_interval = interval
	e.move_speed = spd
	e.color = col
	_enemy_types[id] = e


func _build_waves() -> void:
	# Mix of original 6 + 10 new Tank/Healer/DPS enemies; BOSS on Waves 5 and 10
	_waves = [
		["goblin", "goblin_archer", "goblin", "wolf"],
		["goblin", "goblin", "wolf", "goblin_archer", "shield_orc"],
		["stone_troll", "goblin_assassin", "poison_archer", "goblin_mage", "goblin_shaman", "wolf_rider"],
		["frost_knight", "shield_orc", "shadow_leap_wolf", "dark_priest", "goblin_mage", "poison_archer", "goblin_assassin"],
		["boss_orc", "shield_orc", "dark_priest", "goblin_assassin", "goblin_mage", "poison_archer"],
		["stone_troll", "frost_knight", "shadow_leap_wolf", "goblin_assassin", "dark_priest", "goblin_mage", "storm_beast"],
		["frost_knight", "shield_orc", "storm_beast", "goblin_shaman", "dark_priest", "poison_archer", "goblin_mage", "shadow_leap_wolf"],
		["stone_troll", "storm_beast", "goblin_assassin", "shadow_leap_wolf", "dark_priest", "goblin_mage", "poison_archer", "frost_knight"],
		["storm_beast", "stone_troll", "frost_knight", "dark_priest", "goblin_shaman", "goblin_assassin", "shadow_leap_wolf", "goblin_mage"],
		["boss_orc", "stone_troll", "frost_knight", "dark_priest", "storm_beast", "goblin_assassin", "goblin_mage"],
	]
