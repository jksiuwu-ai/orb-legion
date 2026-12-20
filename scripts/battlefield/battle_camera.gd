class_name BattleCamera
extends Camera3D

## HD-2D (Octopath Traveler 0 style) low-angle horizontal diorama camera.
## Enemy party on LEFT, player party on RIGHT, OrbBoard cleanly below.

@export var pitch_degrees: float = 44.0
@export var target_center: Vector3 = Vector3(0.0, 0.15, 0.72)
@export var world_half_width: float = 6.15
@export var base_distance: float = 14.5
@export var upper_area_top_ratio: float = 0.09
@export var upper_area_bottom_ratio: float = 0.62

var _zoom_factor: float = 1.03
var _pan_offset: Vector3 = Vector3.ZERO
var _mode_center_x: float = 0.0
var _pan_tween: Tween = null
var _touches: Dictionary = {} # touch_index -> Vector2
var _last_pinch_dist: float = 0.0
var _last_pinch_mid: Vector2 = Vector2.ZERO
var _stage_bg: MeshInstance3D = null
var _stage_mat: ShaderMaterial = null
var _stage_tex_aspect: float = 1.3333
var _backdrop_scroll_x: float = 0.0
var _scroll_tween: Tween = null
var _tint_tween: Tween = null
const BACKDROP_SHADER: Shader = preload("res://assets/shaders/backdrop_mirror_scroll.gdshader")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom_factor - 0.08)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_zoom_factor + 0.08)
	elif event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		if _touches.size() < 2:
			_last_pinch_dist = 0.0
			_last_pinch_mid = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_touches[d.index] = d.position
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var cur_dist: float = p0.distance_to(p1)
			var cur_mid: Vector2 = (p0 + p1) * 0.5
			if _last_pinch_dist > 10.0 and cur_dist > 10.0:
				_zoom_factor = clampf(_zoom_factor * (_last_pinch_dist / cur_dist), 0.55, 1.15)
			if _last_pinch_mid != Vector2.ZERO:
				var delta_mid: Vector2 = cur_mid - _last_pinch_mid
				var pan_scale: float = 0.014 * _zoom_factor
				_pan_offset.x = clampf(_pan_offset.x - delta_mid.x * pan_scale, -4.5, 4.5)
				_pan_offset.z = clampf(_pan_offset.z - delta_mid.y * pan_scale, -4.5, 4.5)
			_last_pinch_dist = cur_dist
			_last_pinch_mid = cur_mid
			_update_framing()


func _set_zoom(new_zoom: float) -> void:
	_zoom_factor = clampf(new_zoom, 0.55, 1.15)
	_update_framing()


func _ready() -> void:
	fov = 38.0
	keep_aspect = Camera3D.KEEP_WIDTH
	_mode_center_x = HexGrid.combat_center_x()
	_setup_stage_backdrop()
	get_viewport().size_changed.connect(_update_framing)
	_update_framing()


func set_mode_center_x_immediate(target_x: float) -> void:
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	_pan_offset = Vector3.ZERO
	_mode_center_x = target_x
	_update_framing()


func pan_to_x(target_x: float, duration: float = 0.72) -> void:
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	_pan_offset = Vector3.ZERO
	_pan_tween = create_tween()
	_pan_tween.tween_method(func(val: float) -> void:
		_mode_center_x = val
		_update_framing()
	, _mode_center_x, target_x, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _setup_stage_backdrop() -> void:
	var tex := load("res://assets/textures/forest_2d_stage.png") as Texture2D
	if tex == null:
		return
	_stage_tex_aspect = float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_stage_mat = ShaderMaterial.new()
	_stage_mat.shader = BACKDROP_SHADER
	_stage_mat.set_shader_parameter("albedo_tex", tex)
	_stage_mat.set_shader_parameter("scroll_x", 0.0)
	_stage_mat.set_shader_parameter("tint_color", Color(1.0, 1.0, 1.0, 1.0))
	_stage_mat.set_shader_parameter("horizon_glow_strength", 0.0)
	_stage_mat.set_shader_parameter("horizon_glow_color", Color(1.0, 0.36, 0.14, 1.0))

	_stage_bg = MeshInstance3D.new()
	_stage_bg.name = "ForestStageBackdrop"
	_stage_bg.mesh = quad
	_stage_bg.material_override = _stage_mat
	_stage_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stage_bg)


func scroll_backdrop_march(delta_uv: float = 0.24, duration: float = 0.72) -> void:
	if _stage_mat == null:
		return
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	# Decreasing scroll_x shifts texture RIGHT on screen so party marching LEFT looks natural
	var start_x: float = _backdrop_scroll_x
	var end_x: float = start_x - delta_uv
	_scroll_tween = create_tween()
	_scroll_tween.tween_method(func(val: float) -> void:
		_backdrop_scroll_x = val
		if _stage_mat != null:
			_stage_mat.set_shader_parameter("scroll_x", val)
	, start_x, end_x, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


const WAVE_STAGE_THEMES: Array[Dictionary] = [
	{"name": "晨光森境", "tint": Color(1.00, 1.00, 1.00), "glow": 0.00, "gcol": Color(1.00, 0.88, 0.56)}, # W1-3
	{"name": "金黃林道", "tint": Color(0.98, 0.89, 0.68), "glow": 0.06, "gcol": Color(1.00, 0.72, 0.30)}, # W4-6
	{"name": "暮色沼林", "tint": Color(0.92, 0.76, 0.56), "glow": 0.12, "gcol": Color(1.00, 0.58, 0.24)}, # W7-9
	{"name": "紫霧邊境", "tint": Color(0.78, 0.64, 0.82), "glow": 0.16, "gcol": Color(0.82, 0.44, 0.96)}, # W10-12
	{"name": "緋紅荒原", "tint": Color(0.88, 0.58, 0.52), "glow": 0.22, "gcol": Color(1.00, 0.42, 0.20)}, # W13-15
	{"name": "斷柱戰場", "tint": Color(0.76, 0.52, 0.46), "glow": 0.28, "gcol": Color(1.00, 0.36, 0.16)}, # W16-18
	{"name": "暗影回廊", "tint": Color(0.60, 0.50, 0.68), "glow": 0.32, "gcol": Color(0.92, 0.32, 0.52)}, # W19-21
	{"name": "血月外城", "tint": Color(0.72, 0.42, 0.44), "glow": 0.38, "gcol": Color(1.00, 0.28, 0.18)}, # W22-24
	{"name": "熔岩禁地", "tint": Color(0.66, 0.40, 0.36), "glow": 0.44, "gcol": Color(1.00, 0.34, 0.12)}, # W25-27
	{"name": "暗影王座", "tint": Color(0.56, 0.36, 0.40), "glow": 0.50, "gcol": Color(1.00, 0.24, 0.16)}, # W28-30
]


static func get_stage_index(wave_1based: int) -> int:
	return clampi(int((wave_1based - 1) / 3), 0, WAVE_STAGE_THEMES.size() - 1)


static func get_stage_name(wave_1based: int) -> String:
	return str(WAVE_STAGE_THEMES[get_stage_index(wave_1based)]["name"])


func set_wave_atmosphere(wave_1based: int, _total_waves: int = 30, duration: float = 0.75) -> String:
	if _stage_mat == null:
		return ""
	var stage_idx: int = get_stage_index(wave_1based)
	var theme: Dictionary = WAVE_STAGE_THEMES[stage_idx]
	var target_tint: Color = theme["tint"]
	var target_glow_str: float = float(theme["glow"])
	var target_glow_col: Color = theme["gcol"]

	if _tint_tween != null and _tint_tween.is_valid():
		_tint_tween.kill()
	var cur_tint: Color = _stage_mat.get_shader_parameter("tint_color")
	var cur_gs: float = float(_stage_mat.get_shader_parameter("horizon_glow_strength"))
	var cur_gc: Color = _stage_mat.get_shader_parameter("horizon_glow_color")
	_tint_tween = create_tween()
	_tint_tween.parallel().tween_method(func(c: Color) -> void:
		if _stage_mat != null: _stage_mat.set_shader_parameter("tint_color", c)
	, cur_tint, target_tint, duration)
	_tint_tween.parallel().tween_method(func(v: float) -> void:
		if _stage_mat != null: _stage_mat.set_shader_parameter("horizon_glow_strength", v)
	, cur_gs, target_glow_str, duration)
	_tint_tween.parallel().tween_method(func(c: Color) -> void:
		if _stage_mat != null: _stage_mat.set_shader_parameter("horizon_glow_color", c)
	, cur_gc, target_glow_col, duration)
	return str(theme["name"])


func _update_framing() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var aspect: float = vp_size.x / vp_size.y
	var fov_rad: float = deg_to_rad(fov)
	var half_hfov_tan: float = tan(fov_rad * 0.5)
	var min_dist_for_width: float = world_half_width / maxf(0.1, half_hfov_tan)
	var dist: float = maxf(base_distance, min_dist_for_width) * _zoom_factor

	var pitch_rad: float = deg_to_rad(pitch_degrees)
	var offset_y: float = sin(pitch_rad) * dist
	var offset_z: float = cos(pitch_rad) * dist

	var effective_center: Vector3 = Vector3(_mode_center_x, target_center.y, target_center.z) + _pan_offset
	global_position = effective_center + Vector3(0.0, offset_y, offset_z)
	look_at(effective_center, Vector3.UP)

	var upper_mid_ratio: float = (upper_area_top_ratio + upper_area_bottom_ratio) * 0.5
	var ndc_shift_y: float = (0.5 - upper_mid_ratio) * 2.0
	var vertical_fov_half_tan: float = half_hfov_tan / maxf(0.25, aspect)
	h_offset = 0.0
	v_offset = -ndc_shift_y * dist * vertical_fov_half_tan

	# Position unified 2D forest stage cleanly behind all 3D units using normal hardware depth testing.
	if _stage_bg != null:
		var bg_dist: float = dist + 14.0
		var visible_w: float = 2.0 * bg_dist * half_hfov_tan
		var visible_h: float = 2.0 * bg_dist * vertical_fov_half_tan
		var band_h_ratio: float = 0.78
		var top_crop_ratio: float = 0.20
		var target_h: float = visible_h * band_h_ratio
		var target_w: float = maxf(visible_w * 1.16, target_h * _stage_tex_aspect)
		var q_mesh := _stage_bg.mesh as QuadMesh
		if q_mesh != null:
			q_mesh.size = Vector2(target_w, target_h)
		# Shift up by top_crop_ratio so the grass horizon sits behind the back row of units.
		var bg_v_offset: float = -ndc_shift_y * bg_dist * vertical_fov_half_tan
		var local_y: float = bg_v_offset + visible_h * (0.5 + top_crop_ratio - band_h_ratio * 0.5)
		# Centered background (no horizontal pan needed with 9x7 layout)
		_stage_bg.position = Vector3(0.0, local_y, -bg_dist)
