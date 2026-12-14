extends Control
## Belohnungen nach einem Sieg: Gold, Splitter, Kartenwahl, Elite-Relikt.

var node: Dictionary = {}
var _card_options: Array = []
var _picked := false

func setup(n: Dictionary) -> void:
	node = n

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()

func _build() -> void:
	var bg := UI.make_texture("res://assets/textures/bg_combat.png")
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var title := UI.make_centered_label("SIEG!", 84, UI.GOLD)
	title.position = Vector2(0, 60)
	title.size = Vector2(1280, 110)
	title.add_theme_color_override("font_shadow_color", Color(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.add_theme_constant_override("shadow_outline_size", 22)
	add_child(title)
	var sub := UI.make_centered_label("Der Pfad geht weiter …", 17, UI.DIM)
	sub.position = Vector2(0, 168)
	sub.size = Vector2(1280, 30)
	add_child(sub)

	# Elite: Relikt-Belohnung automatisch gewähren und anzeigen
	if node.get("type") == "elite":
		var relic_id := "" if Net.coop_is_client() else Game.random_unowned_relic()
		var relic_box := HBoxContainer.new()
		relic_box.position = Vector2(440, 208)
		relic_box.size = Vector2(400, 44)
		relic_box.alignment = BoxContainer.ALIGNMENT_CENTER
		relic_box.add_theme_constant_override("separation", 10)
		if relic_id != "":
			Game.add_relic(relic_id)
			var def: Dictionary = DataStore.relics()[relic_id]
			relic_box.add_child(UI.make_icon(str(def.get("icon", "gem")), 36, UI.GOLD))
			var l := UI.make_label("RELIKT ERWORBEN: %s" % def.get("name", relic_id), 16, UI.GOLD)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			relic_box.add_child(l)
			Audio.play_sfx("upgrade")
		add_child(relic_box)

	# Kartenwahl
	var prompt := UI.make_centered_label("Wähle eine Karte für dein Deck:", 19, UI.TEXT)
	prompt.position = Vector2(0, 258)
	prompt.size = Vector2(1280, 30)
	add_child(prompt)

	_card_options = _draw_card_options(Game.run_card_choices())
	var n := _card_options.size()
	var total := n * 176 + (n - 1) * 26
	var x := (1280 - total) / 2
	for i in n:
		var def := DataStore.card_def(_card_options[i])
		var widget := CardWidget.new()
		widget.setup(def, Vector2(176, 248))
		widget.position = Vector2(x + i * 202, 300)
		widget.card_clicked.connect(_on_card_picked.bind(_card_options[i]))
		add_child(widget)

	var hint := UI.make_centered_label("Tasten 1-%d wählen" % n, 11, UI.DIM)
	hint.position = Vector2(0, 646)
	hint.size = Vector2(1280, 18)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

	var skip := UI.make_button("ÜBERSPRINGEN", UI.DIM, 16, Vector2(220, 46))
	skip.position = Vector2((1280 - 220) / 2, 592)
	skip.pressed.connect(_finish)
	add_child(skip)

func _draw_card_options(count: int) -> Array:
	var pool: Array = DataStore.cards().keys()
	pool.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.run["seed"]) + int(Game.run["floor_reached"]) * 331 + randi() % 100000
	var options: Array = []
	var guard := 0
	while options.size() < count and guard < 500:
		guard += 1
		var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
		if not (pick in options):
			options.append(pick)
	return options

func _on_card_picked(widget: CardWidget, card_id: String) -> void:
	if _picked or Net.coop_is_client():
		return
	_picked = true
	Game.add_card_to_deck(card_id, false)
	Audio.play_sfx("upgrade")
	UI.toast(self, "„%s“ zum Deck hinzugefügt!" % DataStore.card_def(card_id)["name"], UI.GOLD)
	_finish_delayed(0.6)

func _finish() -> void:
	_finish_delayed(0.0)

func _finish_delayed(delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	get_parent().show_map()

func _unhandled_input(event: InputEvent) -> void:
	if _picked or Net.coop_is_client():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			var i := int(event.keycode) - int(KEY_1)
			if i < _card_options.size():
				_keyboard_pick(i)
				get_viewport().set_input_as_handled()

func _keyboard_pick(index: int) -> void:
	if _picked or index < 0 or index >= _card_options.size():
		return
	_picked = true
	var card_id: String = _card_options[index]
	Game.add_card_to_deck(card_id, false)
	Audio.play_sfx("upgrade")
	UI.toast(self, "„%s“ zum Deck hinzugefügt!" % DataStore.card_def(card_id)["name"], UI.GOLD)
	_finish_delayed(0.6)
