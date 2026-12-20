class_name VfxPillarFx
extends Node2D

## Pooled vertical holy-pillar / arcane-circle / rising-motes primitive (GL Compatibility safe).
## Used for Priest heal/blessing, Mage magic circle before meteor impact, and Buff/Star-up pillars.

signal finished(fx: VfxPillarFx)

const SHOCKWAVE_SHADER: Shader = preload("res://assets/shaders/shockwave_ring.gdshader")
const GLOW_SHADER: Shader = preload("res://assets/shaders/additive_glow.gdshader")

var _beam: Sprite2D
var _beam_core: Sprite2D
var _ground_ring: Sprite2D
var _ground_mat: ShaderMaterial
var _glow: Sprite2D
var _glow_mat: ShaderMaterial
var _motes: GPUParticles2D
var _motes_mat: ParticleProcessMaterial
var _active_tween: Tween = null
var _is_playing: bool = false


func _make_soft_beam_tex() -> Texture2D:
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		var vy: float = float(y) / 127.0 # 0 top .. 1 bottom
		# Smooth vertical fade at top (0..0.38) and soft round fade at base (0.86..1.0)
		var v_fade: float = clampf(vy / 0.38, 0.0, 1.0) * clampf((1.0 - vy) / 0.14, 0.0, 1.0)
		v_fade = v_fade * v_fade * (3.0 - 2.0 * v_fade)
		for x in range(64):
			var nx: float = absf((float(x) / 63.0) * 2.0 - 1.0)
			var h_fade: float = pow(clampf(1.0 - nx, 0.0, 1.0), 2.15)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(h_fade * v_fade, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _ready() -> void:
	visible = false
	_build_layers()


func _build_layers() -> void:
	var beam_tex: Texture2D = _make_soft_beam_tex()
	var bmat := CanvasItemMaterial.new()
	bmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Feathered soft vertical holy beam (zero hard polygon edges!)
	_beam = Sprite2D.new()
	_beam.texture = beam_tex
	_beam.centered = true
	_beam.position = Vector2(0.0, -175.0)
	_beam.material = bmat
	_beam.z_index = 4
	add_child(_beam)

	_beam_core = Sprite2D.new()
	_beam_core.texture = beam_tex
	_beam_core.centered = true
	_beam_core.position = Vector2(0.0, -175.0)
	_beam_core.material = bmat
	_beam_core.z_index = 5
	add_child(_beam_core)

	# Flattened perspective shockwave / magic ring on the ground
	_ground_ring = Sprite2D.new()
	_ground_ring.texture = VfxTextures.get_soft_glow()
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = SHOCKWAVE_SHADER
	_ground_ring.material = _ground_mat
	_ground_ring.z_index = 2
	add_child(_ground_ring)

	_glow = Sprite2D.new()
	_glow.texture = VfxTextures.get_soft_glow()
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glow_mat.set_shader_parameter("glow_tex", VfxTextures.get_soft_glow())
	_glow.material = _glow_mat
	_glow.z_index = 3
	add_child(_glow)

	# Rising starburst motes
	_motes = GPUParticles2D.new()
	_motes.one_shot = true
	_motes.emitting = false
	_motes.explosiveness = 0.55
	_motes.amount = 14
	_motes.lifetime = 0.68
	_motes.texture = VfxTextures.get_starburst()
	_motes.material = bmat
	_motes.z_index = 6
	_motes_mat = ParticleProcessMaterial.new()
	_motes_mat.particle_flag_disable_z = true
	_motes_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_motes_mat.emission_box_extents = Vector3(38.0, 12.0, 1.0)
	_motes_mat.direction = Vector3(0.0, -1.0, 0.0)
	_motes_mat.spread = 22.0
	_motes_mat.initial_velocity_min = 75.0
	_motes_mat.initial_velocity_max = 195.0
	_motes_mat.damping_min = 90.0
	_motes_mat.damping_max = 150.0
	_motes_mat.gravity = Vector3(0.0, -35.0, 0.0)
	_motes_mat.scale_min = 0.14
	_motes_mat.scale_max = 0.34
	var mc := Curve.new()
	mc.add_point(Vector2(0.0, 0.25))
	mc.add_point(Vector2(0.25, 1.2))
	mc.add_point(Vector2(1.0, 0.0))
	var mct := CurveTexture.new()
	mct.curve = mc
	_motes_mat.scale_curve = mct
	_motes.process_material = _motes_mat
	add_child(_motes)


func play(
	ground_pos: Vector2,
	main_col: Color,
	core_col: Color,
	scale_mult: float,
	duration: float,
	show_beam: bool = true,
	mote_count: int = 14,
	show_ring: bool = true
) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = true
	visible = true
	global_position = ground_pos

	var s: float = maxf(0.25, scale_mult)
	var dur: float = maxf(0.26, duration)

	_beam.visible = show_beam
	_beam_core.visible = show_beam
	if show_beam:
		_beam.modulate = Color(main_col.r, main_col.g, main_col.b, 0.62)
		_beam_core.modulate = Color(core_col.r, core_col.g, core_col.b, 0.88)
		_beam.scale = Vector2(0.45 * s, 2.95 * s)
		_beam_core.scale = Vector2(0.22 * s, 2.95 * s)

	_ground_ring.visible = show_ring
	if show_ring:
		_ground_ring.scale = Vector2(1.95 * s, 0.72 * s)
		_ground_mat.set_shader_parameter("ring_color", main_col)
		_ground_mat.set_shader_parameter("core_color", core_col)
		_ground_mat.set_shader_parameter("progress", 0.0)

	_glow.visible = show_ring or show_beam
	if show_ring or show_beam:
		_glow.scale = Vector2(1.25 * s, 0.65 * s)
		_glow_mat.set_shader_parameter("glow_color", main_col)
		_glow_mat.set_shader_parameter("brightness", 1.35)
		_glow_mat.set_shader_parameter("opacity", 0.78)

	var mg := Gradient.new()
	mg.set_color(0, Color(core_col.r, core_col.g, core_col.b, 1.0))
	mg.add_point(0.45, Color(main_col.r, main_col.g, main_col.b, 0.92))
	mg.set_color(mg.get_point_count() - 1, Color(main_col.r, main_col.g, main_col.b, 0.0))
	var mgt := GradientTexture1D.new()
	mgt.gradient = mg
	_motes_mat.color_ramp = mgt
	_motes.amount = clampi(mote_count, 3, 24)
	_motes.lifetime = clampf(dur * 1.05, 0.35, 0.82)
	_motes.scale = Vector2.ONE * s
	_motes.restart()
	_motes.emitting = true

	_active_tween = create_tween()
	_active_tween.set_ignore_time_scale(true)
	if show_beam:
		_active_tween.parallel().tween_property(_beam, "scale:x", 2.05 * s, dur * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_active_tween.parallel().tween_property(_beam_core, "scale:x", 0.92 * s, dur * 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_active_tween.parallel().tween_property(_beam, "scale:x", 0.10, dur * 0.60).set_delay(dur * 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_active_tween.parallel().tween_property(_beam_core, "scale:x", 0.04, dur * 0.55).set_delay(dur * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_active_tween.parallel().tween_property(_beam, "modulate:a", 0.0, dur * 0.72).set_delay(dur * 0.16)
		_active_tween.parallel().tween_property(_beam_core, "modulate:a", 0.0, dur * 0.62).set_delay(dur * 0.14)

	if show_ring:
		_active_tween.parallel().tween_method(func(val: float) -> void:
			_ground_mat.set_shader_parameter("progress", val)
		, 0.0, 1.0, dur * 0.82).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if show_ring or show_beam:
		_active_tween.parallel().tween_method(func(val: float) -> void:
			_glow_mat.set_shader_parameter("opacity", val)
		, 0.78, 0.0, dur * 0.85)

	var recycle_time: float = maxf(dur, _motes.lifetime + 0.10)
	_active_tween.chain().tween_callback(_finish_and_recycle).set_delay(maxf(0.0, recycle_time - dur * 0.85))


func _finish_and_recycle() -> void:
	if not _is_playing:
		return
	_is_playing = false
	visible = false
	if is_instance_valid(_motes):
		_motes.emitting = false
	finished.emit(self)


func force_stop() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = false
	visible = false
	if is_instance_valid(_motes):
		_motes.emitting = false
