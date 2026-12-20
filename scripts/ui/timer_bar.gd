class_name TimerBar
extends PanelContainer

const COLOR_SAFE: Color = Color(0.22, 0.78, 0.44, 1.0)
const COLOR_WARN: Color = Color(0.95, 0.74, 0.18, 1.0)
const COLOR_DANGER: Color = Color(0.96, 0.22, 0.20, 1.0)
const COLOR_IDLE: Color = Color(0.28, 0.34, 0.46, 0.85)

@onready var _status_label: Label = $Margin/HBox/StatusLabel
@onready var _fill_bg: ColorRect = $Margin/HBox/BarTrack
@onready var _fill_bar: ColorRect = $Margin/HBox/BarTrack/BarFill
@onready var _time_label: Label = $Margin/HBox/TimeLabel

var _ratio: float = 1.0
var _pulse_time: float = 0.0
var _tick_cooldown: float = 0.0
var _is_counting: bool = false
var _base_pos: Vector2 = Vector2.ZERO
var _has_base_pos: bool = false
var _panel_style: StyleBoxFlat = null


func _ready() -> void:
	_fill_bg.resized.connect(_apply_fill_width)
	_status_label.visible = false
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.08, 0.10, 0.14, 0.92)
	_panel_style.border_color = Color(0.32, 0.40, 0.48, 0.65)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(8)
	add_theme_stylebox_override("panel", _panel_style)
	set_idle()


func _process(delta: float) -> void:
	if not _is_counting or not visible:
		return
	if not _has_base_pos:
		_base_pos = position
		_has_base_pos = true

	var urgency: float = clampf(1.0 - _ratio / 0.55, 0.0, 1.0)
	if urgency <= 0.0:
		_reset_fx()
		return

	_pulse_time += delta * lerpf(6.0, 22.0, urgency)
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time)

	# Escalating bar pulse & bright flash as time runs out
	var base_col: Color = COLOR_WARN.lerp(COLOR_DANGER, clampf(urgency * 1.35, 0.0, 1.0))
	_fill_bar.color = base_col.lerp(Color(1.0, 0.92, 0.85, 1.0), pulse * urgency * 0.52)

	# Border warning glow
	if _panel_style != null:
		var border_col: Color = COLOR_WARN.lerp(COLOR_DANGER, urgency)
		border_col.a = lerpf(0.55, 1.0, pulse)
		_panel_style.border_color = border_col
		_panel_style.set_border_width_all(2 + int(round(urgency * 2.0)))

	# Countdown label color & pulse scale
	_time_label.add_theme_color_override("font_color", COLOR_WARN.lerp(Color(1.0, 0.28, 0.24, 1.0), urgency))
	var sc: float = 1.0 + pulse * urgency * 0.22
	_time_label.pivot_offset = _time_label.size * 0.5
	_time_label.scale = Vector2(sc, sc)

	# Increasing micro-shake in danger zone (< 35% remaining)
	if _ratio < 0.35:
		var shake_amp: float = lerpf(0.0, 5.5, clampf((0.35 - _ratio) / 0.35, 0.0, 1.0))
		position = _base_pos + Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp * 0.5, shake_amp * 0.5))
	else:
		position = _base_pos

	# Timer warning VFX is now rendered directly on the OrbBoard (OrbBoardFx).
	_tick_cooldown = 0.0


func _reset_fx() -> void:
	if _has_base_pos:
		position = _base_pos
	_time_label.scale = Vector2.ONE
	_time_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	if _panel_style != null:
		_panel_style.border_color = Color(0.32, 0.40, 0.48, 0.65)
		_panel_style.set_border_width_all(2)


func set_idle() -> void:
	_ratio = 1.0
	_is_counting = false
	_pulse_time = 0.0
	_tick_cooldown = 0.0
	visible = false
	_reset_fx()
	_time_label.text = "%.1fs" % GameConstants.DRAG_TIME_LIMIT
	_fill_bar.color = COLOR_IDLE
	_apply_fill_width()


func update_timer(remaining: float, total: float) -> void:
	_ratio = clampf(remaining / maxf(0.01, total), 0.0, 1.0)
	_is_counting = true
	visible = true
	_time_label.text = "%.1fs" % remaining
	if _ratio > 0.55:
		_fill_bar.color = COLOR_SAFE
	elif _ratio > 0.24:
		_fill_bar.color = COLOR_WARN
	else:
		_fill_bar.color = COLOR_DANGER
	_apply_fill_width()


func set_resolving() -> void:
	_is_counting = false
	visible = false
	_reset_fx()
	_fill_bar.color = COLOR_IDLE


func set_locked(_msg: String = "本波已轉珠") -> void:
	_ratio = 0.0
	_is_counting = false
	visible = false
	_reset_fx()
	_time_label.text = "--"
	_fill_bar.color = COLOR_IDLE
	_apply_fill_width()


func _apply_fill_width() -> void:
	if _fill_bg == null or _fill_bar == null:
		return
	_fill_bar.position = Vector2.ZERO
	_fill_bar.size = Vector2(_fill_bg.size.x * _ratio, _fill_bg.size.y)
