class_name ModelUnitVisual
extends UnitVisualBase

## Loads Blender GLB model with Cel-Shaded/Toon anime materials + hierarchical animations:
## breathing idle, swaying cape, walking bounce, and arm-raised sword slash with 3D arc VFX.

var _model_root: Node3D
var _right_arm_pivot: Node3D
var _cape_nodes: Array[Node3D] = []
var _aura_mesh: MeshInstance3D
var _is_moving: bool = false
var _anim_time: float = 0.0
var _base_scale: float = 1.18
var _action_tween: Tween
var _flash_tween: Tween
var _all_meshes: Array[MeshInstance3D] = []
var _last_world_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false


func load_model(glb_path: String) -> void:
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	_all_meshes.clear()
	_cape_nodes.clear()

	var scene := load(glb_path) as PackedScene
	if scene == null:
		push_error("ModelUnitVisual: Failed to load %s" % glb_path)
		return
	_model_root = scene.instantiate() as Node3D
	_model_root.name = "ModelRoot"
	_model_root.rotation_degrees.y = -90.0
	_model_root.scale = Vector3.ONE * _base_scale
	add_child(_model_root)

	_right_arm_pivot = _model_root.find_child("RightArmPivot", true, false) as Node3D
	_collect_and_toonify(_model_root)

	if _aura_mesh == null:
		_aura_mesh = MeshInstance3D.new()
		_aura_mesh.name = "GroundAura"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.44
		torus.outer_radius = 0.58
		torus.rings = 28
		torus.ring_segments = 12
		_aura_mesh.mesh = torus
		_aura_mesh.position = Vector3(0.0, 0.04, 0.0)
		_aura_mesh.scale = Vector3(1.0, 0.14, 1.0)
		_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var aura_mat := StandardMaterial3D.new()
		aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		aura_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.55)
		aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_aura_mesh.material_override = aura_mat
		add_child(_aura_mesh)


func _collect_and_toonify(node: Node) -> void:
	if node is Node3D and node.name.begins_with("Cape"):
		_cape_nodes.append(node as Node3D)

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_all_meshes.append(mi)
		# Apply crisp Anime / Cel-Shaded Toon shading to every surface material
		if mi.mesh != null:
			for s_idx: int in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s_idx)
				if orig is StandardMaterial3D:
					var toon := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					toon.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					toon.specular_mode = BaseMaterial3D.SPECULAR_TOON
					toon.roughness = minf(0.42, toon.roughness)
					mi.set_surface_override_material(s_idx, toon)

	for child: Node in node.get_children():
		_collect_and_toonify(child)


func setup(_display_name: String, _color: Color, tier_scale: float, _is_enemy: bool) -> void:
	scale = Vector3.ONE * tier_scale


func update_label(_text: String) -> void:
	pass


func set_moving(moving: bool) -> void:
	_is_moving = moving
	if not _is_moving and _model_root != null:
		_model_root.position.y = 0.0


func _process(delta: float) -> void:
	if _model_root == null:
		return
	_anim_time += delta

	# During combat movement rotate toward velocity; during prep/idle always face UP (toward enemies)
	if _is_moving and _has_last_pos:
		var dx: float = global_position.x - _last_world_pos.x
		var dz: float = global_position.z - _last_world_pos.z
		if (dx * dx + dz * dz) > 0.0004:
			var target_yaw: float = atan2(dx, dz) + PI
			_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, minf(1.0, delta * 12.0))
	elif not _is_moving:
		_model_root.rotation.y = lerp_angle(_model_root.rotation.y, -PI * 0.5, minf(1.0, delta * 10.0))
	_last_world_pos = global_position
	_has_last_pos = true

	if _aura_mesh != null:
		var pulse: float = 1.0 + sin(_anim_time * 3.8) * 0.07
		_aura_mesh.scale = Vector3(pulse, 0.14, pulse)
		_aura_mesh.rotation.y += delta * 0.9

	# Continuous breathing idle / energetic walk bounce
	if _is_moving:
		_model_root.position.y = absf(sin(_anim_time * 12.0)) * 0.16
		_model_root.scale = Vector3.ONE * _base_scale
	else:
		var breath: float = sin(_anim_time * 3.2) * 0.032
		_model_root.scale = Vector3(_base_scale * (1.0 - breath * 0.4), _base_scale * (1.0 + breath), _base_scale * (1.0 - breath * 0.4))

	# Gentle cape sway (stronger when moving)
	var sway_amp: float = 0.14 if _is_moving else 0.055
	var sway_freq: float = 9.0 if _is_moving else 2.6
	for c_node: Node3D in _cape_nodes:
		c_node.rotation.x += (sin(_anim_time * sway_freq) * sway_amp) * delta * 3.0


func play_attack(dir_x: float) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	position = Vector3.ZERO
	rotation_degrees = Vector3.ZERO
	_action_tween = create_tween()
	if _right_arm_pivot != null:
		_action_tween.tween_property(_right_arm_pivot, "rotation_degrees:x", 68.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_action_tween.tween_property(_right_arm_pivot, "rotation_degrees:x", -98.0, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_action_tween.parallel().tween_property(self, "position:z", -0.34, 0.09)
		_action_tween.parallel().tween_property(self, "position:x", dir_x * 0.1, 0.09)
		_action_tween.tween_callback(_spawn_slash_arc)
		_action_tween.tween_property(_right_arm_pivot, "rotation_degrees:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_action_tween.parallel().tween_property(self, "position", Vector3.ZERO, 0.16)
	else:
		_action_tween.tween_property(self, "position:z", -0.32, 0.08)
		_action_tween.tween_property(self, "position", Vector3.ZERO, 0.14)


func _spawn_slash_arc() -> void:
	var arc := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.65
	tor.outer_radius = 0.88
	tor.rings = 16
	tor.ring_segments = 6
	arc.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.55, 0.85)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	arc.material_override = mat
	add_child(arc)
	arc.position = Vector3(0.1, 0.72, -0.78)
	arc.rotation_degrees = Vector3(12, 0, -28)
	arc.scale = Vector3(0.4, 0.2, 0.4)

	var tw: Tween = arc.create_tween().set_parallel(true)
	tw.tween_property(arc, "scale", Vector3(1.25, 0.2, 1.25), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.chain().tween_callback(arc.queue_free)


func play_hit_flash() -> void:
	_apply_scale_pulse(Vector3(1.12, 0.9, 1.12), 0.12)


func play_heal_flash() -> void:
	_apply_scale_pulse(Vector3(1.14, 1.14, 1.14), 0.2)


func _apply_scale_pulse(target_scale: Vector3, dur: float) -> void:
	if _model_root == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_model_root.scale = target_scale * _base_scale
	_flash_tween = create_tween()
	_flash_tween.tween_property(_model_root, "scale", Vector3.ONE * _base_scale, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_death() -> void:
	_is_moving = false
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:z", 1.35, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", -0.22, 0.24)
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.26)
