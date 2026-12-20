class_name UnitStatsRuntime
extends RefCounted

var unit_id: String = ""
var display_name: String = ""
var class_type: GameConstants.ClassType = GameConstants.ClassType.WARRIOR
var is_enemy: bool = false
var lane_index: int = 0
var x: float = 0.0
var z: float = 0.0
var deploy_x: float = 0.0
var deploy_z: float = 0.0
var hex_cell: Vector2i = Vector2i.ZERO
var hex_range: int = 1
var move_cooldown: float = 0.0

var tier: GameConstants.SpawnTier = GameConstants.SpawnTier.NORMAL
var stars: int = 1
var level: int = 1
var evolution_id: String = ""
var evolution_name: String = ""
var evolution_tier: int = 0 # 0=base, 1=Tier-2 (Lv.10), 2=Tier-3 (Lv.20)
var tier2_evolution_id: String = ""
var unit_thorns: float = 0.0
var unit_regen_pct: float = 0.0
var troll_regen_uses: int = 0
var dmg_reduction: float = 0.0
var unit_lifesteal: float = 0.0
var gear_crit_bonus: float = 0.0
var gear_aspd_bonus: float = 0.0
var gear_move_bonus: float = 0.0
var gear_cd_red: float = 0.0
var gear_thorns: float = 0.0
var gear_regen_pct: float = 0.0
var equipped_items: Array[Dictionary] = []
var slow_on_hit: float = 0.0
var slow_timer: float = 0.0
var has_leaped: bool = false
var self_regen_timer: float = 3.0
var enemy_shield_timer: float = 0.0
var bonus_strike_mult: float = 0.0
var aoe_heal: bool = false
var smite_on_heal: bool = false
var has_skill: bool = false
var is_benched: bool = false
var skill_cooldown: float = 2.0
var skill_interval: float = 4.2

var base_max_hp: float = 100.0
var base_attack: float = 10.0
var max_hp: float = 100.0
var hp: float = 100.0
var attack: float = 10.0
var attack_range: float = 1.0
var attack_interval: float = 1.0
var move_speed: float = 1.5
var crit_chance: float = 0.05
var aoe_radius: float = 0.0

var cooldown_timer: float = 0.0


static func from_character(data: CharacterData, p_lane: int, p_x: float, p_tier: GameConstants.SpawnTier, p_z: float = 0.0) -> UnitStatsRuntime:
	var s := UnitStatsRuntime.new()
	s.unit_id = data.id
	s.display_name = data.display_name
	s.class_type = data.class_type
	s.is_enemy = false
	s.lane_index = p_lane
	s.x = p_x
	s.z = p_z
	s.deploy_x = p_x
	s.deploy_z = p_z
	s.tier = p_tier
	s.stars = 1
	s.level = 1
	s.has_skill = (p_tier == GameConstants.SpawnTier.HERO)
	s.is_benched = HexGrid.is_bench_col(HexGrid.find_nearest_cell(Vector3(p_x, 0.0, p_z), 0, HexGrid.ROWS - 1).x)
	s.skill_cooldown = 1.8
	s.skill_interval = 4.2
	s.base_max_hp = data.max_hp
	s.base_attack = data.attack
	s.attack_range = data.attack_range
	s.attack_interval = data.attack_interval
	s.move_speed = data.move_speed
	s.crit_chance = data.crit_chance
	s.aoe_radius = data.aoe_radius
	s.hex_cell = HexGrid.find_nearest_cell(Vector3(p_x, 0.0, p_z), 0, HexGrid.ROWS - 1)
	match data.class_type:
		GameConstants.ClassType.ARCHER:
			s.hex_range = 4
		GameConstants.ClassType.PRIEST:
			s.hex_range = 3
		GameConstants.ClassType.MAGE:
			s.hex_range = 2
		_:
			s.hex_range = 1
	s._recalculate_stats(true)
	return s


static func from_enemy(data: EnemyData, p_lane: int, p_x: float, p_z: float = 0.0, hp_mult: float = 1.0, atk_mult: float = 1.0) -> UnitStatsRuntime:
	var s := UnitStatsRuntime.new()
	s.unit_id = data.id
	s.display_name = data.display_name
	s.is_enemy = true
	s.lane_index = p_lane
	s.x = p_x
	s.z = p_z
	s.deploy_x = p_x
	s.deploy_z = p_z
	s.base_max_hp = data.max_hp * hp_mult
	s.base_attack = data.attack * atk_mult
	s.max_hp = s.base_max_hp
	s.hp = s.base_max_hp
	s.attack = s.base_attack
	s.attack_range = data.attack_range
	s.attack_interval = data.attack_interval
	s.move_speed = data.move_speed
	s.hex_cell = HexGrid.find_nearest_cell(Vector3(p_x, 0.0, p_z), 0, HexGrid.ROWS - 1)
	if data.id == "goblin_archer" or data.id == "poison_archer":
		s.hex_range = 4
	elif data.id == "goblin_mage" or data.id == "goblin_shaman" or data.id == "dark_priest":
		s.hex_range = 3
	else:
		s.hex_range = 1
	if data.id == "shield_orc":
		s.dmg_reduction = 0.30
	elif data.id == "frost_knight":
		s.dmg_reduction = 0.18
		s.slow_on_hit = 0.25
	elif data.id == "boss_orc":
		s.dmg_reduction = 0.20
	return s


func is_alive() -> bool:
	return hp > 0.0


func hp_ratio() -> float:
	return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)


func take_damage(amount: float) -> float:
	var actual: float = minf(hp, maxf(0.0, amount))
	hp = maxf(0.0, hp - actual)
	return actual


func heal(amount: float) -> float:
	if not is_alive():
		return 0.0
	var actual: float = minf(max_hp - hp, maxf(0.0, amount))
	hp = minf(max_hp, hp + actual)
	return actual


func upgrade_star_and_heal(orb_count: int, new_tier: GameConstants.SpawnTier) -> void:
	if not is_alive():
		return
	var was_full_hp: bool = (hp >= max_hp - 0.1)
	var star_gain: int = 1
	if orb_count >= 5:
		star_gain = 3
	elif orb_count == 4:
		star_gain = 2
	stars = mini(5, stars + star_gain)
	if int(new_tier) > int(tier):
		tier = new_tier
	_recalculate_stats(false)
	hp = max_hp if was_full_hp else minf(hp, max_hp)


func apply_skyfall_buff(orb_count: int) -> void:
	if not is_alive():
		return
	var bonus: float = 0.15
	if orb_count >= 5:
		bonus = 0.35
	elif orb_count == 4:
		bonus = 0.25
	attack *= (1.0 + bonus)
	var hp_gain: float = max_hp * bonus
	max_hp += hp_gain
	hp = minf(max_hp, hp + hp_gain)


func can_merge_with(other: UnitStatsRuntime) -> bool:
	if other == null or is_enemy or other.is_enemy:
		return false
	if class_type != other.class_type:
		return false
	if stars != other.stars:
		return false
	return stars < 5


func merge_with(other: UnitStatsRuntime) -> bool:
	if not can_merge_with(other):
		return false
	stars = mini(5, stars + 1)
	# Always retain skill if either merged unit has one
	has_skill = has_skill or other.has_skill
	if int(other.tier) > int(tier):
		tier = other.tier
	_recalculate_stats(true)
	return true


func set_level(new_level: int) -> void:
	var old_max: float = max_hp
	level = maxi(1, new_level)
	stars = clampi(1 + int((level - 1) / 3), 1, 5)
	_recalculate_stats(false)
	var hp_gain: float = maxf(0.0, max_hp - old_max)
	if old_max <= 1.0 or hp >= old_max - 0.1:
		hp = max_hp
	else:
		hp = minf(max_hp, hp + hp_gain)


func can_evolve() -> bool:
	if is_enemy:
		return false
	if level >= 10 and evolution_tier == 0:
		return true
	if level >= 20 and evolution_tier == 1:
		return true
	return false


func apply_evolution(branch: Dictionary) -> void:
	if branch.is_empty():
		return
	var new_id: String = str(branch.get("id", ""))
	if evolution_tier == 0:
		evolution_tier = 1
		tier2_evolution_id = new_id
	elif evolution_tier == 1:
		evolution_tier = 2
	evolution_id = new_id
	evolution_name = str(branch.get("name", ""))
	var hp_m: float = float(branch.get("hp_mult", 1.0))
	var atk_m: float = float(branch.get("atk_mult", 1.0))
	var aspd_m: float = float(branch.get("aspd_mult", 1.0))
	var crit_b: float = float(branch.get("crit_bonus", 0.0))
	var range_b: int = int(branch.get("range_bonus", 0))
	dmg_reduction = clampf(dmg_reduction + float(branch.get("dmg_reduction", 0.0)), 0.0, 0.72)
	unit_lifesteal += float(branch.get("lifesteal", 0.0))
	unit_thorns += float(branch.get("thorns", 0.0))
	unit_regen_pct += float(branch.get("regen_pct", 0.0))
	gear_cd_red = minf(0.55, gear_cd_red + float(branch.get("cd_red", 0.0)))
	slow_on_hit = maxf(slow_on_hit, float(branch.get("slow_on_hit", 0.0)))
	bonus_strike_mult += float(branch.get("bonus_strike", 0.0))
	if bool(branch.get("aoe_heal", false)):
		aoe_heal = true
	if bool(branch.get("smite_on_heal", false)):
		smite_on_heal = true

	base_max_hp *= hp_m
	base_attack *= atk_m
	if aspd_m > 0.0:
		attack_interval = maxf(0.24, attack_interval / aspd_m)
	crit_chance = clampf(crit_chance + crit_b, 0.0, 0.95)
	hex_range += range_b
	_recalculate_stats(true)


func can_equip_more() -> bool:
	return not is_enemy and equipped_items.size() < EquipmentCatalog.MAX_SLOTS_PER_UNIT


func equip_item(item: Dictionary) -> bool:
	if not can_equip_more() or item.is_empty():
		return false
	var old_max: float = max_hp
	equipped_items.append(item)
	_recalculate_stats(false)
	hp = minf(max_hp, hp + maxf(0.0, max_hp - old_max))
	return true


func pop_all_equipment() -> Array[Dictionary]:
	var dropped: Array[Dictionary] = equipped_items.duplicate()
	equipped_items.clear()
	_recalculate_stats(false)
	return dropped


func _recalculate_stats(full_heal: bool) -> void:
	var tier_hp_mult: float = 1.0
	var tier_atk_mult: float = 1.0
	match tier:
		GameConstants.SpawnTier.ELITE:
			tier_hp_mult = 1.15
			tier_atk_mult = 1.12
		GameConstants.SpawnTier.HERO:
			tier_hp_mult = 1.35
			tier_atk_mult = 1.25

	# Sum bonuses from up to 3 equipped gear items
	var g_atk_pct: float = 0.0
	var g_hp_pct: float = 0.0
	var g_dmg_red: float = 0.0
	var g_aspd: float = 0.0
	var g_move: float = 0.0
	var g_crit: float = 0.0
	var g_cd: float = 0.0
	var g_thorns: float = 0.0
	var g_ls: float = 0.0
	var g_regen: float = 0.0
	for it: Dictionary in equipped_items:
		g_atk_pct += float(it.get("atk_pct", 0.0))
		g_hp_pct += float(it.get("hp_pct", 0.0))
		g_dmg_red += float(it.get("dmg_red", 0.0))
		g_aspd += float(it.get("aspd_pct", 0.0))
		g_move += float(it.get("move_pct", 0.0))
		g_crit += float(it.get("crit", 0.0))
		g_cd += float(it.get("cd_red", 0.0))
		g_thorns += float(it.get("thorns", 0.0))
		g_ls += float(it.get("lifesteal", 0.0))
		g_regen += float(it.get("regen_pct", 0.0))

	gear_crit_bonus = g_crit
	gear_aspd_bonus = g_aspd
	gear_move_bonus = g_move
	gear_cd_red = g_cd
	gear_thorns = g_thorns
	gear_regen_pct = g_regen
	# Keep total reduction/lifesteal additive cleanly by tracking base vs gear via clamped update
	dmg_reduction = clampf(g_dmg_red, 0.0, 0.70) if evolution_id == "" else clampf(dmg_reduction, g_dmg_red, 0.70)
	if g_ls > 0.0:
		unit_lifesteal = maxf(unit_lifesteal, g_ls)

	# +8% HP & Attack per Level above Lv.1 (braked power curve for 3-wave Spire climbs)
	var lv_mult: float = 1.0 + 0.08 * float(maxi(0, level - 1))
	max_hp = base_max_hp * tier_hp_mult * lv_mult * (1.0 + g_hp_pct)
	attack = base_attack * tier_atk_mult * lv_mult * (1.0 + g_atk_pct)
	if full_heal:
		hp = max_hp
