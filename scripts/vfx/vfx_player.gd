class_name VfxPlayer
extends CanvasLayer

## Shared pooled VFX manager supporting:
##   - Screen-space impact playback (normal_attack / crit_attack / skill_hit)
##   - Element color presets (fire / ice / lightning / dark / light)
##   - Zero-churn object pooling (auto-recycles finished nodes)
##   - Safe real-time hitstop (always restores Engine.time_scale cleanly)
##   - Camera/container shake + brief edge Chromatic Aberration pulse

const CHROMA_SHADER: Shader = preload("res://assets/shaders/screen_chromatic_aberration.gdshader")
const INITIAL_POOL_SIZE: int = 8
const MAX_POOL_SIZE: int = 24

var _fx_root: Control
var _chroma_rect: ColorRect
var _chroma_mat: ShaderMaterial
var _pool: Array[VfxImpactFx] = []
var _active: Array[VfxImpactFx] = []
var _proj_pool: Array[VfxProjectileFx] = []
var _proj_active: Array[VfxProjectileFx] = []
var _pillar_pool: Array[VfxPillarFx] = []
var _pillar_active: Array[VfxPillarFx] = []
var _crit_pool: Array[VfxCritMarkFx] = []
var _crit_active: Array[VfxCritMarkFx] = []
var _charge_pool: Array[VfxChargeFx] = []
var _charge_active: Array[VfxChargeFx] = []
var _shake_target: Node2D = null
var _shake_target_orig_pos: Vector2 = Vector2.ZERO
var _shake_time: float = 0.0
var _shake_dur: float = 0.1
var _shake_strength: float = 0.0
var _hitstop_end_ms: int = 0
var _hitstop_cd_end_ms: int = 0
var _base_time_scale: float = 1.0
var _chroma_tween: Tween = null


func _ready() -> void:
	layer = 50
	_fx_root = Control.new()
	_fx_root.name = "VfxRoot"
	_fx_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_root)

	# Full-screen lightweight edge chromatic aberration pulse overlay
	_chroma_rect = ColorRect.new()
	_chroma_rect.name = "ChromaticOverlay"
	_chroma_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chroma_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chroma_mat = ShaderMaterial.new()
	_chroma_mat.shader = CHROMA_SHADER
	_chroma_mat.set_shader_parameter("intensity", 0.0)
	_chroma_rect.material = _chroma_mat
	add_child(_chroma_rect)

	for _i in range(INITIAL_POOL_SIZE):
		_pool.append(_create_fx_instance())
	for _i in range(6):
		_proj_pool.append(_create_proj_instance())
	for _i in range(4):
		_pillar_pool.append(_create_pillar_instance())
	for _i in range(6):
		_crit_pool.append(_create_crit_instance())
	for _i in range(4):
		_charge_pool.append(_create_charge_instance())


func set_shake_target_2d(node: Node2D) -> void:
	_shake_target = node
	if is_instance_valid(node):
		_shake_target_orig_pos = node.position


func set_base_time_scale(ts: float) -> void:
	_base_time_scale = maxf(0.1, ts)
	if _hitstop_end_ms == 0:
		Engine.time_scale = _base_time_scale


func get_active_count() -> int:
	return _active.size() + _proj_active.size() + _pillar_active.size() + _crit_active.size() + _charge_active.size()


func get_pool_count() -> int:
	return _pool.size() + _proj_pool.size() + _pillar_pool.size() + _crit_pool.size() + _charge_pool.size()


func play_impact(effect_id: String, screen_pos: Vector2, direction: Vector2 = Vector2.RIGHT, element_name: String = "fire", override_scale: float = 1.0, enable_hitstop: bool = true) -> void:
	if effect_id == "crit_attack":
		play_crit_mark(screen_pos, override_scale, enable_hitstop)
		return
	var cfg: VfxEffectConfig = VfxEffectConfig.make_preset(effect_id)
	var pal: Dictionary = VfxEffectConfig.element_palette(element_name)
	cfg.element_color = pal["main"]
	cfg.core_color = pal["core"]
	play_config(cfg, screen_pos, direction, override_scale, enable_hitstop)


func play_config(cfg: VfxEffectConfig, screen_pos: Vector2, direction: Vector2 = Vector2.RIGHT, override_scale: float = 1.0, enable_hitstop: bool = true) -> void:
	var fx: VfxImpactFx = _acquire_fx()
	fx.play(screen_pos, direction, cfg, override_scale)
	if cfg.shake_strength > 0.0:
		trigger_shake(cfg.shake_strength, cfg.shake_duration)
	if cfg.chromatic_intensity > 0.01:
		trigger_chromatic_pulse(cfg.chromatic_intensity, cfg.element_color, clampf(cfg.duration * 0.45, 0.14, 0.28))
	if enable_hitstop and cfg.hitstop_ms > 0:
		trigger_hitstop(cfg.hitstop_ms)


func play_heal(screen_pos: Vector2, scale_mult: float = 1.0) -> void:
	var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("heal")
	cfg.element_color = Color(0.28, 0.98, 0.56, 1.0)
	cfg.core_color = Color(0.94, 1.0, 0.86, 1.0)
	play_config(cfg, screen_pos, Vector2.UP, scale_mult, false)


func play_shield(screen_pos: Vector2, scale_mult: float = 1.0) -> void:
	var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("shield")
	cfg.element_color = Color(0.38, 0.82, 1.0, 1.0)
	cfg.core_color = Color(0.95, 0.99, 1.0, 1.0)
	play_config(cfg, screen_pos, Vector2.UP, scale_mult, false)


func play_death(screen_pos: Vector2, element_name: String = "dark", scale_mult: float = 1.0, is_boss: bool = false) -> void:
	if is_boss:
		# BOSS / Mini-BOSS death: dramatic fiery dissolve burst + gentle shake
		var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("boss_slam")
		cfg.element_color = Color(1.0, 0.34, 0.14, 1.0)
		cfg.core_color = Color(1.0, 0.94, 0.78, 1.0)
		cfg.shake_strength = 8.0
		cfg.hitstop_ms = 0
		cfg.chromatic_intensity = 0.35
		play_config(cfg, screen_pos, Vector2.UP, scale_mult, false)
		return
	# Normal unit death: pure gentle rising ash/ember motes — NO flash, NO shockwave ring, NO shake, NO chroma!
	var p: VfxPillarFx = _acquire_pillar()
	var pal: Dictionary = VfxEffectConfig.element_palette(element_name)
	var main_c: Color = pal["main"].lerp(Color(0.55, 0.50, 0.62, 1.0), 0.55)
	var core_c := Color(0.95, 0.92, 0.98, 0.92)
	p.play(screen_pos + Vector2(0.0, 18.0), main_c, core_c, 0.65 * scale_mult, 0.62, false, 7, false)


func play_card_reveal(screen_pos: Vector2, accent_color: Color = Color(1.0, 0.86, 0.34, 1.0)) -> void:
	var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("card_reveal")
	cfg.element_color = accent_color
	cfg.core_color = Color(1.0, 0.99, 0.92, 1.0)
	play_config(cfg, screen_pos, Vector2.UP, 1.0, false)


func play_jackpot(screen_pos: Vector2) -> void:
	var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("jackpot")
	cfg.element_color = Color(1.0, 0.84, 0.22, 1.0)
	cfg.core_color = Color(1.0, 1.0, 0.96, 1.0)
	play_config(cfg, screen_pos, Vector2.RIGHT, 1.0, false)


func play_star_burst(screen_pos: Vector2) -> void:
	var p: VfxPillarFx = _acquire_pillar()
	p.play(screen_pos + Vector2(0.0, 26.0), Color(1.0, 0.86, 0.24, 1.0), Color(1.0, 0.98, 0.86, 1.0), 1.15, 0.56, true, 16)


func play_buff_burst(screen_pos: Vector2, color: Color = Color(0.36, 0.94, 0.64, 1.0)) -> void:
	var p: VfxPillarFx = _acquire_pillar()
	p.play(screen_pos + Vector2(0.0, 22.0), color, Color(0.95, 1.0, 0.94, 1.0), 0.90, 0.45, false, 10)


func play_crit_mark(screen_pos: Vector2, scale_mult: float = 1.0, enable_hitstop: bool = true) -> void:
	var fx: VfxCritMarkFx = _acquire_crit()
	fx.play(screen_pos, scale_mult)
	trigger_shake(3.5, 0.09)
	if enable_hitstop:
		trigger_hitstop(25)


func play_class_charge(cls_type: GameConstants.ClassType, screen_pos: Vector2, scale_mult: float = 1.0) -> void:
	var fx: VfxChargeFx = _acquire_charge()
	fx.play(cls_type, screen_pos, scale_mult)


func play_class_basic(cls_type: GameConstants.ClassType, from_pos: Vector2, to_pos: Vector2, is_crit: bool = false) -> void:
	# Always play the class's restrained basic attack; crits overlay a crisp crimson X mark (Plan A)
	var dir: Vector2 = (to_pos - from_pos).normalized() if (to_pos - from_pos).length_squared() > 1.0 else Vector2.LEFT
	var crit_boost: float = 1.10 if is_crit else 1.0
	match cls_type:
		GameConstants.ClassType.WARRIOR:
			var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("warrior_basic")
			play_config(cfg, to_pos, dir, 1.0, false)
			if is_crit:
				play_crit_mark(to_pos, 1.0, true)
		GameConstants.ClassType.ASSASSIN:
			var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("assassin_basic")
			play_config(cfg, to_pos, dir, 1.0, false)
			if is_crit:
				play_crit_mark(to_pos, 1.0, true)
		GameConstants.ClassType.ARCHER:
			var proj: VfxProjectileFx = _acquire_proj()
			var main_c := Color(0.32, 0.96, 0.54, 1.0)
			var core_c := Color(0.94, 1.0, 0.92, 1.0)
			proj.play(from_pos, to_pos, main_c, core_c, "arrow", 0.85 * crit_boost, 0.14, 14.0, func(hit_p: Vector2) -> void:
				var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("archer_impact_basic")
				cfg.element_color = main_c
				cfg.core_color = core_c
				play_config(cfg, hit_p, dir, 1.0, false)
				if is_crit:
					play_crit_mark(hit_p, 1.0, true)
			)
		GameConstants.ClassType.MAGE:
			var proj: VfxProjectileFx = _acquire_proj()
			var main_c := Color(0.28, 0.80, 1.0, 1.0)
			var core_c := Color(0.92, 0.99, 1.0, 1.0)
			proj.play(from_pos, to_pos, main_c, core_c, "orb", 0.78 * crit_boost, 0.20, 44.0, func(hit_p: Vector2) -> void:
				var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("mage_impact_basic")
				cfg.element_color = main_c
				cfg.core_color = core_c
				play_config(cfg, hit_p, dir, 1.0, false)
				if is_crit:
					play_crit_mark(hit_p, 1.0, true)
			)
		GameConstants.ClassType.PRIEST:
			# Gentle compact rising heal motes (50% reduced visual weight, no towering beam)
			var p: VfxPillarFx = _acquire_pillar()
			p.play(to_pos + Vector2(0.0, 26.0), Color(0.45, 0.98, 0.62, 1.0), Color(1.0, 0.98, 0.82, 1.0), 0.58, 0.42, false, 6)


func play_class_skill(cls_type: GameConstants.ClassType, _from_pos: Vector2, to_pos: Vector2, is_primary: bool = true) -> void:
	var dir := Vector2(-1.0, -0.25).normalized()
	match cls_type:
		GameConstants.ClassType.WARRIOR:
			# Single massive heavy greatsword cleave + ground amber shockwave ring (zero vertical beam)
			var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("warrior_skill")
			if not is_primary:
				cfg.shake_strength = 0.0; cfg.chromatic_intensity = 0.0; cfg.hitstop_ms = 0
			play_config(cfg, to_pos, dir, 1.0 if is_primary else 0.78, is_primary)
			if is_primary:
				var pl: VfxPillarFx = _acquire_pillar()
				pl.play(to_pos + Vector2(0.0, 28.0), Color(1.0, 0.58, 0.16, 1.0), Color(1.0, 0.96, 0.80, 1.0), 1.38, 0.44, false, 10, true)

		GameConstants.ClassType.ASSASSIN:
			# 4 razor-thin rapid criss-cross shadow blade cuts (NO shockwave, NO smoke!)
			var angles: Array[float] = [-0.68, 0.78, -1.35, 0.22]
			var cut_count: int = 4 if is_primary else 2
			for i in range(cut_count):
				var cfg_a: VfxEffectConfig = VfxEffectConfig.make_preset("assassin_skill")
				if i > 0 or not is_primary:
					cfg_a.shake_strength = 0.0; cfg_a.chromatic_intensity = 0.0; cfg_a.hitstop_ms = 0
					cfg_a.scale_mult = 1.08
				var delay: float = float(i) * 0.052
				var cut_dir: Vector2 = Vector2.from_angle(angles[i % angles.size()])
				var cut_pos: Vector2 = to_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-16.0, 16.0))
				if delay <= 0.001:
					play_config(cfg_a, cut_pos, cut_dir, 1.0, is_primary)
				else:
					var tw: Tween = create_tween()
					tw.set_ignore_time_scale(true)
					tw.tween_interval(delay)
					tw.tween_callback(func() -> void: play_config(cfg_a, cut_pos, cut_dir, 0.96, false))

		GameConstants.ClassType.ARCHER:
			# Angled emerald arrow rain plunging from upper-right sky
			var shaft_cnt: int = 3 if is_primary else 1
			for i in range(shaft_cnt):
				var start_p: Vector2 = to_pos + Vector2(randf_range(120.0, 220.0), randf_range(-340.0, -240.0))
				var end_p: Vector2 = to_pos + Vector2(randf_range(-24.0, 24.0), randf_range(-10.0, 14.0))
				var first: bool = (i == 0 and is_primary)
				var tw_r: Tween = create_tween()
				tw_r.set_ignore_time_scale(true)
				tw_r.tween_interval(float(i) * 0.06)
				tw_r.tween_callback(func() -> void:
					var proj: VfxProjectileFx = _acquire_proj()
					proj.play(start_p, end_p, Color(0.28, 0.98, 0.56, 1.0), Color(0.96, 1.0, 0.92, 1.0), "arrow", 1.55, 0.16, 10.0, func(hp: Vector2) -> void:
						var cfg_ar: VfxEffectConfig = VfxEffectConfig.make_preset("archer_skill")
						if not first:
							cfg_ar.shake_strength = 0.0; cfg_ar.chromatic_intensity = 0.0; cfg_ar.hitstop_ms = 0
						play_config(cfg_ar, hp, (end_p - start_p).normalized(), 1.0 if first else 0.72, first)
					)
				)

		GameConstants.ClassType.MAGE:
			# Unified Arcane Azure-Blue magic circle -> giant arcane comet slams down -> shockwave!
			var mc: VfxPillarFx = _acquire_pillar()
			mc.play(to_pos + Vector2(0.0, 28.0), Color(0.22, 0.78, 1.0, 1.0), Color(0.90, 0.98, 1.0, 1.0), 1.45 if is_primary else 1.0, 0.55, false, 16)
			var start_m: Vector2 = to_pos + Vector2(180.0, -390.0)
			var proj_m: VfxProjectileFx = _acquire_proj()
			proj_m.play(start_m, to_pos, Color(0.24, 0.68, 1.0, 1.0), Color(0.90, 0.98, 1.0, 1.0), "meteor", 1.45 if is_primary else 1.05, 0.24, 30.0, func(hp: Vector2) -> void:
				var cfg_mg: VfxEffectConfig = VfxEffectConfig.make_preset("mage_skill")
				if not is_primary:
					cfg_mg.shake_strength = 0.0; cfg_mg.chromatic_intensity = 0.0; cfg_mg.hitstop_ms = 0
				play_config(cfg_mg, hp, Vector2.DOWN, 1.0 if is_primary else 0.72, is_primary)
			)

		GameConstants.ClassType.PRIEST:
			# Towering golden-emerald holy light beam pillar + expanding blessing ring
			var bp: VfxPillarFx = _acquire_pillar()
			bp.play(to_pos + Vector2(0.0, 32.0), Color(0.98, 0.88, 0.32, 1.0), Color(1.0, 1.0, 0.94, 1.0), 1.45 if is_primary else 1.15, 0.72, true, 20)
			if is_primary:
				trigger_shake(4.0, 0.14)


func play_enemy_basic(from_pos: Vector2, to_pos: Vector2, is_ranged: bool = false, is_poison: bool = false) -> void:
	var dir: Vector2 = (to_pos - from_pos).normalized() if (to_pos - from_pos).length_squared() > 1.0 else Vector2.RIGHT
	if is_ranged:
		var proj: VfxProjectileFx = _acquire_proj()
		var col := Color(0.54, 0.94, 0.22, 1.0) if is_poison else Color(1.0, 0.28, 0.24, 1.0)
		var core := Color(0.94, 1.0, 0.84, 1.0)
		proj.play(from_pos, to_pos, col, core, "arrow" if is_poison else "orb", 0.68, 0.16, 18.0, func(hp: Vector2) -> void:
			var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("enemy_basic")
			cfg.element_color = col
			play_config(cfg, hp, dir, 0.85, false)
		)
	else:
		var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("enemy_basic")
		play_config(cfg, to_pos, dir, 1.0, false)


func play_boss_slam(screen_pos: Vector2) -> void:
	var cfg: VfxEffectConfig = VfxEffectConfig.make_preset("boss_slam")
	play_config(cfg, screen_pos, Vector2.RIGHT, 1.0, true)
	var pl: VfxPillarFx = _acquire_pillar()
	pl.play(screen_pos + Vector2(0.0, 32.0), Color(0.96, 0.14, 0.24, 1.0), Color(1.0, 0.86, 0.62, 1.0), 1.65, 0.56, false, 18)


func trigger_shake(strength: float, duration: float) -> void:
	if strength >= _shake_strength or _shake_time <= 0.0:
		_shake_strength = strength
		_shake_dur = maxf(0.05, duration)
		_shake_time = _shake_dur


func trigger_chromatic_pulse(intensity: float, color: Color, duration: float) -> void:
	if _chroma_tween != null and _chroma_tween.is_valid():
		_chroma_tween.kill()
	_chroma_mat.set_shader_parameter("accent_color", color)
	_chroma_mat.set_shader_parameter("intensity", clampf(intensity, 0.0, 1.0))
	_chroma_tween = create_tween()
	_chroma_tween.set_ignore_time_scale(true)
	_chroma_tween.tween_method(func(val: float) -> void:
		_chroma_mat.set_shader_parameter("intensity", val)
	, clampf(intensity, 0.0, 1.0), 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func trigger_hitstop(duration_ms: int) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms < _hitstop_cd_end_ms:
		return
	var clamped_ms: int = clampi(duration_ms, 20, 200)
	_hitstop_end_ms = now_ms + clamped_ms
	_hitstop_cd_end_ms = now_ms + maxi(160, clamped_ms + 80)
	Engine.time_scale = 0.05


func _process(delta: float) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if _hitstop_end_ms > 0 and now_ms >= _hitstop_end_ms:
		_hitstop_end_ms = 0
		Engine.time_scale = _base_time_scale

	if _shake_time > 0.0:
		var dt: float = delta / maxf(0.05, Engine.time_scale)
		_shake_time = maxf(0.0, _shake_time - dt)
		var falloff: float = _shake_time / maxf(0.01, _shake_dur)
		var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (_shake_strength * falloff)
		if is_instance_valid(_shake_target):
			_shake_target.position = _shake_target_orig_pos + offset
		if _shake_time <= 0.0:
			_shake_strength = 0.0
			if is_instance_valid(_shake_target):
				_shake_target.position = _shake_target_orig_pos


func _create_fx_instance() -> VfxImpactFx:
	var fx := VfxImpactFx.new()
	fx.finished.connect(_on_fx_finished)
	_fx_root.add_child(fx)
	return fx


func _acquire_fx() -> VfxImpactFx:
	var fx: VfxImpactFx = null
	if not _pool.is_empty():
		fx = _pool.pop_back()
	elif _active.size() < MAX_POOL_SIZE:
		fx = _create_fx_instance()
	else:
		# Recycle oldest active effect safely so active count never exceeds MAX_POOL_SIZE
		fx = _active.pop_front()
		fx.force_stop()
	_active.append(fx)
	return fx


func _on_fx_finished(fx: VfxImpactFx) -> void:
	_active.erase(fx)
	if not _pool.has(fx):
		_pool.append(fx)


func _create_proj_instance() -> VfxProjectileFx:
	var fx := VfxProjectileFx.new()
	fx.finished.connect(_on_proj_finished)
	_fx_root.add_child(fx)
	return fx


func _acquire_proj() -> VfxProjectileFx:
	var fx: VfxProjectileFx = null
	if not _proj_pool.is_empty():
		fx = _proj_pool.pop_back()
	elif _proj_active.size() < 18:
		fx = _create_proj_instance()
	else:
		fx = _proj_active.pop_front()
		fx.force_stop()
	_proj_active.append(fx)
	return fx


func _on_proj_finished(fx: VfxProjectileFx) -> void:
	_proj_active.erase(fx)
	if not _proj_pool.has(fx):
		_proj_pool.append(fx)


func _create_pillar_instance() -> VfxPillarFx:
	var fx := VfxPillarFx.new()
	fx.finished.connect(_on_pillar_finished)
	_fx_root.add_child(fx)
	return fx


func _acquire_pillar() -> VfxPillarFx:
	var fx: VfxPillarFx = null
	if not _pillar_pool.is_empty():
		fx = _pillar_pool.pop_back()
	elif _pillar_active.size() < 12:
		fx = _create_pillar_instance()
	else:
		fx = _pillar_active.pop_front()
		fx.force_stop()
	_pillar_active.append(fx)
	return fx


func _on_pillar_finished(fx: VfxPillarFx) -> void:
	_pillar_active.erase(fx)
	if not _pillar_pool.has(fx):
		_pillar_pool.append(fx)


func _create_crit_instance() -> VfxCritMarkFx:
	var fx := VfxCritMarkFx.new()
	fx.finished.connect(_on_crit_finished)
	_fx_root.add_child(fx)
	return fx


func _acquire_crit() -> VfxCritMarkFx:
	var fx: VfxCritMarkFx = null
	if not _crit_pool.is_empty():
		fx = _crit_pool.pop_back()
	elif _crit_active.size() < 16:
		fx = _create_crit_instance()
	else:
		fx = _crit_active.pop_front()
		fx.force_stop()
	_crit_active.append(fx)
	return fx


func _on_crit_finished(fx: VfxCritMarkFx) -> void:
	_crit_active.erase(fx)
	if not _crit_pool.has(fx):
		_crit_pool.append(fx)


func _create_charge_instance() -> VfxChargeFx:
	var fx := VfxChargeFx.new()
	fx.finished.connect(_on_charge_finished)
	_fx_root.add_child(fx)
	return fx


func _acquire_charge() -> VfxChargeFx:
	# Cap concurrent charge VFX to 3 so simultaneous casts stay crisp & readable
	if _charge_active.size() >= 3:
		var oldest: VfxChargeFx = _charge_active.pop_front()
		oldest.force_stop()
		if not _charge_pool.has(oldest):
			_charge_pool.append(oldest)
	var fx: VfxChargeFx = null
	if not _charge_pool.is_empty():
		fx = _charge_pool.pop_back()
	else:
		fx = _create_charge_instance()
	_charge_active.append(fx)
	return fx


func _on_charge_finished(fx: VfxChargeFx) -> void:
	_charge_active.erase(fx)
	if not _charge_pool.has(fx):
		_charge_pool.append(fx)
