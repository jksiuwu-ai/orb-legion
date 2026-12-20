class_name EvolutionCatalog
extends RefCounted

## Defines 2 evolution branches per class, unlocked at Level 10+.

static func get_branches(class_type: GameConstants.ClassType) -> Array[Dictionary]:
	match class_type:
		GameConstants.ClassType.WARRIOR:
			return [
				{
					"id": "paladin",
					"name": "聖騎士",
					"desc": "最大生命 +60%、受傷 -25%",
					"color": Color(0.95, 0.85, 0.42, 1.0),
					"hp_mult": 1.60,
					"atk_mult": 1.15,
					"dmg_reduction": 0.25,
				},
				{
					"id": "berserker",
					"name": "狂戰士",
					"desc": "攻擊 +65%、攻速 +25%、吸血 +20%",
					"color": Color(0.96, 0.36, 0.28, 1.0),
					"atk_mult": 1.65,
					"aspd_mult": 1.25,
					"lifesteal": 0.20,
				},
			]
		GameConstants.ClassType.ASSASSIN:
			return [
				{
					"id": "shadow_dancer",
					"name": "影舞者",
					"desc": "暴擊 +30%、攻速 +30%",
					"color": Color(0.76, 0.42, 0.96, 1.0),
					"atk_mult": 1.20,
					"crit_bonus": 0.30,
					"aspd_mult": 1.30,
				},
				{
					"id": "nightblade",
					"name": "夜刃",
					"desc": "攻擊 +45%、額外追擊 70% 傷害",
					"color": Color(0.48, 0.28, 0.88, 1.0),
					"atk_mult": 1.45,
					"bonus_strike": 0.70,
				},
			]
		GameConstants.ClassType.ARCHER:
			return [
				{
					"id": "wind_ranger",
					"name": "風行遊俠",
					"desc": "攻速 +40%、射程 +1",
					"color": Color(0.38, 0.92, 0.54, 1.0),
					"atk_mult": 1.20,
					"aspd_mult": 1.40,
					"range_bonus": 1,
				},
				{
					"id": "demon_sniper",
					"name": "獵魔狙擊",
					"desc": "攻擊 +60%、暴擊 +20%",
					"color": Color(0.95, 0.68, 0.26, 1.0),
					"atk_mult": 1.60,
					"crit_bonus": 0.20,
				},
			]
		GameConstants.ClassType.MAGE:
			return [
				{
					"id": "pyromancer",
					"name": "熾焰魔導",
					"desc": "攻擊與技能傷害 +65%",
					"color": Color(1.0, 0.44, 0.22, 1.0),
					"atk_mult": 1.65,
				},
				{
					"id": "frost_sage",
					"name": "冰霜賢者",
					"desc": "攻擊 +40%、命中敵人減速 30%",
					"color": Color(0.38, 0.82, 1.0, 1.0),
					"atk_mult": 1.40,
					"slow_on_hit": 0.30,
				},
			]
		GameConstants.ClassType.PRIEST:
			return [
				{
					"id": "high_priest",
					"name": "大祭司",
					"desc": "治療量 +70%、技能升級為全體治療",
					"color": Color(1.0, 0.92, 0.54, 1.0),
					"atk_mult": 1.70,
					"aoe_heal": true,
				},
				{
					"id": "inquisitor",
					"name": "審判神官",
					"desc": "攻擊 +55%、治療時懲擊最近敵人",
					"color": Color(0.96, 0.72, 0.34, 1.0),
					"atk_mult": 1.55,
					"smite_on_heal": true,
				},
			]
		_:
			return []


## Tier-3 evolution branches (20 total: 2 per each of the 10 Tier-2 classes), unlocked at Level 20+.
static func get_tier3_branches(tier2_id: String) -> Array[Dictionary]:
	match tier2_id:
		"paladin":
			return [
				{
					"id": "seraph_aegis",
					"name": "熾天聖盾",
					"desc": "最大生命 +55%、減傷 +20%",
					"color": Color(1.0, 0.90, 0.48, 1.0),
					"hp_mult": 1.55,
					"atk_mult": 1.15,
					"dmg_reduction": 0.20,
				},
				{
					"id": "judgment_knight",
					"name": "裁決騎士",
					"desc": "攻擊 +55%、受擊反彈 +50%",
					"color": Color(1.0, 0.68, 0.28, 1.0),
					"hp_mult": 1.25,
					"atk_mult": 1.55,
					"thorns": 0.50,
				},
			]
		"berserker":
			return [
				{
					"id": "blood_warlord",
					"name": "血獄戰神",
					"desc": "攻擊 +65%、吸血 +20%",
					"color": Color(0.98, 0.24, 0.28, 1.0),
					"atk_mult": 1.65,
					"lifesteal": 0.20,
				},
				{
					"id": "ruin_emperor",
					"name": "破滅鬥皇",
					"desc": "攻擊 +50%、暴擊 +25%、攻速 +20%",
					"color": Color(1.0, 0.44, 0.16, 1.0),
					"atk_mult": 1.50,
					"crit_bonus": 0.25,
					"aspd_mult": 1.20,
				},
			]
		"shadow_dancer":
			return [
				{
					"id": "void_phantom",
					"name": "虛空幻刃",
					"desc": "暴擊 +30%、攻速 +35%",
					"color": Color(0.84, 0.34, 1.0, 1.0),
					"atk_mult": 1.25,
					"crit_bonus": 0.30,
					"aspd_mult": 1.35,
				},
				{
					"id": "phantom_executioner",
					"name": "幽影絕殺",
					"desc": "攻擊 +55%、額外追擊 +60%",
					"color": Color(0.68, 0.22, 0.96, 1.0),
					"atk_mult": 1.55,
					"bonus_strike": 0.60,
				},
			]
		"nightblade":
			return [
				{
					"id": "asura_reaper",
					"name": "修羅死神",
					"desc": "攻擊 +60%、額外追擊再 +65%",
					"color": Color(0.58, 0.18, 0.88, 1.0),
					"atk_mult": 1.60,
					"bonus_strike": 0.65,
				},
				{
					"id": "crimson_shade",
					"name": "嗜血暗影",
					"desc": "攻擊 +45%、吸血 +25%、攻速 +20%",
					"color": Color(0.92, 0.22, 0.56, 1.0),
					"atk_mult": 1.45,
					"lifesteal": 0.25,
					"aspd_mult": 1.20,
				},
			]
		"wind_ranger":
			return [
				{
					"id": "tempest_archer",
					"name": "颶風神射",
					"desc": "攻速 +45%、射程 +1",
					"color": Color(0.26, 0.98, 0.64, 1.0),
					"atk_mult": 1.25,
					"aspd_mult": 1.45,
					"range_bonus": 1,
				},
				{
					"id": "emerald_hawkeye",
					"name": "蒼翠鷹眼",
					"desc": "攻擊 +55%、暴擊 +25%",
					"color": Color(0.46, 0.96, 0.34, 1.0),
					"atk_mult": 1.55,
					"crit_bonus": 0.25,
				},
			]
		"demon_sniper":
			return [
				{
					"id": "dawn_starbow",
					"name": "破曉星弓",
					"desc": "攻擊 +70%、暴擊 +20%",
					"color": Color(1.0, 0.78, 0.28, 1.0),
					"atk_mult": 1.70,
					"crit_bonus": 0.20,
				},
				{
					"id": "thunder_hunter",
					"name": "雷霆狩獵",
					"desc": "攻擊 +45%、攻速 +30%、減速 25%",
					"color": Color(0.98, 0.92, 0.30, 1.0),
					"atk_mult": 1.45,
					"aspd_mult": 1.30,
					"slow_on_hit": 0.25,
				},
			]
		"pyromancer":
			return [
				{
					"id": "solar_archmage",
					"name": "炎帝天尊",
					"desc": "攻擊 +75%、技能威力 +35%",
					"color": Color(1.0, 0.42, 0.16, 1.0),
					"atk_mult": 1.75,
					"skill_bonus": 0.35,
				},
				{
					"id": "corona_caster",
					"name": "日冕術師",
					"desc": "攻擊 +50%、技能冷卻 -22%",
					"color": Color(1.0, 0.68, 0.24, 1.0),
					"atk_mult": 1.50,
					"cd_red": 0.22,
				},
			]
		"frost_sage":
			return [
				{
					"id": "glacier_empress",
					"name": "極寒女皇",
					"desc": "攻擊 +45%、命中強效減速 45%",
					"color": Color(0.28, 0.86, 1.0, 1.0),
					"atk_mult": 1.45,
					"slow_on_hit": 0.45,
				},
				{
					"id": "astral_frost",
					"name": "星霜法聖",
					"desc": "攻擊 +55%、最大生命 +35%、減傷 +15%",
					"color": Color(0.46, 0.72, 1.0, 1.0),
					"atk_mult": 1.55,
					"hp_mult": 1.35,
					"dmg_reduction": 0.15,
				},
			]
		"high_priest":
			return [
				{
					"id": "sanctuary_angel",
					"name": "聖域天女",
					"desc": "治療 +70%、每3秒自癒 6%",
					"color": Color(1.0, 0.96, 0.64, 1.0),
					"atk_mult": 1.70,
					"regen_pct": 0.06,
				},
				{
					"id": "radiant_bishop",
					"name": "光輝主教",
					"desc": "治療 +50%、生命 +45%、減傷 +15%",
					"color": Color(0.98, 0.86, 0.44, 1.0),
					"atk_mult": 1.50,
					"hp_mult": 1.45,
					"dmg_reduction": 0.15,
				},
			]
		"inquisitor":
			return [
				{
					"id": "divine_punisher",
					"name": "天罰執行者",
					"desc": "攻擊 +65%、暴擊 +20%",
					"color": Color(1.0, 0.62, 0.24, 1.0),
					"atk_mult": 1.65,
					"crit_bonus": 0.20,
				},
				{
					"id": "dawn_seraph",
					"name": "黎明聖使",
					"desc": "攻擊 +45%、升級為全體治療",
					"color": Color(1.0, 0.88, 0.56, 1.0),
					"atk_mult": 1.45,
					"aoe_heal": true,
				},
			]
		_:
			return []
