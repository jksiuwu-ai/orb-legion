class_name ClassSkills
extends RefCounted

## Turn-based skill system for all 5 player classes:
## - 3..4 orbs -> Single-target skill (or heal 1 lowest-HP ally for Priest)
## - 5+ orbs   -> All-target AoE skill (or heal ALL alive allies for Priest)
## - Total turn Combo count upgrades Skill Level (Lv.1..Lv.5):
##   scales damage/heal multiplier AND VFX spectacle!

const LV_MULTIPLIERS: Array[float] = [1.00, 1.25, 1.55, 1.90, 2.30]


static func combo_to_skill_lv(combo_count: int) -> int:
	return clampi(combo_count, 1, 5)


static func skill_lv_multiplier(skill_lv: int) -> float:
	return LV_MULTIPLIERS[clampi(skill_lv, 1, 5) - 1]


static func combo_multiplier(combo_count: int) -> float:
	return skill_lv_multiplier(combo_to_skill_lv(combo_count))


static func cast_skill(
	battlefield: Battlefield,
	caster: UnitActor,
	orb_count: int,
	combo_count: int,
	global_skill_bonus: float = 1.0
) -> String:
	if battlefield == null or not is_instance_valid(caster) or not caster.stats.is_alive():
		return ""

	var is_aoe: bool = orb_count >= 5
	var skill_lv: int = combo_to_skill_lv(combo_count)
	var mult: float = skill_lv_multiplier(skill_lv) * global_skill_bonus
	var s: UnitStatsRuntime = caster.stats
	var base_atk: float = s.attack
	var cm: LaneCombatManager = battlefield.get_combat_manager()

	caster.play_attack()
	OrbFeedback.play_class_action(s.class_type)
	OrbFeedback.play_skill_cast()

	match s.class_type:
		GameConstants.ClassType.WARRIOR:
			var enemies: Array[UnitActor] = _get_alive_enemies(battlefield)
			if enemies.is_empty():
				return ""
			if is_aoe:
				var dmg: float = base_atk * 2.1 * mult
				for i: int in range(enemies.size()):
					var e: UnitActor = enemies[i]
					if cm != null:
						cm.emit_class_skill_vfx(s.class_type, caster.global_position, e.global_position, i == 0)
					_deal_skill_dmg(caster, e, dmg)
				return "聖劍全體斬 Lv.%d" % skill_lv
			else:
				var target: UnitActor = _find_closest_enemy(caster, battlefield)
				var dmg: float = base_atk * 2.8 * mult
				if cm != null:
					cm.emit_class_skill_vfx(s.class_type, caster.global_position, target.global_position, true)
				_deal_skill_dmg(caster, target, dmg)
				return "裂地斬 Lv.%d" % skill_lv

		GameConstants.ClassType.ASSASSIN:
			var enemies: Array[UnitActor] = _get_alive_enemies(battlefield)
			if enemies.is_empty():
				return ""
			if is_aoe:
				var dmg: float = base_atk * 2.2 * mult
				for i: int in range(enemies.size()):
					var e: UnitActor = enemies[i]
					if cm != null:
						cm.emit_class_skill_vfx(s.class_type, caster.global_position, e.global_position, i == 0)
					_deal_skill_dmg(caster, e, dmg)
				return "千刃暗獄 Lv.%d" % skill_lv
			else:
				var low: UnitActor = _find_lowest_hp_enemy(enemies)
				var dmg: float = base_atk * 3.1 * mult
				if cm != null:
					cm.emit_class_skill_vfx(s.class_type, caster.global_position, low.global_position, true)
				_deal_skill_dmg(caster, low, dmg)
				return "影襲雙刃 Lv.%d" % skill_lv

		GameConstants.ClassType.ARCHER:
			var enemies: Array[UnitActor] = _get_alive_enemies(battlefield)
			if enemies.is_empty():
				return ""
			if is_aoe:
				var dmg: float = base_atk * 2.0 * mult
				for i: int in range(enemies.size()):
					var e: UnitActor = enemies[i]
					if cm != null:
						cm.emit_class_skill_vfx(s.class_type, caster.global_position, e.global_position, i == 0)
					_deal_skill_dmg(caster, e, dmg)
				return "流星箭雨 Lv.%d" % skill_lv
			else:
				var target: UnitActor = _find_closest_enemy(caster, battlefield)
				var dmg: float = base_atk * 2.6 * mult
				if cm != null:
					cm.emit_class_skill_vfx(s.class_type, caster.global_position, target.global_position, true)
				_deal_skill_dmg(caster, target, dmg)
				return "穿透羽箭 Lv.%d" % skill_lv

		GameConstants.ClassType.MAGE:
			var enemies: Array[UnitActor] = _get_alive_enemies(battlefield)
			if enemies.is_empty():
				return ""
			if is_aoe:
				var dmg: float = base_atk * 2.3 * mult
				for i: int in range(enemies.size()):
					var e: UnitActor = enemies[i]
					if cm != null:
						cm.emit_class_skill_vfx(s.class_type, caster.global_position, e.global_position, i == 0)
					_deal_skill_dmg(caster, e, dmg)
				return "炎獄隕石 Lv.%d" % skill_lv
			else:
				var target: UnitActor = _find_closest_enemy(caster, battlefield)
				var dmg: float = base_atk * 2.8 * mult
				if cm != null:
					cm.emit_class_skill_vfx(s.class_type, caster.global_position, target.global_position, true)
				_deal_skill_dmg(caster, target, dmg)
				return "爆裂火球 Lv.%d" % skill_lv

		GameConstants.ClassType.PRIEST:
			var allies: Array[UnitActor] = battlefield.get_deployed_player_units()
			if allies.is_empty():
				return ""
			if is_aoe:
				var heal_amt: float = base_atk * 2.8 * mult
				for i: int in range(allies.size()):
					var a: UnitActor = allies[i]
					if cm != null:
						cm.emit_class_skill_vfx(s.class_type, caster.global_position, a.global_position, i == 0)
					var h_actual: float = a.stats.heal(heal_amt)
					CombatStats.record_heal(caster, a, h_actual)
					a.play_heal()
				return "女神祝福 Lv.%d" % skill_lv
			else:
				allies.sort_custom(func(a: UnitActor, b: UnitActor) -> bool: return a.stats.hp_ratio() < b.stats.hp_ratio())
				var heal_amt: float = base_atk * 3.4 * mult
				var a: UnitActor = allies[0]
				if cm != null:
					cm.emit_class_skill_vfx(s.class_type, caster.global_position, a.global_position, true)
				var h_actual: float = a.stats.heal(heal_amt)
				CombatStats.record_heal(caster, a, h_actual)
				a.play_heal()
				return "聖光治癒 Lv.%d" % skill_lv
	return ""


static func _deal_skill_dmg(caster: UnitActor, target: UnitActor, dmg: float) -> void:
	if is_instance_valid(target) and target.stats.is_alive():
		var actual: float = target.stats.take_damage(dmg)
		CombatStats.record_damage(caster, target, actual, true)
		target.play_hit()


static func _get_alive_enemies(bf: Battlefield) -> Array[UnitActor]:
	var out: Array[UnitActor] = []
	for u: UnitActor in bf.get_all_alive_units():
		if u.stats.is_enemy:
			out.append(u)
	return out


static func _find_closest_enemy(caster: UnitActor, bf: Battlefield) -> UnitActor:
	var best: UnitActor = null
	var best_d: int = 999
	for e: UnitActor in _get_alive_enemies(bf):
		var d: int = HexGrid.hex_distance(caster.stats.hex_cell, e.stats.hex_cell)
		if d < best_d:
			best_d = d
			best = e
	return best


static func _find_lowest_hp_enemy(enemies: Array[UnitActor]) -> UnitActor:
	var best: UnitActor = enemies[0]
	for e: UnitActor in enemies:
		if e.stats.hp < best.stats.hp:
			best = e
	return best
