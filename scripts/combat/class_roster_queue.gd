class_name ClassRosterQueue
extends RefCounted

## Manages a 3-character cyclic rotation queue for each of the 5 classes (15 total).

var _rosters: Dictionary = {} # ClassType -> Array[CharacterData]
var _cursors: Dictionary = {} # ClassType -> int


func _init() -> void:
	_build_default_rosters()


func next_character(class_type: GameConstants.ClassType) -> CharacterData:
	var list: Array = _rosters.get(class_type, [])
	if list.is_empty():
		return null
	var idx: int = int(_cursors.get(class_type, 0)) % list.size()
	var chosen: CharacterData = list[idx]
	_cursors[class_type] = (idx + 1) % list.size()
	return chosen


func _build_default_rosters() -> void:
	# 1 character per class (5 total)
	var defs: Array[Array] = [
		# (id, display_name, class_type, HP, ATK, Range, Interval, Speed, Crit, AoE)
		["warrior_a", "戰士", GameConstants.ClassType.WARRIOR, 260.0, 14.7, 1.05, 1.0, 1.65, 0.08, 0.0],
		["archer_a", "弓手", GameConstants.ClassType.ARCHER, 120.0, 17.4, 4.5, 0.95, 1.75, 0.12, 0.0],
		["mage_a", "法師", GameConstants.ClassType.MAGE, 125.0, 14.7, 3.6, 1.25, 1.55, 0.08, 1.45],
		["priest_a", "牧師", GameConstants.ClassType.PRIEST, 145.0, 18.8, 4.2, 1.2, 1.5, 0.0, 0.0],
		["assassin_a", "刺客", GameConstants.ClassType.ASSASSIN, 135.0, 16.1, 1.0, 0.65, 2.75, 0.45, 0.0],
	]

	for d: Array in defs:
		var c := CharacterData.new()
		c.id = d[0]
		c.display_name = d[1]
		c.class_type = d[2]
		c.max_hp = d[3]
		c.attack = d[4]
		c.attack_range = d[5]
		c.attack_interval = d[6]
		c.move_speed = d[7]
		c.crit_chance = d[8]
		c.aoe_radius = d[9]

		if not _rosters.has(c.class_type):
			_rosters[c.class_type] = []
			_cursors[c.class_type] = 0
		(_rosters[c.class_type] as Array).append(c)
