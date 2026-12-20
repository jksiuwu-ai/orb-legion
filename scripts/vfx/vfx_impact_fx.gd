class_name VfxImpactFx
extends Node2D

## Pooled 7-layer staggered anime-mobile impact VFX (GL Compatibility / WebGL2 safe).
## Layers:
##   1. Hit flash starburst (1-3 frames, Additive)
##   2. Crescent slash arc(s) + optional shockwave ring (Shader, Additive) — TODO: swap arc to flipbook
##   3. Spark GPUParticles2D (explosiveness 0.92, damping, white-hot->element->dark ramp, pop+shrink scale)
##   4. Smoke/debris GPUParticles2D (slower, larger, lower alpha, wispy procedural noise)
##   5. Tapered Line2D motion trail with gradient width & alpha
##   6. Soft additive fake-glow halo backing
##   7. Auto-return to VfxPlayer pool when finished (zero queue_free churn)

signal finished(fx: VfxImpactFx)

const SLASH_SHADER: Shader = preload("res://assets/shaders/slash_arc.gdshader")
const SHOCKWAVE_SHADER: Shader = preload("res://assets/shaders/shockwave_ring.gdshader")
const GLOW_SHADER: Shader = preload("res://assets/shaders/additive_glow.gdshader")

var _glow_halo: Sprite2D
var _flash_star: Sprite2D
var _slash_sprites: Array[Sprite2D] = []
var _slash_mats: Array[ShaderMaterial] = []
var _shockwave: Sprite2D
var _shockwave_mat: ShaderMaterial
var _sparks: GPUParticles2D
var _spark_mat: ParticleProcessMaterial
var _smoke: GPUParticles2D
var _smoke_mat: ParticleProcessMaterial
var _trail: Line2D
var _active_tween: Tween = null
var _is_playing: bool = false


func _ready() -> void:
	visible = false
	_build_layers()


func _build_layers() -> void:
	# Layer 6 (underlay): Additive fake glow halo
	_glow_halo = Sprite2D.new()
	_glow_halo.texture = VfxTextures.get_soft_glow()
	var gmat := ShaderMaterial.new()
	gmat.shader = GLOW_SHADER
	gmat.set_shader_parameter("glow_tex", VfxTextures.get_soft_glow())
	_glow_halo.material = gmat
	_glow_halo.z_index = 1
	add_child(_glow_halo)

	# Layer 4: Slow wispy smoke/debris for depth
	_smoke = GPUParticles2D.new()
	_smoke.one_shot = true
	_smoke.emitting = false
	_smoke.explosiveness = 0.78
	_smoke.amount = 8
	_smoke.lifetime = 0.55
	_smoke.texture = VfxTextures.get_smoke()
	_smoke.z_index = 2
	_smoke_mat = ParticleProcessMaterial.new()
	_smoke_mat.direction = Vector3(0.0, -1.0, 0.0)
	_smoke_mat.spread = 160.0
	_smoke_mat.initial_velocity_min = 38.0
	_smoke_mat.initial_velocity_max = 115.0
	_smoke_mat.damping_min = 95.0
	_smoke_mat.damping_max = 140.0
	_smoke_mat.gravity = Vector3(0.0, -28.0, 0.0)
	_smoke_mat.angle_min = -180.0
	_smoke_mat.angle_max = 180.0
	_smoke_mat.angular_velocity_min = -80.0
	_smoke_mat.angular_velocity_max = 80.0
	_smoke_mat.scale_min = 0.55
	_smoke_mat.scale_max = 1.15
	var sm_curve := Curve.new()
	sm_curve.add_point(Vector2(0.0, 0.35))
	sm_curve.add_point(Vector2(0.28, 1.05))
	sm_curve.add_point(Vector2(1.0, 1.55))
	var sm_curve_tex := CurveTexture.new()
	sm_curve_tex.curve = sm_curve
	_smoke_mat.scale_curve = sm_curve_tex
	var sm_grad := Gradient.new()
	sm_grad.set_color(0, Color(0.95, 0.92, 0.88, 0.38))
	sm_grad.add_point(0.45, Color(0.45, 0.42, 0.48, 0.24))
	sm_grad.set_color(sm_grad.get_point_count() - 1, Color(0.18, 0.16, 0.22, 0.0))
	var sm_grad_tex := GradientTexture1D.new()
	sm_grad_tex.gradient = sm_grad
	_smoke_mat.color_ramp = sm_grad_tex
	_smoke.process_material = _smoke_mat
	add_child(_smoke)

	# Layer 2b: Expanding shockwave ring (crit / skill)
	_shockwave = Sprite2D.new()
	_shockwave.texture = VfxTextures.get_soft_glow()
	_shockwave_mat = ShaderMaterial.new()
	_shockwave_mat.shader = SHOCKWAVE_SHADER
	_shockwave.material = _shockwave_mat
	_shockwave.z_index = 3
	add_child(_shockwave)

	# Layer 5: Tapered motion Line2D trail
	_trail = Line2D.new()
	_trail.width = 22.0
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_NONE
	var w_curve := Curve.new()
	w_curve.add_point(Vector2(0.0, 0.0))
	w_curve.add_point(Vector2(0.75, 0.78))
	w_curve.add_point(Vector2(1.0, 1.0))
	_trail.width_curve = w_curve
	var t_mat := CanvasItemMaterial.new()
	t_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail.material = t_mat
	_trail.z_index = 4
	add_child(_trail)

	# Layer 2a: Up to 3 layered crescent slash arcs (TODO: replace with flipbook AnimatedSprite2D)
	for _i in range(3):
		var sp := Sprite2D.new()
		sp.texture = VfxTextures.get_soft_glow()
		var smat := ShaderMaterial.new()
		smat.shader = SLASH_SHADER
		sp.material = smat
		sp.z_index = 5
		sp.visible = false
		add_child(sp)
		_slash_sprites.append(sp)
		_slash_mats.append(smat)

	# Layer 3: Sharp fast-then-slow spark streaks (explosiveness = 0.92 + damping + color ramp)
	_sparks = GPUParticles2D.new()
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.explosiveness = 0.92
	_sparks.amount = 24
	_sparks.lifetime = 0.42
	_sparks.texture = VfxTextures.get_spark()
	var sp_add := CanvasItemMaterial.new()
	sp_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sparks.material = sp_add
	_sparks.z_index = 6
	_spark_mat = ParticleProcessMaterial.new()
	_spark_mat.particle_flag_align_y = false
	_spark_mat.particle_flag_disable_z = true
	_spark_mat.spread = 165.0
	_spark_mat.initial_velocity_min = 140.0
	_spark_mat.initial_velocity_max = 460.0
	_spark_mat.damping_min = 480.0
	_spark_mat.damping_max = 760.0
	_spark_mat.gravity = Vector3(0.0, 220.0, 0.0)
	_spark_mat.angle_min = -180.0
	_spark_mat.angle_max = 180.0
	_spark_mat.scale_min = 0.48
	_spark_mat.scale_max = 1.25
	var sk_curve := Curve.new()
	sk_curve.add_point(Vector2(0.0, 0.30))
	sk_curve.add_point(Vector2(0.14, 1.25))
	sk_curve.add_point(Vector2(1.0, 0.0))
	var sk_curve_tex := CurveTexture.new()
	sk_curve_tex.curve = sk_curve
	_spark_mat.scale_curve = sk_curve_tex
	_sparks.process_material = _spark_mat
	add_child(_sparks)

	# Layer 1: Crisp 1-3 frame white-hot hit flash starburst
	_flash_star = Sprite2D.new()
	_flash_star.texture = VfxTextures.get_starburst()
	var f_add := CanvasItemMaterial.new()
	f_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flash_star.material = f_add
	_flash_star.z_index = 7
	add_child(_flash_star)


func play(pos: Vector2, dir: Vector2, cfg: VfxEffectConfig, override_scale: float = 1.0) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = true
	visible = true
	global_position = pos

	var s: float = maxf(0.3, cfg.scale_mult * override_scale)
	var base_angle: float = dir.angle() if dir.length_squared() > 0.001 else -0.35
	var main_col: Color = cfg.element_color
	var core_col: Color = cfg.core_color
	var dur: float = maxf(0.24, cfg.duration)

	# Update spark color ramp: white-hot core -> element color -> dark transparent
	var sk_grad := Gradient.new()
	sk_grad.set_color(0, Color(core_col.r, core_col.g, core_col.b, 1.0))
	sk_grad.add_point(0.28, Color(main_col.r, main_col.g, main_col.b, 0.96))
	sk_grad.add_point(0.75, Color(main_col.r * 0.45, main_col.g * 0.35, main_col.b * 0.45, 0.55))
	sk_grad.set_color(sk_grad.get_point_count() - 1, Color(0.12, 0.08, 0.14, 0.0))
	var sk_grad_tex := GradientTexture1D.new()
	sk_grad_tex.gradient = sk_grad
	_spark_mat.color_ramp = sk_grad_tex
	_spark_mat.direction = Vector3(cos(base_angle), sin(base_angle), 0.0)
	_sparks.amount = clampi(cfg.spark_count, 6, 36)
	_sparks.lifetime = clampf(dur * 0.72, 0.28, 0.56)
	_sparks.scale = Vector2.ONE * s

	# Smoke tint with subtle element bounce light (skip emission completely when smoke_count <= 0)
	var use_smoke: bool = cfg.smoke_count > 0
	_smoke.visible = use_smoke
	if use_smoke:
		var sm_grad := Gradient.new()
		sm_grad.set_color(0, Color(lerpf(0.85, main_col.r, 0.35), lerpf(0.82, main_col.g, 0.35), lerpf(0.88, main_col.b, 0.35), 0.34))
		sm_grad.add_point(0.5, Color(0.32, 0.30, 0.38, 0.20))
		sm_grad.set_color(sm_grad.get_point_count() - 1, Color(0.14, 0.12, 0.18, 0.0))
		var sm_grad_tex := GradientTexture1D.new()
		sm_grad_tex.gradient = sm_grad
		_smoke_mat.color_ramp = sm_grad_tex
		_smoke.amount = clampi(cfg.smoke_count, 1, 14)
		_smoke.lifetime = clampf(dur * 0.92, 0.38, 0.72)
		_smoke.scale = Vector2.ONE * s

	# Glow halo underlay (50% softer on compact basic attacks so brawls stay super crisp)
	var base_glow_op: float = 0.42 if cfg.scale_mult < 0.80 else 0.90
	var gmat := _glow_halo.material as ShaderMaterial
	gmat.set_shader_parameter("glow_color", main_col)
	gmat.set_shader_parameter("brightness", 1.15 if cfg.scale_mult < 0.80 else 1.35)
	gmat.set_shader_parameter("opacity", base_glow_op)
	_glow_halo.scale = Vector2.ONE * (0.9 * s)

	# Layer 1: 1-3 frame white-hot hit flash starburst
	_flash_star.visible = true
	_flash_star.rotation = randf_range(-0.3, 0.3)
	_flash_star.modulate = core_col
	_flash_star.scale = Vector2.ONE * (1.25 * s)

	# Layer 5: Tapered motion trail aligned opposite to slash direction
	_trail.clear_points()
	var d_norm: Vector2 = Vector2.from_angle(base_angle)
	var t_len: float = cfg.trail_length * s
	_trail.add_point(-d_norm * t_len)
	_trail.add_point(-d_norm * (t_len * 0.35))
	_trail.add_point(d_norm * (t_len * 0.25))
	var tg := Gradient.new()
	tg.set_color(0, Color(main_col.r, main_col.g, main_col.b, 0.0))
	tg.add_point(0.65, Color(main_col.r, main_col.g, main_col.b, 0.78))
	tg.set_color(tg.get_point_count() - 1, Color(core_col.r, core_col.g, core_col.b, 0.95))
	_trail.gradient = tg
	_trail.width = 18.0 * s
	_trail.modulate.a = 1.0

	# Layer 2a: Crescent slash arc(s)
	var sc: int = clampi(cfg.slash_count, 0, 3) if cfg.use_slash_arc else 0
	for i: int in range(_slash_sprites.size()):
		var sp: Sprite2D = _slash_sprites[i]
		if i < sc:
			sp.visible = true
			var ang_off: float = [-0.22, 0.85, -1.15][i]
			sp.rotation = base_angle + ang_off + randf_range(-0.08, 0.08)
			sp.scale = Vector2.ONE * (1.45 * s * (1.0 + float(i) * 0.14))
			var smat: ShaderMaterial = _slash_mats[i]
			smat.set_shader_parameter("core_color", core_col)
			smat.set_shader_parameter("edge_color", main_col)
			smat.set_shader_parameter("arc_width", clampf((0.21 - float(i) * 0.03) * cfg.arc_width_mult, 0.05, 0.38))
			smat.set_shader_parameter("progress", 0.0)
		else:
			sp.visible = false

	# Layer 2b: Shockwave ring
	_shockwave.visible = cfg.use_shockwave
	if cfg.use_shockwave:
		_shockwave.scale = Vector2.ONE * (2.35 * s)
		_shockwave_mat.set_shader_parameter("ring_color", main_col)
		_shockwave_mat.set_shader_parameter("core_color", core_col)
		_shockwave_mat.set_shader_parameter("progress", 0.0)

	# Staggered timeline (ignore_time_scale so hitstop never freezes VFX clarity!)
	_active_tween = create_tween()
	_active_tween.set_ignore_time_scale(true)

	# t=0.00: flash star fires immediately for ~3 frames (0.055s)
	_active_tween.parallel().tween_property(_flash_star, "scale", Vector2.ONE * (2.15 * s), 0.055)
	_active_tween.parallel().tween_property(_flash_star, "modulate:a", 0.0, 0.065).set_delay(0.02)

	# t=0.00..0.14: trail snaps across & fades
	_active_tween.parallel().tween_property(_trail, "modulate:a", 0.0, 0.15).set_delay(0.03)

	# t=0.015: sparks & smoke fire slightly staggered behind flash frame
	_active_tween.parallel().tween_callback(func() -> void:
		if is_instance_valid(_sparks):
			_sparks.restart()
			_sparks.emitting = true
	).set_delay(0.018)
	if use_smoke:
		_active_tween.parallel().tween_callback(func() -> void:
			if is_instance_valid(_smoke):
				_smoke.restart()
				_smoke.emitting = true
		).set_delay(0.042)

	# Slash arc wipe staggered per blade
	for i: int in range(sc):
		var smat_i: ShaderMaterial = _slash_mats[i]
		var blade_delay: float = 0.015 + float(i) * 0.045
		_active_tween.parallel().tween_method(func(val: float) -> void:
			smat_i.set_shader_parameter("progress", val)
		, 0.0, 1.0, clampf(dur * 0.56, 0.20, 0.34)).set_delay(blade_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Shockwave expansion
	if cfg.use_shockwave:
		_active_tween.parallel().tween_method(func(val: float) -> void:
			_shockwave_mat.set_shader_parameter("progress", val)
		, 0.0, 1.0, clampf(dur * 0.68, 0.28, 0.44)).set_delay(0.02).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# Soft glow fade out
	_active_tween.parallel().tween_property(_glow_halo, "scale", Vector2.ONE * (1.85 * s), dur * 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_method(func(val: float) -> void:
		gmat.set_shader_parameter("opacity", val)
	, base_glow_op, 0.0, dur * 0.72)

	# Return to pool after particles finish
	var recycle_time: float = maxf(dur, _smoke.lifetime + 0.14) if use_smoke else (dur + 0.06)
	_active_tween.tween_interval(0.02)
	_active_tween.chain().tween_callback(func() -> void:
		_finish_and_recycle()
	).set_delay(maxf(0.0, recycle_time - 0.02))


func _finish_and_recycle() -> void:
	if not _is_playing:
		return
	_is_playing = false
	visible = false
	if is_instance_valid(_sparks):
		_sparks.emitting = false
	if is_instance_valid(_smoke):
		_smoke.emitting = false
	finished.emit(self)


func force_stop() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = false
	visible = false
	if is_instance_valid(_sparks):
		_sparks.emitting = false
	if is_instance_valid(_smoke):
		_smoke.emitting = false
