class_name SpriteUnitVisual
extends UnitVisualBase

var _sprite: Sprite3D
var _aura_sprite: Sprite3D
var _role_label: Label3D
var _aura_mesh: MeshInstance3D
var _aura_mat: Material
var _level_particles: CPUParticles3D
var _level_particle_mat: StandardMaterial3D
var _idle_texture: Texture2D
var _attack_texture: Texture2D
var _dir_textures: Dictionary = {}
var _current_dir: String = "ne"
var _last_world_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false
var _is_moving: bool = false
var _walk_time: float = 0.0
var _idle_time: float = 0.0
var _base_y: float = 0.0
var _base_scale: Vector3 = Vector3.ONE
var _action_tween: Tween
var _flash_tween: Tween
var _heal_tween: Tween
var _hit_flash_mat: ShaderMaterial = null
var _aura_base_scale: Vector3 = Vector3.ONE


func _ready() -> void:
	_build_nodes()


func _build_nodes() -> void:
	if _sprite != null:
		return
	_sprite = Sprite3D.new()
	_sprite.name = "CharacterSprite"
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.centered = false
	_sprite.pixel_size = 0.00367
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = false
	add_child(_sprite)

	# Soft dark ground contact shadow so characters feel firmly planted on the grass
	var shadow_mesh := MeshInstance3D.new()
	shadow_mesh.name = "ContactShadow"
	var shadow_cyl := CylinderMesh.new()
	shadow_cyl.top_radius = 0.50
	shadow_cyl.bottom_radius = 0.50
	shadow_cyl.height = 0.01
	shadow_cyl.radial_segments = 16
	shadow_mesh.mesh = shadow_cyl
	shadow_mesh.position = Vector3(0.0, 0.015, 0.0)
	shadow_mesh.scale = Vector3(1.16, 1.0, 0.80)
	shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.02, 0.06, 0.04, 0.50)
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_mesh.material_override = shadow_mat
	add_child(shadow_mesh)

	# True Silhouette-Edge Aura Sprite3D (mirrors exact character texture/pose behind _sprite!)
	_aura_sprite = Sprite3D.new()
	_aura_sprite.name = "SilhouetteAura"
	_aura_sprite.centered = false
	_aura_sprite.pixel_size = 0.00367
	_aura_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED # handled in shader vertex()
	_aura_sprite.shaded = false
	_aura_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_sprite.position = Vector3(0.0, 0.0, -0.025)
	var aura_smat := ShaderMaterial.new()
	aura_smat.shader = load("res://assets/shaders/unit_silhouette_aura.gdshader") as Shader
	aura_smat.set_shader_parameter("base_color", Color(1.0, 0.78, 0.25, 1.0))
	aura_smat.set_shader_parameter("intensity", 0.55)
	aura_smat.set_shader_parameter("progress_t", 0.0)
	aura_smat.set_shader_parameter("phase_offset", randf())
	aura_smat.set_shader_parameter("tier_mode", 0)
	_aura_mat = aura_smat
	_aura_sprite.material_override = _aura_mat
	add_child(_aura_sprite)

	_role_label = Label3D.new()
	_role_label.name = "RoleLabel"
	_role_label.font = load("res://assets/fonts/msjhbd.ttc")
	_role_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_role_label.font_size = 34
	_role_label.pixel_size = 0.011
	_role_label.position = Vector3(0.0, 2.05, 0.0)
	_role_label.outline_size = 6
	_role_label.visible = false
	add_child(_role_label)


func set_texture(tex: Texture2D) -> void:
	_build_nodes()
	_sprite.texture = tex
	if tex != null:
		var sz: Vector2 = tex.get_size()
		# Pivot at bottom center (feet on ground y = 0)
		_sprite.offset = Vector2(-sz.x * 0.5, 0.0)
		if _aura_sprite != null:
			_aura_sprite.texture = tex
			_aura_sprite.offset = _sprite.offset
			if _aura_mat is ShaderMaterial:
				(_aura_mat as ShaderMaterial).set_shader_parameter("albedo_tex", tex)
		if _hit_flash_mat != null and _sprite.material_override == _hit_flash_mat:
			_hit_flash_mat.set_shader_parameter("albedo_tex", tex)


func set_action_textures(idle_tex: Texture2D, attack_tex: Texture2D) -> void:
	_build_nodes()
	_idle_texture = idle_tex
	_attack_texture = attack_tex
	set_texture(idle_tex)


func set_smooth_filter(enabled: bool, px_size: float = 0.0044) -> void:
	_build_nodes()
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if enabled else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.pixel_size = px_size
	if _aura_sprite != null:
		_aura_sprite.texture_filter = _sprite.texture_filter
		_aura_sprite.pixel_size = px_size


func set_directional_textures(tex_dict: Dictionary, default_dir: String = "ne") -> void:
	_build_nodes()
	_dir_textures = tex_dict
	_current_dir = default_dir
	if _dir_textures.has(default_dir):
		set_texture(_dir_textures[default_dir])


func face_direction(dir_xz: Vector2) -> void:
	if _dir_textures.is_empty() or dir_xz.length_squared() < 0.0001:
		return
	# In Godot top-down: -Z is North (up), +Z is South (down), +X is East (right), -X is West (left)
	var angle: float = atan2(dir_xz.y, dir_xz.x) # -PI..PI, 0=E, -PI/2=N, PI/2=S
	var deg: float = rad_to_deg(angle)
	var dir_key: String = "e"
	if deg >= -22.5 and deg < 22.5:
		dir_key = "e"
	elif deg >= 22.5 and deg < 67.5:
		dir_key = "se"
	elif deg >= 67.5 and deg < 112.5:
		dir_key = "s"
	elif deg >= 112.5 and deg < 157.5:
		dir_key = "sw"
	elif deg >= -67.5 and deg < -22.5:
		dir_key = "ne"
	elif deg >= -112.5 and deg < -67.5:
		dir_key = "n"
	elif deg >= -157.5 and deg < -112.5:
		dir_key = "nw"
	else:
		dir_key = "w"
	if dir_key != _current_dir and _dir_textures.has(dir_key):
		_current_dir = dir_key
		set_texture(_dir_textures[dir_key])


func setup(display_name: String, color: Color, tier_scale: float, is_enemy: bool) -> void:
	_build_nodes()
	_base_scale = Vector3.ONE * tier_scale
	scale = _base_scale
	_role_label.text = display_name
	_role_label.modulate = Color(1.0, 0.72, 0.72, 1.0) if is_enemy else Color(0.95, 0.98, 1.0, 1.0)
	if _aura_mat is ShaderMaterial:
		var sm := _aura_mat as ShaderMaterial
		var aura_col: Color = Color(color.r, color.g, color.b, 1.0)
		sm.set_shader_parameter("base_color", aura_col)
		sm.set_shader_parameter("tier_mode", 5 if is_enemy else 0)
		sm.set_shader_parameter("intensity", 0.35 if is_enemy else 0.40)
		sm.set_shader_parameter("progress_t", 0.0)
	elif _aura_mat is StandardMaterial3D:
		var aura_col := Color(color.r, color.g, color.b, 0.55)
		if not is_enemy:
			aura_col = Color(1.0, 0.84, 0.34, 0.60)
		(_aura_mat as StandardMaterial3D).albedo_color = aura_col
	if _sprite != null:
		_sprite.flip_h = false


func update_label(text: String) -> void:
	if _role_label != null:
		_role_label.text = text


func set_tint(tint: Color) -> void:
	_build_nodes()
	if _sprite != null:
		_sprite.modulate = tint


func _ensure_starburst_particles(node_name: String, ring_radius: float) -> void:
	if _level_particles != null:
		return
	_level_particles = CPUParticles3D.new()
	_level_particles.name = node_name
	_level_particles.position = Vector3(0.0, 0.14, 0.0)
	_level_particles.lifetime = 0.95
	_level_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_level_particles.emission_ring_axis = Vector3.UP
	_level_particles.emission_ring_height = 0.14
	_level_particles.emission_ring_radius = ring_radius
	_level_particles.emission_ring_inner_radius = ring_radius * 0.60
	_level_particles.direction = Vector3.UP
	_level_particles.spread = 58.0
	_level_particles.gravity = Vector3(0.0, 0.12, 0.0)
	_level_particles.initial_velocity_min = 0.55
	_level_particles.initial_velocity_max = 1.25
	_level_particles.radial_accel_min = 0.85
	_level_particles.radial_accel_max = 1.65
	var pm := QuadMesh.new()
	pm.size = Vector2(0.18, 0.18)
	_level_particle_mat = StandardMaterial3D.new()
	_level_particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_level_particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_level_particle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_level_particle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_level_particle_mat.albedo_texture = VfxTextures.get_starburst()
	_level_particle_mat.vertex_color_use_as_albedo = true
	pm.material = _level_particle_mat
	_level_particles.mesh = pm
	add_child(_level_particles)


func set_boss_aura() -> void:
	_build_nodes()
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.72, 0.74, 1.0)
	if _aura_mat is ShaderMaterial:
		var sm := _aura_mat as ShaderMaterial
		sm.set_shader_parameter("base_color", Color(1.0, 0.16, 0.24, 1.0))
		sm.set_shader_parameter("tier_mode", 5)
		sm.set_shader_parameter("intensity", 1.15)
		sm.set_shader_parameter("progress_t", 1.0)
	if _aura_sprite != null:
		_aura_sprite.scale = Vector3.ONE
		_aura_sprite.visible = true
	_ensure_starburst_particles("BossAuraParticles", 0.76)
	_level_particles.color_ramp = _make_particle_ramp(Color(1.0, 0.90, 0.65, 1.0), Color(1.0, 0.20, 0.30, 0.92), Color(0.65, 0.04, 0.12, 0.0))
	_level_particles.amount = 36
	_level_particles.scale_amount_min = 1.25
	_level_particles.scale_amount_max = 2.0
	_level_particles.emitting = true


func set_level_aura(level: int, class_color: Color, has_skill: bool, is_evolved: bool) -> void:
	_build_nodes()
	# Determine progressive tier mode: 0 (Lv.1-3), 1 (Lv.4-6), 2 (Lv.7-9), 3 (Lv.10-19 GOLD), 4 (Lv.20+ RAINBOW)
	var tier_mode: int = 0
	var prog_t: float = 0.0
	var inten: float = 0.42
	var ring_scale: float = 0.92
	var a_col: Color = class_color
	if level >= 20:
		tier_mode = 4
		prog_t = clampf(float(level - 20) / 10.0, 0.0, 1.0)
		inten = 1.28 + prog_t * 0.28
		ring_scale = 1.26
		a_col = Color(1.0, 0.96, 0.98, 1.0)
	elif level >= 10:
		tier_mode = 3
		prog_t = clampf(float(level - 10) / 9.0, 0.0, 1.0)
		inten = 0.96 + prog_t * 0.26
		ring_scale = 1.12 + prog_t * 0.10
		a_col = Color(1.0, 0.85, 0.24, 1.0)
	elif level >= 7:
		tier_mode = 2
		prog_t = clampf(float(level - 7) / 2.0, 0.0, 1.0)
		inten = 0.72 + prog_t * 0.14
		ring_scale = 1.02 + prog_t * 0.06
		if has_skill or is_evolved:
			a_col = class_color.lerp(Color(1.0, 0.88, 0.34), 0.35)
	elif level >= 4:
		tier_mode = 1
		prog_t = clampf(float(level - 4) / 2.0, 0.0, 1.0)
		inten = 0.54 + prog_t * 0.12
		ring_scale = 0.96 + prog_t * 0.05
	else:
		tier_mode = 0
		prog_t = clampf(float(level - 1) / 2.0, 0.0, 1.0)
		inten = 0.38 + prog_t * 0.12
		ring_scale = 0.88 + prog_t * 0.06

	if _aura_mat is ShaderMaterial:
		var sm := _aura_mat as ShaderMaterial
		sm.set_shader_parameter("base_color", a_col)
		sm.set_shader_parameter("tier_mode", tier_mode)
		sm.set_shader_parameter("intensity", inten)
		sm.set_shader_parameter("progress_t", prog_t)
	if _aura_sprite != null:
		_aura_sprite.scale = Vector3.ONE
		_aura_sprite.visible = true

	# Rising starburst particles (scaled smoothly; big jumps at Lv.10 GOLD & Lv.20 RAINBOW!)
	if level < 4 and not is_evolved:
		if _level_particles != null:
			_level_particles.emitting = false
		return

	_ensure_starburst_particles("LevelAuraParticles", 0.56)
	var p_amt: int = 8
	var s_min: float = 0.85
	var s_max: float = 1.15
	if level >= 20:
		p_amt = 32
		s_min = 1.15
		s_max = 1.95
		# Full prismatic rainbow gradient ramp for rising starbursts!
		var rg := Gradient.new()
		rg.set_color(0, Color(1.0, 0.96, 0.85, 0.70))
		rg.add_point(0.22, Color(1.0, 0.48, 0.66, 0.68))
		rg.add_point(0.48, Color(0.42, 0.96, 0.78, 0.66))
		rg.add_point(0.74, Color(0.62, 0.58, 1.0, 0.58))
		rg.set_color(rg.get_point_count() - 1, Color(1.0, 0.88, 0.42, 0.0))
		_level_particles.color_ramp = rg
	elif level >= 10:
		p_amt = 20 + int(clampf(float(level - 10) / 9.0, 0.0, 1.0) * 6.0)
		s_min = 1.05
		s_max = 1.65
		_level_particles.color_ramp = _make_particle_ramp(Color(1.0, 0.98, 0.82, 0.70), Color(1.0, 0.82, 0.22, 0.64), Color(1.0, 0.54, 0.12, 0.0))
	elif level >= 7:
		p_amt = 14
		s_min = 0.92
		s_max = 1.32
		_level_particles.color_ramp = _make_particle_ramp(Color(1.0, 0.98, 0.94, 0.67), Color(a_col.r, a_col.g, a_col.b, 0.62), Color(a_col.r, a_col.g, a_col.b, 0.0))
	else:
		p_amt = 6 + (level - 4)
		_level_particles.color_ramp = _make_particle_ramp(Color(1.0, 0.98, 0.94, 0.60), Color(class_color.r, class_color.g, class_color.b, 0.56), Color(class_color.r, class_color.g, class_color.b, 0.0))
	_level_particles.amount = p_amt
	_level_particles.scale_amount_min = s_min
	_level_particles.scale_amount_max = s_max
	_level_particles.emitting = true


func _make_particle_ramp(c0: Color, c1: Color, c2: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.add_point(0.45, c1)
	g.set_color(g.get_point_count() - 1, c2)
	return g


func set_moving(moving: bool) -> void:
	_is_moving = moving
	if not _is_moving and _sprite != null:
		_sprite.position.y = _base_y


func _process(delta: float) -> void:
	if _has_last_pos:
		var move_delta := Vector2(global_position.x - _last_world_pos.x, global_position.z - _last_world_pos.z)
		if move_delta.length_squared() > 0.0004:
			face_direction(move_delta)
	_last_world_pos = global_position
	_has_last_pos = true

	_idle_time += delta * 2.8
	if _sprite == null:
		return
	if _is_moving:
		_walk_time += delta * 11.5
		_sprite.position.y = _base_y + absf(sin(_walk_time)) * 0.18
		_sprite.rotation.z = lerpf(_sprite.rotation.z, 0.08, minf(1.0, delta * 10.0))
		_sprite.scale = Vector3(1.0, 1.0, 1.0)
	else:
		# Continuous subtle breathing idle
		var breathe: float = sin(_idle_time) * 0.032
		_sprite.scale = Vector3(1.0 - breathe * 0.45, 1.0 + breathe, 1.0)
		_sprite.rotation.z = lerpf(_sprite.rotation.z, sin(_idle_time * 0.6) * 0.02, minf(1.0, delta * 8.0))
		_sprite.position.y = _base_y
	if _aura_sprite != null:
		# Keep silhouette aura pixel-locked directly behind _sprite on every frame!
		_aura_sprite.position = Vector3(_sprite.position.x, _sprite.position.y, -0.025)
		_aura_sprite.rotation = _sprite.rotation
		_aura_sprite.scale = _sprite.scale
		_aura_sprite.flip_h = _sprite.flip_h


func play_attack(dir_x: float) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	position.x = 0.0
	if _sprite != null and _idle_texture != null:
		set_texture(_idle_texture)

	# 3-phase dynamic attack: wind-up -> lunge + attack pose -> settle back to idle
	_action_tween = create_tween()
	# Phase 1: brief wind-up pullback
	_action_tween.tween_property(self, "position:x", -dir_x * 0.18, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _sprite != null:
		_action_tween.parallel().tween_property(_sprite, "rotation_degrees:z", -dir_x * 9.0, 0.07)
		_action_tween.parallel().tween_property(_sprite, "scale", Vector3(1.05, 0.92, 1.0), 0.07)
	# Swap to Attack sprite & lunge forward
	if _attack_texture != null:
		_action_tween.tween_callback(func() -> void:
			if _sprite != null:
				set_texture(_attack_texture)
		)
	_action_tween.tween_property(self, "position:x", dir_x * 0.48, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _sprite != null:
		_action_tween.parallel().tween_property(_sprite, "rotation_degrees:z", dir_x * 12.0, 0.08)
		_action_tween.parallel().tween_property(_sprite, "scale", Vector3(1.08, 1.02, 1.0), 0.08)
	_action_tween.tween_interval(0.11)
	# Phase 3: recover smoothly back to Idle
	if _idle_texture != null:
		_action_tween.tween_callback(func() -> void:
			if _sprite != null:
				set_texture(_idle_texture)
		)
	_action_tween.tween_property(self, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if _sprite != null:
		_action_tween.parallel().tween_property(_sprite, "rotation_degrees:z", 0.0, 0.16)
		_action_tween.parallel().tween_property(_sprite, "scale", Vector3.ONE, 0.16)


func _spawn_slash_arc(dir_x: float) -> void:
	var slash := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.86
	torus.rings = 18
	torus.ring_segments = 8
	slash.mesh = torus
	slash.position = Vector3(dir_x * 0.42, 0.95, 0.18)
	slash.rotation = Vector3(0.25, 0.0, -dir_x * 0.65)
	slash.scale = Vector3(0.65, 0.12, 0.65)
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.94, 0.55, 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	slash.material_override = mat
	add_child(slash)

	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(slash, "scale", Vector3(1.55, 0.08, 1.55), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(slash, "rotation:z", dir_x * 0.95, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(slash.queue_free)


const HIT_FLASH_SHADER: Shader = preload("res://assets/shaders/unit_hit_flash.gdshader")
const DISSOLVE_SHADER: Shader = preload("res://assets/shaders/unit_dissolve.gdshader")


func play_hit_flash() -> void:
	if _sprite == null or _sprite.texture == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if _hit_flash_mat == null:
		_hit_flash_mat = ShaderMaterial.new()
		_hit_flash_mat.shader = HIT_FLASH_SHADER
		_hit_flash_mat.set_shader_parameter("flash_color", Color(1.0, 0.98, 0.90, 1.0))
		_hit_flash_mat.set_shader_parameter("tint_color", Color.WHITE)
	_hit_flash_mat.set_shader_parameter("albedo_tex", _sprite.texture)
	_hit_flash_mat.set_shader_parameter("flash_amount", 0.92)
	_sprite.material_override = _hit_flash_mat
	_flash_tween = create_tween()
	_flash_tween.set_ignore_time_scale(true)
	_flash_tween.tween_method(func(v: float) -> void:
		if is_instance_valid(_sprite) and _sprite.material_override == _hit_flash_mat:
			_hit_flash_mat.set_shader_parameter("flash_amount", v)
	, 0.92, 0.0, 0.13)
	_flash_tween.tween_callback(func() -> void:
		if is_instance_valid(_sprite) and _sprite.material_override == _hit_flash_mat:
			_sprite.material_override = null
	)


func play_heal_flash() -> void:
	if _sprite == null:
		return
	# Independent heal tween so it NEVER kills play_hit_flash() or leaves material_override stuck white!
	if _heal_tween != null and _heal_tween.is_valid():
		_heal_tween.kill()
	if _sprite.material_override == _hit_flash_mat and (_flash_tween == null or not _flash_tween.is_valid()):
		_sprite.material_override = null
	_sprite.modulate = Color(0.55, 1.45, 0.72, 1.0)
	_heal_tween = create_tween()
	_heal_tween.set_ignore_time_scale(true)
	_heal_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.22)


func play_death() -> void:
	_is_moving = false
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if _heal_tween != null and _heal_tween.is_valid():
		_heal_tween.kill()
	if is_instance_valid(_sprite):
		_sprite.material_override = null
	if is_instance_valid(_aura_sprite):
		_aura_sprite.visible = false
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:z", 1.25, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", -0.25, 0.22)
	if _sprite != null and _sprite.texture != null:
		var dmat := ShaderMaterial.new()
		dmat.shader = DISSOLVE_SHADER
		dmat.set_shader_parameter("albedo_tex", _sprite.texture)
		dmat.set_shader_parameter("noise_tex", VfxTextures.get_dissolve_noise())
		dmat.set_shader_parameter("edge_color", Color(1.0, 0.42, 0.14, 1.0))
		dmat.set_shader_parameter("edge_width", 0.10)
		dmat.set_shader_parameter("dissolve_amount", 0.0)
		_sprite.material_override = dmat
		tw.tween_method(func(v: float) -> void:
			if is_instance_valid(_sprite) and _sprite.material_override == dmat:
				dmat.set_shader_parameter("dissolve_amount", v)
		, 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	elif _sprite != null:
		tw.tween_property(_sprite, "modulate:a", 0.0, 0.25)
	if _role_label != null:
		tw.tween_property(_role_label, "modulate:a", 0.0, 0.2)
