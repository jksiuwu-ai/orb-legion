class_name PlaceholderUnitVisual
extends UnitVisualBase

var _body_mesh: MeshInstance3D
var _role_label: Label3D
var _mat: StandardMaterial3D
var _base_color: Color = Color.WHITE
var _is_moving: bool = false
var _walk_time: float = 0.0
var _action_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	_build_nodes()


func _build_nodes() -> void:
	if _body_mesh != null:
		return
	_body_mesh = MeshInstance3D.new()
	_body_mesh.name = "BodyMesh"
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 0.85
	_body_mesh.mesh = cap
	_body_mesh.position = Vector3(0.0, 0.425, 0.0)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color
	_mat.roughness = 0.65
	_body_mesh.material_override = _mat
	add_child(_body_mesh)

	_role_label = Label3D.new()
	_role_label.name = "RoleLabel"
	_role_label.font = load("res://assets/fonts/msjhbd.ttc")
	_role_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_role_label.font_size = 34
	_role_label.pixel_size = 0.011
	_role_label.position = Vector3(0.0, 1.15, 0.0)
	_role_label.outline_size = 6
	_role_label.visible = false
	add_child(_role_label)


func setup(display_name: String, color: Color, tier_scale: float, is_enemy: bool) -> void:
	_build_nodes()
	_base_color = color
	_mat.albedo_color = _base_color
	scale = Vector3.ONE * tier_scale
	_role_label.text = display_name
	_role_label.modulate = Color(1.0, 0.72, 0.72, 1.0) if is_enemy else Color(0.95, 0.98, 1.0, 1.0)


func update_label(text: String) -> void:
	if _role_label != null:
		_role_label.text = text


func set_moving(moving: bool) -> void:
	_is_moving = moving
	if not _is_moving and _body_mesh != null:
		_body_mesh.position.y = 0.425


func _process(delta: float) -> void:
	if _is_moving and _body_mesh != null:
		_walk_time += delta * 11.0
		_body_mesh.position.y = 0.425 + absf(sin(_walk_time)) * 0.14


func play_attack(dir_x: float) -> void:
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	position.x = 0.0
	_action_tween = create_tween()
	_action_tween.tween_property(self, "position:x", dir_x * 0.34, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(self, "position:x", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func play_hit_flash() -> void:
	if _mat == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_mat.albedo_color = Color.WHITE
	_flash_tween = create_tween()
	_flash_tween.tween_property(_mat, "albedo_color", _base_color, 0.14)


func play_heal_flash() -> void:
	if _mat == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_mat.albedo_color = Color(0.45, 1.0, 0.55, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_mat, "albedo_color", _base_color, 0.22)


func play_death() -> void:
	_is_moving = false
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if _mat != null:
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:z", 1.35, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", -0.25, 0.22)
	if _mat != null:
		tw.tween_property(_mat, "albedo_color:a", 0.0, 0.25)
	if _role_label != null:
		tw.tween_property(_role_label, "modulate:a", 0.0, 0.2)
