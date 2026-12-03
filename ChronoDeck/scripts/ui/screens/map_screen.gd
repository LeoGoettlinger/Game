extends Control
## Akt-Karte: verzweigter Pfad über 12 Etagen, animierte verfügbare Knoten.

const NODE_ICON := {"combat": "sword", "elite": "skull", "boss": "crown", "rest": "rest", "shop": "shop", "event": "event"}
const NODE_COLOR := {"combat": Color(0.75, 0.78, 0.95), "elite": Color(1.0, 0.33, 0.44), "boss": Color(1.0, 0.78, 0.35), "rest": Color(0.43, 0.91, 0.63), "shop": Color(1.0, 0.78, 0.35), "event": Color(0.65, 0.55, 0.98)}

var _map: Dictionary = {}
var _opponent_label: Label = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_map = Game.run["map"]
	_build()

func _map_pos(n: Dictionary) -> Vector2:
	var map_rect := Rect2(120, 128, 1040, 460)
	return Vector2(map_rect.position.x + float(n["x"]) * map_rect.size.x, map_rect.position.y + float(n["y"]) * map_rect.size.y)

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_map.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.10, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_build_top_bar()
	_build_edges()
	_build_nodes()
	_build_bottom_bar()

func _build_top_bar() -> void:
	var bar := Panel.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 100
	bar.add_theme_stylebox_override("panel", UI.panel_style(Color(0.06, 0.05, 0.14, 0.88), UI.TEAL, 0, 0, 0.0))
	add_child(bar)
	var title := UI.make_label("AKT I", 26, UI.TEAL)
	title.position = Vector2(36, 8)
	title.size = Vector2(220, 40)
	bar.add_child(title)
	var sub := UI.make_label("Die schlafende Zeit", 13, UI.DIM)
	sub.position = Vector2(36, 44)
	sub.size = Vector2(320, 22)
	bar.add_child(sub)
	# Boss-Fortschritts-Anzeige rechts
	var boss_icon := UI.make_icon("crown", 34, UI.GOLD)
	boss_icon.position = Vector2(560, 10)
	bar.add_child(boss_icon)
	var floor_hint := UI.make_label("Etage %d / 12" % int(Game.run["floor_reached"]), 16, UI.DIM)
	floor_hint.position = Vector2(604, 14)
	floor_hint.size = Vector2(110, 28)
	floor_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(floor_hint)
	# Spieler-Status
	var hp_bar := UI.make_hp_bar(210)
	UI.apply_hp_color(hp_bar)
	hp_bar.max_value = Game.run["max_hp"]
	hp_bar.value = Game.run["hp"]
	hp_bar.position = Vector2(700, 10)
	bar.add_child(hp_bar)
	var hp_text := UI.make_centered_label("%d / %d LP" % [int(Game.run["hp"]), int(Game.run["max_hp"])], 12, UI.TEXT)
	hp_text.position = Vector2(700, 36)
	hp_text.size = Vector2(210, 20)
	bar.add_child(hp_text)
	var gold_icon := UI.make_icon("gold", 26, UI.GOLD)
	gold_icon.position = Vector2(940, 12)
	bar.add_child(gold_icon)
	var gold_text := UI.make_label(str(Game.run["gold"]), 17, UI.GOLD)
	gold_text.position = Vector2(972, 13)
	gold_text.size = Vector2(70, 28)
	gold_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(gold_text)
	var frag_icon := UI.make_icon("fragment", 26, UI.CYAN)
	frag_icon.position = Vector2(1046, 12)
	bar.add_child(frag_icon)
	var frag_text := UI.make_label(str(Game.run["fragments"]), 17, UI.CYAN)
	frag_text.position = Vector2(1078, 13)
	frag_text.size = Vector2(56, 28)
	frag_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(frag_text)
	# Relics-Leiste
	var relic_x := 700
	for r in Game.run["relics"]:
		var def: Dictionary = DataStore.relics().get(r, {})
		var icon := UI.make_icon(str(def.get("icon", "gem")), 22, UI.GOLD)
		icon.position = Vector2(relic_x, 64)
		icon.tooltip_text = "%s — %s" % [def.get("name", r), def.get("desc", "")]
		bar.add_child(icon)
		relic_x += 30

func _build_edges() -> void:
	var completed: Array = Game.run["completed"]
	var available: Array = Game.available_nodes()
	var lines := MapLines.new()
	lines.setup(_map, completed, available, _map_pos)
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lines)

func _build_nodes() -> void:
	var completed: Array = Game.run["completed"]
	var available: Array = Game.available_nodes()
	for n in _map["nodes"]:
		var id := int(n["id"])
		var pos := _map_pos(n)
		var is_done: bool = id in completed
		var is_available: bool = id in available
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(58, 58)
		btn.size = Vector2(58, 58)
		btn.pivot_offset = Vector2(29, 29)
		btn.position = pos - Vector2(29, 29)
		btn.icon = load("res://assets/textures/icon_%s.png" % NODE_ICON[n["type"]])
		btn.expand_icon = true
		btn.focus_mode = Control.FOCUS_NONE
		var accent: Color = NODE_COLOR[n["type"]]
		if is_done:
			btn.modulate = Color(0.45, 0.5, 0.55, 0.8)
			btn.disabled = true
		elif is_available:
			btn.modulate = accent
			var tw := create_tween().set_loops()
			tw.tween_property(btn, "scale", Vector2(1.18, 1.18), 0.55).set_trans(Tween.TRANS_SINE)
			tw.tween_property(btn, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)
			btn.pressed.connect(_on_node_pressed.bind(id))
		else:
			btn.modulate = Color(0.30, 0.30, 0.40, 0.55)
			btn.disabled = true
		btn.add_theme_stylebox_override("normal", UI.panel_style(Color(0.08, 0.07, 0.18, 0.9), accent, 3, 29, 0.9))
		btn.add_theme_stylebox_override("hover", UI.panel_style(Color(accent.r * 0.3, accent.g * 0.3, accent.b * 0.35, 0.98), accent, 4, 29, 1.0))
		btn.add_theme_stylebox_override("pressed", UI.panel_style(Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.25, 0.98), accent, 4, 29, 1.0))
		btn.add_theme_stylebox_override("disabled", UI.panel_style(Color(0.08, 0.07, 0.18, 0.7), Color(0.25, 0.25, 0.35), 2, 29, 0.6))
		btn.tooltip_text = _node_tooltip(n)
		add_child(btn)

func _node_tooltip(n: Dictionary) -> String:
	match n["type"]:
		"combat": return "Kampf"
		"elite": return "Elite-Kampf — Relikt-Belohnung!"
		"boss": return "DER CHRONO-WÄCHTER — Der letzte Kampf"
		"rest": return "Raststätte — Heilung oder Aufwertung"
		"shop": return "Händler"
		"event": return "??? — Ein unbekanntes Ereignis"
	return "?"

func _build_bottom_bar() -> void:
	if Net.role != Net.ROLE_NONE and Net.mode == "vs":
		_opponent_label = UI.make_centered_label(_opponent_text(), 13, UI.GOLD)
		_opponent_label.position = Vector2(640, 610)
		_opponent_label.size = Vector2(420, 24)
		add_child(_opponent_label)
		Net.vs_progress_updated.connect(_on_vs_progress)
	elif Net.coop_remote():
		var coop_hint := UI.make_centered_label(
			"COOP — Der Host wählt den Weg. Du spielst bei jedem Klick mit!" if Net.role == Net.ROLE_CLIENT else "COOP — Du bist der Host und wählst den Weg.",
			12, UI.TEAL)
		coop_hint.position = Vector2(430, 614)
		coop_hint.size = Vector2(640, 24)
		add_child(coop_hint)
	var deck_btn := UI.make_button("DECK  (%d)" % Game.run["deck"].size(), UI.VIOLET, 15, Vector2(180, 44))
	deck_btn.position = Vector2(36, 640)
	deck_btn.pressed.connect(_show_deck)
	add_child(deck_btn)
	var hint := UI.make_centered_label("Wähle den nächsten Knoten auf deinem Pfad.", 13, UI.DIM)
	hint.position = Vector2(430, 650)
	hint.size = Vector2(420, 26)
	add_child(hint)
	var is_coop_client := Net.coop_remote() and Net.role == Net.ROLE_CLIENT
	if not is_coop_client:
		var give_up := UI.make_button("AUFGEBEN", UI.CRIMSON, 15, Vector2(180, 44))
		give_up.position = Vector2(1064, 640)
		give_up.pressed.connect(_show_give_up)
		add_child(give_up)

func _show_deck() -> void:
	Audio.play_sfx("click")
	var overlay := DeckOverlay.new(Game.run["deck"])
	add_child(overlay)

func _show_give_up() -> void:
	Audio.play_sfx("click")
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := UI.make_overlay()
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -260
	panel.offset_top = -125
	panel.offset_right = 260
	panel.offset_bottom = 125
	panel.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, UI.CRIMSON, 2, 22, 1.0))
	overlay.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 30
	vbox.offset_top = 26
	vbox.offset_right = -30
	vbox.offset_bottom = -26
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	var title := UI.make_centered_label("DEN LAUF AUFGEBEN?", 22, UI.CRIMSON)
	vbox.add_child(title)
	var desc := UI.make_centered_label("Alle Fortschritte dieses Laufes gehen verloren.", 15, UI.DIM)
	vbox.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	var yes := UI.make_button("AUFGEBEN", UI.CRIMSON, 17, Vector2(180, 50))
	yes.pressed.connect(func():
		Game.end_run("defeat")
		get_parent().show_end("defeat"))
	row.add_child(yes)
	var no := UI.make_button("WEITERSPIELEN", UI.CYAN, 17, Vector2(200, 50))
	no.pressed.connect(func(): overlay.queue_free())
	row.add_child(no)

func _on_vs_progress(_snap: Dictionary) -> void:
	if _opponent_label:
		_opponent_label.text = _opponent_text()

func _opponent_text() -> String:
	var floor_oponent := int(Net.vs_opponent.get("floor", 0))
	var role_str := "GEGNER" if Net.role == Net.ROLE_HOST else "HOST"
	var result := str(Net.vs_opponent.get("result", ""))
	if result == "victory":
		return "%s · DEN CHRONO-WÄCHTER GESCHLAGEN!" % role_str
	if result == "defeat":
		return "%s · ausgeschieden (Etage %d)" % [role_str, floor_oponent]
	return "%s · Etage %d" % [role_str, floor_oponent]

func _exit_tree() -> void:
	if _opponent_label and Net.vs_progress_updated.is_connected(_on_vs_progress):
		Net.vs_progress_updated.disconnect(_on_vs_progress)

func _on_node_pressed(id: int) -> void:
	if Net.coop_remote() and Net.role == Net.ROLE_CLIENT:
		Audio.play_sfx("error")
		UI.toast(self, "Nur der Host wählt den nächsten Knoten.", UI.GOLD)
		return
	Audio.play_sfx("click")
	var node := Game.enter_node(id)
	match node["type"]:
		"combat", "elite", "boss":
			get_parent().show_combat(node)
		"rest":
			get_parent().show_rest()
		"shop":
			get_parent().show_shop()
		"event":
			get_parent().show_event(node)
