extends Control
## Multiplayer-Lobby: „Hosten“ (Cloudflare-Quick-Tunnel + Raumcode) bzw.
## „Connecten“ (nur Raumcode eingeben), mit 4-stelliger Bestätigungs-
## Freigabe durch den Host. Modi: VS (Duell) und Coop (geteilter Run).

enum View { MAIN, HOST_SETUP, HOST_WAIT, CLIENT_INPUT, CLIENT_WAIT }

var _view: View = View.MAIN
var _mode: String = "vs"             # Host-Auswahl
var _root_container: Control = null
var _status_label: Label = null
var _code_big: Label = null
var _url_small: Label = null
var _confirm_panel: Control = null
var _confirm_attempts: Label = null
var _code_input: LineEdit = null
var _connect_btn: Button = null
var _start_btn: Button = null
var _pending_peer_id: int = -1
var _authorized_peer_id: int = -1
var _tunnel_code: String = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_show_view(View.MAIN)
	# Net-Signale verdrahten
	Net.host_tunnel_ready.connect(_on_host_ready)
	Net.host_tunnel_failed.connect(_on_host_failed)
	Net.pending_join.connect(_on_pending_join)
	Net.pairing_wrong_code.connect(_on_pairing_wrong_code)
	Net.peer_authorized.connect(_on_peer_authorized)
	Net.peer_denied.connect(_on_peer_denied)
	Net.client_code_ready.connect(_on_client_code_ready)
	Net.client_authorized_event.connect(_on_client_authorized)
	Net.client_wrong_code.connect(_on_client_wrong_code)
	Net.client_denied.connect(_on_client_denied)

func _build_background() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_menu.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

func _clear_root() -> void:
	if _root_container:
		_root_container.queue_free()
		_root_container = null

func _new_root() -> Control:
	_clear_root()
	_status_label = null
	_code_big = null
	_url_small = null
	_confirm_panel = null
	_confirm_attempts = null
	_code_input = null
	_connect_btn = null
	_start_btn = null
	_client_code_label = null
	_client_status = null
	_root_container = Control.new()
	_root_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_root_container)
	return _root_container

func _title(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := UI.make_centered_label(text, size, color)
	l.position = Vector2(0, 48)
	l.size = Vector2(1280, 120)
	parent.add_child(l)
	return l

func _subtitle(parent: Control, text: String, y: float = 158.0) -> Label:
	var l := UI.make_centered_label(text, 15, UI.DIM)
	l.position = Vector2(240, y)
	l.size = Vector2(800, 28)
	parent.add_child(l)
	return l

func _back_button(parent: Control) -> void:
	var back := UI.make_button("ZURÜCK", UI.DIM, 16, Vector2(180, 48))
	back.position = Vector2(40, 650)
	back.pressed.connect(func():
		Audio.play_sfx("click")
		Net.reset()
		_root().show_menu())
	parent.add_child(back)

func _exit_tree() -> void:
	for pair in [
		["host_tunnel_ready", _on_host_ready],
		["host_tunnel_failed", _on_host_failed],
		["pending_join", _on_pending_join],
		["pairing_wrong_code", _on_pairing_wrong_code],
		["peer_authorized", _on_peer_authorized],
		["peer_denied", _on_peer_denied],
		["client_code_ready", _on_client_code_ready],
		["client_authorized_event", _on_client_authorized],
		["client_wrong_code", _on_client_wrong_code],
		["client_denied", _on_client_denied],
	]:
		var sig := str(pair[0])
		var cb: Callable = pair[1]
		if Net.is_connected(sig, cb):
			Net.disconnect(sig, cb)

func _root() -> Control:
	return get_parent() as Control

# ================================================================ VIEW: MAIN
func _show_view(view: View) -> void:
	_view = view
	match view:
		View.MAIN: _build_main()
		View.HOST_SETUP: _build_host_setup()
		View.HOST_WAIT: _build_host_wait()
		View.CLIENT_INPUT: _build_client_input()
		View.CLIENT_WAIT: _build_client_wait()

func _build_main() -> void:
	var root := _new_root()
	_title(root, "MULTIPLAYER", 72, UI.TEAL)
	_subtitle(root, "Spiele ChronoDeck gemeinsam oder im Duell — ohne Ports freizugeben, ohne lange URLs abzutippen.")
	# Zwei Kacheln
	_make_tile(root, Vector2(170, 300),
		"HOCHLADEN & HOSTEN", "Du bist der Host: Du startest Spiel und Tunnel.\nDein Gast sieht nur den Raumcode.",
		UI.CYAN, "_host")
	_make_tile(root, Vector2(690, 300),
		"BEITRETEN (CONNECTEN)", "Dein Freund hostet bereits?\nTippe einfach seinen Raumcode ein.",
		UI.GOLD, "_join")
	var note := UI.make_centered_label("Verbindung über Cloudflare Quick Tunnels · 4-stelliger Bestätigungscode beim Beitritt", 12, UI.DIM)
	note.position = Vector2(240, 570)
	note.size = Vector2(800, 24)
	root.add_child(note)
	_back_button(root)

func _make_tile(parent: Control, pos: Vector2, title: String, desc: String, accent: Color, action: String) -> void:
	var panel := Panel.new()
	panel.position = pos
	panel.size = Vector2(420, 240)
	panel.add_theme_stylebox_override("panel", UI.panel_style(Color(0.06, 0.06, 0.14, 0.92), accent, 2, 18, 0.8))
	parent.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_right = -24
	vbox.offset_top = 22
	vbox.offset_bottom = -22
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var t := UI.make_centered_label(title, 20, accent)
	vbox.add_child(t)
	var d := UI.make_centered_label(desc, 13, UI.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(d)
	var btn := UI.make_button("WÄHLEN", accent, 16, Vector2(0, 52))
	btn.pressed.connect(func():
		Audio.play_sfx("click")
		if action == "_host":
			_mode = "vs"
			_show_view(View.HOST_SETUP)
		else:
			_show_view(View.CLIENT_INPUT))
	vbox.add_child(btn)

# ================================================================ VIEW: HOST SETUP (Modus wählen)
func _build_host_setup() -> void:
	var root := _new_root()
	_title(root, "HOSTEN", 64, UI.CYAN)
	_subtitle(root, "Welcher Modus soll es sein?")
	_mode_tile(root, Vector2(170, 260), "DUELL (VS)",
		"Beide spielen denselben Seed gegeneinander.\nWer zuerst den Chrono-Wächter besiegt,\ngewinnt das Duell.", UI.CRIMSON, "vs")
	_mode_tile(root, Vector2(690, 260), "COOP (TEAMRUN)",
		"Geteilter Run in geteiltem Kampf:\nIhr entscheidet gemeinsam über jeden Zug.\nDer Host führt das Spiel.", UI.GREEN, "coop")
	_back_button(root)
	var to_main := UI.make_button("ZURÜCK ZUR AUSWAHL", UI.DIM, 15, Vector2(280, 46))
	to_main.position = Vector2(950, 655)
	to_main.pressed.connect(func(): _show_view(View.MAIN))
	root.add_child(to_main)

func _mode_tile(parent: Control, pos: Vector2, title: String, desc: String, accent: Color, mode_id: String) -> void:
	var panel := Panel.new()
	panel.position = pos
	panel.size = Vector2(420, 260)
	var selected := _mode == mode_id
	panel.add_theme_stylebox_override("panel", UI.panel_style(Color(0.06, 0.06, 0.14, 0.92), accent if selected else Color(0.3, 0.3, 0.4), 3, 18, 1.0))
	parent.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_right = -24
	vbox.offset_top = 22
	vbox.offset_bottom = -22
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var t := UI.make_centered_label(title, 24, accent)
	vbox.add_child(t)
	var d := UI.make_centered_label(desc, 14, UI.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(d)
	var btn := UI.make_button("TUNNEL STARTEN", accent, 17, Vector2(0, 56))
	btn.pressed.connect(func():
		Audio.play_sfx("click")
		_mode = mode_id
		_start_tunnel())
	vbox.add_child(btn)

func _start_tunnel() -> void:
	_show_view(View.HOST_WAIT)
	_set_status("Öffne Cloudflare-Tunnel …")
	Net.host_match(_mode)

# ================================================================ VIEW: HOST WAIT (Raumcode + Pairing)
func _build_host_wait() -> void:
	var root := _new_root()
	_title(root, "DEIN RAUMCODE", 54, UI.CYAN)
	_subtitle(root, "Dein Gast gibt diesen Code im Menü unter „Beitreten (Connecten)“ ein.", 150.0)
	# Raumcode – groß & kopierbar
	var code_panel := Panel.new()
	code_panel.position = Vector2(340, 210)
	code_panel.size = Vector2(600, 170)
	code_panel.add_theme_stylebox_override("panel", UI.panel_style(Color(0.04, 0.09, 0.11, 0.95), UI.CYAN, 3, 24, 1.0))
	root.add_child(code_panel)
	_code_big = UI.make_centered_label("···", 88, UI.CYAN)
	_code_big.position = Vector2(0, 18)
	_code_big.size = Vector2(600, 120)
	code_panel.add_child(_code_big)
	var copy_btn := UI.make_button("KOPIEREN", UI.TEAL, 16, Vector2(220, 46))
	copy_btn.position = Vector2(530, 395)
	copy_btn.pressed.connect(func():
		if not _tunnel_code.is_empty():
			DisplayServer.clipboard_set(_tunnel_code)
			Audio.play_sfx("click")
			copy_btn.text = "KOPIERT ✓"
			var t := get_tree().create_timer(1.5)
			t.timeout.connect(func(): copy_btn.text = "KOPIEREN"))
	root.add_child(copy_btn)
	_url_small = UI.make_centered_label("", 12, UI.DIM)
	_url_small.position = Vector2(240, 448)
	_url_small.size = Vector2(800, 22)
	root.add_child(_url_small)
	_status_label = UI.make_centered_label("", 16, UI.GOLD)
	_status_label.position = Vector2(240, 482)
	_status_label.size = Vector2(800, 30)
	root.add_child(_status_label)
	# Beitrittsanfrage-Panel (zunächst unsichtbar)
	_confirm_panel = _build_confirm_panel()
	_confirm_panel.visible = false
	root.add_child(_confirm_panel)
	# Match starten (nach Freigabe sichtbar)
	_start_btn = UI.make_button("RUN STARTEN", UI.GREEN, 20, Vector2(300, 64))
	_start_btn.position = Vector2(490, 585)
	_start_btn.visible = false
	_start_btn.pressed.connect(func():
		Audio.play_sfx("click")
		Net.start_match())
	root.add_child(_start_btn)
	_back_button(root)

func _build_confirm_panel() -> Control:
	var panel := Panel.new()
	panel.position = Vector2(330, 210)
	panel.size = Vector2(620, 190)
	panel.z_index = 20
	panel.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, UI.GOLD, 3, 22, 1.0))
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_right = -24
	vbox.offset_top = 16
	vbox.offset_bottom = -16
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var title := UI.make_centered_label("BEITRITTSANFRAGE", 22, UI.GOLD)
	vbox.add_child(title)
	var hint := UI.make_centered_label("Dein Gast sieht auf seinem Bildschirm einen\n4-stelligen Code. Tippe ihn hier ein:", 13, UI.TEXT)
	vbox.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	var input := LineEdit.new()
	input.placeholder_text = "0000"
	input.max_length = 4
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.custom_minimum_size = Vector2(150, 54)
	input.add_theme_font_size_override("font_size", 30)
	input.text_submitted.connect(func(_t: String): _on_confirm_code())
	row.add_child(input)
	_code_input = input
	var ok := UI.make_button("BESTÄTIGEN", UI.GREEN, 16, Vector2(170, 54))
	ok.pressed.connect(_on_confirm_code)
	row.add_child(ok)
	var deny := UI.make_button("ABLEHNEN", UI.CRIMSON, 16, Vector2(140, 54))
	deny.pressed.connect(func():
		Audio.play_sfx("click")
		if _pending_peer_id >= 0:
			Net.deny_peer(_pending_peer_id)
		_confirm_panel.visible = false
		_set_status("Beitritt abgelehnt. Warte auf neue Anfragen …"))
	row.add_child(deny)
	_confirm_attempts = UI.make_centered_label("3 Versuche verbleibend", 12, UI.DIM)
	vbox.add_child(_confirm_attempts)
	return panel

func _set_status(text: String) -> void:
	if is_instance_valid(_status_label):
		_status_label.text = text

func _on_host_ready(code: String, full_url: String) -> void:
	_tunnel_code = code
	if _code_big:
		_code_big.text = code
	if _url_small:
		_url_small.text = full_url
	_set_status("Tunnel bereit · Warte auf Gast …")

func _on_host_failed(reason: String) -> void:
	_tunnel_code = ""
	if is_instance_valid(_code_big):
		_code_big.text = "—"
	if is_instance_valid(_url_small):
		_url_small.text = ""
	if is_instance_valid(_confirm_panel):
		_confirm_panel.hide()
	if is_instance_valid(_start_btn):
		_start_btn.hide()
	_set_status(reason)

func _on_pending_join(peer_id: int) -> void:
	_pending_peer_id = peer_id
	if _confirm_attempts:
		_confirm_attempts.text = "%d Versuche verbleibend" % Net.PAIRING_ATTEMPTS
	if _code_input:
		_code_input.text = ""
	if _confirm_panel:
		_confirm_panel.visible = true
	_set_status("Jemand versucht beizutreten!")
	Audio.play_sfx("click")

func _on_pairing_wrong_code(_peer_id: int, attempts_left: int) -> void:
	if _confirm_attempts:
		_confirm_attempts.text = "%d Versuch(e) verbleibend" % attempts_left
	UI.toast(self, "Falscher Code!", UI.CRIMSON)

func _on_confirm_code() -> void:
	if _pending_peer_id < 0 or _code_input == null:
		return
	Audio.play_sfx("click")
	Net.approve_peer(_pending_peer_id, _code_input.text)

func _on_peer_authorized(peer_id: int) -> void:
	_authorized_peer_id = peer_id
	if _confirm_panel:
		_confirm_panel.visible = false
	_set_status("Gast bestätigt ✓ — starte den Run, wenn ihr bereit seid.")
	if _start_btn:
		_start_btn.visible = true
	Audio.play_sfx("victory")

func _on_peer_denied(peer_id: int, reason: String) -> void:
	if peer_id != _pending_peer_id:
		return
	_pending_peer_id = -1
	if not Net.pending_peers.is_empty() and not Net.has_authorized_guest():
		_on_pending_join(Net.pending_peers.keys()[0])
		return
	if _confirm_panel:
		_confirm_panel.visible = false
	_set_status("Beitritt beendet: %s. Warte auf neue Anfragen …" % reason)

# ================================================================ VIEW: CLIENT INPUT
func _build_client_input() -> void:
	var root := _new_root()
	_title(root, "BEITRETEN", 64, UI.GOLD)
	_subtitle(root, "Gib den Raumcode deines Hosts ein. https:// und .trycloudflare.com kannst du mit-kopieren — das Spiel entfernt sie automatisch.")
	var panel := Panel.new()
	panel.position = Vector2(290, 280)
	panel.size = Vector2(700, 230)
	panel.add_theme_stylebox_override("panel", UI.panel_style(Color(0.06, 0.06, 0.14, 0.92), UI.GOLD, 2, 22, 0.9))
	root.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 28
	vbox.offset_right = -28
	vbox.offset_top = 22
	vbox.offset_bottom = -22
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	var label := UI.make_centered_label("RAUMCODE", 15, UI.DIM)
	vbox.add_child(label)
	var input := LineEdit.new()
	input.placeholder_text = "z. B. myapp123"
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.custom_minimum_size = Vector2(0, 64)
	input.add_theme_font_size_override("font_size", 34)
	input.text_submitted.connect(func(_t: String): _on_connect_pressed())
	vbox.add_child(input)
	_code_input = input
	_connect_btn = UI.make_button("VERBINDEN", UI.GOLD, 20, Vector2(0, 56))
	_connect_btn.pressed.connect(_on_connect_pressed)
	vbox.add_child(_connect_btn)
	_back_button(root)

func _on_connect_pressed() -> void:
	if _code_input == null:
		return
	Audio.play_sfx("click")
	var raw := _code_input.text
	var code := NetUtils.normalize_room_code(raw)
	if code.is_empty():
		UI.toast(self, "Das ist kein gültiger Raumcode.", UI.CRIMSON)
		return
	_show_view(View.CLIENT_WAIT)
	if is_instance_valid(_client_status):
		_client_status.text = "Verbinde mit https://%s.trycloudflare.com …" % code
	Net.join_match(raw, "vs")   # Modus bestimmt der Host (autoritativer Parameter beim Match-Start)

# ================================================================ VIEW: CLIENT WAIT
var _client_code_label: Label = null
var _client_status: Label = null

func _build_client_wait() -> void:
	var root := _new_root()
	_title(root, "WARTE AUF BESTÄTIGUNG", 46, UI.GOLD)
	_subtitle(root, "Der Host muss deinen Code bestätigen, bevor das Match beginnt.", 152.0)
	var panel := Panel.new()
	panel.position = Vector2(390, 230)
	panel.size = Vector2(500, 220)
	panel.add_theme_stylebox_override("panel", UI.panel_style(Color(0.09, 0.08, 0.05, 0.95), UI.GOLD, 3, 24, 1.0))
	root.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 20
	vbox.offset_right = -20
	vbox.offset_top = 20
	vbox.offset_bottom = -20
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var label := UI.make_centered_label("DEIN CODE FÜR DEN HOST", 14, UI.DIM)
	vbox.add_child(label)
	_client_code_label = UI.make_centered_label("····", 96, UI.GOLD)
	vbox.add_child(_client_code_label)
	var hint := UI.make_centered_label("Sag dem Host diese 4 Ziffern!", 14, UI.TEXT)
	vbox.add_child(hint)
	_client_status = UI.make_centered_label("Warte auf Bestätigung vom Host …", 15, UI.GOLD)
	_client_status.position = Vector2(240, 480)
	_client_status.size = Vector2(800, 30)
	root.add_child(_client_status)
	_back_button(root)

func _on_client_code_ready(code: String) -> void:
	if _client_code_label:
		_client_code_label.text = code
	if _client_status:
		_client_status.text = "Warte auf Bestätigung vom Host …"
	Audio.play_sfx("upgrade")

func _on_client_authorized(_match_seed: int, _match_mode: String) -> void:
	if _client_status:
		_client_status.text = "Bestätigt! Der Host startet das Match …"
	Audio.play_sfx("victory")

func _on_client_wrong_code(attempts_left: int) -> void:
	if _client_status:
		_client_status.text = "Der Host hat einen falschen Code eingetippt — noch %d Versuch(e)." % attempts_left
	Audio.play_sfx("error")

func _on_client_denied(reason: String) -> void:
	if _client_status:
		_client_status.text = reason
	Audio.play_sfx("defeat")
