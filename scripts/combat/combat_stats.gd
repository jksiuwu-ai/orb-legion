class_name CombatStats
extends RefCounted

## Tracks per-unit combat metrics (Damage Dealt, Damage Taken / Tank, Healing Done)
## and forwards floating damage/heal numbers to UnitHudOverlay.

static var _entries: Dictionary = {} # key (String) -> {name, color, dmg, tank, heal}
static var _floating_cb: Callable = Callable()


static func reset() -> void:
	_entries.clear()


static func set_floating_callback(cb: Callable) -> void:
	_floating_cb = cb


static func _get_or_create(unit: UnitActor) -> Dictionary:
	if unit == null or unit.stats == null or unit.stats.is_enemy:
		return {}
	var key: String = str(unit.get_instance_id())
	if not _entries.has(key):
		var cfg: ClassConfig = ClassCatalog.get_config(unit.stats.class_type)
		var col: Color = cfg.primary_color if cfg != null else Color(0.85, 0.90, 1.0)
		var dname: String = unit.stats.evolution_name if unit.stats.evolution_name != "" else unit.stats.display_name
		_entries[key] = {
			"name": "%s Lv.%d" % [dname, unit.stats.level],
			"color": col,
			"dmg": 0.0,
			"tank": 0.0,
			"heal": 0.0,
		}
	else:
		var dname: String = unit.stats.evolution_name if unit.stats.evolution_name != "" else unit.stats.display_name
		_entries[key]["name"] = "%s Lv.%d" % [dname, unit.stats.level]
	return _entries[key]


static func record_damage(attacker: UnitActor, target: UnitActor, amount: float, is_crit: bool = false) -> void:
	if amount <= 0.0:
		return
	if attacker != null and is_instance_valid(attacker) and not attacker.stats.is_enemy:
		var ae: Dictionary = _get_or_create(attacker)
		if not ae.is_empty():
			ae["dmg"] = float(ae["dmg"]) + amount
	if target != null and is_instance_valid(target):
		if not target.stats.is_enemy:
			var te: Dictionary = _get_or_create(target)
			if not te.is_empty():
				te["tank"] = float(te["tank"]) + amount
		_emit_float(target, amount, "crit" if is_crit else ("hurt" if not target.stats.is_enemy else "dmg"))


static func record_heal(healer: UnitActor, target: UnitActor, amount: float) -> void:
	if amount <= 0.0:
		return
	if healer != null and is_instance_valid(healer) and not healer.stats.is_enemy:
		var he: Dictionary = _get_or_create(healer)
		if not he.is_empty():
			he["heal"] = float(he["heal"]) + amount
	if target != null and is_instance_valid(target):
		_emit_float(target, amount, "heal")


static func _emit_float(target: UnitActor, amount: float, kind: String) -> void:
	if _floating_cb.is_valid() and is_instance_valid(target):
		_floating_cb.call(target.global_position, int(round(amount)), kind)


static func get_sorted_entries(metric: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in _entries.keys():
		var e: Dictionary = _entries[k]
		if float(e.get(metric, 0.0)) > 0.0:
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get(metric, 0.0)) > float(b.get(metric, 0.0))
	)
	return out
