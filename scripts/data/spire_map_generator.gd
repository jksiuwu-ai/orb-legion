class_name SpireMapGenerator
extends RefCounted

## Generates a 10-floor Slay the Spire style DAG with 1-3 branching paths per node.
## Floor 0 = starting combat, Floors 1..8 = combat / elite / relic / equipment, Floor 9 = Grand BOSS.

const TOTAL_FLOORS: int = 10


static func generate_map(seed_val: int = -1) -> Array[Array]:
	var rng := RandomNumberGenerator.new()
	if seed_val >= 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var floors: Array[Array] = []
	for f: int in range(TOTAL_FLOORS):
		var count: int = 3
		if f == 0:
			count = 2
		elif f == TOTAL_FLOORS - 1:
			count = 1
		else:
			count = rng.randi_range(2, 3)

		var row: Array[Dictionary] = []
		for i: int in range(count):
			var ntype: String = _pick_node_type(f, rng)
			var x_norm: float = 0.5 if count == 1 else lerpf(0.20, 0.80, float(i) / float(count - 1))
			row.append({
				"id": "F%d_N%d" % [f, i],
				"floor": f,
				"index": i,
				"type": ntype, # "combat" | "elite" | "relic" | "equip" | "boss"
				"x_norm": clampf(x_norm + rng.randf_range(-0.04, 0.04), 0.14, 0.86) if count > 1 else 0.5,
				"next": [] as Array[String],
				"visited": false,
			})
		floors.append(row)

	# Connect each node to 1..3 nodes on the next floor with guaranteed reachability to Boss.
	for f: int in range(TOTAL_FLOORS - 1):
		var cur_row: Array = floors[f]
		var nxt_row: Array = floors[f + 1]
		var incoming_count: Dictionary = {}
		for n_next: Dictionary in nxt_row:
			incoming_count[str(n_next["id"])] = 0

		for i: int in range(cur_row.size()):
			var cur_n: Dictionary = cur_row[i]
			var next_ids: Array[String] = []
			if nxt_row.size() == 1:
				next_ids.append(str(nxt_row[0]["id"]))
				incoming_count[str(nxt_row[0]["id"])] = int(incoming_count[str(nxt_row[0]["id"])]) + 1
			else:
				var max_links: int = mini(3, nxt_row.size())
				var desired: int = rng.randi_range(1, max_links)
				# Always connect to the closest node index first so lines stay clean
				var center_j: int = clampi(int(round(float(i) * float(nxt_row.size() - 1) / maxf(1.0, float(cur_row.size() - 1)))), 0, nxt_row.size() - 1)
				var candidates: Array[int] = [center_j]
				for offset: int in [1, -1, 2, -2]:
					var cand: int = center_j + offset
					if cand >= 0 and cand < nxt_row.size() and not candidates.has(cand):
						candidates.append(cand)
				for k: int in range(mini(desired, candidates.size())):
					var tid: String = str(nxt_row[candidates[k]]["id"])
					if not next_ids.has(tid):
						next_ids.append(tid)
						incoming_count[tid] = int(incoming_count[tid]) + 1
			cur_n["next"] = next_ids

		# Ensure every node on the next floor has at least one incoming edge.
		for j: int in range(nxt_row.size()):
			var nid: String = str(nxt_row[j]["id"])
			if int(incoming_count[nid]) == 0:
				var src_i: int = clampi(int(round(float(j) * float(cur_row.size() - 1) / maxf(1.0, float(nxt_row.size() - 1)))), 0, cur_row.size() - 1)
				var src_next: Array = cur_row[src_i]["next"]
				if not src_next.has(nid):
					src_next.append(nid)

	return floors


static func _pick_node_type(floor_idx: int, rng: RandomNumberGenerator) -> String:
	if floor_idx == 0:
		return "combat"
	if floor_idx == TOTAL_FLOORS - 1:
		return "boss"
	var roll: float = rng.randf()
	if floor_idx == 1:
		return "equip" if roll < 0.20 else ("relic" if roll < 0.40 else "combat")
	# Reduced Relic (12%) & Equipment (12%) odds; Combat (55%) & Elite (21%) dominate
	if roll < 0.12:
		return "relic"
	if roll < 0.24:
		return "equip"
	if floor_idx >= 3 and roll < 0.45:
		return "elite"
	return "combat"


static func get_node_meta(ntype: String) -> Dictionary:
	match ntype:
		"combat":
			return {"label": "戰鬥", "icon": "⚔", "color": Color(0.86, 0.38, 0.32, 1.0)}
		"elite":
			return {"label": "精英", "icon": "☠", "color": Color(0.95, 0.24, 0.52, 1.0)}
		"relic":
			return {"label": "遺物", "icon": "🔮", "color": Color(0.68, 0.46, 1.0, 1.0)}
		"equip":
			return {"label": "裝備", "icon": "🧰", "color": Color(0.98, 0.78, 0.26, 1.0)}
		"boss":
			return {"label": "BOSS", "icon": "👑", "color": Color(1.0, 0.22, 0.22, 1.0)}
	return {"label": "未知", "icon": "?", "color": Color(0.7, 0.7, 0.7, 1.0)}
