class_name DeckOverlay
extends Control
## Modales Deck-Overlay. Modi: "view" (nur ansehen), "remove" (Karte gegen Zahlung entfernen),
## "upgrade" (Karte aufwerten). In den Modi sendet card_picked den Deck-Index.

signal card_picked(index: int)
signal closed

var _deck: Array = []
var _mode: String = "view"

func _init(deck: Array, mode: String = "view") -> void:
	_deck = deck
	_mode = mode
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := UI.make_overlay()
	add_child(dim)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -520
	panel.offset_top = -315
	panel.offset_right = 520
	panel.offset_bottom = 315
	panel.add_theme_stylebox_override("panel", UI.panel_style(UI.PANEL, UI.VIOLET, 2, 22, 1.0))
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 26
	vbox.offset_top = 20
	vbox.offset_right = -26
	vbox.offset_bottom = -20
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)
	var mode_title := {"view": "DEIN DECK", "remove": "WÄHLE EINE KARTE ZUM ENTFERNEN", "upgrade": "WÄHLE EINE KARTE ZUM AUFWERTEN"}
	var title := UI.make_centered_label("%s  ·  %d KARTEN" % [mode_title.get(mode, "DECK"), deck.size()], 20, UI.VIOLET)
	vbox.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	vbox.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var indices: Array = []
	for i in _deck.size():
		indices.append(i)
	if _mode == "view":
		indices.sort_custom(func(a, b): return str(_deck[a]["id"]) < str(_deck[b]["id"]))
	for i in indices:
		var card: Dictionary = _deck[i]
		var def := DataStore.card_def(card["id"], card.get("upgraded", false))
		var widget := CardWidget.new()
		widget.setup(def, Vector2(150, 212))
		if _mode == "remove":
			widget.card_clicked.connect(func(_c): Audio.play_sfx("click"); card_picked.emit(i); queue_free())
		elif _mode == "upgrade":
			if card.get("upgraded", false):
				widget.playable = false
				widget.modulate = Color(0.55, 0.55, 0.62)
			else:
				widget.card_clicked.connect(func(_c): Audio.play_sfx("upgrade"); card_picked.emit(i); queue_free())
		else:
			widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(widget)
	var close := UI.make_button("SCHLIESSEN", UI.VIOLET, 17, Vector2(220, 46))
	close.pressed.connect(func(): Audio.play_sfx("click"); closed.emit(); queue_free())
	vbox.add_child(close)
