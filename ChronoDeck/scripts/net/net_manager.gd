extends Node
## Netzwerk-Autoload ("Net"): Cloudflare-Quick-Tunnel + Pairing + Match-Logik.
##
## Host:  Net.host_match("coop" | "vs")  → lokaler WebSocket-Server + cloudflared-
##        Quick-Tunnel. Der Host sieht den Raumcode (Mittelteil der
##        trycloudflare.com-URL), kopierbar.
## Join:  Net.join_match("meincode")     → normalisiert (toleriert https:// und
##        .trycloudflare.com), verbindet via wss://<code>.trycloudflare.com.
## Pairing: Der Host erzeugt beim Verbindungsaufbau einen 4-stelligen
##        Bestätigungscode, der dem Gast angezeigt wird. Der Host tippt denselben
##        Code ein → Freigabe. 3 Fehlversuche → der Gast fliegt raus.
##        Nicht freigegebene Gäste bekommen keinerlei Spielzustand.
##
## Modi:
##   "vs"   – beide spielen unabhängig denselben Seed; Fortschritt wird grob
##            synchronisiert (Etage/Ergebnis). Wer zuerst den Chrono-Wächter
##            besiegt, gewinnt; bei beidseitigem Verlieren zählt die Etage.
##   "coop" – geteilter Run. Host ist autoritativ (CombatEngine läuft beim Host),
##            vollständiger Kampfzustand + Events werden an den Gast gespiegelt.

const NET_PORT_RANGE := [8791, 8800]
const MAX_PENDING_PEERS := 3
const PAIRING_ATTEMPTS := 3
const PENDING_TIMEOUT := 120.0
const VS_HEARTBEAT := 3.0
const RUN_SYNC_INTERVAL := 2.0

const ROLE_NONE := 0
const ROLE_HOST := 1
const ROLE_CLIENT := 2

var role: int = ROLE_NONE  # ROLE_*    
var mode: String = "vs"
var match_active: bool = false
var port: int = -1
var room_code: String = ""
var room_url: String = ""
var seed: int = 0
var authorized_peers: Array[int] = []
var pending_peers: Dictionary = {}   # peer_id -> {"code": str, "attempts": int, "since": float}
var my_pairing_code: String = ""     # als Gast
var client_authorized: bool = false
var vs_opponent: Dictionary = {}     # letzter gemeldeter Stand des Gegners
var vs_result: String = ""           # "win" | "lose" | "draw" | ""
var coop_state: Dictionary = {}      # letzter Host-Kampfzustand (Gast)
var coop_intents: Array = []
var last_coop_events: Array = []
var peer_lost: bool = false

var _tunnel: CloudflaredTunnel = null
var _heartbeat := 0.0  # Auto-Heartbeat-Timer (VS)
var _run_sync_timer := 0.0
var _pending_actions: Array = []
var _time := 0.0

signal host_tunnel_ready(code: String, full_url: String)
signal host_tunnel_failed(reason: String)
signal pending_join(peer_id: int)
signal peer_authorized(peer_id: int)
signal peer_denied(peer_id: int, reason: String)
signal pairing_wrong_code(peer_id: int, attempts_left: int)
signal client_code_ready(code: String)
signal client_wrong_code(attempts_left: int)
signal client_authorized_event(match_seed: int, match_mode: String)
signal client_denied(reason: String)
signal connection_lost(reason: String)
signal remote_screen_change(screen: String, payload: Dictionary)
signal coop_combat_sync(state: Dictionary, events: Array, intents: Array)
signal coop_run_synced(run: Dictionary)
signal vs_progress_updated(snapshot: Dictionary)
signal vs_match_finished(result: String)
signal match_started(seed_value: int, match_mode: String)

# ---------------------------------------------------------------- RPCs Gast→Host
@rpc("any_peer", "call_remote", "reliable")
func rpc_client_hello() -> void:
	if role != ROLE_HOST:
		return
	var pid := multiplayer.get_remote_sender_id()
	if authorized_peers.has(pid):
		rpc_id(pid, "rpc_authorized", seed, mode)
		return
	if pending_peers.size() >= MAX_PENDING_PEERS:
		rpc_id(pid, "rpc_kicked", "Der Host hat keine freien Plätze (max. 3).")
		multiplayer.multiplayer_peer.disconnect_peer(pid)
		return
	var code := NetUtils.generate_pairing_code()
	pending_peers[pid] = {"code": code, "attempts": PAIRING_ATTEMPTS, "since": _time}
	rpc_id(pid, "rpc_assign_pairing_code", code)
	pending_join.emit(pid)

@rpc("any_peer", "call_remote", "reliable")
func rpc_vs_progress(snapshot: Dictionary) -> void:
	if role != ROLE_HOST or not _is_authorized_sender():
		return
	vs_opponent = snapshot.duplicate(true)
	vs_progress_updated.emit(vs_opponent)
	_send_my_snapshot()

@rpc("any_peer", "call_remote", "reliable")
func rpc_vs_finish(summary: Dictionary) -> void:
	# Symmetrisch: beide Seiten vergleichen lokal (deterministisch).
	if role == ROLE_HOST:
		if not _is_authorized_sender():
			return
	elif not multiplayer.get_remote_sender_id() == 1:
		return
	vs_opponent = summary.duplicate(true)
	vs_progress_updated.emit(vs_opponent)
	_maybe_finish_vs()

@rpc("any_peer", "call_remote", "reliable")
func rpc_coop_action(action: Dictionary) -> void:
	if role != ROLE_HOST or not _is_authorized_sender():
		return
	_pending_actions.append({"peer": multiplayer.get_remote_sender_id(), "action": action})

# ---------------------------------------------------------------- RPCs Host→Gast
@rpc("authority", "call_remote", "reliable")
func rpc_assign_pairing_code(code: String) -> void:
	if role != ROLE_CLIENT:
		return
	my_pairing_code = code
	client_code_ready.emit(code)

@rpc("authority", "call_remote", "reliable")
func rpc_wrong_code(attempts_left: int) -> void:
	if role != ROLE_CLIENT:
		return
	client_wrong_code.emit(attempts_left)

@rpc("authority", "call_remote", "reliable")
func rpc_kicked(reason: String) -> void:
	if role != ROLE_CLIENT:
		return
	client_denied.emit(reason)
	_close_peer()
	role = ROLE_NONE

@rpc("authority", "call_remote", "reliable")
func rpc_authorized(match_seed: int, match_mode: String) -> void:
	if role != ROLE_CLIENT:
		return
	seed = match_seed
	mode = match_mode
	client_authorized = true
	client_authorized_event.emit(match_seed, match_mode)

@rpc("authority", "call_remote", "reliable")
func rpc_start_match(match_seed: int, match_mode: String) -> void:
	if role != ROLE_CLIENT:
		return
	_begin_match_local(match_seed, match_mode)

@rpc("authority", "call_remote", "reliable")
func rpc_vs_snapshot(snapshot: Dictionary) -> void:
	if role != ROLE_CLIENT:
		return
	if multiplayer.get_remote_sender_id() != 1:
		return
	vs_opponent = snapshot.duplicate(true)
	vs_progress_updated.emit(vs_opponent)

@rpc("authority", "call_remote", "reliable")
func rpc_coop_combat_sync(state: Dictionary, events: Array, intents: Array) -> void:
	if role != ROLE_CLIENT:
		return
	coop_state = state.duplicate(true)
	last_coop_events = events.duplicate(true)
	coop_combat_sync.emit(coop_state, last_coop_events, intents.duplicate(true))

@rpc("authority", "call_remote", "reliable")
func rpc_coop_run_sync(run: Dictionary) -> void:
	if role != ROLE_CLIENT:
		return
	if run.is_empty():
		return
	Game.run = run.duplicate(true)
	Game.has_run = true
	coop_run_synced.emit(Game.run)

@rpc("authority", "call_remote", "reliable")
func rpc_screen_change(screen: String, payload: Dictionary) -> void:
	if role != ROLE_CLIENT:
		return
	remote_screen_change.emit(screen, payload.duplicate(true))

# ---------------------------------------------------------------- Host: Match erstellen
func host_match(m: String) -> void:
	reset()
	mode = m
	seed = _fresh_seed()
	var bound := false
	for p in range(8791, 8801):
		var peer := WebSocketMultiplayerPeer.new()
		if peer.create_server(p, "*") == OK:
			multiplayer.multiplayer_peer = peer
			multiplayer.peer_connected.connect(_on_peer_connected)
			multiplayer.peer_disconnected.connect(_on_peer_disconnected)
			port = p
			role = ROLE_HOST
			bound = true
			break
		if not bound:
			host_tunnel_failed.emit("Kein freier Port (%d–%d) auf diesem Rechner." % [NET_PORT_RANGE[0], NET_PORT_RANGE[1]])
			return
	_tunnel = CloudflaredTunnel.new()
	_tunnel.name = "CloudflaredTunnel"
	add_child(_tunnel)
	_tunnel.tunnel_ready.connect(_on_tunnel_ready)
	_tunnel.tunnel_failed.connect(func(reason: String) -> void: host_tunnel_failed.emit(reason))
	_tunnel.tunnel_log_line.connect(func(_line: String) -> void: pass)
	_tunnel.start(port)

func _on_tunnel_ready(code: String, full_url: String) -> void:
	room_code = code
	room_url = full_url
	host_tunnel_ready.emit(code, full_url)

# ---------------------------------------------------------------- Host: Pairing-Freigabe
func approve_peer(peer_id: int, entered_code: String) -> void:
	if role != ROLE_HOST or not pending_peers.has(peer_id):
		return
	var entry: Dictionary = pending_peers[peer_id]
	if str(entry["code"]) == entered_code.strip_edges():
		pending_peers.erase(peer_id)
		authorized_peers.append(peer_id)
		rpc_id(peer_id, "rpc_authorized", seed, mode)
		peer_authorized.emit(peer_id)
		return
	entry["attempts"] = int(entry["attempts"]) - 1
	if int(entry["attempts"]) <= 0:
		pending_peers.erase(peer_id)
		rpc_id(peer_id, "rpc_kicked", "Zu viele falsche Codes.")
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		peer_denied.emit(peer_id, "Zu viele Fehlversuche")
	else:
		pending_peers[peer_id] = entry
		rpc_id(peer_id, "rpc_wrong_code", int(entry["attempts"]))
		pairing_wrong_code.emit(peer_id, int(entry["attempts"]))

func deny_peer(peer_id: int) -> void:
	if role != ROLE_HOST:
		return
	pending_peers.erase(peer_id)
	rpc_id(peer_id, "rpc_kicked", "Der Host hat die Anfrage abgelehnt.")
	multiplayer.multiplayer_peer.disconnect_peer(peer_id)
	peer_denied.emit(peer_id, "Abgelehnt")

# ---------------------------------------------------------------- Gast: Verbinden
func join_match(raw_code: String, m: String) -> bool:
	reset()
	mode = m
	var code := NetUtils.normalize_room_code(raw_code)
	if code.is_empty():
		client_denied.emit("Ungültiger Raumcode.\nErlaubt: „myapp123“, „myapp123.trycloudflare.com“ oder die komplette URL.")
		multiplayer.multiplayer_peer = null
		return false
	room_code = code
	var peer := WebSocketMultiplayerPeer.new()
	var err := peer.create_client(NetUtils.ws_url_for_code(code))
	if err != OK:
		client_denied.emit("Verbindung fehlgeschlagen (Fehler %d)." % err)
		return false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.connected_to_server.connect(_on_connected_to_server, CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(func() -> void:
		client_denied.emit("Verbindung zu https://%s.trycloudflare.com fehlgeschlagen.\nIst der Code richtig und der Host online?" % code))
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	role = ROLE_CLIENT
	return true

func _on_connected_to_server() -> void:
	rpc_id(1, "rpc_client_hello")

# ---------------------------------------------------------------- Match starten
func start_match() -> void:
	if role != ROLE_HOST or not has_authorized_guest():
		return
	seed = _fresh_seed()
	rpc("rpc_start_match", seed, mode)
	_begin_match_local(seed, mode)

func has_authorized_guest() -> bool:
	return not authorized_peers.is_empty()

func _begin_match_local(match_seed: int, match_mode: String) -> void:
	seed = match_seed
	mode = match_mode
	match_active = true
	vs_result = ""
	vs_opponent = {}
	coop_state = {}
	Game.start_new_run(match_seed, false)
	peer_lost = false
	match_started.emit(match_seed, match_mode)

# ---------------------------------------------------------------- VS-Modus
func report_progress() -> void:
	if role == ROLE_NONE or not match_active or mode != "vs":
		return
	if Game.run.is_empty():
		return
	_send_snapshot(_my_summary("running"))

func report_finish() -> void:
	if role == ROLE_NONE or not match_active or mode != "vs":
		return
	var result := str(Game.last_run_result)
	if result.is_empty():
		result = "defeat"
	_send_finish(_my_summary(result))
	_maybe_finish_vs()

func _my_summary(result: String) -> Dictionary:
	return {
		"floor": int(Game.run.get("floor_reached", 0)) if not Game.run.is_empty() else 0,
		"gold": int(Game.run.get("gold", 0)) if not Game.run.is_empty() else 0,
		"hp": int(Game.run.get("hp", 0)) if not Game.run.is_empty() else 0,
		"shards": int(Game.run.get("shards_earned", 0)) if not Game.run.is_empty() else 0,
		"result": result,
	}

func _send_snapshot(snap: Dictionary) -> void:
	if role == ROLE_HOST:
		rpc("rpc_vs_snapshot", snap)
	else:
		rpc_id(1, "rpc_vs_progress", snap)

func _send_finish(summary: Dictionary) -> void:
	if role == ROLE_HOST:
		for pid in authorized_peers:
			rpc_id(pid, "rpc_vs_finish", summary)
	else:
		rpc_id(1, "rpc_vs_finish", summary)

func _maybe_finish_vs() -> void:
	var my_result := str(Game.last_run_result)
	if my_result.is_empty():
		# Eigener Run läuft noch: Gewinner-Meldung sofort werten (das Duell ist gelaufen).
		if str(vs_opponent.get("result", "")) == "victory":
			_set_vs_result("lose")
		return
	if not vs_opponent.is_empty():
		_set_vs_result(_compute_vs_outcome(vs_opponent))
	elif my_result == "victory":
		# Gegner hat noch nicht gemeldet, aber der Sieg steht fest: Duell gewonnen.
		_set_vs_result("win")

func _compute_vs_outcome(opponent_summary: Dictionary) -> String:
	var my_result := str(Game.last_run_result)
	var opp_result := str(opponent_summary.get("result", "defeat"))
	var my_floor := int(Game.run.get("floor_reached", 0)) if not Game.run.is_empty() else 0
	var opp_floor := int(opponent_summary.get("floor", 0))
	if my_result == "victory" and opp_result != "victory":
		return "win"
	if opp_result == "victory" and my_result != "victory":
		return "lose"
	if my_result == "victory" and opp_result == "victory":
		return "draw"
	if my_floor > opp_floor:
		return "win"
	if my_floor < opp_floor:
		return "lose"
	return "draw"

func _set_vs_result(outcome: String) -> void:
	if not vs_result.is_empty() or outcome.is_empty():
		return
	vs_result = outcome
	vs_match_finished.emit(outcome)

func vs_result_label() -> String:
	match vs_result:
		"win": return "DU GEWINNST DAS DUELL!"
		"lose": return "DEIN GEGNER GEWINNT DAS DUELL"
		"draw": return "UNENTSCHIEDEN"
	return ""

# ---------------------------------------------------------------- Coop-Modus
func coop_remote() -> bool:
	return match_active and mode == "coop"

func coop_is_client() -> bool:
	return coop_remote() and role == ROLE_CLIENT

func coop_is_host() -> bool:
	return coop_remote() and role == ROLE_HOST

func coop_request(action: Dictionary) -> void:
	if role != ROLE_CLIENT or not match_active:
		return
	rpc_id(1, "rpc_coop_action", action)

func coop_request_play_card(hand_index: int, target_index: int) -> void:
	coop_request({"action": "play_card", "index": hand_index, "target": target_index})

func coop_request_end_turn() -> void:
	coop_request({"action": "end_turn"})

func coop_request_rewind() -> void:
	coop_request({"action": "rewind"})

func coop_publish_combat(engine: CombatEngine, events: Array) -> void:
	if not coop_is_host():
		return
	var state := engine.get_state()
	var intents: Array = []
	for i in state["enemies"].size():
		intents.append(engine.get_enemy_intent(i))
	for pid in authorized_peers:
		rpc_id(pid, "rpc_coop_combat_sync", state, events, intents)

func coop_take_pending_actions() -> Array:
	var out := _pending_actions.duplicate(true)
	_pending_actions.clear()
	return out

func coop_publish_run() -> void:
	if not coop_is_host() or Game.run.is_empty():
		return
	var payload: Dictionary = Game.run.duplicate(true)
	for pid in authorized_peers:
		rpc_id(pid, "rpc_coop_run_sync", payload)

func coop_publish_screen(screen: String, payload: Dictionary) -> void:
	if not coop_is_host():
		return
	for pid in authorized_peers:
		rpc_id(pid, "rpc_screen_change", screen, payload)

# ---------------------------------------------------------------- Intern
func _process(delta: float) -> void:
	_time += delta
	if match_active and mode == "vs":
		_heartbeat += delta
		if _heartbeat >= VS_HEARTBEAT:
			_heartbeat = 0.0
			report_progress()
	# Abgelaufene Beitrittsanfragen verwerfen
	if role == ROLE_HOST:
		for pid in pending_peers.keys():
			var since := float(pending_peers[pid].get("since", _time))
			if _time - since > PENDING_TIMEOUT:
				pending_peers.erase(pid)
				rpc_id(pid, "rpc_kicked", "Zeitüberschreitung beim Bestätigen.")
				multiplayer.multiplayer_peer.disconnect_peer(pid)
	if match_active and coop_is_host():
		_run_sync_timer += delta
		if _run_sync_timer >= RUN_SYNC_INTERVAL:
			_run_sync_timer = 0.0
			coop_publish_run()

func _on_peer_connected(_pid: int) -> void:
	pass  # Pairing läuft erst nach rpc_client_hello

func _on_peer_disconnected(pid: int) -> void:
	if match_active:
		peer_lost = true
	if role == ROLE_HOST:
		var was_authorized := authorized_peers.has(pid)
		authorized_peers.erase(pid)
		pending_peers.erase(pid)
		if was_authorized:
			connection_lost.emit("Der Gast hat die Verbindung getrennt.")
	elif role == ROLE_CLIENT:
		connection_lost.emit("Der Host hat die Verbindung getrennt.")

func _on_server_disconnected() -> void:
	if role == ROLE_CLIENT:
		if match_active:
			peer_lost = true
		connection_lost.emit("Der Host ist verschwunden.")

func _is_authorized_sender() -> bool:
	return authorized_peers.has(multiplayer.get_remote_sender_id())

func _fresh_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0) & 0x7fffffff

func reset() -> void:
	match_active = false
	authorized_peers = []
	pending_peers = {}
	vs_opponent = {}
	vs_result = ""
	coop_state = {}
	coop_intents = []
	last_coop_events = []
	_pending_actions = []
	seed = 0
	client_authorized = false
	my_pairing_code = ""
	peer_lost = false
	_close_peer()
	if _tunnel != null:
		_tunnel.stop()
		_tunnel.queue_free()
		_tunnel = null
	role = ROLE_NONE
	port = -1
	room_code = ""
	room_url = ""
	mode = "vs"

func _close_peer() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		reset()
