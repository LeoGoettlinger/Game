extends Control
## Ereignisse: Zufallsbegegnungen mit 2–3 Entscheidungsoptionen.

var _event: Dictionary = {}
var _resolved := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_pick_event()
	_build()

func _pick_event() -> void:
	var events: Dictionary = DataStore.events()
	var keys: Array = events.keys()
	keys.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.run["seed"]) + int(Game.run["floor_reached"]) * 911 + 29
	_event = events[keys[rng.randi_range(0, keys.size() - 1)]]

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_menu.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.09, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var icon := UI.make_icon(str(_event.get("icon", "event")), 84, UI.VIOLET)
	icon.position = Vector2(598, 66)
	add_child(icon)
	var title := UI.make_centered_label(str(_event.get("title", "???")), 38, UI.VIOLET)
	title.position = Vector2(0, 160)
	title.size = Vector2(1280, 56)
	add_child(title)
	var text := UI.make_centered_label(str(_event.get("text", "")), 17, UI.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.position = Vector2(280, 226)
	text.size = Vector2(720, 130)
	add_child(text)

	# Optionen
	var choices: Array = _event.get("choices", [])
	var y := 390
	for choice in choices:
		var row := HBoxContainer.new()
		row.position = Vector2(340, y)
		row.size = Vector2(600, 52)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(row)
		var btn := UI.make_button(str(choice.get("text", "?")), UI.VIOLET, 16, Vector2(600, 52))
		var req: Dictionary = choice.get("requires", {})
		var blocked := false
		if req.has("gold") and int(Game.run["gold"]) < int(req["gold"]):
			blocked = true
		if blocked:
			btn.disabled = true
			btn.text += "  (zu wenig Gold)"
		btn.pressed.connect(_resolve_choice.bind(choice, btn))
		row.add_child(btn)
		y += 64

func _resolve_choice(choice: Dictionary, button: Button) -> void:
	if _resolved:
		return
	_resolved = true
	var outcomes: Array = []
	for fx in choice.get("effects", []):
		match str(fx.get("kind", "")):
			"gold":
				var amount := int(fx["amount"])
				Game.run["gold"] = max(0, int(Game.run["gold"]) + amount)
				outcomes.append("%+d Gold" % amount)
				Audio.play_sfx("gold")
			"fragment":
				var amount := int(fx["amount"])
				Game.run["fragments"] = max(0, int(Game.run["fragments"]) + amount)
				outcomes.append("%+d Fragmente" % amount)
				Audio.play_sfx("card")
			"heal":
				var amount := int(fx["amount"])
				Game.heal_run(amount)
				outcomes.append("+%d LP" % amount)
				Audio.play_sfx("heal")
			"self_damage":
				var amount := int(fx["amount"])
				Game.run["hp"] = max(1, int(Game.run["hp"]) - amount)
				outcomes.append("-%d LP" % amount)
				Audio.play_sfx("hit")
			"card":
				var pool: Array = DataStore.cards().keys()
				pool.sort()
				var rng := RandomNumberGenerator.new()
				rng.seed = int(Game.run["seed"]) + int(Game.run["floor_reached"]) * 1337 + randi() % 1000
				var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
				Game.add_card_to_deck(pick, false)
				outcomes.append("Neue Karte: %s" % DataStore.card_def(pick)["name"])
				Audio.play_sfx("upgrade")
			"upgrade_random":
				var id := Game.upgrade_random_card()
				outcomes.append("Karte aufgewertet: %s" % (DataStore.card_def(id, true)["name"] if id != "" else "keine"))
				Audio.play_sfx("upgrade")
			"relic":
				var relic_id := Game.random_unowned_relic()
				if relic_id != "":
					Game.add_relic(relic_id)
					outcomes.append("Relikt: %s" % DataStore.relics()[relic_id]["name"])
					Audio.play_sfx("upgrade")
	# Alle Optionen ausblenden, Ergebnis zeigen
	for child in get_children():
		if child is HBoxContainer:
			child.visible = false
	var result_panel := VBoxContainer.new()
	result_panel.position = Vector2(340, 400)
	result_panel.size = Vector2(600, 120)
	result_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	result_panel.add_theme_constant_override("separation", 10)
	add_child(result_panel)
	var result_text := " · ".join(outcomes) if outcomes.size() > 0 else "Du gehst weiter."
	var l := UI.make_centered_label(result_text, 19, UI.GOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_panel.add_child(l)
	var btn := UI.make_button("WEITER", UI.CYAN, 18, Vector2(220, 50))
	btn.pressed.connect(func():
		Audio.play_sfx("click")
		Game.complete_current_node()
		get_parent().show_map())
	result_panel.add_child(btn)
