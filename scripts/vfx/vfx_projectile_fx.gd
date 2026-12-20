class_name VfxProjectileFx
extends Node2D

## Pooled projectile / arrow / meteor / arcane-bolt primitive (GL Compatibility / WebGL2 safe).
## Distinct trajectories: straight arrow, arced arcane orb, angled rain shaft, falling meteor.

signal finished(fx: VfxProjectileFx)
signal arrived(screen_pos: Vector2)

const GLOW_SHADER: Shader = preload("res://assets/shaders/additive_glow.gdshader")

var _head_glow: Sprite2D
var _head_core: Sprite2D
var _trail: Line2D
var _active_tween: Tween = null
var _is_playing: bool = false
var _trail_points: Array[Vector2] = []


func _ready() -> void:
	visible = false
	_build_layers()


func _build_layers() -> void:
	_trail = Line2D.new()
	_trail.width = 10.0
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 0.0))
	wc.add_point(Vector2(0.75, 0.72))
	wc.add_point(Vector2(1.0, 1.0))
	_trail.width_curve = wc
	var tm := CanvasItemMaterial.new()
	tm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail.material = tm
	_trail.z_index = 4
	add_child(_trail)

	_head_glow = Sprite2D.new()
	_head_glow.texture = VfxTextures.get_soft_glow()
	var gm := ShaderMaterial.new()
	gm.shader = GLOW_SHADER
	gm.set_shader_parameter("glow_tex", VfxTextures.get_soft_glow())
	_head_glow.material = gm
	_head_glow.z_index = 5
	add_child(_head_glow)

	_head_core = Sprite2D.new()
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_head_core.material = cm
	_head_core.z_index = 6
	add_child(_head_core)


func play(
	from_pos: Vector2,
	to_pos: Vector2,
	main_col: Color,
	core_col: Color,
	style: String, # "arrow" | "orb" | "meteor"
	scale_mult: float,
	duration: float,
	arc_height: float,
	on_arrive: Callable = Callable()
) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = true
	visible = true
	global_position = Vector2.ZERO
	_trail_points.clear()
	_trail.clear_points()

	var is_arrow: bool = (style == "arrow")
	var is_meteor: bool = (style == "meteor")
	var s: float = maxf(0.25, scale_mult)

	# Core sprite texture differs cleanly by style (needle arrow vs starburst orb vs fiery glow meteor)
	if is_arrow:
		_head_core.texture = VfxTextures.get_spark()
		_head_core.scale = Vector2(1.45 * s, 0.95 * s)
		_head_glow.scale = Vector2(0.45 * s, 0.30 * s)
		_trail.width = 5.5 * s
	elif is_meteor:
		_head_core.texture = VfxTextures.get_starburst()
		_head_core.scale = Vector2.ONE * (0.95 * s)
		_head_glow.scale = Vector2.ONE * (1.25 * s)
		_trail.width = 24.0 * s
	else:
		_head_core.texture = VfxTextures.get_starburst()
		_head_core.scale = Vector2.ONE * (0.48 * s)
		_head_glow.scale = Vector2.ONE * (0.55 * s)
		_trail.width = 8.5 * s

	_head_core.modulate = core_col
	_head_core.visible = true
	_head_glow.visible = true
	var gm := _head_glow.material as ShaderMaterial
	gm.set_shader_parameter("glow_color", main_col)
	gm.set_shader_parameter("brightness", 1.45 if is_meteor else 1.25)
	gm.set_shader_parameter("opacity", 0.92 if is_meteor else 0.72)

	var tg := Gradient.new()
	tg.set_color(0, Color(main_col.r, main_col.g, main_col.b, 0.0))
	tg.add_point(0.65, Color(main_col.r, main_col.g, main_col.b, 0.72 if is_arrow else 0.85))
	tg.set_color(tg.get_point_count() - 1, Color(core_col.r, core_col.g, core_col.b, 0.96))
	_trail.gradient = tg
	_trail.modulate.a = 1.0

	var ctrl: Vector2 = (from_pos + to_pos) * 0.5 + Vector2(0.0, -arc_height)
	var max_pts: int = 8 if is_arrow else (10 if is_meteor else 7)
	var prev_pos: Vector2 = from_pos

	_active_tween = create_tween()
	_active_tween.set_ignore_time_scale(true)
	_active_tween.tween_method(func(t: float) -> void:
		var u: float = 1.0 - t
		var cur: Vector2 = from_pos * (u * u) + ctrl * (2.0 * u * t) + to_pos * (t * t)
		_head_core.position = cur
		_head_glow.position = cur
		var vel: Vector2 = cur - prev_pos
		if vel.length_squared() > 0.01:
			_head_core.rotation = vel.angle()
		prev_pos = cur
		_trail_points.append(cur)
		if _trail_points.size() > max_pts:
			_trail_points.pop_front()
		_trail.clear_points()
		for p: Vector2 in _trail_points:
			_trail.add_point(p)
	, 0.0, 1.0, maxf(0.08, duration)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if is_meteor else Tween.TRANS_LINEAR)

	_active_tween.tween_callback(func() -> void:
		_head_core.visible = false
		_head_glow.visible = false
		arrived.emit(to_pos)
		if on_arrive.is_valid():
			on_arrive.call(to_pos)
	)
	_active_tween.tween_property(_trail, "modulate:a", 0.0, 0.14)
	_active_tween.tween_callback(_finish_and_recycle)


func _finish_and_recycle() -> void:
	if not _is_playing:
		return
	_is_playing = false
	visible = false
	_trail.clear_points()
	_trail_points.clear()
	finished.emit(self)


func force_stop() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = false
	visible = false
	_trail.clear_points()
	_trail_points.clear()
