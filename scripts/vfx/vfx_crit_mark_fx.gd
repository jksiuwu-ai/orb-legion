class_name VfxCritMarkFx
extends Node2D

## Pooled crisp crimson X-shaped Critical Hit mark (Plan A).
## Layers:
##   1. Tiny 1-2 frame white-hot starburst core
##   2. Two intersecting tapered Additive Line2D slashes (crimson outer glow + white-hot core)
##   3. Minimal 7 crimson-white needle sparks (explosiveness 0.94, damping, zero smoke)
## Zero shockwave ring, zero screen chromatic aberration — keeps Skills unmistakably stronger!

signal finished(fx: VfxCritMarkFx)

var _outer_a: Line2D
var _outer_b: Line2D
var _inner_a: Line2D
var _inner_b: Line2D
var _core_star: Sprite2D
var _sparks: GPUParticles2D
var _spark_mat: ParticleProcessMaterial
var _active_tween: Tween = null
var _is_playing: bool = false


func _ready() -> void:
	visible = false
	_build_layers()


func _make_blade(width: float, color: Color, z: int) -> Line2D:
	var line := Line2D.new()
	line.width = width
	line.begin_cap_mode = Line2D.LINE_CAP_NONE
	line.end_cap_mode = Line2D.LINE_CAP_NONE
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 0.0))
	wc.add_point(Vector2(0.5, 1.0))
	wc.add_point(Vector2(1.0, 0.0))
	line.width_curve = wc
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r, color.g, color.b, 0.0))
	grad.add_point(0.5, color)
	grad.set_color(grad.get_point_count() - 1, Color(color.r, color.g, color.b, 0.0))
	line.gradient = grad
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = mat
	line.z_index = z
	add_child(line)
	return line


func _set_blade_len(line: Line2D, half_len: float, angle: float) -> void:
	var dir := Vector2.from_angle(angle)
	line.clear_points()
	line.add_point(-dir * half_len)
	line.add_point(Vector2.ZERO)
	line.add_point(dir * half_len)


func _build_layers() -> void:
	var crimson := Color(1.0, 0.14, 0.18, 0.96)
	var hot_core := Color(1.0, 0.96, 0.92, 1.0)
	_outer_a = _make_blade(15.0, crimson, 6)
	_outer_b = _make_blade(15.0, crimson, 6)
	_inner_a = _make_blade(5.5, hot_core, 7)
	_inner_b = _make_blade(5.5, hot_core, 7)

	_core_star = Sprite2D.new()
	_core_star.texture = VfxTextures.get_starburst()
	var smat := CanvasItemMaterial.new()
	smat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_core_star.material = smat
	_core_star.z_index = 8
	add_child(_core_star)

	_sparks = GPUParticles2D.new()
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.explosiveness = 0.94
	_sparks.amount = 7
	_sparks.lifetime = 0.24
	_sparks.texture = VfxTextures.get_spark()
	_sparks.material = smat
	_sparks.z_index = 6
	_spark_mat = ParticleProcessMaterial.new()
	_spark_mat.particle_flag_disable_z = true
	_spark_mat.spread = 180.0
	_spark_mat.initial_velocity_min = 120.0
	_spark_mat.initial_velocity_max = 310.0
	_spark_mat.damping_min = 520.0
	_spark_mat.damping_max = 820.0
	_spark_mat.gravity = Vector3(0.0, 120.0, 0.0)
	_spark_mat.angle_min = -180.0
	_spark_mat.angle_max = 180.0
	_spark_mat.scale_min = 0.34
	_spark_mat.scale_max = 0.72
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.45))
	sc.add_point(Vector2(0.18, 1.15))
	sc.add_point(Vector2(1.0, 0.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	_spark_mat.scale_curve = sct
	var sg := Gradient.new()
	sg.set_color(0, Color(1.0, 0.97, 0.90, 1.0))
	sg.add_point(0.32, Color(1.0, 0.20, 0.22, 0.95))
	sg.set_color(sg.get_point_count() - 1, Color(0.45, 0.04, 0.08, 0.0))
	var sgt := GradientTexture1D.new()
	sgt.gradient = sg
	_spark_mat.color_ramp = sgt
	_sparks.process_material = _spark_mat
	add_child(_sparks)


func play(pos: Vector2, scale_mult: float = 1.0) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = true
	visible = true
	global_position = pos

	var s: float = maxf(0.4, scale_mult) * 0.78
	var jitter: float = randf_range(-0.14, 0.14)
	var ang_a: float = deg_to_rad(42.0) + jitter
	var ang_b: float = deg_to_rad(-42.0) + jitter
	var half_len: float = 48.0 * s

	_set_blade_len(_outer_a, half_len, ang_a)
	_set_blade_len(_outer_b, half_len, ang_b)
	_set_blade_len(_inner_a, half_len * 0.92, ang_a)
	_set_blade_len(_inner_b, half_len * 0.92, ang_b)

	_outer_a.scale = Vector2(0.35, 0.35)
	_outer_b.scale = Vector2(0.35, 0.35)
	_inner_a.scale = Vector2(0.35, 0.35)
	_inner_b.scale = Vector2(0.35, 0.35)
	_outer_a.modulate.a = 1.0
	_outer_b.modulate.a = 1.0
	_inner_a.modulate.a = 1.0
	_inner_b.modulate.a = 1.0
	_outer_a.width = 15.0 * s
	_outer_b.width = 15.0 * s
	_inner_a.width = 5.5 * s
	_inner_b.width = 5.5 * s

	_core_star.visible = true
	_core_star.modulate = Color(1.0, 0.94, 0.88, 1.0)
	_core_star.scale = Vector2.ONE * (0.72 * s)
	_core_star.rotation = jitter

	_sparks.scale = Vector2.ONE * s
	_sparks.restart()
	_sparks.emitting = true

	# Crisp slice-open (0.045s) -> thin fade-out (0.16s), unaffected by micro-hitstop
	_active_tween = create_tween()
	_active_tween.set_ignore_time_scale(true)
	_active_tween.parallel().tween_property(_outer_a, "scale", Vector2.ONE * 1.12, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_outer_b, "scale", Vector2.ONE * 1.12, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_inner_a, "scale", Vector2.ONE * 1.12, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_inner_b, "scale", Vector2.ONE * 1.12, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_active_tween.parallel().tween_property(_core_star, "scale", Vector2.ONE * (1.28 * s), 0.045)
	_active_tween.parallel().tween_property(_core_star, "modulate:a", 0.0, 0.055).set_delay(0.015)

	_active_tween.parallel().tween_property(_outer_a, "modulate:a", 0.0, 0.16).set_delay(0.055)
	_active_tween.parallel().tween_property(_outer_b, "modulate:a", 0.0, 0.16).set_delay(0.055)
	_active_tween.parallel().tween_property(_inner_a, "modulate:a", 0.0, 0.13).set_delay(0.045)
	_active_tween.parallel().tween_property(_inner_b, "modulate:a", 0.0, 0.13).set_delay(0.045)
	_active_tween.parallel().tween_property(_outer_a, "width", 1.5, 0.16).set_delay(0.055)
	_active_tween.parallel().tween_property(_outer_b, "width", 1.5, 0.16).set_delay(0.055)
	_active_tween.parallel().tween_property(_inner_a, "width", 0.5, 0.13).set_delay(0.045)
	_active_tween.parallel().tween_property(_inner_b, "width", 0.5, 0.13).set_delay(0.045)

	_active_tween.chain().tween_callback(_finish_and_recycle).set_delay(0.06)


func _finish_and_recycle() -> void:
	if not _is_playing:
		return
	_is_playing = false
	visible = false
	if is_instance_valid(_sparks):
		_sparks.emitting = false
	finished.emit(self)


func force_stop() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = false
	visible = false
	if is_instance_valid(_sparks):
		_sparks.emitting = false
