extends SceneTree
## Headless Test-Runner: godot --headless --path ChronoDeck --script res://tests/test_runner.gd
## Prüft Datenintegrität, Kampf-Engine und Kartengenerator.

var passed := 0
var failed := 0

func _initialize() -> void:
	print("=== ChronoDeck Test-Suite ===")
	test_data_integrity()
	test_card_upgrade_merge()
	test_combat_start()
	test_strike_damage()
	test_block_absorbs()
	test_poison_ticks()
	test_rewind()
	test_free_rewind_once()
	test_fragment_scaling()
	test_repeat_last()
	test_victory()
	test_defeat()
	test_phoenix_feather()
	test_new_content()
	test_all_combat_content()
	test_map_generator()
	test_net_utils()
	print("")
	print("=== ERGEBNIS: %d bestanden, %d fehlgeschlagen ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

# ---------------------------------------------------------------- Assertions
func ok(cond: bool, test_name: String) -> void:
	if cond:
		passed += 1
		print("  ✓ %s" % test_name)
	else:
		failed += 1
		printerr("  ✗ %s" % test_name)

func eq(actual, expected, test_name: String) -> void:
	if actual == expected:
		passed += 1
		print("  ✓ %s" % test_name)
	else:
		failed += 1
		printerr("  ✗ %s (erwartet: %s, erhalten: %s)" % [test_name, str(expected), str(actual)])

func _deck(ids: Array) -> Array:
	var deck: Array = []
	for id in ids:
		deck.append({"id": id, "upgraded": false})
	return deck

func _player(hp: int = 80, fragments: int = 3) -> Dictionary:
	return {"hp": hp, "max_hp": 80, "gold": 99, "fragments": fragments, "attack_bonus": 0, "starting_block": 0}

func _find_hand_index(engine: CombatEngine, card_id: String) -> int:
	var hand: Array = engine.get_state()["hand"]
	for i in hand.size():
		if hand[i]["id"] == card_id:
			return i
	return -1

# ---------------------------------------------------------------- Tests
func test_data_integrity() -> void:
	print("[Daten]")
	var expected_counts: Dictionary = DataStore.load_json("res://data/content_counts.json")
	var cards: Dictionary = DataStore.cards()
	eq(cards.size(), int(expected_counts["cards"]), "Kartenanzahl laut Manifest (%d)" % int(expected_counts["cards"]))
	var known_kinds := ["damage", "damage_per_fragment", "damage_block", "block", "heal", "draw", "energy",
		"fragment", "self_damage", "status", "repeat_last"]
	var known_statuses := ["strength", "vulnerable", "weak", "poison", "thorns", "regen", "stun"]
	var errors := 0
	for id in cards:
		var c: Dictionary = cards[id]
		for key in ["name", "cost", "type", "archetype", "text", "effects"]:
			if not c.has(key):
				printerr("    Karte %s: fehlt %s" % [id, key])
				errors += 1
		for fx in c.get("effects", []):
			if not (fx.get("kind", "") in known_kinds):
				printerr("    Karte %s: unbekannter Effekt %s" % [id, str(fx.get("kind", ""))])
				errors += 1
			if fx.get("kind") == "status" and not (fx.get("status", "") in known_statuses):
				printerr("    Karte %s: unbekannter Status %s" % [id, str(fx.get("status", ""))])
				errors += 1
	ok(errors == 0, "Alle Karten-Definitionen valide")
	var enemies: Dictionary = DataStore.enemies()
	eq(enemies.size(), int(expected_counts["enemies"]), "Gegneranzahl laut Manifest (%d)" % int(expected_counts["enemies"]))
	for id in enemies:
		var e: Dictionary = enemies[id]
		ok(FileAccess.file_exists("res://assets/textures/enemy_%s.png" % e["sprite"]), "Sprite existiert: %s" % e["sprite"])
		ok(e["moves"].size() >= 2, "Gegner hat mindestens 2 Züge: %s" % id)
	ok(DataStore.relics().size() == int(expected_counts["relics"]), "Reliktanzahl laut Manifest (%d)" % int(expected_counts["relics"]))
	ok(DataStore.events().size() == int(expected_counts["events"]), "Ereignisanzahl laut Manifest (%d)" % int(expected_counts["events"]))
	ok(DataStore.meta_trees().size() == int(expected_counts["meta_trees"]), "Meta-Baum-Anzahl laut Manifest (%d)" % int(expected_counts["meta_trees"]))
	for relic_id in DataStore.relics():
		var r: Dictionary = DataStore.relics()[relic_id]
		ok(FileAccess.file_exists("res://assets/textures/icon_%s.png" % r["icon"]), "Relikt-Icon: %s" % relic_id)

func test_card_upgrade_merge() -> void:
	print("[Karten-Upgrades]")
	eq(int(DataStore.card_def("strike", true)["effects"][0]["amount"]), 9, "Hieb+ macht 9 Schaden")
	eq(int(DataStore.card_def("paradox_echo", true)["cost"]), 0, "Paradox-Echo+ kostet 0")
	eq(int(DataStore.card_def("guard", true)["effects"][0]["amount"]), 8, "Deckung+ gibt 8 Block")
	eq(int(DataStore.card_def("strike", false)["effects"][0]["amount"]), 6, "Hieb unverändert 6")

func test_combat_start() -> void:
	print("[Kampfbeginn]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 3), _deck(["strike", "strike", "guard", "guard", "pommel_strike"]), [], ["clockwork_imp"], 42)
	e.start()
	var s: Dictionary = e.get_state()
	eq(s["hand"].size(), 5, "5 Karten auf der Hand")
	eq(int(s["turn"]), 1, "Zug 1")
	eq(int(s["player"]["energy"]), 3, "3 Energie")
	eq(s["enemies"].size(), 1, "1 Gegner")

func test_strike_damage() -> void:
	print("[Angriff]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 3), _deck(["strike", "strike", "guard", "guard", "pommel_strike"]), [], ["clockwork_imp"], 42)
	e.start()
	var idx := _find_hand_index(e, "strike")
	eq(e.play_card(idx, 0), true, "Hieb spielbar")
	eq(int(e.get_state()["enemies"][0]["hp"]), 20, "Gegner hat 20 LP (26 - 6)")
	eq(int(e.get_state()["player"]["energy"]), 2, "Energie verbraucht")

func test_block_absorbs() -> void:
	print("[Block]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), [], ["clockwork_imp"], 42)
	e.start()
	var idx := _find_hand_index(e, "guard")
	e.play_card(idx, 0)
	eq(int(e.get_state()["player"]["block"]), 5, "5 Block nach Deckung")
	e.end_turn()
	# Feind: Zahnrad-Kobold Zug 1 = Kratzen 6 Schaden, 5 von Block absorbiert
	eq(int(e.get_state()["player"]["hp"]), 79, "1 Schaden durch Block absorbiert")

func test_poison_ticks() -> void:
	print("[Gift]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), [], ["clockwork_imp"], 42)
	e.start()
	e.state["enemies"][0]["poison"] = 2
	e.end_turn()
	eq(int(e.get_state()["enemies"][0]["hp"]), 24, "Gift macht 2 Schaden zu Gegnerzugbeginn")

func test_rewind() -> void:
	print("[Zurückspulen]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 3), _deck(["strike", "strike", "guard", "guard", "pommel_strike"]), [], ["clockwork_imp"], 42)
	e.start()
	var hp_before := int(e.get_state()["enemies"][0]["hp"])
	var idx := _find_hand_index(e, "strike")
	e.play_card(idx, 0)
	eq(int(e.get_state()["enemies"][0]["hp"]), hp_before - 6, "Schaden vor Zurückspulen")
	eq(e.can_rewind(), true, "Zurückspulen möglich")
	eq(e.rewind(), true, "Zurückspulen erfolgreich")
	var s: Dictionary = e.get_state()
	eq(int(s["enemies"][0]["hp"]), hp_before, "Gegner-LP vollständig restauriert")
	eq(int(s["player"]["energy"]), 3, "Energie restauriert")
	eq(int(s["fragments"]), 2, "1 Fragment verbraucht")
	eq(s["hand"].size(), 5, "Hand restauriert")

func test_free_rewind_once() -> void:
	var e := CombatEngine.new()
	e.new_combat(_player(80, 1), _deck(["strike", "guard"]), ["chronos_watch"], ["clockwork_imp"], 42)
	e.start()
	eq(e.rewind_cost(), 0, "Chronos-Uhr: erstes Zurückspulen gratis")
	ok(e.rewind(), "Chronos-Uhr: gratis zurückgespult")
	eq(e.rewind_cost(), 1, "Chronos-Uhr: zweites Zurückspulen kostet ein Fragment")
	ok(e.rewind(), "Chronos-Uhr: danach Fragment bezahlt")
	ok(not e.can_rewind(), "Chronos-Uhr: Snapshot setzt Gratisbonus nicht zurück")

func test_fragment_scaling() -> void:
	print("[Fragment-Skalierung]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 4), _deck(["fate_rewrite", "fate_rewrite", "guard", "guard", "guard"]), [], ["clockwork_imp"], 42)
	e.start()
	var idx := _find_hand_index(e, "fate_rewrite")
	e.play_card(idx, 0)
	eq(int(e.get_state()["enemies"][0]["hp"]), 10, "Schicksalsumschreibung: 4 × 4 = 16 Schaden")

func test_repeat_last() -> void:
	print("[Paradox-Echo]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 0), _deck(["strike", "paradox_echo", "guard", "guard", "guard"]), [], ["clockwork_imp"], 42)
	e.start()
	e.play_card(_find_hand_index(e, "strike"), 0)
	var hp_after_strike := int(e.get_state()["enemies"][0]["hp"])
	e.play_card(_find_hand_index(e, "paradox_echo"), 0)
	eq(int(e.get_state()["enemies"][0]["hp"]), hp_after_strike - 6, "Echo wiederholt Hieb (nochmal 6 Schaden)")

func test_victory() -> void:
	print("[Sieg]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(80, 0), _deck(["strike", "strike", "guard", "guard", "pommel_strike"]), [], ["clockwork_imp"], 42)
	e.start()
	e.state["enemies"][0]["hp"] = 1
	var idx := _find_hand_index(e, "strike")
	e.play_card(idx, 0)
	eq(e.is_over(), true, "Kampf beendet")
	eq(str(e.get_state()["result"]), "victory", "Sieg registriert")
	ok(int(e.get_state()["gold_earned"]) >= 8, "Gold erhalten (%d)" % int(e.get_state()["gold_earned"]))

func test_defeat() -> void:
	print("[Niederlage]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(1, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), [], ["clockwork_imp"], 42)
	e.start()
	e.end_turn()
	eq(e.is_over(), true, "Kampf beendet")
	eq(str(e.get_state()["result"]), "defeat", "Niederlage registriert")

func test_phoenix_feather() -> void:
	print("[Phönix-Feder]")
	var e: CombatEngine = CombatEngine.new()
	e.new_combat(_player(1, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), ["phoenix_feather"], ["clockwork_imp"], 42)
	e.start()
	e.end_turn()
	eq(e.is_over(), false, "Überlebt tödlichen Schaden mit 1 LP")
	eq(int(e.get_state()["player"]["hp"]), 1, "Überlebt mit genau 1 LP")

func test_new_content() -> void:
	print("[Neuer Content]")
	var new_cards := ["shield_slam", "battle_trance", "berserker_swing",
		"time_sight", "fragment_burst", "hindering_glance",
		"grim_feast", "mirror_strike", "corrupt_fragment",
		"numbing_hex", "plague_touch", "rot_armor"]
	for id in new_cards:
		ok(not DataStore.card_def(id).is_empty(), "Karte vorhanden: %s" % id)
		ok(DataStore.card_def(id, true).has("id"), "Upgrade auflösbar: %s" % id)
	# Eisenidol: 5 Block zu Kampfbeginn
	var e_idol: CombatEngine = CombatEngine.new()
	e_idol.new_combat(_player(80, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), ["iron_idol"], ["clockwork_imp"], 42)
	e_idol.start()
	eq(int(e_idol.get_state()["player"]["block"]), 5, "Eisenidol: 5 Block zu Kampfbeginn")
	# Dornenweste: 2 Dornen
	var e_vest: CombatEngine = CombatEngine.new()
	e_vest.new_combat(_player(80, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), ["thorn_vest"], ["clockwork_imp"], 42)
	e_vest.start()
	eq(int(e_vest.get_state()["player"]["thorns"]), 2, "Dornenweste: 2 Dornen zu Kampfbeginn")
	# Kriegstrommel: 1 Stärke
	var e_drum: CombatEngine = CombatEngine.new()
	e_drum.new_combat(_player(80, 0), _deck(["guard", "guard", "guard", "guard", "guard"]), ["war_drum"], ["clockwork_imp"], 42)
	e_drum.start()
	eq(int(e_drum.get_state()["player"]["strength"]), 1, "Kriegstrommel: 1 Stärke zu Kampfbeginn")
	# Kelch der Kraft: erster Gegner-Kill heilt 6 LP
	var e_vigor: CombatEngine = CombatEngine.new()
	e_vigor.new_combat(_player(40, 0), _deck(["strike", "strike", "guard", "guard", "guard"]), ["vigor_chalice"], ["clockwork_imp"], 42)
	e_vigor.start()
	e_vigor.state["enemies"][0]["hp"] = 1
	e_vigor.play_card(_find_hand_index(e_vigor, "strike"), 0)
	eq(int(e_vigor.get_state()["player"]["hp"]), 46, "Kelch der Kraft: Heilung beim ersten Kill")
	# Zeitblick: Fragment + Karte, Erschöpfung
	var e_sight: CombatEngine = CombatEngine.new()
	e_sight.new_combat(_player(80, 3), _deck(["time_sight", "time_sight", "guard", "guard", "guard"]), [], ["clockwork_imp"], 42)
	e_sight.start()
	e_sight.play_card(_find_hand_index(e_sight, "time_sight"), 0)
	eq(int(e_sight.get_state()["fragments"]), 4, "Zeitblick: +1 Fragment")
	eq(e_sight.get_state()["exhaust_pile"].size(), 1, "Zeitblick: Karte erschöpft sich")
	# Neue Gegner definiert und mit Sprite
	ok(DataStore.enemies().has("clockwork_rat"), "Uhrwerk-Ratte definiert")
	ok(DataStore.enemies().has("rift_herald"), "Rift-Herold definiert")
	ok(DataStore.enemies()["rift_herald"]["tier"] == "elite", "Rift-Herold ist Elite")

func test_all_combat_content() -> void:
	print("[Smoke-Test aller Kampfinhalte]")
	for id in DataStore.cards():
		for upgraded in [false, true]:
			var engine := CombatEngine.new()
			engine.new_combat(_player(500, 4), [{"id": id, "upgraded": upgraded}], [], ["chronos_warden"], 42)
			engine.start()
			ok(engine.play_card(0, 0), "Karte %s spielbar (aufgewertet: %s)" % [id, upgraded])
			ok(int(engine.get_state()["player"]["energy"]) >= 0, "Karte %s: keine negative Energie" % id)
	for id in DataStore.enemies():
		var engine := CombatEngine.new()
		engine.new_combat(_player(5000, 4), _deck(["guard", "strike"]), [], [id], 42)
		engine.start()
		for turn in DataStore.enemies()[id]["moves"].size() + 2:
			ok(not engine.get_enemy_intent(0).is_empty(), "%s: Absicht in Runde %d sichtbar" % [id, turn + 1])
			engine.end_turn()
		ok(not engine.is_over(), "%s: Gegner-Zugfolge vollständig ausgeführt" % id)
	for id in DataStore.relics():
		var engine := CombatEngine.new()
		engine.new_combat(_player(500, 4), _deck(["strike", "guard"]), [id], ["chronos_warden"], 42)
		engine.start()
		ok(engine.play_card(_find_hand_index(engine, "strike"), 0), "Relikt %s: Spielzug möglich" % id)
		engine.end_turn()
		ok(engine.rewind(), "Relikt %s: Rückspulen möglich" % id)

func test_map_generator() -> void:
	print("[Kartengenerator]")
	for seed in range(1, 129):
		var map: Dictionary = MapGenerator.generate(seed)
		var boss_count := 0
		var starts := 0
		var node_ids := {}
		for n in map["nodes"]:
			if node_ids.has(n["id"]):
				failed += 1
				printerr("  ✗ Seed %d: doppelte Knoten-ID" % seed)
			node_ids[n["id"]] = true
			if n["type"] == "boss":
				boss_count += 1
			if int(n["floor"]) == 0:
				starts += 1
		ok(boss_count == 1, "Seed %d: genau 1 Bossknoten" % seed)
		ok(starts == 3, "Seed %d: 3 Startknoten" % seed)
		# BFS von allen Startknoten zum Boss
		var edges: Array = map["edges"]
		var target := -1
		for n in map["nodes"]:
			if n["type"] == "boss":
				target = int(n["id"])
		# Rückwärts vom Boss erreichbar?
		var reachable := {target: true}
		var changed := true
		while changed:
			changed = false
			for e in edges:
				var a := int(e[0])
				var b := int(e[1])
				if reachable.has(b) and not reachable.has(a):
					reachable[a] = true
					changed = true
		var all_starts_reach := true
		for n in map["nodes"]:
			if not reachable.has(int(n["id"])):
				all_starts_reach = false
		ok(all_starts_reach, "Seed %d: Boss von allen Knoten erreichbar" % seed)
		# Keine ungültigen Kanten
		var valid_edges := true
		for e in edges:
			if not node_ids.has(e[0]) or not node_ids.has(e[1]):
				valid_edges = false
		ok(valid_edges, "Seed %d: Kanten valide" % seed)
	var final_map: Dictionary = MapGenerator.generate(42)
	eq(MapGenerator.available_nodes(final_map, []).size(), 3, "Zu Beginn sind 3 Startknoten verfügbar")
	var branch := {"edges": [[0, 1], [0, 2], [1, 3]]}
	eq(MapGenerator.available_nodes(branch, [0, 1]), [3], "Alter Abzweig bleibt nach Pfadentscheidung geschlossen")

# ---------------------------------------------------------------- Multiplayer-Hilfslogik
func test_net_utils() -> void:
	print("-- NetUtils --")
	eq(NetUtils.normalize_room_code("myapp123"), "myapp123", "Normalisierung: nackter Code")
	eq(NetUtils.normalize_room_code("https://myapp123.trycloudflare.com"), "myapp123", "Normalisierung: volle URL")
	eq(NetUtils.normalize_room_code("HTTPS://myapp123.trycloudflare.com/"), "myapp123", "Normalisierung: Schema+Großschreibung+Slash")
	eq(NetUtils.normalize_room_code("wss://myapp123.trycloudflare.com/path?q=1"), "myapp123", "Normalisierung: wss+Pfad+Query")
	eq(NetUtils.normalize_room_code("myapp123.trycloudflare.com"), "myapp123", "Normalisierung: Domain ohne Schema")
	eq(NetUtils.normalize_room_code("  myapp123  "), "myapp123", "Normalisierung: Whitespace")
	eq(NetUtils.normalize_room_code("my_app123"), "", "Ungültige Zeichen werden abgelehnt")
	eq(NetUtils.normalize_room_code(""), "", "Leere Eingabe wird abgelehnt")
	eq(NetUtils.normalize_room_code("-myapp123"), "", "Führender Bindestrich abgelehnt")
	eq(NetUtils.normalize_room_code("myapp123.trycloudflare.com.evil.com"), "", "Domain-Trickserei abgelehnt")
	for pair in [
		["https://quick-tunnel-123.trycloudflare.com", "quick-tunnel-123"],
		["boring-dictionary-42.trycloudflare.com", "boring-dictionary-42"],
	]:
		eq(NetUtils.normalize_room_code(pair[0]), pair[1], "Echte Try-Tunnel-Form: %s" % pair[0])
	eq(NetUtils.ws_url_for_code("myapp123"), "wss://myapp123.trycloudflare.com", "WS-URL-Konstruktion")
	eq(NetUtils.parse_tunnel_url_line('2026-11-29INF +--------------------------------------------------------------------------------------------+'), "", "Keine URL → leer")
	eq(NetUtils.parse_tunnel_url_line("|  Your quick Tunnel has been created! Visit it at (it may take some time to be reachable):  |"), "", "Kein Host in Dekozeile")
	eq(NetUtils.parse_tunnel_url_line("|  https://myapp123.trycloudflare.com                                             |"), "myapp123", "Tunnel-URL aus cloudflared-Ausgabe")
	eq(NetUtils.parse_tunnel_url_line("2026-11-29T10:00:00Z INF https://myapp123.trycloudflare.com registered"), "myapp123", "Tunnel-URL aus Logzeile")
	eq(NetUtils.parse_tunnel_url_line("https://nope_bad.trycloudflare.com"), "", "Ungültige Subdomain → leer")
	var code := NetUtils.generate_pairing_code()
	eq(code.length(), 4, "Pairing-Code ist 4 Zeichen lang")
	eq(NetUtils.is_valid_pairing_code(code), true, "Generierter Pairing-Code ist valide")
	eq(NetUtils.is_valid_pairing_code("12a4"), false, "Buchstaben im Pairing-Code ungültig")
	eq(NetUtils.is_valid_pairing_code("12345"), false, "Fünf Stellen ungültig")
	eq(NetUtils.is_valid_pairing_code(""), false, "Leerer Pairing-Code ungültig")