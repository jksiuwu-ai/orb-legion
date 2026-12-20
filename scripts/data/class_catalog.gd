class_name ClassCatalog
extends RefCounted

const CLASS_RESOURCE_PATHS: Dictionary = {
	GameConstants.ClassType.WARRIOR: "res://resources/classes/warrior.tres",
	GameConstants.ClassType.ARCHER: "res://resources/classes/archer.tres",
	GameConstants.ClassType.MAGE: "res://resources/classes/mage.tres",
	GameConstants.ClassType.PRIEST: "res://resources/classes/priest.tres",
	GameConstants.ClassType.ASSASSIN: "res://resources/classes/assassin.tres",
}

static var _cache: Dictionary = {}


static func get_config(class_type: GameConstants.ClassType) -> ClassConfig:
	if _cache.is_empty():
		_load_all()
	return _cache.get(class_type)


static func _load_all() -> void:
	for class_type: GameConstants.ClassType in CLASS_RESOURCE_PATHS.keys():
		var res_path: String = CLASS_RESOURCE_PATHS[class_type]
		var loaded: ClassConfig = load(res_path) as ClassConfig
		if loaded != null:
			_cache[class_type] = loaded
