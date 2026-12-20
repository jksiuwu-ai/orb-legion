class_name PlayerBase
extends Node3D

signal hp_changed(current_hp: float, max_hp: float)
signal base_destroyed

@export var max_hp: float = 1000.0
var hp: float = 1000.0

var _tower_mat: StandardMaterial3D
var _base_color: Color = Color(0.22, 0.48, 0.85, 1.0)
var _flash_tween: Tween
var _hp_fill: MeshInstance3D
var _bar_width: float = 2.2


func reset_hp() -> void:
	hp = max_hp
	_sync_hp_bar()
	hp_changed.emit(hp, max_hp)


func set_tower_material(mat: StandardMaterial3D) -> void:
	_tower_mat = mat
	if _tower_mat != null:
		_base_color = _tower_mat.albedo_color


func set_hp_bar_fill(fill_mesh: MeshInstance3D, bar_width: float = 2.2) -> void:
	_hp_fill = fill_mesh
	_bar_width = bar_width
	_sync_hp_bar()


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - maxf(0.0, amount))
	_sync_hp_bar()
	hp_changed.emit(hp, max_hp)
	_play_hit_flash()
	if hp <= 0.0:
		base_destroyed.emit()


func _sync_hp_bar() -> void:
	if _hp_fill == null:
		return
	var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_hp_fill.scale.x = maxf(0.001, ratio)
	_hp_fill.position.x = -(_bar_width * 0.5) * (1.0 - ratio)


func _play_hit_flash() -> void:
	if _tower_mat == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_tower_mat.albedo_color = Color.WHITE
	_flash_tween = create_tween()
	_flash_tween.tween_property(_tower_mat, "albedo_color", _base_color, 0.14)
