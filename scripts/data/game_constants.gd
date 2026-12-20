class_name GameConstants
extends RefCounted

enum ClassType {
	WARRIOR = 0,
	ARCHER = 1,
	MAGE = 2,
	PRIEST = 3,
	ASSASSIN = 4,
}

enum SpawnTier {
	NORMAL = 0,
	ELITE = 1,
	HERO = 2,
}

const CLASS_COUNT: int = 5
const BOARD_COLS: int = 6
const BOARD_ROWS: int = 5
const MIN_MATCH_LEN: int = 3
const DRAG_TIME_LIMIT: float = 3.0

# 2.5D Battlefield coordinates (reserved for Milestones 2-4)
const PLAYER_BASE_X: float = 8.0
const ENEMY_SPAWN_X: float = -8.0
const LANE_COUNT: int = 5
const LANE_Z: Array[float] = [-3.2, -1.6, 0.0, 1.6, 3.2]


static func all_class_types() -> Array[ClassType]:
	return [
		ClassType.WARRIOR,
		ClassType.ARCHER,
		ClassType.MAGE,
		ClassType.PRIEST,
		ClassType.ASSASSIN,
	]


static func tier_from_match_count(orb_count: int) -> SpawnTier:
	if orb_count >= 5:
		return SpawnTier.HERO
	if orb_count == 4:
		return SpawnTier.ELITE
	return SpawnTier.NORMAL


static func tier_display_name(tier: SpawnTier) -> String:
	match tier:
		SpawnTier.HERO:
			return "英雄"
		SpawnTier.ELITE:
			return "精英"
		_:
			return "普通"
