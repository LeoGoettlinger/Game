class_name DataStore
extends RefCounted
## Lädt und cached alle statischen JSON-Daten. Statisch -> headless testbar.

static var _cache: Dictionary = {}

static func load_json(path: String):
	if _cache.has(path):
		return _cache[path]
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataStore: Kann Datei nicht öffnen: " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed == null:
		push_error("DataStore: Ungültiges JSON: " + path)
		return {}
	_cache[path] = parsed
	return parsed

static func cards() -> Dictionary:
	return load_json("res://data/cards.json")

static func enemies() -> Dictionary:
	return load_json("res://data/enemies.json")

static func relics() -> Dictionary:
	return load_json("res://data/relics.json")

static func events() -> Dictionary:
	return load_json("res://data/events.json")

static func meta_trees() -> Array:
	return load_json("res://data/meta.json").get("trees", [])

## Karte inkl. Upgrade-Merge auflösen
static func card_def(id: String, upgraded: bool = false) -> Dictionary:
	var base_def: Variant = cards().get(id)
	if base_def == null:
		push_error("DataStore: Unbekannte Karte: " + id)
		return {}
	var def: Dictionary = base_def.duplicate(true)
	if upgraded and def.has("upgrade"):
		for key in def["upgrade"]:
			def[key] = def["upgrade"][key]
	def.erase("upgrade")
	def["id"] = id
	def["upgraded"] = upgraded
	return def

## Zufällige Karten-ID (ohne Startkarten-Exhaust-Pins), deterministisch über rng
static func random_card_id(rng: RandomNumberGenerator, pool_all: bool = true) -> String:
	var keys := cards().keys()
	keys.sort()
	return keys[rng.randi_range(0, keys.size() - 1)]
