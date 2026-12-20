class_name EquipmentCatalog
extends RefCounted

## 10 equippable Gear items. Each unit can hold up to 3 items.

const MAX_SLOTS_PER_UNIT: int = 3

static func get_all() -> Array[Dictionary]:
	return [
		{
			"id": "iron_sword",
			"name": "鐵鋼長劍",
			"desc": "攻擊力 +18%",
			"color": Color(0.86, 0.42, 0.34, 1.0),
			"icon": "⚔",
			"atk_pct": 0.18,
		},
		{
			"id": "dragon_armor",
			"name": "龍鱗重甲",
			"desc": "減傷 +15%｜最大生命 +18%",
			"color": Color(0.42, 0.68, 0.92, 1.0),
			"icon": "🛡",
			"dmg_red": 0.15,
			"hp_pct": 0.18,
		},
		{
			"id": "gale_boots",
			"name": "疾風戰靴",
			"desc": "移速 +35%｜攻速 +12%",
			"color": Color(0.36, 0.92, 0.72, 1.0),
			"icon": "👢",
			"move_pct": 0.35,
			"aspd_pct": 0.12,
		},
		{
			"id": "keen_bow",
			"name": "精準短弓",
			"desc": "暴擊率 +18%｜攻擊力 +8%",
			"color": Color(0.56, 0.90, 0.34, 1.0),
			"icon": "🏹",
			"crit": 0.18,
			"atk_pct": 0.08,
		},
		{
			"id": "berserk_axe",
			"name": "狂戰巨斧",
			"desc": "攻擊力 +30%｜攻速 -8%",
			"color": Color(0.95, 0.32, 0.24, 1.0),
			"icon": "🪓",
			"atk_pct": 0.30,
			"aspd_pct": -0.08,
		},
		{
			"id": "holy_amulet",
			"name": "聖光護符",
			"desc": "生命 +25%｜每3秒自癒 6%",
			"color": Color(1.0, 0.88, 0.42, 1.0),
			"icon": "✨",
			"hp_pct": 0.25,
			"regen_pct": 0.06,
		},
		{
			"id": "shadow_dagger",
			"name": "影舞匕首",
			"desc": "攻速 +28%｜暴擊 +10%",
			"color": Color(0.76, 0.44, 0.98, 1.0),
			"icon": "🗡",
			"aspd_pct": 0.28,
			"crit": 0.10,
		},
		{
			"id": "arcane_tome",
			"name": "奧術法典",
			"desc": "技能冷卻 -20%｜攻擊 +10%",
			"color": Color(0.38, 0.72, 1.0, 1.0),
			"icon": "📘",
			"cd_red": 0.20,
			"atk_pct": 0.10,
		},
		{
			"id": "thorn_shield",
			"name": "荊棘盾牌",
			"desc": "減傷 +12%｜反傷 +40%",
			"color": Color(0.72, 0.82, 0.46, 1.0),
			"icon": "🔰",
			"dmg_red": 0.12,
			"thorns": 0.40,
		},
		{
			"id": "blood_ring",
			"name": "血族指環",
			"desc": "吸血 +18%｜攻擊 +10%",
			"color": Color(0.92, 0.24, 0.48, 1.0),
			"icon": "💍",
			"lifesteal": 0.18,
			"atk_pct": 0.10,
		},
	]


static func get_by_id(item_id: String) -> Dictionary:
	for item: Dictionary in get_all():
		if str(item["id"]) == item_id:
			return item
	return {}
