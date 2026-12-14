extends Node
## Läuft als echte Szene, damit alle Autoloads und der UI-Controller geladen werden.

const MAIN := preload("res://scenes/main.tscn")
var app: Control
var failed := false

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	app = MAIN.instantiate()
	add_child(app)
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		await _solo()
	elif args[0] == "host":
		await _host(args[1], args[2], args.has("tunnel"))
	elif args[0] == "guest":
		await _guest(args[1], args[2], args[3] if args.size() > 3 else "")
	else:
		check(false, "Unbekannter Testmodus")
	Net.reset()
	if DisplayServer.get_name() != "headless":
		Audio.stop_all()
		await get_tree().create_timer(0.3).timeout
	await get_tree().process_frame
	get_tree().quit(1 if failed else 0)

func check(ok: bool, label: String) -> bool:
	print(("✓ " if ok else "✗ ") + label)
	if not ok:
		failed = true
	return ok

func wait_for(condition: Callable, label: String, timeout_ms: int = 8000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return check(condition.call(), label)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event)

func capture(name: String) -> void:
	var directory := OS.get_environment("CHRONODECK_SCREENSHOTS")
	if directory.is_empty():
		return
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if not check(not image.is_empty(), "Gerenderter Bildschirm: " + name):
		return
	var background := image.get_pixel(0, 0)
	var variation := false
	for x in range(0, image.get_width(), 24):
		for y in range(0, image.get_height(), 24):
			if not image.get_pixel(x, y).is_equal_approx(background):
				variation = true
				break
	check(variation, "Bildschirm ist kein einfarbiges Bild: " + name)
	check(image.save_png(directory.path_join(name + ".png")) == OK, "Screenshot gespeichert: " + name)

func _solo() -> void:
	if not check(is_instance_valid(app.current), "Hauptmenü geladen"):
		return
	await capture("01-menu")
	if DisplayServer.get_name() != "headless":
		check(Audio.music_playing(), "Menümusik läuft im grafischen Client")
	app.current._toggle_settings()
	await get_tree().process_frame
	var toggle: CheckBox
	for node in app.current.find_children("*", "CheckBox", true, false):
		if node.text.contains("Reduzierte Effekte"):
			toggle = node
	if check(toggle != null, "Effekt-Einstellung sichtbar"):
		toggle.button_pressed = true
		Game.profile["reduce_fx"] = false
		Game.load_profile()
		check(Game.profile.get("reduce_fx", false), "Effekt-Einstellung gespeichert und neu geladen")
	if check(Net._listen_local(), "Host-Port für Tunnel-Fehlertest geöffnet"):
		var original_port: int = Net.port
		var reported: Array[String] = []
		Net.host_tunnel_failed.connect(func(reason: String): reported.append(reason), CONNECT_ONE_SHOT)
		Net._on_tunnel_failed("Simulierter Cloudflare-Fehler (HTTP 429)")
		check(Net.role == Net.ROLE_NONE and not reported.is_empty(), "Tunnel-Fehler setzt die Lobby zurück und wird gemeldet")
		check(Net._listen_local() and Net.port == original_port, "Erneutes Hosten kann denselben Port nutzen")
		Net.reset()
	app.show_multiplayer()
	await get_tree().process_frame
	check(app.current is Control and not Net.match_active, "Multiplayer-Lobby lädt")
	app.show_menu()
	app.start_run(true)
	var daily_seed: int = Game.run["seed"]
	app.start_run(true)
	check(Game.run["seed"] == daily_seed and Game.run["daily"], "Tageslauf hat wiederholbaren Seed")
	Game.start_new_run(12345, false)
	Game.run["fragments"] = 2
	app.show_map()
	await capture("02-karte")
	var choices: Array = Game.available_nodes()
	if not check(not choices.is_empty(), "Karte hat einen verfügbaren Startknoten"):
		return
	app.current._on_node_pressed(choices[0])
	await get_tree().process_frame
	if not check(app.current.get("engine") != null, "Startknoten öffnet Kampf"):
		return
	await capture("03-kampf")
	var combat: Control = app.current
	check(not combat.engine.get_state()["enemies"].is_empty(), "Kampf zeigt Gegner")
	var energy: int = combat.engine.get_state()["player"]["energy"]
	key(KEY_1)
	check(combat.engine.get_state()["player"]["energy"] < energy, "Karte per Tastatur gespielt")
	key(KEY_R)
	check(combat.engine.get_state()["player"]["energy"] == energy and combat.engine.get_state()["fragments"] == 1,
		"R stellt den Zug wieder her und verbraucht ein Fragment")
	var turn: int = combat.engine.get_state()["turn"]
	key(KEY_ENTER)
	await get_tree().process_frame
	check(combat.engine.get_state()["turn"] == turn + 1, "Enter beendet den Kampfzug")
	app.show_reward({"type": "combat"})
	await get_tree().process_frame
	await capture("04-belohnung")
	var deck_before: int = Game.run["deck"].size()
	key(KEY_1)
	check(Game.run["deck"].size() == deck_before + 1, "Belohnung per Tastatur ins Deck gelegt")
	await get_tree().create_timer(0.8).timeout
	Game.run["gold"] = 100
	Game.run["hp"] = 10
	app.show_shop()
	await get_tree().process_frame
	app.current._buy_heal()
	check(Game.run["gold"] < 100 and Game.run["hp"] > 10, "Händler verkauft Heilung")
	var hp: int = Game.run["hp"]
	app.show_rest()
	await get_tree().process_frame
	app.current._on_heal()
	check(Game.run["hp"] > hp, "Lagerfeuer heilt")
	await get_tree().create_timer(1.1).timeout
	app.show_event({"type": "event"})
	await get_tree().process_frame
	check(not app.current._event.is_empty(), "Ereignis lädt")
	for button in app.current.find_children("*", "Button", true, false):
		if not button.disabled:
			button.pressed.emit()
			break
	check(app.current._resolved, "Ereignisoption wird ausgeführt")
	app.show_meta()
	await get_tree().process_frame
	var tree: Dictionary = DataStore.meta_trees()[0]
	Game.profile["shards"] = tree["costs"][0]
	check(Game.buy_upgrade(tree["id"]) and Game.upgrade_level(tree["id"]) == 1, "Meta-Aufwertung gekauft")
	Game.end_run("defeat")
	app.show_end("defeat")
	await get_tree().process_frame
	check(not Game.has_run and Game.last_run_result == "defeat", "Niederlage und Ergebnisbildschirm")
	var wins: int = Game.profile["wins"]
	Game.start_new_run(12345, false)
	Game.run["deck"] = [{"id": "strike", "upgraded": false}]
	app.show_combat({"type": "boss"})
	await get_tree().process_frame
	app.current.engine.get_state()["enemies"][0]["hp"] = 1
	key(KEY_1)
	await wait_for(func(): return Game.last_run_result == "victory", "Boss-Sieg beendet den Lauf")
	check(not Game.has_run and Game.profile["wins"] == wins + 1, "Boss-Sieg wird im Profil verbucht")
	await capture("05-boss-sieg")

func _host(mode: String, rendezvous: String, tunnel: bool) -> void:
	if tunnel:
		Net.host_tunnel_failed.connect(func(reason: String):
			check(false, reason.replace("\n", " · ")))
		Net.host_tunnel_ready.connect(func(_code: String, _url: String): print("Cloudflare-Edge registriert"))
		Net.host_match(mode)
		if not await wait_for(func(): return not Net.room_code.is_empty() or failed, "Tunnel antwortet", 43000) or failed:
			return
	else:
		Net.mode = mode
		if not check(Net._listen_local(), "Host lauscht auf Loopback"):
			return
	var ready := FileAccess.open(rendezvous, FileAccess.WRITE)
	ready.store_string(Net.room_code if tunnel else str(Net.port))
	ready.close()
	if not await wait_for(func(): return not Net.pending_peers.is_empty(), "Beitrittsanfrage angekommen", 50000 if tunnel else 8000):
		return
	var pid: int = Net.pending_peers.keys()[0]
	var disconnected := [false]
	Net.connection_lost.connect(func(_reason: String): disconnected[0] = true)
	Net.start_match()
	check(not Net.match_active, "Start vor Bestätigung verweigert")
	Net.approve_peer(pid, "falsch")
	check(Net.pending_peers[pid]["attempts"] == 2, "Falscher Code zählt als Fehlversuch")
	if mode == "reject":
		Net.approve_peer(pid, "falsch")
		Net.approve_peer(pid, "falsch")
		check(not Net.pending_peers.has(pid) and not Net.has_authorized_guest(), "Dritter Fehlversuch schließt Pairing ohne Freigabe")
		await get_tree().create_timer(0.4).timeout
		Net.reset()
		check(Net._listen_local(), "Host kann nach Reset einen neuen Raum öffnen")
		return
	Net.approve_peer(pid, Net.pending_peers[pid]["code"])
	Net.start_match()
	check(Net.match_active and Game.run["seed"] == Net.seed, "Host startet gemeinsamen Seed")
	if mode == "coop":
		Game.run["gold"] = 73
		app.show_combat({"type": "combat", "floor": 1})
		if not await wait_for(func(): return disconnected[0], "Coop-Gast nach Spielzug getrennt"):
			return
	else:
		if not await wait_for(func(): return Net.vs_opponent.get("floor", 0) == 3, "VS-Fortschritt empfangen"):
			return
		Game.run["floor_reached"] = 2
		Game.end_run("defeat")
		Net.report_finish()
		check(Net.vs_result.is_empty(), "VS wartet nach Niederlage auf Gegner")
		if not await wait_for(func(): return Net.vs_result == "lose", "VS wertet höhere Etage als Sieg des Gasts"):
			return
		await wait_for(func(): return disconnected[0], "VS-Gast getrennt")

func _guest(mode: String, address: String, transport: String) -> void:
	var tunnel := transport == "tunnel"
	var observed_wrong := [false]
	var connection_failed := [false]
	Net.connection_lost.connect(func(_reason: String): connection_failed[0] = true)
	Net.client_denied.connect(func(reason: String):
		connection_failed[0] = true
		print("Gast-Verbindungsdiagnose: " + reason.replace(address, "[Adresse]")))
	Net.client_wrong_code.connect(func(left: int): observed_wrong[0] = left == 2)
	if tunnel:
		# DNS und Routing des frisch registrierten öffentlichen Hostnamens können
		# kurz nach der Edge-Registrierung noch nicht überall bereit sein.
		for attempt in 3:
			connection_failed[0] = false
			if Net.join_match(address, mode):
				var deadline := Time.get_ticks_msec() + 12000
				while not Net.match_active and not connection_failed[0] and Time.get_ticks_msec() < deadline:
					await get_tree().process_frame
			if Net.match_active or not Net.my_pairing_code.is_empty():
				break
			Net.reset()
			await get_tree().create_timer(2.0).timeout
	elif not transport.is_empty():
		var certificate := X509Certificate.new()
		if not check(certificate.load(transport) == OK, "Test-Zertifikat geladen"):
			return
		if not check(Net._connect_client("wss://localhost:" + address, TLSOptions.client(certificate)),
			"Gast verbindet sich über TLS mit Zertifikatsprüfung"):
			return
	else:
		if not check(Net._connect_client("ws://127.0.0.1:" + address), "Gast verbindet sich"):
			return
	if mode == "reject":
		await wait_for(func(): return connection_failed[0] or Net.role != Net.ROLE_CLIENT,
			"Abgelehnter Gast wird getrennt")
		check(not Net.match_active and not Net.client_authorized and Net.coop_state.is_empty(),
			"Abgelehnter Gast erhält keinen Spielzustand")
		return
	if not await wait_for(func(): return Net.match_active, "Gast erhält Match-Start"):
		return
	check(NetUtils.is_valid_pairing_code(Net.my_pairing_code), "Gast empfängt vierstelligen Code")
	check(observed_wrong[0] and Net.client_authorized, "Fehlversuch und Freigabe empfangen")
	check(Net.mode == mode and Game.run["seed"] == Net.seed, "Gast verwendet Match-Modus und Seed")
	if mode == "coop":
		if not await wait_for(func(): return not Net.coop_state.is_empty(), "Initialer Kampfzustand empfangen"):
			return
		check(Game.run["gold"] == 73, "Host-Lauf synchronisiert")
		check(app.current.has_method("_on_net_coop_sync") and app.current.get("engine") == null, "Coop-Gast öffnet gespiegelten Kampf")
		var initial_energy: int = Net.coop_state["player"]["energy"]
		Net.coop_request_play_card(0, 0)
		if not await wait_for(func(): return Net.coop_state["player"]["energy"] < initial_energy, "Coop-Gast spielt Karte auf dem Host"):
			return
		var old_turn: int = Net.coop_state["turn"]
		Net.coop_request_end_turn()
		await wait_for(func(): return int(Net.coop_state.get("turn", 0)) > old_turn, "Coop-Gast beendet Zug auf dem Host")
	else:
		Game.run["floor_reached"] = 3
		Net.report_progress()
		if not await wait_for(func(): return Net.vs_opponent.get("result", "") == "defeat", "VS-Ergebnis des Hosts empfangen"):
			return
		Game.end_run("defeat")
		Net.report_finish()
		check(Net.vs_result == "win", "VS-Gast gewinnt auf höherer Etage")
	await get_tree().create_timer(0.3).timeout
