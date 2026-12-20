class_name UnitActor
extends Node3D

var stats: UnitStatsRuntime
var _visual: UnitVisualBase
var _hp_fill: MeshInstance3D
var _hp_bg: MeshInstance3D
var _foot_shadow: MeshInstance3D
var _is_dying: bool = false
var _move_tween: Tween


func set_move_tween(tw: Tween) -> void:
	_move_tween = tw


func cancel_move_tween() -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = null


func _ready() -> void:
	_build_shell()


func _build_shell() -> void:
	if _foot_shadow != null:
		return

	# Semi-transparent circular fake shadow at y = 0.02 (no real-time shadows)
	_foot_shadow = MeshInstance3D.new()
	_foot_shadow.name = "FootShadow"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.01
	_foot_shadow.mesh = cyl
	_foot_shadow.position = Vector3(0.0, 0.02, 0.0)
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.42)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_foot_shadow.material_override = shadow_mat
	add_child(_foot_shadow)

	# 3D HP bar above unit
	_hp_bg = MeshInstance3D.new()
	_hp_bg.name = "HpBg"
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(0.72, 0.08, 0.04)
	_hp_bg.mesh = bg_box
	_hp_bg.position = Vector3(0.0, 0.98, 0.0)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.1, 0.1, 0.12, 0.9)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_bg.material_override = bg_mat
	add_child(_hp_bg)

	_hp_fill = MeshInstance3D.new()
	_hp_fill.name = "HpFill"
	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(0.68, 0.06, 0.05)
	_hp_fill.mesh = fill_box
	_hp_fill.position = Vector3(0.0, 0.98, 0.0)
	# 3D HP bar hidden (replaced by crisp 2D UnitHudOverlay)
	_hp_bg.visible = false
	_hp_fill.visible = false


func setup(p_stats: UnitStatsRuntime, color: Color) -> void:
	_build_shell()
	stats = p_stats
	position = Vector3(stats.x, 0.0, stats.z)

	if _hp_fill != null and _hp_fill.material_override is StandardMaterial3D:
		(_hp_fill.material_override as StandardMaterial3D).albedo_color = (
			Color(0.92, 0.28, 0.28, 1.0) if stats.is_enemy else Color(0.24, 0.84, 0.42, 1.0)
		)

	if not stats.is_enemy and stats.class_type == GameConstants.ClassType.WARRIOR:
		var idle_tex := load("res://assets/sprites/warrior_rune_idle.png") as Texture2D
		var atk_tex := load("res://assets/sprites/warrior_rune_attack.png") as Texture2D
		if idle_tex != null:
			var w_visual := SpriteUnitVisual.new()
			add_child(w_visual)
			w_visual.set_smooth_filter(true, 0.0052)
			w_visual.set_action_textures(idle_tex, atk_tex if atk_tex != null else idle_tex)
			_visual = w_visual
			var w_scale: float = _compute_total_scale()
			_visual.setup(_format_label(), color, w_scale, stats.is_enemy)
			sync_hp()
			return

	var sprite_key: String = _resolve_hd2d_sprite_key()
	var rune_path: String = "res://assets/sprites/rune_style/%s.png" % sprite_key
	var rune_tex: Texture2D = (load(rune_path) as Texture2D) if ResourceLoader.exists(rune_path) else null
	if rune_tex != null:
		var r_visual := SpriteUnitVisual.new()
		add_child(r_visual)
		r_visual.set_smooth_filter(true, 0.0046)
		r_visual.set_texture(rune_tex)
		_visual = r_visual
	else:
		var tex_path: String = "res://assets/sprites/hd2d/%s.png" % sprite_key
		var tex := load(tex_path) as Texture2D
		if tex != null:
			var sprite_visual := SpriteUnitVisual.new()
			add_child(sprite_visual)
			sprite_visual.set_texture(tex)
			_visual = sprite_visual
		else:
			var visual_node := PlaceholderUnitVisual.new()
			add_child(visual_node)
			_visual = visual_node

	var tier_scale: float = _compute_total_scale()
	_visual.setup(_format_label(), color, tier_scale, stats.is_enemy)
	if stats.is_enemy and _visual is SpriteUnitVisual:
		var sv := _visual as SpriteUnitVisual
		if stats.unit_id == "boss_orc":
			sv.set_boss_aura()
		elif stats.unit_id in ["shield_orc", "stone_troll", "frost_knight", "goblin_shaman", "dark_priest", "shadow_leap_wolf", "goblin_assassin", "poison_archer", "goblin_mage", "storm_beast"]:
			sv.set_tint(color.lerp(Color.WHITE, 0.42))
	sync_hp()


func _resolve_hd2d_sprite_key() -> String:
	if stats.is_enemy:
		match stats.unit_id:
			"goblin_archer", "poison_archer":
				return "goblin_archer"
			"wolf", "shadow_leap_wolf", "storm_beast":
				return "wolf"
			"brute", "boss_orc", "shield_orc", "stone_troll":
				return "brute"
			"wolf_rider", "frost_knight":
				return "wolf_rider"
			"goblin_shaman", "dark_priest":
				return "priest"
			"goblin_mage":
				return "mage"
			"goblin_assassin":
				return "assassin"
			_:
				return "goblin"
	match stats.class_type:
		GameConstants.ClassType.WARRIOR:
			return "warrior"
		GameConstants.ClassType.ASSASSIN:
			return "assassin"
		GameConstants.ClassType.ARCHER:
			return "archer"
		GameConstants.ClassType.MAGE:
			return "mage"
		GameConstants.ClassType.PRIEST:
			return "priest"
		_:
			return "warrior"


func _compute_total_scale() -> float:
	if stats == null:
		return 0.72
	var base_scale: float = 0.72
	if stats.is_enemy:
		if stats.unit_id == "boss_orc":
			return base_scale * 2.5
		if stats.unit_id in ["stone_troll", "storm_beast"]:
			return base_scale * 1.18
		if stats.unit_id in ["shield_orc", "frost_knight"]:
			return base_scale * 1.10
		return base_scale
	# Fixed crisp ally scale (no body-size bloat on level-up or evolution!)
	return base_scale


func sync_position() -> void:
	if stats != null:
		position.x = stats.x
		position.z = stats.z


func play_fly_in_from(start_pos: Vector3, target_pos: Vector3) -> void:
	position = start_pos
	var mid_pos: Vector3 = start_pos.lerp(target_pos, 0.5) + Vector3(0.0, 2.2, 0.0)
	var tw: Tween = create_tween()
	tw.tween_property(self, "position", mid_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", target_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func sync_hp() -> void:
	if stats == null or _hp_fill == null:
		return
	var ratio: float = stats.hp_ratio()
	_hp_fill.scale.x = maxf(0.001, ratio)
	_hp_fill.position.x = -0.34 * (1.0 - ratio)


func set_moving(moving: bool) -> void:
	if _visual != null and not _is_dying:
		_visual.set_moving(moving)


func play_attack() -> void:
	if _visual != null and not _is_dying:
		var dir_x: float = 1.0 if stats.is_enemy else -1.0
		_visual.play_attack(dir_x)


func play_hit() -> void:
	sync_hp()
	if _visual != null and not _is_dying:
		_visual.play_hit_flash()


func play_heal() -> void:
	sync_hp()
	if _visual != null and not _is_dying:
		_visual.play_heal_flash()


func empower_unit(orb_count: int, new_tier: GameConstants.SpawnTier) -> void:
	if stats == null or not stats.is_alive():
		return
	stats.upgrade_star_and_heal(orb_count, new_tier)
	sync_hp()
	if _visual != null and not _is_dying:
		_visual.update_label(_format_label())
		var target_s: Vector3 = Vector3.ONE * _compute_total_scale()
		var tw: Tween = _visual.create_tween()
		tw.tween_property(_visual, "scale", target_s, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_visual.play_heal_flash()


func apply_skyfall_buff(orb_count: int) -> void:
	if stats == null or not stats.is_alive():
		return
	stats.apply_skyfall_buff(orb_count)
	sync_hp()
	if _visual != null and not _is_dying:
		_visual.play_heal_flash()


func play_death_and_free() -> void:
	if _is_dying:
		return
	_is_dying = true
	cancel_move_tween()
	if _foot_shadow != null:
		_foot_shadow.visible = false
	if _hp_bg != null:
		_hp_bg.visible = false
	if _hp_fill != null:
		_hp_fill.visible = false
	if _visual != null:
		_visual.play_death()
	var tw: Tween = create_tween()
	tw.tween_interval(0.28)
	tw.tween_callback(queue_free)


func get_display_text() -> String:
	return _format_label()


func apply_merge_from(other: UnitActor) -> bool:
	if stats == null or other == null or other.stats == null:
		return false
	if not stats.merge_with(other.stats):
		return false
	sync_hp()
	if _visual != null and not _is_dying:
		var cfg: ClassConfig = ClassCatalog.get_config(stats.class_type)
		var col: Color = Color(1.0, 0.88, 0.22, 1.0) if stats.has_skill else (cfg.primary_color if cfg != null else Color.WHITE)
		_visual.update_label(_format_label())
		var target_s: Vector3 = Vector3.ONE * _compute_total_scale()
		_visual.scale = target_s * 1.28
		var tw: Tween = _visual.create_tween()
		tw.tween_property(_visual, "scale", target_s, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_visual.play_heal_flash()
		if _visual is SpriteUnitVisual:
			var sv := _visual as SpriteUnitVisual
			if sv._aura_mat is StandardMaterial3D:
				(sv._aura_mat as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.72 if stats.has_skill else 0.42)
			setup_skill_aura()
	return true


func setup_skill_aura() -> void:
	if stats != null and not stats.is_enemy and _visual is SpriteUnitVisual:
		var sv := _visual as SpriteUnitVisual
		var cfg: ClassConfig = ClassCatalog.get_config(stats.class_type)
		var col: Color = cfg.primary_color if cfg != null else Color(0.75, 0.90, 0.75)
		if stats.evolution_id != "":
			var found_col: bool = false
			if stats.evolution_tier >= 2 and stats.tier2_evolution_id != "":
				for b3: Dictionary in EvolutionCatalog.get_tier3_branches(stats.tier2_evolution_id):
					if str(b3.get("id", "")) == stats.evolution_id:
						col = b3.get("color", col)
						found_col = true
						break
			if not found_col:
				for b: Dictionary in EvolutionCatalog.get_branches(stats.class_type):
					if str(b.get("id", "")) == stats.evolution_id:
						col = b.get("color", col)
						break
		sv.set_level_aura(stats.level, col, stats.has_skill, stats.evolution_id != "")


func level_up_visual(lv_gain: int, unlock_skill: bool = false) -> void:
	if stats == null or _visual == null or _is_dying:
		return
	var new_lv: int = stats.level + maxi(1, lv_gain)
	if unlock_skill:
		stats.has_skill = true
	stats.set_level(new_lv)
	sync_hp()
	_visual.update_label(_format_label())
	var target_s: Vector3 = Vector3.ONE * _compute_total_scale()
	_visual.scale = target_s * 1.24
	var tw: Tween = _visual.create_tween()
	tw.tween_property(_visual, "scale", target_s, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_visual.play_heal_flash()
	setup_skill_aura()


func apply_evolution_visual(branch: Dictionary) -> void:
	if stats == null or _visual == null or _is_dying:
		return
	stats.apply_evolution(branch)
	sync_hp()
	_visual.update_label(_format_label())
	var target_s: Vector3 = Vector3.ONE * _compute_total_scale()
	_visual.scale = target_s * 1.32
	var tw: Tween = _visual.create_tween()
	tw.tween_property(_visual, "scale", target_s, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_visual.play_heal_flash()
	setup_skill_aura()


func _format_label() -> String:
	if stats.is_enemy:
		return stats.display_name
	var skill_tag: String = "[技]" if stats.has_skill else ""
	var tier_tag: String = "[三]" if stats.evolution_tier >= 2 else ("[二]" if stats.evolution_tier == 1 else "")
	var shown_name: String = stats.evolution_name if stats.evolution_name != "" else stats.display_name
	return "%s%s%s Lv.%d" % [skill_tag, tier_tag, shown_name, stats.level]
