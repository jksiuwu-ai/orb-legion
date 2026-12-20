extends Control

## Standalone VFX Preview Scene (dev/test only — zero impact on main game flow).
## Previews ALL 5 distinct classes (Basic + Skill), Enemy/BOSS Slam, Death, Heal, Shield, Card & Jackpot.

const EFFECTS: Array[Array] = [
	["warrior_charge", "戰蓄力"],
	["assassin_charge", "刺蓄力"],
	["archer_charge", "弓蓄力"],
	["mage_charge", "法蓄力"],
	["priest_charge", "牧蓄力"],
	["warrior_basic", "戰士普"],
	["warrior_skill", "戰士技"],
	["assassin_basic", "刺客普"],
	["assassin_skill", "刺客技"],
	["archer_basic", "弓手普"],
	["archer_skill", "弓手技"],
	["mage_basic", "法師普"],
	["mage_skill", "法師技"],
	["priest_basic", "牧師普"],
	["priest_skill", "牧師技"],
	["enemy_basic", "敵人普"],
	["boss_slam", "BOSS重"],
	["crit_attack", "暴擊X"],
	["death", "死亡"],
	["heal", "治療"],
]
const ELEMENTS: Array[Array] = [
	["fire", "火"],
	["ice", "冰"],
	["lightning", "雷"],
	["dark", "暗"],
	["light", "光"],
]

var _vfx_player: VfxPlayer
var _stage: Node2D
var _target_sprite: Sprite2D
var _caster_pos: Vector2 = Vector2(560.0, 560.0)
var _target_base_pos: Vector2 = Vector2(280.0, 540.0)
var _target_base_scale: Vector2 = Vector2(0.55, 0.55)
var _target_tween: Tween = null
var _title_lbl: Label
var _stats_lbl: Label
var _cur_effect: String = "warrior_basic"
var _cur_element: String = "fire"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_stage()
	_vfx_player = VfxPlayer.new()
	_vfx_player.name = "VfxPlayer"
	add_child(_vfx_player)
	_vfx_player.set_shake_target_2d(_stage)
	_build_ui()

	var args: PackedStringArray = OS.get_cmdline_user_args()
	var auto_play: bool = false
	for i in range(args.size()):
		if args[i] == "--effect" and i + 1 < args.size():
			_cur_effect = args[i + 1]
			auto_play = true
		elif args[i] == "--element" and i + 1 < args.size():
			_cur_element = args[i + 1]
			auto_play = true
	_update_labels()
	if auto_play:
		call_deferred("_play_current")


func _build_stage() -> void:
	_stage = Node2D.new()
	_stage.name = "PreviewStage"
	add_child(_stage)

	var bg := Sprite2D.new()
	var bg_tex := load("res://assets/textures/forest_2d_stage.png") as Texture2D
	if bg_tex != null:
		bg.texture = bg_tex
		bg.position = Vector2(360.0, 540.0)
		bg.scale = Vector2(1.15, 1.15)
		bg.modulate = Color(0.52, 0.62, 0.62, 1.0)
	_stage.add_child(bg)

	var shadow := Sprite2D.new()
	shadow.texture = VfxTextures.get_soft_glow()
	shadow.position = _target_base_pos + Vector2(0.0, 108.0)
	shadow.scale = Vector2(2.1, 0.52)
	shadow.modulate = Color(0.0, 0.0, 0.0, 0.65)
	_stage.add_child(shadow)

	_target_sprite = Sprite2D.new()
	var sp_tex := load("res://assets/sprites/rune_style/goblin.png") as Texture2D
	if sp_tex != null:
		_target_sprite.texture = sp_tex
	_target_sprite.position = _target_base_pos
	_target_sprite.scale = _target_base_scale
	_stage.add_child(_target_sprite)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)

	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.04
	top_panel.anchor_right = 0.96
	top_panel.anchor_top = 0.03
	top_panel.anchor_bottom = 0.13
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.05, 0.09, 0.10, 0.88)
	tsb.border_color = Color(0.95, 0.82, 0.42, 0.92)
	tsb.set_border_width_all(2)
	tsb.set_corner_radius_all(12)
	top_panel.add_theme_stylebox_override("panel", tsb)
	layer.add_child(top_panel)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	top_panel.add_child(tv)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56, 1.0))
	tv.add_child(_title_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.add_theme_font_size_override("font_size", 15)
	_stats_lbl.add_theme_color_override("font_color", Color(0.75, 0.92, 0.86, 0.95))
	tv.add_child(_stats_lbl)

	var bot := PanelContainer.new()
	bot.anchor_left = 0.03
	bot.anchor_right = 0.97
	bot.anchor_top = 0.64
	bot.anchor_bottom = 0.98
	bot.add_theme_stylebox_override("panel", tsb)
	layer.add_child(bot)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 12)
	bm.add_theme_constant_override("margin_right", 12)
	bm.add_theme_constant_override("margin_top", 10)
	bm.add_theme_constant_override("margin_bottom", 10)
	bot.add_child(bm)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bm.add_child(bv)

	var el_row := HBoxContainer.new()
	el_row.add_theme_constant_override("separation", 6)
	bv.add_child(el_row)
	for e: Array in ELEMENTS:
		var eb := Button.new()
		eb.text = e[1]
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eb.custom_minimum_size = Vector2(0, 36)
		var pal: Dictionary = VfxEffectConfig.element_palette(e[0])
		eb.add_theme_color_override("font_color", pal["main"])
		var eid: String = e[0]
		eb.pressed.connect(func() -> void:
			_cur_element = eid
			_update_labels()
			_play_current()
		)
		el_row.add_child(eb)

	var fx_grid := GridContainer.new()
	fx_grid.columns = 5
	fx_grid.add_theme_constant_override("h_separation", 6)
	fx_grid.add_theme_constant_override("v_separation", 6)
	bv.add_child(fx_grid)
	for f: Array in EFFECTS:
		var fb := Button.new()
		fb.text = f[1]
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0, 42)
		fb.add_theme_font_size_override("font_size", 15)
		var fid: String = f[0]
		fb.pressed.connect(func() -> void:
			_cur_effect = fid
			_update_labels()
			_play_current()
		)
		fx_grid.add_child(fb)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	bv.add_child(action_row)

	var replay_btn := Button.new()
	replay_btn.text = "重播目前特效 (Space)"
	replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay_btn.custom_minimum_size = Vector2(0, 42)
	replay_btn.pressed.connect(_play_current)
	action_row.add_child(replay_btn)

	var stress_btn := Button.new()
	stress_btn.text = "連播 20 次壓測"
	stress_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stress_btn.custom_minimum_size = Vector2(0, 42)
	stress_btn.pressed.connect(_run_stress_test_20)
	action_row.add_child(stress_btn)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_SPACE: _play_current()
		KEY_Q: _cur_element = "fire"; _play_current()
		KEY_W: _cur_element = "ice"; _play_current()
		KEY_E: _cur_element = "lightning"; _play_current()
		KEY_R: _cur_element = "dark"; _play_current()
		KEY_T: _cur_element = "light"; _play_current()
	_update_labels()


func _play_current() -> void:
	var tp: Vector2 = _target_base_pos + Vector2(0.0, 12.0)
	match _cur_effect:
		"warrior_charge": _vfx_player.play_class_charge(GameConstants.ClassType.WARRIOR, tp, 1.15)
		"assassin_charge": _vfx_player.play_class_charge(GameConstants.ClassType.ASSASSIN, tp, 1.15)
		"archer_charge": _vfx_player.play_class_charge(GameConstants.ClassType.ARCHER, tp, 1.15)
		"mage_charge": _vfx_player.play_class_charge(GameConstants.ClassType.MAGE, tp, 1.15)
		"priest_charge": _vfx_player.play_class_charge(GameConstants.ClassType.PRIEST, tp, 1.15)
		"warrior_basic": _vfx_player.play_class_basic(GameConstants.ClassType.WARRIOR, _caster_pos, tp, false)
		"warrior_skill": _vfx_player.play_class_skill(GameConstants.ClassType.WARRIOR, _caster_pos, tp, true)
		"assassin_basic": _vfx_player.play_class_basic(GameConstants.ClassType.ASSASSIN, _caster_pos, tp, false)
		"assassin_skill": _vfx_player.play_class_skill(GameConstants.ClassType.ASSASSIN, _caster_pos, tp, true)
		"archer_basic": _vfx_player.play_class_basic(GameConstants.ClassType.ARCHER, _caster_pos, tp, false)
		"archer_skill": _vfx_player.play_class_skill(GameConstants.ClassType.ARCHER, _caster_pos, tp, true)
		"mage_basic": _vfx_player.play_class_basic(GameConstants.ClassType.MAGE, _caster_pos, tp, false)
		"mage_skill": _vfx_player.play_class_skill(GameConstants.ClassType.MAGE, _caster_pos, tp, true)
		"priest_basic": _vfx_player.play_class_basic(GameConstants.ClassType.PRIEST, _caster_pos, tp, false)
		"priest_skill": _vfx_player.play_class_skill(GameConstants.ClassType.PRIEST, _caster_pos, tp, true)
		"enemy_basic": _vfx_player.play_enemy_basic(_caster_pos, tp, false, false)
		"boss_slam": _vfx_player.play_boss_slam(tp)
		"crit_attack": _vfx_player.play_crit_mark(tp, 1.0, true)
		"death": _vfx_player.play_death(tp, _cur_element)
		"heal": _vfx_player.play_heal(tp)
		"shield": _vfx_player.play_shield(tp)
		"jackpot": _vfx_player.play_jackpot(tp)
		_: _vfx_player.play_impact(_cur_effect, tp, Vector2.LEFT, _cur_element)
	_play_target_reaction()
	_update_labels()


func _play_target_reaction() -> void:
	if _target_tween != null and _target_tween.is_valid():
		_target_tween.kill()
	var is_skill: bool = ("skill" in _cur_effect or _cur_effect == "boss_slam" or _cur_effect == "jackpot")
	var kb: float = 28.0 if is_skill else 10.0
	_target_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	_target_sprite.position = _target_base_pos + Vector2(-kb, 0.0)
	_target_sprite.scale = Vector2(_target_base_scale.x * 0.88, _target_base_scale.y * 1.14)
	_target_tween = create_tween()
	_target_tween.set_ignore_time_scale(true)
	_target_tween.parallel().tween_property(_target_sprite, "modulate", Color.WHITE, 0.16)
	_target_tween.parallel().tween_property(_target_sprite, "position", _target_base_pos, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_target_tween.parallel().tween_property(_target_sprite, "scale", _target_base_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _run_stress_test_20() -> void:
	for _i in range(20):
		_play_current()
	_update_labels()


func _process(_delta: float) -> void:
	if _vfx_player != null:
		_stats_lbl.text = "使用中：%d ｜ 物件池可用：%d ｜ FPS：%d" % [
			_vfx_player.get_active_count(),
			_vfx_player.get_pool_count(),
			Engine.get_frames_per_second(),
		]


func _update_labels() -> void:
	if _title_lbl == null:
		return
	var label_name: String = _cur_effect
	for f: Array in EFFECTS:
		if f[0] == _cur_effect:
			label_name = f[1]
			break
	_title_lbl.text = "目前特效：%s" % label_name
