class_name UnitVisualBase
extends Node3D

## Abstract visual interface for 2.5D units.
## Combat & actor logic only calls these methods, keeping CapsuleMesh vs Sprite3D swappable.

func setup(_display_name: String, _color: Color, _tier_scale: float, _is_enemy: bool) -> void:
	pass


func set_moving(_moving: bool) -> void:
	pass


func play_attack(_dir_x: float) -> void:
	pass


func play_hit_flash() -> void:
	pass


func play_heal_flash() -> void:
	pass


func play_death() -> void:
	pass


func update_label(_text: String) -> void:
	pass
