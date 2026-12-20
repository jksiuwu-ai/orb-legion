class_name RelicCatalog
extends RefCounted

## 10 permanent Relics for the Slay the Spire climb mode.

static func get_all() -> Array[Dictionary]:
	return [
		{
			"id": "hourglass",
			"name": "時光沙漏",
			"desc": "永久轉珠時間 +1.0 秒（可疊加）",
			"color": Color(0.98, 0.84, 0.36, 1.0),
			"icon": "⏳",
		},
		{
			"id": "war_horn",
			"name": "遠古號角",
			"desc": "最大出場人數 +1（上限 6 人）",
			"color": Color(0.96, 0.56, 0.24, 1.0),
			"icon": "📯",
		},
		{
			"id": "combo_badge",
			"name": "連擊徽章",
			"desc": "每次轉珠召喚額外 +1 Level",
			"color": Color(1.0, 0.90, 0.42, 1.0),
			"icon": "🏅",
		},
		{
			"id": "star_orb",
			"name": "星輝寶珠",
			"desc": "4 連珠即可解鎖 [技]（原需 5 連珠）",
			"color": Color(0.45, 0.88, 1.0, 1.0),
			"icon": "🔮",
		},
		{
			"id": "blood_chalice",
			"name": "吸血魔杯",
			"desc": "全隊造成傷害回復 12% 生命",
			"color": Color(0.94, 0.28, 0.44, 1.0),
			"icon": "🍷",
		},
		{
			"id": "guardian_idol",
			"name": "守護石像",
			"desc": "每 3 波結束全隊回復 20% 生命",
			"color": Color(0.42, 0.92, 0.58, 1.0),
			"icon": "🗿",
		},
		{
			"id": "thunder_totem",
			"name": "雷霆圖騰",
			"desc": "全隊攻擊速度 +15%",
			"color": Color(0.98, 0.92, 0.28, 1.0),
			"icon": "⚡",
		},
		{
			"id": "arcane_crystal",
			"name": "秘法水晶",
			"desc": "所有 [技] 技能冷卻 -15%",
			"color": Color(0.68, 0.48, 1.0, 1.0),
			"icon": "💎",
		},
		{
			"id": "war_amulet",
			"name": "戰神護符",
			"desc": "全隊技能傷害與治療 +25%",
			"color": Color(1.0, 0.46, 0.26, 1.0),
			"icon": "🛡",
		},
		{
			"id": "golden_dice",
			"name": "黃金骰子",
			"desc": "每過 3 波全隊額外攻防 +5%",
			"color": Color(1.0, 0.82, 0.22, 1.0),
			"icon": "🎲",
		},
		# --- 10 NEW UNIQUE RELICS ---
		{
			"id": "merchant_vip",
			"name": "商會金卡",
			"desc": "商店所有裝備固定降價至 75 G",
			"color": Color(1.0, 0.86, 0.32, 1.0),
			"icon": "🪙",
		},
		{
			"id": "lucky_coin",
			"name": "幸運銀幣",
			"desc": "每波勝利額外獲得 +20 G",
			"color": Color(0.84, 0.90, 0.98, 1.0),
			"icon": "🍀",
		},
		{
			"id": "obsidian_shield",
			"name": "黑曜磐石",
			"desc": "全隊永久減傷 +12%",
			"color": Color(0.46, 0.56, 0.72, 1.0),
			"icon": "🪨",
		},
		{
			"id": "phoenix_feather",
			"name": "不死鳥之羽",
			"desc": "每波首次陣亡隊員以 40% HP 原地復活",
			"color": Color(1.0, 0.44, 0.20, 1.0),
			"icon": "🪶",
		},
		{
			"id": "crimson_fang",
			"name": "猩紅利爪",
			"desc": "全隊暴擊率 +12%、暴擊傷害 +30%",
			"color": Color(0.96, 0.24, 0.32, 1.0),
			"icon": "🦷",
		},
		{
			"id": "titan_heart",
			"name": "泰坦之心",
			"desc": "全隊最大生命 +25%（立即生效）",
			"color": Color(0.94, 0.34, 0.52, 1.0),
			"icon": "❤",
		},
		{
			"id": "swift_banner",
			"name": "迅捷戰旗",
			"desc": "開戰前 5 秒全隊攻速 +35%、移速 +25%",
			"color": Color(0.32, 0.94, 0.72, 1.0),
			"icon": "🚩",
		},
		{
			"id": "thorns_crown",
			"name": "荊棘王冠",
			"desc": "全隊受擊時反彈 45% 傷害",
			"color": Color(0.76, 0.88, 0.38, 1.0),
			"icon": "👑",
		},
		{
			"id": "elixir_vial",
			"name": "生命靈藥",
			"desc": "每波休息回復額外 +10%（共 18%）",
			"color": Color(0.38, 0.98, 0.62, 1.0),
			"icon": "🧪",
		},
		{
			"id": "first_strike",
			"name": "先制雷印",
			"desc": "開戰瞬間對全體敵人劈落 12% 最大生命傷害",
			"color": Color(0.98, 0.92, 0.30, 1.0),
			"icon": "⚡",
		},
	]


static func get_by_id(relic_id: String) -> Dictionary:
	for r: Dictionary in get_all():
		if str(r["id"]) == relic_id:
			return r
	return {}
