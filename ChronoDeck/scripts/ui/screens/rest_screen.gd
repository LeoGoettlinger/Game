extends Control
## Raststätte: heilen (30% max LP) oder eine Karte aufwerten.

var _done := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_map.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var title := UI.make_centered_label("RASTSTÄTTE", 50, UI.GREEN)
	title.position = Vector2(0, 70)
	title.size = Vector2(1280, 70)
	add_child(title)
	var sub := UI.make_centered_label("Das Feuer brennt warm. Ein Atemzug der Vergessenheit.", 16, UI.DIM)
	sub.position = Vector2(0, 140)
	sub.size = Vector2(1280, 28)
	add_child(sub)
	# Feuer-Deko
	var flame := UI.make_icon("flame", 96, Color(1.0, 0.55, 0.25))
	flame.position = Vector2(592, 190)
	add_child(flame)
	var tw := create_tween().set_loops()
	flame.pivot_offset = Vector2(48, 70)
	tw.tween_property(flame, "scale", Vector2(1.12, 1.18), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(flame, "scale", Vector2(0.94, 0.9), 0.3).set_trans(Tween.TRANS_SINE)

	var row := HBoxContainer.new()
	row.position = Vector2(150, 340)
	row.size = Vector2(980, 220)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	add_child(row)

	# Option 1: Heilen
	var heal_panel := _make_option(
		"LAGERFEUER",
		"Heile 30%% deiner maximalen LP\n(+%d LP)" % int(round(Game.run["max_hp"] * 0.3)),
		"regen", UI.GREEN, _on_heal)
	row.add_child(heal_panel)
	# Option 2: Aufwerten
	var upgradable := false
	for card in Game.run["deck"]:
		if not card.get("upgraded", false):
			upgradable = true
			break
	var upgrade_panel := _make_option(
		"MEDITATION",
		"Wertet eine Karte deines Decks dauerhaft auf" if upgradable else "Alle Karten sind bereits aufgewertet",
		"anvil", UI.VIOLET, _on_upgrade if upgradable else Callable())
	row.add_child(upgrade_panel)

func _make_option(title: String, desc: String, icon: String, accent: Color, handler: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(400, 200)
	p.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, accent, 2, 20, 0.95))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var icon_rect := UI.make_icon(icon, 56, accent)
	v.add_child(icon_rect)
	var t := UI.make_centered_label(title, 21, accent)
	v.add_child(t)
	var d := UI.make_centered_label(desc, 13, UI.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	if handler.is_valid():
		var b := UI.make_button("WÄHLEN", accent, 15, Vector2(180, 42))
		b.pressed.connect(handler)
		v.add_child(b)
	return p

func _on_heal() -> void:
	if _done:
		return
	_done = true
	var amount: int = max(1, int(round(Game.run["max_hp"] * 0.3)))
	Game.heal_run(amount)
	Audio.play_sfx("heal")
	UI.toast(self, "+%d LP geheilt" % amount, UI.GREEN)
	_leave(1.0)

func _on_upgrade() -> void:
	if _done:
		return
	_done = true
	Audio.play_sfx("click")
	var overlay := DeckOverlay.new(Game.run["deck"], "upgrade")
	overlay.card_picked.connect(func(index: int):
		Game.run["deck"][index]["upgraded"] = true
		UI.toast(self, "Karte aufgewertet!", UI.VIOLET)
		_leave(0.9))
	overlay.closed.connect(func():
		_done = false)
	add_child(overlay)

func _leave(delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	Game.complete_current_node()
	get_parent().show_map()
