extends Node3D

@onready var _orb_board: OrbBoardController = $CanvasLayer/OrbBoard
@onready var _timer_bar: TimerBar = $CanvasLayer/TimerBar
@onready var _hud: HUD = $CanvasLayer/HUD
@onready var _battlefield: Battlefield = $Battlefield
@onready var _camera: BattleCamera = $Camera3D

var _roster_queue: ClassRosterQueue
var _wave_spawner: WaveSpawner
var _deployment: DeploymentController
var _upgrade_modal: UpgradeModal
var _bench_bar: BenchBar
var _fps_label: Label
enum Phase { PREP, STRATEGY, COMBAT }

var _fps_timer: float = 0.0
var _phase: Phase = Phase.PREP
var _in_combat: bool = false
var _has_rolled_this_prep: bool = false
var _game_ended: bool = false
const DEFAULT_MAX_DEPLOY: int = 3
const MAX_DEPLOY_CAP: int = 6

var _spire_map: SpireMapView = null
var _shop_modal: ShopModal = null
var _inventory_panel: InventoryPanel = null
var _inventory_btn: Button = null
var _inventory_open: bool = false
var _spire_floors: Array[Array] = []
var _spire_reachable_ids: Dictionary = {}
var _spire_current_floor: int = -1
var _spire_current_node: Dictionary = {}
var _owned_relics: Array[Dictionary] = []
var _inventory_items: Array[Dictionary] = []
var _star_orb_threshold: int = 5
var _golden_dice_count: int = 0
var _guardian_idol_count: int = 0
var _has_merchant_vip: bool = false
var _lucky_coin_count: int = 0
var _elixir_vial_count: int = 0
var _pending_elite_bonus: bool = false
var _return_to_map_after_buff: bool = false
var _is_starter_relic: bool = false
var _sub_wave_buff_pending: bool = false
var _linear_mode: bool = true
var _linear_wave: int = 1
var _gold: int = 0
var _last_turn_combos: int = 0
var _waves_since_event: int = 0
var _pending_next_wave_after_modal: bool = false

var _combat_speed: float = 1.0
var _global_skill_bonus: float = 1.0
var _summon_level_bonus: int = 0
var _wave_regen_pct: float = 0.0
var _max_deploy_count: int = DEFAULT_MAX_DEPLOY
var _buffs: Dictionary = {
	"atk_mult": 1.0,
	"aspd_mult": 1.0,
	"crit_bonus": 0.0,
	"cd_reduction": 0.0,
	"lifesteal": 0.0,
	"dmg_reduction": 0.0,
	"thorns": 0.0,
	"regen_pct": 0.0,
}
var _evolution_queue: Array[UnitActor] = []
var _is_evolving: bool = false


func _ready() -> void:
	# Default Master volume lowered to 30%
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, false)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(0.30))

	CombatStats.reset()
	_roster_queue = ClassRosterQueue.new()

	_orb_board.turn_drag_started.connect(_on_turn_drag_started)
	_orb_board.timer_updated.connect(_on_timer_updated)
	_orb_board.resolution_started.connect(_on_resolution_started)
	_orb_board.combo_step_triggered.connect(_on_combo_step_triggered)
	_orb_board.turn_resolved.connect(_on_turn_resolved)

	var base: PlayerBase = _battlefield.get_player_base()
	if base != null:
		base.hp_changed.connect(_hud.update_base_hp)
		base.base_destroyed.connect(_on_base_destroyed)
		base.reset_hp()

	var cm: LaneCombatManager = _battlefield.get_combat_manager()
	if cm != null:
		cm.player_team_wiped.connect(_on_base_destroyed)
		cm.skill_cast_started.connect(_on_skill_cast_started)
		cm.hit_vfx_triggered.connect(_on_hit_vfx_triggered)
		cm.class_vfx_triggered.connect(_on_class_vfx_triggered)
		cm.player_unit_died.connect(_on_player_unit_died)

	_wave_spawner = WaveSpawner.new()
	_wave_spawner.name = "WaveSpawner"
	add_child(_wave_spawner)
	_wave_spawner.setup(_battlefield)
	_wave_spawner.wave_changed.connect(_on_wave_changed)
	_wave_spawner.sub_wave_changed.connect(_on_sub_wave_changed)
	_wave_spawner.sub_wave_cleared.connect(_on_sub_wave_cleared)
	_wave_spawner.wave_cleared.connect(_on_wave_cleared)
	_wave_spawner.all_waves_cleared.connect(_on_all_waves_cleared)

	_deployment = DeploymentController.new()
	_deployment.name = "DeploymentController"
	add_child(_deployment)
	_deployment.setup(_camera, _battlefield)
	_deployment.strategy_only = true
	_deployment.max_deploy_count = _max_deploy_count
	_deployment.unit_moved.connect(_on_unit_moved)
	_deployment.unit_recalled.connect(_on_unit_recalled)
	_deployment.deploy_cap_reached.connect(_on_deploy_cap_reached)

	var canvas_layer: CanvasLayer = $CanvasLayer
	_bench_bar = null

	_unit_hud = UnitHudOverlay.new()
	_unit_hud.name = "UnitHudOverlay"
	_unit_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_unit_hud.anchor_bottom = 0.565
	canvas_layer.add_child(_unit_hud)
	canvas_layer.move_child(_unit_hud, 0)
	_unit_hud.setup(_camera, _battlefield)

	_upgrade_modal = UpgradeModal.new()
	_upgrade_modal.name = "UpgradeModal"
	canvas_layer.add_child(_upgrade_modal)
	_upgrade_modal.upgrade_chosen.connect(_on_upgrade_chosen)

	_vfx_player = VfxPlayer.new()
	_vfx_player.name = "VfxPlayer"
	add_child(_vfx_player)

	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.position = Vector2(14, 86)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_label.add_theme_font_size_override("font_size", 15)
	_fps_label.add_theme_color_override("font_color", Color(0.65, 1.0, 0.72, 0.88))
	_fps_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_fps_label.add_theme_constant_override("outline_size", 4)
	_fps_label.text = "FPS: --"
	canvas_layer.add_child(_fps_label)

	_hud.setup_speed_buttons(_on_speed_selected)
	_hud.setup_refresh_button(_on_restart_pressed)
	_hud.setup_start_button(_on_start_battle_pressed)
	_hud.set_start_button_visible(false)
	_hud.setup_dev_tools(_on_dev_action)

	_build_inventory_ui(canvas_layer)
	_build_shop_modal(canvas_layer)
	_deployment.board_top_ratio = 0.62
	_deployment.blocker_controls.clear()
	if _upgrade_modal != null:
		_deployment.blocker_controls.append(_upgrade_modal)
	if _shop_modal != null:
		_deployment.blocker_controls.append(_shop_modal)
	if _inventory_panel != null:
		_deployment.blocker_controls.append(_inventory_panel)
	if _hud.get_dev_panel() != null:
		_deployment.blocker_controls.append(_hud.get_dev_panel())

	# Start centered on the 9x7 battlefield (left Enemy | right Player)
	_battlefield.set_combat_paused(true)
	_battlefield.set_phase_labels(false, 0, _max_deploy_count)
	_camera.set_mode_center_x_immediate(HexGrid.combat_center_x())
	_camera.set_wave_atmosphere(1, WaveSpawner.TOTAL_WAVES, 0.05)
	_battlefield.set_wave_firefly_color(1, WaveSpawner.TOTAL_WAVES)
	Engine.time_scale = 1.0

	# Linear 30-wave run: choose 1 starter relic, then start Wave 1 directly!
	# Keep deployment ENABLED even during starter relic / card draft / shop modals!
	_gold = 0
	_hud.update_gold(_gold)
	_linear_wave = 1
	_waves_since_event = 0
	_wave_spawner.prepare_linear_wave(_linear_wave)
	_orb_board.set_input_enabled(false)
	_deployment.strategy_only = true
	_deployment.combat_bench_only = false
	_deployment.max_deploy_count = _max_deploy_count
	_deployment.set_enabled(true)
	_is_starter_relic = true
	_show_relic_choice_modal("🎁 開局祝福：選擇 1 件初始遺物")


var _unit_hud: UnitHudOverlay = null
var _vfx_player: VfxPlayer = null


func _on_hit_vfx_triggered(world_pos: Vector3, effect_id: String, element_name: String, dir: Vector2) -> void:
	if _vfx_player == null or _camera == null or not _in_combat:
		return
	if _camera.is_position_behind(world_pos):
		return
	var sp: Vector2 = _camera.unproject_position(world_pos)
	match effect_id:
		"heal":
			_vfx_player.play_heal(sp)
		"death":
			_vfx_player.play_death(sp, "fire" if element_name == "boss" else element_name, 1.0, element_name == "boss")
		_:
			_vfx_player.play_impact(effect_id, sp, dir, element_name, 0.50 if effect_id == "normal_attack" else 0.90, effect_id != "normal_attack")


func _on_class_vfx_triggered(mode: String, cls_type: int, from_pos: Vector3, to_pos: Vector3, flag_a: bool, flag_b: bool) -> void:
	if _vfx_player == null or _camera == null:
		return
	if _camera.is_position_behind(to_pos):
		return
	var from_sp: Vector2 = _camera.unproject_position(from_pos) if not _camera.is_position_behind(from_pos) else _camera.unproject_position(to_pos)
	var to_sp: Vector2 = _camera.unproject_position(to_pos)
	match mode:
		"basic":
			_vfx_player.play_class_basic(cls_type as GameConstants.ClassType, from_sp, to_sp, flag_a)
		"skill":
			_vfx_player.play_class_skill(cls_type as GameConstants.ClassType, from_sp, to_sp, flag_a)
		"enemy":
			_vfx_player.play_enemy_basic(from_sp, to_sp, flag_a, flag_b)
		"boss_slam":
			_vfx_player.play_boss_slam(to_sp)
		"buff":
			_vfx_player.play_buff_burst(to_sp)


func _process(delta: float) -> void:
	if _fps_label == null:
		return
	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


func _on_skill_cast_started(caster: UnitActor, accent_color: Color, skill_name: String = "") -> void:
	if not _in_combat or not is_instance_valid(caster):
		return
	if _vfx_player != null and _camera != null:
		var wp: Vector3 = caster.global_position + Vector3(0.0, 0.55, 0.0)
		if not _camera.is_position_behind(wp):
			var sp: Vector2 = _camera.unproject_position(wp)
			_vfx_player.play_class_charge(caster.stats.class_type, sp, 1.0)
	if _unit_hud != null:
		_unit_hud.show_skill_name_popup(caster.global_position, accent_color, skill_name)
	# Crisp 1.18x caster bounce
	caster.scale = Vector3(1.18, 1.18, 1.18)
	var btw: Tween = caster.create_tween()
	btw.tween_property(caster, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_speed_selected(speed: float) -> void:
	_combat_speed = speed
	if _in_combat:
		Engine.time_scale = _combat_speed
		if _vfx_player != null:
			_vfx_player.set_base_time_scale(_combat_speed)


func _on_sub_wave_cleared(floor_num: int, cleared_sw: int, total_sw: int) -> void:
	if _game_ended:
		return
	_in_combat = false
	Engine.time_scale = 1.0
	if _vfx_player != null:
		_vfx_player.set_base_time_scale(1.0)
	_deployment.combat_bench_only = false
	_deployment.set_enabled(false)
	_battlefield.set_combat_paused(true)
	_wave_spawner.set_process(false)
	_battlefield.return_all_units_to_base()
	# Small breather heal (8% max HP) between sub-waves so 6-wave climbs stay fair
	for a: UnitActor in _battlefield.get_alive_player_units():
		var h_amt: float = a.stats.heal(a.stats.max_hp * 0.08)
		if h_amt > 0.5:
			CombatStats.record_heal(a, a, h_amt)
			a.play_heal()
	_hud.set_status_text("%dF 第 %d/%d 波完成！選擇迷你強化後進入下一波…" % [floor_num, cleared_sw, total_sw])
	await get_tree().create_timer(0.45).timeout
	if _game_ended:
		return
	_battlefield.clear_all_enemies()
	_wave_spawner.prepare_next_sub_wave()
	_sub_wave_buff_pending = true
	_orb_board.set_input_enabled(false)
	_deployment.set_enabled(true)
	_hud.set_start_button_visible(false)
	_show_sub_wave_mini_buffs(floor_num, cleared_sw)


func _show_sub_wave_mini_buffs(floor_num: int, cleared_sw: int) -> void:
	# 7 mini-buff cards (~30% strength of normal buffs, ZERO overlap with Relic effects!)
	var pool: Array[Dictionary] = [
		{"kind": "mini_atk", "color": Color(0.96, 0.42, 0.32), "title": "微幅戰意", "desc": "全隊攻擊力 +6%"},
		{"kind": "mini_hp", "color": Color(0.46, 0.90, 0.56), "title": "體魄微調", "desc": "全隊最大生命 +7.5%"},
		{"kind": "mini_crit", "color": Color(0.98, 0.74, 0.28), "title": "銳利直覺", "desc": "全隊暴擊率 +4.5%"},
		{"kind": "mini_thorns", "color": Color(0.76, 0.84, 0.50), "title": "棘刺微甲", "desc": "全隊受擊反傷 +10%"},
		{"kind": "mini_regen", "color": Color(0.50, 0.98, 0.80), "title": "甘露微潤", "desc": "戰鬥每 3 秒回復 +2.5% 生命"},
		{"kind": "mini_dmgred", "color": Color(0.48, 0.72, 0.96), "title": "護盾微強", "desc": "全隊減傷 +4.5%"},
		{"kind": "mini_heal_now", "color": Color(0.36, 0.96, 0.58), "title": "即時包紮", "desc": "立刻回復全隊 12% 最大生命"},
	]
	pool.shuffle()
	var choices: Array[Dictionary] = [pool[0], pool[1], pool[2]]
	var m_title: String = ("第 %d 波完成（+%d G）！選擇強化" % [floor_num, cleared_sw]) if _linear_mode else ("%dF 第 %d 波完成！選擇迷你強化" % [floor_num, cleared_sw])
	_upgrade_modal.show_choices(choices, 0, m_title)


func _on_sub_wave_changed(floor_num: int, sub_wave: int, total_sub_waves: int, is_mini_boss: bool, is_grand_boss: bool) -> void:
	_hud._wave_text = "%dF｜%d/%d波" % [floor_num, sub_wave, total_sub_waves]
	_hud._refresh_status_header()
	if is_grand_boss:
		_hud.set_status_text("👑 塔頂大 BOSS 降臨！！全力擊破！")
	elif is_mini_boss:
		_hud.set_status_text("⚠ 第 %d 層小 BOSS 降臨！小心應戰！" % floor_num)
	elif sub_wave > 1:
		_hud.set_status_text("%dF 第 %d/%d 波來襲！（存活隊員小幅回復 8%% 生命）" % [floor_num, sub_wave, total_sub_waves])


func _on_wave_changed(current_wave: int, total_waves: int) -> void:
	_hud.update_wave(current_wave, total_waves)
	_in_combat = false
	_has_rolled_this_prep = false
	_battlefield.set_combat_paused(true)
	_battlefield.set_phase_labels(false, _battlefield.get_deployed_player_units().size(), _max_deploy_count)
	_wave_spawner.set_process(false)
	_battlefield.clear_all_enemies()
	_wave_spawner.preview_wave_opening()
	_hud.set_start_button_visible(false)
	if _linear_mode:
		_enter_prep_phase()
		return
	if _spire_map != null:
		_enter_prep_phase()
		return
	if current_wave > 1:
		_battlefield.return_all_units_to_base()
		if _wave_regen_pct > 0.0:
			for a: UnitActor in _battlefield.get_alive_player_units():
				var h_amt: float = a.stats.heal(a.stats.max_hp * _wave_regen_pct)
				CombatStats.record_heal(a, a, h_amt)
				a.play_heal()
		_orb_board.set_input_enabled(false)
		_deployment.set_enabled(false)
		if _bench_bar != null:
			_bench_bar.set_interactive(false)
			_bench_bar.refresh(true)
		_timer_bar.set_locked("請選擇 3 選 1 強化")
		_show_roguelite_upgrades(current_wave - 1)
		return
	_enter_prep_phase()


func _enter_prep_phase() -> void:
	if _game_ended:
		return
	# Every turn starts directly in Strategy Phase (enemy opening squad already visible!)
	_phase = Phase.STRATEGY
	_in_combat = false
	_has_rolled_this_prep = false
	Engine.time_scale = 1.0
	_battlefield.set_combat_paused(true)
	var deployed_cnt: int = _battlefield.get_deployed_player_units().size()
	_battlefield.set_phase_labels(false, deployed_cnt, _max_deploy_count)
	_deployment.strategy_only = true
	_deployment.combat_bench_only = false
	_deployment.max_deploy_count = _max_deploy_count
	_deployment.set_enabled(true)
	if _bench_bar != null:
		_bench_bar.set_interactive(true)
		_bench_bar.refresh(true)
	_orb_board.set_input_enabled(true)
	_timer_bar.set_idle()
	var w_cur: int = _linear_wave if _linear_mode else (_wave_spawner._current_wave_idx + 1)
	var w_tot: int = WaveSpawner.TOTAL_WAVES if _linear_mode else _wave_spawner._waves.size()
	_hud.set_start_button_visible(false)
	if _linear_mode:
		if WaveSpawner.is_grand_boss_wave(w_cur):
			_hud.set_status_text("👑 第 %d/%d 波【最終大 BOSS】！轉珠強化並佈陣後按 START！" % [w_cur, w_tot])
		elif WaveSpawner.is_mini_boss_wave(w_cur):
			_hud.set_status_text("⚠ 第 %d/%d 波【小王】！轉珠並佈陣後按 START！" % [w_cur, w_tot])
		else:
			_hud.set_status_text("第 %d/%d 波：轉珠召喚／升級，佈陣後按 START！" % [w_cur, w_tot])
	else:
		var sw_cur: int = _wave_spawner._current_sub_wave + 1
		var sw_tot: int = WaveSpawner.SUB_WAVES_PER_FLOOR
		var is_boss_sw: bool = (sw_cur == sw_tot)
		if is_boss_sw and _wave_spawner._is_boss_floor:
			_hud.set_status_text("👑 %dF 塔頂大 BOSS 波！轉珠強化並佈陣後按 START！" % (_spire_current_floor + 1))
		elif is_boss_sw:
			_hud.set_status_text("⚠ %dF 第 %d/%d 波【小 BOSS】！轉珠並佈陣後按 START！" % [_spire_current_floor + 1, sw_cur, sw_tot])
		else:
			_hud.set_status_text("%dF 第 %d/%d 波：請先轉珠召喚／升級角色，佈陣後按 START！" % [_spire_current_floor + 1, sw_cur, sw_tot])


func _show_roguelite_upgrades(cleared_wave: int) -> void:
	# 10 distinct stackable global Buff cards (no unit star-up cards!)
	var pool: Array[Dictionary] = [
		{"kind": "buff_atk", "color": Color(0.96, 0.36, 0.28), "title": "狂戰之怒", "desc": "全隊攻擊力 +20%"},
		{"kind": "buff_hp", "color": Color(0.45, 0.92, 0.56), "title": "鋼鐵體魄", "desc": "全隊最大生命 +25% 並回滿血"},
		{"kind": "buff_aspd", "color": Color(0.38, 0.88, 0.96), "title": "疾風加速", "desc": "全隊攻擊速度 +18%"},
		{"kind": "buff_crit", "color": Color(0.98, 0.72, 0.24), "title": "致命銳利", "desc": "全隊暴擊率 +15%"},
		{"kind": "buff_skill", "color": Color(1.0, 0.86, 0.34), "title": "奧義增幅", "desc": "所有[技]角色技能效果 +30%"},
		{"kind": "buff_cd", "color": Color(0.66, 0.54, 1.0), "title": "冷卻縮減", "desc": "所有[技]角色技能冷卻 -18%"},
		{"kind": "buff_ls", "color": Color(0.92, 0.28, 0.48), "title": "吸血契約", "desc": "全隊造成傷害回復 15% 生命"},
		{"kind": "buff_thorns", "color": Color(0.76, 0.82, 0.52), "title": "荊棘護甲", "desc": "全隊受傷 -15% 並反彈 35% 傷害"},
		{"kind": "buff_lv", "color": Color(1.0, 0.92, 0.50), "title": "連擊祝福", "desc": "每次轉珠召喚額外 +1 Level"},
		{"kind": "buff_regen", "color": Color(0.52, 1.0, 0.82), "title": "聖光泉源", "desc": "戰鬥每 3 秒回復全隊 8% 生命"},
		{"kind": "buff_wave_regen", "color": Color(0.36, 0.94, 0.56), "title": "營火休整", "desc": "每回合結束回復全隊 25% 最大生命"},
	]
	if _max_deploy_count < MAX_DEPLOY_CAP:
		pool.append({"kind": "buff_deploy", "color": Color(0.42, 0.95, 0.72), "title": "軍團擴編", "desc": "最大出場人數 +1（目前 %d/%d）" % [_max_deploy_count, MAX_DEPLOY_CAP]})
	pool.shuffle()
	var choices: Array[Dictionary] = [pool[0], pool[1], pool[2]]
	_upgrade_modal.show_choices(choices, cleared_wave)


func _on_upgrade_chosen(choice: Dictionary) -> void:
	var kind: String = str(choice.get("kind", ""))
	if kind == "evolve":
		var u: UnitActor = choice.get("unit") as UnitActor
		var branch: Dictionary = choice.get("branch", {})
		if is_instance_valid(u) and u.stats.is_alive():
			u.apply_evolution_visual(branch)
			var sb: float = float(branch.get("skill_bonus", 0.0))
			if sb > 0.0:
				_global_skill_bonus += sb
				_battlefield.set_global_skill_bonus(_global_skill_bonus)
			if _vfx_player != null and not _camera.is_position_behind(u.global_position):
				_vfx_player.play_star_burst(_camera.unproject_position(u.global_position + Vector3(0.0, 0.55, 0.0)))
			OrbFeedback.play_level_up()
			var t_lbl: String = "三轉" if u.stats.evolution_tier >= 2 else "二轉"
			_hud.set_status_text("✨ %s成功：%s Lv.%d！" % [t_lbl, u.stats.evolution_name, u.stats.level])
			if u.stats.can_evolve():
				_evolution_queue.push_front(u)
		_is_evolving = false
		_process_next_evolution_or_resume()
		return

	match kind:
		"buff_atk":
			_buffs["atk_mult"] = float(_buffs["atk_mult"]) + 0.20
		"buff_hp":
			for a: UnitActor in _battlefield.get_alive_player_units():
				a.stats.max_hp *= 1.25
				a.stats.hp = a.stats.max_hp
				a.sync_hp()
				a.play_heal()
		"buff_aspd":
			_buffs["aspd_mult"] = float(_buffs["aspd_mult"]) + 0.18
		"buff_crit":
			_buffs["crit_bonus"] = float(_buffs["crit_bonus"]) + 0.15
		"buff_skill":
			_global_skill_bonus += 0.30
			_battlefield.set_global_skill_bonus(_global_skill_bonus)
		"buff_cd":
			_buffs["cd_reduction"] = minf(0.60, float(_buffs["cd_reduction"]) + 0.18)
		"buff_ls":
			_buffs["lifesteal"] = float(_buffs["lifesteal"]) + 0.15
		"buff_thorns":
			_buffs["dmg_reduction"] = minf(0.55, float(_buffs["dmg_reduction"]) + 0.15)
			_buffs["thorns"] = float(_buffs["thorns"]) + 0.35
		"buff_lv":
			_summon_level_bonus += 1
		"buff_regen":
			_buffs["regen_pct"] = float(_buffs["regen_pct"]) + 0.08
		"buff_wave_regen":
			_wave_regen_pct += 0.25
		"buff_deploy":
			_max_deploy_count = mini(MAX_DEPLOY_CAP, _max_deploy_count + 1)
			_deployment.max_deploy_count = _max_deploy_count
			_battlefield.update_deploy_label(_battlefield.get_deployed_player_units().size(), _max_deploy_count)
		"mini_atk":
			_buffs["atk_mult"] = float(_buffs["atk_mult"]) + 0.06
		"mini_hp":
			for a: UnitActor in _battlefield.get_alive_player_units():
				var add_h: float = a.stats.max_hp * 0.075
				a.stats.max_hp += add_h
				a.stats.hp = minf(a.stats.max_hp, a.stats.hp + add_h)
				a.sync_hp()
		"mini_crit":
			_buffs["crit_bonus"] = float(_buffs["crit_bonus"]) + 0.045
		"mini_thorns":
			_buffs["thorns"] = float(_buffs["thorns"]) + 0.10
		"mini_regen":
			_buffs["regen_pct"] = float(_buffs["regen_pct"]) + 0.025
		"mini_dmgred":
			_buffs["dmg_reduction"] = minf(0.65, float(_buffs["dmg_reduction"]) + 0.045)
		"mini_heal_now":
			for a: UnitActor in _battlefield.get_alive_player_units():
				var hm: float = a.stats.heal(a.stats.max_hp * 0.12)
				if hm > 0.5:
					CombatStats.record_heal(a, a, hm)
					a.play_heal()
		"relic":
			var r_data: Dictionary = choice.get("relic", {})
			_apply_relic(r_data)
			if _is_starter_relic:
				_is_starter_relic = false
				_enter_prep_phase()
				return
			if _pending_next_wave_after_modal:
				_start_next_linear_wave()
				return
			_advance_spire_after_node()
			return
		"equip":
			var it_data: Dictionary = choice.get("item", {})
			if not it_data.is_empty():
				_inventory_items.append(it_data)
				if _inventory_panel != null:
					_inventory_panel.refresh_items(_inventory_items)
				_update_inventory_btn_text()
				_hud.set_status_text("獲得裝備：%s（點擊右邊「道具」拖曳裝備）" % str(it_data.get("name", "")))
			if _pending_next_wave_after_modal:
				_start_next_linear_wave()
				return
			_advance_spire_after_node()
			return
		"gold_reward":
			var g_amt: int = int(choice.get("gold", 0))
			_gold += g_amt
			_hud.update_gold(_gold)
			OrbFeedback.play_level_up()
			_hud.set_status_text("💰 獲得 %d 金幣！" % g_amt)
		"event_sac_relic":
			for a: UnitActor in _battlefield.get_alive_player_units():
				a.stats.hp = maxf(1.0, a.stats.hp - a.stats.max_hp * 0.20)
				a.sync_hp()
			_pending_next_wave_after_modal = true
			_show_relic_choice_modal("🩸 血契祭壇：選擇 1 件永久遺物")
			return
		"event_heal_40":
			for a: UnitActor in _battlefield.get_alive_player_units():
				var eh: float = a.stats.heal(a.stats.max_hp * 0.40)
				if eh > 0.5:
					CombatStats.record_heal(a, a, eh)
					a.play_heal()
			_hud.set_status_text("🏕 營地修整：全隊回復 40% 生命！")
		"event_lv_2":
			var alive_allies: Array[UnitActor] = _battlefield.get_alive_player_units()
			alive_allies.shuffle()
			for k in range(mini(2, alive_allies.size())):
				var u_lv: UnitActor = alive_allies[k]
				u_lv.stats.set_level(u_lv.stats.level + 2)
				if _vfx_player != null and not _camera.is_position_behind(u_lv.global_position):
					_vfx_player.play_star_burst(_camera.unproject_position(u_lv.global_position + Vector3(0.0, 0.55, 0.0)))
			OrbFeedback.play_level_up()
			_hud.set_status_text("⚔ 戰術操練：隨機 2 名隊員 +2 等級！")
		"event_buy_buff":
			if _gold >= 80:
				_gold -= 80
				_hud.update_gold(_gold)
				_buffs["atk_mult"] = float(_buffs["atk_mult"]) + 0.16
				_buffs["dmg_reduction"] = minf(0.65, float(_buffs["dmg_reduction"]) + 0.08)
				OrbFeedback.play_level_up()
				_hud.set_status_text("🎲 賭徒強化：全隊攻 +16%、減傷 +8%！")
			else:
				_gold += 40
				_hud.update_gold(_gold)
				_hud.set_status_text("金幣不足，改領安慰獎 +40 G！")

	var cm: LaneCombatManager = _battlefield.get_combat_manager()
	if cm != null:
		cm.set_global_buffs(_buffs)

	if _pending_next_wave_after_modal:
		_start_next_linear_wave()
		return
	if _sub_wave_buff_pending:
		_sub_wave_buff_pending = false
		_enter_prep_phase()
		return
	if _return_to_map_after_buff:
		_return_to_map_after_buff = false
		if _pending_elite_bonus:
			_pending_elite_bonus = false
			_show_relic_choice_modal("☠ 精英獎勵！選擇 1 個遺物")
			return
		_open_spire_map()
		return
	_enter_prep_phase()


func _queue_evolutions_and_check() -> void:
	_evolution_queue.clear()
	for u: UnitActor in _battlefield.get_alive_player_units():
		if u.stats.can_evolve():
			_evolution_queue.append(u)
	_process_next_evolution_or_resume()


func _process_next_evolution_or_resume() -> void:
	while not _evolution_queue.is_empty():
		var u: UnitActor = _evolution_queue.pop_front()
		if not is_instance_valid(u) or not u.stats.can_evolve():
			continue
		_is_evolving = true
		_deployment.set_enabled(true)
		_orb_board.set_input_enabled(false)
		_hud.set_start_button_visible(false)
		var is_t3: bool = (u.stats.evolution_tier == 1)
		var branches: Array[Dictionary] = EvolutionCatalog.get_tier3_branches(u.stats.tier2_evolution_id) if is_t3 else EvolutionCatalog.get_branches(u.stats.class_type)
		if branches.is_empty():
			_is_evolving = false
			continue
		var choices: Array[Dictionary] = []
		var tag_t: String = "三轉" if is_t3 else "二轉"
		for b: Dictionary in branches:
			choices.append({
				"kind": "evolve",
				"unit": u,
				"branch": b,
				"color": b.get("color", Color(1.0, 0.85, 0.35)),
				"title": "%s：%s" % [tag_t, str(b.get("name", ""))],
				"desc": str(b.get("desc", "")),
			})
		var from_name: String = u.stats.evolution_name if is_t3 else u.stats.display_name
		_upgrade_modal.show_choices(choices, 0, "✨ %s Lv.%d %s！2 選 1 分支" % [from_name, u.stats.level, tag_t])
		return
	_deployment.set_enabled(true)
	if _bench_bar != null:
		_bench_bar.refresh(true)
	_refresh_start_btn_visibility()


func _on_bench_unit_clicked(u: UnitActor) -> void:
	if _phase == Phase.COMBAT or _game_ended:
		return
	var cur_deployed: int = _battlefield.get_deployed_player_units().size()
	if cur_deployed >= _max_deploy_count:
		_on_deploy_cap_reached(cur_deployed, _max_deploy_count)
		return
	if _battlefield.deploy_unit_from_bench(u):
		_battlefield.update_deploy_label(_battlefield.get_deployed_player_units().size(), _max_deploy_count)
		_bench_bar.refresh(true)
		_refresh_start_btn_visibility()


func _on_unit_recalled() -> void:
	_battlefield.update_deploy_label(_battlefield.get_deployed_player_units().size(), _max_deploy_count)
	if _bench_bar != null:
		_bench_bar.refresh(true)
	_refresh_start_btn_visibility()


func _on_unit_moved() -> void:
	_battlefield.update_deploy_label(_battlefield.get_deployed_player_units().size(), _max_deploy_count)
	if _bench_bar != null:
		_bench_bar.refresh(true)
	if _phase == Phase.COMBAT:
		_hud.set_status_text("替補角色已投入戰鬥！（%d/%d）" % [_battlefield.get_deployed_player_units().size(), _max_deploy_count])
		return
	_refresh_start_btn_visibility()


func _on_deploy_cap_reached(cur_count: int, max_count: int) -> void:
	_hud.set_status_text("上陣人數已滿（%d/%d）！拖曳角色往下回後備列，或抽「軍團擴編」" % [cur_count, max_count])


func _refresh_start_btn_visibility() -> void:
	if _phase == Phase.COMBAT or _game_ended or not _has_rolled_this_prep:
		_hud.set_start_button_visible(false)
		return
	var deployed_cnt: int = _battlefield.get_deployed_player_units().size()
	_hud.set_start_button_visible(deployed_cnt > 0, "START 開戰")


func _on_turn_drag_started() -> void:
	Engine.time_scale = 1.0
	_deployment.set_enabled(not _inventory_open and not _game_ended)
	_hud.on_turn_started()


func _on_timer_updated(remaining: float, total: float) -> void:
	_timer_bar.update_timer(remaining, total)


func _on_resolution_started() -> void:
	Engine.time_scale = 1.0
	_deployment.set_enabled(not _inventory_open and not _game_ended)
	_timer_bar.set_resolving()


func _on_combo_step_triggered(combo_count: int, match_info: Dictionary) -> void:
	_hud.show_combo_step(combo_count, match_info)
	if _game_ended:
		return
	var orb_cnt: int = int(match_info.get("count", 3))
	var tag: String = "（帶技能！）" if orb_cnt >= 5 else ""
	_hud.set_status_text("%d Combo！召喚 %s%s" % [combo_count, ClassCatalog.get_config(int(match_info["class_type"]) as GameConstants.ClassType).display_name, tag])


func _on_turn_resolved(all_matches: Array[Dictionary], total_combos: int) -> void:
	_last_turn_combos = total_combos
	_hud.show_turn_summary(all_matches, total_combos)
	if _game_ended:
		_orb_board.set_input_enabled(false)
		_timer_bar.set_locked("遊戲結束")
		return

	# Group matched combos by class:
	# - Each matched class summons 1 unit to the Bench
	# - Its Level equals how many groups (combos) of THAT class were matched (+ global bonus)
	# - If any group of that class had >= 5 orbs, it spawns as a skilled [技] unit
	var class_combos: Dictionary = {}
	var class_max_orbs: Dictionary = {}
	var class_order: Array[GameConstants.ClassType] = []
	for match_info: Dictionary in all_matches:
		var cls_type: GameConstants.ClassType = int(match_info["class_type"]) as GameConstants.ClassType
		var orb_count: int = int(match_info["count"])
		if not class_combos.has(cls_type):
			class_combos[cls_type] = 0
			class_max_orbs[cls_type] = 0
			class_order.append(cls_type)
		class_combos[cls_type] = int(class_combos[cls_type]) + 1
		class_max_orbs[cls_type] = maxi(int(class_max_orbs[cls_type]), orb_count)

	var is_turn_2_plus: bool = (_linear_wave > 1 if _linear_mode else (_spire_current_floor > 0 or _wave_spawner._current_sub_wave > 0))
	var acted_count: int = 0
	var full_bench: bool = false
	var summary_parts: Array[String] = []
	var has_fly_lvup: bool = false
	for cls_type: GameConstants.ClassType in class_order:
		var lv_amount: int = maxi(1, int(class_combos[cls_type]) + _summon_level_bonus)
		var max_orbs: int = int(class_max_orbs[cls_type])
		var cfg: ClassConfig = ClassCatalog.get_config(cls_type)
		var cname: String = cfg.display_name if cfg != null else "角色"

		if is_turn_2_plus:
			var existing: UnitActor = _battlefield.find_alive_class_unit(cls_type)
			if existing != null:
				var old_lv: int = existing.stats.level
				var unlocked_skill: bool = (max_orbs >= _star_orb_threshold and not existing.stats.has_skill)
				has_fly_lvup = true
				_battlefield.play_level_up_fly_fx(existing, lv_amount, max_orbs >= _star_orb_threshold)
				acted_count += 1
				var skill_note: String = "（解鎖[技]！）" if unlocked_skill else ""
				summary_parts.append("%s Lv.%d→%d%s" % [cname, old_lv, old_lv + lv_amount, skill_note])
				continue

		var data: CharacterData = _roster_queue.next_character(cls_type)
		if data == null:
			continue
		var orb_equiv_spawn: int = 5 if max_orbs >= _star_orb_threshold else max_orbs
		var spawned: UnitActor = _battlefield.spawn_player_unit_to_bench(data, orb_equiv_spawn, lv_amount)
		if spawned == null:
			full_bench = true
			continue
		acted_count += 1
		var skill_tag: String = "[技]" if max_orbs >= _star_orb_threshold else ""
		summary_parts.append("新 %s%s Lv.%d" % [skill_tag, cname, lv_amount])

	_deployment.set_enabled(true)

	# Safety: if player matched 0 orbs and has 0 units on field, let them roll again!
	if acted_count == 0 and _battlefield.get_alive_player_units().is_empty():
		_has_rolled_this_prep = false
		_orb_board.set_input_enabled(true)
		_timer_bar.set_idle()
		_hud.set_status_text("本次無連線，請再轉一次珠召喚角色！")
		return

	_has_rolled_this_prep = true
	_orb_board.set_input_enabled(false)
	_timer_bar.set_locked("拖曳後備角色上陣後按 START")
	if _bench_bar != null:
		_bench_bar.refresh(true)
	_refresh_start_btn_visibility()

	var msg: String = "、".join(summary_parts) if not summary_parts.is_empty() else "無新變化"
	if full_bench:
		msg += "｜後備列已滿！"
	msg += "（點下方後備列上陣，按 START 開戰）"
	_hud.set_status_text(msg)

	# Wait for flight VFX to land before checking Lv.10+ Evolutions
	if has_fly_lvup:
		await get_tree().create_timer(0.50).timeout
	_queue_evolutions_and_check()


func _on_start_battle_pressed() -> void:
	if _phase == Phase.COMBAT or _game_ended:
		return
	var deployed: Array[UnitActor] = _battlefield.get_deployed_player_units()
	if deployed.is_empty():
		_hud.set_status_text("請先點下方後備列把至少 1 隻角色派上戰場！")
		return

	# Phase.STRATEGY -> Phase.COMBAT
	_phase = Phase.COMBAT
	_in_combat = true
	_deployment.combat_bench_only = true
	_deployment.max_deploy_count = _max_deploy_count
	_deployment.set_enabled(true)
	_orb_board.set_input_enabled(false)
	if _bench_bar != null:
		_bench_bar.set_interactive(false)
	_hud.set_start_button_visible(false)
	_battlefield.set_phase_labels(true)
	_timer_bar.set_locked("決鬥進行中…")
	_battlefield.reset_overtime()

	var w_cur2: int = _linear_wave if _linear_mode else (_wave_spawner._current_wave_idx + 1)
	var w_tot2: int = WaveSpawner.TOTAL_WAVES if _linear_mode else _wave_spawner._waves.size()
	_hud.set_status_text("第 %d/%d 波開戰！全力迎擊！" % [w_cur2, w_tot2])
	OrbFeedback.play_start_battle()
	Engine.time_scale = _combat_speed
	if _vfx_player != null:
		_vfx_player.set_base_time_scale(_combat_speed)
	_battlefield.set_combat_paused(false)
	_wave_spawner.set_process(true)
	_wave_spawner.start_wave_reinforcements()


func _on_wave_cleared(cleared_wave: int) -> void:
	if _game_ended:
		return
	_in_combat = false
	Engine.time_scale = 1.0
	if _vfx_player != null:
		_vfx_player.set_base_time_scale(1.0)
	_deployment.combat_bench_only = false
	_deployment.set_enabled(false)
	_battlefield.set_combat_paused(true)
	_wave_spawner.set_process(false)

	if _linear_mode:
		if cleared_wave >= WaveSpawner.TOTAL_WAVES:
			_on_all_waves_cleared()
			return
		# Breather heal (8% max HP, +10% per 生命靈藥!) after every wave
		var rest_heal_pct: float = 0.08 + 0.10 * float(_elixir_vial_count)
		for a: UnitActor in _battlefield.get_alive_player_units():
			var bh: float = a.stats.heal(a.stats.max_hp * rest_heal_pct)
			if bh > 0.5:
				CombatStats.record_heal(a, a, bh)
				a.play_heal()
		# Adapted 30-wave relics trigger every 3 waves (matching original 10-floor pacing!)
		if cleared_wave % 3 == 0:
			if _guardian_idol_count > 0:
				var gh_pct: float = 0.20 * float(_guardian_idol_count)
				for a: UnitActor in _battlefield.get_alive_player_units():
					var gh: float = a.stats.heal(a.stats.max_hp * gh_pct)
					if gh > 0.5:
						CombatStats.record_heal(a, a, gh)
						a.play_heal()
			if _golden_dice_count > 0:
				var gbonus: float = 0.05 * float(_golden_dice_count)
				_buffs["atk_mult"] = float(_buffs["atk_mult"]) + gbonus
				_buffs["dmg_reduction"] = minf(0.60, float(_buffs["dmg_reduction"]) + gbonus)
				var cm_g: LaneCombatManager = _battlefield.get_combat_manager()
				if cm_g != null:
					cm_g.set_global_buffs(_buffs)
		# Fixed gold income balanced for fixed 100 G shop gear!
		var is_mb: bool = WaveSpawner.is_mini_boss_wave(cleared_wave)
		var gold_gain: int = (70 if is_mb else 35) + _last_turn_combos * 3 + _lucky_coin_count * 20
		_gold += gold_gain
		_hud.update_gold(_gold)
		# March LEFT + seamless mirrored backdrop scroll + 10-stage atmosphere shift every 3 waves!
		var next_w: int = mini(cleared_wave + 1, WaveSpawner.TOTAL_WAVES)
		var old_stage: int = BattleCamera.get_stage_index(cleared_wave)
		var new_stage: int = BattleCamera.get_stage_index(next_w)
		var stage_name: String = _camera.set_wave_atmosphere(next_w, WaveSpawner.TOTAL_WAVES, 0.75)
		if new_stage > old_stage and stage_name != "":
			_hud.set_status_text("🚩 進入新區域【%s】！（+%d G）" % [stage_name, gold_gain])
		else:
			_hud.set_status_text("第 %d 波勝利！全軍深入敵陣…（+%d G）" % [cleared_wave, gold_gain])
		_battlefield.play_march_left_transition(0.75)
		_camera.scroll_backdrop_march(0.24, 0.75)
		_battlefield.set_wave_firefly_color(next_w, WaveSpawner.TOTAL_WAVES)
		await get_tree().create_timer(0.78).timeout
		if _game_ended:
			return
		_battlefield.clear_all_enemies()
		_orb_board.set_input_enabled(false)
		_deployment.strategy_only = true
		_deployment.combat_bench_only = false
		_deployment.set_enabled(not _inventory_open and not _game_ended)
		_hud.set_start_button_visible(false)
		_pending_next_wave_after_modal = true
		if is_mb:
			_waves_since_event = 0
			_show_relic_choice_modal("☠ 小王討伐成功（+%d G）！選擇 1 件遺物" % gold_gain)
			return
		var trigger_event: bool = (_waves_since_event >= 3) or (randf() < 0.30)
		if trigger_event:
			_waves_since_event = 0
			_show_random_event_modal(cleared_wave, gold_gain)
			return
		_waves_since_event += 1
		_show_sub_wave_mini_buffs(cleared_wave, gold_gain)
		return

	if _wave_regen_pct > 0.0:
		for a: UnitActor in _battlefield.get_alive_player_units():
			var h_amt: float = a.stats.heal(a.stats.max_hp * _wave_regen_pct)
			CombatStats.record_heal(a, a, h_amt)
			a.play_heal()
	if _golden_dice_count > 0:
		var bonus: float = 0.05 * float(_golden_dice_count)
		_buffs["atk_mult"] = float(_buffs["atk_mult"]) + bonus
		_buffs["dmg_reduction"] = minf(0.60, float(_buffs["dmg_reduction"]) + bonus)
		var cm: LaneCombatManager = _battlefield.get_combat_manager()
		if cm != null:
			cm.set_global_buffs(_buffs)

	var ntype: String = str(_spire_current_node.get("type", "combat"))
	if ntype == "boss":
		_on_all_waves_cleared()
		return

	_hud.set_status_text("第 %d 層勝利！請選擇強化並前進下一層" % (_spire_current_floor + 1))
	await get_tree().create_timer(0.45).timeout
	if _game_ended:
		return
	_advance_spire_reachability()
	_pending_elite_bonus = (ntype == "elite")
	_return_to_map_after_buff = true
	_show_roguelite_upgrades(cleared_wave)


func _build_inventory_ui(canvas_layer: CanvasLayer) -> void:
	_inventory_panel = InventoryPanel.new()
	canvas_layer.add_child(_inventory_panel)
	_inventory_panel.item_equip_requested.connect(_on_item_equip_requested)
	_inventory_panel.close_requested.connect(func() -> void: _set_inventory_open(false))

	_inventory_btn = Button.new()
	_inventory_btn.name = "InventoryToggleBtn"
	_inventory_btn.z_index = 50
	_inventory_btn.anchor_left = 0.835
	_inventory_btn.anchor_right = 0.985
	_inventory_btn.anchor_top = 0.506
	_inventory_btn.anchor_bottom = 0.552
	_inventory_btn.offset_left = 0
	_inventory_btn.offset_top = 0
	_inventory_btn.offset_right = 0
	_inventory_btn.offset_bottom = 0
	_inventory_btn.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.22, 0.20, 0.92)
	sb.border_color = Color(0.95, 0.80, 0.36, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	_inventory_btn.add_theme_stylebox_override("normal", sb)
	_inventory_btn.add_theme_stylebox_override("hover", sb)
	_inventory_btn.add_theme_stylebox_override("pressed", sb)
	_inventory_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68, 1.0))
	_inventory_btn.pressed.connect(func() -> void: _set_inventory_open(not _inventory_open))
	canvas_layer.add_child(_inventory_btn)
	_update_inventory_btn_text()


func _update_inventory_btn_text() -> void:
	if _inventory_btn == null:
		return
	if _inventory_open:
		_inventory_btn.text = "返回轉珠"
	else:
		_inventory_btn.text = "🧰 道具(%d)" % _inventory_items.size()


func _set_inventory_open(open: bool) -> void:
	_inventory_open = open
	if _inventory_panel != null:
		_inventory_panel.visible = open
		if open:
			_inventory_panel.refresh_items(_inventory_items)
	if _orb_board != null:
		_orb_board.visible = not open
	# Prevent unit drag conflicts while dragging gear cards onto 3D units.
	if open:
		_deployment.set_enabled(false)
	elif _phase == Phase.STRATEGY:
		_deployment.combat_bench_only = false
		_deployment.set_enabled(true)
	elif _phase == Phase.COMBAT:
		_deployment.combat_bench_only = true
		_deployment.set_enabled(true)
	_update_inventory_btn_text()


func _on_item_equip_requested(item_index: int, screen_pos: Vector2) -> void:
	if item_index < 0 or item_index >= _inventory_items.size() or _unit_hud == null:
		return
	var target: UnitActor = _unit_hud.pick_unit_near_screen_pos(screen_pos)
	if target == null or not is_instance_valid(target) or not target.stats.is_alive():
		_hud.set_status_text("請把裝備拖到上方角色身上！")
		return
	if not target.stats.can_equip_more():
		_hud.set_status_text("%s 裝備已滿（3/3）！" % target.stats.display_name)
		return
	var item: Dictionary = _inventory_items[item_index]
	if target.stats.equip_item(item):
		_inventory_items.remove_at(item_index)
		target.sync_hp()
		if _vfx_player != null and not _camera.is_position_behind(target.global_position):
			_vfx_player.play_star_burst(_camera.unproject_position(target.global_position + Vector3(0.0, 0.55, 0.0)))
		OrbFeedback.play_level_up()
		_inventory_panel.refresh_items(_inventory_items)
		_update_inventory_btn_text()
		_hud.set_status_text("已裝備：%s → %s（%d/3）" % [str(item.get("name", "")), target.stats.display_name, target.stats.equipped_items.size()])


func _on_player_unit_died(unit: UnitActor) -> void:
	if not is_instance_valid(unit):
		return
	var dropped: Array[Dictionary] = unit.stats.pop_all_equipment()
	if not dropped.is_empty():
		for it: Dictionary in dropped:
			_inventory_items.append(it)
		if _inventory_panel != null and _inventory_open:
			_inventory_panel.refresh_items(_inventory_items)
		_update_inventory_btn_text()
		_hud.set_status_text("%s 陣亡，%d 件裝備已自動退回道具欄！" % [unit.stats.display_name, dropped.size()])


func _build_spire_map(canvas_layer: CanvasLayer) -> void:
	_spire_floors = SpireMapGenerator.generate_map()
	_spire_current_floor = -1
	_spire_reachable_ids.clear()
	for nd: Dictionary in _spire_floors[0]:
		_spire_reachable_ids[str(nd["id"])] = true
	_spire_map = SpireMapView.new()
	_spire_map.name = "SpireMapView"
	canvas_layer.add_child(_spire_map)
	_spire_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _upgrade_modal != null:
		canvas_layer.move_child(_upgrade_modal, -1)
	_spire_map.node_selected.connect(_on_spire_node_selected)


func _open_spire_map() -> void:
	if _spire_map == null:
		return
	_set_inventory_open(false)
	_hud.set_start_button_visible(false)
	_orb_board.set_input_enabled(false)
	_deployment.set_enabled(false)
	_spire_map.visible = true
	_spire_map.set_map_state(_spire_floors, _spire_reachable_ids, _spire_current_floor, _owned_relics)


func _on_spire_node_selected(node_data: Dictionary) -> void:
	var nid: String = str(node_data["id"])
	if not _spire_reachable_ids.has(nid):
		return
	node_data["visited"] = true
	_spire_current_node = node_data
	_spire_current_floor = int(node_data["floor"])
	var ntype: String = str(node_data["type"])

	match ntype:
		"relic":
			_spire_map.visible = false
			_show_relic_choice_modal("🔮 遺物祭壇：選擇 1 個永久遺物")
		"equip":
			_spire_map.visible = false
			_show_equip_choice_modal("🧰 寶箱裝備：選擇 1 件道具")
		"combat", "elite", "boss":
			_spire_map.visible = false
			var is_el: bool = (ntype == "elite")
			var is_bo: bool = (ntype == "boss")
			_wave_spawner.prepare_floor_battle(_spire_current_floor, is_el, is_bo)


func _advance_spire_reachability() -> void:
	_spire_reachable_ids.clear()
	for nxt_id_v in _spire_current_node.get("next", []):
		_spire_reachable_ids[str(nxt_id_v)] = true


func _advance_spire_after_node() -> void:
	_advance_spire_reachability()
	_open_spire_map()


func _show_relic_choice_modal(title_text: String) -> void:
	var owned_ids: Dictionary = {}
	for own: Dictionary in _owned_relics:
		owned_ids[str(own.get("id", ""))] = true
	var pool: Array[Dictionary] = []
	for cand: Dictionary in RelicCatalog.get_all():
		if not owned_ids.has(str(cand.get("id", ""))):
			pool.append(cand)
	if pool.is_empty():
		var fb_choices: Array[Dictionary] = [
			{"kind": "gold_reward", "gold": 150, "color": Color(1.0, 0.84, 0.22), "title": "💰 遺物已收集完畢：改領 150 G", "desc": "已擁有全部 20 件遺物！"},
		]
		if _upgrade_modal.get_parent() != null:
			_upgrade_modal.get_parent().move_child(_upgrade_modal, -1)
		_upgrade_modal.show_choices(fb_choices, 0, title_text)
		return
	pool.shuffle()
	var choices: Array[Dictionary] = []
	for i in range(mini(3, pool.size())):
		var r: Dictionary = pool[i]
		choices.append({
			"kind": "relic",
			"relic": r,
			"color": r.get("color", Color(0.68, 0.46, 1.0)),
			"title": "%s %s" % [str(r.get("icon", "")), str(r.get("name", ""))],
			"desc": str(r.get("desc", "")),
		})
	if _upgrade_modal.get_parent() != null:
		_upgrade_modal.get_parent().move_child(_upgrade_modal, -1)
	_upgrade_modal.show_choices(choices, 0, title_text)
	if _vfx_player != null:
		_vfx_player.play_card_reveal(Vector2(360.0, 960.0))


func _show_equip_choice_modal(title_text: String) -> void:
	var pool: Array[Dictionary] = EquipmentCatalog.get_all()
	pool.shuffle()
	var choices: Array[Dictionary] = []
	for i in range(mini(3, pool.size())):
		var it: Dictionary = pool[i]
		choices.append({
			"kind": "equip",
			"item": it,
			"color": it.get("color", Color(0.98, 0.78, 0.26)),
			"title": "%s %s" % [str(it.get("icon", "")), str(it.get("name", ""))],
			"desc": str(it.get("desc", "")),
		})
	if _upgrade_modal.get_parent() != null:
		_upgrade_modal.get_parent().move_child(_upgrade_modal, -1)
	_upgrade_modal.show_choices(choices, 0, title_text)
	if _vfx_player != null:
		_vfx_player.play_card_reveal(Vector2(360.0, 960.0))


func _apply_relic(r: Dictionary) -> void:
	if r.is_empty():
		return
	_owned_relics.append(r)
	var rid: String = str(r.get("id", ""))
	match rid:
		"hourglass":
			_orb_board.add_drag_time_bonus(1.0)
		"war_horn":
			_max_deploy_count = mini(MAX_DEPLOY_CAP, _max_deploy_count + 1)
			_deployment.max_deploy_count = _max_deploy_count
			_battlefield.update_deploy_label(_battlefield.get_deployed_player_units().size(), _max_deploy_count)
		"combo_badge":
			_summon_level_bonus += 1
		"star_orb":
			_star_orb_threshold = mini(_star_orb_threshold, 4)
		"blood_chalice":
			_buffs["lifesteal"] = float(_buffs["lifesteal"]) + 0.12
		"guardian_idol":
			_guardian_idol_count += 1
		"thunder_totem":
			_buffs["aspd_mult"] = float(_buffs["aspd_mult"]) + 0.15
		"arcane_crystal":
			_buffs["cd_reduction"] = minf(0.60, float(_buffs["cd_reduction"]) + 0.15)
		"war_amulet":
			_global_skill_bonus += 0.25
			_battlefield.set_global_skill_bonus(_global_skill_bonus)
		"golden_dice":
			_golden_dice_count += 1
		"merchant_vip":
			_has_merchant_vip = true
		"lucky_coin":
			_lucky_coin_count += 1
		"obsidian_shield":
			_buffs["dmg_reduction"] = minf(0.65, float(_buffs["dmg_reduction"]) + 0.12)
		"phoenix_feather":
			_buffs["phoenix_feather"] = int(_buffs.get("phoenix_feather", 0)) + 1
		"crimson_fang":
			_buffs["crit_bonus"] = float(_buffs["crit_bonus"]) + 0.12
			_buffs["crit_dmg_bonus"] = float(_buffs.get("crit_dmg_bonus", 0.0)) + 0.30
		"titan_heart":
			for a: UnitActor in _battlefield.get_alive_player_units():
				a.stats.max_hp *= 1.25
				a.stats.hp = minf(a.stats.max_hp, a.stats.hp * 1.25)
				a.sync_hp()
		"swift_banner":
			_buffs["swift_banner"] = int(_buffs.get("swift_banner", 0)) + 1
		"thorns_crown":
			_buffs["thorns"] = float(_buffs["thorns"]) + 0.45
		"elixir_vial":
			_elixir_vial_count += 1
		"first_strike":
			_buffs["first_strike"] = int(_buffs.get("first_strike", 0)) + 1
	var cm: LaneCombatManager = _battlefield.get_combat_manager()
	if cm != null:
		cm.set_global_buffs(_buffs)
	OrbFeedback.play_level_up()


func _on_base_destroyed() -> void:
	if _game_ended:
		return
	_game_ended = true
	_in_combat = false
	Engine.time_scale = 1.0
	if _vfx_player != null:
		_vfx_player.set_base_time_scale(1.0)
	_deployment.combat_bench_only = false
	_deployment.set_enabled(false)
	_orb_board.set_input_enabled(false)
	_hud.set_start_button_visible(false)
	_wave_spawner.stop_waves()
	_battlefield.set_combat_paused(true)
	_hud.show_game_result(false, _on_restart_pressed)


func _on_all_waves_cleared() -> void:
	if _game_ended:
		return
	_game_ended = true
	_in_combat = false
	Engine.time_scale = 1.0
	if _vfx_player != null:
		_vfx_player.set_base_time_scale(1.0)
	_deployment.set_enabled(false)
	_orb_board.set_input_enabled(false)
	_hud.set_start_button_visible(false)
	_hud.show_game_result(true, _on_restart_pressed)


func _build_shop_modal(canvas_layer: CanvasLayer) -> void:
	_shop_modal = ShopModal.new()
	canvas_layer.add_child(_shop_modal)
	_shop_modal.item_bought.connect(func(item: Dictionary, price: int) -> void:
		if _gold < price:
			return
		_gold -= price
		_hud.update_gold(_gold)
		_inventory_items.append(item)
		if _inventory_panel != null:
			_inventory_panel.refresh_items(_inventory_items)
		_update_inventory_btn_text()
		OrbFeedback.play_level_up()
		_shop_modal.update_state_after_buy(_gold, -1)
		_hud.set_status_text("已購買裝備：%s（-%d G）" % [str(item.get("name", "")), price])
	)
	_shop_modal.heal_bought.connect(func(price: int) -> void:
		if _gold < price:
			return
		_gold -= price
		_hud.update_gold(_gold)
		for a: UnitActor in _battlefield.get_alive_player_units():
			var hh: float = a.stats.heal(a.stats.max_hp * 0.30)
			if hh > 0.5:
				CombatStats.record_heal(a, a, hh)
				a.play_heal()
		OrbFeedback.play_heal()
		_shop_modal.update_state_after_heal(_gold)
		_hud.set_status_text("營地治療完成！全隊回復 30%% HP（-%d G）" % price)
	)
	_shop_modal.reroll_requested.connect(func(cost: int) -> void:
		if _gold < cost:
			return
		_gold -= cost
		_hud.update_gold(_gold)
		OrbFeedback.play_swap()
		_shop_modal.refresh_stock(_gold, _roll_shop_stock())
	)
	_shop_modal.closed.connect(func() -> void:
		if _pending_next_wave_after_modal:
			_start_next_linear_wave()
	)


func _roll_shop_stock() -> Array[Dictionary]:
	var pool: Array[Dictionary] = EquipmentCatalog.get_all()
	pool.shuffle()
	var stock: Array[Dictionary] = []
	for i in range(mini(3, pool.size())):
		stock.append(pool[i])
	return stock


func _start_next_linear_wave() -> void:
	_pending_next_wave_after_modal = false
	_linear_wave = mini(_linear_wave + 1, WaveSpawner.TOTAL_WAVES)
	_wave_spawner.prepare_linear_wave(_linear_wave)


func _show_random_event_modal(cleared_wave: int, gold_gain: int) -> void:
	var r: float = randf()
	if r < 0.45:
		# 45%: Fixed-price Equipment-only Shop (NO Relics! 75G if 商會金卡 owned else 100G)
		var shop_price: int = 75 if _has_merchant_vip else ShopModal.EQUIP_PRICE
		_hud.set_status_text("第 %d 波勝利（+%d G）！遇見神秘裝備商店！" % [cleared_wave, gold_gain])
		_shop_modal.open_shop(_gold, _roll_shop_stock(), shop_price)
		return
	if r < 0.65:
		# 20%: Free Relic Altar (3-choose-1)
		_show_relic_choice_modal("🔮 遺物祭壇（+%d G）：免費選擇 1 件遺物" % gold_gain)
		return
	if r < 0.85:
		# 20%: Treasure Chest (2 gear options OR take 110 G)
		var pool: Array[Dictionary] = EquipmentCatalog.get_all()
		pool.shuffle()
		var choices: Array[Dictionary] = [
			{"kind": "equip", "item": pool[0], "color": pool[0].get("color", Color(0.98, 0.78, 0.26)), "title": "%s %s" % [str(pool[0].get("icon", "")), str(pool[0].get("name", ""))], "desc": str(pool[0].get("desc", ""))},
			{"kind": "equip", "item": pool[1], "color": pool[1].get("color", Color(0.98, 0.78, 0.26)), "title": "%s %s" % [str(pool[1].get("icon", "")), str(pool[1].get("name", ""))], "desc": str(pool[1].get("desc", ""))},
			{"kind": "gold_reward", "gold": 110, "color": Color(1.0, 0.84, 0.22), "title": "💰 改拿 110 金幣", "desc": "放棄裝備，帶走 110 G 去商店運用"},
		]
		if _upgrade_modal.get_parent() != null:
			_upgrade_modal.get_parent().move_child(_upgrade_modal, -1)
		_upgrade_modal.show_choices(choices, 0, "🧰 寶藏箱（+%d G）：選擇 1 項戰利品" % gold_gain)
		if _vfx_player != null:
			_vfx_player.play_card_reveal(Vector2(360.0, 960.0))
		return
	# 15%: Random Risk-Reward Encounter (2-choose-1)
	var enc_idx: int = randi() % 3
	var enc_choices: Array[Dictionary] = []
	var enc_title: String = "🏕 奇遇事件（+%d G）" % gold_gain
	match enc_idx:
		0:
			enc_title = "🩸 血契祭壇（+%d G）" % gold_gain
			enc_choices = [
				{"kind": "event_sac_relic", "color": Color(0.92, 0.26, 0.42), "title": "獻祭 20% 生命", "desc": "全隊扣除 20% 當前 HP，換取 1 件永久遺物！"},
				{"kind": "event_heal_40", "color": Color(0.36, 0.96, 0.56), "title": "穩健離開並休整", "desc": "不冒風險，全隊回復 40% 最大生命"},
			]
		1:
			enc_title = "🏕 旅人營地（+%d G）" % gold_gain
			enc_choices = [
				{"kind": "event_heal_40", "color": Color(0.36, 0.96, 0.56), "title": "營火休整", "desc": "全隊回復 40% 最大生命"},
				{"kind": "event_lv_2", "color": Color(1.0, 0.84, 0.28), "title": "戰術特訓", "desc": "隨機 2 名隊員直接提升 +2 等級"},
			]
		_:
			enc_title = "🎲 神秘商人賭約（+%d G）" % gold_gain
			enc_choices = [
				{"kind": "event_buy_buff", "color": Color(0.98, 0.72, 0.24), "title": "投入 80 G 豪賭", "desc": "全隊永久攻 +16%、減傷 +8%（不足改領 +40 G）"},
				{"kind": "gold_reward", "gold": 65, "color": Color(1.0, 0.86, 0.34), "title": "收下小費離去", "desc": "安全獲得額外 +65 G"},
			]
	if _upgrade_modal.get_parent() != null:
		_upgrade_modal.get_parent().move_child(_upgrade_modal, -1)
	_upgrade_modal.show_choices(enc_choices, 0, enc_title)
	if _vfx_player != null:
		_vfx_player.play_card_reveal(Vector2(360.0, 960.0))


func _on_dev_action(action: String) -> void:
	if _game_ended:
		return
	var cm: LaneCombatManager = _battlefield.get_combat_manager()
	match action:
		"lv_add_1":
			_dev_set_or_add_levels(1, true)
		"lv_add_5":
			_dev_set_or_add_levels(5, true)
		"lv_set_10":
			_dev_set_or_add_levels(10, false)
		"lv_set_20":
			_dev_set_or_add_levels(20, false)
		"wave_next":
			_dev_jump_to_wave(mini(_linear_wave + 1, WaveSpawner.TOTAL_WAVES))
		"wave_10":
			_dev_jump_to_wave(10)
		"wave_20":
			_dev_jump_to_wave(20)
		"wave_28":
			_dev_jump_to_wave(28)
		"wave_30":
			_dev_jump_to_wave(30)
		"gold_500":
			_gold += 500
			_hud.update_gold(_gold)
			_hud.set_status_text("🛠 開發者模式：+500 G（目前 %d G）" % _gold)
		"open_shop":
			var sp: int = 75 if _has_merchant_vip else ShopModal.EQUIP_PRICE
			_pending_next_wave_after_modal = false
			_shop_modal.open_shop(_gold, _roll_shop_stock(), sp)
		"give_relic":
			_pending_next_wave_after_modal = false
			_show_relic_choice_modal("🛠 測試遺物：選擇 1 件遺物")
		"give_equip":
			_pending_next_wave_after_modal = false
			_show_equip_choice_modal("🛠 測試裝備：選擇 1 件裝備")
		"heal_full":
			for a: UnitActor in _battlefield.get_alive_player_units():
				a.stats.hp = a.stats.max_hp
				a.sync_hp()
				a.play_heal()
			_hud.set_status_text("🛠 開發者模式：全隊已回滿 HP")
		"god_on":
			if cm != null:
				cm.god_mode = true
			_hud.set_status_text("🛠 開發者模式：我方無敵 已開啟")
		"god_off":
			if cm != null:
				cm.god_mode = false
			_hud.set_status_text("🛠 開發者模式：我方無敵 已關閉")


func _dev_set_or_add_levels(val: int, is_add: bool) -> void:
	for a: UnitActor in _battlefield.get_alive_player_units():
		var target_lv: int = (a.stats.level + val) if is_add else val
		a.stats.set_level(maxi(1, target_lv))
		a.stats.hp = a.stats.max_hp
		a.sync_hp()
		if a._visual != null:
			a._visual.update_label(a.get_display_text())
		a.setup_skill_aura()
	_hud.set_status_text("🛠 開發者模式：已調整全員等級（%s%d）" % ["+" if is_add else "Lv.", val])
	_queue_evolutions_and_check()


func _dev_jump_to_wave(w_1based: int) -> void:
	_in_combat = false
	Engine.time_scale = 1.0
	if _vfx_player != null:
		_vfx_player.set_base_time_scale(1.0)
	_battlefield.set_combat_paused(true)
	_wave_spawner.set_process(false)
	_battlefield.clear_all_enemies()
	_linear_wave = clampi(w_1based, 1, WaveSpawner.TOTAL_WAVES)
	var st_name: String = _camera.set_wave_atmosphere(_linear_wave, WaveSpawner.TOTAL_WAVES, 0.45)
	_battlefield.set_wave_firefly_color(_linear_wave, WaveSpawner.TOTAL_WAVES)
	_wave_spawner.prepare_linear_wave(_linear_wave)
	_hud.set_status_text("🛠 跳轉至 W%d/30【%s】" % [_linear_wave, st_name])


func _on_restart_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
