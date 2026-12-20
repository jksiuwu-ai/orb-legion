class_name Warrior3DVisual
extends UnitVisualBase

## Procedural low-poly chibi 3D young swordsman knight (Plan A).
## Zero external assets, crisp silhouette from 62-degree top-down camera.

var _rig: Node3D
var _sword_pivot: Node3D
var _cape: MeshInstance3D
var _role_label: Label3D
var _all_mats: Array[StandardMaterial3D] = []
var _orig_colors: Array[Color] = []
var _is_moving: bool = false
var _walk_time: float = 0.0
var _action_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	_build_model()


func _make_mat(col: Color, roughness: float = 0.55, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	_all_mats.append(m)
	_orig_colors.append(col)
	return m


func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_model() -> void:
	if _rig != null:
		return
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)

	var mat_silver := _make_mat(Color(0.84, 0.87, 0.92), 0.35, 0.45)
	var mat_gold := _make_mat(Color(0.92, 0.72, 0.24), 0.32, 0.6)
	var mat_red := _make_mat(Color(0.78, 0.16, 0.18), 0.78, 0.0)
	var mat_brown := _make_mat(Color(0.38, 0.22, 0.14), 0.85, 0.0)
	var mat_hair := _make_mat(Color(0.45, 0.26, 0.14), 0.82, 0.0)
	var mat_skin := _make_mat(Color(0.98, 0.82, 0.68), 0.75, 0.0)
	var mat_eye := _make_mat(Color(0.16, 0.11, 0.09), 0.2, 0.0)
	var mat_blade := _make_mat(Color(0.92, 0.95, 1.0), 0.2, 0.7)

	# Boots / Legs
	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(0.18, 0.28, 0.24)
	_add_part(_rig, boot_mesh, Vector3(-0.15, 0.14, 0.0), Vector3.ZERO, mat_brown)
	_add_part(_rig, boot_mesh, Vector3(0.15, 0.14, 0.0), Vector3.ZERO, mat_brown)

	# Crimson tunic waist
	var waist_mesh := CylinderMesh.new()
	waist_mesh.top_radius = 0.26
	waist_mesh.bottom_radius = 0.3
	waist_mesh.height = 0.2
	_add_part(_rig, waist_mesh, Vector3(0.0, 0.34, 0.0), Vector3.ZERO, mat_red)

	# Silver chest armor
	var chest_mesh := BoxMesh.new()
	chest_mesh.size = Vector3(0.52, 0.44, 0.38)
	_add_part(_rig, chest_mesh, Vector3(0.0, 0.62, 0.0), Vector3.ZERO, mat_silver)

	# Gold belt & chest trim
	var belt_mesh := BoxMesh.new()
	belt_mesh.size = Vector3(0.55, 0.08, 0.41)
	_add_part(_rig, belt_mesh, Vector3(0.0, 0.44, 0.0), Vector3.ZERO, mat_gold)

	# Pauldrons (shoulders)
	var pauldron := SphereMesh.new()
	pauldron.radius = 0.19
	pauldron.height = 0.32
	_add_part(_rig, pauldron, Vector3(-0.34, 0.76, 0.0), Vector3.ZERO, mat_silver)
	_add_part(_rig, pauldron, Vector3(0.34, 0.76, 0.0), Vector3.ZERO, mat_silver)

	var trim_ring := CylinderMesh.new()
	trim_ring.top_radius = 0.2
	trim_ring.bottom_radius = 0.2
	trim_ring.height = 0.06
	_add_part(_rig, trim_ring, Vector3(-0.34, 0.71, 0.0), Vector3(0, 0, 15), mat_gold)
	_add_part(_rig, trim_ring, Vector3(0.34, 0.71, 0.0), Vector3(0, 0, -15), mat_gold)

	# Crimson flowing cape
	var cape_mesh := BoxMesh.new()
	cape_mesh.size = Vector3(0.58, 0.68, 0.06)
	_cape = _add_part(_rig, cape_mesh, Vector3(0.0, 0.52, 0.28), Vector3(24, 0, 0), mat_red)

	# Chibi head
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.34
	head_mesh.height = 0.66
	_add_part(_rig, head_mesh, Vector3(0.0, 1.12, 0.0), Vector3.ZERO, mat_skin)

	# Hair base + spikes
	var hair_base := SphereMesh.new()
	hair_base.radius = 0.365
	hair_base.height = 0.48
	_add_part(_rig, hair_base, Vector3(0.0, 1.24, 0.04), Vector3(-12, 0, 0), mat_hair)

	var spike := PrismMesh.new()
	spike.size = Vector3(0.22, 0.32, 0.18)
	_add_part(_rig, spike, Vector3(-0.22, 1.48, 0.0), Vector3(0, 0, 28), mat_hair)
	_add_part(_rig, spike, Vector3(0.0, 1.54, -0.02), Vector3(-15, 0, 4), mat_hair)
	_add_part(_rig, spike, Vector3(0.24, 1.46, 0.0), Vector3(0, 0, -26), mat_hair)

	# Eyes (facing forward toward enemies at -Z)
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.09, 0.11, 0.04)
	_add_part(_rig, eye_mesh, Vector3(-0.12, 1.09, -0.32), Vector3.ZERO, mat_eye)
	_add_part(_rig, eye_mesh, Vector3(0.12, 1.09, -0.32), Vector3.ZERO, mat_eye)

	# Broadsword pivot on right hand
	_sword_pivot = Node3D.new()
	_sword_pivot.position = Vector3(0.42, 0.62, -0.1)
	_sword_pivot.rotation_degrees = Vector3(-30, 0, -18)
	_rig.add_child(_sword_pivot)

	var hilt := CylinderMesh.new()
	hilt.top_radius = 0.04
	hilt.bottom_radius = 0.04
	hilt.height = 0.26
	_add_part(_sword_pivot, hilt, Vector3(0.0, 0.0, 0.0), Vector3(90, 0, 0), mat_brown)

	var guard := BoxMesh.new()
	guard.size = Vector3(0.32, 0.07, 0.08)
	_add_part(_sword_pivot, guard, Vector3(0.0, 0.0, -0.14), Vector3.ZERO, mat_gold)

	var blade := BoxMesh.new()
	blade.size = Vector3(0.14, 0.04, 0.92)
	_add_part(_sword_pivot, blade, Vector3(0.0, 0.0, -0.6), Vector3.ZERO, mat_blade)

	# Label3D
	_role_label = Label3D.new()
	_role_label.name = "RoleLabel"
	_role_label.font = load("res://assets/fonts/msjhbd.ttc")
	_role_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_role_label.font_size = 34
	_role_label.pixel_size = 0.011
	_role_label.position = Vector3(0.0, 1.98, 0.0)
	_role_label.outline_size = 6
	_role_label.visible = false
	add_child(_role_label)


func setup(display_name: String, _color: Color, tier_scale: float, is_enemy: bool) -> void:
	_build_model()
	scale = Vector3.ONE * tier_scale
	_role_label.text = display_name
	_role_label.modulate = Color(1.0, 0.72, 0.72, 1.0) if is_enemy else Color(0.95, 0.98, 1.0, 1.0)


func update_label(text: String) -> void:
	if _role_label != null:
		_role_label.text = text


func set_moving(moving: bool) -> void:
	_is_moving = moving
	if not _is_moving and _rig != null:
		_rig.position.y = 0.0
		if _cape != null:
			_cape.rotation_degrees.x = 24.0


func _process(delta: float) -> void:
	if _is_moving and _rig != null:
		_walk_time += delta * 12.0
		_rig.position.y = absf(sin(_walk_time)) * 0.16
		if _cape != null:
			_cape.rotation_degrees.x = 30.0 + sin(_walk_time * 0.8) * 10.0


func play_attack(dir_x: float) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	position.x = 0.0
	_action_tween = create_tween()
	_action_tween.tween_property(self, "position:x", dir_x * 0.28, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _sword_pivot != null:
		_action_tween.parallel().tween_property(_sword_pivot, "rotation_degrees:x", -95.0, 0.08)
	_action_tween.tween_property(self, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _sword_pivot != null:
		_action_tween.parallel().tween_property(_sword_pivot, "rotation_degrees:x", -30.0, 0.14)


func play_hit_flash() -> void:
	_flash_all(Color.WHITE, 0.14)


func play_heal_flash() -> void:
	_flash_all(Color(0.45, 1.0, 0.55), 0.22)


func _flash_all(flash_col: Color, duration: float) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween().set_parallel(true)
	for i: int in range(_all_mats.size()):
		var m: StandardMaterial3D = _all_mats[i]
		m.albedo_color = flash_col
		_flash_tween.tween_property(m, "albedo_color", _orig_colors[i], duration)


func play_death() -> void:
	_is_moving = false
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:z", 1.35, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", -0.25, 0.22)
	tw.tween_property(self, "scale", Vector3.ONE * 0.2, 0.25)
	for m: StandardMaterial3D in _all_mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tw.tween_property(m, "albedo_color:a", 0.0, 0.25)
	if _role_label != null:
		tw.tween_property(_role_label, "modulate:a", 0.0, 0.2)
