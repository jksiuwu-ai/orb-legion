class_name TurnCombatRunner
extends Node

## Runs one complete turn-based combat sequence after orb resolution:
## 1) Player skills execute sequentially (3..4 orbs = single, 5+ orbs = AoE, Combo -> Skill Lv.1..5)
## 2) Check enemy wipe -> wave_enemies_wiped
## 3) Surviving enemies attack one by one
## 4) Check player wipe -> all_allies_wiped, else turn_finished

signal status_update(text: String)
signal wave_enemies_wiped
signal all_allies_wiped
signal turn_finished

var _battlefield: Battlefield
var _is_busy: bool = false


func setup(p_battlefield: Battlefield) -> void:
	_battlefield = p_battlefield


func is_busy() -> bool:
	return _is_busy


func run_turn(all_matches: Array[Dictionary], total_combos: int, global_skill_bonus: float) -> void:
	if _is_busy or _battlefield == null:
		return
	_is_busy = true

	var skill_lv: int = ClassSkills.combo_to_skill_lv(total_combos)
	status_update.emit("我方行動！（%d Combo → 技能等級 Lv.%d）" % [total_combos, skill_lv])

	# 1. Execute all matched player skills sequentially
	for match_info: Dictionary in all_matches:
		if _battlefield.get_alive_enemy_count() <= 0:
			break
		var cls_type: GameConstants.ClassType = match_info["class_type"]
		var orb_count: int = int(match_info["count"])
		var skill_name: String = _battlefield.cast_class_skill(cls_type, orb_count, total_combos, global_skill_bonus)
		if skill_name != "":
			var mode_tag: String = "【全體】" if orb_count >= 5 else "【單體】"
			status_update.emit("%s%s！" % [mode_tag, skill_name])
			await get_tree().create_timer(0.36).timeout

	# Check deaths visually & check wave clear
	_cleanup_dead_units()
	await get_tree().create_timer(0.18).timeout

	if _battlefield.get_alive_enemy_count() <= 0:
		_is_busy = false
		wave_enemies_wiped.emit()
		return

	# 2. Surviving enemies take their turn one by one
	var alive_enemies: Array[UnitActor] = []
	for u: UnitActor in _battlefield.get_all_alive_units():
		if u.stats.is_enemy:
			alive_enemies.append(u)

	if not alive_enemies.is_empty():
		status_update.emit("敵方回合！（%d 隻存活敵人行動中）" % alive_enemies.size())
		await get_tree().create_timer(0.24).timeout

	for enemy: UnitActor in alive_enemies:
		if not is_instance_valid(enemy) or not enemy.stats.is_alive():
			continue
		var allies: Array[UnitActor] = _battlefield.get_alive_player_units()
		if allies.is_empty():
			break
		# Prefer attacking closer frontline allies with light randomness
		allies.sort_custom(func(a: UnitActor, b: UnitActor) -> bool:
			return a.global_position.x < b.global_position.x
		)
		var target: UnitActor = allies[0] if (allies.size() == 1 or randf() < 0.65) else allies[randi() % allies.size()]
		enemy.play_attack()
		var cm: LaneCombatManager = _battlefield.get_combat_manager()
		if cm != null:
			cm.class_vfx_triggered.emit("enemy", 0, enemy.global_position + Vector3(0.0, 0.68, 0.0), target.global_position + Vector3(0.0, 0.65, 0.0), enemy.stats.unit_id == "goblin_archer", false)
		target.stats.take_damage(enemy.stats.attack)
		target.play_hit()
		await get_tree().create_timer(0.32).timeout

	_cleanup_dead_units()
	await get_tree().create_timer(0.18).timeout

	_is_busy = false
	if _battlefield.get_alive_player_units().is_empty():
		all_allies_wiped.emit()
	else:
		turn_finished.emit()


func _cleanup_dead_units() -> void:
	var cm: LaneCombatManager = _battlefield.get_combat_manager()
	if cm == null:
		return
	for a: UnitActor in cm._player_units:
		if is_instance_valid(a) and not a.stats.is_alive() and not a._is_dying:
			a.play_death_and_free()
	for e: UnitActor in cm._enemies:
		if is_instance_valid(e) and not e.stats.is_alive() and not e._is_dying:
			e.play_death_and_free()
