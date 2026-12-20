class_name LaneCombatManager
extends Node

signal overtime_updated(mult: float)
signal player_team_wiped
signal skill_cast_started(caster: UnitActor, accent_color: Color, skill_name: String)
signal hit_vfx_triggered(world_pos: Vector3, effect_id: String, element_name: String, dir: Vector2)
signal class_vfx_triggered(mode: String, cls_type: int, from_pos: Vector3, to_pos: Vector3, flag_a: bool, flag_b: bool)
signal player_unit_died(unit: UnitActor)


func emit_class_skill_vfx(cls_type: GameConstants.ClassType, from_pos: Vector3, to_pos: Vector3, is_primary: bool) -> void:
	class_vfx_triggered.emit("skill", int(cls_type), from_pos + Vector3(0.0, 0.72, 0.0), to_pos + Vector3(0.0, 0.68, 0.0), is_primary, false)

const OVERTIME_START_SEC: float = 999999.0
const OVERTIME_RAMP_PER_SEC: float = 0.0
const BASIC_ATTACK_MULT: float = 0.58

var _player_units: Array[UnitActor] = []
var _enemies: Array[UnitActor] = []
var _player_base: PlayerBase
var _enemy_base: PlayerBase
var _battle_elapsed: float = 0.0
var _last_reported_overtime: float = 1.0
var _global_skill_bonus: float = 1.0
var _buffs: Dictionary = {
	"atk_mult": 1.0,
	"aspd_mult": 1.0,
	"crit_bonus": 0.0,
	"cd_reduction": 0.0,
	"lifesteal": 0.0,
	"dmg_reduction": 0.0,
	"thorns": 0.0,
	"regen_pct": 0.0,
	"crit_dmg_bonus": 0.0,
	"phoenix_feather": 0,
	"swift_banner": 0,
	"first_strike": 0,
}
var _phoenix_used_this_wave: bool = false
var _first_strike_pending: bool = false
var god_mode: bool = false
var _regen_timer: float = 3.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func setup(p_base: PlayerBase, e_base: PlayerBase = null) -> void:
	_player_base = p_base
	_enemy_base = e_base


func register_unit(actor: UnitActor) -> void:
	if actor.stats.is_enemy:
		_enemies.append(actor)
	else:
		_player_units.append(actor)


func find_alive_player_unit(unit_id: String) -> UnitActor:
	for a: UnitActor in _player_units:
		if is_instance_valid(a) and a.stats.is_alive() and a.stats.unit_id == unit_id:
			return a
	return null


func set_global_skill_bonus(bonus: float) -> void:
	_global_skill_bonus = bonus


func _get_class_fx_color(cls_type: GameConstants.ClassType) -> Color:
	match cls_type:
		GameConstants.ClassType.WARRIOR:
			return Color(1.0, 0.58, 0.16, 1.0)
		GameConstants.ClassType.ARCHER:
			return Color(0.24, 0.96, 0.55, 1.0)
		GameConstants.ClassType.MAGE:
			return Color(0.22, 0.78, 1.0, 1.0)
		GameConstants.ClassType.PRIEST:
			return Color(1.0, 0.91, 0.46, 1.0)
		GameConstants.ClassType.ASSASSIN:
			return Color(0.78, 0.24, 1.0, 1.0)
	return Color(1.0, 0.88, 0.36, 1.0)


func _get_class_element(cls_type: GameConstants.ClassType) -> String:
	match cls_type:
		GameConstants.ClassType.WARRIOR: return "fire"
		GameConstants.ClassType.ARCHER: return "light"
		GameConstants.ClassType.MAGE: return "ice"
		GameConstants.ClassType.PRIEST: return "light"
		GameConstants.ClassType.ASSASSIN: return "dark"
	return "fire"


func _get_skill_display_name(cls_type: GameConstants.ClassType, is_aoe: bool) -> String:
	match cls_type:
		GameConstants.ClassType.WARRIOR:
			return "聖劍全體斬" if is_aoe else "裂地斬"
		GameConstants.ClassType.ASSASSIN:
			return "千刃暗獄" if is_aoe else "影襲雙刃"
		GameConstants.ClassType.ARCHER:
			return "流星箭雨" if is_aoe else "穿透羽箭"
		GameConstants.ClassType.MAGE:
			return "炎獄隕石" if is_aoe else "爆裂火球"
		GameConstants.ClassType.PRIEST:
			return "女神祝福" if is_aoe else "聖光治癒"
	return "奧義"


func set_global_buffs(buffs: Dictionary) -> void:
	for k in buffs.keys():
		_buffs[k] = buffs[k]


func get_alive_player_units() -> Array[UnitActor]:
	var alive: Array[UnitActor] = []
	for a: UnitActor in _player_units:
		if is_instance_valid(a) and a.stats.is_alive():
			alive.append(a)
	return alive


func get_deployed_player_units() -> Array[UnitActor]:
	var alive: Array[UnitActor] = []
	for a: UnitActor in _player_units:
		if is_instance_valid(a) and a.stats.is_alive() and not a.stats.is_benched:
			alive.append(a)
	return alive


func remove_player_unit(actor: UnitActor) -> void:
	_player_units.erase(actor)


func clear_all_enemies() -> void:
	for e: UnitActor in _enemies:
		if is_instance_valid(e):
			e.queue_free()
	_enemies.clear()


func get_all_alive_units() -> Array[UnitActor]:
	var alive: Array[UnitActor] = []
	for a: UnitActor in _player_units:
		if is_instance_valid(a) and a.stats.is_alive():
			alive.append(a)
	for e: UnitActor in _enemies:
		if is_instance_valid(e) and e.stats.is_alive():
			alive.append(e)
	return alive


func buff_class_units(class_type: GameConstants.ClassType, orb_count: int) -> int:
	var buffed: int = 0
	for a: UnitActor in _player_units:
		if is_instance_valid(a) and a.stats.is_alive() and a.stats.class_type == class_type:
			a.apply_skyfall_buff(orb_count)
			buffed += 1
	return buffed


func get_alive_enemy_count() -> int:
	var count: int = 0
	for e: UnitActor in _enemies:
		if is_instance_valid(e) and e.stats.is_alive():
			count += 1
	return count


func return_all_units_to_base() -> void:
	for a: UnitActor in _player_units:
		if not is_instance_valid(a) or not a.stats.is_alive() or a.stats.is_benched:
			continue
		var target_x: float = a.stats.deploy_x
		var target_z: float = a.stats.deploy_z
		a.stats.x = target_x
		a.stats.z = target_z
		a.stats.hex_cell = HexGrid.find_nearest_cell(Vector3(target_x, 0.0, target_z), 0, HexGrid.ROWS - 1)
		a.stats.cooldown_timer = 0.0
		a.stats.move_cooldown = 0.0
		# No natural full heal after waves; units keep their remaining HP!
		a.sync_hp()
		a.cancel_move_tween()
		a.set_moving(true)
		var tw: Tween = a.create_tween()
		a.set_move_tween(tw)
		tw.tween_property(a, "position", Vector3(target_x, 0.0, target_z), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(a):
				a.set_moving(false)
		)


func reset_overtime() -> void:
	_battle_elapsed = 0.0
	_last_reported_overtime = 1.0
	_phoenix_used_this_wave = false
	_first_strike_pending = (int(_buffs.get("first_strike", 0)) > 0)


func get_damage_multiplier() -> float:
	if _battle_elapsed <= OVERTIME_START_SEC:
		return 1.0
	return 1.0 + (_battle_elapsed - OVERTIME_START_SEC) * OVERTIME_RAMP_PER_SEC


func _get_occupied_map(ignore: UnitActor = null) -> Dictionary:
	var occ: Dictionary = {}
	for a: UnitActor in _player_units:
		if a != ignore and is_instance_valid(a) and a.stats.is_alive() and not a.stats.is_benched:
			occ[a.stats.hex_cell] = true
	for e: UnitActor in _enemies:
		if e != ignore and is_instance_valid(e) and e.stats.is_alive():
			occ[e.stats.hex_cell] = true
	return occ


func _process(delta: float) -> void:
	_battle_elapsed += delta
	if _first_strike_pending and not _enemies.is_empty():
		_first_strike_pending = false
		var strike_pct: float = 0.12 * float(maxi(1, int(_buffs.get("first_strike", 1))))
		for e: UnitActor in _enemies:
			if is_instance_valid(e) and e.stats.is_alive():
				var sd: float = e.stats.take_damage(e.stats.max_hp * strike_pct)
				CombatStats.record_damage(null, e, sd, true)
				class_vfx_triggered.emit("basic", int(GameConstants.ClassType.MAGE), e.global_position + Vector3(0.0, 2.2, 0.0), e.global_position + Vector3(0.0, 0.65, 0.0), true, false)
				e.play_hit()
	var ot_mult: float = get_damage_multiplier()
	if ot_mult > 1.0 and absf(ot_mult - _last_reported_overtime) >= 0.1:
		_last_reported_overtime = ot_mult
		overtime_updated.emit(ot_mult)

	for ally: UnitActor in _player_units:
		if not is_instance_valid(ally) or not ally.stats.is_alive() or ally.stats.is_benched:
			continue
		_update_ally(ally, delta)

	# Holy Spring buff: periodic team heal every 3 seconds
	var regen_pct: float = float(_buffs.get("regen_pct", 0.0))
	if regen_pct > 0.0:
		_regen_timer -= delta
		if _regen_timer <= 0.0:
			_regen_timer = 3.0
			for ally: UnitActor in get_deployed_player_units():
				var h_amt: float = ally.stats.heal(ally.stats.max_hp * regen_pct)
				CombatStats.record_heal(ally, ally, h_amt)
				ally.play_heal()

	for enemy: UnitActor in _enemies:
		if not is_instance_valid(enemy) or not enemy.stats.is_alive():
			continue
		enemy.stats.slow_timer = maxf(0.0, enemy.stats.slow_timer - delta)
		_update_enemy(enemy, delta)

	_cleanup_dead()
	if get_deployed_player_units().is_empty() and not _enemies.is_empty():
		player_team_wiped.emit()


func _update_ally(ally: UnitActor, delta: float) -> void:
	var s: UnitStatsRuntime = ally.stats
	s.cooldown_timer = maxf(0.0, s.cooldown_timer - delta)
	s.move_cooldown = maxf(0.0, s.move_cooldown - delta)

	# Per-unit gear / Tier-3 evolution self-regen (e.g. 聖光護符 / 聖域天女)
	var u_regen: float = s.gear_regen_pct + s.unit_regen_pct
	if u_regen > 0.0 and s.hp < s.max_hp:
		s.self_regen_timer -= delta
		if s.self_regen_timer <= 0.0:
			s.self_regen_timer = 3.0
			var gh: float = s.heal(s.max_hp * u_regen)
			CombatStats.record_heal(ally, ally, gh)
			ally.play_heal()

	# Auto-cast active class skill for skilled units (5+ orb summon!)
	if s.has_skill:
		s.skill_cooldown = maxf(0.0, s.skill_cooldown - delta)
		if s.skill_cooldown <= 0.0:
			var can_cast: bool = (s.class_type == GameConstants.ClassType.PRIEST and _find_lowest_hp_ally() != null) or (s.class_type != GameConstants.ClassType.PRIEST and not _enemies.is_empty())
			if can_cast:
				var cd_mult: float = maxf(0.30, 1.0 - float(_buffs.get("cd_reduction", 0.0)) - s.gear_cd_red)
				s.skill_cooldown = s.skill_interval * cd_mult
				var bf := get_parent() as Battlefield
				if bf != null:
					var orb_equiv: int = 5 if (s.level >= 10 or s.aoe_heal) else 3
					var fx_col: Color = _get_class_fx_color(s.class_type)
					var is_aoe_sk: bool = (s.level >= 10 or s.aoe_heal)
					var sk_name: String = _get_skill_display_name(s.class_type, is_aoe_sk)
					skill_cast_started.emit(ally, fx_col, sk_name)
					ClassSkills.cast_skill(bf, ally, orb_equiv, mini(5, s.stars), _global_skill_bonus * float(_buffs.get("atk_mult", 1.0)))
					return

	# Priest: heal lowest HP% damaged ally (or ALL allies if evolved to High Priest)
	if s.class_type == GameConstants.ClassType.PRIEST:
		var heal_target: UnitActor = _find_lowest_hp_ally()
		if heal_target != null:
			var hdist: int = HexGrid.hex_distance(s.hex_cell, heal_target.stats.hex_cell)
			if hdist <= s.hex_range:
				ally.set_moving(false)
				if s.cooldown_timer <= 0.0:
					s.cooldown_timer = maxf(0.25, s.attack_interval / maxf(0.5, float(_buffs.get("aspd_mult", 1.0))))
					ally.play_attack()
					OrbFeedback.play_heal()
					var heal_amt: float = s.attack * float(_buffs.get("atk_mult", 1.0))
					if s.aoe_heal:
						for a: UnitActor in get_deployed_player_units():
							class_vfx_triggered.emit("basic", int(GameConstants.ClassType.PRIEST), ally.global_position + Vector3(0.0, 0.72, 0.0), a.global_position + Vector3(0.0, 0.65, 0.0), false, false)
							var h_actual: float = a.stats.heal(heal_amt)
							CombatStats.record_heal(ally, a, h_actual)
							a.play_heal()
					else:
						class_vfx_triggered.emit("basic", int(GameConstants.ClassType.PRIEST), ally.global_position + Vector3(0.0, 0.72, 0.0), heal_target.global_position + Vector3(0.0, 0.65, 0.0), false, false)
						var h_actual: float = heal_target.stats.heal(heal_amt)
						CombatStats.record_heal(ally, heal_target, h_actual)
						heal_target.play_heal()
					if s.smite_on_heal:
						var smite_target: UnitActor = _find_closest_enemy(ally)
						if smite_target != null:
							class_vfx_triggered.emit("basic", int(GameConstants.ClassType.MAGE), ally.global_position + Vector3(0.0, 0.72, 0.0), smite_target.global_position + Vector3(0.0, 0.68, 0.0), false, false)
							var smite_dealt: float = smite_target.stats.take_damage(heal_amt * 0.9)
							CombatStats.record_damage(ally, smite_target, smite_dealt, false)
							smite_target.play_hit()
			else:
				_step_toward_hex(ally, heal_target.stats.hex_cell)
			return
		ally.set_moving(false)
		return

	# Combat classes: Warrior (1), Assassin (1), Mage (2 + AoE 1-ring), Archer (4)
	var target: UnitActor = _find_closest_enemy(ally)
	if target != null:
		var dist: int = HexGrid.hex_distance(s.hex_cell, target.stats.hex_cell)
		if dist <= s.hex_range:
			ally.set_moving(false)
			if s.cooldown_timer <= 0.0:
				var swift_aspd: float = 0.35 if (_battle_elapsed < 5.0 and int(_buffs.get("swift_banner", 0)) > 0) else 0.0
				s.cooldown_timer = maxf(0.20, s.attack_interval / maxf(0.5, float(_buffs.get("aspd_mult", 1.0)) + s.gear_aspd_bonus + swift_aspd))
				ally.play_attack()
				_apply_ally_attack(ally, target)
		else:
			_step_toward_hex(ally, target.stats.hex_cell)
		return
	ally.set_moving(false)


func _apply_ally_attack(ally: UnitActor, primary: UnitActor) -> void:
	var s: UnitStatsRuntime = ally.stats
	var dmg: float = s.attack * BASIC_ATTACK_MULT * get_damage_multiplier() * float(_buffs.get("atk_mult", 1.0))
	var is_crit: bool = _rng.randf() < minf(0.95, s.crit_chance + float(_buffs.get("crit_bonus", 0.0)) + s.gear_crit_bonus)
	if is_crit:
		dmg *= (2.0 + float(_buffs.get("crit_dmg_bonus", 0.0)))

	OrbFeedback.play_class_action(s.class_type)
	class_vfx_triggered.emit("basic", int(s.class_type), ally.global_position + Vector3(0.0, 0.72, 0.0), primary.global_position + Vector3(0.0, 0.68, 0.0), is_crit, false)

	var total_dealt: float = 0.0
	if s.class_type == GameConstants.ClassType.MAGE:
		# 1-ring Hex AoE (primary cell + 6 neighbors = up to 7 hexes)
		var center_cell: Vector2i = primary.stats.hex_cell
		for e: UnitActor in _enemies:
			if not is_instance_valid(e) or not e.stats.is_alive():
				continue
			if HexGrid.hex_distance(e.stats.hex_cell, center_cell) <= 1:
				var d_actual: float = e.stats.take_damage(dmg)
				total_dealt += d_actual
				CombatStats.record_damage(ally, e, d_actual, is_crit)
				if s.slow_on_hit > 0.0:
					e.stats.slow_timer = 2.5
				e.play_hit()
	else:
		var d_actual: float = primary.stats.take_damage(dmg)
		total_dealt += d_actual
		CombatStats.record_damage(ally, primary, d_actual, is_crit)
		if s.slow_on_hit > 0.0:
			primary.stats.slow_timer = 2.5
		primary.play_hit()
		if s.bonus_strike_mult > 0.0 and primary.stats.is_alive():
			class_vfx_triggered.emit("basic", int(GameConstants.ClassType.ASSASSIN), ally.global_position + Vector3(0.0, 0.72, 0.0), primary.global_position + Vector3(0.0, 0.68, 0.0), false, false)
			var b_actual: float = primary.stats.take_damage(dmg * s.bonus_strike_mult)
			total_dealt += b_actual
			CombatStats.record_damage(ally, primary, b_actual, false)
			primary.play_hit()

	var ls_pct: float = float(_buffs.get("lifesteal", 0.0)) + s.unit_lifesteal
	if ls_pct > 0.0 and total_dealt > 0.0:
		var ls_actual: float = ally.stats.heal(total_dealt * ls_pct)
		CombatStats.record_heal(ally, ally, ls_actual)
		ally.sync_hp()


func _update_enemy(enemy: UnitActor, delta: float) -> void:
	var s: UnitStatsRuntime = enemy.stats
	s.cooldown_timer = maxf(0.0, s.cooldown_timer - delta)
	s.move_cooldown = maxf(0.0, s.move_cooldown - delta)
	s.enemy_shield_timer = maxf(0.0, s.enemy_shield_timer - delta)

	# Tank: Stone Troll nerfed self-regen (4% max HP every 3s, capped at 4 triggers per battle)
	if s.unit_id == "stone_troll" and s.troll_regen_uses < 4:
		s.self_regen_timer -= delta
		if s.self_regen_timer <= 0.0:
			s.self_regen_timer = 3.0
			s.troll_regen_uses += 1
			var h_amt: float = s.heal(s.max_hp * 0.04)
			if h_amt > 0.0:
				CombatStats.record_heal(null, enemy, h_amt)
				enemy.play_heal()

	# Healers: Goblin Shaman (heal 1 lowest HP ally) & Dark Priest (heal 2 lowest HP allies + shield)
	if s.unit_id == "goblin_shaman" or s.unit_id == "dark_priest":
		var hurt_list: Array[UnitActor] = _get_lowest_hp_enemies(2 if s.unit_id == "dark_priest" else 1)
		if not hurt_list.is_empty():
			var main_hurt: UnitActor = hurt_list[0]
			var hdist: int = HexGrid.hex_distance(s.hex_cell, main_hurt.stats.hex_cell)
			if hdist <= s.hex_range:
				enemy.set_moving(false)
				if s.cooldown_timer <= 0.0:
					s.cooldown_timer = s.attack_interval * (1.43 if s.slow_timer > 0.0 else 1.0)
					enemy.play_attack()
					OrbFeedback.play_heal()
					for ht: UnitActor in hurt_list:
						class_vfx_triggered.emit("basic", int(GameConstants.ClassType.PRIEST), enemy.global_position + Vector3(0.0, 0.68, 0.0), ht.global_position + Vector3(0.0, 0.65, 0.0), false, false)
						var healed: float = ht.stats.heal(s.attack * 1.15)
						CombatStats.record_heal(null, ht, healed)
						ht.play_heal()
						if s.unit_id == "dark_priest":
							ht.stats.enemy_shield_timer = 2.5
			else:
				_step_toward_hex(enemy, main_hurt.stats.hex_cell)
			return

	# Backline Jumpers: Shadow Leap Wolf & Goblin Assassin leap behind the front line once on entry!
	if (s.unit_id == "shadow_leap_wolf" or s.unit_id == "goblin_assassin") and not s.has_leaped:
		var back_target: UnitActor = _find_backline_ally(s.unit_id == "goblin_assassin")
		if back_target != null:
			var leap_cell: Vector2i = _find_free_cell_near(back_target.stats.hex_cell, enemy)
			if leap_cell.x >= 0:
				s.has_leaped = true
				s.hex_cell = leap_cell
				var wp: Vector3 = HexGrid.cell_to_world(leap_cell.x, leap_cell.y)
				s.x = wp.x
				s.z = wp.z
				s.move_cooldown = 0.45
				enemy.cancel_move_tween()
				enemy.play_fly_in_from(enemy.global_position, Vector3(wp.x, 0.0, wp.z))
				class_vfx_triggered.emit("buff", 0, enemy.global_position, Vector3(wp.x, 0.25, wp.z), false, false)
				return

	# Target selection: assassins prefer lowest-HP ally; archers/mages pick closest
	var target: UnitActor = _find_lowest_hp_deployed_ally() if s.unit_id == "goblin_assassin" else _find_closest_ally(enemy)
	if target != null:
		var dist: int = HexGrid.hex_distance(s.hex_cell, target.stats.hex_cell)
		if dist <= s.hex_range:
			enemy.set_moving(false)
			if s.cooldown_timer <= 0.0:
				var slow_mult: float = 1.43 if s.slow_timer > 0.0 else 1.0
				s.cooldown_timer = s.attack_interval * slow_mult
				enemy.play_attack()
				OrbFeedback.play_enemy_action(s.unit_id)
				if s.unit_id == "goblin_archer" or s.unit_id == "poison_archer":
					class_vfx_triggered.emit("enemy", 0, enemy.global_position + Vector3(0.0, 0.68, 0.0), target.global_position + Vector3(0.0, 0.65, 0.0), true, s.unit_id == "poison_archer")
				elif s.unit_id == "goblin_mage":
					class_vfx_triggered.emit("enemy", 0, enemy.global_position + Vector3(0.0, 0.68, 0.0), target.global_position + Vector3(0.0, 0.65, 0.0), true, false)
				elif s.unit_id == "boss_orc":
					class_vfx_triggered.emit("boss_slam", 0, enemy.global_position, target.global_position + Vector3(0.0, 0.68, 0.0), true, false)
				else:
					class_vfx_triggered.emit("enemy", 0, enemy.global_position + Vector3(0.0, 0.68, 0.0), target.global_position + Vector3(0.0, 0.65, 0.0), false, false)
				var raw_dmg: float = 0.0 if god_mode else (s.attack * BASIC_ATTACK_MULT * get_damage_multiplier())
				if s.unit_id == "goblin_mage":
					# 1-ring AoE fireball against deployed allies
					var c_cell: Vector2i = target.stats.hex_cell
					for a: UnitActor in get_deployed_player_units():
						if HexGrid.hex_distance(a.stats.hex_cell, c_cell) <= 1:
							var red_a: float = clampf(float(_buffs.get("dmg_reduction", 0.0)) + a.stats.dmg_reduction, 0.0, 0.75)
							var t_a: float = a.stats.take_damage(raw_dmg * 0.80 * (1.0 - red_a))
							CombatStats.record_damage(enemy, a, t_a, false)
							a.play_hit()
				elif s.unit_id == "boss_orc":
					# BOSS heavy slam splashes adjacent allies
					var bc_cell: Vector2i = target.stats.hex_cell
					for a: UnitActor in get_deployed_player_units():
						if HexGrid.hex_distance(a.stats.hex_cell, bc_cell) <= 1:
							var mult_b: float = 1.0 if a == target else 0.55
							var red_b: float = clampf(float(_buffs.get("dmg_reduction", 0.0)) + a.stats.dmg_reduction, 0.0, 0.75)
							var t_b: float = a.stats.take_damage(raw_dmg * mult_b * (1.0 - red_b))
							CombatStats.record_damage(enemy, a, t_b, a == target)
							a.play_hit()
				else:
					var red: float = clampf(float(_buffs.get("dmg_reduction", 0.0)) + target.stats.dmg_reduction, 0.0, 0.75)
					var taken: float = target.stats.take_damage(raw_dmg * (1.0 - red))
					if s.slow_on_hit > 0.0:
						target.stats.slow_timer = 2.0
					CombatStats.record_damage(enemy, target, taken, s.unit_id == "storm_beast")
					target.play_hit()
				var thorns_pct: float = float(_buffs.get("thorns", 0.0)) + target.stats.gear_thorns + target.stats.unit_thorns
				if thorns_pct > 0.0 and enemy.stats.is_alive():
					var e_red: float = clampf(enemy.stats.dmg_reduction + (0.20 if enemy.stats.enemy_shield_timer > 0.0 else 0.0), 0.0, 0.65)
					var t_dealt: float = enemy.stats.take_damage(target.stats.attack * thorns_pct * (1.0 - e_red))
					CombatStats.record_damage(target, enemy, t_dealt, false)
					enemy.play_hit()
		else:
			_step_toward_hex(enemy, target.stats.hex_cell)
		return
	enemy.set_moving(false)


func _get_lowest_hp_enemies(limit: int) -> Array[UnitActor]:
	var hurt: Array[UnitActor] = []
	for e: UnitActor in _enemies:
		if is_instance_valid(e) and e.stats.is_alive() and e.stats.hp_ratio() < 0.99:
			hurt.append(e)
	hurt.sort_custom(func(a: UnitActor, b: UnitActor) -> bool:
		return a.stats.hp_ratio() < b.stats.hp_ratio()
	)
	return hurt.slice(0, mini(limit, hurt.size()))


func _find_backline_ally(prefer_low_hp: bool) -> UnitActor:
	var allies: Array[UnitActor] = get_deployed_player_units()
	if allies.is_empty():
		return null
	if prefer_low_hp:
		allies.sort_custom(func(a: UnitActor, b: UnitActor) -> bool: return a.stats.hp_ratio() < b.stats.hp_ratio())
	else:
		# Rightmost / furthest backline ally
		allies.sort_custom(func(a: UnitActor, b: UnitActor) -> bool: return a.stats.x > b.stats.x)
	return allies[0]


func _find_lowest_hp_deployed_ally() -> UnitActor:
	var allies: Array[UnitActor] = get_deployed_player_units()
	if allies.is_empty():
		return null
	allies.sort_custom(func(a: UnitActor, b: UnitActor) -> bool: return a.stats.hp_ratio() < b.stats.hp_ratio())
	return allies[0]


func _find_free_cell_near(target_cell: Vector2i, ignore: UnitActor) -> Vector2i:
	var occ: Dictionary = _get_occupied_map(ignore)
	for n: Vector2i in HexGrid.get_neighbors(target_cell):
		if HexGrid.is_combat_col(n.x) and not occ.has(n):
			return n
	return Vector2i(-1, -1)


func _step_toward_hex(actor: UnitActor, target_cell: Vector2i) -> void:
	var s: UnitStatsRuntime = actor.stats
	if s.move_cooldown > 0.0:
		return
	var occ: Dictionary = _get_occupied_map(actor)
	var cur_dist: int = HexGrid.hex_distance(s.hex_cell, target_cell)
	var best_cell: Vector2i = s.hex_cell
	var best_dist: int = cur_dist
	for n: Vector2i in HexGrid.get_neighbors(s.hex_cell):
		if occ.has(n):
			continue
		var d: int = HexGrid.hex_distance(n, target_cell)
		if d < best_dist:
			best_dist = d
			best_cell = n
	if best_cell == s.hex_cell:
		actor.set_moving(false)
		return

	s.hex_cell = best_cell
	var wp: Vector3 = HexGrid.cell_to_world(best_cell.x, best_cell.y)
	s.x = wp.x
	s.z = wp.z
	var step_dur: float = _get_hex_move_cooldown(s)
	s.move_cooldown = step_dur
	actor.cancel_move_tween()
	actor.set_moving(true)
	var tw: Tween = actor.create_tween()
	actor.set_move_tween(tw)
	tw.tween_property(actor, "position", Vector3(wp.x, 0.0, wp.z), step_dur).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void:
		if is_instance_valid(actor):
			actor.set_moving(false)
	)


func _get_hex_move_cooldown(s: UnitStatsRuntime) -> float:
	if s.is_enemy:
		match s.unit_id:
			"wolf_rider":
				return 0.75
			"wolf":
				return 0.85
			"brute":
				return 1.50
			_:
				return 1.15
	match s.class_type:
		GameConstants.ClassType.ASSASSIN:
			return 0.75
		GameConstants.ClassType.ARCHER:
			return 1.05
		GameConstants.ClassType.WARRIOR:
			return 1.15
		_:
			return 1.25


func _find_closest_enemy(ally: UnitActor) -> UnitActor:
	var best: UnitActor = null
	var best_dist: int = 999
	for e: UnitActor in _enemies:
		if not is_instance_valid(e) or not e.stats.is_alive():
			continue
		var d: int = HexGrid.hex_distance(ally.stats.hex_cell, e.stats.hex_cell)
		if d < best_dist:
			best_dist = d
			best = e
	return best


func _find_closest_ally(enemy: UnitActor) -> UnitActor:
	var best: UnitActor = null
	var best_dist: int = 999
	for a: UnitActor in _player_units:
		if not is_instance_valid(a) or not a.stats.is_alive() or a.stats.is_benched:
			continue
		var d: int = HexGrid.hex_distance(enemy.stats.hex_cell, a.stats.hex_cell)
		if d < best_dist:
			best_dist = d
			best = a
	return best


func _find_lowest_hp_ally() -> UnitActor:
	var best: UnitActor = null
	var lowest_ratio: float = 0.999
	for a: UnitActor in _player_units:
		if not is_instance_valid(a) or not a.stats.is_alive() or a.stats.is_benched:
			continue
		if a.stats.hp_ratio() < lowest_ratio:
			lowest_ratio = a.stats.hp_ratio()
			best = a
	return best


func _cleanup_dead() -> void:
	for i: int in range(_player_units.size() - 1, -1, -1):
		var a: UnitActor = _player_units[i]
		if not is_instance_valid(a) or not a.stats.is_alive():
			if is_instance_valid(a) and not _phoenix_used_this_wave and int(_buffs.get("phoenix_feather", 0)) > 0:
				_phoenix_used_this_wave = true
				a.stats.hp = maxf(1.0, a.stats.max_hp * 0.40)
				a.sync_hp()
				a.play_heal()
				CombatStats.record_heal(a, a, a.stats.hp)
				continue
			if is_instance_valid(a):
				player_unit_died.emit(a)
				a.play_death_and_free()
			_player_units.remove_at(i)

	for i: int in range(_enemies.size() - 1, -1, -1):
		var e: UnitActor = _enemies[i]
		if not is_instance_valid(e) or not e.stats.is_alive():
			if is_instance_valid(e):
				var is_boss_e: bool = (e.stats.unit_id == "boss_orc" or e.scale.x > 1.4)
				hit_vfx_triggered.emit(e.global_position + Vector3(0.0, 0.65, 0.0), "death", "boss" if is_boss_e else "dark", Vector2.UP)
				e.play_death_and_free()
			_enemies.remove_at(i)
