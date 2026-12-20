class_name VfxEffectConfig
extends Resource

## Data-driven VFX configuration exposed via @export so every effect can be tuned & recolored
## without duplicating scenes.

@export var effect_id: String = "normal_attack"
@export var display_name: String = "普通攻擊"
@export var element_color: Color = Color(1.0, 0.48, 0.14, 1.0)
@export var core_color: Color = Color(1.0, 0.98, 0.90, 1.0)
@export var scale_mult: float = 1.0
@export var duration: float = 0.48
@export var spark_count: int = 16
@export var smoke_count: int = 6
@export var shake_strength: float = 5.0
@export var shake_duration: float = 0.12
@export var hitstop_ms: int = 40
@export var use_slash_arc: bool = true
@export var slash_count: int = 1
@export var arc_width_mult: float = 1.0
@export var use_shockwave: bool = false
@export var chromatic_intensity: float = 0.0
@export var trail_length: float = 92.0


static func element_palette(element_name: String) -> Dictionary:
	match element_name:
		"fire", "火":
			return {"main": Color(1.0, 0.42, 0.12, 1.0), "core": Color(1.0, 0.97, 0.80, 1.0), "label": "火"}
		"ice", "冰":
			return {"main": Color(0.28, 0.82, 1.0, 1.0), "core": Color(0.92, 0.99, 1.0, 1.0), "label": "冰"}
		"lightning", "雷":
			return {"main": Color(1.0, 0.90, 0.20, 1.0), "core": Color(1.0, 1.0, 0.95, 1.0), "label": "雷"}
		"dark", "暗":
			return {"main": Color(0.72, 0.26, 0.98, 1.0), "core": Color(0.98, 0.88, 1.0, 1.0), "label": "暗"}
		"light", "光":
			return {"main": Color(1.0, 0.86, 0.34, 1.0), "core": Color(1.0, 1.0, 0.96, 1.0), "label": "光"}
	return {"main": Color(1.0, 0.42, 0.12, 1.0), "core": Color(1.0, 0.97, 0.80, 1.0), "label": "火"}


static func make_preset(id: String) -> VfxEffectConfig:
	var c := VfxEffectConfig.new()
	c.effect_id = id
	match id:
		"normal_attack":
			# Reduced 50% so basic hits stay crisp & uncluttered in big brawls
			c.display_name = "普通攻擊"
			c.scale_mult = 0.62
			c.duration = 0.28
			c.spark_count = 8
			c.smoke_count = 2
			c.shake_strength = 2.0
			c.shake_duration = 0.07
			c.hitstop_ms = 0
			c.use_slash_arc = true
			c.slash_count = 1
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 48.0
		"warrior_basic":
			c.display_name = "戰士普攻"
			c.element_color = Color(1.0, 0.56, 0.18, 1.0)
			c.core_color = Color(1.0, 0.96, 0.82, 1.0)
			c.scale_mult = 0.64
			c.duration = 0.26
			c.spark_count = 8
			c.smoke_count = 2
			c.shake_strength = 2.2
			c.shake_duration = 0.08
			c.hitstop_ms = 0
			c.use_slash_arc = true
			c.slash_count = 1
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 46.0
		"warrior_skill":
			# Single massive heavy greatsword cleave + double ground shockwave + amber embers
			c.display_name = "戰士技能"
			c.element_color = Color(1.0, 0.58, 0.16, 1.0)
			c.core_color = Color(1.0, 0.96, 0.80, 1.0)
			c.scale_mult = 1.72
			c.duration = 0.62
			c.spark_count = 24
			c.smoke_count = 6
			c.shake_strength = 14.0
			c.shake_duration = 0.22
			c.hitstop_ms = 120
			c.use_slash_arc = true
			c.slash_count = 1
			c.arc_width_mult = 1.65
			c.use_shockwave = true
			c.chromatic_intensity = 0.72
			c.trail_length = 165.0
		"assassin_basic":
			c.display_name = "刺客普攻"
			c.element_color = Color(0.76, 0.28, 1.0, 1.0)
			c.core_color = Color(0.98, 0.90, 1.0, 1.0)
			c.scale_mult = 0.56
			c.duration = 0.22
			c.spark_count = 7
			c.smoke_count = 1
			c.shake_strength = 1.8
			c.shake_duration = 0.06
			c.hitstop_ms = 0
			c.use_slash_arc = true
			c.slash_count = 2
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 42.0
		"assassin_skill":
			# Razor-thin rapid criss-cross shadow cuts (zero shockwave, zero smoke)
			c.display_name = "刺客技能"
			c.element_color = Color(0.78, 0.24, 1.0, 1.0)
			c.core_color = Color(1.0, 0.90, 1.0, 1.0)
			c.scale_mult = 1.18
			c.duration = 0.34
			c.spark_count = 12
			c.smoke_count = 0
			c.shake_strength = 9.0
			c.shake_duration = 0.14
			c.hitstop_ms = 85
			c.use_slash_arc = true
			c.slash_count = 1
			c.arc_width_mult = 0.50
			c.use_shockwave = false
			c.chromatic_intensity = 0.58
			c.trail_length = 150.0
		"archer_impact_basic":
			c.display_name = "弓手普攻命中"
			c.element_color = Color(0.32, 0.96, 0.54, 1.0)
			c.core_color = Color(0.94, 1.0, 0.92, 1.0)
			c.scale_mult = 0.46
			c.duration = 0.22
			c.spark_count = 6
			c.smoke_count = 1
			c.shake_strength = 1.4
			c.shake_duration = 0.05
			c.hitstop_ms = 0
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 38.0
		"archer_skill":
			c.display_name = "弓手技能"
			c.element_color = Color(0.30, 0.98, 0.56, 1.0)
			c.core_color = Color(0.96, 1.0, 0.90, 1.0)
			c.scale_mult = 1.18
			c.duration = 0.52
			c.spark_count = 18
			c.smoke_count = 4
			c.shake_strength = 8.0
			c.shake_duration = 0.14
			c.hitstop_ms = 75
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = true
			c.chromatic_intensity = 0.42
			c.trail_length = 72.0
		"mage_impact_basic":
			c.display_name = "法師普攻命中"
			c.element_color = Color(0.28, 0.80, 1.0, 1.0)
			c.core_color = Color(0.92, 0.99, 1.0, 1.0)
			c.scale_mult = 0.52
			c.duration = 0.24
			c.spark_count = 7
			c.smoke_count = 2
			c.shake_strength = 1.8
			c.shake_duration = 0.06
			c.hitstop_ms = 0
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 0.0
		"mage_skill":
			# Unified Arcane Azure-Blue comet impact (matches Mage basic & charge sigil!)
			c.display_name = "法師技能"
			c.element_color = Color(0.24, 0.68, 1.0, 1.0)
			c.core_color = Color(0.90, 0.98, 1.0, 1.0)
			c.scale_mult = 1.72
			c.duration = 0.70
			c.spark_count = 30
			c.smoke_count = 10
			c.shake_strength = 16.0
			c.shake_duration = 0.24
			c.hitstop_ms = 135
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = true
			c.chromatic_intensity = 0.86
			c.trail_length = 0.0
		"enemy_basic":
			c.display_name = "敵人普攻"
			c.element_color = Color(0.96, 0.22, 0.22, 1.0)
			c.core_color = Color(1.0, 0.86, 0.82, 1.0)
			c.scale_mult = 0.48
			c.duration = 0.22
			c.spark_count = 6
			c.smoke_count = 1
			c.shake_strength = 1.5
			c.shake_duration = 0.05
			c.hitstop_ms = 0
			c.use_slash_arc = true
			c.slash_count = 1
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 34.0
		"boss_slam":
			c.display_name = "BOSS重擊"
			c.element_color = Color(1.0, 0.16, 0.24, 1.0)
			c.core_color = Color(1.0, 0.88, 0.68, 1.0)
			c.scale_mult = 1.85
			c.duration = 0.68
			c.spark_count = 26
			c.smoke_count = 10
			c.shake_strength = 15.0
			c.shake_duration = 0.24
			c.hitstop_ms = 90
			c.use_slash_arc = true
			c.slash_count = 2
			c.use_shockwave = true
			c.chromatic_intensity = 0.72
			c.trail_length = 120.0
		"crit_attack":
			# Restrained Plan A crit profile (kept lean so Skills stay unmistakably stronger)
			c.display_name = "暴擊"
			c.element_color = Color(1.0, 0.16, 0.18, 1.0)
			c.core_color = Color(1.0, 0.96, 0.92, 1.0)
			c.scale_mult = 0.78
			c.duration = 0.24
			c.spark_count = 7
			c.smoke_count = 0
			c.shake_strength = 3.5
			c.shake_duration = 0.09
			c.hitstop_ms = 25
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 0.0
		"skill_hit":
			c.display_name = "技能命中"
			c.scale_mult = 1.65
			c.duration = 0.68
			c.spark_count = 28
			c.smoke_count = 10
			c.shake_strength = 16.0
			c.shake_duration = 0.24
			c.hitstop_ms = 145
			c.use_slash_arc = true
			c.slash_count = 3
			c.use_shockwave = true
			c.chromatic_intensity = 0.92
			c.trail_length = 152.0
		"death":
			# Restrained ash-dissolve profile (no explosion ring, no shake, no chroma)
			c.display_name = "死亡消散"
			c.scale_mult = 0.65
			c.duration = 0.56
			c.spark_count = 6
			c.smoke_count = 4
			c.shake_strength = 0.0
			c.shake_duration = 0.0
			c.hitstop_ms = 0
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = false
			c.chromatic_intensity = 0.0
			c.trail_length = 0.0
		"heal":
			c.display_name = "治療"
			c.scale_mult = 1.20
			c.duration = 0.60
			c.spark_count = 16
			c.smoke_count = 4
			c.shake_strength = 0.0
			c.shake_duration = 0.0
			c.hitstop_ms = 0
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = true
			c.chromatic_intensity = 0.0
			c.trail_length = 0.0
		"shield":
			c.display_name = "護盾"
			c.scale_mult = 1.32
			c.duration = 0.56
			c.spark_count = 12
			c.smoke_count = 3
			c.shake_strength = 2.0
			c.shake_duration = 0.08
			c.hitstop_ms = 0
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = true
			c.chromatic_intensity = 0.0
			c.trail_length = 0.0
		"card_reveal":
			c.display_name = "抽卡揭曉"
			c.scale_mult = 1.55
			c.duration = 0.65
			c.spark_count = 24
			c.smoke_count = 6
			c.shake_strength = 6.0
			c.shake_duration = 0.14
			c.hitstop_ms = 0
			c.use_slash_arc = false
			c.slash_count = 0
			c.use_shockwave = true
			c.chromatic_intensity = 0.45
			c.trail_length = 0.0
		"slot_win":
			c.display_name = "老虎機中獎"
			c.scale_mult = 1.50
			c.duration = 0.66
			c.spark_count = 26
			c.smoke_count = 5
			c.shake_strength = 9.0
			c.shake_duration = 0.18
			c.hitstop_ms = 0
			c.use_slash_arc = true
			c.slash_count = 1
			c.use_shockwave = true
			c.chromatic_intensity = 0.52
			c.trail_length = 110.0
		"jackpot":
			c.display_name = "Jackpot"
			c.scale_mult = 2.05
			c.duration = 0.85
			c.spark_count = 36
			c.smoke_count = 10
			c.shake_strength = 18.0
			c.shake_duration = 0.30
			c.hitstop_ms = 0
			c.use_slash_arc = true
			c.slash_count = 2
			c.use_shockwave = true
			c.chromatic_intensity = 0.90
			c.trail_length = 165.0
	return c
