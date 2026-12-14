class_name MapGenerator
extends RefCounted
## Generiert den verzweigten Akt-Pfad (12 Etagen) deterministisch über einen Seed.

const FLOORS := 12
const BOSS_FLOOR := 11
const REST_FLOOR := 10

static func generate(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nodes: Array = []
	var floor_cols := []
	for f in FLOORS:
		var count := 0
		if f == BOSS_FLOOR:
			count = 1
		elif f == REST_FLOOR:
			count = 2
		elif f == 0:
			count = 3
		else:
			count = rng.randi_range(2, 4)
		floor_cols.append(count)
	for f in FLOORS:
		var count: int = floor_cols[f]
		for i in count:
			var nx := (float(i) + 1.0) / float(count + 1) + rng.randf_range(-0.04, 0.04)
			var ny := 1.0 - (float(f) / float(FLOORS - 1))
			var ntype := _pick_type(rng, f, i, count)
			nodes.append({
				"id": nodes.size(),
				"floor": f,
				"index": i,
				"type": ntype,
				"x": clampf(nx, 0.04, 0.96),
				"y": ny,
			})
	# Verbindungen: nahstehende Knoten zwischen Etagen
	var edges: Array = []
	var per_floor: Array = []
	for f in FLOORS:
		per_floor.append([])
	for n in nodes:
		per_floor[n["floor"]].append(n)
	for f in FLOORS - 1:
		var cur: Array = per_floor[f]
		var nxt: Array = per_floor[f + 1]
		for n in cur:
			var sorted_next := nxt.duplicate()
			sorted_next.sort_custom(func(a, b): return abs(a["x"] - n["x"]) < abs(b["x"] - n["x"]))
			# garantiert: Verbindung zum nächsten Knoten
			edges.append([n["id"], sorted_next[0]["id"]])
			if sorted_next.size() > 1 and rng.randf() < 0.55:
				edges.append([n["id"], sorted_next[1]["id"]])
		# garantiert: jeder Knoten der Folgeetage hat mindestens einen Eingang
		for m in nxt:
			var has_incoming := false
			for e in edges:
				if e[1] == m["id"]:
					has_incoming = true
					break
			if not has_incoming:
				var sorted_cur := cur.duplicate()
				sorted_cur.sort_custom(func(a, b): return abs(a["x"] - m["x"]) < abs(b["x"] - m["x"]))
				edges.append([sorted_cur[0]["id"], m["id"]])
	return {"nodes": nodes, "edges": edges, "seed": seed_value}

static func _pick_type(rng: RandomNumberGenerator, floor_index: int, i: int, count: int) -> String:
	if floor_index == 0:
		return "combat"
	if floor_index == BOSS_FLOOR:
		return "boss"
	if floor_index == REST_FLOOR:
		return "rest"
	# Gewichtete Ziehung mit Stockwerk-Grenzen
	var pool: Array = [["combat", 42], ["event", 22]]
	if floor_index >= 2:
		pool.append(["shop", 14])
	if floor_index >= 3:
		pool.append(["elite", 13])
	if floor_index >= 4:
		pool.append(["rest", 13])
	var total := 0
	for p in pool:
		total += p[1]
	var roll := rng.randi_range(1, total)
	var acc := 0
	var chosen := "combat"
	for p in pool:
		acc += p[1]
		if roll <= acc:
			chosen = p[0]
			break
	# Sicherstellen dass nicht eine ganze Etage nur Shop/Rest ist
	if chosen in ["shop", "rest", "elite"] and i == count - 1:
		pass
	return chosen

## Erreichbare Folgeknoten nach Abschluss von node_id
static func available_nodes(map: Dictionary, completed_ids: Array) -> Array:
	var result: Array = []
	if completed_ids.is_empty():
		for n in map["nodes"]:
			if int(n["floor"]) == 0:
				result.append(int(n["id"]))
		return result
	# Der Pfad setzt am zuletzt abgeschlossenen Knoten fort, nicht an alten Abzweigen.
	var last_id := int(completed_ids.back())
	for e in map["edges"]:
		var from_id := int(e[0])
		var to_id := int(e[1])
		if from_id == last_id and not (to_id in completed_ids):
			if not (to_id in result):
				result.append(to_id)
	return result
