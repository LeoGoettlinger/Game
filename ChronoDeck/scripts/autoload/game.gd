extends Node
## Globales Spiel-Autoload: Profil (Meta-Fortschritt), Laufzustand, Speicherstand.

const PROFILE_PATH := "user://profile.json"

var profile: Dictionary = {
	"shards": 0,
	"wins": 0,
	"losses": 0,
	"best_floor": 0,
	"upgrades": {},
	"volume_master": 1.0,
	"volume_music": 0.8,
	"volume_sfx": 1.0,
	"fullscreen": false,
	"daily_best": 0,
}

## Aktueller Lauf (null im Menü)
var run: Dictionary = {}
var has_run: bool = false
var last_run_result: String = ""   # "" | "victory" | "defeat" (letzter beendeter Lauf, für Net/VS)

signal profile_changed
signal run_started
signal run_ended(result: String)
signal shards_changed(total: int)

func _ready() -> void:
	load_profile()

# ---------------------------------------------------------------- Profil
func load_profile() -> void:
	if not FileAccess.file_exists(PROFILE_PATH):
		save_profile()
		return
	var f := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in parsed:
			profile[k] = parsed[k]

func save_profile() -> void:
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Kann Profil nicht speichern: " + PROFILE_PATH)
		return
	f.store_string(JSON.stringify(profile, "\t"))
	f.close()
	profile_changed.emit()

func upgrade_level(id: String) -> int:
	return int(profile["upgrades"].get(id, 0))

func can_afford_upgrade(tree: Dictionary) -> bool:
	var lvl := upgrade_level(tree["id"])
	if lvl >= int(tree["max_level"]):
		return false
	return int(profile["shards"]) >= int(tree["costs"][lvl])

func buy_upgrade(id: String) -> bool:
	var trees: Array = DataStore.meta_trees()
	for tree in trees:
		if tree["id"] != id:
			continue
		var lvl := upgrade_level(id)
		if lvl >= int(tree["max_level"]):
			return false
		var cost := int(tree["costs"][lvl])
		if int(profile["shards"]) < cost:
			return false
		profile["shards"] = int(profile["shards"]) - cost
		profile["upgrades"][id] = lvl + 1
		save_profile()
		shards_changed.emit(profile["shards"])
		return true
	return false

func add_shards(amount: int) -> void:
	profile["shards"] = int(profile["shards"]) + amount
	save_profile()
	shards_changed.emit(profile["shards"])

# ---------------------------------------------------------------- Startwerte mit Meta-Upgrades
func run_max_hp() -> int:
	return 80 + upgrade_level("vitality") * 5

func run_starting_fragments() -> int:
	return upgrade_level("watchmaker")

func run_starting_gold() -> int:
	return 99 + upgrade_level("deep_pockets") * 15

func run_attack_bonus() -> int:
	return upgrade_level("sharpened_steel")

func run_starting_block() -> int:
	return upgrade_level("vestments") * 2

func run_card_choices() -> int:
	return 3 + upgrade_level("scholar")

# ---------------------------------------------------------------- Lauf-Management
func start_new_run(seed_value: int = 0, daily: bool = false) -> void:
	var seed := seed_value
	if seed == 0:
		seed = int(Time.get_unix_time_from_system()) & 0x7fffffff
	var deck: Array = []
	for i in 4:
		deck.append({"id": "strike", "upgraded": false})
	for i in 4:
		deck.append({"id": "guard", "upgraded": false})
	deck.append({"id": "pommel_strike", "upgraded": false})
	run = {
		"seed": seed,
		"daily": daily,
		"hp": run_max_hp(),
		"max_hp": run_max_hp(),
		"gold": run_starting_gold(),
		"fragments": run_starting_fragments(),
		"deck": deck,
		"relics": [],
		"map": MapGenerator.generate(seed),
		"completed": [],
		"current_node": -1,
		"shards_earned": 0,
		"floor_reached": 0,
		"phoenix_used": false,
	}
	has_run = true
	last_run_result = ""
	run_started.emit()

func current_completed() -> Array:
	return run.get("completed", [])

func available_nodes() -> Array:
	return MapGenerator.available_nodes(run["map"], run["completed"])

func enter_node(node_id: int) -> Dictionary:
	run["current_node"] = node_id
	var node := node_by_id(node_id)
	for n in run["map"]["nodes"]:
		if int(n["id"]) == node_id:
			run["floor_reached"] = max(int(run["floor_reached"]), int(n["floor"]) + 1)
	return node

func node_by_id(node_id: int) -> Dictionary:
	for n in run["map"]["nodes"]:
		if int(n["id"]) == node_id:
			return n
	return {}

func complete_current_node() -> void:
	var id := int(run["current_node"])
	if id >= 0 and not (id in run["completed"]):
		run["completed"].append(id)

func combat_player_snapshot() -> Dictionary:
	return {
		"hp": run["hp"],
		"max_hp": run["max_hp"],
		"gold": run["gold"],
		"fragments": run["fragments"],
		"attack_bonus": run_attack_bonus(),
		"starting_block": run_starting_block(),
	}

func combat_deck() -> Array:
	return run["deck"].duplicate(true)

func apply_combat_result(engine_state: Dictionary, shards: int) -> void:
	run["hp"] = int(engine_state["player"]["hp"])
	run["gold"] = int(run["gold"]) + int(engine_state["gold_earned"])
	run["fragments"] = int(engine_state["fragments"])
	run["shards_earned"] = int(run["shards_earned"]) + shards

func add_card_to_deck(card_id: String, upgraded: bool = false) -> void:
	run["deck"].append({"id": card_id, "upgraded": upgraded})

func remove_random_card() -> String:
	if run["deck"].is_empty():
		return ""
	var idx: int = randi() % run["deck"].size()
	var removed: String = run["deck"][idx]["id"]
	run["deck"].remove_at(idx)
	return removed

func upgrade_random_card() -> String:
	var upgradable: Array = []
	for i in run["deck"].size():
		if not run["deck"][i].get("upgraded", false):
			upgradable.append(i)
	if upgradable.is_empty():
		return ""
	var idx: int = upgradable[randi() % upgradable.size()]
	run["deck"][idx]["upgraded"] = true
	return run["deck"][idx]["id"]

func add_relic(relic_id: String) -> void:
	if not (relic_id in run["relics"]):
		run["relics"].append(relic_id)

func random_unowned_relic(rng_seed: int = -1) -> String:
	var all_ids: Array = DataStore.relics().keys()
	all_ids.sort()
	var unowned: Array = []
	for r in all_ids:
		if not (r in run["relics"]):
			unowned.append(r)
	if unowned.is_empty():
		return ""
	if rng_seed >= 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed
		return unowned[rng.randi_range(0, unowned.size() - 1)]
	return unowned[randi() % unowned.size()]

func spend_gold(amount: int) -> bool:
	if int(run["gold"]) < amount:
		return false
	run["gold"] = int(run["gold"]) - amount
	return true

func heal_run(amount: int) -> void:
	run["hp"] = min(int(run["max_hp"]), int(run["hp"]) + amount)

func damage_run(amount: int) -> void:
	# Events ignorieren Block; Phönix-Feder rettet nicht vor Events
	run["hp"] = max(1, int(run["hp"]) - amount) if int(run["hp"]) > amount else max(0, int(run["hp"]) - amount)

func end_run(result: String) -> void:
	has_run = false
	last_run_result = result
	var floor_reached := int(run.get("floor_reached", 0))
	profile["best_floor"] = max(int(profile["best_floor"]), floor_reached)
	if result == "victory":
		profile["wins"] = int(profile["wins"]) + 1
		if run.get("daily", false):
			var day_key := Time.get_date_string_from_system()
			profile["daily_best"] = max(int(profile.get("daily_best", 0)), 1)
	else:
		profile["losses"] = int(profile["losses"]) + 1
	# Shards auszahlen
	add_shards(int(run.get("shards_earned", 0)))
	save_profile()
	run_ended.emit(result)
